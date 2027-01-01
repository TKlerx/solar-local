# 011 – Umsetzungsplan zur Besprechung

Entwurf, 02.01.2027 · [Anforderungen](spec.md) · [Aufgaben](tasks.md)

## Ausgangslage und Entscheidung

Vergleichsbasis: dev 036ce42. Vor Umsetzung aktualisieren. In `lib/main.dart` steuert `isHuawei` über `showSiteTotals` sowohl Karten als auch Genauigkeit. RCT liefert bereits Tageswerte; direkte SUN2000 liefern nicht zwingend Anlagenwerte. PR #47 normalisiert RCT-Einspeisung bereits. Keine zweite Normalisierung.

## Datenvertrag und Darstellung

- Nur vorhandene Lesedaten nutzen. Kartenidentität nach Messgröße und Messgrenze, nicht nach Hersteller. PV und AC getrennt, nie addieren. Reihenfolge PV, Haus, Bezug, Einspeisung; Wh intern, kWh mit zwei Nachkommastellen in der Tagesübersicht, lokalisiert. Serienverweise beibehalten.
- Für die laufende Verbindung verfügbare Tageskarten aus belegten Fähigkeiten und gültigen Messungen bilden. Bei vorübergehendem Ausfall bleibt die Karte mit Gedankenstrich sichtbar. Gerätewechsel löscht den gemerkten Umfang. Kein alter Zahlenwert ohne Kennzeichnung. Keine neue Archivspalte.
- Optionales Gerät: bestätigte Abwesenheit blendet aus; bestätigte Präsenz erlaubt 0 W und 0 %. Unbekannt ohne Messwert erzeugt keine leere Kachel und keine Aussage über Abwesenheit. Unbekannte Modulzahl schließt gültigen SOC nicht aus. Widerspruch zwischen Abwesenheit und Live-Wert nicht als sichere Abwesenheit darstellen.
- Bestehende Geräteadapter und Diagnosewerte erhalten. Keine Netzschreibzugriffe, zusätzlichen Register, neuen Abhängigkeiten oder Berechnungen aus 012. Offline-Archiv unverändert.

## Integration und Aufsicht

Vor dem ersten Test lokale Diagnostik und Dashboard-Änderungen getrennt sichern, Stand von #49/#50 und Überschneidungen in Übersetzungen und Widget-Tests prüfen. Nur im isolierten Feature-Zweig arbeiten. Anforderungen und Testergebnisse im Chat prüfen; keine automatische Übergabe, Veröffentlichung oder Freigabe durch diesen Plan.
