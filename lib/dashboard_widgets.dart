import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'energy_reading.dart';
import 'energy_palette.dart';
import 'energy_series.dart';
import 'ui_text.dart';
import 'wallbox_monitor.dart';

class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    super.key,
    required this.sample,
    required this.live,
    required this.label,
    required this.error,
    required this.countdown,
  });

  final EnergySample? sample;
  final bool live;
  final String label;
  final String? error;
  final ValueListenable<int?> countdown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final failed = error != null;
    final statusColor = failed
        ? colors.error
        : live
        ? EnergyAccent.battery.of(context)
        : colors.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          'Deine Energie',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        AppText(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (failed)
              AppText(
                'Offline',
                style: theme.textTheme.labelLarge?.copyWith(color: statusColor),
              ),
            AppText(
              live && !failed
                  ? 'Live'
                  : sample != null
                  ? 'Letzter Stand'
                  : 'Noch kein Messwert',
              style: theme.textTheme.labelLarge?.copyWith(color: statusColor),
            ),
            ValueListenableBuilder<int?>(
              valueListenable: countdown,
              builder: (context, seconds, _) {
                if (seconds == null) return const SizedBox.shrink();
                return Tooltip(
                  message: context.tr('Bis zum nächsten Abruf'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.schedule, size: 15, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        '$seconds s',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        if (sample case final reading?) ...[
          const SizedBox(height: 3),
          Text(
            '${context.tr('Letzter erfolgreicher Abruf')} · '
            '${context.readingTime(reading.time)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: failed ? colors.error : colors.onSurfaceVariant,
            ),
          ),
        ],
        if (error case final problem?) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Container(
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: colors.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: colors.onErrorContainer),
                      child: AppText(problem),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class DashboardSummary extends StatefulWidget {
  const DashboardSummary({super.key, required this.reading, this.onSeries});
  final EnergyReading? reading;
  final ValueChanged<EnergySeries>? onSeries;

  @override
  State<DashboardSummary> createState() => _DashboardSummaryState();
}

class _DashboardSummaryState extends State<DashboardSummary> {
  static const _estimates = {
    EnergySeries.selfConsumption:
        'Erzeugung abzüglich Einspeisung, geteilt durch Erzeugung. Speicherentladung ins Netz und Umwandlungsverluste können die Schätzung verfälschen.',
    EnergySeries.selfSufficiency:
        'Verbrauch abzüglich Netzbezug, geteilt durch Verbrauch. Netzladung kann die Schätzung senken. Auch 100 % schließen Netzstrom aus dem Speicher von Vortagen nicht aus.',
  };

  void _explain(EnergySeries series) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: AppText(series.label),
        content: AppText(_estimates[series]!),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // Keep the card layout during partial reads, never the previous values.
  final _counters = <String>{};
  bool _battery = false;
  String? _serial;

  @override
  void initState() {
    super.initState();
    _observe();
  }

  @override
  void didUpdateWidget(DashboardSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    _observe();
  }

  void _observe() {
    final reading = widget.reading;
    if (reading == null) return;
    if (_serial != reading.serial) {
      _serial = reading.serial;
      _counters.clear();
      _battery = false;
    }
    _counters.addAll(
      reading.details.keys.where((key) => key.endsWith('TodayWh')),
    );
    if (reading.batteryCharge != null || (reading.batteryCount ?? 0) > 0) {
      _battery = true;
    } else if (reading.batteryCount == 0) {
      _battery = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reading = widget.reading;
    final onSeries = widget.onSeries;
    final data = reading?.details;
    final siteYield = _counters.contains('siteInverterTodayWh');
    final siteAc = data?['siteInverterTodayWh'];
    final sitePv = data?['solarTodayWh'];
    String value(num? number, String unit, {int decimals = 2, num scale = 1}) =>
        number == null
        ? '—'
        : '${context.number(number * scale, decimals: decimals)} $unit';
    final items = [
      (
        'Solarleistung',
        value(reading?.solarWatts, 'kW', scale: .001),
        Icons.wb_sunny_outlined,
        EnergySeries.solar,
        EnergyAccent.solar,
      ),
      if (_battery)
        (
          reading?.atDischargeLimit == true ? 'Batterie · Reserve' : 'Batterie',
          value(reading?.batteryCharge, '%', decimals: 0, scale: 100),
          Icons.battery_std_outlined,
          EnergySeries.charge,
          EnergyAccent.battery,
        ),
      if (siteYield || _counters.contains('inverterTodayWh'))
        (
          siteYield ? 'Wechselrichterertrag heute' : 'AC-Ertrag heute',
          value(
            siteYield ? siteAc : data?['inverterTodayWh'],
            'kWh',
            scale: .001,
          ),
          Icons.bolt_outlined,
          null,
          EnergyAccent.solar,
        ),
      for (final (label, key, icon, series, accent) in const [
        (
          'PV-Erzeugung heute',
          'solarTodayWh',
          Icons.wb_sunny_outlined,
          EnergySeries.solarToday,
          EnergyAccent.solar,
        ),
        (
          'Stromverbrauch heute',
          'homeTodayWh',
          Icons.home_outlined,
          EnergySeries.homeToday,
          EnergyAccent.home,
        ),
        (
          'Netzbezug heute',
          'gridImportTodayWh',
          Icons.south_west,
          EnergySeries.gridImportToday,
          EnergyAccent.grid,
        ),
        (
          'Einspeisung heute',
          'gridExportTodayWh',
          Icons.north_east,
          EnergySeries.gridExportToday,
          EnergyAccent.grid,
        ),
      ])
        if (_counters.contains(key))
          (
            siteYield && series == EnergySeries.solarToday
                ? 'EMMA-PV-Ertrag heute'
                : label,
            value(data?[key], 'kWh', scale: .001),
            icon,
            series,
            accent,
          ),
      if (reading != null)
        for (final series in _estimates.keys)
          if (series.value(reading) case final percent?)
            (
              series.label,
              value(percent, '%', decimals: series.decimals),
              Icons.info_outline,
              series,
              series == EnergySeries.selfConsumption
                  ? EnergyAccent.solar
                  : EnergyAccent.home,
            ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = (constraints.maxWidth / (146 * scale))
                .floor()
                .clamp(1, 3);
            const gap = 8.0;
            final width =
                (constraints.maxWidth - (columns - 1) * gap) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (label, display, icon, series, accent) in items)
                  SizedBox(
                    width: width,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: series != null && _estimates.containsKey(series)
                            ? () => _explain(series)
                            : series != null && onSeries != null
                            ? () => onSeries(series)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(icon, color: accent.of(context), size: 20),
                              const SizedBox(height: 6),
                              AppText(label, style: theme.textTheme.bodySmall),
                              const SizedBox(height: 3),
                              Text(
                                display,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: accent.of(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (siteAc != null && sitePv != null) ...[
          const SizedBox(height: 8),
          AppText(
            siteAc > sitePv && data?['batteryDischargedTodayWh'] == 0
                ? 'EMMA meldet heute keine Batterieentladung. Die beiden Ertragszähler erklären die Differenz nicht und zeigen keinen Wirkungsgrad.'
                : 'EMMA zählt Wechselrichter- und PV-Ertrag getrennt. Ihr Verhältnis ist kein Wirkungsgrad.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class WallboxOverview extends StatelessWidget {
  const WallboxOverview({
    super.key,
    required this.monitor,
    required this.sample,
    required this.live,
    required this.onTap,
  });

  final WallboxMonitor monitor;
  final EnergySample? sample;
  final bool live;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: monitor,
    builder: (context, _) {
      final details = sample?.energy.details ?? const <String, num>{};
      final direct = monitor.connection != null;
      final viaEmma = !direct && details['wallboxPresent'] == 1;
      final watts = viaEmma ? details['wallboxWatts'] : monitor.reading?.watts;
      final stale = viaEmma ? !live : monitor.error != null;
      final accent = EnergyAccent.wallbox.of(context);
      return Material(
        borderRadius: BorderRadius.circular(15),
        color: Theme.of(context).colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(Icons.ev_station_outlined, color: accent),
          title: AppText('Wallbox', style: TextStyle(color: accent)),
          subtitle: AppText(
            stale
                ? 'Letzter bekannter Messwert'
                : viaEmma
                ? _chargerStatus(details['wallboxStatus']) ??
                      'Über Huawei EMMA verbunden'
                : direct
                ? 'Direkt verbunden'
                : 'Wallbox suchen',
          ),
          trailing: watts == null
              ? const Icon(Icons.chevron_right)
              : Text(
                  '${context.number(watts / 1000, decimals: 1)} kW',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
          onTap: onTap,
        ),
      );
    },
  );
}

class WallboxCard extends StatelessWidget {
  const WallboxCard({
    super.key,
    required this.monitor,
    this.onConfigure,
    this.siteSample,
    this.siteLive = false,
    this.refreshSite,
  });
  final WallboxMonitor monitor;
  final VoidCallback? onConfigure;
  final EnergySample? siteSample;
  final bool siteLive;
  final Future<void> Function()? refreshSite;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: monitor,
    builder: (context, _) {
      final theme = Theme.of(context);
      final details = siteSample?.energy.details ?? const <String, num>{};
      final direct = monitor.connection != null;
      final viaEmma = !direct && details['wallboxPresent'] == 1;
      final watts = viaEmma ? details['wallboxWatts'] : monitor.reading?.watts;
      final configured = direct || viaEmma;
      final stale = viaEmma
          ? !siteLive
          : monitor.error != null || monitor.reading == null;
      final lastSuccess = viaEmma ? siteSample?.time : monitor.lastSuccess;
      final status = viaEmma ? _chargerStatus(details['wallboxStatus']) : null;
      final total = viaEmma ? details['wallboxTotalWh'] : null;
      final temperature = viaEmma ? details['wallboxTemperature'] : null;
      final volts = viaEmma
          ? [
              for (var index = 1; index <= 3; index++)
                details['wallboxVolts$index'],
            ]
          : monitor.reading?.volts;
      final amps = viaEmma
          ? [
              for (var index = 1; index <= 3; index++)
                details['wallboxAmps$index'],
            ]
          : monitor.reading?.amps;
      final supplyVolts = [
        for (var index = 1; index <= 3; index++)
          viaEmma ? details['wallboxSupplyVolts$index'] : null,
      ];
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.ev_station_outlined,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText('Wallbox', style: theme.textTheme.titleLarge),
                        AppText(
                          viaEmma
                              ? 'Huawei SCharger über EMMA'
                              : configured
                              ? monitor.connection!.model.label
                              : 'Nicht verbunden',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  if (onConfigure != null)
                    IconButton(
                      onPressed: monitor.busy ? null : onConfigure,
                      tooltip: context.tr(
                        configured ? 'Wallbox' : 'Wallbox verbinden',
                      ),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (configured) ...[
                Text(
                  watts == null
                      ? '—'
                      : '${context.number(watts / 1000, decimals: 1)} kW',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: EnergyAccent.wallbox.of(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AppText(
                  stale
                      ? 'Letzter bekannter Messwert'
                      : status ??
                            (watts == null
                                ? 'Ladeleistung unbekannt'
                                : watts > 0
                                ? 'Ladevorgang aktiv'
                                : 'Keine Ladeleistung'),
                ),
                if (lastSuccess case final time?)
                  Text(
                    context.readingTime(time),
                    style: theme.textTheme.bodySmall,
                  ),
                if (total != null)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const AppText('Insgesamt geladen'),
                    trailing: Text(
                      '${context.number(total / 1000, decimals: 2)} kWh',
                    ),
                  ),
                if (temperature != null)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const AppText('Wallbox-Temperatur'),
                    trailing: Text(
                      '${context.number(temperature, decimals: 1)} °C',
                    ),
                  ),
                if (volts != null && amps != null)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const AppText('Phasenwerte'),
                    children: [
                      for (var index = 0; index < 3; index++)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('L${index + 1}'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (supplyVolts[index] case final supply?)
                                Text(
                                  '${context.tr('Eingang')} ${context.number(supply, decimals: 1)} V',
                                ),
                              Text(
                                '${viaEmma ? '${context.tr('Ausgang')} ' : ''}'
                                '${volts[index] == null ? '—' : context.number(volts[index]!, decimals: 1)} V · ${amps[index] == null ? '—' : context.number(amps[index]!, decimals: 1)} A',
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                if (direct && monitor.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: AppText(monitor.error!),
                  ),
                TextButton.icon(
                  onPressed: monitor.busy
                      ? null
                      : (viaEmma ? refreshSite : monitor.refresh),
                  icon: const Icon(Icons.refresh),
                  label: const AppText('Wallbox aktualisieren'),
                ),
              ] else ...[
                const AppText(
                  'Ladeleistung und Phasenwerte direkt aus deiner Wallbox.',
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onConfigure,
                  icon: const Icon(Icons.add_link),
                  label: const AppText('Wallbox verbinden'),
                ),
              ],
              if (monitor.busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      );
    },
  );
}

String? _chargerStatus(num? code) => switch (code) {
  0 => 'Bereit',
  1 => 'Fahrzeug verbunden',
  2 || 6 || 10 => 'Wartet auf Ladestart',
  3 || 11 => 'Ladevorgang aktiv',
  4 => 'Ladevorgang beendet',
  5 || 9 => 'Wallbox meldet eine Störung',
  7 => 'Wallbox wird aktualisiert',
  8 => 'Ladevorgang startet',
  _ => null,
};
