# Stufe 4b: Handgeräte bestellen (Entwurf)

Stand: 30.11.2026. App 1.17.0 (Build 19). Datenbank am Tablet: Stand 14. Server: keine Änderung.

Vorgänger: `2026-11-30-stufe-4a-kellner-an-einer-kassa-design.md` (1.16.0). 4a wird zuerst gebaut und ausgerollt, so wie sie dort steht; erst danach beginnt der Bau von 4b-1. Dieser Entwurf baut darauf auf: Ein Tisch gehört einer Person, "Tisch übergeben", "Nur wer zuständig ist", Filter "Meine".

**Vorbehalt:** Dieser Entwurf geht davon aus, dass Niko bei der Frage "Hauptkassa als Zentrale im WLAN oder alles über den Server" die Zentrale im WLAN wählt (Claudes Empfehlung, Karte vom 30.11.2026, noch ohne Antwort). Wählt er den Server, gilt Abschnitt 9.

## 1. Worum es geht

Im Restaurant nimmt der Kellner die Bestellung am Tisch auf. Heute muss er dafür zur Kassa an der Schank gehen. Mit einem Handgerät (ein Android-Telefon oder ein Handgerät für Kellner) tippt er die Bestellung am Tisch ein, und der Küchenbon kommt sofort in der Küche und an der Bar heraus.

Stufe 4b der Roadmap heißt "mehrere Geräte". Das ist wieder zu viel für einen Schritt. 4b wird in vier Schritte geteilt, jeder ist für sich brauchbar:

- **4b-1 (dieser Entwurf, 1.17.0): Handgeräte bestellen.** Tische sehen, öffnen, bonieren, Gang abrufen, Tisch wechseln, Tisch übergeben, Zwischenrechnung drucken lassen. Kassiert wird weiter an der Hauptkassa.
- **4b-2 (danach): Handgeräte kassieren.** Bar und Karte am Tisch, der Beleg als QR-Code am Handgerät oder gedruckt an der Kassa, "Meine Abrechnung" am Handgerät.
- **4b-3 (danach): Sitzplätze.** Jede Zeile gehört zu einem Platz, getrennt zahlen nach Platz. Braucht kein zweites Gerät, passt aber erst, wenn am Tisch boniert wird.
- **4b-4 (nur mit einem echten Betrieb, der es braucht): zweite Kassa.** Eine zweite Kassa mit eigener Signatur und eigener Kassen-ID, die dieselben Tische sieht.

Warum Bestellen zuerst: Es ist der Teil, den jeder Kellner hundertmal am Abend macht, und er berührt weder Geld noch Signatur. Alles, was dafür gebaut wird (Verbindung, Koppeln, Bildschirme für das Telefon), brauchen die nächsten Schritte auch.

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele**

1. Ein Handgerät wird in unter einer Minute mit der Hauptkassa verbunden, ohne zu tippen (QR-Code).
2. Am Handgerät: mit PIN anmelden, Tische sehen (mit Räumen und "Meine"), einen Tisch öffnen, Artikel mit Extras und Gang wählen, bestellen. Der Küchenbon kommt an den Stationen heraus, wie wenn an der Hauptkassa bestellt wird.
3. Alle Geräte zeigen denselben Stand. Was an einem Gerät geschieht, steht auf den anderen nach höchstens zwei Sekunden.
4. Es läuft ohne Internet. Es braucht nur das WLAN im Lokal.
5. Reißt die Verbindung ab, sagt das Handgerät das sofort und deutlich. Nichts geht verloren, nichts wird doppelt bestellt, und niemand glaubt, etwas sei in der Küche, das nicht dort ist.
6. Ein verlorenes Handgerät lässt sich an der Hauptkassa mit einem Tipp aussperren.
7. Wer kein Handgerät verbindet, arbeitet wie in 1.16.0.

**Nicht-Ziele**

- Kassieren am Handgerät (4b-2), Sitzplätze (4b-3), zweite Kassa (4b-4), Übungsmodus (4c).
- Tischplan am Handgerät. Das Handgerät zeigt Kacheln; der Plan ist für den großen Bildschirm.
- Bons ansehen, Abschluss, Einstellungen, Artikel bearbeiten am Handgerät.
- Handgeräte außerhalb des WLANs (Gastgarten ohne WLAN, über mobiles Internet).
- iPhone. Die Kassa ist eine Android-App.
- Das Handgerät in der Verwaltung im Browser sehen oder von dort aus aussperren.
- Kundenanzeige als zweites Gerät.

**Anti-Ziele**

- Eine Bestellung ist am Handgerät "bestellt", aber nicht in der Küche, und niemand merkt es.
- Eine Bestellung kommt zweimal in die Küche, weil die Verbindung gewackelt hat.
- Ein fremdes Telefon im WLAN kann Bestellungen lesen oder aufgeben.
- Die Hauptkassa wird langsamer oder bleibt hängen, weil ein Handgerät verbunden ist.
- Ein Bon, ein Betrag oder die Signatur ändert sich.

## 3. Rahmenbedingungen

- **Recht (gelesen am 26.11.2026, Claude ist kein Steuerberater):** Handgeräte sind "Eingabestationen" (§ 3 Z 6 RKSV). Sie geben an eine Registrierkassa weiter. Die Registrierkassa ist die Hauptkassa mit ihrer Kassen-ID und ihrer Signatur. Das Handgerät signiert nichts und hat kein eigenes Protokoll. In 4b-1 entsteht am Handgerät auch kein Beleg.
- **Geräte:** Android 8 oder neuer, 64 Bit, Kamera (für den QR-Code), WLAN. Bildschirm ab 360 x 640 dp, hochkant. Welches Gerät Niko verkauft, ist offen (Abschnitt 10).
- **WLAN:** Handgeräte und Hauptkassa hängen im selben WLAN, und das WLAN lässt Geräte miteinander reden. Ein Gäste-WLAN, das Geräte voneinander trennt, geht nicht.
- **Die Hauptkassa muss an sein**, die Kassa läuft im Vordergrund. Solange Handgeräte verbunden sind, bleibt ihr Bildschirm an.
- Touch, keine Tastatur, auch nicht am Handgerät. Tippflächen mindestens 56 dp. Die wichtigste Taste ("Bestellen") liegt unten, wo der Daumen ist. Nikos zwei Regel-Listen gelten.
- Fünf Sprachen, Arabisch von rechts nach links, große Schrift (1,3). Die Sprache ist wie an der Hauptkassa eine Einstellung des Geräts: Jedes Handgerät hat seine eigene, zu wählen auf der PIN-Eingabe.
- Die App ist heute fest im Querformat (`AndroidManifest.xml`, `sensorLandscape`). Ein Handgerät läuft hochkant, eine Kassa weiter quer. Die Rolle des Geräts bestimmt das beim Start.
- Alles nur bei "Restaurant". Bei "Imbiss" gibt es keine Handgeräte.
- Das Repo ist öffentlich: keine Schlüssel, keine Adresse.
- Alte Tests und Bilder ändern sich nur an den Stellen, die der Bauplan nennt, und nur mit Nikos Ja.

## 4. Wege, die zur Wahl standen

**Wo die Bestellungen liegen**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Die Hauptkassa ist die Zentrale. Das Handgerät ist eine Fernbedienung: Es zeigt den Stand der Hauptkassa und schickt ihr Aufträge. (gewählt)** | Es gibt nur eine Wahrheit, darum keinen Streit zwischen Geräten. Läuft ohne Internet. Schnell. Drucker, Signatur und Daten bleiben, wo sie sind. Am wenigsten neuer Code an der heiklen Stelle. | Ist die Hauptkassa aus, geht am Handgerät nichts. Das WLAN muss Geräte miteinander reden lassen. |
| B. Alles läuft über den Server im Internet. | Kein Suchen im WLAN. Geht auch über mobiles Internet. | Ohne Internet steht der ganze Service. Jeder Tipp geht nach Amsterdam und zurück. Die Hauptkassa müsste jede Bestellung in dem Moment vom Server bekommen, in dem sie drucken soll; heute gleicht sie alle fünf Minuten ab. Der Server wird zur Stelle, an der zwei Wahrheiten zusammengeführt werden. |
| C. Jedes Gerät hat alle Daten und gleicht mit den anderen ab. | Jedes Gerät läuft für sich weiter. | Zwei Geräte ändern denselben Tisch, während eines keine Verbindung hat: Wer hat recht? Das ist die Art Fehler, die man am Samstagabend nicht findet. |

**Wie ein Handgerät verbunden wird**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Die Hauptkassa zeigt einen QR-Code, das Handgerät scannt ihn. (gewählt)** | Kein Tippen. Der Code bringt alles mit: wo die Kassa ist und den geheimen Schlüssel. | Braucht eine Kamera. |
| B. Das Handgerät sucht die Kassa im WLAN, man tippt einen Code ein. | Geht ohne Kamera. | Suchen im WLAN scheitert in manchen Netzen; dann steht man da. Kommt als Ausweg dazu, wenn ein Gerät ohne Kamera auftaucht. |
| C. Koppeln über den Server wie bei der Kassa. | Gibt es schon. | Braucht Internet und ein Konto; ein Handgerät soll ohne beides gehen. |

**Was am Handgerät läuft**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Dieselbe App, mit eigenen Bildschirmen für das Telefon. (gewählt)** | Eine App, eine Datei zum Installieren. Artikel, Extras, Gänge, Sprachen verhalten sich genau wie an der Kassa, weil es derselbe Code ist. | Die Bildschirme für hochkant sind neu zu bauen. |
| B. Die Hauptkassa bietet eine Webseite an, das Handgerät öffnet sie im Browser. | Nichts zu installieren, ginge auch am iPhone. | Zweite Oberfläche in anderer Technik. Ohne gesicherte Verbindung sperren Browser vieles. |
| C. Die Tablet-Bildschirme verkleinern. | Wenig Arbeit. | Am Telefon nicht bedienbar. |

## 5. Der Entwurf

### 5.1 Rollen der Geräte

Die App kennt ab jetzt zwei Rollen. Die Rolle wird beim ersten Start gewählt und steht am Gerät:

- **Kassa** (wie bisher): hat die Daten, die Drucker, die Signatur. Ist die Zentrale für ihre Handgeräte.
- **Handgerät** (neu): hat keine eigenen Bestellungen, keine Bons, keine Signatur, keine Drucker, keinen Abgleich mit dem Server. Es hält eine Kopie von Speisekarte, Mitarbeitern (Namen und Rolle, keine PIN), Räumen, Gängen, "ausverkauft" und den offenen Bestellungen, nur zum Anzeigen.

Der erste Bildschirm einer frischen Installation bietet heute drei Wege (mit dem Code aus der Verwaltung koppeln, die Speisekarte aus einer Datei laden, mit Beispieldaten beginnen). Dazu kommt als vierter "Als Handgerät verbinden". Dieser Bildschirm passt heute nur auf ein Tablet und ist nur deutsch; er muss ab jetzt auch hochkant auf ein Telefon passen, und die neue Taste und alles danach gibt es in fünf Sprachen. Wer eine Kassa einrichtet, sieht sonst keinen Unterschied.

### 5.2 Handgerät verbinden

**An der Hauptkassa:** Einstellungen, neue Karte "Handgeräte" (nur "Restaurant", nur Chef).

- "Handgerät verbinden" zeigt ein Blatt mit einem großen QR-Code und dem Satz "Am Handgerät die Kassa öffnen, 'Als Handgerät verbinden' tippen und diesen Code scannen." Der Code gilt fünf Minuten und für ein Gerät.
- Darunter die Liste der verbundenen Handgeräte: "Handgerät 1", "Handgerät 2" (die Kassa zählt selbst, niemand tippt einen Namen), mit einem Punkt (grün: verbunden; grau: zuletzt gesehen um 19:42) und dem Namen der Person, die gerade angemeldet ist.
- "Entfernen" bei einem Handgerät sperrt es sofort aus (mit "Rückgängig" für sieben Sekunden). Ein entferntes Gerät muss neu gescannt werden.
- Solange kein Handgerät verbunden ist, öffnet die Kassa keine Tür ins WLAN. Mit dem ersten Handgerät beginnt sie zu lauschen.

**Am Handgerät:** "Als Handgerät verbinden" öffnet die Kamera. Nach dem Scan steht "Verbunden mit YICHI. Dieses Gerät ist Handgerät 2." und danach die PIN-Eingabe. Scheitert es (anderes WLAN, Code abgelaufen), steht der Grund in einem Satz und "Noch einmal scannen".

**Wiederfinden:** Die Adresse der Hauptkassa im WLAN kann sich ändern (der Router vergibt sie). Das Handgerät sucht die Kassa dann selbst im WLAN. Findet es sie nach zehn Sekunden nicht, sagt es "Kassa nicht gefunden" mit zwei Tasten: "Noch einmal suchen" und "Neu scannen".

**Sicherheit:** Der QR-Code enthält einen geheimen Schlüssel nur für dieses Handgerät. Alles zwischen Handgerät und Kassa ist damit verschlüsselt und gegen Verändern geschützt. Ohne Schlüssel antwortet die Kassa im WLAN auf nichts. Die PIN prüft die Hauptkassa (nach fünf falschen Versuchen eine Minute Pause für dieses Gerät); am Handgerät liegt keine PIN und kein Abdruck davon.

### 5.3 Was der Kellner am Handgerät sieht

Hochkant. Vier Bildschirme.

**Anmelden.** PIN-Feld wie an der Kassa. Oben steht klein der Zustand der Verbindung.

**Tische.**

```
┌──────────────────────────────┐
│ ● Anna              Abmelden │
│ [Gastraum][Garten][Theke]  → │
│ [ Alle ][ Meine ]            │
│ ┌──────┐ ┌──────┐ ┌──────┐  │
│ │  1   │ │  2   │ │  3   │  │
│ │ frei │ │ Anna │ │ Chef │  │
│ │      │ │24,50 │ │61,00 │  │
│ └──────┘ └──────┘ └──────┘  │
│ ┌──────┐ ┌──────┐ ┌──────┐  │
│ │  4   │ │  5 ⏳ │ │  6   │  │
│   …                          │
│ [ + Bestellung an der Theke ]│
└──────────────────────────────┘
```

- Drei Kacheln nebeneinander (bei großer Schrift zwei). Eine Kachel zeigt Nummer, zuständige Person, offene Summe und dieselben Zeichen wie an der Kassa (Gang wartet, Küchenbon fehlt, Kartenzahlung offen).
- Räume als Tasten zum Wischen. "Alle" und "Meine" wie in 4a. "Nur wer zuständig ist" gilt auch hier.
- Kein "Sofort kassieren", kein Plan.

**Bestellung.**

```
┌──────────────────────────────┐
│ ← Tisch 5 · Anna       Mehr  │
│ [ Karte ]  [ Bestellt (4) ]  │
│ [Bowls][Sushi][Getränke]   → │
│ ┌────────────┐┌────────────┐│
│ │ Lachs Bowl ││ Tofu Bowl  ││
│ │ 13,90      ││ 11,90      ││
│ └────────────┘└────────────┘│
│ ┌────────────┐┌────────────┐│
│ │ Edamame    ││ Miso ausv. ││
│   …                          │
│┌────────────────────────────┐│
││ 3 Artikel · 31,70 €    ▲   ││
││ [        Bestellen        ] ││
│└────────────────────────────┘│
└──────────────────────────────┘
```

- "Karte": Kategorien als Tasten zum Wischen, Artikel in zwei Spalten. Ein Tipp legt den Artikel in "Neu". Hat der Artikel Extras, kommen die Extras auf den ganzen Bildschirm (derselbe Inhalt wie an der Kassa, wo sie die Artikel ersetzen), mit "Zurück" oben und "Übernehmen" unten. "Ausverkauft" ist gesperrt wie an der Kassa.
- Unten immer der Balken mit Anzahl, Summe und "Bestellen". Ein Tipp auf den Pfeil zeigt "Neu" als Blatt: Zeilen mit Plus und Minus, Gang wählen, Zeile entfernen (mit "Rückgängig").
- In "Neu" am Handgerät gibt es Artikel, Extras, Menge und Gang. Rabatt, freier Betrag, Pfand zurück und Gutschein gibt es am Handgerät in 4b-1 nicht (sie gehören zum Kassieren oder brauchen den Chef).
- "Bestellt": die bestellten Zeilen nach Gängen, mit "Gang abrufen" und Stornieren einer Zeile (nach derselben Regel "Stornieren nur Chef" wie an der Kassa).
- "Mehr": Tisch wechseln, Tisch übergeben, Zwischenrechnung drucken. Die Zwischenrechnung kommt am Bondrucker der Hauptkassa heraus; das Handgerät sagt "Zwischenrechnung für Tisch 5 wird an der Kassa gedruckt."
- "Bestellen": Die Taste zeigt für die Dauer des Wegs "Wird gesendet …". Die Hauptkassa antwortet, **sobald die Runde bei ihr gespeichert ist** (das dauert weniger als eine Sekunde); auf den Drucker wartet die Antwort nicht, genau wie an der Kassa selbst. Dann geht das Handgerät zu den Tischen und sagt kurz "Tisch 5: bestellt." Der Küchenbon druckt an der Hauptkassa im Hintergrund. Scheitert er, steht wie an der Kassa das Zeichen "Küchenbon fehlt" an der Kachel und die Zeile "Küchenbon fehlt" über den Tischen, auf allen Geräten, auch am Handgerät, mit "Drucken" (die Hauptkassa versucht es dann noch einmal). Am Handgerät meldet sich die Zeile zusätzlich mit einem kurzen Brummen, weil der Kellner nicht bei der Kassa steht.

**Keine Verbindung.** Oben ein roter Balken "Keine Verbindung zur Kassa" (nach spätestens fünf Sekunden ohne Antwort). Der Stand darunter ist abgeblendet und trägt die Uhrzeit, von der er stammt. Artikel lassen sich weiter in "Neu" legen (der Gast redet weiter), aber "Bestellen" ist gesperrt und sagt "Noch nicht in der Küche. Warte auf die Kassa …". Das Handgerät schickt **nie von selbst** etwas nach: Kommt die Verbindung wieder, wird die Taste frei, und der Kellner tippt. "Neu" bleibt am Handgerät gespeichert, auch wenn die App geschlossen wird.

### 5.4 Was an der Hauptkassa anders ist

- Die Karte "Handgeräte" in den Einstellungen (5.2).
- Bestellungen von Handgeräten erscheinen in der Tischübersicht wie alle anderen, sofort.
- **Küchenbons für Handgeräte druckt die Hauptkassa im Hintergrund**, auch während an ihr jemand boniert oder kassiert. Zwei Drucke auf denselben Drucker laufen nacheinander.
- Hat an der Hauptkassa jemand einen Tisch offen, während ein Handgerät dort bestellt, erscheint die neue Runde in "Bestellt", ohne dass "Neu" an der Kassa verloren geht.
- Sonst nichts. Ohne verbundenes Handgerät ist kein Bildschirm anders als in 1.16.0, bis auf die neue Karte.

### 5.5 Regeln zwischen den Geräten

- **Eine Wahrheit.** Jede Änderung an einer Bestellung geschieht in der Datenbank der Hauptkassa, eine nach der anderen. Das Handgerät ändert nie selbst etwas an seiner Kopie; es bekommt den neuen Stand von der Kassa.
- **Jeder Auftrag hat eine eigene Nummer**, die das Handgerät vergibt. Kommt derselbe Auftrag zweimal an (die Antwort ging verloren, der Kellner tippt noch einmal), führt die Kassa ihn einmal aus und gibt beim zweiten Mal dieselbe Antwort. So kommt keine Runde doppelt in die Küche.
- **"Neu" gehört dem Gerät.** Was an einem Handgerät in "Neu" liegt, sieht kein anderes Gerät, bis bestellt ist. Der Entwurf, den die Hauptkassa an einer Bestellung speichert, bleibt wie bisher an der Hauptkassa.
- **Ein Tisch, eine Bestellung.** Solange nur "Neu" am Handgerät liegt, ist der Tisch für alle anderen frei. Schicken zwei Geräte fast gleichzeitig die erste Runde für denselben freien Tisch, legt die Hauptkassa mit der ersten die Bestellung an (zuständig ist, wer sie geschickt hat). Die zweite hängt sich an diese Bestellung an, wenn die Person diesen Tisch öffnen darf (Regel aus 4a); sonst kommt "Tisch 5 gehört Anna." zurück, und "Neu" bleibt am Handgerät. Ein Tisch, an dem die Hauptkassa nur einen Entwurf gespeichert hat, ist besetzt und gehört der Person, die ihn dort geöffnet hat; für ihn gilt dasselbe.
- **Preise kommen von der Hauptkassa.** Das Handgerät schickt Artikel, Extras, Menge und Gang, keine Preise. Die Hauptkassa rechnet mit ihrer Speisekarte. Hat sich seit dem Tippen ein Preis oder ein Artikel geändert, führt sie nichts aus und antwortet "Die Speisekarte hat sich geändert."; das Handgerät zeigt "Neu" mit den neuen Preisen, und der Kellner tippt noch einmal.
- **Zwei Geräte am selben Tisch** sind erlaubt. Runden hängen sich hintereinander an. Storniert einer eine Zeile, die der andere gerade ansieht, bekommt der andere den neuen Stand; ein Auftrag auf eine Zeile, die es nicht mehr gibt, kommt als "Der Tisch hat sich geändert" zurück, und der Bildschirm lädt neu.
- **Kartenzahlung offen** (das Schloss): Am Handgerät lässt sich an diesem Tisch nichts ändern, wie an der Kassa.
- **Tagesabschluss:** läuft an der Hauptkassa wie bisher. Handgeräte brauchen keinen.
- **Speisekarte ändert sich** (Abgleich mit der Verwaltung, "ausverkauft"): Die Hauptkassa schickt den Handgeräten den neuen Stand. Liegt in "Neu" ein Artikel, den es nicht mehr gibt oder der ausverkauft ist, sagt "Bestellen" das und nennt den Artikel.
- **Versionen:** Handgerät und Hauptkassa müssen dieselbe Version haben. Sonst sagt das Handgerät "Dieses Handgerät braucht Version 1.17.0" und tut nichts anderes.
- **Abmelden nach dem Bonieren** (4a) gilt auf allen Geräten gleich.

### 5.6 Daten

**Hauptkassa, Stand 14:**
- Tabelle `handhelds`: Nummer, Schlüssel (geschützt abgelegt wie der Schlüssel für den Server, nicht in der Datenbank), verbunden seit, zuletzt gesehen, entfernt.
- Tabelle `handheld_commands`: Nummer des Auftrags, Handgerät, Zeitpunkt, Antwort. Aufträge, die älter als zwei Geschäftstage sind, werden beim Tagesabschluss gelöscht.
- Am Protokoll der Bestellungen ändert sich nichts. Die Person eines Eintrags ist, wer am Handgerät angemeldet war.

**Handgerät:** `settings.device_role` (`register` oder `handheld`, Vorgabe `register`), Name und zuletzt bekannte Adresse der Kassa; der Schlüssel im geschützten Speicher. "Neu" je Tisch liegt am Handgerät.

**Server:** nichts. Bestellungen von Handgeräten gehen als Einträge der Hauptkassa zum Server wie bisher.

**Zwischen den Geräten:** Die Hauptkassa lauscht auf einem festen Anschluss im WLAN. Das Handgerät hält eine Verbindung offen. Darüber gehen: Anmeldung des Geräts, der ganze Stand beim Verbinden, danach jede Änderung, die Aufträge mit ihren Antworten und alle paar Sekunden ein Lebenszeichen. Die genaue Form legt der Bauplan fest; fest steht: verschlüsselt mit dem Schlüssel des Geräts, jede Nachricht mit Zähler (eine aufgezeichnete Nachricht lässt sich nicht noch einmal einspielen), jede Nachricht mit der Version.

### 5.7 Version

App 1.17.0 (Build 19). Prüfliste für Niko: `docs/testen/stufe-4b-1-pruefliste.md`. Für die Prüfung braucht Niko neben dem Tablet ein Android-Telefon im selben WLAN.

## 6. Reihenfolge beim Bauen

1. Die Aufträge der Hauptkassa ohne Bildschirm: bestellen, stornieren, Gang abrufen und den Küchenbon dazu drucken. Die Warteschlange je Drucker gibt es schon; heute stößt aber ein Bildschirm den Druck an (`printEvent` wird aus Widgets gerufen). Das muss auch ohne Bildschirm gehen.
2. Verbindung: lauschen, verschlüsseln, Auftrag mit eigener Nummer, Stand und Änderungen. Zuerst zwischen zwei Programmen im Test, ohne Bildschirm.
3. Rolle "Handgerät", Kopie der Daten, erster Start, QR-Code zeigen und scannen, Karte "Handgeräte".
4. Bildschirme hochkant: Anmelden, Tische, Bestellung ("Karte", "Neu", "Bestellt"), "Mehr".
5. Keine Verbindung, Wiederfinden, Aussperren, Versionen.
6. Abläufe im Ganzen (zwei Handgeräte und die Kassa an denselben Tischen), fünf Sprachen, kleines Telefon mit großer Schrift, Version, Prüfliste.

## 7. Prüfung

- Zwei Handgeräte und die Hauptkassa im Test als drei Programme: ein Abend mit Bestellen, Stornieren, Gang abrufen, Wechseln, Übergeben; am Ende zeigen alle drei denselben Stand, und das Protokoll der Hauptkassa ist lückenlos.
- Zufall: tausend Aufträge von drei Geräten mit abgerissenen Verbindungen, verlorenen Antworten und wiederholten Aufträgen. Keine Runde ist doppelt, keine fehlt, jede Kopie ist gleich dem Stand der Hauptkassa.
- Verbindung weg mitten im "Bestellen": Entweder ist die Runde an der Kassa und der nächste Tipp bekommt dieselbe Antwort, oder sie ist nicht dort und wird beim nächsten Tipp einmal ausgeführt.
- Ein Gerät ohne Schlüssel, mit falschem Schlüssel, ein entferntes Gerät, eine aufgezeichnete Nachricht: Die Kassa führt nichts aus.
- Die Hauptkassa kassiert einen Tisch mit Karte, während ein Handgerät an einem anderen Tisch bestellt: Der Küchenbon kommt, die Zahlung läuft durch.
- Absturz der Hauptkassa mitten in einem Auftrag: Nach dem Neustart ist der Auftrag ganz oder gar nicht ausgeführt; das Handgerät verbindet sich von selbst wieder.
- Ohne Handgerät und bei "Imbiss": Bon, Küchenbon und Abschluss Byte für Byte wie in 1.16.0, und die Kassa lauscht nicht.
- Telefon 360 x 640 dp mit Schrift 1,3 in fünf Sprachen: nichts läuft über, "Bestellen" ist immer sichtbar.
- An echten Geräten (nur Niko kann das): Tablet und ein Telefon im WLAN des Lokals, Weg bis in die hinterste Ecke, WLAN am Telefon aus und wieder an, Tablet neu starten.

## 8. Was Claude festgelegt hat (Niko kann widersprechen)

1. 4b ist geteilt in vier Schritte; zuerst nur Bestellen.
2. Das Handgerät ist eine Fernbedienung der Hauptkassa, keine zweite Kassa.
3. Verbinden mit QR-Code, ohne Server, ohne Internet.
4. Dieselbe App mit eigenen Bildschirmen für hochkant; keine Webseite.
5. Ohne Verbindung wird nichts aufgehoben und später von selbst gesendet. Der Kellner tippt "Bestellen", wenn die Verbindung wieder da ist.
10. "Bestellt" heißt: an der Hauptkassa gespeichert. Der Druck läuft danach; scheitert er, zeigen alle Geräte "Küchenbon fehlt".
11. Am Handgerät gibt es keinen Rabatt und keinen freien Betrag. Preise rechnet immer die Hauptkassa.
12. Wer zuerst für einen freien Tisch bestellt, dem gehört er.
6. Am Handgerät gibt es keinen Tischplan, nur Kacheln.
7. Handgeräte heißen "Handgerät 1", "Handgerät 2"; niemand tippt Namen.
8. Die PIN prüft die Hauptkassa; am Handgerät liegt keine.
9. Die zweite Kassa wird erst gebaut, wenn ein Betrieb sie braucht.

## 9. Wenn Niko "alles über den Server" wählt

Dann bleibt gleich: die vier Schritte, die Rollen, die Bildschirme am Handgerät, die Regeln in 5.5 (eine Wahrheit, Auftrag mit eigener Nummer, "Neu" gehört dem Gerät), die Prüfungen.

Anders wird: Die eine Wahrheit liegt am Server, nicht an der Hauptkassa. Die Hauptkassa bekommt Bestellungen der Handgeräte über eine stehende Verbindung zum Server und druckt dann. Verbinden geht über die Verwaltung statt über den QR-Code. Ohne Internet arbeitet nur die Hauptkassa weiter, und sie muss danach mit dem Server zusammenführen, was inzwischen geschah. Das ist deutlich mehr Arbeit an der heiklen Stelle; der Entwurf dafür würde neu geschrieben.

## 10. Offen (Fragen an Niko)

1. Zentrale im WLAN oder Server (die Karte vom 30.11.2026).
2. Welches Handgerät willst du verkaufen oder empfehlen? Ein gewöhnliches Android-Telefon reicht für 4b-1. Ein Handgerät mit eingebautem Bondrucker (zum Beispiel aus der Sunmi-V-Reihe) wäre für 4b-2 gut, weil der Beleg dann am Tisch gedruckt wird. Ungeprüft ist, ob so ein Gerät 64 Bit hat und SumUp darauf läuft.
3. Hast du ein Android-Telefon zum Testen?
4. Reicht für den Anfang "kassiert wird an der Hauptkassa", oder braucht dein erstes Restaurant das Kassieren am Tisch vom ersten Tag an? Dann kommen 4b-1 und 4b-2 gemeinsam hinaus.
5. Wie viele Handgeräte hat ein Betrieb, den du im Auge hast? Geprüft wird mit acht.
