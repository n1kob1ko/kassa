# Kassa Stufe 3a: Stationen, Gänge, ausverkauft

Stand: 29.11.2026. Entwurf von Claude. Niko am 29.11.2026 im Projekt-Chat: "geh alles durch" (die restlichen Stufen der Roadmap der Reihe nach bauen). Gebaut wird nach diesem Entwurf, außer Niko widerspricht.

Gehört zur Roadmap "Kassa: Nächste Schritte für Restaurant und Handel" (https://claude.ai/artifact/7AYwSKehrHpS2wMFGKv1NG) und folgt auf Stufe 2 (`2026-11-29-stufe-2-offene-bestellungen-design.md`, Version 1.13.0).

## 1. Worum es geht

Stufe 3 der Roadmap heißt "Tischplan und Stationen": Räume und Tische zeichnen, mehrere Drucker mit Zuordnung pro Kategorie, Gänge mit Abruf, Ausverkauft-Schalter, Allergene. Das ist zu viel für eine Version. Darum wird Stufe 3 geteilt, wie schon Stufe 1:

- **Stufe 3a (dieser Entwurf, Version 1.14.0):** alles rund um die Küche. Mehrere Stationen mit eigenem Drucker, Gänge mit Abruf, "Ausverkauft" mit einem Tipp. Dazu die kleinen Punkte, die die Schlussprüfung von Stufe 2 offen gelassen hat.
- **Stufe 3b (eigener Entwurf, Version 1.15.0):** Räume und Tischplan, Allergene.

Warum zuerst 3a: Die offenen Punkte aus Stufe 2 sollen schnell weg, und Stationen und Gänge ändern denselben Teil des Codes (Küchenzettel), den Stufe 2 gerade gebaut hat.

Heute gibt es genau einen Küchendrucker. Jede Kategorie kommt auf den Küchenbon oder nicht. In einem Lokal mit Bar gehen die Getränke aber an die Bar und das Essen in die Küche. Und wer Vorspeise und Hauptspeise zusammen bestellt, will, dass die Küche die Hauptspeise erst kocht, wenn der Tisch so weit ist.

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele**

1. Bis zu vier **Stationen** (zum Beispiel Küche, Bar, Sushi). Jede hat ihren Drucker und ihre Sprache. Jede Kategorie gehört zu einer Station oder zu keiner.
2. "Bestellen" druckt an jeder Station nur ihre Zeilen. Storno, Kopie, Tischwechsel und "Küchenbon fehlt" gehen je Station.
3. **Gänge:** Beim Bonieren auf eine Bestellung setzt "Nächster Gang" eine Trennlinie. Die Küche sieht den späteren Gang gleich, mit dem Wort "WARTEN". "2. Gang abrufen" schickt der Küche den Zettel "ABRUF". Ein Tisch bleibt besetzt, solange ein Gang wartet.
4. **Ausverkauft:** Ein langer Tipp auf einen Artikel in der Kassa sperrt ihn für heute. Er kommt nach dem Tagesabschluss von selbst wieder.
5. Die Punkte "Bald beheben" aus Abschnitt 10 des Entwurfs von Stufe 2 sind behoben (Abschnitt 5.5).

**Nicht-Ziele (kommen später oder gar nicht)**

- Räume, Tischplan als Bild, Namen für Tische, Allergene: Stufe 3b.
- Sitzplätze (wer am Tisch hat was bestellt): Stufe 4, zusammen mit den Handgeräten. Dort bringt es am meisten, und getrennt zahlen geht seit Stufe 2 schon Stück für Stück.
- Küchenmonitor statt Papier: Stufe 5.
- Eine Zeile an zwei Stationen zugleich drucken (Burger an Grill und an Kalte Küche).
- Eine eigene Station je Artikel. Die Zuordnung geht über die Kategorie, wie heute der Küchenbon.
- Gänge mit Uhr (die Kassa ruft von selbst nach 20 Minuten ab).
- "Ausverkauft" für einzelne Optionen (zum Beispiel "Avocado ist aus"), Bestand mit Stückzahl ("noch 3"). Bestand kommt mit Stufe 6.
- "Ausverkauft" zwischen mehreren Geräten teilen: Stufe 4.

**Anti-Ziele (so wäre es gescheitert, auch wenn es läuft)**

- Wer nichts einstellt, merkt etwas. Mit einer Station, ohne Gänge und ohne ausverkaufte Artikel ist jeder Bildschirm und jeder Ausdruck wie in 1.13.0, im Imbiss und im Restaurant.
- Eine Zeile kommt an keiner Station an, oder an zwei, ohne dass es jemand merkt.
- Ein Gang wird nie abgerufen, weil niemand sieht, dass er wartet.
- Die Küche kocht einen wartenden Gang sofort, weil der Zettel nicht deutlich "WARTEN" sagt.
- Ein ausverkaufter Artikel bleibt für immer gesperrt, weil ihn niemand zurückstellt.
- Jemand muss beim Bestellen, Abrufen oder Sperren Text tippen.

## 3. Rahmenbedingungen

- **Bestand im Code (1.13.0, Datenbank am Tablet 10):**
  - Die Einstellungen der Kassa haben genau eine Küche: `kitchenMode` (Aus, Am Bondrucker, Am Küchendrucker), `kitchenLanguage`, die Angaben des Küchendruckers und `kitchenSkipCategories` (Kategorien ohne Küchenbon). Die Karte dazu heißt "Küche" (`features/settings/kitchen_section.dart`).
  - Es gibt zwei Drucker-Objekte: `receiptPrinterProvider` und `kitchenPrinterProvider` (`devices/device_providers.dart`). Ist als Küchendrucker derselbe Drucker gewählt wie als Bondrucker, ist es dasselbe Objekt mit einer Warteschlange.
  - Imbiss und "Sofort kassieren": Der Küchenbon entsteht nach dem Bezahlen aus dem Bon (`KitchenService.printFor`, `printForSale`). Scheitert er, steht ein Hinweis über dem Bon (`late_kitchen.dart`, nur im Speicher).
  - Bestellung: Jede bestellte Zeile merkt sich `forKitchen`. Jeder Zettel (Runde, Storno, Tischwechsel) hat eine Zeile in `kitchen_slips` mit Zustand (`pending`, `printed`, `failed`, `hidden`). `OrderKitchen.printSlip` druckt ihn genau einmal (`features/orders/order_kitchen.dart`).
  - Artikel haben schon den Schalter "Im Verkauf" (`inSale`). Er steht im Bereich "Artikel", gilt dauerhaft und geht zum Server. Ein Artikel, der nicht im Verkauf ist, steht in der Kassa grau da mit "Nicht im Verkauf".
  - Der Server kennt neun Arten von Einträgen im Protokoll einer Bestellung und lehnt jede andere ab (`server/src/device/push_order_event.ts`, Prüfung in der Tabelle `order_events`). Den Inhalt der Einzelheiten prüft er nicht.
- **Regeln aus allen Teilen bisher:** Jede Änderung an der Datenbank am Tablet braucht eine Migration mit Test. Jeder neue Text an der Kassa braucht fünf Sprachen; der Küchenbon steht in der Küchensprache. Keine Texteingabe im Kassenablauf. Alte Tests und Bilder werden nur mit Nikos Ja geändert. Der Server wird vor der App ausgerollt.
- **Recht:** Stationen, Gänge und "ausverkauft" ändern nichts am Bon und nichts an der Signatur. Der Abruf eines Gangs ist eine "nachträgliche Änderung" im Sinn des Erlasses (siehe Stufe 2, Abschnitt 3) und kommt darum ins Protokoll.

## 4. Wege, die zur Wahl standen

**Wohin eine Zeile gedruckt wird**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| A. Ein Drucker bleibt, der Zettel bekommt Überschriften ("BAR", "KÜCHE") | Kein neuer Drucker, kleiner Bau | Jemand muss den Zettel zerreißen und zur Bar tragen. Löst das Problem nicht |
| **B. Stationen mit eigenem Drucker, jede Kategorie gehört zu einer Station** | So arbeiten Lokale. Einrichten geht über die Kategorien, die es schon gibt | Mehrere Drucker, mehrere Zettel je Runde, "Küchenbon fehlt" je Station |
| C. Station je Artikel wählbar | Ganz genau | Hunderte Artikel einzeln einstellen. Niemand pflegt das |

Gewählt: **B.**

**Wie die bestehende Küche zur Station wird**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| A. Alles neu: eine Tabelle "Stationen", die heutigen Einstellungen der Küche wandern hinein | Sauberes Modell | Jede Stelle, die heute die Küche liest, ändert sich, samt aller alten Tests dazu. Großes Risiko für den Imbiss |
| **B. Die Einstellungen der Küche von heute bleiben und sind die erste Station. Bis zu drei weitere kommen dazu** | Wer nichts einstellt, hat genau die Einstellungen von heute. Alte Tests, die Einstellungen bauen, bleiben | Die Küche und die weiteren Stationen sind zwei Formen im Code. Jede Stelle, die heute fragt "ist die Küche an?", muss neu fragen "druckt die Station dieser Zeile?" |

Gewählt: **B.**

**Was die Küche von einem späteren Gang sieht**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| A. Nichts, bis er abgerufen wird | Kann nicht zu früh gekocht werden | Die Küche kann nichts vorbereiten und weiß nicht, was kommt. Ein Abruf während der Drucker hängt, und die Küche hat gar nichts |
| **B. Alles sofort, der spätere Gang unter "WARTEN". Beim Abruf kommt ein Zettel "ABRUF" mit den Zeilen noch einmal** | Die Küche sieht, was kommt, und bekommt ein klares Zeichen. Der Zettel "ABRUF" reicht allein, niemand sucht den alten | Die Zeilen stehen auf zwei Zetteln. Darum sagt der zweite groß "ABRUF" |
| C. Die Kassa ruft nach einer Zeit von selbst ab | Niemand vergisst es | Die Kassa weiß nicht, wann der Tisch fertig gegessen hat |

Gewählt: **B.**

**Ausverkauft**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| A. Nichts bauen, "Im Verkauf" unter "Artikel" reicht | Gibt es schon | Fünf Tipps weit weg von der Kassa. Geht zum Server und bleibt für immer aus, bis jemand daran denkt |
| **B. "Heute aus" mit einem langen Tipp in der Kassa, kommt nach dem Tagesabschluss von selbst zurück** | Schnell, und am nächsten Tag stimmt die Karte wieder | Ein zweiter Zustand neben "Im Verkauf" |
| C. Bestand mit Stückzahl | "Noch 3 Stück" | Jemand muss zählen und eintragen. Das ist Handel (Stufe 6) |

Gewählt: **B.**

## 5. Der Entwurf

### 5.1 Stationen

**Einrichten (Einstellungen, Karte "Küche", nur Chef)**

- Die Karte "Küche" bleibt, wie sie ist. Was heute dort steht, ist die erste Station und heißt "Küche".
- Neu in der Überschrift der Karte, rechts oben: die Taste **"Weitere Station"**. Mit der Küche gibt es höchstens vier Stationen; dann ist die Taste weg. (Nachtrag beim Bau, 29.11.2026: zuerst stand hier "am Ende der Karte". In der Überschrift ist die Taste ohne Scrollen zu sehen, auch wenn die Küche auf "Aus" steht und auch wenn die Karte mit drei Stationen lang ist; nach dem Anlegen rollt der Bildschirm zum neuen Block. Die Karte wird dadurch nicht höher: Die vier Bilder `einstellungen_kueche_*` und die alten Tests der Einstellungen bleiben, wie sie sind. Dafür zeigt ein anderes altes Bild die neue Taste: `einstellungen_neu_einspielen_hell`.)
- Jede weitere Station hat einen eigenen Block in der Karte mit:
  - **Name:** aus einer festen Liste, als große Tasten: Bar, Schank, Grill, Pizza, Sushi, Kalte Küche, Dessert, Küche 2. Niemand tippt. Zwei Stationen können nicht denselben Namen haben. Der Name wird beim Anlegen gewählt und bleibt. Er ist zugleich die Kennung der Station: Zeilen und Zettel merken sich den Namen (als festen Schlüssel, zum Beispiel `bar`), keine Nummer. Wer einen anderen Namen will, entfernt die Station und legt eine neue an.
  - **Druckt:** "Am Bondrucker" oder "Eigener Drucker" (dieselbe Drucker-Auswahl wie beim Küchendrucker heute: Netz, USB, Bluetooth, Breite).
  - **Sprache** des Zettels, wie bei der Küche heute.
  - **"Probe drucken"** und **"Station entfernen"**.
- **Kategorien:** Solange es nur die Küche gibt, sieht die Liste der Kategorien aus wie heute (Schalter an oder aus, und nur zu sehen, wenn die Küche an ist). Sobald es eine weitere Station gibt, steht die Liste immer da, und jede Kategorie hat statt des Schalters eine Auswahl: je Station eine Taste und "Kein Zettel". Eine neue Kategorie gehört zur Küche, wie heute.
- **"Aus" bei der Küche** heißt ab jetzt nur noch: Die Küche druckt nichts. Heute ist "Aus" der Hauptschalter für jeden Küchenzettel. Mit weiteren Stationen gilt: Jede weitere Station druckt, sobald es sie gibt, auch wenn die Küche auf "Aus" steht. Ohne weitere Station ist "Aus" genau wie heute.
- **Station entfernen** geht nur, wenn keine Bestellung offen ist. Ihre Kategorien gehören danach wieder zur Küche. Zettel dieser Station, die noch fehlen (von Bestellungen, die schon zu Ende sind), werden ausgeblendet. Die Rückfrage sagt beides.
- Stationen gibt es im Imbiss und im Restaurant.

**Drucken**

- Jede Zeile gehört zu der Station ihrer Kategorie, wenn diese Station gerade druckt (die Küche nicht auf "Aus"). Sonst gehört sie zu keiner. Eine bestellte Zeile merkt sich ihre Station beim Bestellen, wie heute `forKitchen`. Ändert jemand später die Zuordnung oder schaltet die Küche ein, bleiben Storno, Kopie und Abruf bei dem, was beim Bestellen galt.
- Gibt es die Station einer Zeile nicht mehr (entfernt, und die Bestellung ging durch den Storno eines Bons wieder auf), entsteht für diese Zeile kein Zettel mehr.
- **Bestellung:** "Bestellen" speichert je Station, die Zeilen in dieser Runde hat, einen Zettel in `kitchen_slips` und druckt jeden an seinem Drucker. Dasselbe gilt für Storno (Stationen der stornierten Zeilen), Tischwechsel (alle Stationen, die für diese Bestellung schon etwas bekommen haben) und Abruf (5.2). "Küchenbon noch einmal" druckt die Kopie der Runde an jeder Station der Runde.
- **Imbiss und "Sofort kassieren":** Nach dem Bezahlen geht je Station ein Küchenbon hinaus. Der Hinweis nach einem Fehldruck gilt je Station.
- **Ein Drucker, eine Warteschlange:** Zeigen zwei Stationen auf denselben Drucker (gleiche Art, gleiche Adresse) oder auf den Bondrucker, teilen sie sich eine Warteschlange. Die Zettel kommen nacheinander, nie durcheinander.
- **Der Zettel:** Oben steht heute groß "KÜCHE" (in der Küchensprache). Am Zettel einer weiteren Station steht an derselben Stelle ihr Name ("BAR"), in der Sprache der Station. Sonst ist der Zettel gleich gebaut. Der Zettel der Küche ist Punkt für Punkt wie heute.
- **Jeder Zettel zeigt den Stand seines Eintrags im Protokoll,** nicht den Stand von jetzt. Das gilt auch, wenn er später über "Küchenbon fehlt" gedruckt wird (wichtig für "WARTEN" und für die Mengen beim Abruf, 5.2).
- **"Küchenbon fehlt":** Jeder Zettel hat weiter seinen eigenen Zustand. Kam der Zettel der Bar nicht, der der Küche aber schon, fehlt nur der der Bar. Gibt es mehr als eine Station, nennt der Hinweis die Station ("Küchenbon fehlt: Bar"). "Drucken" druckt nur diesen einen Zettel. Die Regel aus Stufe 2 bleibt: Nichts druckt von selbst ein zweites Mal.
- "Geräte testen" bleibt, wie es ist (dort steht auch heute kein Küchendrucker). Jede Station hat ihre eigene Probe.

### 5.2 Gänge

**Einschalten:** Einstellungen, Karte "Tische" (nur im Restaurant), neuer Schalter **"Gänge"**. Vorgabe: aus. Ist er aus, gibt es die Taste "Nächster Gang" nicht, und alles ist wie in 1.13.0. Ausschalten geht nur, wenn an keiner Bestellung etwas wartet; sonst sagt die Kassa, wie viele Bestellungen einen wartenden Gang haben.

**Bonieren**

- Gänge zählen je Bestellung, nicht je Runde. Jede Bestellung merkt sich, bis zu welchem Gang abgerufen ist. Am Anfang: 1.
- "Neu" beginnt immer bei dem Gang, der gerade abgerufen ist. Was dort ohne Trennlinie boniert wird, ist "sofort".
- In einer Bestellung steht im Teil "Neu" die Taste **"Nächster Gang"**. Sie setzt eine Trennlinie mit dem nächsten Gang: am Anfang "2. Gang", noch einmal "3. Gang". Ist an der Bestellung schon der 2. Gang abgerufen, heißt die erste Trennlinie "3. Gang". Was nach einer Trennlinie boniert wird, gehört zu diesem Gang. Höchstens bis zum 9. Gang; dann ist die Taste weg.
- Die Taste ist gesperrt, solange nach der letzten Trennlinie nichts liegt (keine zwei Trennlinien hintereinander). Am Anfang von "Neu" geht sie: Wer nur etwas für den nächsten Gang nachboniert, tippt zuerst "Nächster Gang".
- Derselbe Artikel in zwei Gängen sind zwei Zeilen. Heute legt die Kassa gleiche Artikel in eine Zeile zusammen (`Cart.add`); das gilt weiter nur innerhalb eines Gangs.
- Fällt die letzte Zeile nach einer Trennlinie weg, fällt die Trennlinie mit weg.
- Der Entwurf merkt sich Zeilen, Gänge und die letzte Trennlinie (auch wenn nach ihr noch nichts liegt) über "Tische" und über einen Neustart.
- Unter "Sofort kassieren" und im Imbiss gibt es die Taste nicht. Der Bon-Entwurf des Imbiss ist gespeichert Byte für Byte wie in 1.13.0.

**Was "wartet" heißt**

- Eine bestellte Zeile **wartet**, wenn ihr Gang höher ist als der abgerufene Gang der Bestellung und sie nicht ganz storniert ist. Ob sie schon bezahlt ist, spielt keine Rolle: Wer vor dem Dessert zahlt, bekommt das Dessert trotzdem erst auf Abruf.
- **Eine Bestellung, an der etwas wartet, geht nicht zu Ende,** auch wenn alles bezahlt ist. Der Tisch bleibt besetzt (die Gäste sitzen ja noch), die Kachel zeigt 0 € und "2. Gang wartet". Erst nach dem Abruf des letzten wartenden Gangs geht eine ganz bezahlte Bestellung zu Ende. Ein Tipp auf so eine Kachel öffnet die Bestellung (er beendet sie nicht).
- Wird ein Gang abgerufen, während schon Zeilen für ihn in "Neu" liegen, sind diese beim "Bestellen" ganz normal sofort. Nichts wartet.

**Küche**

- Der Zettel einer Runde zeigt zuerst die Zeilen, die sofort gemacht werden. Darunter, je wartendem Gang, eine dicke Überschrift **"2. GANG: WARTEN"** und seine Zeilen.
- Hat eine Runde keine wartende Zeile, ist ihr Zettel wie heute.
- Was "wartet", entscheidet der Stand beim Bestellen: Der Eintrag der Runde im Protokoll merkt sich den abgerufenen Gang von diesem Moment. Wird der Zettel später gedruckt (nach "Küchenbon fehlt" oder als Kopie), steht "WARTEN" genauso da wie beim ersten Mal, auch wenn der Gang inzwischen abgerufen ist. Sonst kämen dieselben Zeilen zweimal als "sofort" in die Küche.
- Die Überschriften stehen in der Sprache der Station.

**Abrufen**

- Wartet etwas, steht in der Bestellung über "Zahlen" die Taste **"2. Gang abrufen"** (mit der Nummer des niedrigsten wartenden Gangs). Gänge werden der Reihe nach abgerufen. Die Taste hängt nicht am Schalter "Gänge" und nicht an der Art der Kassa: Sie steht da, sobald etwas wartet.
- Der Abruf schreibt einen Eintrag ins Protokoll (`course_called`) und merkt an der Bestellung den neuen abgerufenen Gang. Der Eintrag nennt den Gang und je Zeile die Menge (bestellt minus storniert, in diesem Moment). Dann druckt jede Station, die Zeilen in diesem Gang hat, einen Zettel: groß **"ABRUF"**, darunter "2. Gang", der Name der Bestellung, Uhrzeit, Person und diese Zeilen mit dieser Menge. Ganz stornierte Zeilen stehen nicht darauf.
- Der Zettel "ABRUF" hat wie jeder Zettel einen Zustand in `kitchen_slips`. Kommt er nicht, steht "Küchenbon fehlt" da.
- Gehört keine Zeile des Gangs zu einer Station, wird der Abruf nur gespeichert.
- Der Abruf lässt sich nicht zurücknehmen.
- Ist die Bestellung durch eine Kartenzahlung gesperrt, geht der Abruf nicht, wie jede andere Änderung an ihr.
- Während "Neu" Zeilen hat, bleibt "Bestellen" die große Taste. "Abrufen" steht dann darüber und geht trotzdem.

**Zeigen**

- Die Kachel in der Übersicht "Tische" hat heute vier Zeichen (Kartenzahlung offen, Küchenbon fehlt, Nicht bestellt, Zwischenrechnung). Dazu kommt ein fünftes: **"2. Gang wartet"**. Es steht nach "Küchenbon fehlt". Auf 1024 x 600 passen weiter alle zwölf Tische ohne Rollen ins Bild.
- In "Bestellt" steht bei einer wartenden Zeile "wartet" und ihr Gang. Nach dem Abruf steht bei den Zeilen nur noch der Gang.
- Im Reiter "Bestellungen" (unter "Bons") steht im Protokoll "2. Gang abgerufen" mit Zeit und Person.
- Storno, getrennt zahlen, Zwischenrechnung und Tischwechsel gehen mit wartenden Zeilen wie mit allen anderen. Wer einen Tisch mit wartendem Gang ganz kassiert, kassiert auch das Wartende; die Kachel bleibt, bis abgerufen ist. Der Tagesabschluss zählt so eine Bestellung als offen mit 0 €, und "Zurück auf Imbiss" wartet auf den Abruf, wie auf jede offene Bestellung. Der Storno-Zettel einer wartenden Zeile geht an ihre Station, denn sie steht dort schon auf Papier.

### 5.3 Ausverkauft

- **Sperren:** Ein langer Tipp auf einen Artikel in der Kassa öffnet ein kleines Blatt mit dem Namen des Artikels und der großen Taste **"Heute ausverkauft"**. Das darf jede angemeldete Person.
- **Zeigen:** Der Artikel steht danach grau in der Kassa, mit "Ausverkauft" statt des Preises. Ein Tipp boniert nichts. Ein langer Tipp öffnet das Blatt mit der Taste **"Wieder da"**.
- **Von selbst zurück:** Der Tagesabschluss hebt alle Sperren auf. Vor dem Abschließen steht der Satz dazu: "2 Artikel sind heute ausverkauft und morgen wieder da." (nur wenn es welche gibt).
- **Unter "Artikel":** Die Zeile eines gesperrten Artikels zeigt "Ausverkauft". Im Detail steht derselbe Schalter.
- **Beim Storno:** Wählt jemand beim Stornieren einer bestellten Zeile den Grund "Ist aus", steht darunter der Schalter "Für heute sperren", schon eingeschaltet. Mit "Stornieren" ist der Artikel dann gesperrt. Bei einem freien Betrag gibt es den Schalter nicht.
- Was schon boniert oder bestellt ist, bleibt. Die Sperre gilt nur für neue Tipps.
- Ein Favorit, der gesperrt ist, steht auch bei den Favoriten grau da.
- "Im Verkauf" unter "Artikel" bleibt daneben, wie es ist: dauerhaft, geht zum Server. "Ausverkauft" liegt nur am Tablet und geht nicht zum Server.
- Gilt im Imbiss und im Restaurant.

### 5.4 Daten

**Am Tablet (Datenbank 11):**

- Einstellungen, `stations` (eine Liste in der Zeile der Einstellungen, gespeichert wie `kitchenSkipCategories`; höchstens drei Einträge): je weiterer Station ihr Schlüssel (der Name aus der festen Liste, zum Beispiel `bar`; die Küche hat den festen Schlüssel `kitchen` und steht nicht in dieser Liste), ob sie am Bondrucker oder an einem eigenen Drucker druckt, die Angaben des eigenen Druckers (Art, Adresse, Name, Breite) und die Sprache. Die Reihenfolge der Liste ist die Reihenfolge der Stationen. (Nachtrag vom Bauplan: eine Liste statt einer eigenen Tabelle. So liest jede Stelle, die heute die Einstellungen liest, die Stationen im selben Schritt mit.)
- Einstellungen: welche Kategorie zu welcher weiteren Station gehört (`categoryStations`, Kennung der Kategorie zu Schlüssel der Station); der Schalter "Gänge". `kitchenSkipCategories` bleibt und heißt weiter "Kein Zettel". Die Station einer Kategorie ist: ihr Eintrag in `categoryStations`, wenn es diese Station gibt; sonst keine, wenn sie in `kitchenSkipCategories` steht; sonst die Küche.
- `order_lines`: zwei neue Angaben je Zeile, die sich nie ändern: Station (Schlüssel, leer für keine) und Gang (1 bis 9). Bei Zeilen von vor dem Update: `kitchen`, wenn `forKitchen`, sonst leer; Gang 1. `forKitchen` bleibt und heißt: hat eine Station.
- `orders`: bis zu welchem Gang abgerufen ist (Vorgabe 1).
- Der Entwurf ("Neu", `Cart`): je Zeile ihr Gang und am Entwurf der Gang der letzten Trennlinie. Beides steht nur dann im gespeicherten Entwurf, wenn es vom Anfang abweicht; so bleibt der Entwurf ohne Gänge Byte für Byte wie heute.
- `kitchen_slips`: die Station des Zettels (Vorgabe `kitchen`) und die neue Art `course` (Abruf). Je Eintrag im Protokoll und Station gibt es höchstens einen Zettel.
- `order_events`: die neue Art `course_called` mit Gang und Mengen je Zeile. Die Einzelheiten von `round` nennen zusätzlich je Zeile Station und Gang und einmal den abgerufenen Gang in diesem Moment, jede Angabe nur dann, wenn sie von der Vorgabe abweicht (Station: die Küche, wenn `forKitchen`, sonst keine; Gang 1; abgerufen 1). So ist ein Eintrag ohne weitere Station und ohne Gänge Byte für Byte wie in 1.13.0, und Einträge aus 1.13.0 lassen sich weiter nachrechnen. Aus dem Protokoll allein lässt sich weiter der Stand jeder Bestellung nachrechnen, jetzt auch der abgerufene Gang und ob etwas wartet.
- `sold_out_items`: Kennung des Artikels, seit wann, von wem. Der Tagesabschluss leert die Tabelle im selben Schritt, in dem er den Tag schließt.

**Zum Server:**

- Server-Migration `0007`: Die Tabelle `order_events` nimmt die Art `course_called` an; der Code ebenso. Sonst ändert sich am Server nichts. Bons gehen wie in 1.13.0 (`v: 3` und `v: 4`).
- Ausrollen wie immer: zuerst der Server, dann die App. Ein Tablet mit 1.13.0 arbeitet mit dem neuen Server weiter.

### 5.5 Offene Punkte aus Stufe 2

Aus "Bald beheben" (Abschnitt 10 des Entwurfs von Stufe 2) und aus der Nachprüfung:

1. **"Alles Offene stornieren"** ist im Blatt "Stornieren" auch auf dem kleinen Tablet (1024 x 600) ohne Rollen zu sehen.
2. Die Rückfrage dazu nennt die Zeilen unter "Neu", die dabei wegfallen.
3. "Tisch wechseln" ist gesperrt, solange die Zwischenrechnung druckt.
4. "Ja, stornieren" (Storno eines Bons) ist gesperrt, bis der Satz zur Bestellung geladen ist.
5. Im Blatt zur unklaren Kartenzahlung steht immer der Name der Bestellung.
6. Der Hinweis "Küchenbon fehlt" oben in der Übersicht ist niedriger: eine Zeile je Zettel. Bei 1024 x 600 bleiben mit einem Hinweis alle zwölf Tische im Bild.
7. Der Hinweis steht nicht für einen Moment doppelt da, während die offenen Bestellungen laden.
8. Beim Zurück aus der Zahl-Ansicht und aus "Getrennt" flackert die Spalte der Bestellung nicht.
9. Der Bildschirmleser sagt beim Aufteilen jede Zeile mit Menge, Namen und Spalte an.
10. "Nur Chef" ist gesperrt, solange die Einstellungen laden.
11. Ein Abbruch beim Wechsel der Ansicht (`_show`, `_reopen`) endet sauber.
12. **Imbiss mit offener Bestellung:** Wird im Imbiss ein Bon aus einer Bestellung storniert, stehen ihre Zeilen wieder offen. Dann zeigt die Kassa im Imbiss über dem Bon den Hinweis "1 Bestellung ist offen" mit der Taste "Öffnen". Sie führt zur Übersicht mit den offenen Bestellungen (ohne freie Tische, ohne "Neue Bestellung Theke"). In der Bestellung geht alles wie im Restaurant: nachbonieren, stornieren, abrufen, zahlen. Nur eine neue Bestellung lässt sich im Imbiss nicht beginnen. Ohne offene Bestellung ist der Imbiss wie in 1.13.0.
13. Im Restaurant kommt die Frage nach dem Drucker nach einer Ablehnung nicht öfter als im Imbiss.
14. Beim Speichern von "Neu" prüft die Kassa die Sperre durch eine Kartenzahlung.
15. Ein schneller Tipp direkt nach dem Leeren von "Neu" geht nicht verloren.
16. Tippt jemand auf die Kachel einer Bestellung, an der nichts mehr offen ist, sagt die Kassa kurz "Tisch 2 ist erledigt." (fünf Sprachen).
17. Die fehlenden und schwachen Tests aus der Liste werden ergänzt: abgelehnte Karte bei einer Bestellung, Rabatt im Entwurf, Imbiss im Abschluss, dieselbe Runde nach einem Speicherfehler, zweiter Tipp beim Storno, Tippflächen ab 48 dp, "Bestellen" nach einem Tischwechsel, Zustand "storniert", Vergleich aller Tabellen im Absturz-Test, Sprach-Test.

Nicht in dieser Stufe: Die Übersetzungen soll ein Mensch gegenlesen. Das kann Claude nicht ersetzen.

**Diese Punkte ändern Bilder und Tests, die es schon gibt.** Punkt 1 ändert die Bilder des Blatts "Stornieren" (`storno_*`), Punkt 6 die Bilder `tische_kuechenbon_*`, Punkt 17 den alten Test "alle Tippflächen im Feld sind mindestens 48 dp hoch". Dazu kommen wie in jeder Stufe: die erwartete Version der Datenbank in den alten Tests (10 wird 11), die Liste der Schritte am Server (`0007`), die Bilder der Einstellungen mit der Versionsnummer und die Bilder der Karte "Küche" (neue Taste "Weitere Station"). Für alle diese Stellen fragt Claude Niko mit einer Karte, sobald der Bauplan jede Stelle nennt. Ohne sein Ja bleibt die Stelle, wie sie ist.

### 5.6 Version

App 1.14.0 Build 16, Datenbank am Tablet 11, Server-Migration 0007. Die Form des Bons ändert sich nicht.

## 6. Reihenfolge beim Bauen

1. Datenbank 11 mit Migration; Kern ohne Bildschirm: Station und Gang je Zeile, abgerufener Gang, Abruf im Protokoll und im Nachrechnen.
2. Drucker je Station (eine Warteschlange je Drucker), Zettel je Station für Runde, Storno, Tischwechsel, Kopie; Imbiss und "Sofort kassieren" je Station.
3. Einstellungen: weitere Stationen, Kategorien zuordnen, Probe, "Geräte testen".
4. Gänge: Schalter, "Nächster Gang" in "Neu", Zettel mit "WARTEN", Abruf mit Zettel "ABRUF", Zeichen an der Kachel, Protokoll.
5. Ausverkauft: Tabelle, langer Tipp, Blatt, Kachel, "Artikel", Storno-Grund, Tagesabschluss.
6. Die Punkte aus 5.5.
7. Server: Migration 0007, neue Art.
8. Texte in fünf Sprachen, Bilder, Zusammenspiel Tablet und Server, Prüfliste, Version.

## 7. Prüfung

- **Nichts eingestellt, nichts anders:** Mit einer Station, Gänge aus, nichts ausverkauft sind alle Bildschirme und Ausdrucke aus 1.13.0 gleich, im Imbiss und im Restaurant. Die vorhandenen Bilder und Druck-Tests bleiben unverändert grün, außer den Stellen, die 5.5 am Ende nennt.
- **Stationen:** Jede Zeile mit Station steht auf genau einem Zettel ihrer Station (Kopien und das Drucken nach "Küchenbon fehlt" nicht gezählt), keine auf dem Zettel einer anderen. Fällt ein Drucker aus, fehlt nur sein Zettel, und nur der zeigt "Küchenbon fehlt". Zwei Stationen an einem Drucker drucken nacheinander. Eine geänderte Zuordnung ändert keine bestellte Zeile. Absturz zwischen Speichern und Ergebnis: je Station ein Hinweis, nichts druckt von selbst.
- **Gänge:** Eine wartende Zeile steht unter "WARTEN" und nach dem Abruf auf genau einem Zettel "ABRUF". Abruf der Reihe nach. Stornierte Zeilen stehen nicht im Abruf. Nachbonieren in einen abgerufenen Gang wartet nicht. Ein Rundenzettel, der nach dem Abruf nachgedruckt wird, sagt weiter "WARTEN". Eine ganz bezahlte Bestellung mit wartendem Gang bleibt offen und geht nach dem Abruf zu Ende. Mit zufälligen Folgen aus Bestellen, Abrufen, Stornieren und Zahlen gilt immer: Keine Bestellung ist zu Ende, solange etwas wartet, und jede wartende Zeile lässt sich abrufen. Aus dem Protokoll allein ergibt sich der abgerufene Gang. Mit dem Schalter aus gibt es keine Taste und keinen Unterschied.
- **Ausverkauft:** Ein gesperrter Artikel lässt sich nicht bonieren, auch nicht als Favorit. Der Tagesabschluss hebt alle Sperren auf, im selben Schritt. Ein Neustart behält die Sperre.
- **Update:** Eine Datenbank aus 1.13.0 mit offenen Bestellungen, bestellten Zeilen, einem gescheiterten Zettel und einem Entwurf öffnet in 1.14.0 ohne Verlust; alte Zeilen haben die Station Küche oder keine und Gang 1.
- **Server:** `course_called` kommt an, auch doppelt gesendet. Ein Tablet mit 1.13.0 arbeitet mit dem neuen Server weiter.
- **Bedienung:** alle neuen Bildschirme in fünf Sprachen, hell und dunkel, bei großer Schrift und auf 1024 x 600; jede Taste mindestens 48 dp; kein Textfeld.
- **5.5:** je Punkt ein Test, der vorher rot ist.

## 8. Was Claude festgelegt hat (Niko kann widersprechen)

1. Stufe 3 wird geteilt: 3a (Stationen, Gänge, ausverkauft, Version 1.14.0), dann 3b (Räume, Tischplan, Allergene, Version 1.15.0).
2. Sitzplätze kommen erst mit Stufe 4.
3. Höchstens vier Stationen. Die Einstellungen der Küche von heute bleiben und sind die erste Station.
4. Namen der Stationen kommen aus einer festen Liste. Niemand tippt. Der Name ist die Kennung und lässt sich nicht ändern.
5. Eine Kategorie gehört zu genau einer Station oder zu keiner. Kein Artikel hat eine eigene Station.
6. Stationen gibt es auch im Imbiss.
7. Gänge sind nach dem Update aus und gibt es nur im Restaurant. Sie zählen je Bestellung, höchstens bis 9.
8. Die Küche sieht wartende Gänge sofort unter "WARTEN" und bekommt beim Abruf einen Zettel "ABRUF" mit den Zeilen.
9. Gänge werden der Reihe nach abgerufen. Ein Abruf lässt sich nicht zurücknehmen.
10. "Ausverkauft" darf jede angemeldete Person setzen. Es gilt bis zum nächsten Tagesabschluss und liegt nur am Tablet.
11. Der Storno-Grund "Ist aus" sperrt den Artikel für heute, wenn der Schalter an bleibt.
12. Im Imbiss mit einer offenen Bestellung zeigt die Kassa einen Hinweis mit "Öffnen".
13. Steht die Küche auf "Aus", drucken weitere Stationen trotzdem.
14. Eine Bestellung mit wartendem Gang bleibt offen, auch wenn alles bezahlt ist. Der Tisch ist erst nach dem Abruf frei.
15. Am Zettel einer weiteren Station steht ihr Name an der Stelle von "KÜCHE".
16. Eine Station lässt sich nur entfernen, wenn keine Bestellung offen ist.

Der Entwurf wurde am 29.11.2026 von einem zweiten Prüfer gegen den Code gelesen. Seine acht Fragen (Gänge je Bestellung oder je Runde, wartender Gang beim Zahlen, entfernte Station, Küche auf "Aus", Überschrift des Zettels, Schalter "Gänge" ausschalten, "Geräte testen", Übersicht im Imbiss) und sechs Widersprüche zum Code ("Aus" als Hauptschalter, Entwurf ohne Gänge, Zettel aus dem Stand von jetzt, alte Bilder, fünftes Zeichen an der Kachel, ein Zettel je Eintrag) sind in 5.1, 5.2, 5.4 und 5.5 beantwortet.

## 9. Offen

Für Niko, ändert den Bau nicht:

- Welche Namen für Stationen fehlen in der Liste?
- Wie viele Drucker hat ein Lokal, das du im Blick hast, und wie hängen sie am Netz (Kabel, WLAN, Bluetooth)? Mehrere Stationen brauchen in der Praxis Netz-Drucker.
- Soll die Küche wartende Gänge wirklich gleich sehen, oder lieber erst beim Abruf?
- Die Fragen aus Abschnitt 9 des Entwurfs von Stufe 2 sind weiter offen.

## 10. Nachträge aus dem Bau

Stand: Version 1.14.0. Die Abschnitte 1 bis 9 bleiben, wie sie waren. Hier steht, was beim Bauen festgelegt wurde oder anders kam, als der Entwurf sagt. Namen im Code stehen in Klammern.

### Festlegungen und Abweichungen

1. **Taste "Weitere Station":** Sie steht oben rechts in der Überschrift der Karte "Küche" und nicht am Ende. Der Grund steht schon in 5.1 (Nachtrag beim Bau, 29.11.2026). Nach dem Anlegen rollt der Bildschirm zum neuen Block.
2. **Kategorie und Station:** Ein Tipp auf eine Station bei einer Kategorie nimmt die Kategorie auch aus "Kein Zettel" heraus. Sonst wäre sie beides zugleich.
3. **Entwurf nur mit Trennlinie:** Ein Entwurf, in dem nur eine Trennlinie "Nächster Gang" liegt und kein Artikel, gilt als leer. Eine Bestellung ohne Artikel besetzt keinen Tisch.
4. **Wann eine Bestellung zu Ende ist:** wie in 1.13.0, und zusätzlich nie, solange ein Gang wartet (so auch in 5.2).
5. **Zettel einer Station, die nicht mehr druckt** (Station entfernt oder Küche auf "Aus"): "Drucken" endet wie in 1.13.0 bei "Aus" mit "nicht eingerichtet". Beim Entfernen einer Station werden ihre offenen Hinweise "Küchenbon fehlt" ausgeblendet (wie in 5.1 gesagt).
6. **Hinweis "Küchenbon fehlt: Bar":** Gibt es weitere Stationen, nennt der Satz unter dem Hinweis die Station statt "Bitte in der Küche nachsehen". Ohne weitere Station bleibt der Satz wie in 1.13.0.
7. **Alte Aufrufe bleiben:** Die Stellen im Code, an denen Tests aus 1.13.0 hängen, sind unverändert. Die weiteren Stationen drucken über neue Wege. Darum ist ohne weitere Station jeder Ausdruck wie in 1.13.0.
8. **Tipp nach dem Zahlen (Punkt 15 in 5.5):** Eine Bestellung, an der alles bezahlt ist und in der nur noch nicht bestellte Artikel (unter "Neu") liegen, endet weiter mit "Neu leeren", wie in Stufe 2.
9. **Kartenzahlung offen (Punkt 17 in 5.5):** Es gibt keinen neuen Satz im Blatt "Mehr". Bei einer durch eine Kartenzahlung gesperrten Bestellung verlässt die Kassa die Bestellung, das Blatt ist dann nicht erreichbar. Der Test hält fest: gesperrt.
10. **Prüfung in Arabisch:** Der Test verlangt einen Betrag nur auf den Bildschirmen, die einen Betrag zeigen (12 von 22).
11. **Sprachwahl bei großer Schrift:** Die fünf Sprachtasten (Karte "Küche", Block einer Station, Sprache der Kassa) schrieben bei 1024 x 600 und großer Schrift Namen mitten im Wort um ("Deuts/ch"). Jetzt wird der Name kleiner, wenn er nicht passt. Passt er, ist nichts anders.
12. **"Ausverkauft" ist immer erreichbar:** Der lange Tipp auf einen Artikel, der Schalter im Detail unter "Artikel" und der Schalter beim Storno-Grund "Ist aus" sind immer da, auch wenn sonst nichts eingestellt ist (wie in 5.3). Die Regel "nichts eingestellt, nichts anders" gilt für alles andere.
13. **Imbiss mit offener Bestellung (Punkt 12 in 5.5):** Beim getrennten Zahlen im Imbiss bleibt der Bon an der Bestellung, bis sie ganz bezahlt ist. Der Hinweis "1 Bestellung ist offen" steht über dem Bon mit der Taste "Öffnen".
14. **"Tisch wechseln" und Zwischenrechnung (Punkt 3 in 5.5):** Die Taste ist gesperrt, solange die Zwischenrechnung wirklich druckt, auch wenn man die Bestellung inzwischen verlassen und wieder geöffnet hat.
15. **Probe-Datenbank:** Die Datei `app/test/data/fixtures/kassa_v10.sqlite` entsteht mit `cd app && ~/flutter/bin/flutter test tool/make_kassa_v10_fixture.dart`, nicht mit `dart run`, wie der Plan sagte.
16. **Probedatei für den Server:** `shared/fixtures/sync/order_events_courses.json` entsteht mit `cd app && ~/flutter/bin/flutter test test/sync/order_event_course_sync_test.dart --dart-define=WRITE_ORDER_EVENTS_COURSES=true`.
17. **Frage nach der Drucker-Erlaubnis (R26):** Tippt jemand bei der Frage nach dem USB- oder Bluetooth-Drucker "Abbrechen", merkt sich die Kassa das, solange man im Bereich "Kassa" bleibt (Übersicht der Tische, Bestellung, getrennt zahlen, Bezahlen). So fragt das Restaurant nicht öfter als der Imbiss (Punkt 13 in 5.5). Wechselt man oben in der Leiste wieder in den Bereich "Kassa" (von "Bons", "Übersicht", "Artikel", "Abschluss" oder den Einstellungen) oder meldet sich neu an, ist die Ablehnung vergessen, und die Kassa fragt beim nächsten Anlass wieder, wie in 1.13.0.
18. **"Alles Offene stornieren" sperrt nichts (R27):** In dieser Ansicht gibt es den Schalter "Für heute sperren" nicht, auch nicht beim Grund "Ist aus". Gesperrt wird nur beim Stornieren einer einzelnen bestellten Zeile (wie in 5.3).
19. **So ist es gebaut, sag, wenn du es anders willst:**
    - (a) Liegt unter "Neu" noch nichts, ist die erste Trennlinie immer "abgerufener Gang plus eins". Ein Dessert, das dazukommt, während der 2. Gang noch wartet, landet im 2. Gang und wird mit der Hauptspeise abgerufen.
    - (b) Ein Tisch, der vor dem Dessert gezahlt hat, endet nur durch "Abrufen" (die Küche bekommt den Zettel ABRUF) oder durch Storno des Bons. Gehen die Gäste ohne Dessert, gibt es keinen stillen Weg.
20. **Reihenfolge beim Ausrollen ist Pflicht:** zuerst der Server (mit Schritt 0007), dann das Tablet. Ein Abruf, den ein alter Server ablehnt, wird nicht noch einmal gesendet.

### Offen (bald beheben)

Stand nach der Schlussprüfung.

- Die Suche nach Druckern startet schon, wenn man die Einstellungen nur öffnet.
- In der Rückfrage "Station entfernen" ist "Entfernen" die gefüllte Haupttaste.
- Der Grund im Hinweis über dem Bon kann bei mehreren fehlenden Zetteln zur falschen Station gehören.
- "Küchenbon noch einmal" nimmt an einer Stelle die allgemeine Einstellung der Küche statt der der Bestellung.
- Ein hastiger Doppeltipp auf "Nächster Gang" kann das x der neuen Trennlinie treffen.
- Die gewählte Sprachtaste zeigt bei 1024 x 600 und großer Schrift den Namen recht klein.
- Die Prüfung der Bildschirme in fünf Sprachen steht in zwei fast gleichen Dateien (alt für Stufe 2, neu für Stufe 3a). In Stufe 3b wird daraus eine.
- Auf der Kachel eines Artikels kann die Stückzahl abgeschnitten sein ("3 Stü…"), schon seit 1.13.0.
- Das Blatt für Kundendaten (Rechnung an Firma) hat denselben seltenen Fehler beim Schließen wie das Blatt "Ausverkauft" vor der Behebung.
- Zwei Tests fehlen: Neustart im Imbiss mit offener Bestellung; hängender Drucker einer Station.
