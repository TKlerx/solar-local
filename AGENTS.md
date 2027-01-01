# RCT Monitor

Die [Spec-Kit-Constitution](.specify/memory/constitution.md) gilt für Produkt- und Implementierungsentscheidungen. Die Projekt-Skills liegen unter `.agents/skills`.

- Halte Gerätekommunikation, Datenbank und Darstellung getrennt. Serialisiere Geräteabfragen und validiere Antworten vor der Speicherung.
- Der Probe-Code erlaubt ausschließlich feste READ-Abfragen. Für spätere Historienabfragen gelten die Anforderungen in [historical-data.md](docs/historical-data.md).
- Belege Protokollannahmen mit Quelle, Simulator oder Modell und Firmware. Halte unbekannte Werte, Lücken und gemessene Nullwerte getrennt.
- Führe für Änderungen am Probe-Code `flutter analyze` und `flutter test test/probe_test.dart` aus. Vergleiche Protokolländerungen mit dem Referenzsimulator.
- Halte Anlagendaten aus Fixtures und Repository heraus. Dokumentiere Herkunft und Lizenz übernommener Quelltexte.

## Android-Signierung und Veröffentlichung

| Kanal | Paket | Schlüssel und SHA-256 des Zertifikats (hex) |
| --- | --- | --- |
| GitHub `dev-latest` | `de.klerx.solarlocal.dev` | Dev `f9ed5114e20ca7267d7b4944726eac09b64762eb29e20a55f210c931e42f6f2d` |
| GitHub Beta/Stable und installierte APKs aller Play-Tracks | `de.klerx.solarlocal` | Produktion `e538a19e7776ff520b6aeb4df47acce582f86ab07e78a1ce096641c8202367fa` |
| Nur AAB-Upload an Google Play | `de.klerx.solarlocal` | Upload `9cefc32cf245718ddb6cb89cc105c4525f3cc36f9457ccb61d8acebd1bd22ca2` |

- Google Play signiert die ausgelieferten APKs mit einer importierten Kopie des Produktionsschlüssels. Signiere GitHub-Beta und Stable mit demselben Schlüssel, nie mit dem Upload-, Debug- oder Dev-Schlüssel. Dev bleibt eine separate App mit eigenen Daten.
- Verwende für denselben Release das geprüfte Play-AAB. Erzeuge daraus mit Bundletool eine universelle APK und signiere sie mit dem Produktionsschlüssel. Für Updates muss der Versionscode höher sein als der höchste über GitHub oder Play verteilte Code des regulären Pakets. Teste den Kanalwechsel, bevor du ihn als funktionierend bestätigst.
- Prüfe Paket, Version, Signatur und vollständigen Zertifikatsfingerabdruck (AAB: `jarsigner` und `keytool`, APK: `apksigner verify --print-certs`) sowie 16-KB-Ausrichtung und Lizenzhinweise. Stoppe bei Abweichungen. Ersetze Schlüssel nicht eigenmächtig. Halte private Schlüssel und Passwörter aus Repository, Logs und Chat heraus.
- Veröffentliche nur nach Freigabe. Markiere für GitHub-Betas den getesteten Commit mit `vX.Y.Z-beta.N` und veröffentliche APK und SHA-256-Datei als Pre-Release. Lade beide anschließend ohne Anmeldung herunter und vergleiche die Prüfsumme mit der lokal geprüften APK. Stable erfordert eine eigene Freigabe.

## Tests

- Halte vor Teständerungen kurz fest, welches Risiko der Test abdeckt und welches Ergebnis beobachtbar sein soll. Wähle die kleinste Testebene, die den Fehler zuverlässig erkennen kann.
- Prüfe fachliches Verhalten anhand relevanter Grenz- und Fehlerfälle. Ersetze bei Bedarf externe Abhängigkeiten und teste die betroffene Logik über ihren regulären Einstiegspunkt. Bei Fehlerkorrekturen soll mindestens ein Test nach Möglichkeit am alten Verhalten scheitern.
- Prüfe nach der Umsetzung, ob die Assertions das erwartete Verhalten belegen. Führe die betroffenen Tests aus und gib an, wenn ein Lauf aussteht.
- Nutze `flutter-add-widget-test` für Flutter-Widget-Tests und `flutter-add-android-integration-test` für Tests des Zusammenspiels von App, Android und RCT-Simulator.
