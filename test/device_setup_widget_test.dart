import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rct_monitor/app_settings.dart';
import 'package:rct_monitor/background_help.dart';
import 'package:rct_monitor/dashboard_widgets.dart';
import 'package:rct_monitor/diagnostic_log.dart';
import 'package:rct_monitor/energy_archive.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/main.dart';
import 'package:rct_monitor/inverter_connection.dart';
import 'package:rct_monitor/monitor.dart';
import 'package:rct_monitor/settings_page.dart';
import 'package:rct_monitor/wallbox_client.dart';
import 'package:rct_monitor/wallbox_monitor.dart';
import 'package:rct_monitor/wallbox_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Risk: UI selection may never reach the right adapter, invalid input could
// trigger a network read, and a redesigned dashboard may overflow at large text.
void prepare(WidgetTester tester, {double width = 430, double scale = 1}) {
  tester.view.physicalSize = Size(width, 1100);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

const energy = EnergyReading(
  serial: 'SYNTHETIC-DEMO',
  inverterAcWatts: 4500,
  solarWatts: 4820,
  gridWatts: -1200,
  homeWatts: 3300,
  batteryWatts: -320,
  batteryCharge: .78,
  details: {'inverterTodayWh': 18400},
);
const wallbox = WallboxReading(
  watts: 11000,
  volts: [230, 231, 229],
  amps: [16, 16, 16],
);

class _SettingsArchive extends EnergyArchive {
  final _log = _SettingsLog();

  @override
  DiagnosticLog get diagnostics => _log;

  @override
  Future<int> count() async => 0;

  @override
  Future<int> sizeBytes() async => 0;
}

class _SettingsLog extends DiagnosticLog {
  _SettingsLog() : super(() => throw UnimplementedError()) {
    recording = true;
    count = 1;
    sizeBytes = 512;
    oldest = DateTime(2026, 1, 2, 12, 30);
  }

  @override
  Future<void> setEnabled(bool value) async => recording = value;

  @override
  Future<void> setLimit(int value) async => limit = value;

  @override
  Future<void> clear() async => count = 0;
}

Future<void> preview(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('UPDATE_PREVIEWS')) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('preview')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('build/previews');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  testWidgets('diagnostic rotation permits export and clearing while enabled', (
    tester,
  ) async {
    prepare(tester);
    SharedPreferences.setMockInitialValues({});
    final archive = _SettingsArchive();
    final monitor = Monitor((_) async => energy);
    final settings = AppSettings();
    addTearDown(monitor.dispose);
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: SettingsPage(
          settings: settings,
          monitor: monitor,
          archive: archive,
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await monitor.restoreSetup();
    await tester.pumpAndSettle();
    await tap('Diagnoseprotokoll');
    expect(find.text('512 B'), findsOneWidget);
    expect(find.text('Ältester Eintrag'), findsOneWidget);
    expect(find.textContaining('12:30'), findsOneWidget);
    await tap('3.000');
    await tap('50.000');
    expect(archive.diagnostics.limit, 50000);
    await tap('50.000');
    await tap('1.000');
    await tap('Abbrechen');
    expect(archive.diagnostics.limit, 50000);
    await tap('50.000');
    await tap('1.000');
    await tap('Bestätigen');
    expect(archive.diagnostics.limit, 1000);
    await tap('Dauerhaft protokollieren');
    expect(archive.diagnostics.recording, isFalse);
    await tap('Dauerhaft protokollieren');
    expect(archive.diagnostics.recording, isTrue);
    expect(await monitor.connect('192.168.10.8'), isTrue);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'JSON speichern'))
          .enabled,
      isTrue,
    );
    await tap('Protokoll löschen');
    await tap('Bestätigen');
    expect(archive.diagnostics.count, 0);
    expect(archive.diagnostics.recording, isTrue);
  });

  testWidgets('Wi-Fi confirmation survives a refresh on permission return', (
    tester,
  ) async {
    prepare(tester);
    SharedPreferences.setMockInitialValues({
      'inverter': ['192.168.10.8', energy.serial],
    });
    final permission = Completer<bool>();
    final reading = Completer<EnergyReading>();
    final monitor = Monitor((_) => reading.future);
    final settings = AppSettings();
    addTearDown(monitor.dispose);
    addTearDown(settings.dispose);
    await monitor.restoreSetup();
    const wifi = (name: 'Test Wi-Fi', accessPoint: '02:11:22:33:44:55');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: SettingsPage(
          settings: settings,
          monitor: monitor,
          archive: _SettingsArchive(),
          requestWifiAccess: () => permission.future,
          readWifi: () async => wifi,
        ),
      ),
    );
    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Im Hintergrund messen'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Bestätigen'));
    await tester.pumpAndSettle();

    // MonitorPage refreshes on resume while Android returns the permission.
    final resumed = monitor.refresh();
    permission.complete(true);
    await tester.pump();
    expect(monitor.busy, isTrue);
    reading.complete(energy);
    await tester.pumpAndSettle();
    expect(await resumed, isTrue);
    expect(find.text('Heim-WLAN bestätigen'), findsOneWidget);
    expect(find.text(wifi.name), findsOneWidget);
    expect(monitor.homeWifi, isEmpty);
  });

  testWidgets('background sampling stays off until the Wi-Fi is confirmed', (
    tester,
  ) async {
    prepare(tester);
    SharedPreferences.setMockInitialValues({
      'inverter': ['192.168.10.8', energy.serial],
    });
    final monitor = Monitor((_) async => energy);
    final settings = AppSettings();
    addTearDown(monitor.dispose);
    addTearDown(settings.dispose);
    await monitor.restoreSetup();
    const wifi = (name: 'Test Wi-Fi', accessPoint: '02:11:22:33:44:55');
    const mesh = (name: 'Test Wi-Fi', accessPoint: '02:11:22:33:44:56');
    var current = wifi;
    var wifiAccessGranted = false;
    var permissionRequests = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: SettingsPage(
          settings: settings,
          monitor: monitor,
          archive: _SettingsArchive(),
          requestWifiAccess: () async {
            permissionRequests++;
            return wifiAccessGranted;
          },
          readWifi: () async => current,
        ),
      ),
    );
    final toggle = find.widgetWithText(SwitchListTile, 'Im Hintergrund messen');
    final confirm = find.widgetWithText(TextButton, 'Bestätigen');
    final privacy = find.text('Datenschutzerklärung');
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(privacy, 200, scrollable: list);
    expect(privacy, findsOneWidget);
    await tester.scrollUntilVisible(toggle, -200, scrollable: list);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('WLAN-Namen und Zugangspunktkennung'),
      findsOneWidget,
    );
    expect(
      find.textContaining('auch wenn die App geschlossen ist'),
      findsOneWidget,
    );
    expect(permissionRequests, 0);
    await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
    await tester.pumpAndSettle();
    expect(permissionRequests, 0);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(permissionRequests, 1);
    expect(find.text('Android-Einstellungen'), findsOneWidget);
    expect(monitor.homeWifi, isEmpty);
    wifiAccessGranted = true;
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text(wifi.name), findsOneWidget);
    expect(monitor.homeWifi, isEmpty);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(monitor.homeWifi, {wifi});
    current = mesh;
    final add = find.text('Aktuellen Zugangspunkt hinzufügen');
    expect(find.textContaining('Nur bei Mesh, Repeatern'), findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text(mesh.accessPoint), findsOneWidget);
    expect(monitor.homeWifi, {wifi});
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(monitor.homeWifi, {wifi, mesh});
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(monitor.homeWifi, {wifi, mesh});
    await tester.tap(find.text('Gespeicherte Wechselrichter'));
    await tester.pumpAndSettle();
    expect(find.text('RCT Power · 192.168.10.8'), findsOneWidget);
    expect(find.text(wifi.accessPoint), findsOneWidget);
    expect(find.text(mesh.accessPoint), findsOneWidget);
    final remove = find.byTooltip('Zugangspunkt entfernen');
    await tester.ensureVisible(remove.first);
    await tester.tap(remove.first);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(monitor.homeWifi, {mesh});
    expect(monitor.backgroundSampling, isFalse);
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(monitor.homeWifi, isEmpty);
  });

  // Risk: without reachable instructions users leave Android's location or
  // battery limits in place, and long help text may overflow or stay German.
  testWidgets('background help is reachable before sampling is enabled', (
    tester,
  ) async {
    prepare(tester, width: 320, scale: 2);
    SharedPreferences.setMockInitialValues({
      'inverter': ['192.168.10.8', energy.serial],
    });
    final monitor = Monitor((_) async => energy);
    final settings = AppSettings();
    addTearDown(monitor.dispose);
    addTearDown(settings.dispose);
    await monitor.restoreSetup();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: SettingsPage(
          settings: settings,
          monitor: monitor,
          archive: _SettingsArchive(),
          requestWifiAccess: () async => false,
        ),
      ),
    );
    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Im Hintergrund messen'),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('danach „Immer zulassen“'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
    await tester.pumpAndSettle();
    expect(monitor.backgroundSampling, isFalse);

    final help = find.text('Hilfe zur Hintergrundmessung');
    await tester.ensureVisible(help);
    await tester.tap(help);
    await tester.pumpAndSettle();
    expect(find.byType(BackgroundHelpPage), findsOneWidget);
    expect(find.text('Standort immer erlauben'), findsOneWidget);
  });

  testWidgets('background help is translated and opens Android settings', (
    tester,
  ) async {
    prepare(tester, width: 320, scale: 2);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: BackgroundHelpPage(
          openSettings: () async {
            opened++;
            return true;
          },
        ),
      ),
    );
    for (final text in [
      'choose “Precise” and “While using the app”',
      'If location is turned off for the whole phone',
      'choose “Unrestricted”',
      'neither your position nor GPS coordinates',
      'skips readings at that access point',
      'roughly every 15 minutes',
    ]) {
      await tester.scrollUntilVisible(find.textContaining(text), 200);
    }
    final button = find.text('Android settings');
    await tester.scrollUntilVisible(button, 200);
    await tester.tap(button);
    expect(opened, 1);
  });

  testWidgets('renders the background help preview', (tester) async {
    prepare(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('preview'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('de'),
          supportedLocales: const [Locale('de'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const BackgroundHelpPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await preview(tester, 'background-help');
  }, skip: !const bool.fromEnvironment('UPDATE_PREVIEWS'));

  setUpAll(() async {
    const root = String.fromEnvironment('PREVIEW_FLUTTER_ROOT');
    if (!const bool.fromEnvironment('UPDATE_PREVIEWS') || root.isEmpty) return;
    await ui.loadFontFromList(
      await File(
        '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      ).readAsBytes(),
      fontFamily: 'Roboto',
    );
    await ui.loadFontFromList(
      await File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes(),
      fontFamily: 'MaterialIcons',
    );
  });
  testWidgets(
    'Huawei form validates input then connects with selected parameters',
    (tester) async {
      prepare(tester);
      SharedPreferences.setMockInitialValues({});
      final calls = <(String, int, int)>[];
      await tester.pumpWidget(
        RctMonitorApp(
          read: (_) async => throw StateError('Wrong adapter'),
          huaweiRead:
              (
                address, {
                port = 502,
                unitId = 1,
                mode = HuaweiConnectionMode.automatic,
              }) async {
                calls.add((address, port, unitId));
                return energy;
              },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('RCT Power'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Huawei SUN2000').last);
      await tester.pumpAndSettle();
      expect(find.text('Wechselrichter suchen'), findsOneWidget);
      final fields = find.byType(EditableText);
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), '192.168.10.3');
      await tester.enterText(fields.at(1), '6607');
      await tester.enterText(fields.at(2), '248');
      final connect = find.text('Verbinden und speichern');
      await tester.ensureVisible(connect);
      await tester.tap(connect);
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.text('Geräteadresse: 0–247'), findsOneWidget);
      await tester.enterText(fields.at(2), '0');
      await tester.pumpAndSettle();
      expect(find.text('Geräteadresse: 0–247'), findsNothing);
      expect(calls, isEmpty);
      await tester.ensureVisible(connect);
      await tester.tap(connect);
      await tester.pumpAndSettle();
      expect(calls, [('192.168.10.3', 6607, 0)]);
      expect(find.text('Deine Energie'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('manual Huawei setup preserves both units on one dongle', (
    tester,
  ) async {
    prepare(tester);
    SharedPreferences.setMockInitialValues({});
    const dongle = '192.168.10.3';
    final units = <int>[];
    await tester.pumpWidget(
      RctMonitorApp(
        read: (_) async => throw StateError('Wrong adapter'),
        huaweiRead:
            (
              address, {
              port = 502,
              unitId = 1,
              mode = HuaweiConnectionMode.automatic,
            }) async {
              expect((address, port), (dongle, 502));
              units.add(unitId);
              return EnergyReading(serial: 'TEST-$unitId', inverterAcWatts: 0);
            },
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('RCT Power'));
    await tap(find.text('Huawei SUN2000').last);
    final fields = find.byType(EditableText);
    final save = find.text('Verbinden und speichern');
    await tester.enterText(fields.first, dongle);
    await tap(save);
    expect(units, [1]);

    // Discovery skips unit 2. Add it manually on the same dongle.
    await tap(find.text('Wechselrichter hinzufügen'));
    await tester.enterText(fields.at(2), '2');
    await tap(save);
    expect(units, [1, 2]);

    // Editing unit 2 must not switch to the already saved unit 1.
    await tap(find.text('Wechselrichter-Adresse ändern'));
    await tester.enterText(fields.at(2), '1');
    await tap(save);
    expect(find.textContaining('ein anderer Wechselrichter'), findsOneWidget);
    await tap(find.text('Zurück zur Anlage'));
    expect(units, [1, 2, 1, 2]);
    await tester.pumpWidget(const SizedBox.shrink());

    final restored = Monitor((_) async => throw StateError('Unexpected read'));
    addTearDown(restored.dispose);
    await restored.restoreSetup();
    expect(restored.serial, 'TEST-2');
    expect(
      {
        for (final profile in restored.profiles)
          profile.serial: (
            profile.address,
            restored.connectionFor(profile.serial).unitId,
          ),
      },
      {'TEST-1': (dongle, 1), 'TEST-2': (dongle, 2)},
    );
  });

  testWidgets('explicit EMMA setup shows site values and discovered wallbox', (
    tester,
  ) async {
    prepare(tester, width: 360, scale: 1.6);
    SharedPreferences.setMockInitialValues({});
    final calls = <(String, int, int, HuaweiConnectionMode)>[];
    await tester.pumpWidget(
      RctMonitorApp(
        huaweiRead:
            (
              address, {
              port = 502,
              unitId = 1,
              mode = HuaweiConnectionMode.automatic,
            }) async {
              calls.add((address, port, unitId, mode));
              return const EnergyReading(
                serial: 'SYNTHETIC-EMMA',
                inverterAcWatts: 1500,
                solarWatts: 1600,
                gridWatts: 2400,
                homeWatts: 3900,
                details: {
                  'solarTodayWh': 12500,
                  'wallboxPresent': 1,
                  'wallboxStatus': 1,
                  'wallboxWatts': 0,
                },
              );
            },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('RCT Power'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Huawei SUN2000').last);
    await tester.pumpAndSettle();
    final modePicker = find.text('Automatisch');
    await tester.ensureVisible(modePicker);
    await tester.tap(modePicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Über Huawei EMMA').last);
    await tester.pumpAndSettle();
    expect(find.text('Nicht verbunden'), findsNothing);
    expect(find.textContaining('Port 502'), findsOneWidget);
    final fields = find.byType(EditableText);
    expect(fields, findsNWidgets(2));
    await tester.ensureVisible(fields.first);
    await tester.enterText(fields.first, '192.168.10.3');
    final connect = find.text('Verbinden und speichern');
    await tester.ensureVisible(connect);
    await tester.tap(connect);
    await tester.pumpAndSettle();
    expect(calls, [('192.168.10.3', 502, 0, HuaweiConnectionMode.emma)]);
    expect(find.text('3,90 kW'), findsOneWidget);
    expect(find.text('2,40 kW'), findsOneWidget);
    final wallbox = find.byType(WallboxCard);
    await tester.ensureVisible(wallbox);
    await tester.pumpAndSettle();
    expect(find.text('Huawei SCharger über EMMA'), findsOneWidget);
    expect(
      find.descendant(of: wallbox, matching: find.text('0,0 kW')),
      findsOneWidget,
    );
    final solarToday = find.text('PV-Erzeugung heute');
    await tester.ensureVisible(solarToday);
    await tester.pumpAndSettle();
    expect(find.text('12,50 kWh'), findsOneWidget);
    await tester.tap(find.byTooltip('Wallbox').first);
    await tester.pumpAndSettle();
    expect(find.text('Über Huawei EMMA verbunden'), findsOneWidget);
    expect(find.text('Fahrzeug verbunden'), findsOneWidget);
    expect(find.text('0,0 kW'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(find.text('Wallbox suchen'), findsNothing);
    await tester.ensureVisible(find.text('Verbindung ändern'));
    await tester.tap(find.text('Verbindung ändern'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Huawei SCharger').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('go-e Charger · API v2').last);
    await tester.pumpAndSettle();
    expect(find.text('Wallbox suchen'), findsNothing);
    await tester.tap(find.text('Schritt für Schritt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('HTTP API v2'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Über Huawei EMMA verbunden'), findsOneWidget);
    expect(calls, hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'a discovered EMMA connects in one tap and the clock triggers a refresh',
    (tester) async {
      // The result must keep the discovered protocol, and the dashboard clock
      // must count down to the actual automatic reading.
      prepare(tester);
      SharedPreferences.setMockInitialValues({});
      final settings = AppSettings();
      addTearDown(settings.dispose);
      final calls = <HuaweiConnectionMode>[];
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview'),
          child: RctMonitorApp(
            settings: settings,
            discoverEnergy: (_) async* {
              yield (
                device: (address: '192.168.10.3', serial: 'SYNTHETIC-DEMO'),
                connection: const InverterConnection.huawei(
                  unitId: 0,
                  huaweiMode: HuaweiConnectionMode.emma,
                ),
                model: 'Huawei EMMA',
              );
            },
            huaweiRead:
                (
                  address, {
                  port = 502,
                  unitId = 1,
                  mode = HuaweiConnectionMode.automatic,
                }) async {
                  expect((address, port, unitId), ('192.168.10.3', 502, 0));
                  calls.add(mode);
                  return const EnergyReading(
                    serial: 'SYNTHETIC-DEMO',
                    inverterAcWatts: 4500,
                    solarWatts: 4800,
                    homeWatts: 4300,
                    gridWatts: 750,
                    batteryCharge: .74,
                    batteryWatts: -950,
                    details: {
                      'wallboxPresent': 1,
                      'wallboxStatus': 3,
                      'wallboxWatts': 2400,
                      'wallboxSupplyVolts1': 235.5,
                      'wallboxVolts1': 231.5,
                      'wallboxAmps1': 10.1,
                      'solarTodayWh': 18400,
                      'homeTodayWh': 13200,
                      'gridImportTodayWh': 4100,
                      'gridExportTodayWh': 2000,
                      'siteInverterTodayWh': 16400,
                      'siteInverterWatts': 4500,
                    },
                  );
                },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wechselrichter suchen'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('Huawei EMMA'));
      await tester.pumpAndSettle();
      expect(calls, [HuaweiConnectionMode.emma]);
      final overview = find.byType(WallboxOverview);
      expect(
        find.descendant(of: overview, matching: find.text('2,4 kW')),
        findsOneWidget,
      );
      final clock = find.byTooltip('Bis zum nächsten Abruf');
      expect(
        find.descendant(of: clock, matching: find.text('30 s')),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.descendant(of: clock, matching: find.text('29 s')),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 29));
      await tester.pumpAndSettle();
      expect(calls, [HuaweiConnectionMode.emma, HuaweiConnectionMode.emma]);
      await preview(tester, 'emma-dashboard');
      await tester.ensureVisible(overview);
      await tester.tap(overview);
      await tester.pumpAndSettle();
      final phases = find.text('Phasenwerte');
      await tester.ensureVisible(phases);
      await tester.tap(phases);
      await tester.pumpAndSettle();
      expect(find.text('Eingang 235,5 V'), findsOneWidget);
      expect(find.text('Ausgang 231,5 V · 10,1 A'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'a detected direct wallbox uses its reported unit without typing',
    (tester) async {
      prepare(tester);
      SharedPreferences.setMockInitialValues({});
      final calls = <(String, int)>[];
      final monitor = WallboxMonitor(
        read: (address, {port = 502, unitId = 0}) async {
          calls.add((address, unitId));
          return wallbox;
        },
      );
      addTearDown(monitor.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          supportedLocales: const [Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: WallboxPage(
            monitor: monitor,
            discover: (_) async* {
              yield (address: '192.168.10.4', unitId: 255);
            },
          ),
        ),
      );
      await tester.tap(find.text('Wallbox suchen'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('Mögliche Modbus-Wallbox'));
      await tester.pumpAndSettle();
      expect(calls, [('192.168.10.4', 255)]);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  // The guide must be reachable from the real setup and return to it.
  testWidgets('adding Huawei after RCT starts with a Modbus port', (
    tester,
  ) async {
    prepare(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(RctMonitorApp(read: (_) async => energy));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final item = find.text(label).last;
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tap('IP-Adresse eingeben');
    await tester.enterText(find.byType(EditableText), '192.168.10.8');
    await tap('Verbinden und speichern');
    await tap('Wechselrichter hinzufügen');
    await tap('RCT Power');
    await tap('Huawei SUN2000');
    final fields = find.byType(EditableText);
    expect(tester.widget<EditableText>(fields.at(1)).controller.text, '502');
    expect(tester.widget<EditableText>(fields.first).controller.text, isEmpty);
  });

  testWidgets('Huawei guide navigates all steps and returns to setup', (
    tester,
  ) async {
    prepare(tester, width: 360, scale: 2);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const RctMonitorApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('RCT Power'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Huawei SUN2000').last);
    await tester.pumpAndSettle();
    final guide = find.text('Huawei Schritt für Schritt');
    await tester.ensureVisible(guide);
    await tester.tap(guide);
    await tester.pumpAndSettle();
    expect(find.textContaining('Geräteinbetriebnahme'), findsOneWidget);
    expect(find.text('Schritt 1 / 4'), findsOneWidget);

    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Port und Freigabe prüfen'), findsOneWidget);
    await tester.tap(find.text('Zurück'));
    await tester.pumpAndSettle();
    expect(find.text('Schritt 1 / 4'), findsOneWidget);

    for (var step = 2; step <= 4; step++) {
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Schritt $step / 4'), findsOneWidget);
    }
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(guide, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wallbox connects independently and shows phase values', (
    tester,
  ) async {
    prepare(tester);
    SharedPreferences.setMockInitialValues({});
    final calls = <(String, int, int)>[];
    await tester.pumpWidget(
      RctMonitorApp(
        wallboxRead: (address, {port = 502, unitId = 0}) async {
          calls.add((address, port, unitId));
          return wallbox;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Wallbox verbinden').first);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
    await tester.tap(find.text('Erweitert'));
    await tester.pumpAndSettle();
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), '999.0.0.1');
    final save = find.text('Verbinden und speichern');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final warning = find.text('Bitte eine IP-Adresse im Heimnetz eingeben.');
    expect(warning, findsOneWidget);
    await tester.enterText(fields.at(0), '192.168.10.4');
    await tester.pumpAndSettle();
    expect(warning, findsNothing);
    expect(calls, isEmpty);
    await tester.enterText(fields.at(2), '255');
    final connect = find.text('Verbinden und speichern');
    await tester.ensureVisible(connect);
    await tester.tap(connect);
    await tester.pumpAndSettle();
    expect(calls, [('192.168.10.4', 502, 255)]);
    expect(find.text('Anlage einrichten'), findsOneWidget);
    expect(find.text('11,0 kW'), findsOneWidget);
    final phases = find.text('Phasenwerte');
    await tester.ensureVisible(phases);
    await tester.tap(phases);
    await tester.pumpAndSettle();
    expect(find.text('230,0 V · 16,0 A'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final dark in [false, true]) {
    testWidgets(
      'overview and wallbox render in ${dark ? 'dark' : 'light'} mode',
      (tester) async {
        prepare(tester);
        SharedPreferences.setMockInitialValues({
          'inverter': ['192.168.10.3', 'SYNTHETIC-DEMO'],
          'wallboxConnectionV1': jsonEncode({
            'address': '192.168.10.4',
            'port': 502,
            'unitId': 0,
          }),
        });
        final settings = AppSettings();
        addTearDown(settings.dispose);
        await settings.update({'theme': dark ? 'dark' : 'light'});
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('preview'),
            child: RctMonitorApp(
              settings: settings,
              read: (_) async => energy,
              wallboxRead: (_, {port = 502, unitId = 0}) async => wallbox,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('AC-Ertrag heute'), findsOneWidget);
        expect(find.text('18,4 kWh'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await preview(tester, 'overview-${dark ? 'dark' : 'light'}');
        await tester.ensureVisible(find.byType(WallboxCard));
        await tester.pumpAndSettle();
        await preview(tester, 'wallbox-${dark ? 'dark' : 'light'}');
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('large-text narrow dashboard and wallbox stay readable', (
    tester,
  ) async {
    prepare(tester, width: 360, scale: 2);
    SharedPreferences.setMockInitialValues({
      'inverter': ['192.168.10.3', 'SYNTHETIC-DEMO'],
    });
    await tester.pumpWidget(RctMonitorApp(read: (_) async => energy));
    await tester.pumpAndSettle();
    expect(find.text('Deine Energie'), findsOneWidget);
    await tester.ensureVisible(find.byType(WallboxOverview));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
