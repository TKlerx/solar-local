import 'package:material_ui/material_ui.dart';

import 'ui_text.dart';
import 'wallbox_adapters.dart';

class WallboxGuide extends StatelessWidget {
  const WallboxGuide({super.key, required this.model, this.emma = false});
  final WallboxModel model;
  final bool emma;

  List<String> get steps {
    if (emma) {
      return const [
        'Prüfe in FusionSolar, ob der SCharger in derselben Anlage wie EMMA erscheint.',
        'Verbinde Solaranlage im Heim-WLAN über Huawei EMMA. Die Wallbox wird automatisch übernommen.',
        'Tippe auf „Wallbox aktualisieren“. Bei „Bereit“ sind 0 kW normal. Eine zweite Verbindung ist nicht nötig.',
      ];
    }
    return [
      'Verbinde dein Gerät und die Wallbox mit demselben Heimnetz. Im Gast-WLAN sind Geräte oft voneinander getrennt.',
      switch (model) {
        WallboxModel.huawei =>
          'Prüfe die lokale Modbus-TCP-Freigabe am SCharger. Bei Anbindung über EMMA nutze die automatische Erkennung der Anlage.',
        WallboxModel.goe =>
          'Aktiviere in der go-e App die lokale HTTP API v2. Benötigt wird Firmware 051.4 oder neuer. Ein Cloud-Token ist nicht nötig.',
        WallboxModel.keba =>
          'Prüfe die P30-Serie und Modbus TCP. Unterstützt werden c ab 3.10.16 und x ab 1.11 mit Geräteadresse 255.',
      },
      model == WallboxModel.huawei
          ? 'Starte die Suche oder gib die IP der Wallbox aus dem Router ein. Passe Port und Geräteadresse bei Bedarf unter „Erweitert“ an.'
          : 'Öffne im Router die Liste der Heimnetzgeräte und übernimm die lokale IPv4-Adresse der Wallbox.',
      'Tippe auf „Verbinden und speichern“. Erst nach einer gültigen Messung wird das Profil gespeichert.',
    ];
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: ExpansionTile(
      leading: const Icon(Icons.menu_book_outlined),
      title: AppText(emma ? 'So funktioniert EMMA' : 'Schritt für Schritt'),
      subtitle: Text(emma ? 'Huawei EMMA' : model.label),
      children: [
        for (final (index, step) in steps.indexed)
          ListTile(
            leading: CircleAvatar(radius: 15, child: Text('${index + 1}')),
            title: AppText(step, style: Theme.of(context).textTheme.bodyMedium),
          ),
        const SizedBox(height: 12),
      ],
    ),
  );
}
