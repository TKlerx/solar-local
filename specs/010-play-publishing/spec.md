# Google Play: Zugriff vor Auslieferung prüfen

R1: Der Betreiber kann für Test und Produktion getrennt feststellen, ob Play die jeweilige Identität für SolarLocal akzeptiert. Nur ein manueller Lauf von dev ist zulässig. Produktion verlangt die Freigabe des Betreibers. Keine App-Änderung, kein Upload, kein Edit und kein Rollout.

R2: Erfolg verlangt generierte APKs für de.klerx.solarlocal, Versionscode 11, mit dem bekannten Produktionszertifikat. Bei fehlender Berechtigung, falschem Zertifikat oder unvollständiger Antwort scheitert der Lauf ohne sensible Ausgaben. Lesezugriff belegt keine Schreibrechte.

R3: Spätere interne Auslieferung nur nach erfolgreicher CI für App-Änderungen, mit separatem Upload-Schlüssel, monotonem Versionscode und deutschen und englischen Hinweisen. Kein automatischer Produktionsstart.

R4: Spätere Produktion übernimmt ausschließlich eine explizit freigegebene, bereits getestete Version ohne Neubau. Nach jeder Auslieferung den Track prüfen. Bestehende GitHub-Verteilung bleibt unverändert.
