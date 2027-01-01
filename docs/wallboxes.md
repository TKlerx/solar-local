# Wallbox im Heimnetz auslesen

Die App liest Messwerte. Sie startet und beendet keine Ladevorgänge. Verwende ein vertrauenswürdiges Heimnetz ohne Gastnetz-Isolation. Gib die Schnittstellen nicht im Internet frei.

## Huawei mit EMMA

1. Prüfe in FusionSolar, ob der SCharger zur selben Anlage wie EMMA gehört.
2. Richte EMMA als Datenquelle der Anlage ein. Öffne das Wallbox-Symbol auf der Startseite. Bei „Über Huawei EMMA verbunden“ ist die Einrichtung abgeschlossen.
3. Prüfe die Messzeit über **Wallbox aktualisieren**. Bei „Bereit“ sind 0 kW normal. Unter **Phasenwerte** findest du die verfügbaren Ein- und Ausgangswerte.

## Direktverbindung

1. Öffne das Wallbox-Symbol. Wenn bereits eine Verbindung besteht, wähle **Verbindung ändern**.
2. Wähle dein Modell und öffne **Schritt für Schritt**. Prüfe die passende Schnittstelle wie unten beschrieben.
3. Übernimm die lokale IPv4-Adresse aus der Geräteliste des Routers. Nur für Huawei gibt es auch eine Suche. Port und Geräteadresse stehen bei Bedarf unter **Erweitert**.
4. Tippe auf **Verbinden und speichern**. Erst nach gültiger Messung ersetzt die App das bisherige Profil. Eine direkte Verbindung hat Vorrang vor EMMA. Entfernst du sie lokal, kann die App die von EMMA gemeldete Wallbox wieder anzeigen.

### Huawei SCharger

Prüfe die Northbound-Modbus-TCP-Freigabe. Die Suche prüft plausible Messwerte, da diese Schnittstelle keine Modellkennung liefert. Gleiche die Adresse mit dem Router ab. Siehe [Huawei-Register und Grenzen](huawei-protocol.md).

### go-e Charger

Aktiviere in der go-e App die lokale HTTP API v2 ab Firmware 051.4. Die Abfrage läuft unverschlüsselt über Port 80 ohne Cloud-Token.[1] Die alte API v1 hat andere Einheiten.

Die App liest nur `GET /api/status?filter=nrg`. Im Feld mit 16 Einträgen stehen ab Index 0 die drei Spannungen in V, ab Index 4 die Ströme in A und bei Index 11 die Gesamtleistung in W.[2]

### KEBA KeContact P30

Prüfe Modell und Firmware (c-series ab 3.10.16, x-series ab 1.11) sowie die lokale Modbus-TCP-Schnittstelle auf Port 502 mit Geräteadresse 255. Die Messung dauert mehrere Sekunden.

Die App liest mit FC03 jeweils zwei Register als U32 in Big-Endian-Reihenfolge mit 550 ms Abstand. Gesamtleistung in mW steht bei 1020, Spannungen in V bei 1040/1042/1044 und Ströme in mA bei 1008/1010/1012.[3]

### Messgrenzen

Bei go-e bezeichnet `var = 22` die 22-kW-Variante mit 32 A. Für `nrg` nennt die API die Reihenfolge der Messwerte, aber keine Obergrenze von 22 kW.[2] Der KEBA Modbus TCP Programmers Guide V1.03 führt in Abschnitt 3.8 ebenfalls 32 A auf. Abschnitt 3.10 beschreibt Register 1020 als Wirkleistung in mW (UINT32), ohne eine 22-kW-Grenze festzulegen.[3]

Bei 232 V je Phase, 32 A und Leistungsfaktor 1 ergeben sich dreiphasig 22 272 W. Die App akzeptiert deshalb auch Messwerte über der Nennleistung. Für die Plausibilitätsprüfung setzt sie 230 V plus 10 % an: 3 × 253 V × 32 A = 24 288 W. Das ist eine Annahme der App, keine Herstellergrenze. Gültig sind 0 bis einschließlich 24 288 W bei go-e bzw. 24 288 000 mW bei KEBA. Bei ungültiger Gesamtleistung verwirft die App die Messung, statt den Wert zu begrenzen oder als Null anzuzeigen.

Für Huawei SCharger gilt direkt und über EMMA dieselbe Obergrenze. Die Leistung kommt dort in Schritten von 100 W, der höchste akzeptierte Wert ist daher 24 200 W. Darüber bleibt nur die Leistung unbekannt, die übrigen Messwerte bleiben erhalten.

## Wenn keine Messung kommt

Prüfe zuerst das Heim-WLAN und die aktuelle IP im Router. Kontrolliere anschließend die lokale Schnittstelle und die Firmware. Eine funktionierende Hersteller-Cloud allein bestätigt keinen lokalen Zugriff. Fehlende Messwerte sind keine gemessenen Nullwerte. Die Direktverbindungen wurden bisher mit simulierten Antworten geprüft.

## Sources

[1] https://github.com/goecharger/go-eCharger-API-v2/blob/main/http-en.md
[2] https://github.com/goecharger/go-eCharger-API-v2/blob/main/API_KEYS_FIRMWARE/apikeys-en.md
[3] https://wallboxcenter.de/wp-content/uploads/2022/05/Keba-P30-Wallbox-Modbus.pdf
