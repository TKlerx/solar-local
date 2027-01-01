# Umsetzung

Python-Standardbibliothek. R1 erweitert tool/android_e2e.py um eine isolierte AVD und nutzt die bestehende Prozessverwaltung. R2 delegiert aus validate.py an vorhandene Prüfungen in tool/ci.py; Berichte bleiben lokal. R3 prüft PATH, JAVA_HOME und ANDROID_HOME in tool/android_preflight.py ohne SDK-Aufrufe. Nur Simulatoren, keine Änderung an App oder Geräteprotokoll.
