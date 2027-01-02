# 012 – Messgrenzen und Energiekennzahlen

Grundlage: [Spec](spec.md), Planung #52, Implementierungsbasis 9714a98 (#56). Lokale Berechnung ohne zusätzliche Geräteabfragen, persistierte Felder oder Änderung alter Archive.

## Vertrag

- Nur Tageswerte einer einzelnen Messung kombinieren, keine Werte aus anderen Geräten oder Intervallen ergänzen. Wh intern, Prozent nur bei endlichen plausiblen Operanden. Kein Klemmen auf 0 oder 100.
- Anlagen-AC als Schätzbasis bei bestätigter Speicherfreiheit ohne Speicherzähler oder bei zwei expliziten Tagesnullwerten für Ladung und Entladung. Letztere belegen keine Abwesenheit des Speichers. Nie den AC-Wert eines einzelnen Wechselrichters als Anlagenersatz einsetzen. Rohwerte für PV und AC getrennt behalten. Fehlt diese Basis, bleibt die bisherige PV-Quote ausdrücklich eine Schätzung, kein Herkunftsnachweis.
- Eigenverbrauchsquote und Autarkiegrad als Schätzungen kennzeichnen. Antippen erklärt Berechnung und Grenzen auf Deutsch und Englisch. Laden und Bezug bzw. Entladen und Einspeisung am selben Tag belegen weder Gleichzeitigkeit noch Herkunft und schließen plausible Schätzungen nicht aus. Fehlende Speicherzähler nicht als gemessene Null ausgeben.
- Bei identifizierter EMMA bleiben fehlende Anlagenwerte unbekannt. Gerätewerte sind weiterhin in den Details verfügbar. Direktverbindung und die bereits saldierte Hauslast einschließlich Wallbox bleiben unverändert.

## Prüfung

Synthetische Messungen, echte Lese-Einstiegspunkte gegen lokale Simulatoren, vorhandene Archiv- und Widget-Tests. Bestehende RCT-Vorzeichentests bleiben erhalten. Keine ungeprüfte Übernahme neuer Register. Keine Rückrechnung aus Portaldaten.
