# Solaranlage Dev

Als Tester möchte ich über einen festen Link die letzte erfolgreiche Entwicklungsversion installieren und aktualisieren, ohne die reguläre App oder Preview und deren Daten zu ersetzen.

- Eigene Paket-ID `de.klerx.solarlocal.dev`, violettes Symbol, Name `Solaranlage Dev`, Versionsname mit `-dev.<Laufnummer>` und aufsteigender Android-Versionscode. Normal- und Preview-Builds bleiben unverändert.
- Pull Requests prüfen das Dev-APK ohne dauerhafte Schlüssel. Nur erfolgreiche Android-Läufe nach Push auf `dev` dürfen mit dem separaten Dev-Schlüssel signieren und den veränderlichen GitHub-Pre-Release `dev-latest` aktualisieren. Keine automatische Produktionsfreigabe.
- Paket, Name, Versionscode und Versionsname am APK prüfen, falsche Identität oder Signatur ablehnen. Prüfsumme und Commit veröffentlichen; ältere Läufe dürfen neuere nicht zurücksetzen. Nach Download Prüfsumme vergleichen.
- Abnahme auf Android: Normalversion und Dev parallel installieren, unterschiedliche Einstellungen speichern, neuere Dev-Version ohne Deinstallation einspielen und beide Konfigurationen prüfen.
