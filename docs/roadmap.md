# Roadmap

1. **Recherche und Protokollprobe.** Live-READ in Dart mit Referenzsimulator abgleichen. Seriennummer und Leistung anschließend auf einem eigenen Power Storage DC oder AC vor Ort vergleichen.
2. **Historienprobe.** Eine Logger-Reihe über die dokumentierte Abrufoperation lesen. Datenformate, Aufbewahrung, Seitenlimits und drei Wochen Nachladen anhand echter Daten protokollieren.
3. **Lokales Android-Archiv.** Flutter-Oberfläche mit manueller Adresse, Live-Daten, Importstatus und Offline-Historie. SQLite mit wiederaufnehmbarem Import und Tests für Duplikate, Lücken und Zeitumstellung.
4. **Alltag und Veröffentlichung.** Geräteerkennung, Energiefluss und Batterieansicht, Diagramme, Deutsch und Englisch, Mock-Demo, Backup/Wiederherstellung, CSV, Android-APK und reproduzierbare GitHub-Actions-Builds.
5. **Weitere Plattformen und optionale Dienste.** iOS, Windows, Linux und gegebenenfalls macOS. Kontosicherung und Fernzugriff bei nachgewiesenem Bedarf spezifizieren.

## Energieanzeige für RCT und Huawei – Entwürfe vom 02.01.2027

Die folgenden Arbeitspakete vertiefen Punkt 4. Maßstab ist der normale Betrieb, nicht die Nachbildung eines Herstellerportals oder einer einzelnen Anlage.

| Reihenfolge | Spec und vorgesehener Branch | Abnahme | Audit |
| --- | --- | --- | --- |
| 1 | [011-dashboard-capabilities](../specs/011-dashboard-capabilities/spec.md) | Gleiche Messwerte ergeben dieselbe Übersicht. | AUD-01, 04, 05 |
| 2 | [012-energy-accounting](../specs/012-energy-accounting/spec.md) | Kennzahlen verwenden vergleichbare Messwerte; Speicher und Wallbox zählen nicht doppelt. | AUD-02, 03, 06, 09, 10 |
| 3 | [013-counter-continuity](../specs/013-counter-continuity/spec.md) | Gerätewechsel und Zählersprünge verfälschen das Archiv nicht. | AUD-07, 08 |

Je Phase erst zum Arbeitsbeginn vom aktuellen `dev` abzweigen, den Entwurf prüfen und mit Spec Kit Plan und Aufgaben erstellen. Je ein eigener PR gegen `dev`. Vor 011 die vorhandenen Korrekturen für RCT-Einspeisevorzeichen und Wallbox-Grenzwerte prüfen, nicht erneut implementieren. 012 nutzt die Fähigkeiten aus 011; 013 übernimmt die Messgrenzen aus 012.

Für alle drei Phasen: lokale, ausschließlich lesende Gerätekommunikation; synthetische Testfälle ohne Anlagendaten; bei Fehlern zunächst ein reproduzierbar fehlschlagender Test. Bestehende Gerätefunktionen und Archive müssen erhalten bleiben. Simulatorbelege und bestätigtes Hardwareverhalten getrennt dokumentieren.
