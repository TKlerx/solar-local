import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/counter_continuity.dart';
import 'package:rct_monitor/energy_archive.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/energy_series.dart';
import 'package:rct_monitor/huawei_client.dart';
import 'package:rct_monitor/inverter_connection.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/emma_gateway.dart';
import 'support/modbus_server.dart';

void main() {
  sqfliteFfiInit();
  final midnight = DateTime(2027, 1, 1).toUtc();
  test('a reused Modbus ID does not establish inverter continuity', () {
    EnergySample point(int minute, String? serial) => (
      time: midnight.add(Duration(minutes: minute)),
      energy: EnergyReading.fromJson({
        'serial': 'SITE',
        'deviceName': 'Huawei EMMA',
        'inverter': 0,
        'details': {'emmaInverter3TotalWh': 1000 + minute},
        if (serial != null) 'inverterSerials': {'3': serial},
      }),
    );
    for (final id in ['NEW', null, 'OLD']) {
      final change = CumulativeCounter.inverter.interval(
        point(0, 'OLD'),
        point(5, id),
        inverterUnit: 3,
      );
      expect(change.wattHours, id == 'OLD' ? 5 : null);
      expect(change.hasGap, id != 'OLD');
    }
  });
  EnergySample sample(
    int minute,
    num? wh, {
    String serial = 'A',
    bool emma = false,
  }) => (
    time: midnight.add(Duration(minutes: minute)),
    energy: EnergyReading(
      serial: serial,
      deviceName: emma ? 'Huawei EMMA' : null,
      inverterAcWatts: 0,
      details: {
        'batteryChargedWh': ?wh,
        if (wh != null) 'homeTotalWh': 2 * wh,
        'batteryDischargedWh': 50000 + minute,
        'gridImportTotalWh': 60000 + minute,
        'gridExportTotalWh': 70000 + minute,
        if (emma) 'solarTotalWh': 80000 + minute,
        if (emma) 'siteInverterTotalWh': 90000 + minute,
        'inverterTotalWh': 100000 + minute,
        'batteryChargedTodayWh': minute < 0 ? 9000 : 0,
      },
    ),
  );

  const charged = CumulativeCounter.batteryCharged;

  test('site counters follow known EMMA, inverter output follows SUN', () {
    EnergySample automatic(int minute, String sun, String? site) {
      final row = sample(minute, 100 + minute, emma: true);
      return (
        time: row.time,
        energy: EnergyReading(
          serial: sun,
          deviceName: 'SUN2000',
          siteSerial: site,
          inverterAcWatts: 0,
          details: {'emmaIdentified': 1, ...row.energy.details},
        ),
      );
    }

    final rows = [
      automatic(0, 'A', 'SITE'),
      automatic(5, 'B', 'SITE'),
      automatic(10, 'B', 'OTHER'),
      automatic(15, 'B', null),
      automatic(20, 'B', null),
      automatic(25, 'B', 'OTHER'),
      automatic(30, 'B', 'OTHER'),
    ];
    for (final counter in CumulativeCounter.values) {
      final delta = counter == CumulativeCounter.home ? 10 : 5;
      expect(
        counter.intervals(rows).map((i) => i.wattHours),
        counter == CumulativeCounter.inverter
            ? [null, 5, 5, 5, 5, 5]
            : [delta, null, null, null, null, delta],
        reason: counter.name,
      );
    }
  });

  test('chart and gap list break at resets only for the affected series', () {
    final a = sample(-5, 400, emma: true);
    final b = sample(0, 100, emma: true);
    final c = sample(25, 300, emma: true);
    final rows = [a, b, c];
    for (final series in EnergySeries.values) {
      final reset =
          series == EnergySeries.batteryCharged ||
          series == EnergySeries.homeTotal;
      expect(series.hasHistoryGap(a, b), reset, reason: series.name);
      expect(series.hasHistoryGap(b, c), isTrue, reason: series.name);
      expect(series.historyGaps(rows), [
        if (reset) (after: a.time, before: b.time),
        (after: b.time, before: c.time),
      ], reason: series.name);
    }
    expect(
      EnergySeries.batteryDischarged.cumulativeCounter,
      CumulativeCounter.batteryDischarged,
    );
  });

  test('a higher replacement meter starts its own sequence', () {
    final rows = [
      sample(0, 1000),
      sample(5, 8000, serial: 'B'),
      sample(10, 8100, serial: 'B'),
    ];
    expect(charged.intervals(rows).map((i) => i.wattHours), [null, 100]);
    expect(charged.interval(rows.first, rows[1]).hasGap, isTrue);
  });

  test('only advancing observations count, including midnight and zero', () {
    final start = sample(-5, 1000);
    final end = sample(0, 1100);
    final rows = [start, end, end, start, sample(5, 1100)];
    expect(charged.intervals(rows).map((i) => i.wattHours), [100, 0]);
    expect(charged.interval(start, end).hasGap, isFalse);
    expect(charged.interval(end, end).wattHours, isNull);
    expect(charged.interval(end, sample(-5, 1300)).wattHours, isNull);
    expect(charged.intervals([start]), isEmpty);
  });

  test('invalid or absent readings cannot bridge the adjacent intervals', () {
    for (final invalid in [null, -1, double.nan, double.infinity]) {
      final rows = [
        sample(0, 0),
        sample(5, invalid),
        sample(10, 100),
        sample(15, 110),
      ];
      expect(charged.intervals(rows).map((i) => i.wattHours), [null, null, 10]);
      expect(charged.intervals(rows).map((i) => i.hasGap), [true, true, false]);
    }
  });

  test('a multi-day absence has one whole-span delta, not daily estimates', () {
    final start = sample(0, 1000);
    final end = sample(3 * 24 * 60, 1600);
    expect(charged.intervals([start, end]).single, (
      after: start.time,
      before: end.time,
      wattHours: 600,
      hasGap: true,
    ));
  });

  test(
    'SUN replacement at ID 3 interrupts only that counter after restore',
    () async {
      final dir = await Directory.systemTemp.createTemp('site-counter-');
      addTearDown(() => dir.delete(recursive: true));
      Future<Database> open(String name) => EnergyArchive.openAt(
        '${dir.path}/$name.sqlite',
        factory: databaseFactoryFfi,
      );
      final db = await open('original');
      final archive = EnergyArchive(open: () async => db);
      try {
        for (final (index, raw) in [10000, 50000, 50200].indexed) {
          final server = await startTestEmmaGateway(
            inverterSerial: index == 0 ? 'SUN-OLD' : 'SUN-NEW',
            inverterTotalReply: (unit) =>
                unit == 3 ? [3, 4, ...u32(raw)] : [0x83, 2],
            siteReplies: {
              30344: () => [3, 4, ...u32(90000 + index * 100)],
            },
          );
          addTearDown(server.close);
          final energy = await readHuaweiEnergyFlow(
            '127.0.0.1',
            port: server.port,
            mode: HuaweiConnectionMode.emma,
          );
          await archive.record((
            energy: energy,
            time: midnight.add(Duration(minutes: index * 5)),
          ));
        }
      } finally {
        await db.close();
      }
      final reopened = await open('original');
      addTearDown(reopened.close);
      final copy = await open('copy');
      addTearDown(copy.close);
      final saved = EnergyArchive(open: () async => reopened);
      final restored = EnergyArchive(open: () async => copy);
      await restored.restoreBackup(await saved.createBackup());
      for (final source in [saved, restored]) {
        final rows = await source.between('SITE-TEST');
        final unit = CumulativeCounter.inverter.intervals(
          rows,
          inverterUnit: 3,
        );
        expect(unit.map((i) => i.wattHours), [null, 2000]);
        expect(unit.map((i) => i.hasGap), [true, false]);
        expect(
          CumulativeCounter.siteInverter
              .intervals(rows)
              .map((i) => i.wattHours),
          [1000, 1000],
        );
      }
    },
  );

  test('reopened archive keeps both sides of a counter reset', () async {
    final dir = await Directory.systemTemp.createTemp('counter-');
    addTearDown(() => dir.delete(recursive: true));
    Future<Database> open() => EnergyArchive.openAt(
      '${dir.path}/history.sqlite',
      factory: databaseFactoryFfi,
    );
    final db = await open();
    final archive = EnergyArchive(open: () async => db);
    try {
      for (final row in [
        sample(0, 100000),
        sample(5, 102000),
        sample(10, 1000),
        sample(15, 4000),
        sample(20, 200000, serial: 'B'),
        sample(25, 201000, serial: 'B'),
        sample(5, 102000),
      ]) {
        await archive.record(row);
      }
    } finally {
      await db.close();
    }
    final reopened = await open();
    addTearDown(reopened.close);
    final saved = EnergyArchive(open: () async => reopened);
    final rows = await saved.between('A');
    final replacement = await saved.between('B');
    final series = EnergySeries.values.singleWhere(
      (s) => s.label == 'Haus gesamt',
    );
    expect(rows.map((s) => series.value(s.energy)), [200, 204, 2, 8]);
    final home = series.cumulativeCounter!.intervals([...rows, ...replacement]);
    expect(home.map((i) => i.wattHours), [4000, null, 6000, null, 2000]);
    expect(rows.map((s) => s.energy.details['batteryChargedWh']), [
      100000,
      102000,
      1000,
      4000,
    ]);
    final intervals = CumulativeCounter.batteryCharged.intervals(rows);
    expect(intervals.map((i) => i.wattHours), [2000, null, 3000]);
    expect(intervals.map((i) => i.hasGap), [false, true, false]);
    expect(
      CumulativeCounter.batteryDischarged
          .intervals(rows)
          .map((i) => i.wattHours),
      [5, 5, 5],
    );
  });
}
