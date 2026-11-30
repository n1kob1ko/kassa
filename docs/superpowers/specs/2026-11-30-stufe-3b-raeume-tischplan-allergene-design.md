# Kassa Stufe 3b: Räume, Tischplan, Allergene

Stand: 30.11.2026. Entwurf von Claude. Niko am 29.11.2026 im Projekt-Chat: "geh alles durch" (die restlichen Stufen der Roadmap der Reihe nach bauen). Gebaut wird nach diesem Entwurf, außer Niko widerspricht.

Gehört zur Roadmap "Kassa: Nächste Schritte für Restaurant und Handel" (https://claude.ai/artifact/7AYwSKehrHpS2wMFGKv1NG) und folgt auf Stufe 3a (`2026-11-29-stufe-3a-stationen-gaenge-ausverkauft-design.md`, Version 1.14.0).

## 1. Worum es geht

Stufe 3 der Roadmap ist geteilt. 3a (Stationen, Gänge, ausverkauft) ist als 1.14.0 ausgerollt. Diese Stufe 3b bringt den Rest:

- **Räume:** Ein Lokal hat oft mehr als einen Raum (Lokal, Gastgarten, Terrasse). Heute gibt es eine einzige Liste "Tisch 1" bis "Tisch N".
- **Tischplan:** Kellner finden einen Tisch schneller, wenn die Kacheln so liegen wie die Tische im Raum.
- **Allergene:** Jeder Betrieb muss über die 14 Hauptallergene Auskunft geben können und braucht dazu Unterlagen je Speise und Getränk. Diese Unterlagen dürfen in der Kassa liegen.

Dazu kommen die kleinen Punkte, die die Schlussprüfung von Stufe 3a offen gelassen hat (Abschnitt 5.4).

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele**

1. Bis zu sechs **Räume**. Jeder Raum hat einen Namen aus einer festen Liste und einen Bereich von Tischnummern ("Gastgarten: Tisch 20 bis 27").
2. Die Übersicht "Tische" zeigt die Räume als große Tasten nebeneinander. Jeder Raum zeigt seine Tische.
3. Ein **Tischplan** je Raum: Die Tische liegen auf einem Raster, als Quadrat, rund, quer oder hoch. Der Chef ordnet sie mit zwei Tipps an (Tisch antippen, Platz antippen).
4. **Allergene** je Artikel: die 14 Hauptallergene mit den Buchstaben A bis R. Sie kommen aus der Speisekarten-Datei oder werden am Tablet unter "Artikel" mit Schaltern gesetzt. Kellner sehen sie mit einem langen Tipp auf den Artikel. Die Allergenliste lässt sich drucken.
5. Die Punkte "Offen (bald beheben)" aus Abschnitt 10 des Entwurfs von Stufe 3a sind behoben (Abschnitt 5.4).

**Nicht-Ziele (kommen später oder gar nicht)**

- Sitzplätze: Stufe 4, mit den Handgeräten.
- Der Raum auf dem Küchenzettel, dem Bon oder der Zwischenrechnung. Dort steht weiter "Tisch 21". Tischnummern sind über alle Räume eindeutig.
- Freie Namen für Tische oder Räume (Tippen). Tische bleiben Nummern, Räume kommen aus der festen Liste.
- Tische mit dem Finger ziehen, drehen, Wände und Deko im Plan.
- Räume und Plan am Server. Sie liegen wie die Stationen nur am Tablet. Mit Stufe 4 (mehrere Geräte) wandern sie zum Server.
- Allergene je Extra oder Beilage (Auswahl beim Kassieren). Allergene gelten für den Artikel als Ganzes.
- Allergene in der Verwaltung im Browser ändern, Allergene am Kundenbon, am Küchenzettel oder auf der Kundenanzeige.
- "Spuren von", Zusatzstoffe, andere Unverträglichkeiten.

**Anti-Ziele (daran wäre die Stufe gescheitert, auch wenn alles "geht")**

- Wer nichts einstellt, merkt etwas. Ohne Raum und ohne erfasste Allergene muss jeder Bildschirm der Kassa, jeder Ausdruck und jeder gespeicherte Eintrag sein wie in 1.14.0. Neu sichtbar sind dann nur zwei Stellen in der Einrichtung: die Karte "Räume" in den Einstellungen (nur bei "Restaurant") und die Zeile "Allergene" im Detail unter "Artikel".
- Ein Artikel, bei dem nichts erfasst ist, sieht aus wie "enthält keine Allergene". "Nicht erfasst" und "keine" sind zwei verschiedene Zustände und werden überall getrennt gezeigt.
- Ein Tisch ist nicht erreichbar, weil er im Plan keinen Platz hat oder weil ein Raum geändert wurde.
- Eine offene Bestellung verliert ihren Tisch, weil ein Raum geändert oder entfernt wurde.
- Ein Betrag, ein Bon oder die Signatur ändert sich. Diese Stufe fasst kein Geld an.
- Tippen mit der Tastatur im Verkauf oder in der Einrichtung dieser Stufe.

## 3. Rahmenbedingungen

- **Recht (WKO, Seite "Allergeninformationen", Stand 24.04.2026, gelesen am 30.11.2026):** 14 Hauptallergene. Schriftlich oder mündlich auf Nachfrage. Mündlich braucht einen Aushang, eine geschulte Person während der ganzen Öffnungszeit und Unterlagen über die allergenen Zutaten jeder Speise und jedes Getränks. Buchstabencodes sind zulässig, dann mit der Legende unter der Überschrift "Allergeninformation gemäß Codex-Empfehlung". Die Kassa hält die Unterlagen und druckt die Liste. Schulung und Aushang bleiben Sache des Betriebs. Claude ist kein Jurist.
- **Die Buchstaben (Kurzbezeichnung laut WKO):** A glutenhaltiges Getreide, B Krebstiere, C Ei, D Fisch, E Erdnuss, F Soja, G Milch oder Laktose, H Schalenfrüchte, L Sellerie, M Senf, N Sesam, O Sulfite, P Lupinen, R Weichtiere.
- **Eine Bestellung kennt ihren Tisch als Art und Nummer** (`kind`, `number`; `app/lib/domain/order.dart`). Am Bon steht "Tisch 5" (`orderName`, Sende-Form `v: 4`), und die Kassa liest den Namen mit `parseOrderNameDe` zurück. Das bleibt unverändert. Darum bleiben Tische Nummern von 1 bis 99, eindeutig über alle Räume.
- **Einstellungen liegen nur am Tablet** (kein Abgleich, keine Sicherung). Das gilt seit 3a für die Stationen und jetzt für Räume und Plan.
- **Artikel gehen in beide Richtungen** zwischen Tablet und Server, Feld für Feld, das spätere gewinnt (`push_item_change.ts`, `pull.ts`). Allergene werden ein Feld wie die Kennzeichen "Vegan" und "Scharf".
- **Fünf Sprachen** (de, en, zh, tr, ar; Arabisch von rechts nach links), heller und dunkler Stil, 1280 x 800 und 1024 x 600, Schrift bis 1,3. Tippflächen mindestens 48 dp.
- **Alte Tests und Bilder** aus 1.14.0 bleiben, wie sie sind, außer an den Stellen in Abschnitt 7.

## 4. Wege, die zur Wahl standen

**Räume**

- (a) *Jeder Raum zählt von 1* ("Garten Tisch 1"). Dann müsste die Bestellung den Raum kennen, und der Name am Bon ("Tisch 5") wäre nicht mehr eindeutig. Das ändert Bon, Protokoll, Abgleich und Server. Verworfen.
- (b) *Räume hintereinander, nur Anzahl je Raum* (Lokal 12, Garten 8 ergibt 13 bis 20). Einfach, aber wer im Lokal einen Tisch dazustellt, verschiebt alle Nummern im Garten. Verworfen.
- (c) **Jeder Raum hat "Erster Tisch" und "Anzahl"** (Garten ab 20, 8 Tische). Die Nummern bleiben, wie der Betrieb sie kennt, Lücken sind erlaubt, nichts am Bon ändert sich. **Gewählt.**

**Tischplan**

- (a) *Freies Zeichnen* (ziehen, drehen, Wände). Sieht am besten aus, braucht aber viele Gesten, die auf einem kleinen Tablet schwer treffen, und viel Prüfaufwand. Verworfen für jetzt.
- (b) **Raster mit zwei Tipps** (Tisch antippen, Platz antippen; vier Formen). Große Ziele, kein Verrutschen, gut prüfbar. **Gewählt.**
- (c) *Kein Plan, nur Räume.* Am billigsten, aber der Plan steht in der Roadmap und ist der Grund, warum Kellner einen Tisch auf einen Blick finden. Verworfen.

**Allergene**

- (a) *Nur aus der Speisekarten-Datei.* Wenig Bau, aber der Betrieb kann nichts selbst richten, wenn sich ein Rezept ändert. Verworfen.
- (b) **Datei und Schalter am Tablet, als Feld am Artikel mit Abgleich.** Passt zum Weg der Kennzeichen, überlebt ein neues Tablet. **Gewählt.**
- (c) *Freier Text je Artikel.* Braucht Tippen und lässt sich nicht übersetzen oder prüfen. Verworfen.

## 5. Der Entwurf

### 5.1 Räume

**Namen (feste Liste, Name ist die Kennung):** Lokal, Gastgarten, Terrasse, Bar, Saal, Stüberl, Wintergarten, Oben, Keller, Nebenraum. Jeder Name geht nur einmal. Höchstens sechs Räume. Die Namen stehen in allen fünf Sprachen.

**Einstellungen:** Unter der Karte "Tische" steht eine neue Karte "Räume" (nur bei "Restaurant", nur der Chef kann ändern). Ohne Raum steht dort ein Satz ("Mehrere Räume? Lege den ersten an.") und die Taste "Raum hinzufügen". Sie öffnet ein Blatt mit den Namen als große Tasten, wie bei den Stationen.

- Der **erste Raum** übernimmt die Tische von heute: "Erster Tisch 1", "Anzahl" wie "Anzahl der Tische".
- Jeder **weitere Raum** beginnt eine Nummer über der höchsten vergebenen, mit 8 Tischen (oder so vielen, wie bis 99 noch gehen). Ist 99 erreicht, gibt es keinen weiteren Raum.
- Je Raum ein Block mit dem Namen, zwei Zählern "Erster Tisch" und "Anzahl" (Tasten minus und plus, 56 dp, kein Tippen), darunter klein "Tisch 20 bis 27", und "Raum entfernen".
- Die Zähler gehen nie so weit, dass sich zwei Räume überschneiden, eine Nummer über 99 oder unter 1 entsteht oder ein Tisch mit offener Bestellung aus dem Raum fällt. An der Grenze ist die Taste gesperrt.
- Solange es Räume gibt, zeigt die Karte "Tische" statt des Zählers "Anzahl der Tische" den Satz "Die Tische stehen bei den Räumen." Der gespeicherte Wert bleibt.
- **Raum entfernen:** mit Rückfrage. Hat ein Tisch des Raums eine offene Bestellung, sagt die Kassa: "Das geht erst, wenn in diesem Raum keine Bestellung mehr offen ist. Offen: N." Wird der letzte Raum entfernt, gilt wieder "Anzahl der Tische", gesetzt auf die höchste Nummer dieses Raums.
- Die Reihenfolge der Räume ist die, in der sie angelegt wurden.

**Übersicht "Tische":** Ohne Raum wie in 1.14.0. Mit Räumen:

- Unter den Tasten "Sofort kassieren" und "Neue Theke" steht eine Reihe mit einer Taste je Raum (mindestens 56 dp hoch). Jede zeigt den Namen und, wenn Tische besetzt sind, die Zahl der besetzten Tische. Der gewählte Raum ist gefüllt. Bei nur einem Raum entfällt die Reihe.
- Die Kassa merkt sich den gewählten Raum, solange sie läuft. Nach dem Start ist es der erste Raum.
- Der Raum zeigt nur seine Tische, als Kacheln wie heute oder als Plan (5.2). Die Kacheln "Theke N" stehen in jedem Raum am Ende.
- Die Zeilen "Küchenbon fehlt" bleiben oben, über allen Räumen.
- Eine offene Bestellung an einer Nummer, die zu keinem Raum gehört (sollte nicht vorkommen), steht im ersten Raum am Ende. Kein Tisch mit offener Bestellung ist je unsichtbar.

**"Tisch wechseln":** Ohne Raum wie heute. Mit Räumen stehen die freien Tische nach Räumen geordnet, je Raum eine Überschrift mit dem Namen.

**Sonst nirgends:** Bestellung, Bon, Zwischenrechnung, Küchenzettel, Protokoll und Abgleich nennen den Raum nicht.

### 5.2 Tischplan

**Raster:** Jeder Raum hat ein Raster mit 12 Spalten und 6 Reihen. Ein Tisch hat eine Form und belegt Felder:

| Form | Felder | Wofür |
| --- | --- | --- |
| Quadrat | 1 x 1 | Tisch für zwei bis vier |
| Rund | 1 x 1, rund gezeichnet | runder Tisch, Stehtisch |
| Quer | 2 breit, 1 hoch | langer Tisch |
| Hoch | 1 breit, 2 hoch | langer Tisch, längs |

**Wann der Plan zu sehen ist:** Ein Raum, in dem mindestens ein Tisch einen Platz hat, zeigt den Plan. Ein Raum ohne Plan zeigt die Kacheln wie heute. Es gibt keinen Umschalter.

**Der Plan in der Übersicht:**

- Das Raster füllt die Fläche unter der Reihe der Räume. Ein Feld ist so groß, wie Breite und Höhe es erlauben, aber nie kleiner als 48 dp. Passt der Plan dann nicht, rollt er.
- Ein freier Tisch ist umrandet und zeigt seine Nummer. Ein besetzter ist gefüllt und zeigt Nummer und offenen Betrag. Der Betrag wird kleiner, wenn er nicht passt, und nie abgeschnitten.
- Zeichen statt Wörter (höchstens zwei, das Wichtigste zuerst): Schloss für "Kartenzahlung offen" (dann nicht tippbar, wie heute), Warnzeichen für "Küchenbon fehlt", Uhr für "Gang wartet", Punkt für "noch nicht bestellt". "Zwischenrechnung" hat im Plan kein Zeichen.
- Jeder Tisch im Plan liest sich für Vorlese-Hilfen wie die Kachel heute ("Tisch 5, offen 21,55 €, 2. Gang wartet").
- Tische des Raums **ohne Platz** und die Kacheln "Theke N" stehen unter dem Plan in einer Reihe, als kleine Kacheln mit Nummer und Betrag. So ist jeder Tisch erreichbar.
- In Arabisch läuft das Raster nicht gespiegelt: Der Plan ist ein Bild des Raums. Texte und die Reihe unter dem Plan folgen der Sprache.
- Ein Tipp auf einen Tisch tut dasselbe wie der Tipp auf die Kachel heute.

**Anordnen (nur der Chef):** In der Übersicht steht bei jedem Raum rechts in der Reihe der Räume die Taste "Anordnen" (bei nur einem Raum steht sie allein in dieser Reihe). Sie zeigt auch für einen Raum ohne Plan das leere Raster.

- Oben steht: "Tisch antippen, dann den Platz antippen." und die Taste "Fertig".
- Ein Tipp auf einen Tisch (im Raster oder in der Reihe darunter) wählt ihn. Die freien Felder werden sichtbar. Ein Tipp auf ein Feld setzt den Tisch dorthin (das Feld ist seine linke obere Ecke; in jeder Sprache). Passt er dort nicht (Rand oder anderer Tisch), bleibt alles, und die Kassa sagt kurz: "Hier ist kein Platz."
- Ist ein Tisch gewählt, stehen unten vier Tasten für die Form und "Aus dem Plan nehmen". Eine Form, die an der Stelle nicht passt, ist gesperrt.
- Jede Änderung ist sofort gespeichert. "Fertig" verlässt das Anordnen. Der Zurück-Knopf von Android auch.
- Beim Anordnen öffnet ein Tipp keine Bestellung. Anordnen geht auch, während Bestellungen offen sind, denn es ändert nur das Bild.
- Wird ein Raum kleiner oder verschoben, verlieren Tische, die nicht mehr zum Raum gehören, ihren Platz im Plan.

### 5.3 Allergene

**Am Artikel:** Jeder Artikel hat einen von drei Zuständen: **nicht erfasst** (so nach dem Update), **keine** (erfasst, keines der 14) oder eine **Menge von Buchstaben**.

**Woher sie kommen:**

- *Speisekarten-Datei:* neuer, freiwilliger Schlüssel `allergene` je Artikel. Buchstaben als Text ("A, C, G") oder als Liste. Leer oder "keine" heißt: erfasst, keine. Fehlt der Schlüssel, bleibt bei einem Artikel, den es schon gibt, was erfasst ist; ein neuer Artikel ist "nicht erfasst". Ein unbekannter Buchstabe ist ein Fehler der Datei: "Allergen "X" kennt die Kassa nicht." Das gilt beim Einspielen am Tablet und am Server gleich.
- *Am Tablet unter "Artikel":* Im Detail steht nach "Scharf" die Zeile "Allergene" mit dem Stand ("Nicht erfasst", "Keine" oder "A, C, G"). Ein Tipp öffnet ein Blatt mit 14 Schaltern (Buchstabe und Name, je 56 dp). Unten "Speichern". Ist kein Schalter an, heißt die Taste "Speichern: keine Allergene". Dazu, wenn schon etwas erfasst ist, die Taste "Wieder auf nicht erfasst". Erst "Speichern" schreibt; wer das Blatt schließt, ändert nichts. Ändern darf nur der Chef, wie bei "Vegan" und "Scharf" (der Bereich "Artikel" ist nur für den Chef da). Dasselbe gilt für "Allergenliste drucken".

**Abgleich:** "allergens" ist ein Feld des Artikels wie die Kennzeichen: Das Tablet sendet eine Änderung, der Server merkt sich Wert und Zeitpunkt, das spätere gewinnt, und der Abruf liefert das Feld mit. Die drei Zustände bleiben auf dem ganzen Weg getrennt:

| Zustand | Am Tablet und am Server gespeichert | Beim Senden und beim Abruf |
| --- | --- | --- |
| nicht erfasst | kein Wert (null) | `null`, ausdrücklich |
| keine | leerer Text | leere Liste `[]` |
| Buchstaben | "A,C,G" (sortiert) | Liste `["A","C","G"]` |

- **Fehlt das Feld beim Abruf ganz** (ein Server ohne Schritt 0008), lässt das Tablet stehen, was es hat. Nur ein ausdrückliches `null` heißt "nicht erfasst". Sonst würde jede Änderung am Server die am Tablet erfassten Allergene löschen.
- Eine Änderung, die am Tablet noch auf das Senden wartet, überschreibt der Abruf nicht (wie bei den anderen Feldern).
- Ein Tablet mit 1.14.0 liest das neue Feld nicht und arbeitet weiter.
- Fehlt der Schlüssel `allergene` in der Datei, behält auch der Server den Wert, den er hat (der Leser der Datei kennt dafür den eigenen Zustand "fehlt", anders als bei `kennzeichen`).

**Wo man sie sieht:**

- *In der Kassa, langer Tipp auf den Artikel* (das Blatt "Ausverkauft" aus 3a): Unter dem Namen steht ein Block "Allergene" mit Buchstabe und Name je Zeile in der Sprache der Bedienung, oder "Keine der 14 Hauptallergene (laut Speisekarte)". Ist beim Artikel nichts erfasst, steht dort "Allergene nicht erfasst", aber nur, wenn bei irgendeinem Artikel der Speisekarte etwas erfasst ist. Ist nirgends etwas erfasst, sieht das Blatt aus wie in 1.14.0.
- Der lange Tipp geht heute nur bei Artikeln im Verkauf. Das bleibt.
- *Unter "Artikel":* in der Zeile der Liste klein die Buchstaben, im Detail wie oben.
- *Allergenliste drucken:* Unter "Artikel" steht die Taste "Allergenliste drucken", sobald bei einem Artikel etwas erfasst ist. Gedruckt wird am Bondrucker, immer Deutsch: Name des Betriebs, Datum, die Überschrift "Allergeninformation gemäß Codex-Empfehlung", die Legende mit den 14 Buchstaben, dann je Kategorie die Artikel im Verkauf mit ihren Buchstaben, "keine" oder "nicht erfasst". Die Liste ist kein Bon: keine Nummer, keine Signatur, kein Eintrag im Protokoll.

**Grenze, die im Bericht für Niko steht:** Extras und Beilagen haben keine eigenen Allergene. Beim Artikel wird alles erfasst, was in ihm vorkommen kann. Die Namen der Allergene in Englisch, Chinesisch, Türkisch und Arabisch muss jemand gegenlesen, der die Sprache kann; der Buchstabe steht immer dabei.

### 5.4 Offene Punkte aus Stufe 3a

Aus Abschnitt 10 des Entwurfs von 3a und aus der Schlussprüfung von 3a. Wo der Entwurf von 3a den Punkt nicht nennt, steht hier die Stelle im Code.

1. Die Suche nach Druckern startet erst, wenn man bei einer Station auf "Eigener Drucker" tippt, nicht schon beim Öffnen der Einstellungen.
2. In der Rückfrage "Station entfernen" ist "Entfernen" nicht mehr die gefüllte Haupttaste (umrandet, in der Warnfarbe). Dieselbe Form bekommt "Raum entfernen".
3. Der Hinweis über dem Bon merkt sich den Grund je Station. Fehlen mehrere Zettel, steht der Grund der Küche zuerst.
4. "Küchenbon noch einmal", zwei Dinge:
   - Der Aufruf nimmt die Einstellung der Küche, die für die Bestellung gilt (`kitchenModeFor`), nicht die allgemeine (`settings.kitchenMode` in `kassa_screen.dart`, zwei Stellen mit `kitchenOn:`).
   - Scheitert der Druck, sagt das Ergebnis von `reprintRound` (`order_kitchen.dart`), welche Station gescheitert ist. Der Satz nennt dann die Bar und nicht "Kein Küchendrucker eingerichtet". Die Form des Aufrufs aus 1.13.0 bleibt für alte Tests (ein neuer Weg daneben, wie in 3a).
5. Das x einer neuen Trennlinie "Nächster Gang" nimmt in den ersten 300 ms keinen Tipp an.
6. Das Blatt für Kundendaten schließt nach dem Speichern nur, wenn es noch oben liegt (wie "Ausverkauft" seit der Behebung).
7. Zwei Tests kommen dazu: Neustart im Imbiss mit offener Bestellung; hängender Drucker einer Station.
8. Die Prüfung der Bildschirme in fünf Sprachen steht nur noch in einer Datei (`test/support/l10n_check.dart`); `l10n_orders_test.dart` nutzt sie. Beleg: gleiche Zahl an Tests vorher und nachher, und je Prüfung eine Probe, die rot wird.
9. Auf der Kachel eines Artikels wird die Stückzahl nicht mehr abgeschnitten ("3 Stü…").
10. Die gewählte Sprachtaste zeigt den Namen bei 1024 x 600 und großer Schrift nicht kleiner als die anderen.
11. `kitchenSharesReceiptPrinter` (`app/lib/devices/device_providers.dart`) vergleicht Adressen über `printerDeviceAddress`, wie die Stationen es seit 3a tun (mit und ohne ":9100" gleich). Heute vergleicht es nur mit `trim`: Steht der Bondrucker ohne und die Küche mit ":9100" da, bekommt ein Gerät zwei Warteschlangen.
12. Die zwei Kommentare zu `KassaTokens.cancelCompactBelow` (`app/lib/ui/tokens.dart` und der Kommentar über dem Blatt in `cancel_sheet.dart`) sagen "mit großer Schrift". Die Grenze misst die Höhe des Blatts, 1280 x 720 ist auch bei normaler Schrift kompakt. Nur der Wortlaut ändert sich.

### 5.5 Daten

- **Tablet, Datenbank Stand 12:** Einstellungen bekommen `rooms` (Text, Vorgabe `[]`): eine Liste von Räumen als JSON, je Raum `key`, `first`, `count` und `plan` (je Tischnummer `x`, `y`, `shape`). Lesen wirft nie: Unbekannte Namen, doppelte Namen, Räume über sechs, Bereiche außerhalb 1 bis 99 und Bereiche, die sich mit einem früheren Raum überschneiden, fallen weg; ein Platz außerhalb des Rasters, auf einem belegten Feld oder für eine Nummer außerhalb des Raums fällt weg. Artikel bekommen `allergens` (Text, darf fehlen): fehlt = nicht erfasst, leer = keine, sonst Buchstaben mit Komma, sortiert.
- **Welche Tische es gibt** beantwortet eine einzige Stelle (ohne Räume 1 bis "Anzahl der Tische", mit Räumen die Bereiche der Räume). Übersicht (`tables_screen.dart`), "Tisch wechseln" (`move_table_sheet.dart`, zählt heute selbst) und die Einstellungen fragen dort.
- **Ob irgendwo Allergene erfasst sind**, liest die Kassa aus der Speisekarte, die sie ohnehin im Speicher hat. Dafür gibt es keine eigene Abfrage.
- **Server, Schritt `0008_item_allergens.sql`:** `items` bekommt `allergens` (Text, darf fehlen; fehlt = nicht erfasst) und `allergens_changed_at` (darf nicht fehlen, mit Vorgabe wie die anderen Zeitpunkte). Der Server nimmt das Feld bei Änderungen vom Tablet (Liste oder `null`) und beim Einspielen der Speisekarte an und liefert es beim Abruf.
- **Unverändert:** Bestellungen, Protokoll, Bons, Signatur, Abschluss, Sende-Formen der Bons.

### 5.6 Version

App 1.15.0, Build 17. Datenbank am Tablet 12. Server-Schritt 0008. **Reihenfolge beim Ausrollen: zuerst der Server, dann das Tablet.** Ein alter Server lehnt eine Änderung am Feld "allergens" ab, und das Tablet sendet sie nicht noch einmal.

## 6. Reihenfolge beim Bauen

1. Daten: Räume in den Einstellungen, Allergene am Artikel, Datenbank 12 mit Prüfung der Umstellung.
2. Räume: Karte in den Einstellungen, Übersicht mit Räumen, "Tisch wechseln".
3. Tischplan: zeigen, dann anordnen.
4. Allergene: Datei, Abgleich und Server, Schalter unter "Artikel", Blatt in der Kassa, Druck der Liste.
5. Die Punkte aus 5.4.
6. Große Tests (Abschnitt 7), Version, Prüfliste, Nachträge.

## 7. Prüfung

- **Nichts eingestellt, nichts anders:** ein neuer Test wie `stufe_3a_off_test.dart`. Ohne Raum und ohne erfasste Allergene taucht kein neuer Schlüssel auf (außer `room-add` in den Einstellungen und der Zeile "Allergene" im Detail unter "Artikel"), und Bon, Küchenzettel, gespeicherter Entwurf und Protokoll sind wie in 1.14.0. `stufe_3a_off_test.dart` und `stufe_2_off_test.dart` bleiben unverändert grün.
- **Umstellung der Datenbank** von jedem alten Stand auf 12, mit einer Probe-Datenbank vom Stand 11.
- **Räume:** kein Bereich überschneidet sich; kein Zähler lässt einen Tisch mit offener Bestellung fallen; Entfernen mit offener Bestellung geht nicht; nach dem Entfernen des letzten Raums sind alle Tische da.
- **Plan:** Jeder Tisch des Raums ist im Plan oder in der Reihe darunter, nie in beiden und nie in keinem. Kein Platz überschneidet sich. Alle Tippflächen mindestens 48 dp, auch bei 1024 x 600 und Schrift 1,3.
- **Allergene:** "nicht erfasst" und "keine" bleiben über Speichern, Datei, Senden, Abruf und Neustart getrennt. Ein Feld, das am Tablet später geändert wurde, überschreibt der Abruf nicht.
- **Fünf Sprachen, zwei Größen, hell und dunkel, große Schrift** für jeden neuen Bildschirm, mit Bildern.
- **Alte Tests und Bilder, die sich ändern müssen (genannte Stellen):**
  - A: die alten Tests der Datenbank-Umstellung (11 wird 12).
  - B: `server/test/migrate.test.ts` (Liste bekommt `0008_item_allergens.sql`).
  - C: die 30 Bilder `einstellungen_server_*` (Versionsnummer).
  - E: Bilder `einstellungen_art_*`, soweit die neue Karte "Räume" im Bild liegt.
  - M: Bilder `artikel_liste_*` (neue Zeile "Allergene" im Detail).
  - S: Bilder `einstellungen_station_*`, soweit sie die Rückfrage "Station entfernen" zeigen (Punkt 2 in 5.4).
  - T: `l10n_orders_test.dart` (Punkt 8 in 5.4).
  - U: Tests und Bilder des Abrufs und der Speisekarten-Datei, die die Liste der Felder eines Artikels wörtlich festhalten (bekommen `allergens`).
  Keine Erwartung zu einem Betrag ändert sich, und kein Test wird schwächer. Jede geänderte Stelle steht mit alter und neuer Zeile in einer Liste und im Bericht für Niko.
- **Nur mit Nikos Ja:** Wie in Stufe 3a fragt Claude Niko mit einer Karte nach den oben genannten Stellen. Ohne sein Ja bleibt jede Stelle, wie sie ist: Der alte Test bleibt rot und steht in der Liste, bis das Ja da ist. Was nicht in der Liste steht, braucht eine neue Karte.

## 8. Was Claude festgelegt hat (Niko kann widersprechen)

1. Tische bleiben Nummern, eindeutig über alle Räume. Kein "Garten Tisch 1".
2. Räume und Tischnamen ohne Tippen: Namen der Räume aus einer festen Liste von zehn.
3. Höchstens sechs Räume, ein Raster von 12 x 6 Feldern je Raum, vier Formen.
4. Anordnen mit zwei Tipps statt Ziehen.
5. Kein Umschalter zwischen Plan und Kacheln: Ein Raum mit Plan zeigt den Plan.
6. Der Raum steht nicht auf Zetteln und Bons.
7. Räume und Plan liegen nur am Tablet (wie die Stationen). Nach einem neuen Tablet legt man sie neu an.
8. Allergene je Artikel, nicht je Extra. Drei Zustände, "nicht erfasst" ist die Vorgabe.
9. Die Allergenliste druckt Deutsch, am Bondrucker.
10. Allergene sind in der Verwaltung im Browser in dieser Stufe nicht zu ändern.

## 9. Offen

- Fehlt ein Name für einen Raum?
- Reichen 12 x 6 Felder und vier Formen für den Plan?
- Wer liest die Namen der Allergene in Chinesisch, Türkisch und Arabisch gegen?
- Soll die Allergenliste auch als Datei aus der Verwaltung kommen (zum Aushängen in A4)?
