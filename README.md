# SolarLocal

**Deutsch** · [English](README.en.md)

[![Android](https://img.shields.io/badge/Android-176B47)](#android-installieren) [![Windows](https://img.shields.io/badge/Windows-1266AA)](#windows) [![Linux](https://img.shields.io/badge/Linux-394457)](#linux-cachyos)

SolarLocal zeigt auf Android, Windows und Linux, wie viel Strom deine Solaranlage erzeugt, wie viel du im Haus verbrauchst und ob du Strom einspeist oder beziehst. Die App liest die Werte direkt im Heimnetz aus und speichert den Verlauf lokal. Dafür brauchst du weder ein Konto noch einen Cloud-Dienst.

## Android installieren

- **Mit Einladung:** [Am internen Test bei Google Play teilnehmen](https://play.google.com/apps/internaltest/4700453730394020606). Öffne den Link mit dem freigeschalteten Google-Konto, bestätige die Teilnahme und installiere die App über Google Play. Der Link allein schaltet dein Konto nicht frei.
- **Ohne Einladung:** [Solaranlage Dev als APK herunterladen](https://github.com/TKlerx/solar-local/releases/download/dev-latest/solar-local-dev.apk) · [SHA-256](https://github.com/TKlerx/solar-local/releases/download/dev-latest/solar-local-dev.apk.sha256) · [Build und Commit](https://github.com/TKlerx/solar-local/releases/tag/dev-latest)

Die Entwicklungsversion mit violettem DEV-Symbol ist nicht stabil. Sie läuft neben der Play-Version und der Preview mit eigenen Einstellungen und Daten. Nach erfolgreicher Android-Prüfung auf `dev` wird die APK aktualisiert. Installiere sie für ein Update über die vorhandene Dev-App, ohne diese vorher zu deinstallieren.

**Erst einmal umsehen?** Mit **Demo ansehen** kannst du den Energiefluss und den Batteriestand ohne Wechselrichter ausprobieren. Im Live-Betrieb zeigen bewegte Punkte die Flussrichtung. Bricht die Verbindung ab, pausiert die Animation und die letzten gespeicherten Werte bleiben sichtbar.

| Energiefluss | Demo | Verlauf |
| :---: | :---: | :---: |
| ![Übersicht der Energieflüsse](docs/play/dashboard.png) | ![App im Demomodus](docs/play/demo.png) | ![Lokal gespeicherte Messwerte](docs/play/history.png) |

Android-Aufnahmen mit simulierten Messwerten.

## Kompatibilität

| Wechselrichter | Lokale Verbindung | Bisher geprüft |
| --- | --- | --- |
| RCT Power Storage DC/AC und Power Inverter | TCP 8899 | Referenzsimulator, keine Freigabe je Modell und Firmware |
| Huawei SUN2000 mit EMMA | Modbus TCP, meist Port 502 | EMMA-A02 mit zwei SUN2000 und SCharger an echter Hardware |
| Huawei SUN2000 direkt oder über WLAN/FE Smart Dongle | Modbus TCP | Simulator, verfügbare Werte hängen von Modell, Firmware und Zähler ab |

Huawei und Wallboxen werden experimentell unterstützt.

## Einrichten

Die [Liste unterstützter Wechselrichter und die Einrichtungsanleitung](docs/supported-inverters.md) zeigen die nötigen Freigaben, Verbindungsdaten und lokalen Tests für RCT Power, Huawei SUN2000 und EMMA.

1. Handy oder PC mit dem Heimnetz der Anlage verbinden.
2. **Wechselrichter suchen** antippen und die eigene Anlage auswählen. Die Suche prüft ein privates lokales IPv4-/24-Netz auf RCT Power, Huawei EMMA und Huawei SUN2000 an gängigen Modbus-Ports mit Standard-Geräteadressen. Die App übernimmt die erkannte Verbindungsart. Die Suche lässt sich abbrechen.
3. Für die manuelle Einrichtung **IP-Adresse eingeben** antippen. Das beendet auch eine laufende Suche. Die lokale IPv4-Adresse steht in der Geräteübersicht des Routers. **Verbinden und speichern** übernimmt die Adresse nach einem erfolgreichen Abruf.

Die App braucht weder Konto noch Internetzugang oder zusätzlichen Server. Bei einer neuen RCT-Geräteadresse sucht **Wechselrichter wiederfinden** nach der gespeicherten Seriennummer. Die App liest beim Öffnen und standardmäßig alle 30 Sekunden im Vordergrund. Die kleine Uhr am Energiefluss zeigt die verbleibende Zeit. Das Intervall lässt sich in den Einstellungen ändern.

Unter Windows und Linux merkt sich die App nach einer erfolgreichen Verbindung die MAC-Adresse des erreichbaren Wechselrichters oder Gateways, falls sie im lokalen ARP-Cache steht. Bei einem fehlgeschlagenen Live-Abruf und über **Wechselrichter wiederfinden** prüft sie, ob der Cache inzwischen genau eine neue Adresse für diese MAC-Adresse kennt. Das Profil übernimmt die neue IP erst nach Prüfung der gespeicherten Seriennummer. Die Cache-Prüfung durchsucht das Netzwerk nicht aktiv. Android verwendet weiterhin die RCT-Suche nach Seriennummer oder die manuelle Adresseingabe.

Unter **Einstellungen → Geräte und Verbindungen → Im Hintergrund messen** kann die Hintergrundmessung für den ausgewählten Wechselrichter auf Android aktiviert werden. Bestätige das aktuelle WLAN nach einem erfolgreichen Abruf. Android benötigt präzisen Standortzugriff mit **Immer zulassen**, damit die App auch im Hintergrund den WLAN-Namen und die Kennung des Zugangspunkts lesen kann. Die App speichert diese Angaben lokal beim Profil. Bei einem anderen oder nicht erkennbaren Zugangspunkt fällt der Abruf aus. Nach einem Routerwechsel oder beim Wechsel zu einem anderen Mesh-Zugangspunkt kann der neue Zugangspunkt durch Aus- und erneutes Einschalten bestätigt werden. Android plant die Messungen ungefähr alle 15 Minuten und kann sie verzögern. **Hilfe zur Hintergrundmessung** direkt unter dem Schalter erklärt die nötigen Android-Einstellungen für Standort und Akku. Die Übersicht und die Einstellungen warnen, wenn eine Freigabe fehlt oder das Handy im Heim-WLAN an einem unbestätigten Zugangspunkt hängt.

Der Schalter pausiert die Hintergrundmessung und behält die WLAN-Bestätigung. Unter **Gespeicherte Wechselrichter** stehen die IP-Adresse und das bestätigte Heim-WLAN beim jeweiligen Profil. Über **Heim-WLAN entfernen** lässt sich die Bestätigung auch bei einem inaktiven Profil löschen. Damit endet die Hintergrundmessung dieses Wechselrichters.

Die [Datenschutzerklärung](PRIVACY.md) beschreibt die lokal gespeicherten Daten. Die [Play-Beta-Unterlagen](docs/play-closed-beta.md) enthalten den Store-Text, Testanweisungen und den Entwurf zur Standortfreigabe.

Unter **Verlauf** stehen lokal aufgezeichnete Werte auch offline bereit. Pro Gerät und Fünf-Minuten-Intervall bleibt der letzte erfolgreiche Abruf erhalten. Die Zeitreihe lässt sich als CSV exportieren. Die Einstellungen bieten eine wiederherstellbare Sicherung der Messwerte und Anzeigeoptionen. Der [Abruf früherer Werte aus dem Geräte-Logger](docs/historical-data.md) steht noch aus. **Demo ansehen** öffnet Beispieldaten ohne Verbindung zur Anlage.

Die Batteriekachel öffnet den Akkuverlauf mit Ladezustand und Kapazität. **Mehr Werte** bietet dort unter anderem Lade- und Entladeleistung, Spannung und Temperatur. Im allgemeinen Verlauf können Tageszähler und geschätzte Quoten ausgewählt werden. Die **Verbindungsdiagnose** in den Einstellungen zeigt den letzten erfolgreichen Abruf und erlaubt eine erneute Prüfung.

```powershell
flutter pub get
flutter test
flutter build apk --release
```

Ohne lokale Signierungskonfiguration verwendet die APK unter `build/app/outputs/flutter-apk/app-release.apk` den Debug-Schlüssel. Für parallele Tests neben einer Play-Installation verwende die Vorschau.

## Diagnoseprotokoll für einen Vor-Ort-Test

Das Diagnoseprotokoll ist standardmäßig aktiv. Unter **Einstellungen → Geräte und Verbindungen → Diagnoseprotokoll → Maximale Einträge** stehen 1.000, 3.000, 10.000 und 50.000 Abrufe zur Wahl. Die Voreinstellung von 3.000 entspricht bei einem Abruf alle 30 Sekunden rund 25 Stunden. Auch fehlgeschlagene Abrufe zählen. Sobald das Protokoll voll ist, ersetzt jeder neue Eintrag den ältesten. Protokoll und Einstellungen bleiben nach einem Neustart erhalten.

Die Anzeige zeigt die Größe der gespeicherten JSON-Einträge ohne Datenbank-Verwaltungsdaten sowie die lokale Zeit des ältesten Eintrags. Wenn du das Limit verkleinerst, werden nach Bestätigung die überzähligen ältesten Einträge sofort gelöscht. Exportiere sie bei Bedarf vorher. Ein höheres Limit gilt für künftige Abrufe.

1. Verbinde den Wechselrichter. Das Protokoll nutzt die normalen Abrufe ohne zusätzliche Geräteabfragen. Android-Hintergrundmessungen werden nur erfasst, wenn du diese separat aktiviert hast.
2. Notiere zum Vergleich die Uhrzeit und die Werte auf der Wechselrichteranzeige.
3. Öffne **Einstellungen → Geräte und Verbindungen → Diagnoseprotokoll → JSON speichern**. Du kannst während der Aufnahme exportieren. Über **Dauerhaft protokollieren** schaltest du die Aufnahme aus und wieder ein. **Protokoll löschen** entfernt die bisherigen Einträge. Das Messwertarchiv, exportierte Dateien und die Einstellung bleiben erhalten.

Die Datei enthält Beginn und Ende jedes Abrufs in UTC, Hersteller, eine laufende Gerätenummer, Messwerte oder Fehlerkategorien. Positive Netzleistung bedeutet Bezug, positive Batterieleistung Entladung. Der Ladezustand ist ein Anteil von 0 bis 1. Fehlende Werte stehen als `null` in der Datei. Die Werte eines Abrufs können zeitlich versetzt sein. Gleichzeitiger Netzbezug und Batterieladung allein belegen keine Netzladung.

Teile die Datei nur vertraulich, da Zeitstempel und Verbrauch Rückschlüsse auf den Haushalt erlauben. Die Datei enthält keine Seriennummern, Gerätenamen, Netzwerkadressen oder WLAN-Kennungen. Reguläre Archivsicherungen enthalten das Diagnoseprotokoll nicht.

## Windows

Das ZIP **Solaranlage-Windows-x64** aus einem erfolgreichen Lauf des GitHub-Actions-Workflows **Windows validation** vollständig entpacken und **Solaranlage.exe** öffnen. Über **Einstellungen** lässt sich eine Sicherung der Android-App auf dem PC einlesen. Falls der PC mehrere private Netzwerke meldet, die RCT-IP-Adresse manuell eingeben.

Für einen lokalen Build unter Windows mit Flutter und Visual Studio mit **Desktopentwicklung mit C++** ausführen:

```powershell
flutter pub get --enforce-lockfile
flutter build windows --release
```

Das Paket entsteht unter `build/windows/x64/runner/Release/`. EXE, DLLs und den Ordner `data` zusammen weitergeben. Bei fehlender C++-Laufzeit die [offizielle Microsoft Visual C++ Redistributable für x64](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) installieren.

## Linux (CachyOS)

Das x86-64-Paket vollständig entpacken und im entpackten Ordner `./solaranlage` starten. Die Ordner `lib` und `data` gehören zur App. Eine bestehende Android-Sicherung lässt sich über **Einstellungen** importieren.

Mit installiertem Flutter, Clang, CMake, Ninja, pkg-config und GTK 3:

```sh
flutter build linux --release
./build/linux/x64/release/bundle/solaranlage
```

In einer grafischen Linux-Sitzung prüft `python3 tool/desktop_e2e.py` das kompilierte Programm mit einer lokalen EMMA-Simulation. Der Test legt ein temporäres Profil an, prüft die gespeicherten Anlagen-, Wechselrichter- und Wallboxwerte und wiederholt den Abruf nach einem Neustart. Python 3, `ip` und `dart` müssen verfügbar sein. `--app` akzeptiert auch das ausführbare Programm aus dem entpackten Paket.

## Huawei und Wallbox (experimentell)

Bei **Anlage einrichten** den Hersteller **Huawei SUN2000** wählen. Der lokale Modbus-TCP-Zugang muss freigegeben sein.

- **Über Huawei EMMA** verwendet die lokale EMMA-IP und üblicherweise Port 502. Die App zeigt PV-Erzeugung, Hausverbrauch, Netz, Speicher, Tageswerte und die erkannten Wechselrichter für die Anlage. Eine über EMMA erreichbare Huawei SCharger erscheint automatisch mit Ladeleistung, Status und verfügbaren Phasenwerten.
- **Direkt am Wechselrichter** verwendet die IP des Wechselrichters oder Dongles sowie Port und Geräteadresse. Netz und Haus können angezeigt werden, wenn der abgefragte Wechselrichter Zugriff auf einen aktiven Zähler meldet. Bei mehreren Geräten lässt sich je Wechselrichter ein Profil anlegen.
- **Automatisch** behält die gewählte Geräteadresse und verwendet bei Erkennung einer EMMA deren Anlagenwerte. Bestehende Huawei-Profile bleiben nutzbar.

Eine über EMMA erkannte Wallbox erscheint automatisch in der Übersicht. Über das Wallbox-Symbol öffnest du den Status mit Messzeit und verfügbaren Phasenwerten. Unter **Verbindung ändern** findest du die [Einrichtung je Modell](docs/wallboxes.md). Die animierte Huawei-Anleitung bleibt in den Einstellungen verfügbar.

| Anschluss | Einrichtung | Geprüft mit |
| --- | --- | --- |
| Huawei SCharger über EMMA | automatisch | EMMA-A02 mit zwei SUN2000 und SCharger an echter Hardware |
| Huawei SCharger direkt | Suche oder IP, Northbound Modbus TCP | simulierten Registerwerten |
| go-e Charger | IP, HTTP API v2 | simulierten HTTP-Antworten |
| KEBA KeContact P30 c/x | IP, Modbus TCP | simulierten Registerwerten |

## Vorschau neben einer vorhandenen Installation

Wenn die installierte APK mit einem anderen Schlüssel signiert ist, lehnt Android ein Update ab. Die bestehende App sollte dafür nicht deinstalliert werden. Eine separat installierbare Vorschau mit eigener App-ID und dem Namen **Solaranlage Preview** lässt sich so bauen:

```sh
ORG_GRADLE_PROJECT_rctPreviewInstall=true flutter build apk --release --target-platform android-arm64
```

Die Vorschau verwendet die App-ID `de.klerx.solarlocal.preview` und besitzt einen eigenen Datenspeicher. Eine in der bisherigen App exportierte Sicherung kann über ihre Einstellungen importiert werden. Der reguläre Build **Solaranlage** verwendet `de.klerx.solarlocal`.

## Google Play Beta

Für einen Einladungs-Betatest in der Play Console **Geschlossener Test** wählen. Für einen ersten Test mit einer kleinen Gruppe steht **Interner Test** zur Verfügung. Beide verwenden das reguläre Android-Paket der App. [Play Console · Test-Tracks](https://support.google.com/googleplay/android-developer/answer/9845334)

Entwicklung und Tests auf dem eigenen Gerät laufen über `dev`. Markiere für den geschlossenen Test den Quellstand, aus dem das Bundle entsteht, mit einem Git-Tag. Übernimm nach erfolgreichem Test diesen Stand per PR nach `main` und verwende in Play Console für die Produktion das bereits getestete Bundle. Hat `dev` inzwischen weitere Änderungen, erstelle den Release-Branch vom markierten Stand. [Play Console · Release vorbereiten](https://support.google.com/googleplay/android-developer/answer/9859348)

Lege für das App Bundle nach der [Flutter-Anleitung](https://docs.flutter.dev/deployment/android#sign-the-app) einen Upload-Schlüssel und lokal die ignorierte Datei `android/key.properties` an. Sie enthält `storeFile`, `storePassword`, `keyAlias` und `keyPassword`. Ein relativer `storeFile`-Pfad bezieht sich auf `android/`. Verwahre den Upload-Schlüssel und die Zugangsdaten außerhalb des Repositorys.

Erstelle das Bundle mit dem JDK, Flutter und [bundletool](https://github.com/google/bundletool/releases) über `python3 tool/play_bundle.py --last-code 10 --bundletool /pfad/bundletool-all.jar`. Ersetze 10 durch den höchsten bisher in allen Play-Tracks verwendeten Versionscode (bei der ersten Veröffentlichung 0). Das Skript wählt mindestens den nächsten Code und prüft Signatur, Paket-ID, Version und Lizenztexte. Gib bei bestehenden Apps zusätzlich `--upload-sha256 FINGERABDRUCK` mit dem SHA-256-Wert des Upload-Zertifikats aus der Play Console an. Bei einer Abweichung bricht die Prüfung ab. Verwende nur ein Bundle, dessen Prüfung erfolgreich abgeschlossen wurde. Die AAB-Datei entsteht unter `build/app/outputs/bundle/release/app-release.aab`.

Bei Updates bleiben die Paket-ID und der Play-App-Signaturschlüssel gleich. Die Versionsnummer für die Anzeige pflegst du in `pubspec.yaml`. Die frühere Preview und `de.rctmonitor.rct_monitor` besitzen eigene Datenverzeichnisse. Exportiere dort vor dem Wechsel eine Sicherung und prüfe nach dem Import die Profile und den Verlauf. Bestätige das Heim-WLAN erneut.

## Android-Integrationstest

Für einen automatischen Lauf mit Python 3.10 oder neuer, Flutter, `adb`, `emulator` und `uvx` im Suchpfad:

```text
python validate.py partial android-e2e
```

Standardmäßig dient das alphabetisch erste installierte AVD als Vorlage. Mit `--avd NAME` lässt sich eine Vorlage aus `emulator -list-avds` wählen. Der Test verwendet eine temporäre Instanz und beendet sie anschließend. `python validate.py quick` benötigt keinen Emulator. `python validate.py full --plan --json` zeigt die geplanten Schritte ohne Ausführung.

Unter Windows prüft `python tool/android_preflight.py` offline die Flutter-Versionsdatei im ersten Flutter-Verzeichnis im Suchpfad, JDK 21 unter `JAVA_HOME` und die Android-SDK-Dateien unter `ANDROID_HOME`. Fehlende Komponenten werden gemeinsam gemeldet (Exitcode 2). Die Dateiprüfung ersetzt keinen Build und prüft keine AVD.

### Bereits gestarteten Testemulator verwenden

Starte in Android Studio einen separaten Emulator ohne installierten RCT Monitor. Ermittle seine Geräte-ID mit `adb devices`. Führe mit Python 3, Flutter, `adb` und `uvx` im Suchpfad das Testskript aus:

```text
python3 tool/ci.py --e2e android --device emulator-5554
```

Das Skript startet den Referenzsimulator auf `127.0.0.1:8899` und prüft auf Android die Einrichtung und die Anzeige von `0 W`. Anschließend beendet es den App-Prozess und prüft nach dem erneuten Start, dass die App mit der gespeicherten Einrichtung wieder einen Live-Wert liest. Nach dem Test entfernt das Skript die Testinstallation.

## Proof of Concept

Mit Dart SDK aus dem Projektverzeichnis ausführen. Die Adresse muss zum eigenen Wechselrichter oder Simulator gehören. Port 8899 ist der Standard.

```powershell
dart run bin/probe.dart 127.0.0.1
flutter test test/probe_test.dart
```

Der Probe liest Seriennummer und AC-Leistung. Für den ersten Befehl kann in einem zweiten Terminal der Referenzsimulator laufen. Python dient dabei als Entwicklungswerkzeug.

```powershell
uvx --from "rctclient[cli] @ git+https://github.com/svalouch/python-rctclient.git@636aabf077998f2e79f120acba3fcca160ff2026" rctclient simulator
```

## Lokale CI und GitHub Actions

Die Workflows verwenden dieselben Befehle wie die lokale Prüfung. Python 3.10+, Flutter 3.50.3 mit Dart und Node.js mit `npx` müssen im Suchpfad liegen. Unter Windows ggf. `python` statt `python3` verwenden. Bei fehlenden Werkzeugen oder fehlgeschlagenen Prüfungen endet der Lauf mit einem Fehlercode.

| Befehl | Umfang |
| --- | --- |
| `python3 tool/ci.py --quick` | Lockdatei, Codeint, Formatierung, Analyse, Unit- und Widget-Tests |
| `python3 tool/ci.py --full` | Schnelle Prüfungen, Mutationstests und Sicherheitsprüfungen |
| `python3 tool/ci.py --security` | Nur Semgrep, Trivy und OSV-Scanner |
| `python3 tool/ci.py --e2e android --device emulator-5554` | Separater Emulator mit RCT-Referenzsimulator wie oben beschrieben |
| `python3 tool/ci.py --e2e linux` | Linux-Release bauen und mit EMMA testen, ohne Bildschirm mit `xvfb-run -a` starten |
| `python3 tool/ci.py --e2e windows` | Windows-Release bauen und mit EMMA testen. Separates Testkonto verwenden. Bei vorhandenem Profil unter `%APPDATA%/de.rctmonitor/Solaranlage` bricht der Test ab. |

Die Plattformtests laufen separat und benötigen die jeweilige Build-Umgebung. Für die Desktop-Simulation ist eine lokale private IPv4-Adresse erforderlich. Nach dem Neustart muss ein neuer Messwert im Archiv stehen. GitHub Actions führt die Linux- und Android-Tests im Android-Workflow aus, den Windows-Test im Windows-Workflow.

Für `--security` und `--full` im Suchpfad installieren

- Semgrep 1.189.0 (`uv tool install semgrep==1.189.0`) prüft lokale Regeln für Zertifikatsprüfung und Shell-Aufrufe in `tool/semgrep.yml`.
- [Trivy](https://github.com/aquasecurity/trivy/releases/tag/v0.77.0) prüft Dateien auf Geheimnisse, Fehlkonfigurationen und bekannte Schwachstellen ab Schweregrad HIGH.
- [OSV-Scanner](https://github.com/google/osv-scanner/releases/tag/v2.8.0) prüft die Pakete aus `pubspec.lock` und meldet jeden Treffer als Fehler. Die Abfrage benötigt Netzwerkzugriff.

## Codequalität

Für den Produktionscode in `bin/` und `lib/` gelten folgende Obergrenzen.

| Codeint-Messwert | Obergrenze |
| --- | ---: |
| Duplizierte Quelltextzeilen | 0,4 % |
| Gewichteter Anteil von Funktionen mit hoher zyklomatischer Komplexität (Codeint-Erosion) | 66 % |
| Kognitive Komplexität nach Codeint | 52 % |
| Zyklomatische / kognitive Komplexität pro gemeldeter Funktion | 50 / 94 |
| Zyklische Imports | 0 % |

Der CI-Befehl `--full` führt `mutation_test` 1.8.1 in einer temporären Kopie aus. Die Tests müssen alle 13 Änderungen an Verbindungsvalidierung, RCT-Prüfsumme, Huawei-Messwerten, Modbus-Antworten, Zeitgrenzen und Sicherungswiederherstellung ohne Zeitüberschreitung erkennen.

## Planung

- [Spec Kit](https://github.com/github/spec-kit) ist für Codex eingerichtet. Siehe [Constitution](.specify/memory/constitution.md), [erste Spezifikation](specs/001-local-monitoring/spec.md) und [Implementierungsplan](specs/001-local-monitoring/plan.md).
- Die [Produktanforderungen](docs/requirements.md) halten den ursprünglichen Projektumfang und spätere Funktionen fest.
- [Recherche](docs/research.md) und [Architektur](docs/architecture.md) dokumentieren Produkt- und Stack-Entscheidungen.
- [Protokoll](docs/rct-protocol.md), [Historie](docs/historical-data.md) und [Synchronisierung](docs/synchronization.md) beschreiben die technische Grundlage.
- Die [Android-Spezifikation](specs/002-android-lan-archive/spec.md) deckt Gerätesuche und lokales Messarchiv ab. [Roadmap](docs/roadmap.md) und [offene Fragen](docs/open-questions.md) halten die nächsten überprüfbaren Schritte fest.

## Lizenz

Der Projektcode steht unter der [MIT-Lizenz](LICENSE). Die [Drittanbieterhinweise](licenses/README.md) nennen die Lizenzen der mitgelieferten Vorlagen und Skills. RCT Monitor ist ein unabhängiges Projekt.
