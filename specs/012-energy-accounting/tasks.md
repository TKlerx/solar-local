# 012 – Aufgaben

- [x] T01 FR-04: Automatik bei fehlender EMMA-Leistung und SOC im Zwei-Wechselrichter-Simulator reproduzieren. Anlagenwerte unbekannt, Gerätewerte sichtbar, direkte Verbindung unverändert.
- [x] T02 FR-01/02: Vergleichbare Messgrenzen für Tagesquoten prüfen: 60/75 %, Nacht, fehlende und nicht endliche Eingaben, abweichende PV-/AC-Zähler, ungültige Anteile.
- [x] T03 FR-03: Bei Ladung und Bezug bzw. Entladung und Export am selben Tag plausible Schätzungen erhalten. Vier Demos mit und ohne zusätzliche Speicherzähler vergleichen. Erklärungen (DE/EN) und Archiv-Rundreise prüfen.
- [x] T04 FR-05: 13 kW Haus mit und ohne 11 kW Wallbox bleibt 13 kW. Keine erfundene Restlast.
- [ ] T05 FR-01–05: Darstellung, Archivkompatibilität, Flutter-Analyse, Gesamttests, Spec-Kit-Abgleich und unabhängige Prüfung. Keine Freigabe aus Simulatorergebnissen ableiten.

Lokal auf 9714a98 mit Änderungen in `work/accounting-012`: 171 Flutter-Tests bestanden, Analyse und Formatierung sauber. Vorher 700 W statt unbekannt, 61,90 statt 60 %, NaN und unnötig ausgeblendete Schätzungen reproduziert. Bei 724 synthetischen Messpaaren aus vier Demos keine durch zusätzliche Speicherzähler verlorenen Quoten. Widget-Tests prüfen Zahlen und Erklärungen. Sichtprüfung und unabhängige Abnahme ausstehend.
