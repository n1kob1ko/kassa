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

## 10. Nachträge aus dem Bau

Stand: Version 1.15.0 (Build 17), Datenbank am Tablet 12, Server-Schritt 0008. Die Abschnitte 1 bis 9 bleiben, wie sie waren. Hier steht, was beim Bauen festgelegt wurde oder anders kam, als der Entwurf sagt. Namen im Code stehen in Klammern.

### Festlegungen und Abweichungen

**Punkte aus 5.4, die anders gebaut sind, als der Entwurf sie nennt**

1. **Punkt 4a heißt: der Satz mit dem Grund beim Nachdruck.** Der Entwurf nennt "zwei Stellen mit `kitchenOn:`" in `kassa_screen.dart`. Die bleiben, wie sie sind: `kitchenOn` ist dort der Schalter für die Küche selbst, die weiteren Stationen fügt das Repository dazu, und `kitchenModeFor` kann nie "aus" liefern. Gemeint war der Satz, der den Grund erklärt (`_reprintRound`): Er stützte sich auf `settings.kitchenMode` statt auf `kitchenModeFor`. Er folgt jetzt dem Ergebnis von `reprintRoundAt` (Punkt 4b). Der Test "Küche für die Bestellung aus, allgemein an" entfällt, den Zustand gibt es nicht. Dafür gibt es einen Test "Küche aus, Bar scheitert: der Satz nennt die Bar".
2. **Punkt 4b:** `reprintRound` behält seine Form aus 1.13.0 und ist jetzt eine Zeile über dem gemeinsamen `_reprint`. Neu daneben: `reprintRoundAt` (sagt, welche Station scheitert) und `LateKitchenTicket.problems` (der Grund je Station; leer heißt wie in 1.14.0).
3. **Punkt 9, Stückzahl auf der Kachel:** Der Zusatz behält seine Schriftgröße (kein Schrumpfen). Passt er nicht neben Preis und Marke, steht er in einer eigenen Zeile über dem Preis.
4. **Punkt 10, Sprachtaste:** Wo Haken und Name nicht nebeneinander passen, sitzt der Haken als kleines Zeichen in der oberen Ecke. Der Name hat dieselbe Größe und denselben Rand wie auf den anderen Tasten. Wo es heute passt, bleibt die Taste gleich.
5. **Punkt 5, das x der neuen Trennlinie:** Es blendet in 300 ms ein und ist erst am Ende der Einblendung tippbar (statt einer Sperre mit Timer). So laufen die zwei alten Tests in `course_order_test.dart` unverändert grün. Mit "Animationen aus" gibt es einen Zeitgeber, den kein Test deckt.
6. **Punkt 6, Blatt für Kundendaten:** `closeIfCurrent` bekam den wahlfreien Parameter `result`, damit das `true` des Blatts nicht verloren geht. Liegt beim Speichern ein anderes Blatt darüber, bleibt das Formular offen im Zustand "speichert" (gespeichert ist es), und "Abbrechen" geht.
7. **Punkt 1, Suche nach Druckern:** Sie startet nur beim Wechsel von "Am Bondrucker" auf "Eigener Drucker" (`searchOnOpen`), nicht bei einem Tipp auf das schon gewählte Segment. Neue Taste "Drucker suchen" (gefüllt, aus den ARB-Dateien) steht neben den deutschen Tasten der Seite ("Nochmal suchen", "Adresse eintippen", "Drucker entfernen"), die wie bisher fester deutscher Text sind.
8. **Punkt 2:** Die Rückfrage "Station entfernen" und "Raum entfernen" teilen einen Baustein (`OutlinedDangerButton`, umrandet in der Warnfarbe). Der Satz "Raum {name} entfernen?" ist selbst formuliert und steht in den Übersetzungen unter "Unsicher".
9. **Punkt 8 (Prüfung in fünf Sprachen) und die Stelle T** sind noch nicht gebaut. Das gehört zu Task 16 und geschieht nur mit Nikos Ja (siehe unten).

**Räume und Plan**

10. **Räume:** `Room`, `TablePlace`, `TableShape`, `cleanRooms` in `domain/room.dart`, ohne Zugriff auf `data/`. `cleanRooms` geht der Reihe nach: Ein erstes "lokal" mit schlechtem Bereich verbraucht den Namen, ein späteres gültiges "lokal" fällt dann auch weg. Ein Platz, dessen Form fehlt oder unbekannt ist, wird ein Quadrat; ein Platz ohne ganze Zahlen fällt weg.
11. **Welche Tische es gibt** beantwortet `TableLayout` (`data/room_settings.dart`). Der erste Raum übernimmt `tableCount`. `removeRoom` des letzten Raums setzt `tableCount` auf die höchste Nummer dieses Raums (zwischen 1 und 99). `placeTable` für einen unbekannten Raum gibt `false`.
12. **Die Zahl an der Raumtaste** zählt die besetzten Tische, die die Kacheln des Raums zeigen, im ersten Raum auch besetzte Tische ohne Raum (zum Beispiel Tisch 15).
13. **Die Zeile "Küchenbon fehlt" über den Räumen** steht nur für Bestellungen, deren Kachel nicht im gezeigten Raum liegt. Im Raum mit der Kachel trägt die Kachel das Zeichen, wie schon in 1.14.0. Will Niko die Zeile immer sehen: eine Zeile in `tables_screen.dart`.
14. **Plan:** Das Feld wächst mit der Schrift (`textScaler.scale(planCellMin)`, bei 1,3 also 62,4 dp, nie unter 48 dp). Darum rollt der Plan bei 1024 x 600 mit Schrift 1,3. Ist das Raster schmäler als die Fläche, steht es mittig mit einem dünnen Umriss des Raums. Besetzte Tische sind in der Akzentfarbe gefüllt, freie umrandet. Die kleinen Kacheln unter dem Plan zeigen die Nummer allein, die Theke "Theke N".
15. **Die Kachel liest sich für Vorlese-Hilfen gleich** (der Satz ist Zeichen für Zeichen derselbe, in `_tableSentence`), der Knoten ist aber einer statt zwei.
16. **Anordnen ersetzt die ganze Übersicht** bis "Fertig". "Sofort kassieren", "Neue Bestellung Theke", die Reihe der Räume und die Hinweise "Küchenbon fehlt" sind solange weg. Den Raum wechselt man erst nach "Fertig". So öffnet kein Tipp eine Bestellung.
17. **Die Formtasten und "Aus dem Plan nehmen" sind immer da** und gesperrt, bis ein Tisch mit Platz gewählt ist (der Entwurf sagt "ist ein Tisch gewählt, stehen unten"). So springt das Raster beim Wählen nicht. Beim Anordnen sehen alle Tische frei aus (ohne Betrag und Zeichen). Die Ziele sind hell gefüllt mit einem Plus und haben einen Text für Vorlese-Hilfen ("Spalte 4, Reihe 3", ab 1 gezählt, `planCell`).
18. **"Hier ist kein Platz." steht 2,5 s** (`KassaTokens.planNoSpaceStay`). Ein neu gesetzter Tisch ist ein Quadrat, und nur freie Felder sind Ziele, ein Quadrat passt also auf jedes. Der Satz kommt darum nur bei einem Tisch in der Form "Quer" oder "Hoch", der am Rand des Rasters oder neben einem anderen Tisch nicht ganz Platz hat, oder wenn sich der Stand zwischen Blick und Tipp ändert. Der Tisch bleibt dann, wo er war. Wirft `placeTable`, gilt das wie `false`.
19. **Zurück:** Der Zurück-Knopf von Android schließt das Anordnen (`PopScope`), wie "Fertig".

**Allergene**

20. **Der Leser der Speisekarten-Datei hat am Tablet und am Server dieselben Regeln:** Jeder Eintrag einer Liste unter `allergene` ist genau ein Buchstabe (`["A, C"]` ist ein Fehler, ebenso `"keine"` als Eintrag). Ein Wert, der kein Text ist, steht als JSON in der Meldung (`Allergen "5"`). Ein Randfall unterscheidet die beiden: Die Zahl `5.0` steht am Tablet als `5.0`, am Server als `5` in der Meldung, weil JavaScript keinen Unterschied kennt. Beide lehnen die Datei ab, nur das Stück in der Meldung ist verschieden. Mehrere unbekannte Stücke: eine Meldung für das erste. Ein Schlüssel `allergene` mit `null` gilt als fehlend.
21. **Abgleich:** `setItemAllergens` vergleicht den gespeicherten Text. `{G, A}` schreibt nach `{A, G}` nichts, `{}` und `null` bleiben verschieden. Am Server liegen `encodeAllergens` und `decodeAllergens` in `device/push_item_change.ts` neben der Liste der Buchstaben, `menu/` holt sie von dort. Im Abruf steht `allergens` am Ende der Zeile. Einspielen ohne Schlüssel schreibt beim Update den alten Wert zurück. Hat `allergens` im Abruf die falsche Art, gilt die übliche Meldung `Feld hat die falsche Art: allergens`.
22. **`catalogToWire`** (die Form der Speisekarte, die auch der Server beim Lesen erzeugt) schreibt `allergens` nur für Kennungen, bei denen die Datei den Schlüssel hatte (`allergensGiven`). So bleiben die alten Beispieldateien Byte für Byte gleich.
23. **Blatt unter "Artikel":** ein Blatt von unten (`showKassaSheet` mit dem neuen wahlfreien `tall`, Vorgabe `false`), 90 % der Höhe, kein Dialog (der erzwingt links nach rechts). Die zwei Tasten unten sind eigene (bis zu zwei Zeilen, "Wieder auf nicht erfasst" grau umrandet, nicht rot). Der Schalter ist nur Zeichnung, getippt wird die ganze Zeile. Zurück-Pfeil, Android-Zurück, Tipp daneben und Wisch nach unten schließen, ohne zu schreiben. In der Liste steht der Buchstabentext in der zweiten Zeile, die Zeilenhöhe bleibt 64.
24. **Der lange Tipp zeigt die Allergene so:** Eine feste Zeile `sold-out-allergens-letters` mit allen Buchstaben steht unter "Allergene" und rollt nie weg. Darunter steht je Buchstabe der Name, mit sichtbarem Rollbalken. Ist bei irgendeinem Artikel der Speisekarte etwas erfasst, steht der Block bei jedem Artikel, und das Blatt öffnet hoch (`tall`). Das geht über den Entwurf hinaus (er verlangte nur Zeilen je Buchstabe). Grund: Ein Gast fragt, und die Antwort darf nicht unter der Kante liegen. Der Stand folgt der Speisekarte (Strom), nicht dem Artikel, der beim Öffnen übergeben wurde. Stillgelegte Artikel sind schon im Katalog nicht da.
25. **Allergenliste drucken:** Wirft der Druck, steht der Satz für `PrintProblem.unreachable`. Die Taste ist nur während des Drucks gesperrt, nach dem Drucken kommt kein Hinweis. Bei engem Kopf (1024 x 600, Schrift 1,3) steht sie in einer eigenen Zeile unter dem Titel (die Breite wird gemessen, `allergenPrintWidth`), und der Name der Kategorie wird nicht mehr gekürzt. Es gibt zwei Bilder mehr als im Plan (`artikel_allergenliste_drucken_hell`, `_klein`).
26. **Die gedruckte Liste ist nur als Bytes geprüft** (Latin-1 lesbar, "ä" in PC858, Lauf im `FakePrinter`), nicht auf einem echten Drucker. Das ist ein Punkt der Prüfliste (Teil G).
27. **In der Zeile unter "Artikel"** verschwinden bei 1024 x 600 mit Schrift 1,3 die Buchstaben. Sie stehen im Detail. Der Pfandtext behält seine Breite und ist dort wie in 1.14.0 gekürzt ("plus 0,25 €…"). Der Kopf kann beim Wechsel der Kategorie in der Höhe springen.
28. **Die 14 Namen und die drei neuen Tasten** (`allergenSave`, `allergenSaveNone`, `allergenReset`) stehen in en, zh, tr und ar unter "Unsicher" (Spec 5.3), ebenso `roomRemoveQuestion`, `roomTabBusy` und `stationPrinterSearch`.

**Sonstiges**

29. **Stufe-3b-Tests dürfen später angepasst werden**, solange keine Erwartung wegfällt und kein Bild ungesehen neu erzeugt wird. Der Entwurf von Abschnitt 7 meint mit "vorhanden" nur das, was es in 1.14.0 schon gab (R3). So wurden zwölf Tests aus Task 4 auf Räume ohne Plan umgestellt (die fünf Bilder dazu blieben gleich), und fünf Bilder dieser Stufe sind nach dem Ansehen neu erzeugt (vier aus Task 9, eines aus Task 10).
30. **Probe-Datenbank:** `app/test/data/fixtures/kassa_v11.sqlite` entsteht mit `cd app && ~/flutter/bin/flutter test tool/make_kassa_v11_fixture.dart` aus dem Code von 1.14.0 und bricht ab, wenn `schemaVersion` nicht 11 ist.
31. **Probedateien für den Server:** `shared/fixtures/menu/inputs/allergene.json`, `fehler-allergen-unbekannt.json` und `shared/fixtures/sync/item_allergens.json` sind neu. Die alten Dateien bleiben bis auf Stelle U unverändert.
32. **Das Gerüst "nichts eingestellt, nichts anders"** (`stufe_3b_off_test.dart`) erlaubt `room-section`, `room-add` und `detail-allergens*` nur an ihren Orten und verlangt sie dort mit einem eigenen Test. Überall sonst sind die neuen Schlüssel verboten, im Imbiss auch `room-add`. Neu zu sehen sind ohne Einstellung also genau zwei Dinge: die Karte "Räume" in den Einstellungen (nur bei "Restaurant") und die Zeile "Allergene" im Detail unter "Artikel".
33. **Reihenfolge beim Ausrollen ist Pflicht:** zuerst der Server (mit Schritt 0008), dann das Tablet. Ein Tablet mit 1.14.0 liest das neue Feld nicht und arbeitet weiter; ein alter Server lehnt eine Änderung an `allergens` ab, und das Tablet sendet sie nicht noch einmal.
34. **"Wieder auf nicht erfasst" fragt erst nach:** Ein Tipp schreibt nichts. Unten im Blatt steht die Frage mit "Zurück" und "Löschen" (wie bei "Raum entfernen"); erst "Löschen" schreibt. Solange die Frage steht, sind "Speichern" und die 14 Schalter ohne Wirkung. Der Zurück-Pfeil und das Zurück des Systems schließen das Blatt, ohne zu schreiben.
35. **Nach dem Druck der Allergenliste** steht kurz "Allergenliste gedruckt." (`allergen-printed-toast`). Scheitert der Druck, bleibt es beim Hinweis `allergen-print-failed`.
36. **Ein gespeicherter Wert nur mit unbekannten Buchstaben ist "nicht erfasst".** `decodeAllergens` gibt dann `null`; "keine" kommt nur aus dem leeren Text (oder nur Leerzeichen). Ein Wert mit mindestens einem bekannten Buchstaben behält die bekannten.
37. **"Tisch wechseln" im Imbiss** zeigt keine Raumüberschriften und die Tische wie in 1.14.0, auch wenn früher Räume gespeichert wurden. Räume zählen dort nur, wenn die Kassa auf "Restaurant" steht (wie in der Übersicht "Tische").

### Alte Tests und Bilder, die rot sind und auf Nikos Ja warten

Nikos Ja liegt zu keiner Stelle vor (Karte an Niko gestellt, unbeantwortet). Task 16 ändert eine Stelle nur mit seinem Ja und schreibt jede geänderte Stelle mit altem und neuem Wert in eine Liste. Bis dahin bleiben sie rot, und GitHub zeigt sie rot. Nichts davon ist ein Fehler im Bau.

- **A (26 Tests):** `migration_test.dart` und `migration_v6_test.dart` bis `migration_v11_test.dart` erwarten Version 11 und bekommen 12.
- **B (1 Test, Server):** `server/test/migrate.test.ts`, die Liste der Schritte braucht `0008_item_allergens.sql`.
- **C (30 Bilder):** die Bilder `einstellungen_server_*` zeigen die Versionsnummer und sind seit der Version 1.15.0 rot (72 und 101 Pixel Unterschied je Bild).
- **E (3 Bilder):** `einstellungen_art_restaurant_hell`, `_dunkel`, `_arabisch` (die neue Karte "Räume" liegt im Bild).
- **M (2 Bilder):** `artikel_liste_hell` und `_dunkel` (die neue Zeile "Allergene" im Detail).
- **S (1 Bild):** `einstellungen_station_entfernen_hell` (Punkt 2).
- **T (nicht gebaut):** `l10n_orders_test.dart` nutzt noch die eigene Kopie der Prüfung (Punkt 8).
- **U (3 Tests, Server):** `shared/fixtures/sync/pull_full.json` und `pull_delta.json` brauchen je Artikel `"allergens": null` (zwei Tests in `pull.test.ts`, einer in `sync_fixtures.test.ts`). Die zwei Dateien lassen sich mit `KASSA_WRITE_FIXTURES=1 npx vitest run test/sync_fixtures.test.ts` neu schreiben. Danach muss im Diff nur `"allergens": null` dazukommen.
- **Nicht genannte Stellen (brauchen eine zweite Karte):** 59 Bilder der Kachel in der Kassa (der Zusatz "3 Stück" steht jetzt ganz, vorher "3 …"; in `card_golden_test`, `cash_golden_test`, `imbiss_open_orders_golden_test`, `kassa_golden_test`, `l10n_golden_test`, `stufe_1a_golden_test`, `stufe_1b_golden_test`, `stufe_3a_l10n_golden_test`), `einstellungen_station_bar_klein` (Sprachtaste, Punkt 10) und `gaenge_einstellungen_hell` (neue Karte "Räume").
- **Zwei Bilder dieser Stufe konnten nicht neu erzeugt werden:** `artikel_allergenliste_drucken_klein` und `artikel_allergene_blatt_arabisch`. Die Sitzung hat den Befehl `--update-goldens` abgelehnt und nichts wurde umgangen. Beide Unterschiede sind angesehen und gewollt (die Taste steht jetzt in einer Zeile). Bis sie neu erzeugt sind, sind `item_allergens_golden_test` (Arabisch) und `allergen_kassa_golden_test` ("Papier leer") rot. Task 16 erzeugt sie nur mit Nikos Ja neu.

### Offen (bald beheben)

Stand nach Task 14. Erledigt sind die zwei Punkte zum Kopf von "Artikel" und zur Zeile der Liste aus Task 10 (Task 14). Die Schlussrunde steht noch aus.

*Vor dem Ausliefern ansehen:*

- Die Zähler, die Namen und "Raum entfernen" in der Karte "Räume" sind für Nicht-Chefs nur mit `IgnorePointer` und `Opacity` gesperrt. Besser: `onTap` auf `null`, wie beim Zähler der Tische, damit Vorlese-Hilfen sie als gesperrt melden.
- Der Test `room_settings_test` "Mitarbeiter" prüft die Räume nur in den Props, `s.rooms isEmpty` ist immer wahr. Besser: Räume ins Repository setzen und prüfen, dass sie nach den Tipps gleich sind.
- Das Ausrollen bleibt "zuerst der Server, dann das Tablet": Eine abgelehnte Änderung an `allergens` wartet nicht weiter. Käme das Tablet vor dem Server, könnten zwischendurch erfasste Buchstaben später wieder auf "nicht erfasst" fallen (nie auf "keine").

*Später:*

- `floor_plan_arrange.dart` (um Zeile 575): Nach gelungenem `placeTable` räumt nur der Listener `_wanted[n]` weg. Kommt der Strom vor dem Future, bleibt der Eintrag bis zur nächsten Meldung (unsichtbar). Im Erfolgsweg zusätzlich `_wanted.removeWhere((_, w) => w.seq <= _doneSeq)`. Ein falsch umbrochener Kommentar in der Nähe; kein Test mit zwei Speicherungen zugleich.
- `allergen_sheet.dart`: `_busy` bleibt wahr, wenn `closeIfCurrent` nach gelungenem Schreiben `false` gibt. Dann zurücksetzen. `FailedHint` nach `lib/ui/` (heute importieren sich `allergen_sheet` und `item_detail` gegenseitig). Feste Maße (60, 40, 64, 190) statt `KassaTokens`. Kein Test "Zurücksetzen scheitert".
- `allergen_sheet.dart` (um Zeile 235 bis 268): Die Einrückung der Tasten unten (`IntrinsicHeight`, `Row`) ist nicht im Stil der Datei. `item_row.dart`: Die Importe stehen nicht in der Reihenfolge (`data/providers.dart` und `domain/allergen.dart` nach `domain/catalog.dart`); Task 14 hat daran nichts geändert.
- `wire.dart` in `catalogToWire`: `i.allergens ?? const {}` ist unerreichbar. Besser `i.allergens!`, damit "nicht erfasst" nie still zu "keine" wird.
- `parse_menu.ts`: Der Kommentar über `allergensOf` sagt "wie `parseAllergenInput`". Ein Satz dazu, dass die Zahl `5.0` am Server als `5` in der Meldung steht. Ein leerer Listeneintrag gibt `Allergen "" kennt die Kassa nicht.` Der Test zu `{"a":1}` prüft nur Anfang und Ende der Meldung. Kein Test "ungültiger Eintrag neben gültigem in einem Stapel". Besser eine eigene Datei `src/allergens.ts` statt der Funktionen in `push_item_change.ts`. Die Reihenfolge `seq` der gemeinsamen Datei wird am Tablet nicht geprüft.
- Task 3: `_pick` und `_setRange` in `room_section.dart` wiederholen busy, try und catch; ein `false` von `addRoom` oder `setRoomRange` bleibt still.
- Task 2: In `room_repository_test.dart` (um Zeile 501) schluckt `removeRoom(...).then((_) {}, onError: (_) {})` jeden Fehler; besser `expectLater(..., throwsA(isA<RoomInUse>()))`. Kein Test zeigt das Neu-Lesen in der Transaktion. Überlange Zeilen in `room_test.dart`.
- Task 4: Es fehlt ein Test: Tisch ohne Raum (15) mit fehlendem Zettel, während der Gastgarten gewählt ist. Ungleich umbrochene Zeilen in `tables_rooms_test.dart`.
- Task 5: Der Plan hat feste Maße für die Zeichen (22 und 14). `_planMinHeight` hat keinen eigenen Test.
- Task 10: Der Test der Reihenfolge in der Kategorie gibt allen Artikeln Platz 0 (der Code verlässt sich auf die sortierte Speisekarte). Kein Test, dass "ä" richtig in den Druckbytes landet. Die Überschrift über zwei Zeilen bei 32 Spalten ist ungeprüft. Nach gelungenem Druck kommt keine Rückmeldung. Der Test bei 1280 x 800 druckt mit `print` und prüft nur `>= 5`. Ein Blatt ohne Katalogwert beim Öffnen und ein Artikel ohne Erfassung öffnen nicht hoch.
- Task 11: Punkt 11 hat keine Gegenproben (Port 9101, Bluetooth, USB, leer). Punkt 1: kein Test "Einstellungen melden sich neu, Zähler bleibt 1" und keiner für "Nochmal suchen" nach der Suche. Punkt 3: nur eine Reihenfolge getestet (Bar zuerst, dann Küche).
- Task 12: Der Weg "Animationen aus" beim x hat einen Zeitgeber ohne Test, und `_ready` wird nie zurückgesetzt. Der Haken der Sprachtaste sitzt sehr nah an der runden Ecke, bei Schrift über 1,3 kann der Name in die Höhe des Hakens reichen. Auf der Kachel ist wenig Abstand zwischen der Zeile des Zusatzes und dem Preis. Liegt ein Blatt über dem Formular für Kundendaten, bleibt das Formular mit `_saving` offen.
- Task 13: `room_random_test.dart` prüft am Ende nur, dass jede Art von Schritt vorkam, nicht Untergrenzen für angenommene Schritte. Die Tests in `room_crash_test` könnten einen Schreibweg in mehreren Schritten nicht entdecken (heute ist `placeTable` ein einziges Schreiben). Der Abend-Test sucht nur "lokal" und "gastgarten".
- Task 14: `allergenPrintWidth` hat feste Maße (22, plus 8) neben der Taste. `_isLetters` ist toter Code. Der Test in Arabisch gibt es nur in einer Größe. Die Prüfung der Sprachtaste fängt nur Überlappung.
- Der Aufruf `closeIfCurrent(result)`, `showKassaSheet(tall)`, `catalogToWire`, `reprintRoundAt` und `LateKitchenTicket.problems` stehen als neue Parameter oder Methoden neben den alten Aufrufen. Wer sie später ändert, sollte die Tests aus 1.14.0 dazu laufen lassen.
