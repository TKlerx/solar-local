import 'package:material_ui/material_ui.dart';

import 'ui_text.dart';

const _steps = [
  (
    icon: Icons.settings_ethernet,
    title: 'Modbus in FusionSolar aktivieren',
    detail:
        'Öffnen Sie in FusionSolar mit Installateurrechten die Geräteinbetriebnahme. Bei EMMA wählen Sie Einstellungen → Kommunikationseinstellungen → Modbus TCP. Beim Smart Dongle finden Sie Modbus TCP je nach Version auch im Web unter Überwachung → Dongle → Konfiguration.',
    hint: 'FusionSolar → Modbus TCP',
  ),
  (
    icon: Icons.router_outlined,
    title: 'Port und Freigabe prüfen',
    detail:
        'Prüfen Sie, ob Modbus TCP lokal aktiviert ist. Notieren Sie den Port (meist 502). Bei eingeschränktem Zugriff muss die WLAN-IP dieses Geräts zugelassen sein. Die App benötigt Modbus TCP ohne TLS im vertrauenswürdigen Heimnetz. Keine Portweiterleitung im Router einrichten.',
    hint: 'Lokale IP und Modbus-Port',
  ),
  (
    icon: Icons.solar_power_outlined,
    title: 'Verbindungsart und Geräteadresse wählen',
    detail:
        'Verbinden Sie sich wieder mit dem Heim-WLAN. Übernehmen Sie aus dem Router die IP der EMMA für die gesamte Anlage. Ohne EMMA verwenden Sie die IP des Dongles oder SUN2000 und die Modbus-ID des gewünschten Wechselrichters.',
    hint: 'Huawei SUN2000 → Verbindungsart',
  ),
  (
    icon: Icons.sensors,
    title: 'Verbindung in der App testen',
    detail:
        'Tragen Sie denselben Port wie in FusionSolar ein. Bei abweichendem Port verwenden Sie die manuelle Eingabe. Tippen Sie auf „Verbinden und speichern“. Fehlen Werte, prüfen Sie zuerst Verbindungsart und Geräteadresse.',
    hint: 'Huawei SUN2000 → Verbinden und speichern',
  ),
];

class HuaweiSetupGuide extends StatefulWidget {
  const HuaweiSetupGuide({super.key});

  @override
  State<HuaweiSetupGuide> createState() => _HuaweiSetupGuideState();
}

class _HuaweiSetupGuideState extends State<HuaweiSetupGuide> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final step = _steps[_step];
    final last = _step == _steps.length - 1;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);
    return Scaffold(
      appBar: AppBar(title: const AppText('Huawei einrichten')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${context.tr('Schritt')} ${_step + 1} / ${_steps.length}',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: (_step + 1) / _steps.length,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: duration,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: animation.drive(
                          Tween(begin: const Offset(.05, 0), end: Offset.zero),
                        ),
                        child: child,
                      ),
                    ),
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  step.icon,
                                  size: 52,
                                  color: colors.onPrimaryContainer,
                                ),
                                const SizedBox(height: 12),
                                AppText(
                                  step.hint,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: colors.onPrimaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          AppText(
                            step.title,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          AppText(
                            step.detail,
                            style: theme.textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_step > 0)
                        TextButton(
                          onPressed: () => setState(() => _step--),
                          child: const AppText('Zurück'),
                        ),
                      const Spacer(),
                      Flexible(
                        flex: 3,
                        child: FilledButton(
                          onPressed: () {
                            if (last) {
                              Navigator.of(context).pop();
                            } else {
                              setState(() => _step++);
                            }
                          },
                          child: AppText(last ? 'Fertig' : 'Weiter'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
