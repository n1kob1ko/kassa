# Stufe 4a: Kellner an einer Kassa (Entwurf)

Stand: 30.11.2026. App 1.16.0 (Build 18). Datenbank am Tablet: Stand 13. Server: Schritt `0009_order_handed_over.sql`.

Vorgänger: `2026-11-30-stufe-3b-raeume-tischplan-allergene-design.md` (1.15.0). Überblick über alle Stufen: Roadmap vom 26.11.2026.

## 1. Worum es geht

Niko will die Kassa für Restaurants tauglich machen ("mach einfach alles", 26.11.2026; "geh alles durch", 29.11.2026). Stufe 4 der Roadmap heißt "Mehrere Geräte": Handgeräte, zweite Kassa, Rechte, Kellner-Abrechnung, Übungsmodus. Dazu kommen die Sitzplätze, die in Stufe 3 auf Stufe 4 verschoben wurden.

Das ist zu viel für einen Schritt, und ein Teil davon braucht gar kein zweites Gerät. Stufe 4 wird deshalb geteilt:

- **4a (dieser Entwurf, 1.16.0): mehrere Kellner an einer Kassa.** Wem ein Tisch gehört, Tisch übergeben, nur eigene Tische, abmelden nach dem Bonieren, Abrechnung je Kellner.
- **4b (später): mehrere Geräte.** Handgeräte und zweite Kassa mit denselben Tischen, Sitzplätze, Räume, Stationen und "ausverkauft" auf allen Geräten. Davor steht eine Entscheidung von Niko: Die Hauptkassa ist die Zentrale im WLAN (läuft ohne Internet), oder alles geht über den Server.
- **4c (später): Übungsmodus.** Er greift in die Signatur ein (Übungsbons werden signiert und als "Trainingsmodus" gekennzeichnet) und wird mit dem Thread der Signatur abgestimmt.

Warum 4a zuerst: In einem Gasthaus mit einem Tablet an der Schank arbeiten heute schon zwei oder drei Kellner an derselben Kassa. Die Kassa weiß bei jeder Bestellung, wer sie geöffnet hat, macht aber nichts daraus. Am Abend will jeder Kellner wissen, wie viel Bargeld er abgeben muss. Das alles geht ohne zweites Gerät, und 4b baut darauf auf: Ein Handgerät gehört einem Kellner, und seine Tische sind "seine".

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele**

1. Jede offene Bestellung gehört einer Person. Man sieht am Tisch, wem er gehört.
2. Ein Tisch lässt sich mit zwei Tipps an eine Kollegin oder einen Kollegen übergeben (Schichtwechsel, Pause).
3. Der Chef kann einstellen, dass Mitarbeiter nur ihre eigenen Tische bedienen. Der Chef darf immer alles.
4. Wer will, lässt die Kassa nach jeder Bestellung und nach jedem Kassieren zur PIN zurückgehen. So bucht niemand unter fremdem Namen.
5. Jede Person sieht ihre Abrechnung für den Tag: was sie kassiert hat, getrennt nach bar, Karte und Gutschein, ihr Trinkgeld über Karte und wie viel Bargeld sie abgibt. Der Chef sieht die Abrechnung von allen. Sie lässt sich am Bondrucker drucken.
6. Wer nichts einstellt, arbeitet wie in 1.15.0.

**Nicht-Ziele (kommen später oder gar nicht)**

- Handgeräte, zweite Kassa, Sitzplätze: Stufe 4b.
- Übungsmodus: Stufe 4c.
- Reviere (feste Tische je Kellner). Siehe Abschnitt 4.
- Arbeitszeit, Schichtbeginn und Schichtende, Stempeluhr.
- Verteilschlüssel für Trinkgeld (Küche bekommt einen Anteil).
- Rangliste der Kellner, Statistik je Kellner über Wochen. Das ist Leistungskontrolle und hat Regeln im Arbeitsrecht und im Datenschutz, die noch nicht nachgelesen sind.
- Abrechnung je Kellner in der Verwaltung im Browser. Sie kommt mit 4b, wenn die Bestellungen ohnehin über mehrere Geräte laufen.
- Neue Rollen neben "Mitarbeiter" und "Chef".

**Anti-Ziele (das wäre ein Fehler, auch wenn es technisch läuft)**

- Ein Betrag, ein Bon oder eine Signatur ändert sich. Diese Stufe rechnet nur zusammen, was schon in den Bons steht.
- Die Summe der Abrechnungen aller Personen weicht vom Tagesabschluss ab.
- Ein Tisch gehört niemandem oder lässt sich von niemandem mehr öffnen (zum Beispiel, weil die Person gelöscht wurde).
- Ein Kellner muss tippen (Tastatur), um einen Tisch zu übergeben oder seine Abrechnung zu sehen.
- Die Kassa meldet jemanden mitten in einer Bestellung oder mitten im Kassieren ab.

## 3. Rahmenbedingungen

- Touch, keine Tastatur. Tippflächen mindestens 56 dp. Nikos zwei Regel-Listen gelten (Rückgängig statt Rückfrage, wo es geht; häufige Wege kurz).
- Fünf Sprachen (de, en, zh, tr, ar), Arabisch von rechts nach links, kleines Tablet 1024 x 600 mit großer Schrift.
- Alles Neue ist nach dem Update aus. Sichtbar neu sind nur die Dinge in Abschnitt 5.6.
- Getrennt nach Art der Kassa: Alles in diesem Entwurf gibt es nur bei "Restaurant". Bei "Imbiss" ändert sich nichts.
- Server zuerst ausrollen, dann das Tablet (wie immer).
- Das Repo ist öffentlich: keine Schlüssel, keine Adresse des Servers, keine echten Umsätze.
- Alte Tests und alte Bilder (die es in 1.15.0 schon gibt) ändern sich nur an den Stellen, die der Bauplan nennt, und nur mit Nikos Ja.
- Recht (gelesen am 26.11.2026, Claude ist kein Steuerberater): Trinkgeld über Karte ist für den Betrieb ein durchlaufender Posten. Mitarbeiter haben ein Recht auf Auskunft über ihr bargeldloses Trinkgeld. Die Abrechnung je Kellner ist kein Beleg und wird nicht signiert.

## 4. Wege, die zur Wahl standen

**Wem ein Tisch gehört**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Die Bestellung gehört einer Person, am Anfang der, die sie öffnet. Übergeben mit zwei Tipps. (gewählt)** | Kein Einrichten. Passt zu jedem Lokal. Die Kassa weiß die Person schon. Für 4b genau richtig: Ein Handgerät zeigt "meine Tische". | Wer einem Kollegen kurz hilft, muss bei "nur eigene Tische" den Chef rufen oder der Kollege übergibt. |
| B. Reviere: Der Chef teilt jedem Kellner Räume oder Tische zu. | In großen Häusern üblich. | Jeden Tag neu einteilen. Viel Einstellung für kleine Lokale. Kann später auf A aufsetzen. |
| C. Nichts Neues, nur ein Filter "von mir geöffnet". | Am wenigsten Arbeit. | Kein Übergeben, kein Schutz, keine saubere Abrechnung nach einem Schichtwechsel. |

**Abrechnung je Kellner**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Die Kassa rechnet sie jedes Mal neu aus den Bons des Tages. (gewählt)** | Nichts Neues wird gespeichert. Kann nie vom Tagesabschluss abweichen. Stimmt auch nach einem Storno. | Kein "Kellner hat um 22:14 abgerechnet" in den Daten. |
| B. Schichten: Kellner beginnt und beendet eine Schicht, die Abrechnung wird gespeichert. | Mehrere Schichten am Tag, Geldtasche mit Wechselgeld. | Neue Daten, neue Fehler (Schicht vergessen zu beenden). Erst sinnvoll, wenn ein Betrieb danach fragt. |
| C. Nur in der Verwaltung im Browser. | Kein Platz am Tablet nötig. | Der Kellner steht am Abend an der Kassa, nicht am Computer. |

## 5. Der Entwurf

### 5.1 Wem ein Tisch gehört

- Jede Bestellung (Tisch oder Theke) hat eine **zuständige Person**. Am Anfang ist das die Person, die sie öffnet. In den Daten: `ownerId` und `ownerName` an der Bestellung, neben `openedById` und `openedByName`, die bleiben, wie sie sind.
- **Wer eine "Person" ist:** jede Zeile der Mitarbeiter am Tablet. Sie kommen wie bisher aus der Verwaltung im Browser (Anlegen und Löschen dort; das Tablet holt sie beim Abgleich). Eine Sperre oder ein "inaktiv" gibt es nicht und kommt in 4a nicht dazu.
- Die Kachel eines besetzten Tischs zeigt heute den Namen der Person, die geöffnet hat (im Plan steht kein Name, er wird nur vorgelesen). Ab jetzt ist es an beiden Stellen die zuständige Person. Solange niemand übergibt, ist das derselbe Name. Der Plan bekommt keinen sichtbaren Namen dazu.
- Bons und Küchenbons ändern sich nicht. Am Bon steht weiter, wer kassiert hat.
- **Filter "Meine".** Über der Tischübersicht stehen zwei Tasten "Alle" und "Meine", sobald offene Bestellungen von mindestens zwei verschiedenen Personen da sind. Bei "Meine" sind fremde besetzte Tische abgeblendet (Kachel und Plan) und fremde Bestellungen an der Theke (ihre Kacheln auf demselben Bildschirm) ebenso; die eigenen und die freien Tische bleiben, wie sie sind. Abgeblendet heißt nicht gesperrt: Ob ein Tipp öffnet, regelt 5.3. Die Wahl gilt, bis sich jemand anderer anmeldet; dann steht wieder "Alle". Gibt es die zwei Tasten nicht, ist die Übersicht wie in 1.15.0.
- **Die Person gibt es nicht mehr** (in der Verwaltung gelöscht): Die Bestellung behält den Namen. Jede angemeldete Person darf sie öffnen und übergeben, auch bei "Nur wer zuständig ist". So bleibt kein Tisch liegen.

### 5.2 Tisch übergeben

- In einer offenen Bestellung unter "Mehr" steht neu "Tisch übergeben" (bei einer Bestellung an der Theke "Bestellung übergeben"), wenn es außer der zuständigen Person mindestens eine weitere aktive Person gibt und die angemeldete Person übergeben darf (siehe 5.3).
- Ein Tipp öffnet ein Blatt mit den anderen aktiven Personen als große Tasten (Kreis mit dem ersten Buchstaben, Name; Chefs mit dem Wort "Chef" klein darunter (geändert beim Bau, siehe Abschnitt 10, Punkt 2)). Die zuständige Person steht nicht in der Liste. Bei mehr als acht Personen rollt die Liste.
- Ein Tipp auf einen Namen übergibt sofort. Das Blatt schließt, die Kassa geht zur Tischübersicht und sagt unten "Tisch 5 gehört jetzt Anna." mit "Rückgängig" (sieben Sekunden). "Rückgängig" gibt den Tisch der vorigen Person zurück.
- Ist ein Entwurf offen (Artikel im Warenkorb, noch nicht bestellt), bleibt er an der Bestellung und geht mit.
- Während eine Kartenzahlung an der Bestellung hängt (das Schloss an der Kachel; in den Daten `lockedByPaymentId` gesetzt, `Order.isLocked`), geht Übergeben nicht; die Taste ist abgeblendet. "Alle übergeben" lässt solche Bestellungen aus und sagt es ("2 übergeben, 1 nicht: Kartenzahlung offen.").
- "Rückgängig" gibt nur zurück, was noch offen ist und noch der Person gehört, die es bekommen hat. Was inzwischen bezahlt oder weitergegeben wurde, bleibt.
- Jede Übergabe steht im Protokoll der Bestellung: Eintrag `handed_over` mit von wem an wen und wer getippt hat. "Rückgängig" ist ein zweiter Eintrag in die andere Richtung.
- **Alle meine Tische übergeben.** Im Blatt "Meine Abrechnung" (5.5) steht, wenn die Person noch offene Tische hat, die Zeile "Noch offen: 3 Tische, 84,50 €" mit der Taste "Alle übergeben". Sie öffnet dasselbe Blatt mit den Namen; ein Tipp übergibt alle offenen Bestellungen der Person auf einmal (ein Eintrag je Bestellung), mit "Rückgängig" für alle zusammen.

### 5.3 Wer welchen Tisch bedienen darf

Neue Einstellung in der neuen Karte "Mitarbeiter" (Einstellungen, nur bei "Restaurant", nur der Chef kann sie ändern):

**"Wer darf einen besetzten Tisch öffnen?"** mit zwei Tasten:
- "Alle" (Vorgabe, wie in 1.15.0): Jede angemeldete Person öffnet, boniert, kassiert und übergibt jeden Tisch.
- "Nur wer zuständig ist": Mitarbeiter öffnen nur ihre eigenen Tische. Der Chef öffnet jeden.

Bei "Nur wer zuständig ist":
- Ein Tipp auf einen fremden besetzten Tisch öffnet ihn nicht. Die Kassa sagt kurz "Tisch 5 gehört Anna." Für den Chef öffnet er wie immer.
- Freie Tische öffnet jeder; wer öffnet, ist zuständig.
- "Tisch wechseln" auf einen freien Tisch bleibt erlaubt (für die eigene Bestellung).
- Übergeben dürfen die zuständige Person und der Chef.
- Bestellungen an der Theke folgen derselben Regel.
- Die Zeile "Küchenbon fehlt" über der Übersicht zeigt weiter alle Bestellungen (die Küche wartet, egal wem der Tisch gehört); "Drucken" darf jeder.
- Die Regel gilt überall, wo eine offene Bestellung geöffnet wird: Kachel, Plan und die Kacheln der Bestellungen an der Theke. Der Reiter "Bestellungen" unter "Bons" zeigt nur an und öffnet nichts.
- Die zwei Schalter, die es schon gibt, bleiben, wie sie sind: "Stornieren nur Chef" für eine Zeile einer Bestellung (`orderCancelChefOnly`) und "Storno braucht den Chef" für einen Bon unter "Bons" (`voidRequiresChef`). Bons ansehen darf weiter jeder.

### 5.4 Abmelden nach dem Bonieren

Zweite Einstellung in der Karte "Mitarbeiter": **"Nach jeder Bestellung abmelden"** (Schalter, Vorgabe aus).

Ist der Schalter an, zeigt die Kassa die PIN-Eingabe:
- nach "Bestellen", sobald die Runde gespeichert ist. Der Küchenbon druckt wie in 1.15.0 im Hintergrund weiter; scheitert er, steht "Küchenbon fehlt" in der Übersicht wie immer,
- nach dem Kassieren, sobald der Bildschirm mit dem Rückgeld oder dem Beleg geschlossen wird und die Bestellung ganz bezahlt ist oder die Kassa zur Übersicht zurückgeht.

Nicht abgemeldet wird: beim Zurückgehen ohne Bestellen, bei "Zwischenrechnung", bei "Tisch wechseln", beim Übergeben, nach einem Fehler (die Runde ließ sich nicht speichern, die Karte ist unklar oder abgelehnt), und nie in den Einstellungen und im Abschluss.

Die Kassa wartet auf nichts: Die PIN-Eingabe kommt sofort. Nach dem Bestellen zeigt die Kassa wie in 1.15.0 keine Meldung; an diesen zwei Stellen gibt es auch keine Meldung mit "Rückgängig", die unter der PIN-Eingabe verloren ginge.

Nach der Anmeldung steht die Kassa auf der Tischübersicht.

### 5.5 Abrechnung je Kellner

**Was sie zeigt** (für eine Person und den laufenden Geschäftstag):

| Zeile | Was |
|---|---|
| Bons | Anzahl der Bons der Person; ein stornierter Bon zählt nicht mehr (wie im Tagesabschluss) |
| Bar | Summe ihrer Barzahlungen (Betrag der Zahlung, nicht "gegeben"), Stornos schon abgezogen |
| Karte | Summe ihrer Kartenzahlungen ohne Trinkgeld, Stornos schon abgezogen |
| Gutschein | Summe der bei ihr eingelösten Gutscheine, Stornos schon abgezogen |
| Zusammen | Bar plus Karte plus Gutschein |
| Trinkgeld über Karte | dieselbe Zahl wie im Tagesabschluss je Person (`tipsByStaff`, die Person steht in der Zahlung) |
| Storniert | nur zur Auskunft: Anzahl und Summe ihrer stornierten Bons (nur, wenn es welche gibt). In den Zeilen darüber ist das schon abgezogen |
| Noch offen | Anzahl und Summe ihrer offenen Tische (nur, wenn es welche gibt), mit "Alle übergeben" |
| **Bar abzugeben** | Bar, oder Bar minus Trinkgeld über Karte (siehe unten) |

Regeln:
- Ein Bon zählt bei der Person, die im Bon steht (die kassiert hat). Bei mehreren Zahlungen in einem Bon zählt jede Zahlung bei der Person des Bons.
- Ein Storno zieht bei der Person des ursprünglichen Bons ab, egal wer storniert. In den Daten ist ein Storno ein eigener Bon mit der Person, die storniert hat; die Abrechnung nimmt darum die Person des Bons, auf den er zeigt (`voidsReceiptId`). Beim Trinkgeld ist das schon so, weil die Person dort in der Zahlung steht.
- Gerechnet wird mit demselben Zählwerk wie der Tagesabschluss (`ReceiptTally`), je Person einmal. Es wird nichts ein zweites Mal anders gerechnet.
- "Pfand zurück" und der Verkauf eines Gutscheins sind Bons wie alle anderen und zählen mit ihren Zahlungen (Pfand zurück in bar ist eine negative Barzahlung).
- Einlagen, Entnahmen und der Anfangsbestand der Lade gehören zur Lade, nicht zu einer Person. Sie stehen nicht in der Abrechnung.
- Die Summen aller Personen ergeben genau die Beträge je Zahlungsart im Tagesabschluss. Das prüft ein Test mit zufälligen Tagen.
- Dritte Einstellung in der Karte "Mitarbeiter": **"Trinkgeld über Karte wird bar ausbezahlt"** (Schalter, Vorgabe aus). An: "Bar abzugeben" ist Bar minus Trinkgeld über Karte (nie unter null; ist das Trinkgeld höher, steht "Bar abzugeben 0,00 €" und darunter "Du bekommst noch 3,20 € Trinkgeld."). Aus: "Bar abzugeben" ist Bar, aber auch dann nie unter null (wer nur Pfand bar ausbezahlt hat, gibt 0,00 € ab). Das Trinkgeld, das noch zu bekommen ist, ist nie höher als das Trinkgeld über Karte.

**Wo sie steht**

- Für jede Person: Im Bereich "Bons" steht oben rechts die Taste "Meine Abrechnung" (nur bei "Restaurant"). Sie öffnet das Blatt "Abrechnung" mit dem Namen und dem Geschäftstag.
- Für den Chef: Im Bereich "Abschluss" steht die Karte "Mitarbeiter heute" (nur bei "Restaurant" und nur, wenn heute außer dem angemeldeten Chef noch jemand Bons, Trinkgeld oder offene Tische hat). Je Person eine Zeile mit Name und "Zusammen". Ein Tipp öffnet dasselbe Blatt für diese Person.
- Das Blatt hat unten "Drucken". Der Ausdruck kommt am Bondrucker, mit Betrieb, "Abrechnung", Name, Geschäftstag, Uhrzeit des Drucks und den Zeilen von oben. Er ist kein Beleg, wird nicht signiert und steht nicht unter "Bons". Scheitert der Druck, steht der Hinweis wie bei der Allergenliste; gelingt er, sagt die Kassa kurz "Abrechnung gedruckt."
- Das Blatt rechnet bei jedem Öffnen neu. Gespeichert wird nichts.
- Nach dem Tagesabschluss zeigt "Meine Abrechnung" lauter Nullen beim Geld; die offenen Tische der Person stehen weiter unter "Noch offen", mit "Alle übergeben" (siehe Abschnitt 10, Punkt 16). Die Abrechnung eines abgeschlossenen Tages gibt es in 4a nicht mehr am Tablet (der Tagesbericht hat das Trinkgeld je Person wie bisher). Der Hinweis im Abschluss auf offene Bestellungen bleibt, wie er ist; die Karte "Mitarbeiter heute" steht darüber, damit der Chef vor dem Abschließen drucken kann.

### 5.6 Was nach dem Update sichtbar ist, ohne etwas einzustellen

- Einstellungen, bei "Restaurant": die neue Karte "Mitarbeiter" mit drei Einstellungen (alle auf dem Stand von 1.15.0).
- Bereich "Bons", bei "Restaurant": die Taste "Meine Abrechnung".
- In einer Bestellung unter "Mehr", bei mindestens zwei aktiven Personen: "Tisch übergeben".
- Tischübersicht: "Alle" und "Meine", sobald Tische von zwei Personen offen sind.
- Abschluss, bei "Restaurant": die Karte "Mitarbeiter heute", sobald außer dem Chef noch jemand Bons oder offene Tische hat.
- Bei "Imbiss": nichts.

### 5.7 Daten

**Tablet, Stand 13** (ein Schritt, nur neue Spalten, läuft ein zweites Mal ohne Schaden):
- `orders.owner_id` und `orders.owner_name` (Text). Der Schritt füllt beide aus `opened_by_id` und `opened_by_name`, für offene und geschlossene Bestellungen.
- `settings.table_access` (Text, `all` oder `own`, Vorgabe `all`), `settings.logout_after_order` (Vorgabe aus), `settings.tip_payout_cash` (Vorgabe aus): neue Spalten der einen Zeile der Einstellungen, nach dem Muster von `orderCancelChefOnly`. Einstellungen gehen nicht zum Server; daran ändert sich nichts.
- Neuer Eintrag im Protokoll der Bestellung: `handed_over`, Einzelheiten `{fromId, fromName, toId, toName}`. Die Person des Eintrags ist, wer getippt hat. `replayOrder` kennt den Eintrag (er ändert keine Zeile).

**Server, Schritt `0009_order_handed_over.sql`:** Die Prüfung der Arten in der Tabelle der Einträge nimmt `handed_over` dazu; `ORDER_EVENT_KINDS` ebenso. Sonst ändert sich am Server nichts. Ein altes Tablet schickt den Eintrag nie. Ein neues Tablet an einem alten Server bekommt "abgelehnt"; der Eintrag gilt dann als erledigt wie jeder abgelehnte, und am Tablet fehlt nichts. Darum: Server zuerst.

**Abrechnung:** keine neuen Daten. Sie liest die Bons, Zahlungen und offenen Bestellungen des Geschäftstags.

### 5.8 Version

App 1.16.0 (Build 18). Prüfliste für Niko: `docs/testen/stufe-4a-pruefliste.md`.

## 6. Reihenfolge beim Bauen

1. Daten: Stand 13, zuständige Person an der Bestellung, Einstellungen, Eintrag `handed_over`, Server-Schritt 0009.
2. Tisch übergeben (einzeln, mit "Rückgängig"), Anzeige der zuständigen Person.
3. Karte "Mitarbeiter" in den Einstellungen; "Nur wer zuständig ist".
4. Filter "Alle" und "Meine".
5. Abmelden nach dem Bonieren.
6. Abrechnung rechnen (reines Dart), Blatt "Abrechnung", "Meine Abrechnung" in "Bons", Karte "Mitarbeiter heute" im Abschluss, "Alle übergeben".
7. Abrechnung drucken.
8. Abläufe im Ganzen, fünf Sprachen und zwei Größen, Version, Prüfliste.

## 7. Prüfung

- Schritt 12 auf 13 an einer echten Datei aus 1.15.0 mit offenen Tischen, Gängen, Räumen: jede Bestellung hat danach als zuständige Person die, die sie geöffnet hat; sonst ist jede Zeile gleich.
- Ein Abend im Ganzen: zwei Kellner und ein Chef, Tische öffnen, übergeben, rückgängig, kassieren, stornieren, Abrechnung von beiden, Summe gleich Tagesabschluss.
- Zufallstest: zufällige Bons, Zahlungsarten, Stornos, Trinkgelder, Gutscheine, Pfand zurück von drei Personen; die Summe der Abrechnungen ist gleich den Beträgen des Tagesabschlusses, auf den Cent.
- "Nur wer zuständig ist": ein Mitarbeiter kommt auf keinem Weg in einen fremden Tisch (Kachel, Plan, Bestellung an der Theke, "Tisch wechseln" auf einen besetzten Tisch gibt es nicht, Zeile "Küchenbon fehlt" öffnet nichts).
- Abmelden nach dem Bonieren: nie mitten in einer Zahlung; nach einem Absturz beim Kassieren ist der Stand wie in 1.15.0.
- Ohne Einstellung und bei "Imbiss": Bon, Küchenbon und Abschluss sind Byte für Byte wie in 1.15.0.
- Altes Tablet mit neuem Server, neues Tablet mit altem Server.
- Fünf Sprachen, Arabisch, 1024 x 600 mit großer Schrift: nichts läuft über.

## 8. Was Claude festgelegt hat (Niko kann widersprechen)

1. Stufe 4 ist geteilt in 4a (Kellner an einer Kassa), 4b (mehrere Geräte, Sitzplätze) und 4c (Übungsmodus).
2. Ein Tisch gehört einer Person und wird übergeben; es gibt keine Reviere.
3. Die Abrechnung wird jedes Mal neu gerechnet und nicht gespeichert; es gibt keine Schichten.
4. Übergeben geht ohne Rückfrage, mit "Rückgängig".
5. Ein Storno zählt bei der Person des ursprünglichen Bons.
6. Alles in 4a gibt es nur bei "Restaurant".
7. "Meine Abrechnung" steht unter "Bons", nicht hinter dem Namen oben rechts (dort bleibt ein Tipp gleich Abmelden).
8. Die Abrechnung eines abgeschlossenen Tages gibt es am Tablet nicht mehr.
9. Der Chef sieht "Mitarbeiter heute", sobald außer ihm jemand Bons oder offene Tische hat (auch wenn nur eine Kellnerin kassiert hat).

## 9. Offen (Fragen an Niko, keine hält den Bau auf)

1. Zahlen Betriebe das Trinkgeld über Karte am Abend bar aus? Davon hängt ab, welche Vorgabe der Schalter haben soll (jetzt: aus).
2. Arbeiten Kellner bei den Betrieben, die du im Auge hast, mit eigener Geldtasche oder mit einer gemeinsamen Lade? Bei eigener Geldtasche fehlt später vielleicht das Wechselgeld am Schichtbeginn.
3. Reicht "Mitarbeiter" und "Chef", oder braucht ein Betrieb eine dritte Rolle (Schichtleitung, die fremde Tische öffnen, aber nichts einstellen darf)?
4. Für 4b: Hauptkassa als Zentrale im WLAN (läuft ohne Internet, Claudes Empfehlung) oder alles über den Server?

## 10. Nachträge aus dem Bau

Stand: Version 1.16.0 (Build 18), Datenbank am Tablet 13, Server-Schritt 0009. Die Abschnitte 1 bis 9 bleiben, wie sie waren, bis auf einen Satz in 5.5 (siehe Punkt 9). Hier steht, was beim Bauen festgelegt wurde oder anders kam, als der Entwurf sagt. Namen im Code stehen in Klammern.

### Festlegungen und Abweichungen

1. **Der Satz im Protokoll** heißt "Übergeben von {from} an {to}" (`orderLogHandedOver`), in fünf Sprachen. Namen darin stehen für Arabisch isoliert, damit sie richtig herum erscheinen.
2. **Die kleine Zeile unter dem Namen eines Chefs** in der Liste der Personen heißt "Chef-Rechte" und nicht "Chef" (`handOverChef`). Ein Text der App, der wie ein üblicher Name lautet, lässt die Sprachprüfung jeden so heißenden Namen als stehen gebliebenes Deutsch melden, und er liest sich in der Liste schlecht.
3. **Die Liste der Personen** ist ein eigenes Bauteil (`HandOverList`). "Tisch übergeben" und "Alle übergeben" nutzen es beide.
4. **Nur bei "Restaurant".** "Tisch übergeben", die Regel "Nur wer zuständig ist", der Filter "Alle" und "Meine" und das Abmelden nach dem Bonieren gelten nur bei "Restaurant". Bei "Imbiss" ist kein Bildschirm anders, auch wenn der Schalter zum Abmelden an steht.
5. **"Nur wer zuständig ist":** Gibt es die zuständige Person nicht mehr, darf jede angemeldete Person den Tisch öffnen und übergeben. Lässt sich die Liste der Personen nicht lesen, öffnet der Tisch nicht (der Chef öffnet immer). Wo die Antwort ohne die Liste feststeht ("Alle", der Chef, die eigene Bestellung), kommt sie sofort.
6. **Der Filter "Meine"** blendet fremde besetzte Tische ab (Deckkraft 0,4). Sie bleiben antippbar; ob ein Tipp öffnet, regelt 5.3. Die Tasten "Alle" und "Meine" stehen nur, wenn offene Bestellungen mindestens zwei Personen gehören. Die kleine Zahl an der Taste eines Raums zählt bei "Meine" nur die eigenen Tische.
7. **Abmelden nach dem Kassieren** gilt nur, wenn die Bestellung dabei nicht durch eine offene Kartenzahlung gesperrt ist. Das liest die Kassa aus der Bestellung. Eine unklare Kartenzahlung meldet also nie ab.
8. **Die Bons des Tages** werden an einer Stelle geladen (`app/lib/data/day_receipts.dart`), die der Tagesabschluss und die Abrechnung beide nutzen. Die Zahlen des Tagesabschlusses sind unverändert.
9. **"Bar abzugeben" ist nie unter null,** auch wenn der Schalter "Trinkgeld über Karte wird bar ausbezahlt" aus ist: Eine Person, die nur Pfand bar ausbezahlt hat, gibt 0,00 € ab. Das Trinkgeld, das noch zu bekommen ist, ist nie höher als das Trinkgeld über Karte. Das weicht vom alten Satz "Aus: Bar abzugeben ist Bar" in 5.5 ab, wenn Bar negativ ist. 5.5 ist im selben Zug berichtigt.
10. **"Meine Abrechnung" steht auf beiden Reitern von "Bons"** ("Bons" und "Bestellungen"), damit der Kopf nicht springt. Passt die Taste nicht neben den ganzen Text des Tages, steht sie in einer eigenen Zeile darüber. Bei 1280 x 800 und bei 1024 x 600 mit Schrift 1,3 ist das so; bei 1600 x 1000 steht sie am Ende der Zeile.
11. **"Alle übergeben"** steht nur, wenn es eine zweite Person gibt. Scheitert es, sagt die Kassa "Das ging nicht. Bitte noch einmal ansehen." (`handOverFailed`), und an den Tischen ist nichts geändert.
12. **Die Taste "Drucken" im Blatt "Abrechnung"** steht nur, wenn ein Bondrucker eingerichtet ist. Der Ausdruck ist deutsch, endet mit "Kein Beleg." und hat bei offenem Trinkgeld die Zeile "<Name> bekommt noch <Betrag> € Trinkgeld." (zum Beispiel "Anna bekommt noch 3,20 € Trinkgeld.").
13. **Ein Storno eines Bons** öffnet die Bestellung wieder (das war schon so). Sie gehört dann weiter der zuständigen Person und zählt in "Noch offen".
14. **Namen in Sätzen und Meldungen** sind für Arabisch isoliert. Der Betrag im Satz zum offenen Trinkgeld steht in Arabisch richtig herum.
15. **"Alle" auf der Karte "Mitarbeiter"** nutzt den vorhandenen Text `settingsAccessAll` (Englisch "Everyone", Arabisch "الجميع") und steht dafür in der Liste "Unsicher" der Übersetzungen: Die Wortliste nennt "All" und "الكل". Soll die Taste so heißen, ändert sich der Schlüssel an allen Stellen der Einstellungen.
16. **Nach dem Tagesabschluss** gibt es keinen offenen Tag, `today()` ist leer (die Karte "Mitarbeiter heute" steht in der Ansicht des abgeschlossenen Tages nicht, Nullen wären dort falsch). `of()` liefert dann die Abrechnung einer Person mit Nullen beim Geld und ihren echten offenen Bestellungen (Anzahl und Summe); so stehen "Noch offen" und "Alle übergeben" auch nach dem Abschluss da, wenn Tische offen geblieben sind.
17. **"Sofort kassieren" und "Nach jeder Bestellung abmelden":** Im Restaurant meldet "Nächster Kunde" auf dem Fertig-Bildschirm nach "Sofort kassieren" ab, wenn der Schalter an ist. Abgemeldet wird erst mit dem Tipp auf "Nächster Kunde", nach dem Fertig-Bildschirm. Bei "Imbiss" bleibt es, wie es ist.
18. **Trinkgeld über Karte bar ausbezahlt:** Der Schalter bucht nichts in die Lade. Zahlt der Chef einer Kellnerin das Trinkgeld bar aus, bucht er es wie in 1.15.0 als Entnahme mit dem Grund "Trinkgeld" ("Bargeld entnehmen", "Entnahme speichern" im Abschluss), damit der erwartete Betrag der Lade beim Abschluss stimmt.
19. **Übergeben nach dem Abschluss öffnet einen neuen Geschäftstag** (`_setOwner` ruft `openOrCreateDay()`), wie jede Aktion an einer offenen Bestellung nach dem Abschluss schon seit 1.15.0 (Runde, Storno, Tisch wechseln). Die Verkäufe laufen dann unter dem neuen Tag. In 4a nicht geändert, weil der Eintrag eine `businessDayId` braucht, die der Server prüft. Frage an Niko: Soll eine Übergabe nach dem Abschluss keinen neuen Tag öffnen?

### Alte Tests und Bilder, mit Nikos Ja angepasst

Niko hat am 30.11.2026 um 17:51 Uhr (Wien) die Stellen A, B, C, E, F, G, H und I erlaubt und um 19:30 Uhr die Stelle J. Genau diese Stellen sind angepasst: 32 Tests und 54 Bilder. Kein Betrag wurde geändert, kein Test abgeschwächt, jedes neue Bild wurde angesehen. Was an jeder Stelle anders war:

- **A (Task 1):** 30 Tests der Datenbank-Umstellung (`migration_test.dart`, `migration_v6_test.dart` bis `migration_v12_test.dart`) erwarten Version 12. Die Datenbank ist jetzt 13.
- **B (Task 2):** `server/test/migrate.test.ts` (Zeile 151): Die Liste der Schritte kennt `0009_order_handed_over.sql` nicht.
- **C (Task 13):** 30 Bilder `einstellungen_server_*` in `settings_golden_test.dart` zeigen die Versionszeile "Kassa Version 1.15.0". Sie zeigen jetzt "1.16.0".
- **E (Task 5):** 3 Bilder der Einstellungen bei "Restaurant" (`einstellungen_raeume_leer_hell`, `einstellungen_raeume_entfernen_hell`, `gaenge_einstellungen_hell`): Die neue Karte "Mitarbeiter" ist im Bild.
- **F (Task 9):** 5 Bilder von "Bons" in `bons_orders_golden_test.dart` (`bons_bestellung_liste_hell`, `bons_bestellung_detail_hell`, `bons_bestellung_storno_frage_hell`, `bons_bestellungen_hell`, `bons_bestellungen_klein_dunkel`): Die Taste "Meine Abrechnung" ist im Bild.
- **G (Task 4):** 4 Bilder des Blatts "Mehr" in `order_more_golden_test.dart`: Die Zeile "Tisch übergeben" ist im Bild.
- **H und I (im Plan nicht vorgesehen):** `app/test/domain/order_course_test.dart`, der Test "courseCalled ist die zehnte Art …" (es gibt jetzt elf Arten, die letzte ist `handed_over`), und 2 Bilder "Protokoll mit jeder Art von Eintrag" (deutsch hell, arabisch hell) in `bons_orders_golden_test.dart`. Die Hilfe `_everyKind` des Tests legt dafür eine Übergabe um 19:30 Uhr an; die Erwartung des Tests ist gleich geblieben.
- **J (im Plan nicht vorgesehen, erst beim Lauf aller Tests gefunden):** 10 Bilder der Tischübersicht in `tables_golden_test.dart` (`tische_*` und `tische_kuechenbon_*`): Über den Tischen stehen die Tasten "Alle" und "Meine".

### Offen

Die drei Fragen aus Abschnitt 9 stehen weiter offen:

- Wird Trinkgeld über Karte am Abend bar ausbezahlt (Vorgabe des Schalters)?
- Eigene Geldtasche oder gemeinsame Lade?
- Eine dritte Rolle (Schichtleitung)?

Dazu die Frage 4 für 4b (Zentrale im WLAN oder alles über den Server) und die Prüfung am Tablet nach `docs/testen/stufe-4a-pruefliste.md`.
