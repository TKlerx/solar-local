import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rct_monitor/energy_flow_diagram.dart';
import 'package:rct_monitor/energy_reading.dart';

void main() {
  testWidgets('RCT import points right and charging down even when static', (
    tester,
  ) async {
    for (final (live, reduced) in [
      (true, false),
      (false, false),
      (true, true),
    ]) {
      await _show(
        tester,
        grid: 1200,
        battery: -2200,
        solar: 4820,
        live: live,
        reduced: reduced,
      );
      expect(find.text('Bezug'), findsOneWidget);
      expect(find.text('1,20 kW'), findsOneWidget);
      expect(find.text('Lädt · 2,20 kW'), findsOneWidget);
      expect(find.text('78 %'), findsOneWidget);
      expect(tester.hasRunningAnimations, live && !reduced);
      _expectArrows(
        tester,
        grid: AxisDirection.right,
        battery: AxisDirection.down,
        solar: true,
      );
    }
  });

  testWidgets(
    'RCT export points left and discharge up across the kW boundary',
    (tester) async {
      await _show(tester, grid: -999.49, battery: 999.5);
      expect(find.text('Einspeisung'), findsOneWidget);
      expect(find.text('999 W'), findsOneWidget);
      expect(find.text('Entlädt · 1,00 kW'), findsOneWidget);
      _expectArrows(
        tester,
        grid: AxisDirection.left,
        battery: AxisDirection.up,
      );
      await _show(tester, grid: 999.5, battery: -999.49);
      expect(find.text('1,00 kW'), findsOneWidget);
      expect(find.text('Lädt · 999 W'), findsOneWidget);
      _expectArrows(
        tester,
        grid: AxisDirection.right,
        battery: AxisDirection.down,
      );
    },
  );

  testWidgets('half a watt activates only the measured RCT link', (
    tester,
  ) async {
    for (final sign in [-1.0, 1.0]) {
      await _show(tester, grid: sign * .5, battery: sign * .49);
      expect(find.text('1 W'), findsOneWidget);
      expect(find.text(sign > 0 ? 'Bezug' : 'Einspeisung'), findsOneWidget);
      expect(find.text('Ruht'), findsOneWidget);
      _expectArrows(
        tester,
        grid: sign > 0 ? AxisDirection.right : AxisDirection.left,
      );
      await _show(tester, grid: sign * .49, battery: sign * .5);
      expect(find.text('0 W'), findsOneWidget);
      expect(find.text('Kein Austausch'), findsOneWidget);
      expect(
        find.text(sign > 0 ? 'Entlädt · 1 W' : 'Lädt · 1 W'),
        findsOneWidget,
      );
      _expectArrows(
        tester,
        battery: sign > 0 ? AxisDirection.up : AxisDirection.down,
      );
    }
  });

  testWidgets('a measured SOC rules out a no-battery claim', (tester) async {
    await _show(tester, count: 0, charge: 0);
    expect(find.text('0 %'), findsOneWidget);
    expect(find.text('Kein Speicher'), findsNothing);
  });

  testWidgets('idle, full, missing and absent RCT readings stay distinct', (
    tester,
  ) async {
    await _show(tester, grid: 0, battery: 0);
    expect(find.text('Kein Austausch'), findsOneWidget);
    expect(find.text('Ruht'), findsOneWidget);
    _expectArrows(tester);
    await _show(tester, grid: 0, battery: 0, charge: 1);
    expect(find.text('100 %'), findsOneWidget);
    expect(find.text('Voll'), findsOneWidget);
    _expectArrows(tester);
    for (final count in [null, 0]) {
      await _show(tester, count: count, charge: null);
      expect(find.text('—'), findsNWidgets(4));
      expect(
        find.text('Kein Speicher'),
        count == 0 ? findsOneWidget : findsNothing,
      );
      for (final status in [
        'Kein Austausch',
        'Bezug',
        'Einspeisung',
        'Ruht',
        'Voll',
        'Lädt',
        'Entlädt',
      ]) {
        expect(find.textContaining(status), findsNothing);
      }
      _expectArrows(tester);
      expect(tester.hasRunningAnimations, isFalse);
    }
  });
}

Future<void> _show(
  WidgetTester tester, {
  double? grid,
  double? battery,
  double? solar,
  double? charge = .78,
  int? count = 1,
  bool live = true,
  bool reduced = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('de'),
      supportedLocales: const [Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: SizedBox(
            width: 420,
            child: EnergyFlowDiagram(
              live: live,
              reading: EnergyReading(
                serial: 'RCT-test',
                inverterAcWatts: 0,
                gridWatts: grid,
                batteryWatts: battery,
                batteryCharge: charge,
                batteryCount: count,
                solarWatts: solar,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

// Group the two diagonal strokes by their shared tip. Dashed links are axial.
void _expectArrows(
  WidgetTester tester, {
  AxisDirection? grid,
  AxisDirection? battery,
  bool solar = false,
}) {
  final chart = find.byKey(const ValueKey('energy-flow-painter'));
  final size = tester.getSize(chart);
  final center = size.center(Offset.zero);
  final canvas = TestRecordingCanvas();
  tester.widget<CustomPaint>(chart).painter!.paint(canvas, size);
  final tails = <Offset, List<Offset>>{};
  for (final call in canvas.invocations) {
    if (call.invocation.memberName != #drawLine) continue;
    final [Offset start, Offset tip, _] = call.invocation.positionalArguments;
    if (start.dx != tip.dx && start.dy != tip.dy) {
      (tails[tip] ??= []).add(start);
    }
  }
  final expected = {
    'grid': ?grid,
    'battery': ?battery,
    if (solar) 'solar': AxisDirection.down,
  };
  expect(tails, hasLength(expected.length));
  for (final MapEntry(key: tip, value: ends) in tails.entries) {
    expect(ends, hasLength(2));
    final link = tip.dx < center.dx
        ? 'grid'
        : tip.dy > center.dy
        ? 'battery'
        : 'solar';
    final direction = expected.remove(link);
    expect(direction, isNotNull, reason: 'Unexpected arrow at $tip');
    final horizontal = link == 'grid';
    expect(horizontal ? tip.dy : tip.dx, horizontal ? center.dy : center.dx);
    final offsets = ends.map((end) => tip - end);
    expect(
      offsets.map((d) => horizontal ? d.dy.sign : d.dx.sign),
      unorderedEquals([-1, 1]),
    );
    final positive =
        direction == AxisDirection.right || direction == AxisDirection.down;
    expect(
      offsets.map((d) => horizontal ? d.dx : d.dy),
      everyElement(positive ? greaterThan(0) : lessThan(0)),
      reason: '$link must point $direction',
    );
  }
}
