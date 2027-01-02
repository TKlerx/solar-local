import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/live_details.dart';

// Risk: adding device counters to site totals doubles yield. An unknown
// starting date must not be presented as the commissioning date.
void main() {
  testWidgets(
    'automatic EMMA keeps site totals distinct from the selected inverter',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LiveDetails(
                reading: EnergyReading(
                  serial: 'UNIT',
                  deviceName: 'SUN2000',
                  inverterAcWatts: 500,
                  details: {
                    'emmaIdentified': 1,
                    'gridImportTotalWh': 3200,
                    'homeTotalWh': 4200,
                    'solarTotalWh': 6000,
                    'batteryChargedWh': 2000,
                    'inverterTotalWh': 1000,
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      for (final name in [
        'Total grid import',
        'Total household energy',
        'Total PV yield',
        'Total battery charge energy',
      ]) {
        expect(find.text('$name · EMMA site'), findsOneWidget);
      }
      await tester.ensureVisible(find.byType(ExpansionTile).last);
      await tester.tap(find.byType(ExpansionTile).last);
      await tester.pumpAndSettle();
      expect(find.text('Total inverter output'), findsOneWidget);
      expect(find.text('Total inverter output · EMMA site'), findsNothing);
    },
  );

  for (final emma in [true, false]) {
    testWidgets('${emma ? 'EMMA' : 'RCT'} separates counters by scope', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(emma ? 'en' : 'de'),
          supportedLocales: const [Locale('de'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LiveDetails(
                reading: EnergyReading(
                  serial: 'TEST',
                  inverterAcWatts: 0,
                  deviceName: emma ? 'Huawei EMMA' : 'RCT',
                  details: emma
                      ? const {
                          'siteInverterTotalWh': 10000000,
                          'emmaInverter2TotalWh': 4000000,
                          'emmaInverter3TotalWh': 6000000,
                          'emmaReportedHomeTotalWh': 15000,
                          'homeTodayWh': 0,
                        }
                      : const {
                          'inverterTotalWh': 10000000,
                          'gridImportTotalWh': 13000,
                          'solarInputATotalWh': 4000000,
                          'solarInputBTotalWh': 6000000,
                        },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(ExpansionTile).last);
      await tester.tap(find.byType(ExpansionTile).last);
      await tester.pumpAndSettle();
      expect(
        find.text(emma ? '10,000.00 kWh' : '10.000,00 kWh'),
        findsOneWidget,
      );
      expect(
        find.textContaining(emma ? '20,000.00' : '20.000,00'),
        findsNothing,
      );
      expect(
        find.textContaining(emma ? '4,000.00 kWh' : '4.000,00 kWh'),
        findsOneWidget,
      );
      expect(
        find.textContaining(emma ? '6,000.00 kWh' : '6.000,00 kWh'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          emma ? 'different dates' : 'unterschiedlichen Zeitpunkten',
        ),
        findsOneWidget,
      );
      if (emma) {
        expect(find.text('Inverter · ID 2'), findsOneWidget);
        expect(find.text('Inverter · ID 3'), findsOneWidget);
        expect(find.text('15.00 kWh'), findsOneWidget);
        expect(find.textContaining('inconsistent'), findsOneWidget);
      } else {
        expect(find.text('Netzbezug gesamt · Gerät'), findsOneWidget);
      }
    });
  }
}
