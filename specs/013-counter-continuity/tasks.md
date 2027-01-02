# 013 – Aufgaben

- [x] T01 FR-01: Geräte-, Standort- und Archivwerte unterscheiden, unbekannten Beginn erklären (DE/EN).
- [x] T02 FR-02: Widerspruch und Rohwert über Mitternacht und Archiv-Neustart erhalten. Geräte und Zähler isolieren.
- [x] T03 FR-03/04: 100 → 102 → 1 → 4, Gerätetausch, Messlücken, Wiederholung und Tageswechsel prüfen.
- [x] T04 FR-05: Optionale SUN2000-Zähler einschließlich nicht unterstützter Register am Simulator prüfen.
- [x] T05 FR-01/05: 4 und 6 MWh getrennt von 10 MWh darstellen. Keine Doppelzählung bei RCT.
- [x] T06: Archivkompatibilität, Analyse, Gesamttests und unabhängige Prüfung abschließen.

Lokaler Prüfstand einschließlich der Korrekturen aus 012: 224 Flutter-Tests bestanden, Analyse und `git diff --check` sauber. Die unabhängige Nachprüfung hat die offenen Befunde zu Zählerquelle, Beschriftung, Verlauf und Wechselrichtertausch geschlossen. Der Modbus-Simulator belegt bei wiederverwendeter Unit-ID eine Lücke nur für das getauschte Gerät und danach wieder gültige Differenzen, auch nach erneutem Öffnen der SQLite-Datenbank und Wiederherstellung der Sicherung. Die Weiterleitung durch reale EMMA-Hardware ist nicht bestätigt.
