# Huawei-Anbindung (experimentell)

## Umfang und Einrichtung

Der SUN2000-Adapter liest lokal über Modbus TCP. Hersteller, Port und Geräteadresse werden pro Profil gespeichert und mit Gerätesicherungen exportiert. Alte RCT-Profile bleiben lesbar; nach einer erfolgreichen Änderung wird der vollständige Profilstand atomar unter `inverterProfilesV2` gespeichert. Der alte Schlüssel bleibt zur Datenbewahrung bestehen und wird danach nicht mehr verwendet. Ein Downgrade übernimmt neue Profile nicht.

Huawei wird per lokaler IP eingerichtet. Bei freigegebenem Modbus TCP erlaubt **Direkt am Wechselrichter** die Angabe von Port und Unit-ID (0–247; bei Dongles die Adresse des Wechselrichters). **Über Huawei EMMA** verwendet den Anlagen-Endpunkt auf Unit-ID 0 und normalerweise Port 502. **Automatisch** beginnt mit dem gewählten Wechselrichter und prüft beim beobachteten Gateway-Fehler am Zähler auf EMMA. Die Verbindungsart wird pro Profil gespeichert. Die Verbindung verwendet Modbus TCP ohne TLS.

Die Suche prüft nach einer SUN2000-Kennung am selben Anschluss zusätzlich die Geräteadresse 2. Gleiche Seriennummern erscheinen pro Anschluss nur einmal. EMMA liefert die Anlage über ihre eigene Geräteliste. Die Erkennung zweier direkter Geräte wurde mit synthetischen Modbus-Antworten in `test/inverter_discovery_test.dart` geprüft.

## Fehler bei der Huawei-Verbindung eingrenzen

| Meldung | Was prüfen? |
| --- | --- |
| Nicht erreichbar oder Zeitüberschreitung beim Verbindungsaufbau | IP-Adresse im Router, Heim-WLAN statt Gastnetz und Port prüfen. Ein Timeout allein belegt weder einen ARP-Fehler noch eine gesperrte Schnittstelle. |
| Port lehnt die Verbindung ab | Lokalen Modbus-TCP-Port und Freigabe in FusionSolar prüfen. |
| Keine rechtzeitige Modbus-Antwort | Unit-ID und Gerätestatus prüfen. Für EMMA die Verbindungsart **Über Huawei EMMA** wählen. |
| Modell nicht unterstützt | Die lesbare Modellkennung passt nicht zur Auswahl. SUN2000 und EMMA sowie die Unit-ID abgleichen. |
| Ungültige Modbus-Antwort | Prüfen, ob der Anschluss das erwartete Modbus TCP ohne TLS liefert. Auch unvollständige Antworten oder ungültige Messwerte sind möglich. |
| Modbus-Fehler mit Nummer | Das Gerät hat mit einem Fehlercode geantwortet. Verbindungsart und Unit-ID prüfen und den Code bei Rückfragen angeben. |

### EMMA im Mesh: LAN funktioniert, WLAN nicht

In der Mesh-Übersicht prüfen, an welchem Zugangspunkt EMMA und das lesende Gerät angemeldet sind. Wenn möglich, dieselbe lokale Abfrage über LAN und WLAN vergleichen. Im selben IPv4-Subnetz kann Windows direkt nach einem fehlgeschlagenen Versuch mit `Get-NetNeighbor -IPAddress <EMMA-IP>` zeigen, ob die lokale Adressauflösung (ARP) funktioniert hat. `Unreachable` ohne gültige MAC-Adresse lokalisiert das Problem vor der Modbus-Abfrage. Testweise einen anderen Zugangspunkt nutzen und mit unveränderter Zieladresse erneut verbinden.

**Einzelbeobachtung:** Bei einer EMMA-A02 (SmartHEMS V100R025C00SPC142) an einer FRITZ!Box 5530 Fiber (FRITZ!OS 8.25) funktionierte die Adressauflösung über LAN, unter Windows im WLAN zunächst nicht. Nach dem Wechsel der EMMA zu einem Mesh-Repeater gelangen die automatische Adressauflösung unter Windows und Live-Abfragen unter Windows und Android ohne statischen ARP-Eintrag. Ob der andere Funkweg oder die Neuanmeldung ausschlaggebend war, ist ungeklärt. Das ist kein Nachweis eines allgemeinen Firmwarefehlers.

## EMMA-Anlagenwerte

Im Automatikmodus bleibt die Seriennummer des SUN2000 die Profilkennung. Nach bestätigter SmartHEMS-Kennung liest die App zuletzt die Seriennummer von EMMA (Unit 0, FC03, 30015, zehn Register) und speichert sie lokal als `siteSerial`, nicht im Diagnoseprotokoll. Damit haben dieselben Anlagenzähler bei automatischer und expliziter EMMA-Verbindung dieselbe Quelle. Bei Ablehnung, ungültiger Antwort oder Timeout bleiben die Messwerte erhalten, die Zählerquelle aber unbekannt – wie bei älteren Automatikmessungen ohne EMMA-Seriennummer. Der Wechsel der EMMA bei unverändertem Wechselrichter ist im Simulator in `test/emma_gateway_test.dart` geprüft.

Das [SmartHEMS-Registerhandbuch V100R025C00SPC100, S. 6](https://www.photovoltaikforum.com/core/file-download/514695/) nennt 30342 „Inverter energy yield today“ und 30346 „PV yield today“. Beide Zähler sind U32 mit Faktor 0,01 kWh. 30346 ist nicht als gemessene DC-Eingangsenergie definiert. Aus dem Quotienten lässt sich daher kein Wirkungsgrad ableiten. Im Tagesvergleich ohne weitere Erzeuger kann Verbrauch − Netzbezug + Einspeisung als Plausibilitätsprüfung dienen, nicht als Ersatz für einen fehlenden Zähler. Bei höherem Wechselrichterertrag und gemeldeter Nullentladung bleibt die Differenz ungeklärt; fehlende Speicherdaten sind keine Nullmessung.

Die App liest Anlagenwerte per FC03 und fragt die Geräteliste mit FC2B/0E ab. Sie übernimmt aktuelle PV-, Haus-, Netz- und Speicherleistung (30354–30361), bevorzugt die Netzleistung des eingebauten Zählers (31657), verwendet positiven Netzbezug und rechnet die Batterieleistung auf positive Entladung um. Für Tages- und Gesamtenergien verwendet sie die PV-, AC-, Netz-, Speicher- und Verbrauchszähler von EMMA. Ein gemeldeter Haus-Gesamtwert unter dem Tageswert bleibt als Rohwert in den technischen Details gekennzeichnet. Bei expliziter EMMA-Verbindung liest die App die Leistungen und Tageserträge der erkannten SUN2000 zusätzlich einzeln.

Bei expliziter EMMA-Verbindung fragt die App für bis zu acht erkannte SUN2000 den Gesamtertrag ab (FC03, 32106, zwei Register, U32 × 10 Wh wie beim Direktzugriff). `emmaInverter${unit}TotalWh` steht in Gerätedetails, Verlauf und CSV separat zur Verfügung und wird weder zum Anlagenzähler 30344 addiert noch als dessen Ersatz verwendet. Bei Ablehnung, ungültiger Antwort oder `0xffffffff` bleibt der Einzelwert unbekannt. Ein Timeout beendet die Verbindung; bereits gelesene Werte bleiben erhalten, weitere Einzelzähler bleiben unbekannt. Die Weiterleitung von 32106 über EMMA ist nur mit dem Simulator in `test/emma_gateway_test.dart` geprüft.

Für Einzelzähler mit gültigem Gesamtertrag wird anschließend die Seriennummer des SUN2000 abgefragt (FC03, 30015, zehn Register). Die Modbus-ID allein ist kein Gerätebeleg. Bei fehlender oder geänderter Kennung bleibt der Stand sichtbar, die Differenz entfällt. Geprüft mit dem lokalen EMMA-Simulator.

EMMA liefert den Verbrauch (30324), den AC-Ausgang der Wechselrichter (30342) und die PV-Erzeugung (30346) als separate Tageszähler in 0,01 kWh. Die App addiert die Einzelwerte der Wechselrichter nicht zum Anlagenwert. SOC (30368) ist der tatsächliche Ladestand in 0,01 %. [EMMA-Registerübersicht](https://modbusconnect.com/configurations/huawei-emma)

Der FusionSolar-Anlagenbericht unterscheidet „PV Yield“ (netto) und „Inverter Yield“. Der Hinweis zu „Yield today“ nennt den Eigenverbrauch des Systems und Speicherverluste als Abzüge. Die EMMA-Register 30346 und 30342 sind deshalb nicht ohne Abgleich als FusionSolar-Nettoertrag auszuweisen. Das [SmartHEMS-Registerhandbuch, Ausgabe 01, S. 5–6](https://devicelib.my-gekko.com/download_docu.php?ext=pdf&fname=SmartHEMS+V100R024C00+MODBUS+Interface+Definitions.pdf&id_pk=280) führt die von den Wechselrichtern aufgenommene Energie als Gesamtwert (30302). Für eine Tagesdifferenz sind validierte Zählerstände an der Tagesgrenze nötig. Die App zieht keine pauschalen Verluste ab.

Bei expliziter EMMA-Verbindung, ruhender Batterie und SOC bis 20 % liest die App per FC03 an den erkannten SUN2000 den Speicherstatus (37762). Bei genau einem laufenden Speicher (2) und sonst nur Offline-Status (0) vergleicht sie dessen SOC (37760) mit EMMA und liest die Entladegrenze (47082). Beide SUN2000-Werte sind in 0,1 %. Bei fehlenden oder widersprüchlichen Werten entfällt der Reservehinweis. Der Ladestand bleibt unverändert. Es werden keine Einstellungen geschrieben. Quellen sind [Huawei SUN2000MA Modbus Interface Definitions, Ausgabe 08, Register 37760, 37762 und 47082](https://www.photovoltaikforum.com/core/file-download/501450/), der Lesetest über SmartHEMS V100R025C00SPC142 und der synthetische Test in `test/emma_gateway_test.dart`.

Für in der Geräteliste erkannte Huawei SCharger und Anschlüsse verwendet die App die gemeldeten Unit-IDs. Sie liest Spannung, Strom, Ladeleistung, Status, Energie und Temperatur, soweit die Geräte diese Werte bereitstellen. Eine manuell eingerichtete Wallbox hat Vorrang.

## SUN2000-Abfragen

Es werden ausschließlich feste FC03-Leseabfragen gesendet. Big Endian für Register und 32-Bit-Werte. Die Pflichtwerte sind Modell (30000, 15 Register), Seriennummer (30015, 10) und AC-Leistung (32080, 2). Der Modellname muss mit SUN2000 beginnen. Weitere Werte sind optional:

| Adresse | Wert | Umrechnung in der App |
| --- | --- | --- |
| 32064 | PV-Eingangsleistung, I32 | W |
| 32114 / 32106 | Tages-/Gesamtertrag, U32 | Rohwert × 10 Wh |
| 32087 | Temperatur, I16 | Rohwert / 10 °C |
| 32085 | Frequenz, U16 | Rohwert / 100 Hz |
| 37100 / 37113 | Zählerstatus / Netzleistung, I32 | Nur bei Status 1; Netzleistung negieren |
| 37762 / 37765 | Speicherstatus / Speicherleistung, I32 | Nur bei Status 1–4; Leistung negieren |
| 37760 | Speicher-SOC, U16 | Rohwert / 1000; außerhalb 0–1 unbekannt |

Die App verwendet Netzbezug positiv, Batterieentladung positiv. Hausleistung ist AC-Leistung plus Netzbezug. Batterieleistung darf nicht erneut addiert werden. Ohne online gemeldeten Netzzähler bleibt Hausleistung unbekannt. Die AC-Energie wird als AC-Ertrag bezeichnet und nicht als PV-DC-Ertrag ausgegeben. Speicheranzahl und Kapazität in Ah werden nicht aus Status oder kWh geschätzt.

U16/U32-All-One-Werte und die I16/I32-Grenzmarkierungen bleiben unbekannt. Ein gemessener Nullwert bleibt Null. Eine explizite Modbus-Ausnahme 02 für ein optionales Register bedeutet nicht verfügbar. Beim Zählerstatus über EMMA bedeutet die beobachtete Ausnahme 03 ebenfalls nicht verfügbar. Timeout, Verbindungsende, ungültige Frames und andere Modbus-Ausnahmen verwerfen den gesamten Abruf. Bereits angezeigte/archivierte Werte bleiben erhalten. Antworten werden auf Transaktions-ID, Protokoll-ID, Unit-ID, Funktionscode, Frame- und Nutzdatenlänge geprüft; fragmentierte TCP-Antworten werden zusammengesetzt.

## Wallbox

`readHuaweiWallbox` implementiert ausschließlich die **direkte Northbound-Modbus-TCP-Schnittstelle V1.0**. Für Anlagen mit EMMA gibt es den separaten Anlagenzugang oben. Eine feste FC03-Abfrage liest 14 Register ab `0x1000`: drei Spannungen (U32 / 10 V), drei Ströme (U32 / 10 A), Ausgangsleistung (U32 × 100 W). Geräteadresse standardmäßig 0, alternativ gemäß Gerätekonfiguration 0–247 oder 255. Der Port ist konfigurierbar.

Die Messregister enthalten keine Modell-/Seriennummer und keinen verlässlichen Stecker- oder Fahrzeugstatus. Die App zeigt daher die manuell gewählte Verbindung und den aus Ausgangsleistung abgeleiteten Ladehinweis; keine vorgetäuschte Geräteidentifikation, keinen Fahrzeug-SOC. Werte außerhalb plausibler Grenzen (800 V, 100 A, 24 288 W) bleiben unbekannt. Eine vollständig unbrauchbare Antwort wird verworfen. Einstellungen werden erst nach erfolgreichem Lesen gespeichert. Fehlgeschlagene Abrufe behalten Werte mit Zeitstempel und Fehlerhinweis. Die Wallbox wird separat vom Wechselrichter und nur im App-Vordergrund abgefragt; ihre Leistung wird dem Hausverbrauch nicht noch einmal zugeschlagen. Ein Verlauf der Wallbox ist noch nicht implementiert.

## Quellen und Lizenz

Eigenständige Dart-Implementierung, kein Quelltext aus den Referenzprojekten übernommen. Die PDFs werden nicht mitgeliefert. Registerzahlen und Einheiten wurden mit folgenden öffentlichen Referenzen abgeglichen:

- Huawei, [Solar Inverter Modbus Interface Definitions, Issue 04, 2023-01-10](https://studylib.net/doc/28074698/solar-inverter-modbus-interface-definitions), insbesondere Speicher und Zähler.
- Huawei, [Solar Inverter Modbus Interface Definitions V3.0, 2023-01-17](https://device.report/m/9adddd8e6019913ec3922e456e2c96bcb502b2479e0c4722b2b58775b922430d.pdf), AC-Messwerte und Protokollrahmen.
- [huawei-solar-lib Registerreferenz](https://github.com/wlcrs/huawei-solar-lib/blob/2c5162f718dbf76ed8867e80e38243a23272b9eb/src/huawei_solar/registers.py) (GPL-3.0; nur als Referenz gelesen, kein Code übernommen).
- Huawei, [Northbound Modbus-TCP Interconnection Protocol for AC Chargers, V1.0, 2023-08-04](https://github.com/user-attachments/files/30915349/Northbound.Modbus-TCP.Interconnection.Protocol.for.AC.Chargers.pdf), Abschnitte 1.2 und 4.4.1.
- Huawei, [SmartHEMS V100R024C00 Modbus Interface Definitions](https://devicelib.my-gekko.com/download_docu.php?ext=pdf&fname=SmartHEMS+V100R024C00+MODBUS+Interface+Definitions.pdf&id_pk=280), Anlagenwerte und Geräteliste.
- [Verbindungsvarianten des Huawei-Solar-Projekts](https://github.com/wlcrs/huawei_solar/wiki/Connecting-to-the-inverter).

## Nachweis und Grenzen

Die Tests verwenden ausschließlich synthetische TCP-Antworten. Sie belegen Parsing, Skalierung, Vorzeichen, Fehlerverhalten und Profilspeicherung. **Anlagenwerte, beide SUN2000 und SCharger wurden über EMMA-A02 (SmartHEMS V100R025C00SPC142) auf echter Hardware ausgelesen.** Für die direkt angebundene Wallbox steht der Hardwareabruf noch aus. Eine gefundene Routerbezeichnung allein belegt weder Erreichbarkeit noch Firmware- oder Protokollkompatibilität. Insbesondere die tatsächliche Verfügbarkeit der direkten Northbound-Schnittstelle des SCharger ist offen; keine pauschale Zusage für SCharger-Firmware. Es werden keine Firmware-, Betriebs- oder Netzwerkeinstellungen verändert und keine Ladevorgänge gesteuert.

Erster Hardware-Abnahmetest: explizit gewähltes eigenes Gerät, Modell und Firmware lokal notieren, genau einen Abruf starten und PV/AC, Netzrichtung, Batterierichtung, SOC sowie Wallboxleistung mit Herstelleranzeige vergleichen. Gerätenamen, Adressen, Seriennummern und Messdaten nicht ins Repository übernehmen.

## Lokalen Zugang vor der Einrichtung prüfen

Eine in FusionSolar sichtbare Anlage ist nicht automatisch lokal erreichbar. Bei EMMA mit Installateurzugang in der Geräteinbetriebnahme unter **Einstellungen → Kommunikationseinstellungen → Modbus TCP** nachsehen. Beim WLAN/FE Smart Dongle kann die Option auch im Web unter **Überwachung → Überwachung → Dongle → Konfiguration** stehen. Die Menüs hängen von Firmware, Zugriffsrechten und Sprache ab.

Den lokalen Modbus-TCP-Port in die App übernehmen (EMMA üblicherweise 502). Der Serverport eines externen Managementsystems ist dafür ungeeignet. Bei eingeschränktem Zugriff die lokale Adresse des lesenden Geräts prüfen. Die Zieladresse in Solaranlage ist dagegen die IP der EMMA, des Dongles oder des Wechselrichters. Nur im vertrauenswürdigen Heimnetz verwenden, ohne Portweiterleitung. Bei fehlender Freigabe den Installationsbetrieb fragen. Die App ändert weder FusionSolar noch Geräteeinstellungen.

Quellen sind der [Huawei EMMA Quick Guide, Abschnitt 9](https://ske-solar.com/fileadmin/user_upload/QuickGuide_EMMA_V02_2025-01-15_EN.pdf#page=49) und das [FusionSolar SmartPVMS Benutzerhandbuch, Abschnitt 9.6](https://info.support.huawei.com/Energy/info/en_US/solar/docView/EDOC1100612094).
