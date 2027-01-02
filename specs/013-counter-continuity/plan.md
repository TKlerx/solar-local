# 013 – Zählerstände und Archivkontinuität

Grundlage: [Spec](spec.md), #53, aufbauend auf dem geprüften lokalen Stand von 012. Änderungen getrennt nach Transport, Speicherung, Berechnung und Darstellung.

- Geräte melden absolute Zählerstände. Den Beginn ihrer Laufzeit nicht aus dem ersten Archivpunkt ableiten. Keine Offsets oder Addition von Anlagen- und Gerätewerten.
- Widersprüchliche Hauszähler samt Rohwert erhalten. Den Befund pro Zählerquelle und Zähler über Tageswechsel und erneutes Öffnen bewahren. Im Automatikmodus bleibt die Profilkennung die des SUN2000. Anlagenzähler gehören jedoch zur EMMA: Ein Wechsel der EMMA unterbricht die Reihe, ein Wechsel des abgefragten Wechselrichters allein nicht. Ohne verifizierte Kennung keine geräteübergreifende Zuordnung.
- Im Verlauf auch Haus- und Netzzähler sowie Erträge auswählbar machen. Einzelwerte und ihre Quelle in den Details kennzeichnen. Einheiten, Tageswerte und absolute Stände nicht vermischen.
- Lokale Differenzen nur für denselben Zähler desselben Geräts zwischen zeitlich geordneten Beobachtungen. Bei Rücksetzung oder Wechsel eine Lücke, keine Null. Keine Verteilung über unbekannte Tage.
- Für SUN2000 hinter EMMA nur belegte optionale READ-Abfragen seriell ausführen. Die Anlagenmessung bleibt bei fehlenden Einzelwerten nutzbar.
- Prüfung: synthetische Zähler, lokale SQLite-Datenbank, Modbus-Simulator, echte Flutter-Widgets auf Deutsch und Englisch. Keine privaten Anlagendaten. Vor Freigabe Analyse, Gesamttests und unabhängige Prüfung.
