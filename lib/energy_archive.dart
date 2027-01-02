import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'diagnostic_log.dart';
import 'energy_reading.dart';

class EnergyArchive {
  EnergyArchive({Future<Database> Function()? open})
    : _open = open ?? _openDefault;

  static final shared = EnergyArchive();
  late final diagnostics = DiagnosticLog(() => _database);
  static const resolution = Duration(minutes: 5);
  // The graph and the list of missing intervals must use the same cadence.
  static bool hasGap(EnergySample previous, EnergySample next) {
    final background =
        previous.energy.details['backgroundSample'] == 1 ||
        next.energy.details['backgroundSample'] == 1;
    final limit = background ? const Duration(minutes: 20) : resolution;
    return _bucket(next.time) - _bucket(previous.time) > limit.inMilliseconds;
  }

  static int _bucket(DateTime time) {
    final timestamp = time.millisecondsSinceEpoch;
    return timestamp - timestamp % resolution.inMilliseconds;
  }

  static Iterable<({DateTime after, DateTime before})> missingIntervals(
    List<EnergySample> samples,
  ) sync* {
    for (var index = 1; index < samples.length; index++) {
      final previous = samples[index - 1];
      final next = samples[index];
      if (hasGap(previous, next)) {
        yield (after: previous.time, before: next.time);
      }
    }
  }

  static const _table = 'samples';

  final Future<Database> Function() _open;
  Future<Database>? _opening;

  Future<Database> get _database async {
    try {
      return await (_opening ??= _open());
    } on Exception {
      _opening = null;
      rethrow;
    }
  }

  static Future<Database> _openDefault() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      final directory = await getApplicationSupportDirectory();
      return openAt(
        path.join(directory.path, 'rct-monitor.sqlite'),
        factory: databaseFactoryFfi,
      );
    }
    return openAt(path.join(await getDatabasesPath(), 'rct-monitor.sqlite'));
  }

  static Future<Database> openAt(String location, {DatabaseFactory? factory}) =>
      (factory ?? databaseFactory).openDatabase(
        location,
        options: OpenDatabaseOptions(
          version: 5,
          onCreate: (db, version) async {
            await _createSamples(db);
            await DiagnosticLog.create(db);
            await DiagnosticLog.addRetention(db);
            await _createEvidence(db);
          },
          onUpgrade: (db, oldVersion, newVersion) async {
            await _createSamples(db);
            if (oldVersion < 3) await DiagnosticLog.create(db);
            if (oldVersion < 4) await DiagnosticLog.addRetention(db);
            if (oldVersion < 5) {
              await _createEvidence(db);
              await _indexLegacyEvidence(db);
            }
          },
        ),
      );

  static Future<void> _createSamples(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS samples (
        serial TEXT NOT NULL,
        bucket_ms INTEGER NOT NULL,
        observed_ms INTEGER NOT NULL,
        reading TEXT NOT NULL,
        PRIMARY KEY (serial, bucket_ms)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS samples_by_observed_time ON samples (serial, observed_ms)',
    );
  }

  static Map<String, Object?> _row(
    EnergySample sample, {
    bool background = false,
  }) {
    final timestamp = sample.time.millisecondsSinceEpoch;
    final reading = sample.energy.toJson();
    if (background) {
      reading['details'] = {...sample.energy.details, 'backgroundSample': 1};
    }
    return {
      'serial': sample.energy.serial,
      'bucket_ms': _bucket(sample.time),
      'observed_ms': timestamp,
      'reading': jsonEncode(reading),
    };
  }

  static EnergySample _sample(Map<String, Object?> row) => (
    energy: EnergyReading.fromJson(
      jsonDecode(row['reading'] as String) as Map<String, Object?>,
    ),
    time: DateTime.fromMillisecondsSinceEpoch(
      row['observed_ms'] as int,
      isUtc: true,
    ),
  );

  static const _evidence = 'counter_evidence';
  static const _emma = 'emmaReportedHomeTotalWh';
  static const _rct = 'reportedHomeTotalWh';

  static Future<void> _createEvidence(Database db) async {
    // serial owns the archived observation (including its deletion); counter
    // identifies the physical household counter across archive profiles.
    await db.execute('''
      CREATE TABLE counter_evidence (
        serial TEXT NOT NULL, counter TEXT NOT NULL,
        observed_ms INTEGER NOT NULL, reading TEXT NOT NULL,
        PRIMARY KEY (serial, counter)
      )
    ''');
    await db.execute('''
      CREATE TRIGGER clear_counter_evidence AFTER DELETE ON samples
      WHEN NOT EXISTS (SELECT 1 FROM samples WHERE serial = OLD.serial)
      BEGIN DELETE FROM counter_evidence WHERE serial = OLD.serial; END
    ''');
  }

  // One bounded pass on upgrade, including unmarked pre-012 readings. Avoid
  // SQLite JSON functions, which are not available on all Android versions.
  static Future<void> _indexLegacyEvidence(Database db) async {
    var cursor = 0;
    while (true) {
      final rows = await db.rawQuery(
        '''
        SELECT rowid, serial, observed_ms, reading FROM samples
        WHERE rowid > ? AND reading LIKE '%homeTotalWh%'
        ORDER BY rowid LIMIT 256
      ''',
        [cursor],
      );
      if (rows.isEmpty) return;
      final batch = db.batch();
      for (final row in rows) {
        try {
          final json = jsonDecode(row['reading'] as String);
          if (json is! Map<String, Object?>) continue;
          final energy = EnergyReading.fromJson(json);
          if (energy.serial == row['serial']) _remember(batch, energy, row);
        } on FormatException {
          // An unreadable historical reading must not block opening the archive.
        }
      }
      if (batch.length > 0) await batch.commit(noResult: true);
      cursor = rows.last['rowid'] as int;
    }
  }

  static String _reportedKey(EnergyReading energy) =>
      energy.isEmmaSite ? _emma : _rct;

  static Future<Map<String, int>> _warnings(DatabaseExecutor db) async {
    final rows = await db.query(
      _evidence,
      columns: ['counter', 'MIN(observed_ms) AS observed_ms'],
      groupBy: 'counter',
    );
    return {
      for (final row in rows)
        row['counter'] as String: row['observed_ms'] as int,
    };
  }

  /// Even without storage, never present an immediately contradictory total.
  static EnergySample checkHouseholdTotal(EnergySample sample) =>
      _flagged(sample, const {});

  static EnergySample _flagged(EnergySample sample, Map<String, int> warnings) {
    final energy = sample.energy;
    final since = warnings[energy.counterSource];
    final total = energy.details['homeTotalWh'];
    final known = since != null && sample.time.millisecondsSinceEpoch >= since;
    if (total == null || (!known && !_contradiction(energy))) {
      return sample;
    }
    return (
      time: sample.time,
      energy: EnergyReading.fromJson({
        ...energy.toJson(),
        'details': Map.of(energy.details)
          ..remove('homeTotalWh')
          ..[_reportedKey(energy)] = total,
      }),
    );
  }

  static bool _contradiction(EnergyReading energy) {
    final details = energy.details;
    final total = details['homeTotalWh'];
    final today = details['homeTodayWh'];
    return details.containsKey(_reportedKey(energy)) ||
        (total != null && today != null && total < today);
  }

  // An older backup may move the first observation earlier. Keep the actual
  // reading independently of the replaceable graph bucket.
  static void _remember(
    Batch batch,
    EnergyReading energy,
    Map<String, Object?> row,
  ) {
    final counter = energy.counterSource;
    if (counter == null || !_contradiction(energy)) return;
    batch.update(
      _evidence,
      {'observed_ms': row['observed_ms'], 'reading': row['reading']},
      where: 'serial = ? AND counter = ? AND observed_ms > ?',
      whereArgs: [energy.serial, counter, row['observed_ms']],
    );
    batch.rawInsert(
      '''
      INSERT OR IGNORE INTO counter_evidence (serial, counter, observed_ms, reading)
      VALUES (?, ?, ?, ?)
    ''',
      [energy.serial, counter, row['observed_ms'], row['reading']],
    );
  }

  Future<EnergySample> record(
    EnergySample sample, {
    bool background = false,
  }) async {
    final db = await _database;
    final row = _row(sample, background: background);
    return db.transaction((transaction) async {
      final updated = await transaction.update(
        _table,
        row,
        where: 'serial = ? AND bucket_ms = ? AND observed_ms <= ?',
        whereArgs: [row['serial'], row['bucket_ms'], row['observed_ms']],
      );
      if (updated == 0) {
        await transaction.insert(
          _table,
          row,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      final batch = transaction.batch();
      _remember(batch, sample.energy, row);
      if (batch.length > 0) await batch.commit(noResult: true);
      if (!sample.energy.details.containsKey('homeTotalWh')) return sample;
      return _flagged(sample, await _warnings(transaction));
    });
  }

  Future<EnergySample?> latest(String serial) async {
    final db = await _database;
    final result = await db.query(
      _table,
      where: 'serial = ?',
      whereArgs: [serial],
      orderBy: 'bucket_ms DESC',
      limit: 1,
    );
    return result.isEmpty
        ? null
        : _flagged(_sample(result.single), await _warnings(db));
  }

  Future<List<String>> devices() async {
    final db = await _database;
    final rows = await db.query(
      _table,
      distinct: true,
      columns: ['serial'],
      orderBy: 'serial',
    );
    return rows.map((row) => row['serial'] as String).toList();
  }

  Future<List<EnergySample>> between(
    String serial, {
    DateTime? from,
    DateTime? until,
  }) async {
    final db = await _database;
    final where = [
      'serial = ?',
      if (from != null) 'observed_ms >= ?',
      if (until != null) 'observed_ms < ?',
    ].join(' AND ');
    final rows = await db.query(
      _table,
      where: where,
      whereArgs: [
        serial,
        if (from != null) from.millisecondsSinceEpoch,
        if (until != null) until.millisecondsSinceEpoch,
      ],
      orderBy: 'observed_ms',
    );
    final warnings = await _warnings(db);
    return rows.map((row) => _flagged(_sample(row), warnings)).toList();
  }

  Future<int> count() async {
    final db = await _database;
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM samples'),
        ) ??
        0;
  }

  Future<int> sizeBytes() async {
    final db = await _database;
    final stats = await Future.wait([
      File(db.path).stat(),
      File('${db.path}-wal').stat(),
    ]);
    return stats.fold<int>(
      0,
      (sum, stat) =>
          sum + (stat.type == FileSystemEntityType.file ? stat.size : 0),
    );
  }

  Future<String> createBackup({
    Map<String, Object?> settings = const {},
  }) async {
    final db = await _database;
    final (rows, evidence) = await db.transaction(
      (txn) async => (
        await txn.query(_table, orderBy: 'serial, bucket_ms'),
        await txn.query(_evidence, orderBy: 'serial, counter'),
      ),
    );
    Map<String, Object?> entry(Map<String, Object?> row) => {
      'observed': row['observed_ms'],
      'reading': jsonDecode(row['reading'] as String),
    };
    return jsonEncode({
      'version': 1,
      'settings': settings,
      'samples': rows.map(entry).toList(),
      if (evidence.isNotEmpty) 'counterEvidence': evidence.map(entry).toList(),
    });
  }

  Future<({int added, Map<String, Object?> settings})> restoreBackup(
    String document,
  ) async {
    final data = jsonDecode(document);
    if (data is! Map<String, dynamic> ||
        data['version'] != 1 ||
        data['samples'] is! List ||
        (data.containsKey('counterEvidence') &&
            data['counterEvidence'] is! List) ||
        data['settings'] is! Map<String, dynamic>) {
      throw const FormatException(
        'Dieses Sicherungsformat wird nicht unterstützt.',
      );
    }
    EnergySample parse(Object? item) {
      if (item is! Map<String, dynamic> ||
          item['observed'] is! int ||
          item['reading'] is! Map<String, dynamic> ||
          (item['observed'] as int).abs() > 8640000000000000) {
        throw const FormatException('Ungültige Messung in der Sicherung.');
      }
      return (
        energy: EnergyReading.fromJson(item['reading'] as Map<String, Object?>),
        time: DateTime.fromMillisecondsSinceEpoch(
          item['observed'] as int,
          isUtc: true,
        ),
      );
    }

    final samples = (data['samples'] as List).map(parse).toList();
    final evidence = (data['counterEvidence'] as List? ?? const [])
        .map(parse)
        .toList();
    final devices = samples.map((sample) => sample.energy.serial).toSet();
    for (final sample in evidence) {
      if (!devices.contains(sample.energy.serial) ||
          !_contradiction(sample.energy)) {
        throw const FormatException(
          'Ungültiger Zählerhinweis in der Sicherung.',
        );
      }
    }
    final db = await _database;
    final added = await db.transaction((transaction) async {
      final before = Sqflite.firstIntValue(
        await transaction.rawQuery('SELECT COUNT(*) FROM samples'),
      )!;
      final batch = transaction.batch();
      for (final sample in samples) {
        final row = _row(sample);
        batch.insert(_table, row, conflictAlgorithm: ConflictAlgorithm.ignore);
        _remember(batch, sample.energy, row);
      }
      for (final sample in evidence) {
        _remember(batch, sample.energy, _row(sample));
      }
      await batch.commit(noResult: true);
      final after = Sqflite.firstIntValue(
        await transaction.rawQuery('SELECT COUNT(*) FROM samples'),
      )!;
      return after - before;
    });
    return (added: added, settings: data['settings'] as Map<String, Object?>);
  }
}
