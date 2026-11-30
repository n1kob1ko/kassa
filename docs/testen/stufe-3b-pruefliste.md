# Prüfliste: Räume, Tischplan, Allergene (Stufe 3b, Version 1.15.0)

Diese Liste ist zum Abhaken am echten Tablet und am Bondrucker. Bei jedem Punkt steht, was du tun sollst und was du sehen solltest. Wenn etwas anders aussieht oder nicht geht: Punkt offen lassen und kurz dazuschreiben, was passiert ist. Ein Foto vom Bildschirm oder vom Zettel hilft.

**Reihenfolge beim Ausrollen: zuerst der Server, dann das Tablet.** Der Server bekommt einen neuen Schritt (0008) für die Allergene. Ein alter Server lehnt eine Änderung an den Allergenen ab, und das Tablet sendet sie dann nicht noch einmal. Spiel also zuerst den Server ein und lade danach die neue Version aufs Tablet.

Was neu ist:

- **Räume:** Ein Lokal hat bis zu sechs Räume (zum Beispiel "Lokal" und "Gastgarten"). Jeder Raum hat einen Bereich von Tischnummern ("Tisch 13 bis 20"). Die Nummern bleiben über alle Räume verschieden.
- **Tischplan:** Die Tische eines Raums stehen auf einem Raster, so wie sie im Raum stehen. Du ordnest sie mit zwei Tipps an.
- **Allergene:** Jeder Artikel kann die 14 Hauptallergene (Buchstaben A bis R) tragen. Der Kellner sieht sie mit einem langen Tipp auf den Artikel. Die Liste für den Aushang druckt die Kassa am Bondrucker.
- **Kleine Punkte** aus der letzten Stufe sind behoben (Teil I).

Wer nichts einstellt, merkt nichts. Ohne Raum und ohne erfasste Allergene ist alles wie in 1.14.0. Neu zu sehen sind dann nur die Karte "Räume" in den Einstellungen und die Zeile "Allergene" im Detail eines Artikels unter "Artikel".

**Wichtig: Teil J ist ein echter Tagesabschluss.** Mach die Teile A bis I in dieser Reihenfolge, zum Beispiel am Vormittag. Teil J machst du zuletzt, am Ende desselben Tages, wenn du sowieso abschließen würdest.

**Drei Hinweise zu den Allergenen:**

- Extras und Beilagen haben keine eigenen Allergene. Trag beim Artikel alles ein, was in ihm vorkommen kann.
- Schulung und Aushang bleiben Sache des Betriebs. Die Kassa hält die Unterlagen und druckt die Liste, mehr nicht. Für die rechtliche Seite ist die Wirtschaftskammer die richtige Stelle.
- Die Namen der Allergene in Englisch, Chinesisch, Türkisch und Arabisch muss jemand gegenlesen, der die Sprache kann. Der Buchstabe steht immer dabei.

Wichtig zum Test:

- Mach den Test am besten außerhalb der Öffnungszeit. Stornos sind erlaubt.
- Für die Einstellungen und für "Artikel" musst du am Tablet als Chef angemeldet sein.
- Die Kassa muss auf "Restaurant" stehen (Einstellungen, Karte "Art der Kassa"). Räume und Plan gibt es nur dort.
- Bezahle bei jedem Punkt bar. Dann musst du nichts zurückbuchen.
- Die Beispiele nennen Speisen und Getränke nur als Beispiel. Nimm, was auf deiner Speisekarte steht.
- Die Allergenliste druckt immer Deutsch, auch wenn die Bedienung eine andere Sprache hat. Kundenbon, Zwischenrechnung und Abschluss bleiben Deutsch.

Du brauchst: das Tablet mit der Kassa (Version 1.14.0 ist installiert, das Tablet ist mit dem Server gekoppelt), die neue Version zum Laden (bekommst du von mir), den Bondrucker mit Papier, für Teil H einen Computer mit Browser und deine Speisekarten-Datei, WLAN.

## A. Update von 1.14.0: nichts ist anders

Der Server ist beim Test schon neu.

- [ ] Die neue Version am Tablet laden und antippen. Android fragt, ob die App aktualisiert werden soll: ja.
  Die Kassa startet wie vorher. Bons, Artikel, Preise, Einstellungen und offene Bestellungen sind noch da.
- [ ] Einstellungen öffnen (Regler-Symbol oben rechts) und ganz nach unten sehen.
  Unten steht "Kassa Version 1.15.0".
- [ ] Die Karte "Tische" ansehen. Steht die Kassa auf "Imbiss", tippe in der Karte "Art der Kassa" auf "Restaurant".
  Die Karte "Tische" hat den Zähler "Anzahl der Tische" wie vorher.
- [ ] Unter der Karte "Tische" die neue Karte "Räume" ansehen.
  Es steht "Mehrere Räume? Lege den ersten an." und die Taste "Raum hinzufügen". Sonst ist nichts anders.
- [ ] Zur Kassa gehen. Die Übersicht "Tische" ansehen.
  Sie sieht aus wie vorher: die Tasten "Sofort kassieren" und "Neue Bestellung Theke", darunter die Kacheln "Tisch 1" bis "Tisch 12" (oder so viele, wie du hast). Es gibt keine Reihe mit Räumen.
- [ ] "Tisch 1" öffnen, einen Artikel bonieren, "Bestellen" tippen, dann "Zahlen", "Alles", bar bezahlen und "Fertig" tippen.
  Alles wie immer: Der Küchenbon kommt (wenn er an ist), der Kundenbon kommt, die Lade springt auf.
- [ ] Auf einen Artikel lange tippen.
  Das kleine Blatt mit der Taste "Heute ausverkauft" kommt wie vorher. Es steht kein Block "Allergene" darin. Schließ das Blatt, ohne etwas zu sperren.
- [ ] "Artikel" öffnen (oben in der Leiste), einen Artikel antippen und das Detail ansehen.
  Nach "Scharf" steht neu die Zeile "Allergene" mit "Nicht erfasst". Oben im Kopf von "Artikel" gibt es keine Taste "Allergenliste drucken".
- [ ] "Bons" und "Abschluss" öffnen und ansehen (nicht abschließen). Fragt die Kassa im Abschluss nach dem Wechselgeld vom Morgen, gib einen Betrag ein und tippe "Wechselgeld speichern".
  Alles wie bisher.

## B. Räume anlegen und ändern

Vorher: Du bist als Chef angemeldet, die Kassa steht auf "Restaurant", und nichts ist offen.

- [ ] In den Einstellungen in der Karte "Räume" die Taste "Raum hinzufügen" tippen.
  Ein Blatt "Raum" kommt mit großen Tasten: Lokal, Gastgarten, Terrasse, Bar, Saal, Stüberl, Wintergarten, Oben, Keller, Nebenraum. Die Taste "Raum hinzufügen" bleibt auch später in der Karte stehen.
- [ ] "Lokal" tippen.
  Das Blatt geht zu. (Öffnest du es später noch einmal, ist "Lokal" abgeblendet und trägt einen Haken, denn jeder Name geht nur einmal.) In der Karte steht ein Block "Lokal" mit den Zählern "Erster Tisch" und "Anzahl". Der erste Raum übernimmt deine Tische von heute: "Erster Tisch" ist 1, "Anzahl" ist wie vorher bei "Anzahl der Tische". Darunter steht klein zum Beispiel "Tisch 1 bis 12" und die Taste "Raum entfernen".
- [ ] Die Karte "Tische" ansehen.
  Der Zähler "Anzahl der Tische" ist weg. Dort steht: "Die Tische stehen bei den Räumen."
- [ ] "Raum hinzufügen" tippen und "Gastgarten" wählen.
  Ein zweiter Block "Gastgarten" steht da. Er beginnt eine Nummer nach dem letzten Tisch des Lokals und hat 8 Tische, zum Beispiel "Tisch 13 bis 20".
- [ ] Im Block "Gastgarten" beim Zähler "Anzahl" die Taste plus tippen, dann die Taste minus.
  Der Satz unter den Zählern wird zu "Tisch 13 bis 21" und wieder zu "Tisch 13 bis 20". Jede Taste ist groß genug, das Tippen geht ohne Tastatur.
- [ ] Im Block "Gastgarten" beim Zähler "Erster Tisch" die Taste minus tippen.
  Es passiert nichts. Die Taste ist abgeblendet, denn der Gastgarten darf nicht in das Lokal hineinragen. Ebenso gehen die Zähler nie unter 1 oder über 99.
- [ ] Noch einen Raum hinzufügen ("Terrasse") und beim Block "Terrasse" ansehen, wie der Bereich weitergezählt wird.
  Er beginnt wieder eine Nummer nach dem letzten Tisch.
- [ ] Beim Block "Terrasse" "Raum entfernen" tippen.
  Unter dem Block kommt die Frage "Raum Terrasse entfernen?" mit "Zurück" und "Entfernen". Die Taste "Entfernen" ist umrandet in der Warnfarbe und nicht gefüllt. Tippe "Entfernen". Der Block ist weg, "Lokal" und "Gastgarten" bleiben.

Offen nach Teil B: nichts. Du hast die Räume "Lokal" und "Gastgarten".

## C. Übersicht mit Räumen und "Tisch wechseln"

- [ ] Zur Kassa gehen, die Übersicht "Tische" ansehen.
  Unter "Sofort kassieren" und "Neue Bestellung Theke" steht eine Reihe mit einer großen Taste je Raum: "Lokal" und "Gastgarten". Der gewählte Raum ist gefüllt. Der erste Raum ist beim Start gewählt.
- [ ] "Gastgarten" tippen.
  Es stehen nur die Tische des Gastgartens da (13 bis 20), und am Ende die Kacheln "Theke 1" und so weiter, falls eine Bestellung an der Theke offen ist.
- [ ] "Tisch 14" öffnen, einen Artikel bonieren und "Bestellen" tippen. Zur Übersicht zurück.
  An der Taste "Gastgarten" steht jetzt eine kleine Zahl 1 (ein besetzter Tisch). Die Kachel "Tisch 14" zeigt die offene Summe.
- [ ] "Lokal" tippen.
  "Tisch 14" ist hier nicht zu sehen. Die Taste "Gastgarten" trägt weiter die kleine Zahl 1.
- [ ] "Gastgarten" tippen, "Tisch 14" öffnen, "Mehr", "Tisch wechseln".
  Die freien Tische stehen nach Räumen geordnet, über jedem Raum steht sein Name.
- [ ] Einen freien Tisch im Lokal antippen (zum Beispiel "Tisch 5"). Eine Bestätigung gibt es nicht.
  Die Bestellung liegt sofort an "Tisch 5". In der Übersicht ist "Tisch 14" im Gastgarten wieder frei, "Tisch 5" im Lokal besetzt.
- [ ] Schalte den Drucker aus, an dem der Küchenbon kommt. Öffne "Tisch 6" im Lokal, bonier einen Artikel und tippe "Bestellen". Geh zur Übersicht zurück.
  Die Kachel "Tisch 6" zeigt "Küchenbon fehlt". Wählst du jetzt "Gastgarten", steht oben über der Reihe der Räume eine niedrige Zeile: "Ein Küchenbon für Tisch 6 ist nicht gedruckt. Bitte in der Küche nachsehen." mit "Drucken" und "Ausblenden". Sie steht dort, denn die Kachel von "Tisch 6" liegt nicht im gezeigten Raum. Im Lokal steht die Zeile nicht, dort trägt die Kachel das Zeichen.
- [ ] Den Drucker wieder einschalten und in der Zeile "Drucken" tippen.
  Der Zettel kommt, die Zeile ist weg, und die Kachel von "Tisch 6" zeigt das Zeichen nicht mehr.
- [ ] In den Einstellungen in der Karte "Räume" beim Block "Lokal" beim Zähler "Anzahl" die Taste minus mehrmals tippen.
  Die Zahl sinkt nur bis 6 und die Taste ist dann abgeblendet, denn sonst fiele "Tisch 6" mit seiner offenen Bestellung aus dem Raum. Ein Tisch mit offener Bestellung bleibt immer im Raum. Stell die Zahl danach mit plus wieder auf den alten Wert.
- [ ] Beim Block "Lokal" "Raum entfernen" tippen, dann in der Frage "Raum Lokal entfernen?" "Entfernen" tippen.
  Die Kassa sagt: "Das geht erst, wenn in diesem Raum keine Bestellung mehr offen ist. Offen: 2." (oder die Zahl der offenen Bestellungen im Lokal). Dazu steht nur die Taste "Zurück". Tippe sie. Es wird nichts entfernt.

Offen nach Teil C: "Tisch 5" und "Tisch 6" im Lokal. Beide bezahlst du in Teil E.

## D. Plan anordnen

Vorher: Du bist als Chef angemeldet.

- [ ] In der Übersicht "Tische" den Raum "Lokal" wählen. Rechts in der Reihe der Räume steht die Taste "Anordnen". Tippe sie.
  Die ganze Übersicht wird durch das Anordnen ersetzt. Oben steht: "Tisch antippen, dann den Platz antippen." und die Taste "Fertig". Das leere Raster ist zu sehen, die Tische des Raums stehen in einer Reihe darunter, als kleine Kacheln nur mit der Nummer. Die Tasten "Sofort kassieren" und die Räume sind jetzt weg, den Raum wechselst du erst nach "Fertig".
- [ ] Unten die Tasten "Quadrat", "Rund", "Quer", "Hoch" und "Aus dem Plan nehmen" ansehen.
  Sie sind da, aber abgeblendet, solange kein Tisch gewählt ist, der schon im Plan steht.
- [ ] Die kleine Kachel mit der Nummer 1 antippen.
  Sie ist gewählt, und auf den freien Feldern des Rasters erscheint je ein Plus.
- [ ] Ein freies Feld im Raster antippen.
  "Tisch 1" steht als Quadrat auf dem Feld, die kleine Kachel ist aus der Reihe darunter verschwunden. Jede Änderung ist sofort gespeichert.
- [ ] "Tisch 1" im Raster antippen und die Taste "Rund" tippen. Dann "Quer" und "Hoch" (wenn Platz ist).
  Die Form ändert sich. "Quer" ist zwei Felder breit, "Hoch" zwei Felder hoch. Eine Form, die an der Stelle nicht passt, ist abgeblendet.
- [ ] Zwei weitere Tische (die Nummern 2 und 3) auf freie Felder setzen. Setz Tisch 3 so, dass rechts von ihm noch ein Feld frei ist: nicht in die letzte Spalte und nicht direkt links neben einen anderen Tisch. Sonst ist "Quer" im nächsten Schritt abgeblendet.
  Sie stehen als Quadrate im Raster.
- [ ] "Tisch 3" im Raster antippen und "Quer" tippen. Dann ein Feld ganz rechts in der letzten Spalte antippen.
  Dort passt ein Tisch, der zwei Felder breit ist, nicht mehr hin. Die Kassa sagt kurz: "Hier ist kein Platz." Der Tisch bleibt, wo er war. Dasselbe gilt für ein Feld neben einem anderen Tisch, wenn dort nur ein Feld frei ist. Ein Quadrat dagegen passt auf jedes freie Feld.
- [ ] "Tisch 2" im Raster antippen und "Aus dem Plan nehmen" tippen.
  Er steht wieder als kleine Kachel in der Reihe darunter.
- [ ] "Fertig" tippen.
  Die Übersicht ist wieder da. Die Tische mit Platz liegen im Plan, "Tisch 2" und alle anderen ohne Platz stehen in der Reihe darunter. Es fehlt kein Tisch, und keiner steht doppelt.
- [ ] Die Taste "Anordnen" noch einmal tippen und den Zurück-Knopf von Android drücken.
  Das Anordnen geht zu, wie bei "Fertig".
- [ ] Beim Anordnen in einem Raum mit offenen Bestellungen einen besetzten Tisch antippen.
  Es öffnet sich keine Bestellung, der Tisch ist nur gewählt. Das Anordnen ändert nur das Bild und geht auch, während Bestellungen offen sind.
- [ ] Wähle den Raum "Gastgarten" und tippe "Anordnen". Ein Raum ohne Plan zeigt hier das leere Raster. Setz einen oder zwei Tische und tippe "Fertig".
  Auch der Gastgarten zeigt jetzt einen Plan.

## E. Plan im Betrieb

- [ ] Im Lokal den Plan ansehen.
  Ein freier Tisch ist umrandet und zeigt seine Nummer. Ein besetzter ist gefüllt und zeigt Nummer und offenen Betrag. Der Betrag wird kleiner, wenn er nicht passt, aber nie abgeschnitten.
- [ ] "Tisch 5" und "Tisch 6" (aus Teil C) im Plan ansehen. Liegen sie nicht im Plan, stehen sie in der Reihe darunter.
  Sie sind in jedem Fall zu sehen und tippbar. Jeder Tisch steht entweder im Plan oder in der Reihe darunter, nie in beiden.
- [ ] Einen Tisch im Plan antippen, der im Plan liegt und frei ist ("Tisch 2" oder "Tisch 3" mit Platz). Bonier einen Artikel, tippe aber nicht "Bestellen". Geh zur Übersicht zurück.
  Der Tisch ist besetzt (gefüllt), zeigt aber noch keinen Betrag, und trägt ein Zeichen (einen Punkt) für "noch nicht bestellt".
- [ ] Bei einem Tisch im Plan "Bestellen" tippen, während der Küchenbon-Drucker aus ist.
  Der Tisch zeigt ein Warnzeichen. Schalte den Drucker wieder ein, öffne den Tisch und tippe im Hinweis "Drucken".
- [ ] Schalte in der Karte "Tische" den Schalter "Gänge" ein. Öffne einen Tisch im Plan, bonier ein Gericht, tippe "Nächster Gang", bonier ein zweites Gericht und tippe "Bestellen".
  Der Tisch zeigt eine Uhr für "Gang wartet". Öffne ihn und tippe "2. Gang abrufen", denn bezahlt ist er erst nach dem Abruf ganz erledigt. Stell den Schalter "Gänge" danach wieder so, wie du ihn willst. Er geht nur aus, wenn kein Gang mehr wartet.
- [ ] Einen besetzten Tisch im Plan antippen.
  Die Bestellung geht auf, so wie bei der Kachel vorher. Hat ein Tisch ein Schloss (Kartenzahlung offen), lässt er sich nicht öffnen.
- [ ] Bezahle "Tisch 5", "Tisch 6" und jeden Tisch, den du in diesem Teil bonniert hast. Je Tisch: öffnen, "Zahlen", "Alles", bar bezahlen, "Fertig" tippen.
  In der Übersicht ist kein Tisch mehr besetzt.

Offen nach Teil E: nichts.

## F. Allergene eintragen und in der Kassa ansehen

Vorher: Du bist als Chef angemeldet. Nimm drei Artikel: Artikel X (zum Beispiel ein Schnitzel), Artikel Y (zum Beispiel ein Salat) und Artikel Z (alles andere bleibt "Nicht erfasst").

- [ ] "Artikel" öffnen, Artikel X antippen und im Detail die Zeile "Allergene" ansehen.
  Es steht "Nicht erfasst".
- [ ] Die Zeile "Allergene" tippen.
  Ein Blatt kommt mit 14 Schaltern, je mit Buchstabe und Name (zum Beispiel "A Glutenhaltiges Getreide" und "G Milch oder Laktose"). Unten steht "Speichern". Eine Taste "Wieder auf nicht erfasst" gibt es noch nicht.
- [ ] Die Schalter A und G einschalten, dann das Blatt mit dem Zurück-Pfeil schließen.
  Nichts ist geändert: In der Zeile steht weiter "Nicht erfasst". Erst "Speichern" schreibt.
- [ ] Die Zeile noch einmal öffnen, A und G einschalten und "Speichern" tippen.
  Das Blatt geht zu. In der Zeile steht "A, G". In der Liste links steht beim Artikel klein "A, G".
- [ ] Bei Artikel Y die Zeile "Allergene" tippen und keinen Schalter einschalten. Die Taste unten heißt jetzt "Speichern: keine Allergene". Tippe sie.
  In der Zeile steht "Keine". Das ist etwas anderes als "Nicht erfasst": Es heißt, du hast geprüft, und der Artikel enthält keines der 14.
- [ ] Bei Artikel Y die Zeile noch einmal öffnen.
  Unten steht jetzt auch "Wieder auf nicht erfasst". Tipp sie. Es wird noch nichts gelöscht: Unten steht jetzt die Frage "Die erfassten Allergene löschen? Der Artikel steht dann wieder auf „Nicht erfasst“." mit den Tasten "Zurück" und "Löschen". "Speichern" und die 14 Schalter sind in dieser Zeit ohne Wirkung.
- [ ] In der Frage "Zurück" tippen.
  Nichts ist geändert: Die zwei Tasten "Speichern" und "Wieder auf nicht erfasst" sind wieder da, die Schalter stehen wie vorher, und in der Zeile steht weiter "Keine".
- [ ] Noch einmal "Wieder auf nicht erfasst" und diesmal "Löschen" tippen.
  Das Blatt geht zu, und die Zeile zeigt "Nicht erfasst". Setz danach wieder "Keine" ("Speichern: keine Allergene").
- [ ] Bei Artikel X alle 14 Schalter einschalten und "Speichern" tippen. Das brauchst du für Teil G.
  In der Zeile stehen alle Buchstaben.
- [ ] Zur Kassa gehen, "Tisch 1" öffnen, lange auf Artikel X tippen.
  Das Blatt kommt höher als sonst. Unter dem Namen steht ein Block "Allergene". Eine feste Zeile zeigt alle Buchstaben, darunter steht je Buchstabe der Name in der Sprache der Bedienung. Die Namen lassen sich nach unten rollen, ein Rollbalken ist zu sehen. Die Taste "Heute ausverkauft" ist wie vorher da. Schließ das Blatt, ohne zu sperren.
- [ ] Lange auf Artikel Y tippen.
  Es steht "Keine der 14 Hauptallergene (laut Speisekarte)".
- [ ] Lange auf Artikel Z tippen (bei ihm ist nichts erfasst).
  Es steht "Allergene nicht erfasst". Das steht nur, weil bei einem anderen Artikel schon etwas erfasst ist.
- [ ] Die Sprache der Bedienung auf Englisch stellen (Einstellungen, Karte "Sprache") und noch einmal lange auf Artikel X tippen.
  Die Namen stehen auf Englisch, die Buchstaben sind dieselben. Stell die Sprache danach wieder zurück.

Hinweis: Bei kleinem Bildschirm (1024 x 600) und großer Schrift siehst du in der Zeile der Liste unter "Artikel" die Buchstaben nicht mehr. Sie stehen im Detail daneben. Auch der Pfandtext ist dort wie in 1.14.0 gekürzt.

## G. Allergenliste drucken

Dein erster echter Ausdruck der Liste. Sieh genau hin, die Prüfung vorher war nur am Bildschirm und an den gesendeten Daten, nicht am echten Drucker.

- [ ] "Artikel" öffnen und oben im Kopf die Taste "Allergenliste drucken" suchen.
  Sie steht da, weil jetzt bei mindestens einem Artikel etwas erfasst ist. Ist der Kopf zu eng (kleiner Bildschirm, große Schrift), steht sie rechts in einer eigenen Zeile unter dem Titel.
- [ ] "Allergenliste drucken" tippen.
  Am Bondrucker kommt ein Zettel. Er ist immer Deutsch, auch wenn die Bedienung eine andere Sprache hat. Die Kassa sagt dazu unten kurz: "Allergenliste gedruckt." Der Satz geht nach ein paar Sekunden von selbst weg. Kommt der Zettel nicht, weil der Drucker aus ist oder das Papier fehlt, steht der Satz nicht da, sondern der Hinweis zum Drucker.
- [ ] Den Zettel von oben nach unten ansehen.
  Oben stehen der Name des Betriebs und "Stand:" mit dem Datum, dann die Überschrift "Allergeninformation gemäß Codex-Empfehlung", dann die Legende mit allen 14 Buchstaben und ihren Namen (A, B, C, D, E, F, G, H, L, M, N, O, P, R). Danach stehen je Kategorie die Artikel im Verkauf (nicht die, die aus dem Verkauf sind) mit ihren Buchstaben, mit "keine" oder mit "nicht erfasst".
- [ ] Sieh dir besonders an: Artikel mit langem Namen, Artikel X mit allen 14 Buchstaben, Umlaute (ä, ö, ü, ß).
  Nichts ist abgeschnitten, die Umlaute sind richtig, lange Zeilen brechen ordentlich um, die Buchstaben stehen beim richtigen Artikel. Mach ein Foto des Zettels, wenn etwas schief aussieht.
- [ ] "Bons" öffnen und ansehen.
  Die Liste steht dort nicht. Sie ist kein Bon: keine Nummer, keine Signatur, kein Eintrag im Protokoll.

## H. Speisekarten-Datei mit "allergene"

Das machst du am Computer im Browser, in der Verwaltung. Die Datei gewinnt bei allem, was in ihr steht, auch bei Preisen. Nimm darum eine Kopie deiner aktuellen Datei oder eine, deren Preise stimmen.

- [ ] In einer Kopie deiner Speisekarten-Datei bei einem Artikel (nicht X, Y oder Z aus Teil F) den Schlüssel `allergene` dazuschreiben, zum Beispiel `"allergene": "A, C, G"`. Bei einem zweiten Artikel `"allergene": "keine"`. Bei einem dritten den Schlüssel weglassen.
  Die Datei ist gespeichert.
- [ ] In der Verwaltung die Seite "Speisekarte" öffnen, "Speisekarte neu einspielen" wählen, die Datei auswählen und "Neu einspielen" klicken.
  Eine Meldung sagt, dass die Speisekarte eingespielt ist. (Die Taste gibt es nur, wenn du die Speisekarte einspielen darfst.)
- [ ] Am Tablet in den Einstellungen in der Karte "Server" "Jetzt abgleichen" tippen. Dann "Artikel" öffnen und die drei Artikel ansehen.
  Beim ersten steht "A, C, G", beim zweiten "Keine", beim dritten (ohne Schlüssel) ist alles wie vorher: Hatte er "Nicht erfasst", steht das weiter, hatte er Buchstaben, bleiben sie. Die Artikel X, Y und Z aus Teil F haben noch ihren Stand.
- [ ] Eine Kopie der Datei mit einem Buchstaben, den es nicht gibt, zum Beispiel `"allergene": "X"`, einspielen.
  Der Browser lehnt die Datei ab: `Allergen "X" kennt die Kassa nicht.` Es wird nichts ersetzt.
- [ ] Am Tablet "Artikel" ansehen.
  Nichts hat sich geändert.

## I. Die kleinen Punkte

- [ ] **Suche startet erst auf Tipp (a):** In der Karte "Küche" gibt es eine weitere Station (oder lege "Bar" mit "Weitere Station" an). Stell sie bei "Druckt" von "Am Bondrucker" auf "Eigener Drucker".
  Die Suche nach Druckern beginnt von selbst. Wähle keinen Drucker.
- [ ] **Suche startet erst auf Tipp (b):** Verlass die Einstellungen und öffne sie wieder.
  Bei dieser Station steht die Taste "Drucker suchen". Beim Öffnen der Einstellungen läuft keine Suche. Erst nach deinem Tipp auf "Drucker suchen" beginnt sie. Stell die Station danach wieder auf "Am Bondrucker".
- [ ] **"Entfernen" bei Station und Raum:** Beim Block der Station "Station entfernen" tippen (geht nur ohne offene Bestellung).
  In der Frage ist "Entfernen" umrandet in der Warnfarbe, nicht gefüllt, genauso wie bei "Raum entfernen" in Teil B. Tippe "Zurück", wenn du die Station behalten willst.
- [ ] **Kachel zeigt die Stückzahl ganz:** In der Kassa einen Artikel mit Stückzahl beim Preis ansehen (zum Beispiel "3 Stück").
  Die Stückzahl steht ganz da und wird nicht mehr zu "3 Stü…" gekürzt. Wo sie nicht neben den Preis passt, steht sie in einer eigenen Zeile über dem Preis, in derselben Schriftgröße.
- [ ] **Sprachtaste:** In den Einstellungen die Sprachtasten ansehen (Karte "Sprache" und der Block einer Station in der Karte "Küche").
  Die gewählte Taste zeigt den Namen genauso groß wie die anderen. Der Haken sitzt klein in der Ecke, wo Haken und Name nicht nebeneinander passen.
- [ ] **x der Trennlinie:** Die Gänge einschalten (Karte "Tische", Schalter "Gänge"). Bei einem Tisch ein Gericht bonieren und "Nächster Gang" tippen.
  Die neue Trennlinie "2. Gang" zeigt das x erst nach einem Augenblick (es blendet in etwa einer Drittelsekunde ein). Tippst du sofort doppelt, bleibt die Linie. Danach nimmt das x die Linie weg. Stell den Schalter danach so, wie du ihn willst.
- [ ] Nur durch Tests geprüft, am Tablet nicht zu sehen: der Grund im Hinweis über dem Bon bei mehreren fehlenden Zetteln, der Satz bei "Küchenbon noch einmal" bei einer Station, die nicht druckt, das Blatt für Kundendaten, der Vergleich der Druckeradressen, ein Neustart im Imbiss mit offener Bestellung und ein hängender Drucker.

## J. Tagesabschluss (zuletzt, am Ende des Testtags)

- [ ] "Tische" ansehen. Ist noch ein Tisch besetzt, bezahl ihn bar ("Zahlen", "Alles", "Fertig") oder storniere ihn.
  Kein Tisch ist besetzt.
- [ ] "Abschluss" öffnen. Fragt die Kassa zuerst nach dem Wechselgeld vom Morgen ("Wie viel Wechselgeld war am Morgen in der Lade?"), gib den Betrag ein und tippe "Wechselgeld speichern".
  Es steht "Schritt 1 von 2" mit dem Soll, dem Feld "Gezählt" und der Taste "Weiter".
- [ ] Zähl das Geld in der Lade, tippe den Betrag ein und tippe "Weiter".
  Es steht "Schritt 2 von 2" mit der Frage "Wie viel bleibt als Wechselgeld in der Lade?" und der Taste "Tag abschließen".
- [ ] Tippe ein, wie viel Wechselgeld in der Lade bleibt, und tippe "Tag abschließen".
  Es steht "Tag abgeschlossen" und "Der Tag ist abgeschlossen." Die Räume und der Plan brauchen keine Zahl und ändern den Abschluss nicht. Die Beträge stimmen wie ohne Räume.
- [ ] "Bons" öffnen und die Bons des Tages ansehen.
  Sie sind in der Form wie vorher: Auf dem Bon steht "Tisch 5", kein Raum. Die Allergenliste steht dort nicht.

Offen nach Teil J: nichts.

## Am Ende

Das geht vor oder nach dem Abschluss, es sind nur Einstellungen.

- [ ] Die Räume so stellen, wie du sie im Betrieb willst (Karte "Räume", "Raum entfernen" geht nur ohne offene Bestellung). Wird der letzte Raum entfernt, gilt wieder "Anzahl der Tische", gesetzt auf die höchste Nummer dieses Raums.
- [ ] Den Plan so lassen oder neu anordnen. Räume und Plan liegen nur am Tablet. Nach einem neuen Tablet legst du sie neu an.
- [ ] Die Allergene so lassen, wie sie stimmen. Trag bei jedem Artikel den richtigen Stand ein, bevor du die Liste aushängst. Ein Artikel, bei dem nichts erfasst ist, steht auf der Liste als "nicht erfasst" und nicht als "keine".
- [ ] Die Art der Kassa und den Schalter "Gänge" so stellen, wie du sie im Betrieb willst.
