import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/demo_samples.dart';

void main() {
  for (final scenario in DemoScenario.values) {
    test(
      '${scenario.name} keeps power, counters and battery charge in balance',
      () {
        final samples = scenario.samples(DateTime(2026, 12, 13));
        for (final (index, sample) in samples.indexed) {
          final reading = sample.energy;
          final solar = reading.solarWatts!;
          final home = reading.homeWatts!;
          final grid = reading.gridWatts!;
          final battery = reading.batteryWatts ?? 0;
          expect(home, closeTo(reading.inverterAcWatts! + grid, .000001));
          expect(
            reading.inverterAcWatts,
            closeTo((solar + battery) * .96, .000001),
          );
          if (reading.batteryCharge case final state?) {
            expect(state, inInclusiveRange(.10, .95));
          }
          if (index + 1 == samples.length) continue;

          final next = samples[index + 1];
          final hours = next.time.difference(sample.time).inMinutes / 60;
          double delta(String key) =>
              (next.energy.details[key]! - reading.details[key]!).toDouble();
          expect(delta('solarTodayWh'), closeTo(solar * hours, .000001));
          expect(delta('homeTodayWh'), closeTo(home * hours, .000001));
          expect(
            delta('gridImportTodayWh'),
            closeTo(math.max(0, grid) * hours, .000001),
          );
          expect(
            delta('gridExportTodayWh'),
            closeTo(math.max(0, -grid) * hours, .000001),
          );
          if (reading.batteryCharge case final state?) {
            final charged = math.max(0, -battery) * hours;
            final discharged = math.max(0, battery) * hours;
            expect(delta('batteryChargedWh'), closeTo(charged, .000001));
            expect(delta('batteryDischargedWh'), closeTo(discharged, .000001));
            final changeWh = (next.energy.batteryCharge! - state) * 11000;
            expect(
              changeWh,
              closeTo(charged * .96 - discharged / .96, .000001),
            );
          }
        }
      },
    );
  }

  test('the cloudy day stops drawing from the battery at its reserve', () {
    final last = DemoScenario.cloudy
        .samples(DateTime(2026, 12, 13))
        .last
        .energy;
    expect(last.batteryCharge, .10);
    expect(last.batteryWatts, 0);
    expect(last.gridWatts, greaterThan(0));
  });
}
