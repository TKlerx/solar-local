# Umsetzung

Phase 1 (R1–R2): Zwei separate GitHub-Workflows mit den bereits eingerichteten Umgebungen und OIDC-Bedingungen. Kurze Token nur für Android Publisher. Python-Standardbibliothek, festes GET generatedApks.list ohne Weiterleitungen. Keine Änderungen an App, Heimnetz, Speicherung oder Geräteprotokoll. Lokale Negativtests und actionlint vor zwei manuellen Läufen nach dem Merge.

Phasen 2–3 (R3–R4): Erst nach bestätigten Leseprüfungen in getrennten PRs. Vor Schreibzugriffen Freigaben, konkurrierende Versionsvergabe, Wiederanlauf und Fehlerfälle bei unklarem Commit-Ergebnis testen. Kein automatischer Release durch diesen PR.
