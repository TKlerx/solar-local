# Übersicht nach verfügbaren Messwerten

**Status:** Entwurf · 02.01.2027 · Voraussetzung: aktueller Stand von dev

## Nutzerszenarien und Abnahme

### P1 – Tageswerte unabhängig vom Hersteller
Als Betreiber möchte ich vorhandene Tageswerte direkt vergleichen, ohne die Geräteart kennen zu müssen.

- FR-01: Liefern RCT und Huawei gleichartige Tageswerte für PV, Verbrauch, Bezug und Einspeisung, erscheinen alle vier in gleicher Reihenfolge, Einheit und Genauigkeit. Ein einzelner Wechselrichter ohne Netzzähler zeigt seinen Ertrag, aber keine erfundenen Anlagenwerte.
- FR-02: Ein fehlender Wert bleibt unbekannt. Gemessene 0 Wh erscheinen als null. Fällt ein zuvor verfügbarer Wert aus, bleibt seine Bedeutung erkennbar; alte Werte dürfen nicht aktuell wirken.
- FR-03: Bei RCT ergeben −1200 Wh und +1200 Wh für den Einspeisezähler jeweils 1,20 kWh Einspeisung. Andere ungültige negative Energiezähler bleiben unbekannt.

### P2 – Optionale Geräte erkennen
Als Nutzer möchte ich Stillstand von fehlender Ausstattung unterscheiden.

- FR-04: Bestätigt fehlende Speicher und Wallboxen erhalten keine leeren Kacheln. Bei unbekannter Ausstattung behauptet die App keine Abwesenheit. Ein vorhandener Speicher mit 0 W oder 0 % bleibt sichtbar, ebenso eine inaktive angeschlossene Wallbox. Eine fehlende Modulanzahl ist kein Beleg für fehlenden Speicher.

## Erfolgskriterien

Alle Fälle sind in deutscher und englischer Darstellung prüfbar. Gleichwertige RCT- und Huawei-Beispiele liefern dieselben Tageskarten und Einheiten. Die bisherigen Detailansichten und erreichbaren Historien bleiben zugänglich.

**Abgrenzung:** Keine neuen Ertragsformeln oder zusätzlichen Geräteabfragen. PV- und Wechselrichterertrag bleiben getrennt.
