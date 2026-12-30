import 'dart:async';
import 'package:material_ui/material_ui.dart';

import 'dashboard_widgets.dart';
import 'inverter_discovery.dart';
import 'monitor.dart';
import 'ui_text.dart';
import 'wallbox_adapters.dart';
import 'wallbox_guide.dart';
import 'wallbox_monitor.dart';

class WallboxPage extends StatelessWidget {
  const WallboxPage({
    super.key,
    required this.monitor,
    this.site,
    this.discover = discoverWallboxes,
  });
  final WallboxMonitor monitor;
  final Monitor? site;
  final WallboxDiscovery discover;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([monitor, site]),
    builder: (context, _) {
      final config = monitor.connection;
      final sample = site?.reading;
      final hasEmma = sample?.energy.details['wallboxPresent'] == 1;
      if (config == null && !hasEmma) {
        return _Setup(monitor: monitor, discover: discover);
      }
      final live = config == null
          ? site?.live == true
          : monitor.reading != null && monitor.error == null;
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        appBar: AppBar(title: const AppText('Wallbox')),
        body: _Content(
          children: [
            Card(
              color: live ? colors.primaryContainer : colors.errorContainer,
              margin: EdgeInsets.zero,
              child: ListTile(
                textColor: live
                    ? colors.onPrimaryContainer
                    : colors.onErrorContainer,
                iconColor: live
                    ? colors.onPrimaryContainer
                    : colors.onErrorContainer,
                leading: Icon(
                  live ? Icons.check_circle_outline : Icons.cloud_off_outlined,
                ),
                title: AppText(
                  live
                      ? (config == null
                            ? 'Über Huawei EMMA verbunden'
                            : 'Direkt verbunden')
                      : 'Offline',
                ),
                subtitle: config == null
                    ? AppText(
                        live
                            ? 'Automatisch erkannt · Keine Einrichtung nötig'
                            : 'Prüfe die Verbindung zu EMMA im Heim-WLAN.',
                      )
                    : Text('${config.address} · Port ${config.port}'),
              ),
            ),
            const SizedBox(height: 16),
            WallboxCard(
              monitor: monitor,
              siteSample: sample,
              siteLive: live,
              refreshSite: site?.busy == true
                  ? null
                  : () async {
                      await site?.refresh();
                    },
            ),
            const SizedBox(height: 16),
            WallboxGuide(
              model: config?.model ?? WallboxModel.huawei,
              emma: config == null,
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: monitor.busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _Setup(
                          monitor: monitor,
                          discover: discover,
                          changing: true,
                        ),
                      ),
                    ),
              icon: const Icon(Icons.swap_horiz),
              label: const AppText('Verbindung ändern'),
            ),
            if (config != null)
              TextButton(
                onPressed: monitor.busy
                    ? null
                    : () => _disconnect(context, hasEmma),
                child: AppText(
                  hasEmma ? 'Wieder über EMMA lesen' : 'Wallbox trennen',
                ),
              ),
          ],
        ),
      );
    },
  );

  Future<void> _disconnect(BuildContext context, bool fallback) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Direkte Verbindung entfernen?'),
        content: AppText(
          fallback
              ? 'Die App liest die Wallbox wieder über EMMA. Der Ladevorgang läuft unverändert weiter.'
              : 'Nur das lokale Profil wird entfernt. Der Ladevorgang läuft unverändert weiter.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Entfernen'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await monitor.disconnect();
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText('Wallbox konnte nicht entfernt werden.'),
          ),
        );
      }
    }
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class _Setup extends StatefulWidget {
  const _Setup({
    required this.monitor,
    required this.discover,
    this.changing = false,
  });
  final WallboxMonitor monitor;
  final WallboxDiscovery discover;
  final bool changing;
  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late WallboxModel _model =
      widget.monitor.connection?.model ?? WallboxModel.huawei;
  String? _error;
  Future<void> _changeModel(WallboxModel? model) async {
    if (model == null || model == _model) return;
    await _cancelSearch();
    if (!mounted) return;
    setState(() {
      _model = model;
      _found.clear();
      _searchMessage = null;
      _error = null;
      _unit.text = '${model.unit}';
      _port.text = '${model.port}';
      _address.clear();
    });
  }

  final _form = GlobalKey<FormState>();
  StreamSubscription<DiscoveredWallbox>? _search;
  final _found = <DiscoveredWallbox>{};
  String? _searchMessage;
  late final _address = TextEditingController(
    text: widget.monitor.connection?.address ?? '',
  );
  late final _port = TextEditingController(
    text: '${widget.monitor.connection?.port ?? 502}',
  );
  late final _unit = TextEditingController(
    text: '${widget.monitor.connection?.unitId ?? 0}',
  );
  Future<void> _connect() async {
    if (!_form.currentState!.validate()) return;
    final port = int.tryParse(_port.text);
    final unit = int.tryParse(_unit.text);
    if (port == null ||
        port < 1 ||
        port > 65535 ||
        unit == null ||
        unit < 0 ||
        (unit > 247 && unit != 255)) {
      setState(
        () => _error = 'Prüfe Port und Geräteadresse unter „Erweitert“.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    await _select(
      WallboxConnection(
        address: _address.text.trim(),
        model: _model,
        port: port,
        unitId: unit,
      ),
    );
  }

  Future<void> _select(WallboxConnection connection) async {
    await _cancelSearch();
    if (!mounted) return;
    final nav = Navigator.of(context);
    setState(() => _error = null);
    final connected = await widget.monitor.connect(connection);
    if (!mounted) return;
    if (connected) {
      await nav.maybePop();
    } else {
      setState(() => _error = widget.monitor.setupError);
    }
  }

  Future<void> _cancelSearch() async {
    final search = _search;
    if (search == null) return;
    setState(() => _search = null);
    await search.cancel();
  }

  void _startSearch() {
    setState(() {
      _found.clear();
      _searchMessage = null;
      _search = widget
          .discover(() => !mounted || _search == null)
          .listen(
            (charger) {
              if (mounted) setState(() => _found.add(charger));
            },
            onError: (Object error) {
              if (!mounted) return;
              setState(() {
                _search = null;
                _searchMessage = error is FormatException
                    ? error.message
                    : 'Die Suche im Heimnetz war nicht möglich.';
              });
            },
            onDone: () {
              if (!mounted) return;
              setState(() {
                _search = null;
                if (_found.isEmpty) _searchMessage = 'Keine Wallbox gefunden.';
              });
            },
            cancelOnError: true,
          );
    });
  }

  @override
  void dispose() {
    unawaited(_search?.cancel());
    _address.dispose();
    _port.dispose();
    _unit.dispose();
    super.dispose();
  }

  List<Widget> _searchControls() => [
    OutlinedButton.icon(
      onPressed: widget.monitor.busy
          ? null
          : (_search == null ? _startSearch : _cancelSearch),
      icon: Icon(_search == null ? Icons.search : Icons.close),
      label: AppText(_search == null ? 'Wallbox suchen' : 'Suche abbrechen'),
    ),
    if (_search != null) const LinearProgressIndicator(),
    for (final charger in _found)
      ListTile(
        leading: const Icon(Icons.ev_station_outlined),
        title: const AppText('Mögliche Modbus-Wallbox'),
        subtitle: Text(charger.address),
        trailing: const Icon(Icons.chevron_right),
        onTap: widget.monitor.busy
            ? null
            : () => _select(
                WallboxConnection(
                  address: charger.address,
                  unitId: charger.unitId,
                ),
              ),
      ),
    if (_searchMessage case final message?) AppText(message),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: AppText(
        widget.changing ? 'Verbindung ändern' : 'Wallbox verbinden',
      ),
    ),
    body: ListenableBuilder(
      listenable: widget.monitor,
      builder: (context, _) => Form(
        key: _form,
        child: _Content(
          children: [
            DropdownButtonFormField<WallboxModel>(
              initialValue: _model,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.tr('Wallbox-Modell'),
                prefixIcon: const Icon(Icons.ev_station_outlined),
              ),
              items: [
                for (final model in WallboxModel.values)
                  DropdownMenuItem(value: model, child: Text(model.label)),
              ],
              onChanged: widget.monitor.busy ? null : _changeModel,
            ),
            const SizedBox(height: 14),
            if (_model != WallboxModel.huawei)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: AppText(
                  'Experimentell · Bisher nur im Simulator geprüft',
                ),
              ),
            WallboxGuide(key: ValueKey(_model), model: _model),
            const SizedBox(height: 18),
            if (_model == WallboxModel.huawei) ...[
              if (!widget.changing)
                const WallboxGuide(model: WallboxModel.huawei, emma: true),
              const SizedBox(height: 12),
              ..._searchControls(),
              const SizedBox(height: 16),
            ],
            TextFormField(
              autovalidateMode: AutovalidateMode.onUserInteractionIfError,
              controller: _address,
              enabled: !widget.monitor.busy,
              decoration: InputDecoration(
                labelText: context.tr('IP-Adresse'),
                hintText: '192.168.1.25',
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (v) => isLocalAddress(v?.trim() ?? '')
                  ? null
                  : context.tr('Bitte eine IP-Adresse im Heimnetz eingeben.'),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const AppText('Erweitert'),
              children: [
                TextFormField(
                  autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                  controller: _port,
                  enabled: !widget.monitor.busy,
                  decoration: InputDecoration(labelText: context.tr('Port')),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return n != null && n > 0 && n <= 65535
                        ? null
                        : context.tr('Port: 1–65535');
                  },
                ),
                if (_model == WallboxModel.huawei) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                    controller: _unit,
                    enabled: !widget.monitor.busy,
                    decoration: InputDecoration(
                      labelText: context.tr('Modbus-Geräteadresse'),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n != null && n >= 0 && (n <= 247 || n == 255)
                          ? null
                          : context.tr('Geräteadresse: 0–247 oder 255');
                    },
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: widget.monitor.busy ? null : _connect,
              icon: const Icon(Icons.link),
              label: const AppText('Verbinden und speichern'),
            ),
            if (widget.monitor.busy) const LinearProgressIndicator(),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: AppText(error),
              ),
          ],
        ),
      ),
    ),
  );
}
