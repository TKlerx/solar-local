import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/history_page.dart';
import 'package:rct_monitor/period_energy.dart';

// Risk: a wrong or silently incomplete kWh total looks like a real reading.
EnergySample _sample(DateTime time, Map<String, num> details) => (
  time: time,
  energy: EnergyReading(serial: 'TEST', inverterAcWatts: 0, details: details),
);

EnergySample _home(DateTime time, num today, [num? total]) =>
    _sample(time, {'homeTodayWh': today, 'homeTotalWh': ?total});

void main() {
  test('adds the last daily counter of each fully recorded day', () {
    final result = periodEnergy([
      _home(DateTime(2026, 5, 4, 12), 2000),
      _home(DateTime(2026, 5, 4, 23, 50), 5000),
      _home(DateTime(2026, 5, 5, 0, 5), 10),
      _home(DateTime(2026, 5, 5, 18), 3000),
    ], EnergyMeter.home)!;
    expect(result.wattHours, 8000);
    expect(result.from, DateTime(2026, 5, 4));
    expect(result.until, DateTime(2026, 5, 5, 18));
    expect(result.complete, isTrue);
  });

  test('the lifetime counter supplies evenings and days without samples', () {
    // 4 May ends at 101500 after an unrecorded evening, 5 May is missing.
    final result = periodEnergy([
      _home(DateTime(2026, 5, 4, 12), 1000, 101000),
      _home(DateTime(2026, 5, 6, 12), 2000, 109000),
    ], EnergyMeter.home)!;
    expect(result.wattHours, 9000);
    expect(result.complete, isTrue);
  });

  test('missing days without a lifetime counter make the sum incomplete', () {
    final result = periodEnergy([
      _home(DateTime(2026, 5, 4, 23, 55), 1000),
      _home(DateTime(2026, 5, 6, 12), 2000),
    ], EnergyMeter.home)!;
    expect(result.wattHours, 3000);
    expect(result.complete, isFalse);

    final evening = periodEnergy([
      _home(DateTime(2026, 5, 4, 12), 1000),
      _home(DateTime(2026, 5, 5, 12), 2000),
    ], EnergyMeter.home)!;
    expect(evening.complete, isFalse);
  });

  test('a midday reset preserves measured energy through the next day', () {
    final samples = [
      _home(DateTime(2026, 5, 4, 12), 5000, 105000),
      _home(DateTime(2026, 5, 4, 18), 1000, 106000),
    ];
    final day = periodEnergy(samples, EnergyMeter.home)!;
    expect(day.wattHours, 6000);
    expect(day.complete, isTrue);
    samples.add(_home(DateTime(2026, 5, 4, 20), 1500, 106500));
    samples.add(_home(DateTime(2026, 5, 5, 12), 500, 107000));
    final period = periodEnergy(samples, EnergyMeter.home)!;
    expect(period.wattHours, 7000);
    expect(period.complete, isTrue);
  });

  for (final total in <int?>[null, 1000]) {
    test('a midday reset without continuity ($total) leaves a gap', () {
      final result = periodEnergy([
        _home(DateTime(2026, 5, 4, 12), 5000, 105000),
        _home(DateTime(2026, 5, 4, 18), 1000, total),
      ], EnergyMeter.home)!;
      expect(result.complete, isFalse);
      expect(result.wattHours, 5000);
    });
  }

  test('a daily counter that resets late is not counted twice', () {
    final result = periodEnergy([
      _home(DateTime(2026, 5, 4, 23, 55), 5000, 105000),
      _home(DateTime(2026, 5, 5, 0, 1), 5000, 105000),
    ], EnergyMeter.home)!;
    expect(result.wattHours, 5000);
  });

  test('a reset lifetime counter never reduces the sum', () {
    final result = periodEnergy([
      _home(DateTime(2026, 5, 4, 12), 1000, 101000),
      _home(DateTime(2026, 5, 5, 12), 2000, 2000),
    ], EnergyMeter.home)!;
    expect(result.wattHours, 3000);
    expect(result.complete, isFalse);
  });

  test('a measured zero differs from an unknown counter', () {
    final samples = [_home(DateTime(2026, 5, 4, 12), 0)];
    expect(periodEnergy(samples, EnergyMeter.home)!.wattHours, 0);
    expect(periodEnergy(samples, EnergyMeter.solar), isNull);
    expect(periodEnergy(const [], EnergyMeter.home), isNull);
  });

  test('both PV input counters bridge missing days', () {
    EnergySample solar(DateTime time, num today, num a, num? b) =>
        _sample(time, {
          'solarTodayWh': today,
          'solarInputATotalWh': a,
          'solarInputBTotalWh': ?b,
        });
    final first = solar(DateTime(2026, 5, 4, 20), 1000, 5000, 6000);
    final bridged = periodEnergy([
      first,
      solar(DateTime(2026, 5, 6, 20), 2000, 8000, 9000),
    ], EnergyMeter.solar)!;
    expect(bridged.wattHours, 7000);
    expect(bridged.complete, isTrue);

    final oneInput = periodEnergy([
      first,
      solar(DateTime(2026, 5, 6, 20), 2000, 8000, null),
    ], EnergyMeter.solar)!;
    expect(oneInput.wattHours, 3000);
    expect(oneInput.complete, isFalse);
  });

  test('battery energy without daily counters starts at the first sample', () {
    EnergySample battery(DateTime time, num total) =>
        _sample(time, {'batteryChargedWh': total});
    final first = battery(DateTime(2026, 5, 4, 12), 180000);
    final result = periodEnergy([
      first,
      battery(DateTime(2026, 5, 6, 12), 184000),
    ], EnergyMeter.batteryCharged)!;
    expect(result.wattHours, 4000);
    expect(result.from, DateTime(2026, 5, 4, 12));
    expect(periodEnergy([first], EnergyMeter.batteryCharged), isNull);
  });

  testWidgets('the week shows its kWh totals and marks missing readings', (
    tester,
  ) async {
    final now = DateTime.now();
    Map<String, num> details(num home, num import, num export) => {
      'homeTodayWh': home,
      'gridImportTodayWh': import,
      'gridExportTodayWh': export,
      'gridImportTotalWh': 50000 + import,
    };
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: HistoryPage.demo(
          demoSamples: [
            _sample(
              DateTime(now.year, now.month, now.day - 1, 12),
              details(4000, 1000, 2000),
            ),
            _sample(DateTime(now.year, now.month, now.day), {
              ...details(1500, 250, 0),
              'gridImportTotalWh': 53250,
            }),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final totals = find.byKey(const ValueKey('period-totals'));
    final incomplete = find.text('Unvollständig: Zählerstände fehlen');
    await tester.tap(find.text('Haus'));
    await tester.pumpAndSettle();
    expect(totals, findsNothing);

    await tester.tap(find.text('Heute'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Letzte 7 Tage').last);
    await tester.pumpAndSettle();
    expect(totals, findsOneWidget);
    expect(find.text('5,50 kWh'), findsOneWidget);
    expect(incomplete, findsOneWidget);

    await tester.tap(find.text('Netz'));
    await tester.pumpAndSettle();
    // 1.00 kWh at noon plus 2.00 kWh until midnight plus 0.25 kWh today.
    expect(find.text('3,25 kWh'), findsOneWidget);
    expect(find.text('2,00 kWh'), findsOneWidget);
    expect(incomplete, findsOneWidget);

    await tester.tap(find.text('Solar'));
    await tester.pumpAndSettle();
    expect(totals, findsNothing);
  });
}
