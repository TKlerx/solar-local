import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/energy_archive.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/energy_series.dart';
import 'package:rct_monitor/monitor.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Database database;
  late EnergyArchive archive;

  setUp(() async {
    database = await EnergyArchive.openAt(
      inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    archive = EnergyArchive(open: () async => database);
  });
  tearDown(() => database.close());

  EnergySample sample(int minute, {String serial = 'TEST-1', double? solar}) =>
      (
        time: DateTime.utc(2026, 12, 12, 12, minute),
        energy: EnergyReading(
          serial: serial,
          inverterAcWatts: 10,
          solarWatts: solar,
        ),
      );

  test('gaps follow archive cadence and preserve a measured zero', () async {
    await archive.record(sample(0, solar: 0));
    await archive.record(sample(5));
    await archive.record(sample(15));
    await archive.record(sample(35), background: true);
    await archive.record(sample(60), background: true);
    final rows = await archive.between('TEST-1');
    expect(rows.first.energy.solarWatts, 0);
    expect(EnergyArchive.missingIntervals(rows).toList(), [
      (after: sample(5).time, before: sample(15).time),
      (after: sample(35).time, before: sample(60).time),
    ]);
    expect(EnergyArchive.missingIntervals([]), isEmpty);
  });

  test('keeps the newest sample per interval and device', () async {
    await archive.record(sample(4, solar: 0));
    await archive.record(sample(1, solar: 80));
    await archive.record(sample(5));
    await archive.record(sample(4, serial: 'TEST-2', solar: 42));
    expect(await archive.devices(), ['TEST-1', 'TEST-2']);
    expect(await archive.count(), 3);
    final samples = await archive.between(
      'TEST-1',
      from: sample(4).time,
      until: sample(5).time,
    );
    expect(samples.single.energy.solarWatts, 0);
    expect((await archive.latest('TEST-1'))!.energy.solarWatts, isNull);
  });

  const counters = EnergyReading(
    serial: 'TEST-1',
    inverterAcWatts: 10,
    details: {
      'solarTodayWh': 10000,
      'gridExportTodayWh': 4000,
      'homeTodayWh': 8000,
      'gridImportTodayWh': 2000,
      'emmaInverter2TodayWh': 5000,
      'homeTotalWh': 50000,
    },
  );
  final midnight = DateTime(2027, 1, 1);
  final before = midnight.subtract(const Duration(seconds: 1));

  EnergyReading household(Map<String, num> details, {String serial = 'A'}) =>
      EnergyReading(serial: serial, inverterAcWatts: 10, details: details);

  EnergyReading automatic(String sun, String? site, Map<String, num> details) =>
      EnergyReading(
        serial: sun,
        siteSerial: site,
        deviceName: 'SUN2000',
        inverterAcWatts: 10,
        details: {'emmaIdentified': 1, ...details},
      );

  for (final (sun, site, warned) in [
    ('A', 'OTHER', false),
    ('A', null, false),
    ('B', 'SITE', true),
  ]) {
    test('EMMA evidence follows SITE behind A to $site behind $sun', () async {
      await archive.record((
        time: before,
        energy: automatic('A', 'SITE', {'emmaReportedHomeTotalWh': 8}),
      ));
      final live = await archive.record((
        time: midnight,
        energy: automatic(sun, site, {'homeTotalWh': 9}),
      ));
      for (final result in [
        live,
        (await archive.latest(sun))!,
        (await archive.between(sun)).last,
      ]) {
        expect(result.energy.details, {
          'emmaIdentified': 1,
          (warned ? 'emmaReportedHomeTotalWh' : 'homeTotalWh'): 9,
        });
        expect(result.energy.siteSerial, site);
      }
    });
  }

  test(
    'EMMA contradiction survives bucket replacement, reopen and midnight',
    () async {
      final directory = await Directory.systemTemp.createTemp('archive-home-');
      addTearDown(() => directory.delete(recursive: true));
      Future<Database> open() => EnergyArchive.openAt(
        '${directory.path}/archive.sqlite',
        factory: databaseFactoryFfi,
      );
      final first = await open();
      final initial = EnergyArchive(open: () async => first);
      await initial.record((
        time: before.subtract(const Duration(seconds: 10)),
        energy: automatic('A', 'SITE', {
          'emmaReportedHomeTotalWh': 0,
          'homeTodayWh': 900,
        }),
      ), background: true);
      await initial.record((
        time: before,
        energy: household({'emmaIdentified': 1}),
      ));
      expect(await initial.count(), 1);
      await first.close();

      final reopened = await open();
      addTearDown(reopened.close);
      final disk = EnergyArchive(open: () async => reopened);
      SharedPreferences.setMockInitialValues({
        'inverter': ['192.168.10.3', 'A'],
      });
      final current = automatic('A', 'SITE', {
        'homeTodayWh': 0,
        'homeTotalWh': 1000,
        'solarTotalWh': 5000,
      });
      final monitor = Monitor(
        (_) async => current,
        archive: disk,
        now: () => midnight,
      );
      addTearDown(monitor.dispose);
      await monitor.restoreSetup();
      expect(await monitor.refresh(), isTrue);
      for (final reading in [monitor.reading!, (await disk.latest('A'))!]) {
        expect(reading.energy.details, {
          'emmaIdentified': 1,
          'homeTodayWh': 0,
          'emmaReportedHomeTotalWh': 1000,
          'solarTotalWh': 5000,
        });
      }
      await disk.record((
        time: midnight,
        energy: automatic('B', 'OTHER', current.details),
      ));
      expect((await disk.latest('B'))!.energy.details, current.details);
      await disk.record((
        time: midnight.add(const Duration(minutes: 5)),
        energy: household({'homeTotalWh': 42}),
      ));
      expect((await disk.latest('A'))!.energy.details, {'homeTotalWh': 42});
    },
  );

  test('unverified EMMA contradiction only flags its own reading', () async {
    final suspect = await archive.record((
      time: before,
      energy: household({
        'emmaIdentified': 1,
        'homeTodayWh': 50,
        'homeTotalWh': 8,
      }),
    ));
    expect(suspect.energy.details['emmaReportedHomeTotalWh'], 8);
    final next = household({'emmaIdentified': 1, 'homeTotalWh': 9});
    await archive.record((time: midnight, energy: next));
    expect((await archive.latest('A'))!.energy.details, next.details);
    expect(jsonDecode(await archive.createBackup())['counterEvidence'], isNull);
  });

  test('clearing one profile keeps the other EMMA evidence date', () async {
    for (final (sun, minute) in [('A', 0), ('B', 10)]) {
      await archive.record((
        time: sample(minute).time,
        energy: automatic(sun, 'SITE', {'emmaReportedHomeTotalWh': 8}),
      ));
    }
    for (final minute in [5, 15]) {
      await archive.record((
        time: sample(minute).time,
        energy: automatic('B', 'SITE', {'homeTotalWh': 9}),
      ));
    }
    Future<List<num?>> totals() async => [
      for (final row in await archive.between('B'))
        row.energy.details['emmaReportedHomeTotalWh'],
    ];
    expect(await totals(), [9, 8, 9]);
    await database.delete('samples', where: 'serial = ?', whereArgs: ['A']);
    expect(await totals(), [null, 8, 9]);
  });

  test('backup restores evidence even when its bucket was replaced', () async {
    await archive.record((
      time: before.subtract(const Duration(seconds: 1)),
      energy: automatic('A', 'SITE', {
        'emmaReportedHomeTotalWh': 8,
        'homeTodayWh': 50,
      }),
    ));
    await archive.record((
      time: before,
      energy: household({'emmaIdentified': 1}),
    ));
    final backup = await archive.createBackup();
    await database.delete('samples');
    final now = automatic('B', 'SITE', {'homeTodayWh': 0, 'homeTotalWh': 9});
    await archive.record((time: midnight, energy: now));
    expect((await archive.latest('B'))!.energy.details, now.details);
    expect((await archive.restoreBackup(backup)).added, 1);
    expect((await archive.restoreBackup(backup)).added, 0);
    expect(
      (await archive.latest('B'))!.energy.details['emmaReportedHomeTotalWh'],
      9,
    );
    expect((await archive.between('A')).first.energy.details, {
      'emmaIdentified': 1,
    });
  });

  test('live RCT contradiction stays visible when storage fails', () async {
    SharedPreferences.setMockInitialValues({
      'inverter': ['192.168.10.3', 'A'],
    });
    final monitor = Monitor(
      (_) async => household({'homeTodayWh': 12, 'homeTotalWh': 0}),
      archive: EnergyArchive(
        open: () async => throw const FileSystemException(),
      ),
    );
    addTearDown(monitor.dispose);
    await monitor.restoreSetup();
    expect(await monitor.refresh(), isTrue);
    expect(monitor.archiveError, isNotNull);
    expect(monitor.reading!.energy.details, {
      'homeTodayWh': 12,
      'reportedHomeTotalWh': 0,
    });
  });

  test('RCT contradiction preserves raw value and earlier equality', () async {
    final equal = household({'homeTodayWh': 10, 'homeTotalWh': 10});
    final suspect = household({'homeTodayWh': 12, 'homeTotalWh': 11});
    await archive.record((
      time: before.subtract(const Duration(minutes: 5)),
      energy: equal,
    ));
    await archive.record((time: before, energy: suspect));
    await archive.record((
      time: midnight,
      energy: household({'homeTodayWh': 0, 'homeTotalWh': 13}),
    ));
    final rows = await archive.between('A');
    expect(rows.first.energy.details, equal.details);
    expect(rows[1].energy.details, {
      'homeTodayWh': 12,
      'reportedHomeTotalWh': 11,
    });
    expect(rows.last.energy.details, {
      'homeTodayWh': 0,
      'reportedHomeTotalWh': 13,
    });
    final backup = jsonDecode(await archive.createBackup()) as Map;
    expect(backup['samples'][1]['reading']['details'], suspect.details);
    backup.remove('counterEvidence');
    await database.delete('samples');
    await archive.restoreBackup(jsonEncode(backup));
    expect(
      (await archive.latest('A'))!.energy.details,
      rows.last.energy.details,
    );
  });

  for (final background in [false, true]) {
    final mode = background ? 'background' : 'live';
    test('$mode read across midnight omits daily counters', () async {
      const device = (address: '192.168.10.8', serial: 'TEST-1');
      const home = (name: 'Test Wi-Fi', accessPoint: '02:11:22:33:44:55');
      SharedPreferences.setMockInitialValues({
        'inverter': [device.address, device.serial],
      });
      var time = before;
      var reads = 0;
      final monitor = Monitor(
        (_) async {
          reads++;
          time = midnight;
          return counters;
        },
        archive: archive,
        now: () => time,
      );
      addTearDown(monitor.dispose);
      await monitor.restoreSetup();
      if (background) {
        expect(
          await monitor.setHomeWifi(device, {home}, enabled: true),
          isTrue,
        );
        await monitor.refreshInBackground(() async => home);
      } else {
        expect(await monitor.refresh(), isTrue);
      }
      expect(reads, 1);
      final saved = (await archive.latest(device.serial))!;
      for (final sample in [monitor.reading!, saved]) {
        expect(sample.time.toLocal(), midnight);
        expect(sample.energy.inverterAcWatts, 10);
        expect(EnergySeries.selfConsumption.value(sample.energy), isNull);
        expect(EnergySeries.selfSufficiency.value(sample.energy), isNull);
        expect(sample.energy.details['homeTotalWh'], 50000);
        expect(
          sample.energy.details.keys,
          everyElement(isNot(endsWith('TodayWh'))),
        );
      }
    });
  }

  test('midnight during endpoint lookup preserves the read date', () async {
    SharedPreferences.setMockInitialValues({});
    var time = before;
    final monitor = Monitor(
      (_) async => counters,
      archive: archive,
      now: () => time,
      readNeighbors: () async {
        time = midnight;
        return {};
      },
    );
    addTearDown(monitor.dispose);
    await monitor.restoreSetup();
    expect(await monitor.connect('192.168.10.8'), isTrue);
    expect(time, midnight);
    final saved = (await archive.latest(counters.serial))!;
    expect(saved.time.toLocal(), before);
    expect(saved.energy.details, counters.details);
  });

  test('background sampling skips an inverter during discovery', () async {
    const device = (address: '192.168.10.8', serial: 'TEST-1');
    const home = (name: 'Test Wi-Fi', accessPoint: '02:11:22:33:44:55');
    SharedPreferences.setMockInitialValues({
      'inverter': [device.address, device.serial],
    });
    final probing = Completer<void>();
    final release = Completer<void>();
    final foreground = Monitor(
      (_) async => sample(0).energy,
      discover: (_) async* {
        probing.complete();
        await release.future;
        yield device;
      },
    );
    addTearDown(foreground.dispose);
    await foreground.restoreSetup();
    expect(await foreground.setHomeWifi(device, {home}, enabled: true), isTrue);
    final reads = <String>[];
    final worker = Monitor((address) async {
      reads.add(address);
      return sample(0).energy;
    }, archive: archive);
    addTearDown(worker.dispose);
    await worker.restoreSetup();

    foreground.search();
    await probing.future;
    try {
      await worker.refreshInBackground(() async => home);
      expect(reads, isEmpty, reason: 'Discovery still has a probe in flight');
    } finally {
      release.complete();
      await foreground.cancelSearch();
    }
    await worker.refreshInBackground(() async => home);
    expect(reads, [device.address]);
  });

  test(
    'background reads require the opted-in access point and inverter',
    () async {
      const serial = 'TEST-1';
      const device = (address: '192.168.10.8', serial: serial);
      const home = (name: 'Test Wi-Fi', accessPoint: '02:11:22:33:44:55');
      SharedPreferences.setMockInitialValues({
        'inverter': [device.address, serial],
      });
      final setup = Monitor(
        (address) async => sample(
          0,
          serial: address == device.address ? serial : 'OTHER',
        ).energy,
      );
      addTearDown(setup.dispose);
      await setup.restoreSetup();
      var reads = 0;
      var reportedSerial = 'WRONG-DEVICE';
      final worker = Monitor(
        (_) async {
          reads++;
          return sample(0, serial: reportedSerial).energy;
        },
        archive: archive,
        readNeighbors: () async {
          fail("Background reads must not look up endpoint MAC addresses");
        },
      );
      addTearDown(worker.dispose);

      await worker.restoreSetup();
      await worker.refreshInBackground(() async => home);
      expect(reads, 0);

      expect(await setup.setHomeWifi(device, {home}, enabled: true), isTrue);
      expect(setup.exportProfile(device), isNot(contains('homeWifi')));
      await worker.restoreSetup();
      expect(worker.homeWifi, {home});
      await worker.refreshInBackground(() async => null);
      await worker.refreshInBackground(
        () async => (name: home.name, accessPoint: '02:11:22:33:44:56'),
      );
      await worker.refreshInBackground(
        () async => (name: 'Different Wi-Fi', accessPoint: home.accessPoint),
      );
      expect(reads, 0);

      expect(await setup.setHomeWifi(device, {home}, enabled: false), isTrue);
      expect(setup.homeWifi, {home});
      await worker.refreshInBackground(() async => home);
      expect(reads, 0);
      expect(await setup.setHomeWifi(device, {home}, enabled: true), isTrue);

      await worker.refreshInBackground(() async => home);
      expect(reads, 1);
      expect(await archive.count(), 0);
      reportedSerial = serial;
      await worker.refreshInBackground(() async => home);
      expect(reads, 2);
      expect(
        (await archive.latest(serial))?.energy.details['backgroundSample'],
        1,
      );

      expect(
        await setup.connect('192.168.10.9', expectedSerial: 'OTHER'),
        isTrue,
      );
      expect(setup.homeWifiFor(serial), {home});
      expect(await setup.setHomeWifi(device, {}, enabled: false), isTrue);
      expect(setup.homeWifiFor(serial), isEmpty);
      expect(setup.serial, 'OTHER');
      final nextWorker = Monitor((_) async {
        reads++;
        return sample(0).energy;
      }, archive: archive);
      addTearDown(nextWorker.dispose);
      await nextWorker.restoreSetup();
      await nextWorker.refreshInBackground(() async => home);
      expect(nextWorker.homeWifi, isEmpty);
      expect(reads, 2);
    },
  );

  test('revocation during the final Wi-Fi check prevents a read', () async {
    const device = (address: '192.168.10.8', serial: 'TEST-1');
    const current = (name: 'Mesh', accessPoint: '02:11:22:33:44:55');
    const other = (name: 'Mesh', accessPoint: '02:11:22:33:44:56');
    SharedPreferences.setMockInitialValues({
      'inverter': [device.address, device.serial],
    });
    final setup = Monitor((_) async => sample(0).energy);
    addTearDown(setup.dispose);
    await setup.restoreSetup();
    expect(
      await setup.setHomeWifi(device, {current, other}, enabled: true),
      isTrue,
    );

    var reads = 0;
    final worker = Monitor((_) async {
      reads++;
      return sample(0).energy;
    }, archive: archive);
    addTearDown(worker.dispose);
    await worker.restoreSetup();

    var checks = 0;
    await worker.refreshInBackground(() async {
      if (++checks == 2) {
        // The phone stays connected while the user removes this access point.
        expect(await setup.setHomeWifi(device, {other}, enabled: true), isTrue);
      }
      return current;
    });
    expect(setup.homeWifi, {other});
    expect(reads, 0);
    expect(await archive.count(), 0);
  });

  test(
    'a 15-minute worker skips a new foreground sample after setup',
    () async {
      const device = (address: '192.168.10.8', serial: 'TEST-1');
      const home = (name: 'Test Wi-Fi', accessPoint: '02:11:22:33:44:55');
      SharedPreferences.setMockInitialValues({
        'inverter': [device.address, device.serial],
      });
      final foreground = Monitor(
        (_) async => sample(0, solar: 42).energy,
        archive: archive,
      );
      addTearDown(foreground.dispose);
      await foreground.restoreSetup();
      expect(
        await foreground.setHomeWifi(device, {home}, enabled: true),
        isTrue,
      );
      var reads = 0;
      final worker = Monitor((_) async {
        reads++;
        return sample(0, solar: 99).energy;
      }, archive: archive);
      addTearDown(worker.dispose);
      await worker.restoreSetup();
      expect(await foreground.refresh(), isTrue);
      await worker.refreshInBackground(() async => home);
      expect(reads, 0);
      expect((await archive.latest(device.serial))?.energy.solarWatts, 42);
    },
  );

  test(
    'mesh approval survives restart and revocation reaches a running worker',
    () async {
      const device = (address: '192.168.10.8', serial: 'TEST-1');
      const first = (name: 'Mesh', accessPoint: '02:11:22:33:44:55');
      const second = (name: 'Mesh', accessPoint: '02:11:22:33:44:56');
      SharedPreferences.setMockInitialValues({
        'inverterProfilesV2': jsonEncode({
          'active': device.serial,
          'profiles': [
            {
              'address': device.address,
              'serial': device.serial,
              'homeWifi': {
                'name': first.name,
                'accessPoint': first.accessPoint,
                'enabled': true,
              },
            },
          ],
        }),
      });
      final setup = Monitor((_) async => sample(0).energy);
      addTearDown(setup.dispose);
      await setup.restoreSetup();
      expect(setup.homeWifi, {first});
      expect(setup.backgroundSampling, isTrue);
      expect(
        await setup.setHomeWifi(device, {first, second}, enabled: true),
        isTrue,
      );
      var reads = 0;
      final worker = Monitor((_) async {
        reads++;
        return sample(0).energy;
      }, archive: archive);
      addTearDown(worker.dispose);
      await worker.restoreSetup();
      expect(worker.homeWifi, {first, second});
      await worker.refreshInBackground(
        () async => (name: 'Mesh', accessPoint: '02:11:22:33:44:57'),
      );
      expect(reads, 0);
      var checks = 0;
      await worker.refreshInBackground(
        () async => ++checks == 1 ? first : null,
      );
      expect(reads, 0);
      await worker.refreshInBackground(() async {
        expect(
          await setup.setHomeWifi(device, {second}, enabled: true),
          isTrue,
        );
        return first;
      });
      expect(reads, 0);
      await worker.refreshInBackground(() async => second);
      expect(reads, 1);
      expect(
        (await archive.latest(
          device.serial,
        ))?.energy.details['backgroundSample'],
        1,
      );
    },
  );

  Future<Database> legacyDatabase(String location, int version) =>
      databaseFactoryFfi.openDatabase(
        location,
        options: OpenDatabaseOptions(
          version: version,
          onCreate: (db, version) => db.execute('''
          CREATE TABLE samples (
            serial TEXT NOT NULL, bucket_ms INTEGER NOT NULL,
            observed_ms INTEGER NOT NULL, reading TEXT NOT NULL,
            PRIMARY KEY (serial, bucket_ms)
          )
        '''),
        ),
      );

  test('v4 links explicit but not unidentified EMMA evidence', () async {
    final directory = await Directory.systemTemp.createTemp('archive-v4-');
    addTearDown(() => directory.delete(recursive: true));
    final location = '${directory.path}/archive.sqlite';
    final legacy = await legacyDatabase(location, 4);
    final timestamp = sample(0).time.millisecondsSinceEpoch;
    for (final (serial, name) in [('SITE', 'Huawei EMMA'), ('A', 'SUN2000')]) {
      await legacy.insert('samples', {
        'serial': serial,
        'bucket_ms': timestamp,
        'observed_ms': timestamp,
        'reading': jsonEncode({
          'serial': serial,
          'deviceName': name,
          'inverter': 10,
          'details': {'emmaIdentified': 1, 'emmaReportedHomeTotalWh': 8},
        }),
      });
    }
    await legacy.close();
    final db = await EnergyArchive.openAt(
      location,
      factory: databaseFactoryFfi,
    );
    addTearDown(db.close);
    final migrated = EnergyArchive(open: () async => db);
    expect(await migrated.count(), 2);
    expect(
      (await migrated.latest('A'))!.energy.details['emmaReportedHomeTotalWh'],
      8,
    );
    for (final (sun, site) in [('B', 'SITE'), ('A', 'OTHER')]) {
      await migrated.record((
        time: midnight,
        energy: automatic(sun, site, {'homeTotalWh': 9}),
      ));
    }
    expect(
      (await migrated.latest('B'))!.energy.details['emmaReportedHomeTotalWh'],
      9,
    );
    expect((await migrated.latest('A'))!.energy.details['homeTotalWh'], 9);
  });

  test('upgrades a version 1 database and retains existing samples', () async {
    final directory = await Directory.systemTemp.createTemp(
      'rct-archive-test-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final location = '${directory.path}/archive.sqlite';
    final legacy = await legacyDatabase(location, 1);
    final saved = sample(0, solar: 0);
    final timestamp = saved.time.millisecondsSinceEpoch;
    await legacy.insert('samples', {
      'serial': saved.energy.serial,
      'bucket_ms': timestamp,
      'observed_ms': timestamp,
      'reading': jsonEncode(saved.energy.toJson()),
    });
    final original = jsonEncode(
      household({'homeTodayWh': 100, 'homeTotalWh': 20}).toJson(),
    );
    await legacy.insert('samples', {
      'serial': 'A',
      'bucket_ms': timestamp,
      'observed_ms': timestamp,
      'reading': original,
    });
    await legacy.close();

    final upgraded = await EnergyArchive.openAt(
      location,
      factory: databaseFactoryFfi,
    );
    addTearDown(upgraded.close);
    final migrated = EnergyArchive(open: () async => upgraded);
    expect(await upgraded.getVersion(), 5);
    final samples = await migrated.between('TEST-1', from: saved.time);
    expect(samples.single.energy.solarWatts, 0);
    expect(await migrated.sizeBytes(), greaterThan(0));
    await migrated.record((
      time: midnight,
      energy: household({'homeTotalWh': 30}),
    ));
    expect((await migrated.latest('A'))!.energy.details, {
      'reportedHomeTotalWh': 30,
    });
    expect(
      (await upgraded.query(
        'samples',
        where: "serial = 'A'",
        orderBy: 'bucket_ms',
      )).first['reading'],
      original,
    );
  });

  test(
    'backup restores other devices once and preserves existing data',
    () async {
      await archive.record(sample(4, solar: 42));
      final backup = await archive.createBackup(settings: {'language': 'en'});
      await archive.record(sample(4, solar: 0));
      final local = await archive.restoreBackup(backup);
      expect(local.added, 0);
      expect((await archive.latest('TEST-1'))!.energy.solarWatts, 0);
      await database.delete('samples');
      final fresh = await archive.restoreBackup(backup);
      expect(fresh.added, 1);
      expect(fresh.settings['language'], 'en');
      expect((await archive.latest('TEST-1'))!.energy.solarWatts, 42);
      expect((await archive.restoreBackup(backup)).added, 0);
    },
  );

  test('rejects a malformed document without committing valid rows', () async {
    final document = jsonEncode({
      'version': 1,
      'settings': {},
      'samples': [
        {
          'observed': sample(4).time.millisecondsSinceEpoch,
          'reading': sample(4).energy.toJson(),
        },
        {'observed': 9000000000000000, 'reading': sample(5).energy.toJson()},
      ],
    });
    await expectLater(archive.restoreBackup(document), throwsFormatException);
    expect(await archive.count(), 0);
  });

  test(
    'restores the latest archived reading when the device is offline',
    () async {
      SharedPreferences.setMockInitialValues({
        'inverter': ['192.168.10.3', 'TEST-1'],
      });
      final saved = sample(4, solar: 0);
      await archive.record(saved);
      final monitor = Monitor(
        (_) async => throw const SocketException('Test inverter is offline'),
        archive: archive,
      );
      addTearDown(monitor.dispose);

      await monitor.restore();

      expect(monitor.error, isNotNull);
      expect(monitor.reading?.time, saved.time);
      expect(monitor.reading?.energy.solarWatts, 0);
      expect(await archive.count(), 1);
    },
  );
}
