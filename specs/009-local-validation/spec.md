# Lokale Validierung

R1: Ohne Geräte-ID soll der Android-Test einen leeren, temporären Emulator starten und auch bei Fehlern aufräumen. Explizite Testemulatoren bleiben geöffnet. Einrichtung und Wiederherstellung laufen wie in CI.

R2: Entwickler können schnelle Prüfungen ohne Gerät, einzelne Schritte oder den gesamten lokalen Ablauf wählen. Vorschauen führen nichts aus. Fehler und unvollständige Läufe dürfen keinen Erfolg melden. Die bisherigen CI-Aufrufe bleiben gültig.

R3: Windows-Entwickler können offline fehlende Flutter-, JDK- und Android-SDK-Marker in einem Durchgang erkennen. Vollständige Marker ergeben Status 0, fehlende Status 2. Keine Installation oder Signierung.
