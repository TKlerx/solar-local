import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

extension AppTranslation on BuildContext {
  String readingInterval(DateTime start, DateTime end) {
    final finish = DateUtils.isSameDay(start.toLocal(), end.toLocal())
        ? MaterialLocalizations.of(
            this,
          ).formatTimeOfDay(TimeOfDay.fromDateTime(end.toLocal()))
        : readingTime(end);
    return '${readingTime(start)} – $finish';
  }

  String readingTime(DateTime time) {
    final localizations = MaterialLocalizations.of(this);
    final local = time.toLocal();
    return '${localizations.formatShortDate(local)} · '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
  }

  String number(num value, {int decimals = 0}) =>
      NumberFormat.decimalPatternDigits(
        locale: Localizations.localeOf(this).languageCode,
        decimalDigits: decimals,
      ).format(value);

  String tr(String value) {
    if (Localizations.localeOf(this).languageCode != 'en') return value;
    final translation = _english[value];
    if (translation != null) return translation;
    for (final (source, target) in const [
      ('Verbinden: ', 'Connect: '),
      ('Gerätekennung: ', 'Device ID: '),
      ('Zuletzt gelesen um ', 'Last updated at '),
      ('Zuletzt gelesen am ', 'Last updated on '),
      (' um ', ' at '),
      (' Uhr', ''),
      ('Batteriekapazität: ', 'Battery capacity: '),
      ('Lädt · ', 'Charging · '),
      ('Entlädt · ', 'Discharging · '),
      (' Messungen wiederhergestellt.', ' readings restored.'),
      (' lokale Messungen', ' local readings'),
      ('Archivgröße: ', 'Archive size: '),
      ('Letzter Ladezustand · ', 'Last state of charge · '),
      (' W Einspeisung', ' W export'),
      (' W Bezug', ' W import'),
      (' W Laden', ' W charging'),
      (' W Entladen', ' W discharging'),
    ]) {
      if (value.contains(source)) value = value.replaceFirst(source, target);
    }
    return value;
  }
}

class AppText extends StatelessWidget {
  const AppText(
    this.value, {
    super.key,
    this.style,
    this.textAlign,
    this.semanticsLabel,
  });

  final String value;
  final TextStyle? style;
  final TextAlign? textAlign;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Text(
    context.tr(value),
    style: style,
    textAlign: textAlign,
    semanticsLabel: semanticsLabel == null ? null : context.tr(semanticsLabel!),
  );
}

const _english = {
  'Messlücken': 'Measurement gaps',
  'Zeiten zwischen aufgezeichneten Messungen':
      'Intervals between recorded readings',
  'Die letzten 10 Lücken werden angezeigt.': 'Showing the 10 most recent gaps.',
  'MAC-Adresse des Endpunkts': 'Endpoint MAC address',
  'Im Hintergrund messen': 'Record in the background',
  'Nur am bestätigten Heim-WLAN': 'Only on the confirmed home Wi-Fi',
  'Hintergrundmessung einrichten': 'Set up background sampling',
  'Solaranlage verwendet den Android-Standortzugriff, um WLAN-Namen und Zugangspunktkennung zu lesen, auch wenn die App geschlossen ist oder nicht verwendet wird. So speichert die App Hintergrundmesswerte nur im bestätigten Heim-WLAN. Die WLAN-Daten bleiben auf diesem Gerät. Die App liest keine GPS-Koordinaten.':
      'Solaranlage uses Android location access to read the Wi-Fi network name and access point identifier even when the app is closed or not in use. This lets the app save background readings only on your confirmed home Wi-Fi. Wi-Fi data stays on this device. The app does not read GPS coordinates.',
  'Hilfe zur Hintergrundmessung': 'Background sampling help',
  'Nötige Android-Freigaben für Standort und Akku':
      'Required Android settings for location and battery',
  'Wenn Android nachfragt, wähle zuerst „Genau“ und „Bei Nutzung der App“, danach „Immer zulassen“.':
      'If Android asks, first choose “Precise” and “While using the app”, then “Allow all the time”.',
  'Standort immer erlauben': 'Allow location all the time',
  'Wähle bei der ersten Android-Abfrage „Genau“ und „Bei Nutzung der App“, danach „Immer zulassen“. Nachträglich findest du die Freigabe in den Android-Einstellungen der App unter Berechtigungen → Standort.':
      'At Android’s first prompt, choose “Precise” and “While using the app”, then “Allow all the time”. You can change this later in the app’s Android settings under Permissions → Location.',
  'Standort am Handy eingeschaltet lassen':
      'Keep the phone’s location turned on',
  'Ist der Standort für das ganze Handy ausgeschaltet, verrät Android der App den WLAN-Namen nicht. Dann fällt die Hintergrundmessung aus.':
      'If location is turned off for the whole phone, Android withholds the Wi-Fi name from the app. Background sampling then skips its readings.',
  'Akkunutzung nicht einschränken': 'Do not restrict battery use',
  'Öffne in den Android-Einstellungen der App den Bereich Akku und wähle „Uneingeschränkt“. Mit „Optimiert“ kann Android Messungen stärker verzögern, mit „Eingeschränkt“ können sie ausfallen. Die Bezeichnungen unterscheiden sich je nach Hersteller.':
      'In the app’s Android settings, open Battery and choose “Unrestricted”. With “Optimized”, Android may delay readings more. With “Restricted”, readings may be skipped. Names vary by manufacturer.',
  'Warum der genaue Standort?': 'Why precise location?',
  'Android gibt WLAN-Namen und Zugangspunktkennung nur mit dieser Freigabe heraus. Die App vergleicht beide mit deinem bestätigten Heim-WLAN, bevor sie den Wechselrichter abfragt. Sie ruft weder deine Position noch GPS-Koordinaten ab. Die WLAN-Daten bleiben auf diesem Gerät.':
      'Android only reveals the Wi-Fi name and access point identifier with this permission. The app compares both with your confirmed home Wi-Fi before it contacts the inverter. It retrieves neither your position nor GPS coordinates. Wi-Fi data stays on this device.',
  'Wann gemessen wird': 'When readings are taken',
  'Android startet die Messung ungefähr alle 15 Minuten und kann sie verzögern. Die App muss dafür nicht geöffnet sein. Nach „Beenden erzwingen“ pausiert die Messung, bis du die App wieder öffnest.':
      'Android starts a reading roughly every 15 minutes and may delay it. The app does not need to be open. After “Force stop”, sampling pauses until you open the app again.',
  'Nur bei Mesh, Repeatern oder mehreren Zugangspunkten zu Hause nötig':
      'Only needed for mesh, repeaters or several access points at home',
  'Wann weitere Zugangspunkte hinzufügen?':
      'When should I add more access points?',
  'Nur nötig, wenn sich dein Handy zu Hause mit verschiedenen Zugangspunkten verbindet, etwa bei Mesh, Repeatern oder getrennten Kennungen für 2,4 und 5 GHz. Ohne Bestätigung fällt die Hintergrundmessung an diesem Zugangspunkt aus. Verbinde das Handy dort mit dem WLAN und tippe auf „Aktuellen Zugangspunkt hinzufügen“. Messungen werden dadurch nicht häufiger oder genauer. Füge nur Zugangspunkte deines eigenen Heimnetzes hinzu.':
      'Only needed if your phone connects to different access points at home, such as mesh nodes, repeaters or separate identifiers for 2.4 and 5 GHz. Without confirmation, background sampling skips readings at that access point. Connect the phone to the Wi-Fi there and tap “Add current access point”. This does not make readings more frequent or more accurate. Only add access points of your own home network.',
  'Standortfreigabe fehlt': 'Location access is missing',
  'Die Hintergrundmessung braucht den genauen Standort mit „Immer zulassen“. Tippe für Hilfe.':
      'Background sampling needs precise location set to “Allow all the time”. Tap for help.',
  'Standort ist ausgeschaltet': 'Location is turned off',
  'Android verrät der App den WLAN-Namen nicht. Die Hintergrundmessung fällt aus. Tippe für Hilfe.':
      'Android withholds the Wi-Fi name from the app. Background sampling skips its readings. Tap for help.',
  'Akkunutzung ist eingeschränkt': 'Battery use is restricted',
  'Android kann Hintergrundmessungen verhindern. Tippe für Hilfe.':
      'Android may prevent background readings. Tap for help.',
  'Zugangspunkt nicht bestätigt': 'Access point not confirmed',
  'Der WLAN-Name passt zu deinem Heim-WLAN, aber hier wird nicht im Hintergrund gemessen. Bist du zu Hause, füge diesen Zugangspunkt hinzu.':
      'The Wi-Fi name matches your home Wi-Fi, but background sampling does not run here. If you are at home, add this access point.',
  'Datenschutzerklärung': 'Privacy policy',
  'Open-Source-Lizenzen': 'Open-source licenses',
  'Der Browser konnte nicht geöffnet werden.': 'Could not open the browser.',
  'Erlaube in Android den präzisen Standortzugriff „Immer zulassen“ und versuche es erneut.':
      'In Android settings, allow precise location all the time, then try again.',
  'Android-Einstellungen': 'Android settings',
  'WLAN oder Wechselrichter konnten nicht bestätigt werden.':
      'Could not verify the Wi-Fi or the inverter.',
  'Heim-WLAN bestätigen': 'Confirm home Wi-Fi',
  'Aktuellen Zugangspunkt hinzufügen': 'Add current access point',
  'Dieser Zugangspunkt ist bereits bestätigt.':
      'This access point is already confirmed.',
  'Zugangspunkt entfernen': 'Remove access point',
  'Zugangspunkt entfernen?': 'Remove access point?',
  'Diesen Zugangspunkt für Hintergrundmessungen dieses Wechselrichters verwenden?':
      'Use this access point for this inverter’s background samples?',
  'Die Einstellung konnte nicht gespeichert werden.':
      'Could not save this setting.',
  'Die Hintergrundmessung konnte nicht eingerichtet werden.':
      'Could not update background sampling.',
  'Energiefluss': 'Energy flow',
  'Bis zum nächsten Abruf': 'Until next refresh',
  'Gerätekennung': 'Device ID',
  'Eingang': 'Input',
  'Ausgang': 'Output',
  'Über Huawei EMMA verbunden': 'Connected via Huawei EMMA',
  'Direkt verbunden': 'Directly connected',
  'Wallbox suchen': 'Find EV charger',
  'Mögliche Modbus-Wallbox': 'Possible Modbus EV charger',
  'Keine Wallbox gefunden.': 'No EV charger found.',
  'Für eine direkte Verbindung muss Modbus TCP an der Wallbox freigegeben sein.':
      'Enable Modbus TCP on the EV charger to connect directly.',
  'Geräte und Verbindungen': 'Devices and connections',
  'Anzeige und Aktualisierung': 'Display and refresh',
  'Verlauf und Sicherung': 'History and backup',
  'Hilfe': 'Help',
  'Verbindungsart': 'Connection type',
  'Über Huawei EMMA': 'Via Huawei EMMA',
  'Direkt am Wechselrichter': 'Direct to inverter',
  'Automatisch': 'Automatic',
  'EMMA liefert die gesamte Anlage inklusive erkannter Wallbox. Prüfen Sie in FusionSolar Modbus TCP und Port 502 oder den dort eingestellten Port.':
      'EMMA covers the whole site including detected chargers. Check Modbus TCP and port 502 or the configured port in FusionSolar.',
  'Die IP-Adresse des EMMA steht in der Geräteliste Ihres Routers.':
      'Find the EMMA IP address in your router’s device list.',
  'Gesamte Anlage über Huawei EMMA': 'Whole site via Huawei EMMA',
  'Huawei SCharger über EMMA': 'Huawei SCharger via EMMA',
  'AC-Ertrag der Anlage heute': 'Site AC yield today',
  'AC-Leistung der Anlage': 'Site AC power',
  'Insgesamt geladen': 'Total energy charged',
  'Wallbox-Temperatur': 'EV charger temperature',
  'Bereit': 'Ready',
  'Fahrzeug verbunden': 'Vehicle connected',
  'Wartet auf Ladestart': 'Waiting to start charging',
  'Ladevorgang beendet': 'Charging finished',
  'Wallbox meldet eine Störung': 'EV charger reports a fault',
  'Wallbox wird aktualisiert': 'EV charger updating',
  'Ladevorgang startet': 'Charging starting',
  'Verbrauch': 'Consumption',
  'PV-Erzeugung gesamt': 'Total PV yield',
  'Batterie geladen heute': 'Battery energy charged today',
  'Batterie entladen heute': 'Battery energy discharged today',
  'Installierte Speicherkapazität': 'Installed battery capacity',
  'AC-Ertrag der Anlage gesamt': 'Total site AC yield',
  'PV-Leistung des Wechselrichters': 'Inverter PV power',
  'Batterieleistung des Wechselrichters': 'Inverter battery power',
  'Ladezustand am Wechselrichter': 'Inverter battery state of charge',
  'EMMA-Zählerstand Haus (kleiner als Tageswert)':
      'EMMA household counter (lower than today’s reading)',
  'Netzspannung': 'Grid voltage',
  'Netzstrom': 'Grid current',
  'Wechselrichter': 'Inverter',
  'Huawei Schritt für Schritt': 'Huawei step-by-step guide',
  'Huawei einrichten': 'Set up Huawei',
  'Schritt': 'Step',
  'Die Suche findet RCT Power und Huawei im Heimnetz. Für Huawei zuerst Modbus TCP in FusionSolar prüfen.':
      'Search finds RCT Power and Huawei on your home network. For Huawei, check Modbus TCP in FusionSolar first.',
  'RCT Power nutzt Port 8899. Die lokale IP steht im Router. Eine Freigabe in FusionSolar ist nicht nötig.':
      'RCT Power uses port 8899. Find the local IP in your router. No FusionSolar setup is required.',
  'Verwenden Sie die IP des Dongles oder SUN2000 und die Modbus-ID des Wechselrichters.':
      'Use the dongle or SUN2000 IP and the inverter’s Modbus ID.',
  'IP-Adresse von EMMA': 'EMMA IP address',
  'Wallbox-Modell': 'Charger model',
  'Verbindung ändern': 'Change connection',
  'Automatisch erkannt · Keine Einrichtung nötig':
      'Detected automatically · No setup needed',
  'Prüfe die Verbindung zu EMMA im Heim-WLAN.':
      'Check your connection to EMMA on your home Wi-Fi.',
  'Wieder über EMMA lesen': 'Switch back to EMMA',
  'Direkte Verbindung entfernen?': 'Remove direct connection?',
  'Die App liest die Wallbox wieder über EMMA. Der Ladevorgang läuft unverändert weiter.':
      'The app will read the charger via EMMA again. Charging is unaffected.',
  'Nur das lokale Profil wird entfernt. Der Ladevorgang läuft unverändert weiter.':
      'Only the local profile will be removed. Charging is unaffected.',
  'Abbrechen': 'Cancel',
  'Entfernen': 'Remove',
  'Erweitert': 'Advanced',
  'Prüfe Port und Geräteadresse unter „Erweitert“.':
      'Check the port and unit ID under Advanced.',
  'Experimentell · Bisher nur im Simulator geprüft':
      'Experimental · Tested with a simulator only',
  'Schritt für Schritt': 'Step by step',
  'So funktioniert EMMA': 'How EMMA works',
  'Prüfe in FusionSolar, ob der SCharger in derselben Anlage wie EMMA erscheint.':
      'In FusionSolar, check that the SCharger and EMMA belong to the same plant.',
  'Verbinde Solaranlage im Heim-WLAN über Huawei EMMA. Die Wallbox wird automatisch übernommen.':
      'On your home Wi-Fi, connect Solaranlage via Huawei EMMA. The charger appears automatically.',
  'Tippe auf „Wallbox aktualisieren“. Bei „Bereit“ sind 0 kW normal. Eine zweite Verbindung ist nicht nötig.':
      'Tap “Refresh EV charger”. A reading of 0 kW is normal when ready. No second connection is needed.',
  'Verbinde dein Gerät und die Wallbox mit demselben Heimnetz. Im Gast-WLAN sind Geräte oft voneinander getrennt.':
      'Connect your device and charger to the same home network. Guest Wi-Fi often isolates devices.',
  'Prüfe die lokale Modbus-TCP-Freigabe am SCharger. Bei Anbindung über EMMA nutze die automatische Erkennung der Anlage.':
      'Check that local Modbus TCP is enabled on the SCharger. With EMMA, use automatic detection through the plant.',
  'Aktiviere in der go-e App die lokale HTTP API v2. Benötigt wird Firmware 051.4 oder neuer. Ein Cloud-Token ist nicht nötig.':
      'Enable the local HTTP API v2 in the go-e app. Requires firmware 051.4 or newer. No cloud token needed.',
  'Prüfe die P30-Serie und Modbus TCP. Unterstützt werden c ab 3.10.16 und x ab 1.11 mit Geräteadresse 255.':
      'Check your P30 series and Modbus TCP. Use c series 3.10.16 or later or x series 1.11 or later with unit ID 255.',
  'Starte die Suche oder gib die IP der Wallbox aus dem Router ein. Passe Port und Geräteadresse bei Bedarf unter „Erweitert“ an.':
      'Search or enter the charger IP from your router. Adjust the port and unit ID under Advanced if needed.',
  'Öffne im Router die Liste der Heimnetzgeräte und übernimm die lokale IPv4-Adresse der Wallbox.':
      'Find the charger in the device list on your router and enter its local IPv4 address.',
  'Tippe auf „Verbinden und speichern“. Erst nach einer gültigen Messung wird das Profil gespeichert.':
      'Tap “Connect and save”. The profile is saved after a valid reading.',
  'Keine gültige Antwort. Prüfe Heim-WLAN, IP-Adresse und HTTP API v2 in der go-e App.':
      'No valid response. Check your home Wi-Fi, the IP address and HTTP API v2 in the go-e app.',
  'Fertig': 'Done',
  'Zurück': 'Back',
  'Weiter': 'Next',
  'Modbus in FusionSolar aktivieren': 'Enable Modbus in FusionSolar',
  'Öffnen Sie in FusionSolar mit Installateurrechten die Geräteinbetriebnahme. Bei EMMA wählen Sie Einstellungen → Kommunikationseinstellungen → Modbus TCP. Beim Smart Dongle finden Sie Modbus TCP je nach Version auch im Web unter Überwachung → Dongle → Konfiguration.':
      'Open Device commissioning in FusionSolar with installer access. For EMMA, choose Settings → Communication settings → Modbus TCP. For Smart Dongle, some web versions also offer Monitoring → Dongle → Configuration.',
  'FusionSolar → Modbus TCP': 'FusionSolar → Modbus TCP',
  'Port und Freigabe prüfen': 'Check port and access',
  'Prüfen Sie, ob Modbus TCP lokal aktiviert ist. Notieren Sie den Port (meist 502). Bei eingeschränktem Zugriff muss die WLAN-IP dieses Geräts zugelassen sein. Die App benötigt Modbus TCP ohne TLS im vertrauenswürdigen Heimnetz. Keine Portweiterleitung im Router einrichten.':
      'Check that local Modbus TCP is enabled. Note the port (usually 502). For restricted access, allow this device’s Wi-Fi IP. The app requires Modbus TCP without TLS on a trusted LAN. Do not forward ports on the router.',
  'Lokale IP und Modbus-Port': 'Local IP and Modbus port',
  'Verbindungsart und Geräteadresse wählen':
      'Choose the connection mode and unit ID',
  'Verbinden Sie sich wieder mit dem Heim-WLAN. Übernehmen Sie aus dem Router die IP der EMMA für die gesamte Anlage. Ohne EMMA verwenden Sie die IP des Dongles oder SUN2000 und die Modbus-ID des gewünschten Wechselrichters.':
      'Reconnect to your home Wi-Fi. Use the EMMA IP from your router for the entire site. Without EMMA, use the dongle or SUN2000 IP and the Modbus ID of the intended inverter.',
  'Huawei SUN2000 → Verbindungsart': 'Huawei SUN2000 → Connection mode',
  'Verbindung in der App testen': 'Test the connection in the app',
  'Tragen Sie denselben Port wie in FusionSolar ein. Bei abweichendem Port verwenden Sie die manuelle Eingabe. Tippen Sie auf „Verbinden und speichern“. Fehlen Werte, prüfen Sie zuerst Verbindungsart und Geräteadresse.':
      'Enter the same port as in FusionSolar. Enter a custom port manually. Tap “Connect and save”. For missing readings, check the connection mode and unit ID first.',
  'Huawei SUN2000 → Verbinden und speichern':
      'Huawei SUN2000 → Connect and save',
  'Der Modbus-TCP-Port lehnt die Verbindung ab. Prüfen Sie in FusionSolar, ob Modbus TCP am Wechselrichter, Smart Dongle oder EMMA aktiviert ist.':
      'The Modbus TCP port refused the connection. In FusionSolar, check that Modbus TCP is enabled on the inverter, Smart Dongle or EMMA.',
  'Die Anlage sendet keine lesbaren Messwerte. Bitte prüfen Sie Hersteller, Geräteadresse und Verbindungseinstellungen.':
      'The system is not sending readable measurements. Check the manufacturer, unit ID and connection settings.',
  'Hersteller': 'Manufacturer',
  'Port': 'Port',
  'Modbus-Geräteadresse': 'Modbus unit ID',
  'Port: 1–65535': 'Port: 1–65535',
  'Geräteadresse: 0–247': 'Unit ID: 0–247',
  'Geräteadresse: 0–247 oder 255': 'Unit ID: 0–247 or 255',
  'Deine Energie': 'Your energy',
  'Live': 'Live',
  'Letzter Stand': 'Last reading',
  'Solarleistung': 'Solar power',
  'Energie vom eigenen Dach': 'Energy from your roof',
  'Letzter bekannter Messwert': 'Last known reading',
  'AC-Ertrag heute': 'AC yield today',
  'Wallbox': 'EV charger',
  'Wallbox verbinden': 'Connect EV charger',
  'Wallbox aktualisieren': 'Refresh EV charger',
  'Wallbox trennen': 'Disconnect EV charger',
  'Wallbox konnte nicht entfernt werden.': 'Could not remove EV charger.',
  'Dein Auto. Deine Energie.': 'Your car. Your energy.',
  'Nicht verbunden': 'Not connected',
  'Phasenwerte': 'Phase readings',
  'Ladeleistung unbekannt': 'Charging power unknown',
  'Keine Ladeleistung': 'No charging power',
  'Ladevorgang aktiv': 'Charging',
  'Ladeleistung und Phasenwerte direkt aus deiner Wallbox.':
      'Charging power and phase readings directly from your EV charger.',
  'Experimentelle Anbindung: noch nicht am Gerät bestätigt.':
      'Experimental connection: not yet verified on hardware.',
  'Experimentelle Anbindung: noch nicht am Gerät bestätigt. Die App liest ausschließlich Messwerte.':
      'Experimental connection: not yet verified on hardware. The app only reads measurements.',
  'Mit EMMA wählen Sie „Über Huawei EMMA“. Sonst prüfen Sie in FusionSolar den Modbus-TCP-Port (meist 502, direkt teils 6607).':
      'With EMMA, choose “Via Huawei EMMA”. Otherwise check the Modbus TCP port in FusionSolar (usually 502, sometimes 6607 for a direct connection).',
  'Direkte Verbindung im Heimnetz. Modbus TCP muss an der Wallbox freigegeben sein. Die Anbindung über EMMA verwendet andere Register und wird hier nicht unterstützt.':
      'Direct connection on your home network. Modbus TCP must be enabled on the charger. EMMA uses different registers and is not supported here.',
  'Wallbox nicht lesbar. Prüfen Sie Heim-WLAN, IP-Adresse und die direkte Modbus-TCP-Freigabe an der Wallbox.':
      'Cannot read the EV charger. Check your home Wi-Fi, IP address and the direct Modbus TCP interface on the charger.',
  'Die gespeicherte Wallbox konnte nicht geladen werden.':
      'Could not load the saved EV charger.',
  'Messungen wiederhergestellt. Geräteprofile konnten nicht vollständig gespeichert werden.':
      'Readings restored. Some device profiles could not be saved.',

  'Startseite': 'Home screen',
  'Mehr Werte': 'More readings',
  'Akku': 'Battery',
  'Solaranlage': 'Solar system',
  'Anlage einrichten': 'Set up your system',
  'Verbinden Sie das Handy mit Ihrem Heim-WLAN.':
      'Connect your phone to your home Wi-Fi.',
  'Wechselrichter suchen': 'Find inverter',
  'Wechselrichter wiederfinden': 'Find inverter again',
  'Manuelle Eingabe ausblenden': 'Hide manual setup',
  'IP-Adresse eingeben': 'Enter IP address',
  'IP-Adresse': 'IP address',
  'IP-Adresse des Wechselrichters': 'Inverter IP address',
  'z. B. 192.168.1.25': 'e.g. 192.168.1.25',
  'Bitte eine IP-Adresse im Heimnetz eingeben.':
      'Enter an IP address on your home network.',
  'Verbinden und speichern': 'Connect and save',
  'Zurück zur Anlage': 'Back to your system',
  'Aktuelle Leistung': 'Current power',
  'Noch kein Messwert': 'No reading yet',
  'Letzte bekannte Leistung': 'Last known power',
  'Leistung am Wechselrichter': 'Inverter power',
  'Suche abbrechen': 'Cancel search',
  'Wechselrichter wird im Heimnetz gesucht …':
      'Looking for your inverter on your home network…',
  'Verbindung wird geprüft …': 'Checking connection…',
  'Mit Ihrer Anlage verbunden': 'Connected to your system',
  'Messwerte neu abrufen': 'Refresh readings',
  'Verbindung erneut versuchen': 'Retry connection',
  'Wechselrichter-Adresse ändern': 'Change inverter address',
  'Wechselrichter hinzufügen': 'Add inverter',
  'Die IP-Adresse des Wechselrichters finden Sie in der Geräteliste Ihres Routers.':
      'Find the inverter IP address in your router’s device list.',
  'Hier antwortet ein anderer Wechselrichter. Bitte prüfen Sie die Adresse unter „Wechselrichter-Adresse ändern“.':
      'A different inverter responded. Use Change inverter address to check the address.',
  'Keine Verbindung zur Anlage. Prüfen Sie das Heim-WLAN und die aktuelle IP-Adresse im Router. Versuchen Sie es erneut.':
      'No connection. Check your home Wi-Fi and the current inverter address in your router. Try again.',
  'Der Wechselrichter antwortet nicht. Prüfen Sie das Heim-WLAN, den Gerätestatus und die IP-Adresse. Versuchen Sie es erneut.':
      'The inverter did not respond. Check your home Wi-Fi, device status and inverter address. Try again.',
  'Die Anlage sendet keine lesbaren Messwerte. Bitte prüfen Sie, ob die Adresse zum RCT-Wechselrichter gehört.':
      'Could not read the data. Check that the address belongs to your RCT inverter.',
  'Kein privates /24-Heimnetz verfügbar.':
      'No private /24 home network available.',
  'Die Suche im Heimnetz war nicht möglich.':
      'Could not search your home network.',
  'Kein passender Wechselrichter gefunden.': 'No matching inverter found.',
  'Die gespeicherte Einrichtung konnte nicht geladen werden.':
      'Could not load the saved setup.',
  'An dieser Adresse antwortet ein anderer Wechselrichter.':
      'A different inverter responded at this address.',
  'Die Einrichtung konnte nicht gespeichert werden.':
      'Could not save your setup.',
  'Keine Verbindung. Ist das Handy im Heim-WLAN?':
      'No connection. Is your phone on your home Wi-Fi?',
  'Der Wechselrichter antwortet nicht. Bitte später erneut versuchen.':
      'The inverter did not respond. Please try again later.',
  'Vom Wechselrichter kamen keine lesbaren Daten.':
      'The inverter returned unreadable data.',
  'Die Daten konnten nicht abgerufen werden.': 'Could not read the inverter.',
  'Der letzte gespeicherte Messwert konnte nicht geladen werden.':
      'Could not load the last recorded reading.',
  'Der Messwert konnte nicht im Archiv gespeichert werden.':
      'Could not save the reading to the archive.',
  'Netz': 'Grid',
  'Haus': 'Home',
  'Batterie': 'Battery',
  'Kein Austausch': 'No flow',
  'Bezug': 'Import',
  'Einspeisung': 'Export',
  'Nettoüberschuss': 'Net surplus',
  'Nettoverbrauch': 'Net consumption',
  'Kein Speicher': 'No battery',
  'Reserve': 'Reserve',
  'Batterie · Reserve': 'Battery · Reserve',
  'Entladegrenze': 'Discharge limit',
  'AC-Ausgang heute': 'AC output today',
  'Der AC-Ausgang kann auch Batteriestrom enthalten. Der Verbrauch kommt direkt vom EMMA-Tageszähler.':
      'AC output can include battery power. Consumption comes directly from EMMA’s daily counter.',
  'Ruht': 'Idle',
  'Voll': 'Full',
  'Nicht verfügbar': 'Unavailable',
  'Batteriekapazität: nicht verfügbar': 'Battery capacity unavailable',
  'Verlauf': 'History',
  'Lokal aufgezeichnete Messwerte': 'Locally recorded readings',
  'Heute': 'Today',
  'Gestern': 'Yesterday',
  'Letzte 7 Tage': 'Last 7 days',
  'Diesen Monat': 'This month',
  'Dieses Jahr': 'This year',
  'Gesamter Zeitraum': 'All time',
  'Zeitraum wählen': 'Choose date range',
  'Batterieleistung': 'Battery power',
  'Batteriekapazität': 'Battery capacity',
  'Batterie und Verlauf': 'Battery and history',
  'Letzte Batteriewerte': 'Latest battery readings',
  'Netzbezug': 'Grid import',
  'Laden': 'Charging',
  'Entladen': 'Discharging',
  'Ladeleistung': 'Charging power',
  'Entladeleistung': 'Discharging power',
  'Verbindungsdiagnose': 'Connection diagnostics',
  'Diagnoseprotokoll': 'Diagnostic log',
  'Aufnahme läuft': 'Recording',
  'Aufnahme aus': 'Recording off',
  'Dauerhaft protokollieren': 'Keep recording',
  'Protokoll nicht verfügbar': 'Log unavailable',
  'Protokoll konnte nicht geändert werden.': 'Could not change the log.',
  'JSON speichern': 'Save JSON',
  'Protokoll löschen': 'Clear log',
  'Protokoll löschen?': 'Clear log?',
  'Die Messwerte im Archiv bleiben erhalten.':
      'Archived readings will be kept.',
  'Diagnoseprotokoll gespeichert.': 'Diagnostic log saved.',
  'Protokoll konnte nicht gespeichert werden.': 'Could not save the log.',
  'Bei vollem Protokoll wird der älteste Eintrag ersetzt. Nur vertraulich teilen.':
      'When the log fills up, the oldest entry is replaced. Share privately.',
  'Maximale Einträge': 'Maximum entries',
  'Größe der JSON-Einträge': 'Stored JSON size',
  'Ältester Eintrag': 'Oldest entry',
  'Protokoll verkleinern?': 'Reduce log size?',
  'Ältere Einträge über dem neuen Limit werden sofort gelöscht. Das Messwertarchiv bleibt erhalten.':
      'Older entries beyond the new limit will be deleted immediately. Archived readings will be kept.',
  'Gespeicherte Wechselrichter': 'Saved inverters',
  'Messungen wiederhergestellt. Geräteprofile konnten nicht gespeichert werden.':
      'Readings restored. Could not save device profiles.',
  'Seriennummer': 'Serial number',
  'Letzter erfolgreicher Abruf': 'Last successful update',
  'Verbindung prüfen': 'Check connection',
  'Beispielverlauf': 'Sample history',
  'Ladezustand': 'State of charge',
  'Der Verlauf konnte nicht geladen werden.': 'Could not open history.',
  'Keine Messwerte für diesen Zeitraum.': 'No readings in this period.',
  'Messwerte als CSV speichern': 'Save readings as CSV',
  'CSV gespeichert.': 'CSV saved.',
  'CSV konnte nicht gespeichert werden.': 'Could not save CSV.',
  'Einstellungen': 'Settings',
  'Aktualisierungsintervall': 'Refresh interval',
  'Darstellung': 'Appearance',
  'Hell': 'Light',
  'Dunkel': 'Dark',
  'Sprache': 'Language',
  'Sicherung erstellen': 'Create backup',
  'Sicherung wiederherstellen': 'Restore backup',
  'Sicherung gespeichert.': 'Backup saved.',
  'Die Sicherung konnte nicht gelesen werden.': 'Could not read the backup.',
  'Die Sicherung konnte nicht gespeichert werden.':
      'Could not save the backup.',
  'Weitere Messwerte': 'More measurements',
  'PV-Erzeugung heute': 'Total solar generation today',
  'Technische Messwerte': 'Technical readings',
  'Wechselrichter-Abgabe heute': 'Inverter output today',
  'Wechselrichter-Abgabe gesamt': 'Total inverter output',
  'Netzfrequenz': 'Grid frequency',
  'Gerätename': 'Device name',
  'Firmware-Version': 'Firmware version',
  'PV-Eingang A: Leistung': 'PV input A power',
  'PV-Eingang A: Spannung': 'PV input A voltage',
  'PV-Eingang A: Energie heute': 'PV input A energy today',
  'PV-Eingang A: Energie gesamt': 'PV input A total energy',
  'PV-Eingang B: Leistung': 'PV input B power',
  'PV-Eingang B: Spannung': 'PV input B voltage',
  'PV-Eingang B: Energie heute': 'PV input B energy today',
  'PV-Eingang B: Energie gesamt': 'PV input B total energy',
  'PV-Leistung zum Messzeitpunkt': 'Solar power at the selected time',
  'Stromverbrauch heute': 'Electricity use today',
  'Netzbezug heute': 'Grid import today',
  'Einspeisung heute': 'Grid export today',
  'Autarkie (Schätzung)': 'Self-sufficiency (estimate)',
  'Eigenverbrauch (Schätzung)': 'Self-consumption (estimate)',
  'Netzbezug gesamt': 'Total grid import',
  'Einspeisung gesamt': 'Total grid export',
  'Haus gesamt': 'Total household energy',
  'Wechselrichtertemperatur': 'Inverter temperature',
  'Batteriespannung': 'Battery voltage',
  'Batteriestrom': 'Battery current',
  'Batterietemperatur': 'Battery temperature',
  'Batterie geladen gesamt': 'Total battery charge energy',
  'Batterie entladen gesamt': 'Total battery discharge energy',
  'Betriebszustand (Gerätecode)': 'Inverter status (device code)',
  'Demo-Szenario': 'Demo scenario',
  'Wechselhaft mit Akku': 'Variable sun with battery',
  'Sonnig ohne Akku': 'Sunny without a battery',
  'Bewölkt mit Netzbezug': 'Cloudy with grid import',
  'Abends mit Akku': 'Evening with battery',
  'Demo ansehen': 'View demo',
  'Demo mit Beispielwerten': 'Demo using sample data',
  'Gerätedaten': 'Device readings',
  'Sicherungsdatei': 'Backup file',
};
