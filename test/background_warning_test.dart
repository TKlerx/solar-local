import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rct_monitor/app_settings.dart';
import 'package:rct_monitor/background_help.dart';
import 'package:rct_monitor/background_warning.dart';
import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/home_wifi.dart';
import 'package:rct_monitor/main.dart';
import 'package:rct_monitor/monitor.dart';
import 'package:rct_monitor/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const home = (name: 'Home', accessPoint: '02:11:22:33:44:55');
const mesh = (name: 'Home', accessPoint: '02:11:22:33:44:56');
const away = (name: 'Cafe', accessPoint: '02:11:22:33:44:57');
const energy = EnergyReading(
  serial: 'SYNTHETIC',
  inverterAcWatts: 1,
  solarWatts: 1,
  gridWatts: 0,
  homeWatts: 1,
);

BackgroundState state({
  bool always = true,
  bool precise = true,
  bool locationOn = true,
  bool restricted = false,
  HomeWifi? wifi = home,
}) => (
  locationAlways: always,
  preciseLocation: precise,
  locationOn: locationOn,
  batteryRestricted: restricted,
  wifi: wifi,
);

Future<Monitor> sampling({bool enabled = true}) async {
  SharedPreferences.setMockInitialValues({
    'inverter': ['192.168.10.8', energy.serial],
  });
  final monitor = Monitor((_) async => energy);
  await monitor.restoreSetup();
  const device = (address: '192.168.10.8', serial: 'SYNTHETIC');
  expect(await monitor.setHomeWifi(device, {home}, enabled: enabled), isTrue);
  return monitor;
}

void main() {
  // Risk: a silent permission or access point problem stops recording, while
  // false warnings away from home would train users to ignore them.
  test('only real recording problems are reported', () {
    for (final (current, expected) in [
      (state(), null),
      (state(wifi: away), null),
      (state(wifi: null), null),
      (state(wifi: mesh), BackgroundIssue.accessPoint),
      (state(always: false, wifi: null), BackgroundIssue.permission),
      (state(precise: false, wifi: null), BackgroundIssue.permission),
      (state(locationOn: false, wifi: null), BackgroundIssue.locationOff),
      (state(restricted: true), BackgroundIssue.battery),
    ]) {
      expect(findBackgroundIssue(current, {home}), expected);
    }
    expect(findBackgroundIssue(state(wifi: mesh), {home, mesh}), isNull);
  });

  testWidgets('warning follows resume, approval and disabled sampling', (
    tester,
  ) async {
    final monitor = await sampling();
    addTearDown(monitor.dispose);
    var current = state(always: false, wifi: null);
    var added = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: BackgroundWarning(
            monitor: monitor,
            readState: () async => current,
            onAddAccessPoint: () => added++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Standortfreigabe fehlt'));
    await tester.pumpAndSettle();
    expect(find.byType(BackgroundHelpPage), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Returning from Android settings must refresh the warning.
    current = state(wifi: mesh);
    for (final lifecycle in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(lifecycle);
    }
    await tester.pumpAndSettle();
    expect(find.text('Standortfreigabe fehlt'), findsNothing);
    await tester.tap(find.text('Zugangspunkt nicht bestätigt'));
    expect(added, 1);

    const device = (address: '192.168.10.8', serial: 'SYNTHETIC');
    await monitor.setHomeWifi(device, {home, mesh}, enabled: true);
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);

    current = state(always: false, wifi: null);
    await monitor.setHomeWifi(device, {home}, enabled: true);
    await tester.pumpAndSettle();
    expect(find.text('Standortfreigabe fehlt'), findsOneWidget);
    await monitor.setHomeWifi(device, {home}, enabled: false);
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('an unreadable state raises no warning', (tester) async {
    final monitor = await sampling();
    addTearDown(monitor.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: BackgroundWarning(
          monitor: monitor,
          readState: () async => throw const FormatException(),
          onAddAccessPoint: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('the dashboard warning leads to settings at large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1100);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    (await sampling()).dispose();
    final settings = AppSettings();
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      RctMonitorApp(
        read: (_) async => energy,
        settings: settings,
        readBackground: () async => state(wifi: mesh),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final warning = find.text('Zugangspunkt nicht bestätigt');
    expect(warning, findsOneWidget);
    await tester.ensureVisible(warning);
    await tester.pump();
    await tester.tap(warning);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SettingsPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
