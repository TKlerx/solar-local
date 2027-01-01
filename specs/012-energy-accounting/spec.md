# Vergleichbare Energiekennzahlen

**Status:** Entwurf · 02.01.2027 · Baut auf [011](../011-dashboard-capabilities/spec.md) auf.

## Nutzerszenarien und Abnahme

### P1 – Vergleichbare Tageskennzahlen
Als Betreiber möchte ich wissen, welcher Anteil der Erzeugung vor Ort bleibt und welcher Anteil des Verbrauchs lokal gedeckt wird.

- FR-01: Für denselben lokalen Tag und dieselbe Anlage ohne Speicher oder weitere Quellen gilt bei bekannter AC-PV-Erzeugung: Eigenverbrauchsquote = (Erzeugung − Einspeisung) / Erzeugung; Autarkiegrad = (Verbrauch − Bezug) / Verbrauch. Bei 10 kWh Erzeugung, 4 kWh Einspeisung, 8 kWh Verbrauch und 2 kWh Bezug ergeben sich 60 % und 75 %.
- FR-02: PV-Eingang, Wechselrichterausgang und Anlagensumme bleiben unterscheidbar. Keine automatische Gleichsetzung nach Hersteller. Bei fehlenden Eingaben, inkompatiblen Zeiträumen, ungültigem Anteil oder Nenner null bleibt die betroffene Quote unbekannt. Nachtbetrieb mit gemessenen 0 kWh Erzeugung und reinem Netzbezug bedeutet bei positivem Verbrauch 0 % Autarkie, aber keine Eigenverbrauchsquote.

### P1 – Speicher und mehrere Erzeuger
Als Nutzer möchte ich gespeicherten Netzstrom nicht als Solarstrom ausgewiesen bekommen.

- FR-03: Laden und Entladen nicht erneut auf einen bereits saldierten AC-Wert anrechnen. Bei Netzladung, Batterieeinspeisung oder unklarer Herkunft keine ungesicherte PV-Zuordnung. Nur fachlich begründete Näherungen als Schätzung anzeigen, sonst die betroffene Quote auslassen. Keine Herkunft aus momentaner Inaktivität ableiten.
- FR-04: Fehlt bei zwei Wechselrichtern die Anlagenleistung, darf die Leistung eines Einzelgeräts nicht als Gesamtleistung erscheinen. Gerätewerte bleiben in den Details verfügbar.

### P2 – Wallbox als Teilverbrauch

- FR-05: Bei 13 kW Hauslast einschließlich 11 kW Ladeleistung bleiben es 13 kW Gesamtlast. Nur bei bestätigter gemeinsamer Messgrenze dürfen 2 kW übrige Last abgeleitet werden. Ohne Wallbox bleibt die Hauslast unverändert.

## Erfolgskriterien

Für beide Hersteller stimmen Übersicht, Details und Verlauf bei denselben Eingaben und Zeiträumen überein. Alle Beispiele sind mit synthetischen Messungen prüfbar. Keine Quote außerhalb 0–100 %, keine erzwungene Begrenzung ungültiger Ergebnisse.

**Abgrenzung:** Keine Simulation der Batterieherkunft, keine Portalnachbildung. Bestehende Archivwerte bleiben lesbar.
