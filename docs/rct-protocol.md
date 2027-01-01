# RCT-Protokoll

RCT Power Storage DC/AC und Power Inverter sprechen das RCT-Protokoll per TCP, üblicherweise auf Port 8899. Ein Standardframe enthält Startbyte, Kommando, Länge, 32-Bit-Objektkennung, Nutzdaten und CRC. Mehrbytewerte werden Big Endian übertragen. Reservierte Bytes werden escaped. Die Prüfsumme nutzt CCITT mit Startwert 0xFFFF und Auffüllen ungerader Eingabelängen. TCP-Segmente können mitten in einem Frame enden. [Protokollreferenz](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/docs/protocol_overview.rst)

| Objekt | Typ | Bedeutung |
|---|---|---|
| `0x7924ABD9` | String | Seriennummer |
| `0x4E49AEC5` | Float32 | AC-Wirkleistung des Wechselrichters in W |
| `0x400F015B` | Float32 | Batterieleistung in W, positiv bei Entladung und negativ beim Laden |
| `0x959930BF` | Float32 | SoC, laut OpenAmpere und evcc als Faktor von 0 bis 1 |
| `0x91617C58` | Float32 | Netzleistung in W, positiv bei Bezug und negativ bei Einspeisung |
| `0xDB11855B`, `0x0CB5D21B` | Float32 | Geglättete DC-Leistung der PV-Eingänge A und B in W |
| `0x1AC87AA0` | Float32 | Last im Haus abzüglich externer Erzeugung in W |
| `0x663F1452` | UInt8 | Anzahl gemeldeter Batterien |
| `0xB57B59BD` | Float32 | Vom Batterieregister gemeldete Kapazität in Ah |

Der Probe liest Seriennummer und Wechselrichter-AC-Leistung. Die Android-App liest zusätzlich die Dashboard-Werte in derselben Verbindung. Fehlende oder ungültige Antworten werden pro Messwert als unbekannt behandelt. Die App summiert PV-Eingang A und B, sobald beide Werte gültig sind. Die Hausansicht zeigt die Nettolast gemäß Register. Bei einer zusätzlichen Erzeugungsquelle kann sie vom absoluten Hausverbrauch abweichen. Die App zeigt Ah direkt an. Für eine Angabe in kWh fehlt eine verlässliche geräteübergreifende Angabe zur Nennenergie. [RCT-Register](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/src/rctclient/registry.py) · [evcc-Register und Vorzeichen](https://pkg.go.dev/github.com/evcc-io/rct#Identifier) · [OpenAmpere-Gerätedoku](https://github.com/Gr33ndev/OpenAmpere/blob/5f1f8a15387057e4597f42a4da4ea3d4eec5a01c/docs/devices/rct/power-storage.md)

Die Android-App fragt Tages- und Gesamtzähler in Wh und Temperatur-, Strom- und Spannungswerte als Float32 ab. Für die PV-Tageserzeugung summiert sie `energy.e_dc_day[0]` und `energy.e_dc_day[1]`. Die Batterie-Gesamtzähler entsprechen `battery.stored_energy` und `battery.used_energy`. `prim_sm.state` ist ein einzelnes Byte. Die optionale Gerätesuche verwendet ausschließlich den bestehenden festen READ der Seriennummer. Die Datentypen sind mit dem Register und dessen Decoder abgeglichen. Der Abgleich mit einem konkreten Wechselrichter und seiner Firmware steht aus. [Register](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/src/rctclient/registry.py) · [Decoder](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/src/rctclient/utils.py)

Der Referenzsimulator prüft den TCP-Austausch.

### Vorzeichen der Einspeisezähler

evcc kehrt das Vorzeichen von `energy.e_grid_feed_total` (`0x44D4C533`) um, bevor es die Einspeisung ausgibt. Die Home-Assistant-Integration für RCT Power bietet für denselben Zähler zusätzlich den Absolutwert an. Beides spricht für negative Werte bei Einspeisung, passend zur Netzleistung. Für den Tageszähler `energy.e_grid_feed_day` (`0x3C87C4F5`) ist dasselbe Vorzeichen eine Annahme ohne direkten Beleg. Die App speichert bei beiden Zählern den Betrag und akzeptiert damit beide Vorzeichen. Bei Erzeugung, Bezug und Verbrauch bleiben negative Zählerstände unbekannt. Der Abgleich mit einem Gerät steht aus. [evcc](https://github.com/evcc-io/evcc/blob/087c2eb3331d716ebfc9ada05a5001e1a1913148/meter/rct.go) · [Home-Assistant-Integration](https://github.com/weltenwort/home-assistant-rct-power-integration/blob/main/custom_components/rct_power/lib/entities.py)

Unter „Technische Messwerte“ stehen Leistung, Spannung sowie Tages- und Gesamtzähler je PV-Eingang. Auch die AC-Energiezähler des Wechselrichters und die Netzfrequenz werden direkt gelesen. Die AC-Zähler sind eigene Messgrößen. Für die gesamte PV-Erzeugung werden die beiden DC-Eingangszähler addiert, sobald beide gültig sind. Gerätename und Version der Steuerungssoftware stehen bei gültiger Antwort in der Verbindungsdiagnose. Die Autarkie- und Eigenverbrauchsquoten im Live-Bereich bleiben als Schätzungen aus den Tageszählern gekennzeichnet. [Objektregister](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/src/rctclient/registry.py) · [Zuordnung zur RCT-App](https://github.com/svalouch/python-rctclient/blob/636aabf077998f2e79f120acba3fcca160ff2026/docs/inverter_app_mapping.rst)

## Netzbezug und Batterieladung in der Live-Ansicht (#20)

Die Pfeile zeigen die Richtung am jeweiligen Messpunkt. „Bezug“ und „Lädt“ im selben Bild belegen nicht, dass die Batterie aus dem Netz lädt. Auch bei gleichzeitigen Messungen lässt sich daraus nicht ablesen, welcher Anteil der Leistung in den Haushalt oder in die Batterie fließt.

[Die synthetischen READ-Antworten](../test/probe_test.dart) liefern in zwei Fällen dasselbe Wertepaar (+1200 W Netz, −2200 W Batterie):

- Bei unveränderten Antworten meldet die PV zusätzlich 4820 W.
- Bei einem Wechsel von Bezug und ruhender Batterie zu Einspeisung und ladender Batterie liest die App den Netzwert **vor** dem Wechsel und die Batterieleistung **danach**. In keinem der beiden Zustände treten Bezug und Laden gemeinsam auf.

Die Abfragen erfolgen nacheinander; die PV-Werte sind zudem geglättet. [Die Diagrammtests](../test/energy_flow_diagram_test.dart) zeigen für das Wertepaar 1,20 kW Richtung Mitte und 2,20 kW Richtung Batterie. Bei Einspeisung und Entladung kehren sich die jeweiligen Pfeile um. Der SoC-Faktor 0,78 erscheint als 78 %. Auf 0 W gerundete Werte haben keinen Pfeil. Fehlende Werte gelten weder als Stillstand noch als Nachweis eines fehlenden Speichers.

## Ausstehender Gerätevergleich (#1)

Nur mit Zustimmung des Betreibers und rein lesend: Modell und Firmware soweit verfügbar notieren. Bei stabilen Bedingungen und bei einem Zustandswechsel PV, Hauslast, Wechselrichter-AC, Netz, Batterie und SoC mit Zeitangaben neben der unabhängigen Wechselrichter- oder Zähleranzeige erfassen. Vorzeichen, Einheiten, Pfeile und Aktualisierungszeiten vergleichen und prüfen, ob der Wechsel in den Abfragezeitraum fiel. Keine Anlagenkennungen, Rohprotokolle oder identifizierbaren Bilder veröffentlichen. Die Ursache der gemeldeten Beobachtung bleibt offen.
