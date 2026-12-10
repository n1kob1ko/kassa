# Ausfall der Signatur, DEP7 und DEP131 (Kassa 1.20.0)

Stand 2026-12-10. Auftrag von niko (Thread "DEP7 und DEP131 bei Ausfall
prüfen"): prüfen, ob die Kassa bei einem Ausfall der Signaturkarte korrekt
arbeitet und ob die Exporte, an denen das Finanzamt das erkennt (DEP7 und
DEP131), stimmen; fehlende Teile bauen. niko hat am 2026-11-29 gesagt, dass
Threads Routinefragen selbst entscheiden ("geh einfach alles durch ohne um
erlaubnis zu fragen"); dieser Entwurf ist darum Claudes Lesart und nicht von
niko freigegeben.

## Rechtslage (gelesen 2026-12-10)

- **§ 17 Abs. 4 RKSV:** Bei Ausfall statt der Signatur die Zeichenkette
  "Sicherheitseinrichtung ausgefallen" im Code, derselbe Hinweis gut sichtbar
  am Beleg; nach der Wiederinbetriebnahme ein signierter Sammelbeleg mit
  Betrag 0, der die Belege des Ausfalls erfasst, gespeichert im DEP.
- **Erlass des BMF vom 2.1.2026** (GZ 2025-1.047.659, BMF-AV Nr. 2/2026),
  Abschnitt 3.6.1: Der Sammelbeleg ist "unmittelbar nach dem letzten Beleg
  bei ausgefallener" Signaturerstellungseinheit zu erstellen. **"Aus dem
  Beleg muss der Beginn und das Ende des Ausfalles … hervorgehen (zB durch
  Angabe der jeweiligen laufenden Nummer)."** Meldung in FinanzOnline ohne
  unnötigen Aufschub, im Allgemeinen binnen einer Woche; ein Ausfall bis 48
  Stunden gilt als vorübergehend.
- **DEP7** (Abschnitt 3.2.1): JSON (UTF-8) nach Z 3 der Anlage zur RKSV.
  Menge und handelsübliche Bezeichnung sind nicht darin, "müssen aber auch
  nach dem 31.03.2017 ohne Strukturvorgabe exportierbar sein".
- **DEP131:** Kein Format des BMF. Der Name kommt von den Herstellern (bessa
  "E131", RetailForce, Appinnovo, hellocash) für den Export des ganzen
  Datenerfassungsprotokolls nach § 131 Abs. 1 Z 6 BAO, mit Menge und
  Bezeichnung, üblich als CSV mit Datensatzbeschreibung.

## Befund vor dem Bau (Code 1.19.0, 7pguhy@07672b5)

1. **Ausfall und Sammelbeleg sind gebaut und geprüft.** Bons im Ausfall
   tragen den Vermerk im Code und am Papier, der Umsatzzähler läuft weiter,
   vor dem ersten Bon nach dem Ausfall entsteht der signierte Sammelbeleg
   (Betrag 0), Aufgaben für die Meldung ab 48 Stunden. Die fünf Läufe mit
   dem Prüfwerkzeug des BMF (`tool/rksv/pruefen.sh`), drei davon mit Ausfall
   und Sammelbeleg (Probe, A-Trust, Karte), bestehen am 2026-12-10. Am
   2026-11-27 bestand auch nikos echte Testkarte einen Ausfall-Test.
2. **Lücke A:** Der Sammelbeleg nennt Beginn und Ende des Ausfalls nicht
   (Erlass 2026, 3.6.1). Er ist am Papier und in "Bons" nur "SAMMELBELEG".
3. **Lücke B:** Es gibt keinen Export mit Menge und Bezeichnung (DEP131).

## Ziele

- A: Jeder Sammelbeleg zeigt am Papier und in "Bons", welche Bons er
  erfasst: erster und letzter Bon des Ausfalls mit Nummer und Zeit, Anzahl.
- B: "Journal ausgeben (§ 131 BAO)" in der Karte "Signatur" speichert eine
  ZIP-Datei mit allen Bons des Zeitraums, ihren Zeilen (Menge, Bezeichnung,
  Preise, Steuersatz) und einer Datensatzbeschreibung.

**Nicht-Ziele:** kein neues Format für DEP7 (bleibt, wie es ist); kein
Protokoll der Stammdaten-Änderungen und keiner Änderungen an offenen
Bestellungen (eigene Stufe, falls die Steuerberatung es verlangt); keine
Änderung der Datenbank.

**Anti-Ziele:** Nichts darf den Verkauf aufhalten; der Export darf keinen
Schlüssel enthalten.

## Wege

- **A1 (gewählt):** Beginn und Ende beim Lesen des Bons aus dem Protokoll
  rechnen (Einträge mit Vermerk zwischen dem vorigen Sammelbeleg und diesem).
  Keine neue Spalte, wirkt auch für alte Sammelbelege.
- A2: Beim Schreiben des Sammelbelegs speichern. Braucht Datenbank 17, alte
  Sammelbelege blieben ohne Angabe. Verworfen.
- **B1 (gewählt):** ZIP mit drei Dateien: `belege.csv`, `positionen.csv`,
  `datensatzbeschreibung.txt`. CSV mit Strichpunkt, UTF-8 mit BOM,
  Dezimalkomma, CRLF: öffnet sich in Excel in Österreich direkt.
- B2: eine einzige CSV mit allen Zeilen und wiederholten Bon-Angaben. Ohne
  Beschreibung und schlecht lesbar. Verworfen.
- B3: Export auf dem Server. Der Server hat nicht jeden Bon sofort und es
  bräuchte die Verwaltung; das Tablet ist die Quelle. Verworfen (später
  möglich).

## Einzelheiten (Claudes Entscheidungen)

- Neues `OutageSpan` (erste und letzte Nummer, Zeiten, Anzahl) im
  `RksvStamp`, nur bei Sammelbelegen. Papier, immer deutsch, unter
  "SAMMELBELEG": "Ausfall der Sicherheitseinrichtung", "Beginn: Bon Nr. 41,
  10.12.2026 12:03", "Ende: Bon Nr. 42, 10.12.2026 12:05", "Belege ohne
  Signatur: 2". In "Bons" dieselbe Angabe in der Bediensprache.
- Zeitraum wie bei "Protokoll ausgeben" (Alles, dieses, letztes
  Vierteljahr), dasselbe Blatt mit eigenem Titel. Alle Bons der Kassa, auch
  Testbons, mit einer Spalte "Signatur" (signiert, Sicherheitseinrichtung
  ausgefallen, Probe, ohne Signatur).
- Dateiname `kassa-journal-<Kassen-ID oder OHNE-ID>-<JJJJMMTT>.zip`, beim
  Probe-Betrieb mit `PROBE-` wie das Protokoll.
- Sichtbar für den Chef, sobald die Karte "Signatur" da ist (auch ohne
  laufende Signatur, dann sind alle Bons Testbons).
- Version 1.20.0 Build 22 (4b-2b rückt auf 1.21.0).
