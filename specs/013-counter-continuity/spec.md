# Zählerstände und Archivkontinuität

**Status:** Entwurf · 02.01.2027 · Baut auf [012](../012-energy-accounting/spec.md) auf.

## Nutzerszenarien und Abnahme

### P1 – Aussagekräftige Gesamtwerte
Als Betreiber einer nachgerüsteten Anlage möchte ich erkennen, für welches Gerät ein Zähler gilt.

- FR-01: Geräte-, Anlagen- und lokal aufgezeichnete Summen getrennt benennen. Ohne bestätigten Beginn keine Gesamtsumme seit Inbetriebnahme versprechen. Eine später installierte EMMA löst keine automatische Korrektur aus.
- FR-02: Ein Gesamtverbrauch unter dem beobachteten Tagesverbrauch bleibt als widersprüchlicher Rohwert in den Details verfügbar. Wird der Tageszähler um Mitternacht zurückgesetzt, macht dies allein die zuvor erkannte Unstimmigkeit auch nach erneutem Öffnen nicht plausibel. Der Hinweis gilt nur für den betroffenen Zähler und das betroffene Gerät.

### P1 – Wechsel und Unterbrechungen
Als Nutzer möchte ich alte Messreihen auch nach einem Gerätetausch offline lesen können.

- FR-03: Bei kumulativen Ständen 100 → 102 → 1 → 4 kWh desselben Zählers ergeben sich 2 kWh, eine Lücke und 3 kWh. Kein negativer Verbrauch und keine künstliche Null. Auch ein Gerätetausch mit höherem Anfangsstand erzeugt keine Differenz zwischen Geräten.
- FR-04: Tageswechsel sind keine Rücksetzung eines Gesamtzählers. Wiederholtes Einlesen derselben Messung erzeugt keine zusätzliche Energie. Fehlende Intervalle nicht künstlich auf einzelne Tage verteilen.

### P2 – Einzelgeräte hinter EMMA

- FR-05: Unterstützte SUN2000-Gesamterträge auch hinter EMMA einzeln in den Details zeigen. Bei nicht unterstützter Abfrage bleibt die Anlagenmessung verfügbar. Bei 4 und 6 MWh Einzelwerten und 10 MWh Anlagensumme werden nicht 20 MWh angezeigt. Dasselbe Summierungsprinzip gilt für RCT.

## Erfolgskriterien

Alle Grenzfälle bleiben nach erneutem Öffnen des lokalen Archivs nachvollziehbar. Vorhandene historische Werte bleiben unverändert lesbar. Fehlende optionale Gerätedaten verhindern keine übrige Anzeige.

**Abgrenzung:** Keine rückwirkende Rekonstruktion unbekannter Erträge, keine festen Offsets, keine Änderungen an Geräteparametern.
