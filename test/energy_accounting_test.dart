import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/demo_samples.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/energy_series.dart';

// Risk: mixing device and site counters produces believable but wrong ratios.
EnergyReading _day(Map<String, num> counters, {int? batteries}) =>
    EnergyReading(
      serial: 'TEST',
      inverterAcWatts: 0,
      batteryCount: batteries,
      details: counters,
    );

void main() {
  const counters = {
    'homeTodayWh': 8000,
    'gridImportTodayWh': 2000,
    'gridExportTodayWh': 4000,
    'siteInverterTodayWh': 10000,
    'solarTodayWh': 10500,
    'inverterTodayWh': 5000,
  };

  test('battery-free site uses AC for the ratio, not PV input or one unit', () {
    final reading = _day(counters, batteries: 0);
    final restored = EnergyReading.fromJson(reading.toJson());
    expect(EnergySeries.selfConsumption.value(restored), 60);
    expect(EnergySeries.selfSufficiency.value(restored), 75);
    expect(EnergySeries.solarToday.value(restored), 10.5);
  });

  test('measured zero daily throughput permits the site AC estimate', () {
    final reading = _day({
      ...counters,
      'batteryChargedTodayWh': 0,
      'batteryDischargedTodayWh': 0,
    }, batteries: 1);
    expect(EnergySeries.selfConsumption.value(reading), 60);
    expect(reading.batteryCount, 1);
  });

  test('daily charging does not prove that imports charged the battery', () {
    final reading = _day({
      ...counters,
      'batteryChargedTodayWh': 1500,
      'batteryDischargedTodayWh': 0,
    });
    expect(EnergySeries.selfSufficiency.value(reading), 75);
    expect(EnergySeries.gridImportToday.value(reading), 2);
  });

  test('daily discharge does not prove that the battery supplied exports', () {
    final reading = _day({
      ...counters,
      'batteryChargedTodayWh': 0,
      'batteryDischargedTodayWh': 2500,
    });
    expect(
      EnergySeries.selfConsumption.value(reading),
      closeTo(61.90476, .001),
    );
    expect(EnergySeries.gridExportToday.value(reading), 4);
  });

  // Demo storage counters start at midnight. Adding them as daily readings
  // must not suppress estimates for the same underlying energy flows.
  for (final scenario in DemoScenario.values) {
    test('${scenario.name}: daily storage data keeps estimates available', () {
      for (final sample in scenario.samples(DateTime(2026, 6, 1))) {
        final original = sample.energy;
        final data = original.details;
        final daily = EnergyReading.fromJson({
          ...original.toJson(),
          'details': {
            ...data,
            'batteryChargedTodayWh': data['batteryChargedWh'] ?? 0,
            'batteryDischargedTodayWh': data['batteryDischargedWh'] ?? 0,
          },
        });
        for (final series in [
          EnergySeries.selfConsumption,
          EnergySeries.selfSufficiency,
        ]) {
          expect(
            series.value(daily),
            series.value(original),
            reason: '${sample.time} $series',
          );
        }
      }
    });
  }

  test('a missing daily storage counter does not qualify AC as PV', () {
    final reading = _day({
      'siteInverterTodayWh': 10000,
      'gridExportTodayWh': 4000,
      'batteryChargedTodayWh': 0,
    });
    expect(EnergySeries.selfConsumption.value(reading), isNull);
  });

  test('nighttime grid use has zero autonomy and no generation ratio', () {
    final night = _day({
      'homeTodayWh': 500,
      'gridImportTodayWh': 500,
      'gridExportTodayWh': 0,
      'siteInverterTodayWh': 0,
      'solarTodayWh': 0,
    }, batteries: 0);
    expect(EnergySeries.selfSufficiency.value(night), 0);
    expect(EnergySeries.selfConsumption.value(night), isNull);
  });

  test(
    'missing site AC survives archive without accepting incomplete records',
    () {
      final partial = {
        ..._day({'emmaInverter4AcWatts': 700}).toJson(),
        'deviceName': 'Huawei EMMA',
        'inverter': null,
      };
      for (final broken in [
        {...partial}..remove('inverter'),
        {...partial, 'deviceName': 'SUN2000'},
        {...partial, 'details': <String, num>{}},
      ]) {
        expect(() => EnergyReading.fromJson(broken), throwsFormatException);
      }
      final restored = EnergyReading.fromJson(partial);
      expect(restored.inverterAcWatts, isNull);
      expect(restored.details['emmaInverter4AcWatts'], 700);
    },
  );

  test('invalid percentages stay unknown, never clamped', () {
    for (final invalid in [double.nan, double.infinity, -1, 9000]) {
      final reading = _day({...counters, 'gridImportTodayWh': invalid});
      expect(EnergySeries.selfSufficiency.value(reading), isNull);
    }
    expect(EnergySeries.selfConsumption.value(_day({})), isNull);
  });

  test('an optional charger never increases the reported household load', () {
    for (final connected in [true, false]) {
      final reading = EnergyReading(
        serial: 'TEST',
        inverterAcWatts: 0,
        homeWatts: 13000,
        details: {if (connected) 'wallboxWatts': 11000},
      );
      expect(EnergySeries.home.value(reading), 13000);
    }
  });
}
