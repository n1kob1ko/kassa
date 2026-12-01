# Prüfliste: Angebote Imbiss und Restaurant (Version 1.19.0)

Diese Liste ist zum Abhaken in der Verwaltung im Browser und an der echten Kassa (dem Tablet). Bei jedem Punkt steht, was du tust und was du sehen sollst. Wenn etwas anders aussieht oder nicht geht: Punkt offen lassen und kurz dazuschreiben, was passiert ist. Ein Foto vom Bildschirm hilft.

Was neu ist:

- **Das Angebot legst du fest.** In der Verwaltung hat jeder Betrieb ein Angebot: Imbiss oder Restaurant (Handel kommt später). Nur du als Anbieter kannst es wählen oder ändern. Der Chef sieht es in der Verwaltung, kann es aber nicht ändern.
- **Die Kassa folgt dem Angebot**, sobald sie abgeglichen hat:
  - **Imbiss:** "Restaurant" ist in den Einstellungen gesperrt, mit Schloss und dem Satz "Restaurant ist ein eigenes Angebot. Frag deinen Anbieter." Steht die Kassa noch auf Restaurant und sind Bestellungen offen, bleibt sie auf Restaurant, bis alles bezahlt oder storniert ist, und stellt dann selbst auf Imbiss. Bis dahin sagt die Karte, wie viele noch offen sind.
  - **Restaurant:** Wenn das Angebot neu auf Restaurant kommt, stellt sich jede Kassa einmal selbst auf Restaurant. Danach darf der Chef eine einzelne Kassa auf Imbiss stellen (zum Beispiel die Abholtheke) und zurück.
  - **Ohne Angebot** (oder an einer Kassa ohne Server) bleibt alles wie bisher: der Chef wählt selbst.
- **Nach dem Update holt die Kassa einmal alles vom Server nach**, damit sie ein Angebot kennt, das du schon vorher eingetragen hast. Davon siehst du nichts.

Wichtig zum Test:

- **Am wichtigsten sind die Teile A und B.** Alles andere ist zusätzlich durch Tests geprüft.
- Nimm deinen Testbetrieb, nicht YICHI. Bei YICHI trägst du das Angebot erst ein, wenn du weißt, welches es bekommt.
- Die Kassa muss mit dem Server gekoppelt sein und Internet haben. Den Abgleich kannst du in den Einstellungen in der Karte "Server" mit "Jetzt abgleichen" anstoßen; sonst kommt er von selbst nach spätestens ein paar Minuten.

Du brauchst: einen Rechner oder ein Telefon mit der Verwaltung, das Tablet mit der Kassa und die neue Version 1.19.0 (bekommst du von mir).

## Vorbereitung

- [ ] **Was du tust:** Die neue Version am Tablet laden und antippen. Android fragt, ob die App aktualisiert werden soll: ja.
  **Was du sehen sollst:** Die Kassa startet wie vorher. Bons, Artikel, Einstellungen und offene Bestellungen sind noch da. Die Art der Kassa ist dieselbe wie vorher.
- [ ] **Was du tust:** Als Chef die Einstellungen öffnen und ganz nach unten sehen.
  **Was du sehen sollst:** Unten steht "Kassa Version 1.19.0".

## A. Angebot in der Verwaltung

- [ ] **Was du tust:** In der Verwaltung die Liste der Betriebe öffnen.
  **Was du sehen sollst:** Bei jedem Betrieb steht ein kleines Schild: "Imbiss", "Restaurant" oder "Angebot fehlt".
- [ ] **Was du tust:** Deinen Testbetrieb öffnen, Seite "Betrieb".
  **Was du sehen sollst:** Ganz oben die Karte "Angebot" mit Imbiss, Restaurant und ausgegraut "Handel, Kommt bald".
- [ ] **Was du tust:** "Imbiss" antippen.
  **Was du sehen sollst:** Imbiss ist gewählt. Unten erscheint kurz ein Hinweis mit "Kommt beim nächsten Abgleich an die Kassa." und "Rückgängig".
- [ ] **Was du tust:** "Betrieb anlegen" öffnen (du musst ihn nicht wirklich anlegen).
  **Was du sehen sollst:** Zuerst wählst du das Angebot, erst dann lässt sich die Speisekarten-Datei wählen. Mit "Abbrechen" schließen.

## B. Die Kassa folgt dem Angebot

- [ ] **Was du tust:** Angebot des Testbetriebs ist Imbiss (aus Teil A). An der Kassa abgleichen und die Einstellungen öffnen.
  **Was du sehen sollst:** In der Karte "Art der Kassa" ist Imbiss gewählt. "Restaurant" ist blass, mit Schloss rechts und dem Satz "Restaurant ist ein eigenes Angebot. Frag deinen Anbieter." Ein Tipp darauf ändert nichts.
- [ ] **Was du tust:** In der Verwaltung das Angebot auf "Restaurant" stellen. An der Kassa abgleichen.
  **Was du sehen sollst:** Die Kassa steht von selbst auf Restaurant, die Tische sind da. Unter den Wahlen steht "Dein Angebot ist Restaurant. Eine einzelne Kassa kannst du auf Imbiss stellen, zum Beispiel an der Abholtheke."
- [ ] **Was du tust:** An der Kassa als Chef "Imbiss" antippen (es darf keine Bestellung offen sein), dann noch einmal abgleichen.
  **Was du sehen sollst:** Die Kassa steht auf Imbiss und bleibt nach dem Abgleich auf Imbiss. Mit "Restaurant" kommst du wieder zurück.
- [ ] **Was du tust:** Die Kassa steht auf Restaurant. Zwei Tische mit je einem Getränk öffnen. Dann in der Verwaltung das Angebot auf "Imbiss" stellen und an der Kassa abgleichen.
  **Was du sehen sollst:** Die Kassa bleibt auf Restaurant. In der Karte "Art der Kassa" steht in Orange "Dein Angebot ist Imbiss. Die Kassa stellt auf Imbiss um, sobald die 2 offenen Bestellungen bezahlt oder storniert sind."
- [ ] **Was du tust:** Einen Tisch kassieren, den anderen stornieren.
  **Was du sehen sollst:** Nach dem letzten stellt sich die Kassa von selbst auf Imbiss, die Tische sind weg, "Restaurant" ist gesperrt.

## C. Chef in der Verwaltung (wenn du einen Chef-Zugang hast)

- [ ] **Was du tust:** Als Chef des Testbetriebs in der Verwaltung anmelden und die Seite "Betrieb" öffnen.
  **Was du sehen sollst:** Die Karte "Angebot" zeigt das Angebot, lässt sich aber nicht ändern. Darunter steht "Das Angebot legt dein Anbieter fest."

## Am Ende

- [ ] **Was du tust:** Für YICHI und jeden anderen Betrieb das passende Angebot eintragen, sobald du es weißt.
  **Was du sehen sollst:** In der Liste steht bei keinem Betrieb mehr "Angebot fehlt".

## Was die Tests schon prüfen

- Server: Angebot beim Anlegen und Ändern, nur der Anbieter darf, falscher Wert wird abgelehnt, gleicher Wert ändert nichts, Verlauf, das Angebot kommt beim Abgleich mit (10 Tests).
- Verwaltung im Browser: Wählen, Ändern mit Rückgängig, Schild in der Liste, Anlegen mit Angebot, Chef nur lesen, schmaler Bildschirm (4 Abläufe).
- Kassa: Datenbank 15 auf 16 (6 Tests, auch an einer Datenbank wie aus 1.18.0), Abgleich speichert das Angebot und stellt bei Restaurant einmal um (7 Tests), Sperre, Hinweis und Umstellen nach der letzten offenen Bestellung (6 Tests), 5 neue Bilder (hell, dunkel, Arabisch).
