# Prüfliste: Ausfall, Sammelbeleg und Journal für das Finanzamt (Version 1.20.0)

Diese Liste ist zum Abhaken an der echten Kassa (dem Tablet) mit deiner Testkarte. Bei jedem Punkt steht, was du tust und was du sehen sollst. Wenn etwas anders aussieht oder nicht geht: Punkt offen lassen und kurz dazuschreiben, was passiert ist. Ein Foto vom Bildschirm hilft.

Was neu ist:

- **Der Sammelbeleg sagt, welche Bons er abschließt.** Das verlangt der Erlass des Finanzministeriums vom 2.1.2026 ("Aus dem Beleg muss der Beginn und das Ende des Ausfalles … hervorgehen"). Am Papier und in "Bons" steht unter "SAMMELBELEG": "Ausfall der Sicherheitseinrichtung", "Beginn: Bon Nr. …", "Ende: Bon Nr. …" mit Datum und Uhrzeit und "Bons ohne Signatur: …". Das gilt auch für Sammelbelege von früher.
- **"Journal ausgeben"** in der Karte "Signatur", direkt unter "Protokoll ausgeben". Das ist der Export, den viele "DEP131" nennen: alle Bons mit Menge und Bezeichnung der Artikel. Er kommt als ZIP-Datei mit `belege.csv`, `positionen.csv` und `datensatzbeschreibung.txt`. Die CSV-Dateien öffnen sich direkt in Excel.
- **"Protokoll ausgeben" (DEP7) bleibt genau wie bisher.**

Wichtig zum Test:

- Nimm deine Testkarte und "Mit Karte ausprobieren". Nie "Jetzt in Betrieb nehmen".
- Am wichtigsten sind die Teile A und B.

## Vorbereitung

- [ ] **Was du tust:** Die neue Version am Tablet laden und antippen, Update bestätigen.
  **Was du sehen sollst:** Die Kassa startet wie vorher. Unten in den Einstellungen steht "Kassa Version 1.20.0".
- [ ] **Was du tust:** Einstellungen, Karte "Signatur", "Mit Karte ausprobieren" mit Leser und Testkarte.
  **Was du sehen sollst:** Die Probe läuft, der Startbeleg wird gedruckt.

## A. Ausfall und Sammelbeleg

- [ ] **Was du tust:** Einen Bon bar abschließen (Karte steckt).
  **Was du sehen sollst:** Bon mit QR-Code, ohne "Sicherheitseinrichtung ausgefallen".
- [ ] **Was du tust:** Die Karte aus dem Leser ziehen. Zwei Bons abschließen.
  **Was du sehen sollst:** Beide Bons drucken. Unter dem QR-Code steht "Sicherheitseinrichtung ausgefallen". Die Kassa zeigt den Hinweis zum Ausfall. Merk dir die zwei Bon-Nummern.
- [ ] **Was du tust:** Die Karte wieder stecken. Einen dritten Bon abschließen.
  **Was du sehen sollst:** Der Bon druckt mit QR-Code, ohne den Vermerk. Der Hinweis zum Ausfall ist weg.
- [ ] **Was du tust:** "Bons" öffnen. Direkt vor dem dritten Bon steht der Sammelbeleg. Antippen.
  **Was du sehen sollst:** Rechts beim QR-Code: "Ausfall der Sicherheitseinrichtung", "Beginn: Bon Nr." mit der ersten Nummer von oben, "Ende: Bon Nr." mit der zweiten, je mit Datum und Uhrzeit, und "Bons ohne Signatur: 2".
- [ ] **Was du tust:** Den Sammelbeleg drucken.
  **Was du sehen sollst:** Unter "SAMMELBELEG" dieselben vier Zeilen, darunter Bon-Nr., Kassen-ID, Summe 0,00 und der QR-Code.

## B. Journal ausgeben (DEP131)

- [ ] **Was du tust:** Einstellungen, Karte "Signatur", "Journal ausgeben", "Alles". Am USB-Stick oder in "Downloads" speichern.
  **Was du sehen sollst:** In der Karte steht "Gespeichert.". Die Datei heißt `kassa-journal-PROBE-<Kassen-ID>-<Datum>.zip`.
- [ ] **Was du tust:** Die ZIP-Datei am Rechner öffnen, `belege.csv` mit Excel öffnen.
  **Was du sehen sollst:** Eine Zeile je Bon, Umlaute richtig. Die zwei Bons aus Teil A haben in "Signatur" "Probe, Sicherheitseinrichtung ausgefallen". Der Sammelbeleg hat in "Ausfall Beginn Bon-Nr" und "Ausfall Ende Bon-Nr" die zwei Nummern und in "Bons ohne Signatur" eine 2.
- [ ] **Was du tust:** `positionen.csv` öffnen.
  **Was du sehen sollst:** Eine Zeile je Artikel mit Menge, Bezeichnung, Optionen, Einzelpreis, Betrag und Steuersatz.
- [ ] **Was du tust:** `datensatzbeschreibung.txt` öffnen.
  **Was du sehen sollst:** Eine Beschreibung jeder Spalte, auf Deutsch.

## C. Zusätzlich

- [ ] **Was du tust:** "Protokoll ausgeben", "Alles", speichern, und die Datei wie gewohnt prüfen (oder mir schicken).
  **Was du sehen sollst:** Wie bisher: die signierten Bons, die zwei im Ausfall mit dem Vermerk, danach der Sammelbeleg.
- [ ] **Was du tust:** Probe beenden.
  **Was du sehen sollst:** Schlussbeleg; "Journal ausgeben" bleibt in der Karte "Signatur".
