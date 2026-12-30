import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/monitor.dart';
import 'package:rct_monitor/wallbox_adapters.dart';
import 'package:rct_monitor/wallbox_monitor.dart';
import 'package:rct_monitor/wallbox_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final model in [WallboxModel.goe, WallboxModel.keba]) {
    testWidgets('removing ${model.name} restores the live EMMA charger', (
      tester,
    ) async {
      final profile = WallboxConnection(
        address: '192.168.10.8',
        model: model,
        port: model.port,
        unitId: model.unit,
      );
      SharedPreferences.setMockInitialValues({
        'wallboxConnectionV1': jsonEncode(profile.toJson()),
      });
      final monitor = WallboxMonitor();
      addTearDown(monitor.dispose);
      await monitor.restore();
      expect(monitor.connection?.model, model);
      final site = Monitor(
        (_) async => const EnergyReading(
          serial: 'TEST-SITE',
          inverterAcWatts: 1500,
          details: {'wallboxPresent': 1, 'wallboxWatts': 2400},
        ),
      );
      addTearDown(site.dispose);
      await site.restoreSetup();
      expect(await site.connect('192.168.10.3'), isTrue);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          supportedLocales: const [Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: WallboxPage(monitor: monitor, site: site),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Über Huawei EMMA verbunden'), findsNothing);
      final remove = find.text('Wieder über EMMA lesen');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(monitor.connection?.model, model);
      await tester.tap(find.text('Entfernen'));
      await tester.pumpAndSettle();
      expect(find.text('Über Huawei EMMA verbunden'), findsOneWidget);
      expect(find.text('2,4 kW'), findsOneWidget);
      final restarted = WallboxMonitor();
      addTearDown(restarted.dispose);
      await restarted.restore();
      expect(restarted.connection, isNull);
      expect(restarted.error, isNull);
    });
  }
}
