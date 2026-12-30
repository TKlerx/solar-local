# Historische Daten

Der Hersteller dokumentiert den Export aus dem internen Datenlogger. `timeseries2csv.py` unterscheidet 5-Minuten-, Tages-, Monats- und Jahresauflösung und wählt dafür unterschiedliche Logger-Objekte. Bei Netzeinspeisung verwendet das Referenzwerkzeug etwa `logger.minutes_egrid_feed_log_ts` für 5 Minuten und `logger.day_egrid_feed_log_ts` für Tageswerte. Die verfügbaren Messgrößen, Einheiten und Vorhaltung sind pro Gerät zu prüfen. [Protokollbeschreibung](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/docs/protocol_timeseries.rst) · [Exportwerkzeug](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/tools/timeseries2csv.py)

## Wirkung der Abfrage

Das Referenzwerkzeug verwendet `WRITE (0x02)` mit einer streng ausgewählten Logger-OID und einem Zeitstempel als Abfrageparameter. Die Antwort enthält den wiederholten Abfragezeitstempel und Paare aus Zeitstempel und Float32. Im Probe ist nur `READ (0x01)` freigegeben. Vor der ersten Historienabfrage müssen Wirkung und Ziel-OID anhand der Referenzen und des eigenen Modells geprüft sein. Der spätere Aufruf darf ausschließlich fest freigegebene Logger-OIDs mit dem dokumentierten Abfrageparameter akzeptieren.

## Grenzen des Nachladens

Die Referenz berichtet ungefähr 90 Tage für feine Werte und im Mittel sieben Abfragen pro Tag und Reihe. Das sind Beobachtungen, keine Gerätegarantie. Modell, Firmware und Reihe können abweichen. Antworten sind begrenzt und werden rückwärts über den ältesten erhaltenen Zeitstempel paginiert. Gerätezeit kann im Zeitstempel wie UTC kodiert sein, obwohl sie lokale Wandzeit meint. Rohzeitstempel und Anlagenzeitzone müssen nachvollziehbar bleiben. [Exportwerkzeug](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/tools/timeseries2csv.py)

Ohne Dauerbetrieb ist Nachladen technisch plausibel, solange der Wechselrichter die Daten vollständig aufgezeichnet und noch vorgehalten hat. Ob drei Wochen in der Praxis zuverlässig aufholbar sind, braucht einen Gerätevergleich über 21 Tage inklusive Wiederholung, Abbruch und Wiederaufnahme. Der Referenzsimulator implementiert normale Leseantworten. Historienfehler und lange Loggerantworten erfordern synthetische Fixtures oder Hardware. [Simulatorgrenzen](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/docs/simulator.rst)

## Lokale Messlücken

Die Verlaufsansicht zeigt die letzten zehn Lücken zwischen archivierten Messungen des ausgewählten Geräts im gewählten Zeitraum. Maßgeblich sind UTC-Fünf-Minuten-Intervalle. Bei angrenzenden Hintergrundmessungen toleriert die App bis zu 20 Minuten Abstand. Vor dem ersten und nach dem letzten Messwert ist die Abdeckung unbekannt. Die Zeitgrenzen bezeichnen vorhandene Messpunkte. Sie können später die Bereiche für einen geprüften Logger-Import eingrenzen.
