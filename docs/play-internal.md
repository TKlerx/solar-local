# Interner Play-Test für SolarLocal

Der Workflow **Play internal** auf `dev` hat zwei Betriebsarten. Ohne gesetztes `publish` prüft ein manueller Lauf wie bisher nur den Lesezugriff für Version 11. Die Produktion und die GitHub-APKs laufen unabhängig davon.

## Ersteinrichtung und Freigabe

1. Erst nach Review und Merge die Umgebung `play-internal` prüfen: ausschließlich Branch `dev`, passender OIDC-Provider und Test-Dienstkonto mit appbezogenen Testrechten. Keine Produktionsberechtigung. Hinterlege nach Freigabe **nur hier** `PLAY_UPLOAD_KEYSTORE_BASE64` (einzeiliges Base64 des Upload-PKCS12, Alias `solar-local-upload`) und `PLAY_UPLOAD_PASSWORD` (identisches Store- und Schlüsselpasswort). Keine Schlüssel im Repository oder in Logs.
2. Keine parallelen Änderungen in der Play Console vornehmen. Kontrolliere vor der ersten Freigabe, dass keine unveröffentlichten Änderungen zur Prüfung anstehen. Ein Play-Commit kann ausstehende Änderungen zur Prüfung einreichen. Eine bereits laufende Prüfung bricht der Workflow nicht ab.
3. Als Eigentümer auf GitHub **Actions → Play internal → Run workflow → dev** wählen. Nur mit `publish` wird tatsächlich auf `internal` veröffentlicht. Den ersten Upload im Play-Track und auf einem eingeladenen Gerät prüfen. Erst danach die Repository-Variable `PLAY_INTERNAL_AUTO` auf `true` setzen. Zum Pausieren die Variable entfernen; laufende Jobs gesondert prüfen.
4. Automatisch berücksichtigt werden Änderungen in `lib`, `android`, `assets`, `licenses` und an `pubspec.yaml` oder `pubspec.lock`, ohne Markdown. Die Android-Prüfung desselben dev-Pushs muss erfolgreich sein. Bei neuerem dev-Stand stoppt der Upload. Falls nur Dokumentation nachgefolgt ist, den aktuellen Stand nach erfolgreicher CI manuell freigeben.

## Ablauf und Wiederanlauf

Nur ein passender Release mit Status `completed` und gültigen Versionscodes zählt als ausgeliefert. Bei einem Entwurf oder ungültigen Daten stoppt der Lauf zur manuellen Prüfung. Der Workflow vergleicht `dev` vor dem Upload und unmittelbar vor dem Play-Commit mit der geprüften Commit-ID. Schlägt der zweite Vergleich fehl, verwirft er das offene Edit ohne Commit.

Der Workflow serialisiert Veröffentlichungen, liest Tracks, APKs und Bundles in einem temporären Play-Edit und wählt mindestens den Code aus `pubspec.yaml` und mindestens den höchsten sichtbaren Code plus eins. Bei separat verteilten GitHub-Releases muss der Code in `pubspec.yaml` höher als der zuletzt extern verteilte Code sein. Die Commit-ID als interner Releasename verhindert ein erneutes Ausliefern desselben aktiven Stands.

Gradle baut nur mit einem Wegwerfschlüssel. Ein separater Runner ersetzt dessen Signatur und prüft das AAB inklusive Upload-Zertifikat, Manifest, 16-KB-Konfiguration und Lizenzen. Vor dem Commit werden Versionscode und SHA-256 der Play-Antwort abgeglichen. Der Workflow setzt ausschließlich die interne Spur und liest sie anschließend in einem frischen Edit zurück. Das bestätigt keine Verfügbarkeit auf Endgeräten.

Bei Timeout nach `Committing internal` nicht blind neu starten: erst Commit-ID, Versionscode und Status in der Play Console abgleichen. Bei Versionskonflikt nach Prüfung den gesamten Ablauf mit neuer Code-Ermittlung starten. Keine automatische Wiederholung von Schreibzugriffen.

Offline: `python tool/test_ci.py` und `actionlint .github/workflows/play-internal.yml`. Mit einem lokal erzeugten Test-AAB zusätzlich `python tool/check_play_signing.py PFAD_ZUM_AAB PFAD_ZU_BUNDLETOOL VERSIONSCODE`. Der Test verwendet nur einen temporären Schlüssel.
