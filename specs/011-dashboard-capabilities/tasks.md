# 011 – Aufgaben (Entwurf)

- [ ] T01 Stand von dev, #47, #49 und #50 prüfen. Vorhandene lokale Änderungen nicht überschreiben. Spec Kit Analyze vor Implementierung; Konflikte mit der Spec im Chat klären.
- [ ] T02 FR-01/02: Mit `flutter-add-widget-test` gleiche synthetische Tageswerte für RCT und Huawei darstellen. Kartenfolge, Genauigkeit, DE/EN, Detailnavigation und fehlenden Zähler bei direktem SUN2000 prüfen. Fehler am alten Verhalten belegen.
- [ ] T03 FR-03: Vorhandene Tests in `test/probe_test.dart` für beide Vorzeichen, Null, ungültige andere Zähler und Serialisierung auf aktueller Basis ausführen. Kein doppelter Fix.
- [ ] T04 FR-02/04: Tests für Messwert → Ausfall → Wiederkehr, Gerätewechsel, keine Batterie, unbekannte Anzahl mit SOC, 0 %, 0 W und inaktive Wallbox. Fehlende Abdeckung vor Änderung rot nachweisen.
- [ ] T05 FR-01/02: Herstellerabfrage in `lib/main.dart` und `lib/dashboard_widgets.dart` durch gemeinsame Kartenauswahl ersetzen; Tageswerte und Navigation prüfen.
- [ ] T06 FR-04: Sichtbarkeit in Übersicht und Energiefluss abgleichen. Bereits unterstützte separate Wallboxansicht erhalten; kein Umbau gemäß #35 ohne eigene Entscheidung.
- [ ] T07 Alle FR: Flutter-Analyse, betroffene Tests und Gesamtsuite, schmale Anzeige und große Schrift prüfen. Lokale Validierung und Spec Kit Converge ausführen. Belege und offene Punkte im Chat vorlegen, keine eigenständige Merge-Entscheidung.
