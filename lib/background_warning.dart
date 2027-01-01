import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import 'background_help.dart';
import 'background_sampling.dart';
import 'home_wifi.dart';
import 'monitor.dart';
import 'ui_text.dart';

typedef BackgroundState = ({
  bool locationAlways,
  bool preciseLocation,
  bool locationOn,
  bool batteryRestricted,
  HomeWifi? wifi,
});

typedef BackgroundStateReader = Future<BackgroundState?> Function();

enum BackgroundIssue {
  permission(
    'Standortfreigabe fehlt',
    'Die Hintergrundmessung braucht den genauen Standort mit „Immer zulassen“. Tippe für Hilfe.',
  ),
  locationOff(
    'Standort ist ausgeschaltet',
    'Android verrät der App den WLAN-Namen nicht. Die Hintergrundmessung fällt aus. Tippe für Hilfe.',
  ),
  battery(
    'Akkunutzung ist eingeschränkt',
    'Android kann Hintergrundmessungen verhindern. Tippe für Hilfe.',
  ),
  accessPoint(
    'Zugangspunkt nicht bestätigt',
    'Der WLAN-Name passt zu deinem Heim-WLAN, aber hier wird nicht im Hintergrund gemessen. Bist du zu Hause, füge diesen Zugangspunkt hinzu.',
  );

  const BackgroundIssue(this.title, this.detail);

  final String title;
  final String detail;
}

/// Reads the current state without asking the user for anything.
Future<BackgroundState?> readBackgroundState() async {
  if (!Platform.isAndroid) return null;
  const channel = MethodChannel('rct_monitor/background');
  final limits = await channel.invokeMapMethod<String, bool>('limits');
  return (
    locationAlways: await Permission.locationAlways.isGranted,
    preciseLocation: limits?['preciseLocation'] ?? true,
    locationOn: await Permission.location.serviceStatus.isEnabled,
    batteryRestricted: limits?['batteryRestricted'] ?? false,
    wifi: await currentHomeWifi(),
  );
}

BackgroundIssue? findBackgroundIssue(
  BackgroundState state,
  Set<HomeWifi> approved,
) {
  if (!state.locationAlways || !state.preciseLocation) {
    return BackgroundIssue.permission;
  }
  if (!state.locationOn) return BackgroundIssue.locationOff;
  if (state.batteryRestricted) return BackgroundIssue.battery;
  final wifi = state.wifi;
  // Another network name means the phone is away, which needs no warning.
  return wifi != null &&
          !approved.contains(wifi) &&
          approved.any((point) => point.name == wifi.name)
      ? BackgroundIssue.accessPoint
      : null;
}

/// Shows why background sampling currently cannot record, if it is enabled.
class BackgroundWarning extends StatefulWidget {
  const BackgroundWarning({
    super.key,
    required this.monitor,
    required this.onAddAccessPoint,
    this.readState = readBackgroundState,
  });

  final Monitor monitor;
  final VoidCallback? onAddAccessPoint;
  final BackgroundStateReader readState;

  @override
  State<BackgroundWarning> createState() => _BackgroundWarningState();
}

class _BackgroundWarningState extends State<BackgroundWarning> {
  late final AppLifecycleListener _lifecycle;
  BackgroundIssue? _issue;
  Object? _checked;
  int _check = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_update()));
    widget.monitor.addListener(_monitorChanged);
    _monitorChanged();
  }

  @override
  void dispose() {
    widget.monitor.removeListener(_monitorChanged);
    _lifecycle.dispose();
    super.dispose();
  }

  void _monitorChanged() {
    final monitor = widget.monitor;
    if (monitor.busy) return;
    // Check once per reading, failed refresh or settings change.
    final current = (
      monitor.serial,
      monitor.backgroundSampling,
      monitor.homeWifi.length,
      monitor.reading,
      monitor.error,
    );
    if (current == _checked) return;
    _checked = current;
    unawaited(_update());
  }

  Future<void> _update() async {
    final check = ++_check;
    final monitor = widget.monitor;
    BackgroundIssue? issue;
    if (monitor.backgroundSampling) {
      try {
        final state = await widget.readState();
        if (state != null) issue = findBackgroundIssue(state, monitor.homeWifi);
      } on Exception {
        // An unreadable state is unknown, so it must not raise a warning.
      }
    }
    if (!mounted || check != _check || issue == _issue) return;
    setState(() => _issue = issue);
  }

  @override
  Widget build(BuildContext context) {
    final issue = _issue;
    if (issue == null || !widget.monitor.backgroundSampling) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 12),
        color: colors.errorContainer,
        child: ListTile(
          textColor: colors.onErrorContainer,
          iconColor: colors.onErrorContainer,
          leading: const Icon(Icons.warning_amber_outlined),
          title: AppText(issue.title),
          subtitle: AppText(issue.detail),
          trailing: const Icon(Icons.chevron_right),
          onTap: issue == BackgroundIssue.accessPoint
              ? widget.onAddAccessPoint
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BackgroundHelpPage(),
                  ),
                ),
        ),
      ),
    );
  }
}
