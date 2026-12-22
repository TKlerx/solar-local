# Android-APK in GitHub Actions signieren

Als Maintainer möchte ich nach erfolgreicher Android-Validierung genau das geprüfte APK für die direkte Installation signieren, ohne den Schlüssel an den Build oder an Pull Requests weiterzugeben.

- Nur ein manueller Lauf auf `dev` mit expliziter Auswahl und Freigabe der Umgebung `android-signing` darf den Produktionsschlüssel verwenden. Vor der Freigabe Workflow, Signierskript und Commit prüfen.
- Das signierte APK muss genau das erwartete Zertifikat tragen. Fehlende Zugangsdaten, Fehler oder ein anderer Fingerabdruck dürfen kein signiertes Ergebnis zur Weitergabe erzeugen. Mit Wegwerfschlüssel am Validierungs-APK prüfen.
- Das separate Actions-Artefakt enthält APK und SHA-256-Prüfsumme. Kein automatischer GitHub Release, kein Play-Upload und keine Änderung der lokalen Signierung.
- Bedienung: Actions → Android validation → Run workflow → `dev` → `sign_apk` aktivieren. Nach Freigabe `solar-local-signed` herunterladen. Ein Update über eine Debug-Installation mit anderem Zertifikat ist nicht möglich; vor einer Deinstallation Daten sichern.
