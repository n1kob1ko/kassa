# Kassa Stufe 2: Offene Bestellungen an einer Kassa

Stand: 29.11.2026. Entwurf von Claude. Niko am 29.11.2026 im Projekt-Chat: "geh alles durch" (die restlichen Stufen der Roadmap der Reihe nach bauen). Gebaut wird nach diesem Entwurf, außer Niko widerspricht.

Gehört zur Roadmap "Kassa: Nächste Schritte für Restaurant und Handel" (https://claude.ai/artifact/7AYwSKehrHpS2wMFGKv1NG) und folgt auf Stufe 1b (`2026-11-27-stufe-1b-gutschein-beleg-rechnung-pfand-design.md`, Version 1.12.0). Niko am 26.11.2026: "mach einfach alles aber es sollte getrennt bleiben also man soll sich die art von kassa dann auswählen können".

## 1. Worum es geht

Heute kennt die Kassa genau einen offenen Bon. Wer boniert, kassiert sofort. Das passt für den Imbiss. In einem Lokal mit Tischen bestellt ein Gast, isst, bestellt nach und zahlt am Ende, oft getrennt. Dafür braucht die Kassa die **Bestellung** als eigenes Ding neben dem Bon:

- Eine Bestellung gehört zu einem Tisch oder zur Theke und bleibt offen, bis sie bezahlt ist.
- Die Küche bekommt jedes Mal nur, was neu dazukam.
- Beim Zahlen wird aus der Bestellung ein Bon oder mehrere (getrennt zahlen). Erst der Bon ist ein Umsatz und wird signiert.

Dazu kommt die Auswahl aus Nikos Satz oben: Jede Kassa hat eine **Art**. "Imbiss" ist die Kassa von heute. "Restaurant" zeigt zusätzlich die Bestellungen. "Handel" kommt mit Stufe 6.

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele**

1. In den Einstellungen die Art der Kassa wählen: Imbiss oder Restaurant. Nach dem Update steht jede Kassa auf Imbiss.
2. Im Restaurant: eine Übersicht "Tische" mit einer Kachel je Tisch und je Bestellung an der Theke. Ein Tipp öffnet die Bestellung.
3. Bonieren auf eine Bestellung, "Bestellen" schickt die neuen Zeilen an die Küche und speichert sie. Später nachbonieren geht genauso.
4. Eine bestellte Zeile vor der Rechnung stornieren, mit Grund. Die Küche bekommt einen Storno-Zettel.
5. Zahlen: alles auf einmal oder getrennt (Zeilen auf mehrere Bons verteilen). Jeder Bon wird bezahlt wie heute, mit allem aus Stufe 1 (Teil bar und Karte, Trinkgeld, Rabatt, Gutschein einlösen, digitaler Beleg, Rechnung an Firma).
6. Zwischenrechnung drucken, Tisch wechseln.
7. Jede Bestellung führt ein Protokoll, das sich nicht ändern lässt: wer wann was boniert, storniert, verschoben und kassiert hat.
8. Der Tagesabschluss zeigt offene Bestellungen und was vor der Rechnung storniert wurde.
9. Weiter "sofort kassieren" können (Gast an der Tür, Gutschein verkaufen), ohne einen Tisch zu öffnen.

**Nicht-Ziele (kommen später oder gar nicht)**

- Tischplan als Bild, Räume, Sitzplätze, Gänge mit Abruf, mehrere Küchendrucker, ausverkauft, Allergene: Stufe 3.
- Handgeräte, zweite Kassa mit denselben Tischen, Rechte je Kellner, Kellner-Abrechnung: Stufe 4. In Stufe 2 darf jede angemeldete Person jeden Tisch öffnen.
- Küchenmonitor: Stufe 5.
- Bestellungen zusammenlegen, einzelne Zeilen auf einen anderen Tisch buchen.
- Rechnung durch die Zahl der Gäste teilen (jeder zahlt ein Viertel). Zwei Zahlungsarten auf einem Bon gehen wie bisher mit "Teil bar, Rest Karte".
- Anschreiben (heute essen, nächste Woche zahlen), Reservierungen, Anzahlung.
- Bestellungen in der Verwaltung im Browser ansehen. Der Server bewahrt das Protokoll auf, zeigt es aber noch nicht.

**Anti-Ziele (so wäre es gescheitert, auch wenn es läuft)**

- Der Imbiss merkt etwas. Steht die Kassa auf Imbiss, ist kein Tipp, kein Bildschirm und kein Ausdruck anders als in 1.12.0.
- Geld stimmt nicht: Eine bestellte Einheit wird zweimal kassiert oder gar nicht, oder die Summe der Bons einer Bestellung plus Storniertes plus Offenes ist nicht das Bestellte.
- Eine Bestellung geht verloren: nach einem Absturz, einem Neustart, einer abgebrochenen oder unklaren Kartenzahlung.
- Die Küche bekommt etwas doppelt oder gar nicht, ohne dass es jemand merkt.
- Eine Zeile verschwindet ohne Spur. Jedes Storno vor der Rechnung hat Person, Zeit und Grund.
- Jemand muss beim Bestellen oder Kassieren Text tippen.

## 3. Rahmenbedingungen

- **Bestand im Code (1.12.0, Datenbank am Tablet 9):** Der offene Bon ist ein `Cart`, der als ein Entwurf in den Einstellungen liegt (`settings.receiptDraft`, `features/kassa/cart_controller.dart`). Bezahlen heißt: `ReceiptRepository.finalizeCashSale/…CardSale/…VoucherSale/…Payout` schreibt aus dem `Cart` einen Bon, signiert ihn und löscht den Entwurf, alles in einem Schritt. Eine laufende oder unklare Kartenzahlung merkt sich ihren `Cart` (`pending_card_payments.cart_json`). Der Küchenbon entsteht nach dem Bezahlen aus dem gespeicherten Bon (`domain/kitchen_ticket.dart`, `kitchen_service.dart`); scheitert er, bleibt ein Hinweis mit "Drucken" stehen (`late_kitchen.dart`). Es gibt einen Küchendrucker und zwei Rollen (Mitarbeiter, Chef). Einstellungen gelten je Kassa.
- **Abgleich:** Der Bon geht als `v: 3` zum Server; der Server versteht `v: 1` bis `v: 3`. Alles, was das Tablet schickt, läuft über die Liste zum Senden (`outbox`). Der Server wird vor der App ausgerollt.
- **Regeln aus allen Teilen bisher:** Jede Änderung an der Datenbank am Tablet braucht eine Migration mit Test. Jeder neue Text an der Kassa braucht fünf Sprachen; Kundenbon, Berichte und Einrichtung bleiben Deutsch; der Küchenbon steht in der Küchensprache. Keine Texteingabe im Kassenablauf. Alte Tests und Bilder werden nur mit Nikos Ja geändert.
- **Recht (gelesen am 26.11. und 29.11.2026; Claude ist kein Steuerberater):**
  - Signiert wird der Barumsatz beim Zahlen. Ein Beleg vor der Zahlung ist "im Regelfall nicht vorgesehen" (WKO, FAQ Technik). Der Erlass des BMF zur Einzelaufzeichnungs-, Registrierkassen- und Belegerteilungspflicht (Fassung vom 29.9.2026, Abschnitt 2.4.11) spricht vom "Beleg über die empfangene Barzahlung".
  - Derselbe Erlass, Abschnitt 2.4.1.2: Ein Geschäftsvorfall beginnt "mit der Ersterfassung der Auftragsposition (zB Bestellungseingabe im Kassensystem …)". Abschnitt 2.1 verlangt die "Protokollierung der Datenerfassung und nachträglicher Änderungen". Daraus folgt für diesen Entwurf: Jede Bestellzeile und jede Änderung daran wird festgehalten und lässt sich nicht löschen.
  - Zur Zwischenrechnung und zum Storno einer Bestellzeile vor der Rechnung steht in keiner gelesenen Quelle etwas Eigenes. Beides ist eine Frage an die Steuerberatung (Abschnitt 9).

## 4. Wege, die zur Wahl standen

**Was eine Bestellung ist**

| Weg | Was dafür spricht | Was dagegen spricht |
| --- | --- | --- |
| A. "Parken": mehrere gespeicherte Bons statt einem | Sehr kleiner Bau | Die Küche bekäme beim Nachbonieren alles noch einmal. Kein getrenntes Zahlen, kein Protokoll, kein Storno mit Grund. Stufe 3 bis 5 müssten es neu bauen |
| **B. Bestellung als eigenes Ding mit Runden und Protokoll; beim Zahlen werden gewählte Zeilen zu einem normalen Bon** | Der Bon und das Bezahlen bleiben, wie sie sind, mit allem aus Stufe 1. Küche, getrennt zahlen und Protokoll ergeben sich daraus. Stufe 3 bis 5 bauen darauf auf | Großer Bau: neue Tabellen, neue Bildschirme |
| C. Der Bon entsteht schon beim Bestellen und wird später bezahlt | Ein Ding statt zwei | Signiert würde vor der Zahlung. Getrennt zahlen und Nachbonieren hießen: signierte Bons ändern. Das geht nicht |

Gewählt: **B.**

**Wie man einen Tisch findet**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| **A. Kacheln mit Nummern ("Tisch 1" bis "Tisch 12") und Bestellungen an der Theke** | Kein Einrichten außer der Zahl der Tische. Große Tasten. Reicht für Café, Bar, kleines Gasthaus | Zeigt nicht, wo der Tisch steht |
| B. Gezeichneter Tischplan | Sieht aus wie das Lokal | Braucht einen Editor. Das ist Stufe 3 und baut auf A auf |
| C. Tischnummer über einen Ziffernblock eingeben | Geht für 200 Tische | Man sieht nicht, was offen ist |

Gewählt: **A.**

**Getrennt zahlen**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| **A. Zeilen (einzelne Stück) auf die Rechnung legen, die gerade zahlt** | Jeder Gast bekommt einen Bon mit dem, was er hatte. Die Steuer je Bon stimmt von selbst | Ein paar Tipps mehr |
| B. Summe durch die Zahl der Gäste teilen | Schnell | Ein Bon bräuchte Bruchteile von Zeilen. Rundung, Steuer je Satz und Rabatt würden schwierig. Später |

Gewählt: **A.**

**Tagesabschluss mit offenen Bestellungen**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| A. Abschluss sperren, bis alles bezahlt oder storniert ist | Sauberer Tag | Eine vergessene Bestellung hält den Abschluss um Mitternacht auf. Wer geht, storniert dann nur, um abschließen zu können |
| **B. Abschluss erlauben, offene Bestellungen deutlich zeigen, sie bleiben offen** | Umsatz zählt am Tag der Zahlung, wie das Gesetz es sieht. Nichts wird nur für den Abschluss storniert | Eine Bestellung kann über Tage offen bleiben. Darum steht sie in jedem Abschluss |

Gewählt: **B.**

**Wo das Protokoll liegt**

| Weg | Dafür | Dagegen |
| --- | --- | --- |
| A. Nur am Tablet | Kein Bau am Server | Ist das Tablet kaputt, ist das Protokoll weg, die Bons am Server aber nicht |
| **B. Am Tablet, und jeder Eintrag geht zusätzlich zum Server (nur Ablage)** | Das Protokoll überlebt das Tablet. Stufe 4 und 5 finden es dort schon vor | Eine neue Tabelle und ein neuer Eintrag beim Senden |
| C. Bestellungen leben am Server, das Tablet zeigt sie nur | Mehrere Geräte von Anfang an | Ohne Internet ginge kein Tisch. Das entscheidet Stufe 4 |

Gewählt: **B.** Bestellungen laufen am Tablet, auch ohne Internet.

## 5. Der Entwurf

### 5.1 Art der Kassa

- Einstellungen, ganz oben, neue Karte "Art der Kassa" mit zwei Werten: **Imbiss** ("Bonieren und sofort kassieren") und **Restaurant** ("Tische und offene Bestellungen"). Nur der Chef kann umstellen. Nach dem Update: Imbiss.
- Die Art gilt je Kassa, wie alle Einstellungen der Kassa.
- Zurück auf Imbiss geht nur, wenn keine Bestellung offen ist. Sonst sagt die Kassa, wie viele offen sind.
- Bei "Restaurant" erscheint darunter die Karte "Tische":
  - "Anzahl Tische": 1 bis 99 über Plus und Minus, Vorgabe 12. Verkleinern geht nur bis zum höchsten Tisch, der gerade besetzt ist.
  - "Bestelltes stornieren": Alle oder Nur Chef. Vorgabe: Alle.

### 5.2 Die Übersicht "Tische"

Im Restaurant ist sie der erste Bildschirm unter "Kassa".

- Oben zwei Tasten: **"Sofort kassieren"** (die Kassa von heute, für den Gast an der Tür und für alles ohne Tisch) und **"Neue Bestellung Theke"**.
- Darunter eine Kachel je Tisch, "Tisch 1" bis "Tisch N", in fester Reihenfolge. Danach eine Kachel je offener Bestellung an der Theke.
- Eine freie Kachel zeigt nur den Namen. Eine besetzte zeigt: offene Summe, seit wann (Uhrzeit), wer sie geöffnet hat. Dazu höchstens diese Zeichen, jedes mit Text, nicht nur mit Farbe:
  - "Nicht bestellt": Es liegen Zeilen darauf, die noch nicht an die Küche gingen.
  - "Küchenbon fehlt": Ein Zettel für die Küche ist nicht gedruckt worden.
  - "Zwischenrechnung": Sie wurde gedruckt.
- Ein Tipp auf eine freie Kachel beginnt eine Bestellung an diesem Tisch. Sie ist erst gespeichert, wenn eine Zeile darauf liegt; wer ohne Zeile zurückgeht, lässt den Tisch frei.
- Bestellungen an der Theke heißen "Theke 1", "Theke 2" und so weiter. Die Nummer beginnt mit jedem Kassentag (dem Tag, den der Abschluss beendet) bei 1 und wird am selben Kassentag nicht noch einmal vergeben. Sie überspringt jede Nummer, die eine noch offene Bestellung an der Theke trägt (auch eine von gestern). So gibt es nie zwei offene Bestellungen mit demselben Namen. Niemand tippt einen Namen.
- Die Übersicht liest alles aus der Datenbank. Nach einem Neustart steht sie da wie vorher.

### 5.3 Die Bestellung am Bildschirm

Ein Tipp auf eine Kachel öffnet die Kassa, wie man sie kennt: links Kategorien und Artikel, rechts die Spalte, die sonst der Bon ist.

- Im Kopf der Spalte stehen der Name ("Tisch 5") und eine Taste **"Tische"** zurück zur Übersicht.
- Die Spalte hat zwei Teile:
  - **"Bestellt":** alles, was schon an die Küche ging, nach Runden mit Uhrzeit. Diese Zeilen lassen sich nicht mehr in der Menge ändern oder wegwischen. Ein Tipp öffnet "Stornieren" (5.5).
  - **"Neu":** was gerade boniert wird. Hier geht alles wie am Bon heute: Menge, Optionen, entfernen.
- Unten:
  - Liegt etwas in "Neu": große Taste **"Bestellen"**. Sie speichert die neuen Zeilen als Runde, druckt den Küchenbon (5.4) und geht zurück zur Übersicht.
  - Liegt nichts in "Neu" und ist etwas offen: große Taste **"Zahlen"** (5.6).
  - Daneben **"Mehr"** mit: "Zwischenrechnung" (5.7), "Tisch wechseln" (5.8).
- Wer mit Zeilen in "Neu" auf "Tische" tippt, verliert nichts: Sie bleiben als "Nicht bestellt" an der Bestellung und stehen beim nächsten Öffnen wieder da. Die Küche hat sie noch nicht.
- Auf eine Bestellung kommen Artikel (mit Optionen und Pfand) und, wenn der Schalter es erlaubt, ein freier Betrag. "Pfand zurück" und "Gutschein verkaufen" gibt es nur unter "Sofort kassieren".
- Der Preis einer Zeile steht fest, sobald sie bestellt ist. Ändert jemand danach den Preis in der Speisekarte, zahlt der Gast, was bei der Bestellung galt.
- Rabatt gibt es erst beim Zahlen (5.6), nicht auf der Bestellung.
- Abmelden und Anmelden lässt alle Bestellungen stehen. Jede Runde merkt sich, wer sie boniert hat.

### 5.4 Küche

- "Bestellen" druckt einen Küchenbon nur mit den neuen Zeilen dieser Runde. Oben steht groß der Name der Bestellung ("Tisch 5"), darunter Uhrzeit und wer boniert hat. Eine Bon-Nummer hat er nicht, denn es gibt noch keinen Bon. Regeln für Sprache, Kategorien ohne Küche und Aufbau sind die des Küchenbons von heute.
- Hat eine Runde nichts für die Küche (nur Getränke aus einer Kategorie ohne Küche), wird sie gespeichert und nichts gedruckt.
- Ist der Küchenbon ausgeschaltet, speichert "Bestellen" nur.
- **Jeder Zettel für die Küche hat einen gespeicherten Zustand** (wartet, gedruckt, gescheitert, ausgeblendet). Das gilt für Runde, Storno und Tischwechsel. "Bestellen" speichert Runde und Zettel ("wartet") in einem Schritt, druckt dann und hält das Ergebnis fest.
- Scheitert der Druck, ist die Runde trotzdem gespeichert. Die Kachel zeigt "Küchenbon fehlt", und in der Bestellung steht ein Hinweis mit "Drucken" und "Ausblenden", wie heute nach einem Verkauf. Er kommt aus der Datenbank und steht auch nach einem Neustart da.
- Stürzt die Kassa zwischen Speichern und Ergebnis ab, weiß sie nicht, ob der Zettel kam. Sie druckt dann nie von selbst noch einmal, sondern zeigt "Küchenbon fehlt". Die Person sieht in der Küche nach und druckt oder blendet aus. Lieber eine Frage als ein doppeltes Essen.
- Jede Runde lässt sich noch einmal drucken (ein Tipp auf die Uhrzeit der Runde, "Küchenbon noch einmal"). Der Zettel trägt dann "KOPIE".
- Beim Zahlen einer Bestellung druckt die Küche nichts mehr. "Sofort kassieren" druckt wie heute nach dem Bezahlen.

### 5.5 Bestelltes stornieren

- Ein Tipp auf eine Zeile in "Bestellt" öffnet ein Blatt: Menge (1 bis zur offenen Menge, über Plus und Minus) und **Grund** als große Tasten: "Falsch boniert", "Gast will es nicht mehr", "Ist aus", "Reklamation". Dann "Stornieren".
- Wer es darf, sagt der Schalter "Bestelltes stornieren". Bei "Nur Chef" sieht eine andere Person das Blatt nicht, sondern den Hinweis, dass nur der Chef storniert.
- Die Zeile bleibt sichtbar, durchgestrichen, mit Grund. Sie zählt nicht mehr zur Summe.
- War die Zeile für die Küche, druckt die Küche einen Zettel "STORNO" mit Tisch, Zeile und Menge.
- Ist danach nichts mehr offen und nichts in "Neu", ist die Bestellung zu Ende und der Tisch frei.
- Ein Storno lässt sich nicht zurücknehmen. Wer sich vertan hat, boniert neu.
- Eine ganze Bestellung, die niemand zahlt (Gast ist gegangen), wird Zeile für Zeile storniert. Dafür gibt es im Blatt die Taste "Alles Offene stornieren" mit dem zusätzlichen Grund "Nicht bezahlt".

### 5.6 Zahlen

"Zahlen" fragt zuerst: **"Alles"** oder **"Getrennt"**.

- **Alles:** Alle offenen Zeilen kommen auf einen Bon.
- **Getrennt:** Ein Bildschirm mit zwei Spalten. Links "Am Tisch" (was offen ist), rechts "Diese Rechnung". Ein Tipp auf eine Zeile links legt ein Stück davon nach rechts, ein Tipp rechts legt es zurück. Eine Zeile mit 3 Bier lässt sich so auf drei Rechnungen verteilen. "Alles" legt den Rest nach rechts. Unter jeder Spalte steht ihre Summe. "Weiter" geht zum Bezahlen dieser Rechnung.

Danach kommt die **Zahl-Ansicht**. Sie ist der Bon von heute, mit diesen Unterschieden:

- Die Zeilen kommen aus der Bestellung und sind fest: keine Menge ändern, nichts entfernen, keine neuen Artikel. Im Kopf steht "Tisch 5".
- Alles Übrige geht wie heute und nach denselben Schaltern: Rabatt auf eine Zeile oder den Bon, Gutschein einlösen, Bar, Karte, Teil bar und Rest Karte, Trinkgeld bei Karte, danach QR-Code und "Rechnung an Firma".
- "Zurück" bricht ab. An der Bestellung ändert sich nichts; ein gewählter Rabatt oder Gutschein ist wieder weg.
- Mit dem Bezahlen entsteht ein ganz normaler Bon. Im selben Schritt werden die bezahlten Stücke an der Bestellung als bezahlt vermerkt, mit der Nummer des Bons. Ein Absturz dazwischen kann nicht "Bon ja, Bestellung noch offen" hinterlassen.
- Am Bon steht unter der Bon-Nummer der Name der Bestellung ("Tisch 5"). In "Bons" steht er in der Liste und im Detail.
- Nach "Verkauf fertig": Ist noch etwas offen, heißt die Taste **"Nächste Rechnung"** und führt zurück zu "Getrennt". Ist alles bezahlt, heißt sie "Fertig", die Bestellung ist zu Ende und der Tisch frei.
- **Kartenzahlung unterwegs oder unklar:** Wie heute liegt die Frage zu einer unklaren Kartenzahlung über der ganzen Kassa, bis jemand sie beantwortet; daran ändert sich nichts. Die Zahlung merkt sich ihre Bestellung und ihre Stück, und die Bestellung ist so lange in der Datenbank gesperrt (kein Nachbonieren, kein Storno, kein zweites Zahlen), auch über einen Neustart. Wird die Zahlung bestätigt, entsteht der Bon und die Stück sind bezahlt. Wird sie verworfen, ist die Bestellung wieder frei wie vorher.
- **Zeilen aus einer Bestellung sind im Bon eingefroren.** Der Bon von heute liest Preis, Namen und Optionen aus der Speisekarte von jetzt und wirft Zeilen weg, deren Artikel gelöscht ist (`Cart.rebind`, `Cart.fromJson`). Für Zeilen aus einer Bestellung darf das nicht gelten: Sie tragen ihren Artikel so, wie er bestellt wurde, und folgen der Speisekarte nicht mehr. Das gilt auch für die gemerkte Kartenzahlung. Das ist eine Änderung am Kern des Bons (`domain/cart.dart`), keine Wiederverwendung.
- **Der Entwurf von "Sofort kassieren" bleibt.** Die Wege zum Abschließen von heute löschen am Ende den offenen Bon der Kassa. Beim Zahlen einer Bestellung darf das nicht passieren: Ein halb bonierter Bon unter "Sofort kassieren" bleibt liegen.

**Storno eines Bons, der aus einer Bestellung kam** (in "Bons", wie heute): Der Bon wird storniert wie jeder andere. Seine Zeilen stehen danach wieder offen an der Bestellung. Ist die Bestellung schon zu Ende, wird sie wieder geöffnet: am selben Tisch, wenn der frei ist, sonst als Bestellung an der Theke. Die Rückfrage vor dem Storno sagt das dazu. Die Küche bekommt bei diesem Storno keinen Zettel "STORNO" (anders als bei einem Bon aus "Sofort kassieren"), denn das Essen bleibt bestellt. Eine wieder geöffnete Bestellung an der Theke behält ihren Namen; ist der inzwischen an eine andere offene Bestellung vergeben, bekommt sie die nächste freie Nummer. So lässt sich eine falsche Zahlungsart richten, ohne dass die Küche noch einmal etwas bekommt. Wer die Zeilen wirklich nicht mehr will, storniert sie danach mit Grund (5.5).

### 5.7 Zwischenrechnung

- "Mehr", dann "Zwischenrechnung" druckt am Bondrucker einen Zettel mit dem Namen der Bestellung, allen offenen Zeilen und der Summe.
- Oben und unten steht groß: **"Zwischenrechnung. Keine Rechnung."** Der Zettel hat keine Bon-Nummer, keinen QR-Code und keine Signatur.
- Er steht im Protokoll (wer, wann, welche Summe). Die Kachel zeigt "Zwischenrechnung", bis sich die Bestellung ändert.
- Ohne Bondrucker gibt es die Taste nicht.

### 5.8 Tisch wechseln

- "Mehr", dann "Tisch wechseln" zeigt die freien Tische als Kacheln. Ein Tipp verschiebt die ganze Bestellung dorthin. Eine Bestellung an der Theke kann so an einen Tisch kommen.
- Ist der Küchenbon an und hat die Bestellung etwas für die Küche bekommen, druckt die Küche einen kleinen Zettel: "Tisch 5 ist jetzt Tisch 8".
- Auf einen besetzten Tisch geht es nicht (kein Zusammenlegen).

### 5.9 Tagesabschluss, Berichte, Bons

- **Abschluss (Bildschirm und Ausdruck),** nur wenn nicht 0:
  - "Offene Bestellungen": Anzahl und Summe, zum Zeitpunkt des Abschlusses. Vor dem Abschließen steht dazu der Satz: "3 Bestellungen bleiben offen und stehen morgen wieder da."
  - "Vor der Rechnung storniert": Anzahl der Stück und Summe, aus dem Protokoll des Kassentags.
- Jeder Eintrag im Protokoll gehört zu einem Kassentag. Das erste "Bestellen" am Morgen öffnet den Tag, genau wie heute der erste Verkauf (mit der Frage nach dem Wechselgeld an derselben Stelle wie heute). Ein Storno nach dem Abschluss zählt zum neuen Tag.
- Abschließen bleibt erlaubt, wenn Bestellungen offen sind. Sie zählen in keiner Summe des Tages. Ihr Umsatz zählt an dem Tag, an dem sie bezahlt werden.
- **Monatsabrechnung:** die Zeile "Vor der Rechnung storniert" für den Zeitraum, nur wenn nicht 0.
- **Bons:** Ein Bon aus einer Bestellung zeigt ihren Namen. Neu daneben der Reiter **"Bestellungen"**: die Bestellungen des offenen Tages und alle noch offenen, jede mit ihrem Protokoll (Runden, Stornos mit Grund, Zwischenrechnung, Tischwechsel, Bons). Nur lesen.
- Die Übersicht am Tablet und alle Summen der Bons rechnen wie in 1.12.0. Eine Bestellung ist kein Umsatz.

### 5.10 Daten

**Am Tablet (Datenbank 10):**

- `orders`: Kennung, Art (Tisch oder Theke), Tischnummer, Name zum Anzeigen ("Tisch 5"), geöffnet wann und von wem, Zustand (offen, zu Ende), zu Ende wann, die noch nicht bestellten Zeilen als Entwurf, Sperre durch eine Kartenzahlung.
- `order_lines`: je bestellter Zeile der Artikel so, wie er bestellt wurde (Kennung, Name, Preis, Steuersatz, Pfand, Optionen mit Aufpreis, Kategorie für die Küche), die Runde, und drei Mengen: bestellt, storniert, bezahlt. Offen ist bestellt minus storniert minus bezahlt und nie unter 0.
- `order_events`: das Protokoll. Je Eintrag: Bestellung, laufende Nummer, Zeit, Kassentag, Person, Art (`opened`, `round`, `line_cancelled`, `interim_printed`, `moved`, `paid`, `reopened`, `closed`) und die Einzelheiten. Einträge lassen sich nicht ändern und nicht löschen (Schutz in der Datenbank, wie bei Bons und Gutscheinen).
- `order_payments`: welcher Bon welche Stück welcher Zeile bezahlt hat. Daraus weiß ein Storno, was wieder offen wird.
- `kitchen_slips`: je Zettel für die Küche (Runde, Storno, Tischwechsel) die Bestellung, worauf er sich bezieht und sein Zustand (wartet, gedruckt, gescheitert, ausgeblendet). Daraus kommen "Küchenbon fehlt" und der Hinweis.
- Bon: zwei neue Angaben, Kennung und Name der Bestellung (leer bei "Sofort kassieren" und im Imbiss).
- Einstellungen: Art der Kassa, Anzahl Tische, wer Bestelltes storniert.
- Tag: beim Abschließen die Zahl und Summe der offenen Bestellungen (damit der Ausdruck später gleich bleibt).
- Die laufende oder unklare Kartenzahlung merkt sich zusätzlich, zu welcher Bestellung und zu welchen Stück sie gehört.

Regeln, die die Datenbank und das Programm halten: Eine Zeile kann nicht öfter bezahlt oder storniert werden, als sie offen ist. Bon schreiben, Stück als bezahlt vermerken, Protokoll schreiben und Bestellung beenden geschehen in einem Schritt. Ein Tisch hat höchstens eine offene Bestellung.

**Zum Server:**

- Bon in der Form `v: 4`: wie `v: 3`, dazu Kennung und Name der Bestellung. Der Server versteht `v: 1` bis `v: 4`. Die Verwaltung im Browser zeigt den Namen im Detail eines Bons und in der Liste.
- Jeder Eintrag des Protokolls geht über die Liste zum Senden an den Server (neue Art `order_event`). Der Server legt ihn in `order_events` ab, je Betrieb getrennt, unveränderlich. Kommt derselbe Eintrag noch einmal, ist das kein Fehler. Der Server prüft nur die Form, rechnet nichts nach und zeigt nichts davon.
- Der Tag und die Abrechnungen gehen zum Server wie in 1.12.0. Die zwei neuen Zeilen des Abschlusses gibt es nur am Tablet.
- Server-Migration `0006`. Ausrollen wie immer: zuerst der Server, dann die App.

**Nachtrag beim Bau (enger als oben):**

- Nur ein Bon aus einer Bestellung geht als `v: 4`. Jeder andere Bon (Imbiss, "Sofort kassieren", jeder Bon von vor dem Update) geht weiter als `v: 3`, Byte für Byte wie in 1.12.0. So ändert sich im Imbiss auch im Abgleich nichts. Der Server versteht `v: 1` bis `v: 4`.
- Das Protokoll kennt eine Art mehr als oben aufgezählt: `payment_voided`. Sie steht da, wenn ein Bon aus der Bestellung storniert wird; die Einzelheiten nennen den Bon, den Storno-Bon und welche Stück welcher Zeile dadurch wieder offen sind. Ein Storno eines Bons schreibt also `payment_voided`, und wenn die Bestellung schon zu Ende war, gleich danach `reopened` mit dem Platz, an dem sie wieder offen ist.
- Ein Storno mit "Alles Offene stornieren" schreibt je Zeile einen Eintrag `line_cancelled` wie ein einzelner Storno, dazu in den Einzelheiten `"all": true`. Daran erkennt die Küche genau, welche Einträge auf einen gemeinsamen Zettel "STORNO" gehören. Der Server nimmt den Schlüssel an.

### 5.11 Version

App 1.13.0 Build 15, Datenbank am Tablet 10, Server-Migration 0006, Bon `v: 4`.

## 6. Reihenfolge beim Bauen

1. Kern ohne Bildschirm: Bestellung, Zeilen, Protokoll, Regeln (Mengen, Runden, Storno, Verschieben, Zahlen, Wieder-Öffnen), Datenbank 10 mit Migration.
2. Bon mit Bestellung: Zahlen aus einer Bestellung in einem Schritt, unklare Kartenzahlung, Storno eines Bons öffnet wieder.
3. Küche: Zettel je Runde, Storno, Kopie, Tischwechsel, Hinweis bei Fehldruck.
4. Einstellungen: Art der Kassa, Tische, wer storniert.
5. Bildschirme: Übersicht "Tische", Bestellung, Stornieren, Zahlen (alles, getrennt), Zahl-Ansicht, "Verkauf fertig" mit "Nächste Rechnung".
6. Zwischenrechnung, Tisch wechseln.
7. Abschluss, Monatsabrechnung, Bons mit Name, Reiter "Bestellungen".
8. Server: Migration 0006, Bon `v: 4`, Ablage des Protokolls; Browser zeigt den Namen.
9. Abgleich am Tablet: `v: 4`, Protokoll senden.
10. Texte in fünf Sprachen, Bilder, Prüfwerkzeug, Zusammenspiel Tablet und Server, Prüfliste, Version.

## 7. Prüfung

- **Imbiss bleibt gleich:** ein Test, der mit "Imbiss" jeden Bildschirm der Kassa und jeden Ausdruck gegen 1.12.0 hält (wie `stufe_1a_off_test` und `stufe_1b_off_test`). Kein altes Bild ändert sich.
- **Geld:** Tests mit zufälligen Bestellungen (Runden, Stornos, getrennt zahlen in beliebiger Reihenfolge, Storno von Bons): Für jede Zeile gilt bestellt = bezahlt + storniert + offen; die Summe aller gültigen Bons einer Bestellung plus Offenes plus Storniertes ist das Bestellte (vor Rabatt); kein Stück steht auf zwei gültigen Bons.
- **Absturz:** an jeder Stelle zwischen "Bon schreiben" und "Bestellung vermerken" abbrechen und neu starten: nie ein Bon ohne Vermerk und nie ein Vermerk ohne Bon. Dasselbe für die unklare Kartenzahlung (bestätigen, verwerfen, Neustart dazwischen).
- **Küche:** Jede Zeile für die Küche steht auf genau einem Zettel (Kopien und das Drucken nach "Küchenbon fehlt" nicht gezählt); Nachbonieren druckt nur Neues; ein Fehldruck und ein Absturz zwischen Speichern und Ergebnis hinterlassen den Hinweis, auch nach einem Neustart; nichts druckt von selbst ein zweites Mal. Das Storno eines Bons aus einer Bestellung druckt in der Küche nichts.
- **Eingefrorene Zeilen:** Preis ändern, Artikel löschen oder Option löschen zwischen Bestellen und Zahlen ändert keine Zeile der Bestellung, nicht in der Zahl-Ansicht und nicht in einer gemerkten Kartenzahlung. Zahlen einer Bestellung lässt einen offenen Bon unter "Sofort kassieren" unberührt.
- **Protokoll:** lässt sich nicht ändern oder löschen; aus dem Protokoll allein lässt sich der Stand jeder Bestellung nachrechnen.
- **Signatur:** das Prüfwerkzeug des BMF mit einer eigenen Kette: Bestellung mit zwei Runden, getrennt bezahlt auf drei Bons (bar, Karte mit Trinkgeld, Gutschein), ein Bon storniert und neu bezahlt.
- **Zusammenspiel Tablet und Server:** Bon `v: 4` kommt an und zeigt den Namen; das Protokoll kommt an, auch doppelt gesendet; ein Tablet mit 1.12.0 arbeitet mit dem neuen Server weiter.
- **Bedienung:** alle neuen Bildschirme in fünf Sprachen, hell und dunkel, bei großer Schrift und auf 1024 x 600; jede Taste mindestens 48 dp; kein Textfeld.
- **Update:** eine Datenbank aus 1.12.0 mit Bons, einem offenen Bon-Entwurf und einer unklaren Kartenzahlung öffnet in 1.13.0 ohne Verlust, die Kassa steht auf Imbiss.

## 8. Was Claude festgelegt hat (Niko kann widersprechen)

1. Die Art der Kassa gilt je Kassa und steht nach dem Update auf Imbiss. "Handel" erscheint erst mit Stufe 6.
2. Tische sind nummerierte Kacheln, Vorgabe 12. Bestellungen ohne Tisch heißen "Theke 1", "Theke 2". Niemand tippt einen Namen.
3. Jede Person darf jeden Tisch öffnen, bonieren und kassieren. Rechte je Kellner kommen mit Stufe 4.
4. Der Preis steht fest, sobald bestellt ist.
5. Rabatt gibt es beim Zahlen, nicht auf der Bestellung.
6. "Pfand zurück" und "Gutschein verkaufen" gehen nur über "Sofort kassieren".
7. Stornieren vor der Rechnung braucht einen Grund aus einer festen Liste und lässt sich nicht zurücknehmen. Vorgabe: Alle dürfen es.
8. Getrennt zahlen verteilt Stück auf Bons. Teilen durch die Zahl der Gäste kommt später.
9. Ein Storno eines Bons öffnet seine Zeilen wieder an der Bestellung.
10. Der Abschluss geht auch mit offenen Bestellungen. Sie stehen im Abschluss und bleiben offen.
11. Die Zwischenrechnung ist ein Zettel ohne Signatur mit dem Satz "Keine Rechnung".
12. Das Protokoll geht zur Ablage an den Server. Die Verwaltung im Browser zeigt in dieser Stufe nur den Namen der Bestellung am Bon.
13. Tisch wechseln geht nur auf einen freien Tisch.
14. Alles kommt in einer Version (1.13.0).
15. Nach einem Absturz druckt die Küche nie von selbst noch einmal. Die Kassa zeigt "Küchenbon fehlt" und fragt.
16. Ein Storno eines Bons aus einer Bestellung druckt in der Küche keinen Storno-Zettel.
17. Das erste "Bestellen" öffnet den Kassentag wie heute der erste Verkauf.
18. Die Frage zu einer unklaren Kartenzahlung liegt wie heute über der ganzen Kassa.

Der Entwurf wurde am 29.11.2026 von einem zweiten Prüfer gegen den Code gelesen. Seine fünf Fragen (Zustand der Küchenzettel nach einem Absturz, Storno-Zettel beim Storno eines Bons, Kassentag der Einträge, Nummern an der Theke über den Abschluss, unklare Kartenzahlung) und drei Widersprüche zum Code (Zeilen folgen der Speisekarte, Abschließen löscht den offenen Bon, der Hinweis zur Küche hängt an einem Bon) sind in 5.2, 5.4, 5.6, 5.9 und 5.10 beantwortet.

## 9. Offen

Für Niko, ändert den Bau nicht:

- Hat YICHI Tische, an denen serviert wird? Dann ist YICHI der erste Test.
- Reichen Nummern für Tische, oder braucht ein Betrieb Namen ("Terrasse 3")? Namen kommen mit dem Tischplan in Stufe 3.
- Welche Gründe für ein Storno fehlen in der Liste?

Für die Steuerberatung, ändert höchstens eine Stelle im Code:

- Zwischenrechnung ohne Signatur mit dem Satz "Keine Rechnung": in Ordnung?
- Reicht das Protokoll der Bestellungen (jede Zeile, jedes Storno mit Person, Zeit und Grund, unveränderlich, am Tablet und am Server) als "Protokollierung der Datenerfassung und nachträglicher Änderungen"?
- Eine Bestellung, die über den Tagesabschluss offen bleibt: in Ordnung, solange sie im Abschluss steht?

## 10. Beim Bau festgelegt und offen

Stand: 29.11.2026, nach dem Bau von Version 1.13.0. Was hier steht, hat die Leitung beim Bauen entschieden, weil der Entwurf es offen ließ oder weil der Code es verlangte. Niko kann jedem Punkt widersprechen.

### Abgleich und Protokoll

- Ein Bon geht nur dann als `v: 4` zum Server, wenn er aus einer Bestellung kommt. Alle anderen Bons bleiben `v: 3`, genau wie in 1.12.0 (Nachtrag in 5.10).
- Das Protokoll hat die Art `payment_voided` für den Storno eines Bons aus einer Bestellung (Nachtrag in 5.10).
- "Alles Offene stornieren" schreibt bei jedem seiner Einträge `"all": true`. Der Zettel "STORNO" für die Küche nimmt nur Einträge, die so zusammengehören; ein einzelner Storno direkt danach kommt nicht mit auf diesen Zettel.
- Eine Sendung an den Server wird nach Größe geteilt: jede Anfrage bleibt unter 1 MB. Das gilt auch im Imbiss; eine sehr große Sendung geht dann als zwei Anfragen.
- Lehnt der Server einen Eintrag des Protokolls ab, wird er wie ein abgelehnter Bon behandelt: er steht bei den abgelehnten, der Abgleich läuft weiter.

### Geld und Bons

- Vor jeder Zahlung aus einer Bestellung prüft die Kassa in derselben Transaktion, ob die Stück noch offen sind ("zahlbar", `requirePayable`). Das geschieht vor der Signatur, damit nie eine Signatur für einen Bon entsteht, den es dann nicht gibt. Bei der Karte geschieht es, bevor das Terminal etwas erfährt. Die Prüfung beim Vermerken der Stück bleibt als zweite Sicherung.
- Hat sich die Bestellung geändert, bevor die Karte startet (zum Beispiel ist ein Stück inzwischen storniert), meldet die Kassa "Diese Bestellung hat sich geändert. Bitte neu wählen." und führt zurück zur Bestellung. Das Terminal hat nichts erfahren, es ist nichts gebucht. Lag schon ein Bar-Teil in der Hand, sagt der Hinweis dazu, dass er zurückgeht. Im Code heißt das `CardSaleProblem.orderChanged`.
- Ist die Bestellung schon von einer anderen Kartenzahlung gesperrt, sagt die Kassa "Die Kartenzahlung konnte nicht gestartet werden." (`CardSaleProblem.notStarted`). Auch dann hat das Terminal nichts erfahren.
- Die Kachel einer gesperrten Bestellung zeigt "Kartenzahlung offen" und öffnet nicht. Sagt die Person bei der unklaren Zahlung "Nein", steht im Blatt: "… bleibt offen und lässt sich neu kassieren."
- "Einnahmen" im Abschluss sind die gültigen Bons ohne verkaufte Gutscheine, wie in 1.12.0. Ein verkaufter Gutschein ist kein Umsatz.
- Für einen Bon aus einer Bestellung gibt es in "Bons" keine Taste "Küchenbon drucken". Die Küche hat beim Bestellen gedruckt; jede Runde lässt sich in der Bestellung mit "Küchenbon noch einmal" als Kopie drucken.
- Am Bon steht der Name der Bestellung fett unter der Bon-Nummer.
- Wohin die Zeilen nach dem Storno eines Bons kommen: an die Bestellung, wenn sie offen ist; ist sie zu Ende, an ihren Tisch, wenn der frei ist, sonst als Bestellung an der Theke mit der nächsten freien Nummer. Eine Theke behält ihre Nummer, solange keine andere offene Bestellung sie trägt. Die Rückfrage sagt das vorher dazu.
- Eine Bestellung nur mit "Neu" (nichts bestellt) zählt im Abschluss als offen mit 0 €, denn sie bleibt offen und steht morgen wieder da. Ihre Kachel zeigt keine Summe, nur Name, seit wann, wer und "Nicht bestellt".
- Ein Storno zählt zu dem Monat, in dem sein Kassentag begann, nicht zum Monat seiner Uhrzeit. Ein Kassentag, der am 31. beginnt und erst im neuen Monat abgeschlossen wird, gibt seine Stornos also dem alten Monat. Bons zählen wie bisher nach ihrer Zeit.
- Eine Nummer an der Theke, die am Kassentag schon im Protokoll stand, wird am selben Kassentag nicht noch einmal vergeben, auch wenn ihre Bestellung schon zu Ende ist.

### Bedienung

- Die Karte "Art der Kassa" steht oben in der rechten Spalte der Einstellungen, vor "Sprache". Das gilt als "ganz oben", denn die Einstellungen haben zwei Spalten und links oben bleibt "Signatur".
- "Mehr" in der Bestellung hat genau zwei Einträge: "Zwischenrechnung" und "Tisch wechseln". Liegt etwas in "Neu", sind beide gesperrt mit "Zuerst bestellen."; ist nichts offen, mit "Nichts offen.". "Alles Offene stornieren" steht im Blatt "Stornieren", nicht unter "Mehr".
- "Zahlen" mit genau einem offenen Stück führt gleich zur Zahl-Ansicht, ohne die Wahl "Alles" oder "Getrennt".
- "Nächste Rechnung" führt immer zu "Getrennt" mit dem Rest, auch wenn nur noch ein Stück offen ist. "Zurück" in der Zahl-Ansicht führt zur Bestellung (die Auswahl ist weg), "Zurück" beim Aufteilen ebenfalls zur Bestellung.
- Rabatt und Gutschein einlösen gibt es nur in der Zahl-Ansicht, nicht auf der Bestellung.
- In "Bestellt" und "Neu" zeigen die Zeilen den Preis ohne Pfand, wie am Bon. Unter der Summe steht "inkl. Pfand …" wie heute.
- Während "Bestellen" speichert und druckt, nimmt die ganze Kassa keinen Tipp an. Danach geht sie zur Übersicht.
- Die Übersicht zeigt auf dem kleinen Tablet (1024 x 600) bei normaler Schrift alle zwölf Tische ohne Rollen.
- Die Zwischenrechnung druckt über den Weg, den der Bondrucker schon hat (fertige Druckdaten über `printRaster`), nicht über eine eigene Methode. Darum wartet die Kassa bei einem hängenden Drucker bis zu 20 Sekunden statt 5. Eine eigene Methode hätte eine Test-Attrappe aus 1.12.0 gebrochen.
- Das Zeichen "Zwischenrechnung" an der Kachel bleibt nach einem Tischwechsel stehen. Der Gast hat den Zettel, und die Summe ist dieselbe. Es geht weg, sobald sich Stück oder Beträge ändern (neue Runde, Storno, Zahlung).
- Am Küchenbon steht der Name der Bestellung neben dem Titel. Passt er dort nicht (schmales Papier, "Tisch 12"), steht er in eigener Zeile direkt darunter, gleich groß, nie abgeschnitten.
- Die Reiter "Bons" und "Bestellungen" in "Bons" gibt es im Restaurant immer. Im Imbiss gibt es sie, solange eine Bestellung offen ist (auch eine von einem früheren Tag) oder am offenen Kassentag eine Bestellung etwas ins Protokoll geschrieben hat. Sonst ist "Bons" wie in 1.12.0.
- In der Liste "Bestellungen" hat jede Bestellung einen von drei Zuständen: "offen", "bezahlt" (zu Ende, mindestens ein Stück bezahlt) oder "storniert" (zu Ende, nichts bezahlt).
- Die Überschrift der neuen Zahlen im Abschluss heißt "Bestellungen", am Ausdruck "BESTELLUNGEN", wie die anderen Teile.
- "Küchenbon fehlt" bei einer Bestellung, die schon zu Ende ist (bezahlt oder ganz storniert): Der Hinweis steht oben in der Übersicht "Tische", über den Kacheln, mit dem Namen der Bestellung ("Theke 1", "Tisch 2"), "Drucken" und "Ausblenden", wie in der Bestellung. Das gilt auch, wenn am selben Tisch schon eine neue Bestellung sitzt. Eine offene Bestellung zeigt ihn weiter nur an ihrer Kachel und in der Bestellung, nicht noch einmal oben. Mehrere Hinweise stehen untereinander; dann rollt die Übersicht. Steht die Kassa auf Imbiss, gibt es keine Übersicht: Dann steht so ein Hinweis über dem Bon. Ohne so einen Zettel sieht der Imbiss aus wie in 1.12.0. Nichts druckt von selbst.
- Eine Bestellung ist zu Ende, sobald sie bestellte Zeilen hat, nichts mehr offen ist und unter "Neu" nichts steht. Das prüft die Kassa nach jedem Storno, nach jeder Zahlung und, wenn jemand "Neu" leer macht (zum Beispiel mit Minus nach einem Storno). Ein Entwurf, dessen Artikel inzwischen aus der Speisekarte gelöscht ist, zählt als leer. Steht so eine Bestellung schon offen da, ohne etwas Offenes, geht sie beim Tipp auf ihre Kachel zu Ende, und die Übersicht bleibt. Eine Bestellung nur mit "Neu" und ohne bestellte Zeile bleibt offen (mit 0 €); ohne jede Zeile wird sie gar nicht gespeichert.
- Ein Bon mit Bestellung, aber ohne Namen der Bestellung, geht nicht zum Server (der Server lehnte ihn für immer ab). Der Abgleich markiert ihn am Tablet als abgelehnt. Heute setzt die App beides immer zusammen.

### Offen

- Die Fragen an Niko und an die Steuerberatung aus Abschnitt 9 sind weiter offen.
- In den Einstellungen ist "Deutsch" in der Sprachwahl bei 1024 x 600 und Textgröße 1,3 abgeschnitten. Das war schon in 1.12.0 so und kommt nicht aus dieser Stufe. Beheben würde Bilder aus 1.12.0 ändern und braucht Nikos Ja.
- Im Blatt "Stornieren" muss man auf dem kleinen Tablet (1024 x 600) nach unten rollen, um "Alles Offene stornieren" zu sehen.
- Der vorhandene Test "alle Tippflächen im Feld sind mindestens 48 dp hoch" (`printer_settings_test.dart`) tippt seit der neuen Karte "Art der Kassa" ins Leere: Er bleibt grün, prüft aber nichts mehr. Ihn anzupassen ändert einen Test aus 1.12.0 und braucht Nikos Ja.
- Beim Zurück von der Zahl-Ansicht oder von "Getrennt" zur Bestellung kann die Spalte kurz flackern (ein bis zwei Bilder ohne die Runden). Ob man das am Tablet sieht, zeigt die Prüfliste.
- Für Stufe 4 merken: Einige lesende Abfragen (wohin ein Storno die Zeilen legt, die Liste "Bestellungen") lesen in mehreren Schritten ohne Transaktion. An einer Kassa ist das in Ordnung, mit mehreren Geräten nicht mehr.
- **Bald beheben (aus der Schlussprüfung):**
  - "Alles Offene stornieren" soll auch auf dem kleinen Tablet ohne Rollen zu sehen sein.
  - Die Rückfrage bei "Alles Offene stornieren" soll die Zeilen unter "Neu" nennen, die dabei wegfallen.
  - "Tisch wechseln" soll gesperrt sein, solange die Zwischenrechnung druckt.
  - "Ja, stornieren" soll gesperrt sein, bis der Satz zur Bestellung geladen ist.
  - Im Blatt "unklar" kann der Name leer sein.
  - Der Hinweis "Küchenbon fehlt" ist auf dem kleinen Tablet (1024 x 600) hoch.
  - Beim Zurück aus der Zahl-Ansicht flackert die Spalte kurz.
  - Der Bildschirmleser sagt beim Aufteilen nicht alles gut an.
  - "Nur Chef" soll gesperrt sein, solange die Einstellungen laden.
  - Ein Abbruch beim Wechsel der Ansicht (`_show`, `_reopen`) soll sauber enden.
  - Wird im Imbiss ein Bon aus einer Bestellung storniert, stehen ihre Zeilen wieder offen; im Imbiss gibt es aber keine "Tische", um sie zu sehen.
  - Im Restaurant kommt die Frage nach dem Drucker nach einer Ablehnung öfter als nötig.
  - Beim Speichern von "Neu" prüft die Kassa die Sperre durch eine Kartenzahlung nicht (für Stufe 4).
  - Es fehlen Tests oder sie sind schwach: abgelehnte Karte bei einer Bestellung, Rabatt im Entwurf, Imbiss im Abschluss, dieselbe Runde nach einem Speicherfehler, zweiter Tipp beim Storno, Tippflächen ab 48 dp, "Bestellen" nach einem Tischwechsel, Zustand "storniert", Vergleich aller Tabellen im Absturz-Test, einige Schwächen im Sprach-Test.
  - Die Übersetzungen soll jemand gegenlesen (Arabisch, Türkisch, "Cancel" im Englischen und Arabischen).
