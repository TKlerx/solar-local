import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

import 'ui_text.dart';

const _topics = [
  (
    icon: Icons.location_on_outlined,
    title: 'Standort immer erlauben',
    detail:
        'Wähle bei der ersten Android-Abfrage „Genau“ und „Bei Nutzung der App“, danach „Immer zulassen“. Nachträglich findest du die Freigabe in den Android-Einstellungen der App unter Berechtigungen → Standort.',
  ),
  (
    icon: Icons.gps_fixed,
    title: 'Standort am Handy eingeschaltet lassen',
    detail:
        'Ist der Standort für das ganze Handy ausgeschaltet, verrät Android der App den WLAN-Namen nicht. Dann fällt die Hintergrundmessung aus.',
  ),
  (
    icon: Icons.battery_saver_outlined,
    title: 'Akkunutzung nicht einschränken',
    detail:
        'Öffne in den Android-Einstellungen der App den Bereich Akku und wähle „Uneingeschränkt“. Mit „Optimiert“ kann Android Messungen stärker verzögern, mit „Eingeschränkt“ können sie ausfallen. Die Bezeichnungen unterscheiden sich je nach Hersteller.',
  ),
  (
    icon: Icons.privacy_tip_outlined,
    title: 'Warum der genaue Standort?',
    detail:
        'Android gibt WLAN-Namen und Zugangspunktkennung nur mit dieser Freigabe heraus. Die App vergleicht beide mit deinem bestätigten Heim-WLAN, bevor sie den Wechselrichter abfragt. Sie ruft weder deine Position noch GPS-Koordinaten ab. Die WLAN-Daten bleiben auf diesem Gerät.',
  ),
  (
    icon: Icons.router_outlined,
    title: 'Wann weitere Zugangspunkte hinzufügen?',
    detail:
        'Nur nötig, wenn sich dein Handy zu Hause mit verschiedenen Zugangspunkten verbindet, etwa bei Mesh, Repeatern oder getrennten Kennungen für 2,4 und 5 GHz. Ohne Bestätigung fällt die Hintergrundmessung an diesem Zugangspunkt aus. Verbinde das Handy dort mit dem WLAN und tippe auf „Aktuellen Zugangspunkt hinzufügen“. Messungen werden dadurch nicht häufiger oder genauer. Füge nur Zugangspunkte deines eigenen Heimnetzes hinzu.',
  ),
  (
    icon: Icons.schedule,
    title: 'Wann gemessen wird',
    detail:
        'Android startet die Messung ungefähr alle 15 Minuten und kann sie verzögern. Die App muss dafür nicht geöffnet sein. Nach „Beenden erzwingen“ pausiert die Messung, bis du die App wieder öffnest.',
  ),
];

class BackgroundHelpPage extends StatelessWidget {
  const BackgroundHelpPage({super.key, this.openSettings = openAppSettings});

  final Future<bool> Function() openSettings;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Hilfe zur Hintergrundmessung')),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final topic in _topics)
                ListTile(
                  contentPadding: const EdgeInsets.only(bottom: 16),
                  titleAlignment: ListTileTitleAlignment.top,
                  leading: Icon(topic.icon),
                  title: AppText(topic.title),
                  subtitle: AppText(topic.detail),
                ),
              FilledButton.icon(
                onPressed: openSettings,
                icon: const Icon(Icons.settings_outlined),
                label: const AppText('Android-Einstellungen'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
