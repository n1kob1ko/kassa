# Stufe 4b-2: Handgeräte kassieren (Entwurf)

Stand: 01.12.2026. App 1.18.0 (Build 20). Datenbank am Tablet: Stand 15. Server: keine Änderung.

Vorgänger: `2026-11-30-stufe-4b-handgeraete-bestellen-design.md` (4b-1, App 1.17.0). Dieser Entwurf baut darauf auf: das Handgerät als Fernbedienung der Hauptkassa, Aufträge mit eigener Nummer, "nichts wird von selbst nachgeschickt", der Stand der Kassa als Kopie am Handgerät. Abschnitt 11 dort gilt weiter.

## 1. Worum es geht

Seit 4b-1 bestellt der Kellner am Tisch. Zum Kassieren muss er noch zur Kassa gehen. Mit 4b-2 kassiert er am Tisch: Der Gast zahlt bar oder mit Karte, der Beleg kommt als QR-Code am Handgerät oder gedruckt an der Kassa, und der Tisch ist frei.

4b-2 wird in zwei Schritte geteilt. Jeder ist für sich brauchbar:

- **4b-2a (App 1.18.0, Build 20): bar kassieren am Handgerät.** "Zahlen" am Handgerät, alles oder getrennt, bar mit Rückgeld, der Beleg (QR-Code am Handgerät oder Druck an der Kassa), "Meine Abrechnung" am Handgerät. Dazu am Anfang die zurückgestellten Punkte aus 4b-1 (Schutz gegen Störer im WLAN und Kleineres, Abschnitt 5.8).
- **4b-2b (App 1.19.0, Build 21): Karte am Handgerät.** Der Kartenleser (SumUp) hängt am Handgerät. Trinkgeld über Karte wie an der Kassa.

Warum bar zuerst: Bar kassieren lässt sich ohne Kartenleser und ohne SumUp-Schlüssel ganz prüfen, auch von Niko mit einem Telefon. Die Karte bringt die heikelsten Fälle (Karte belastet, Kassa weiß es nicht) und kann erst mit dem SumUp-Schlüssel an echten Geräten geprüft werden. Alles, was 4b-2a baut (Zahl-Bildschirme hochkant, Aufträge für Geld, Beleg am Handgerät), braucht 4b-2b auch.

Der Bauplan zu diesem Entwurf gilt für 4b-2a. 4b-2b bekommt einen eigenen Bauplan; Abschnitt 6 hält fest, was dafür schon entschieden ist, damit 4b-2a nichts verbaut.

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele (4b-2a)**

1. Am Handgerät: "Zahlen" an einem Tisch, alles auf einmal oder getrennt nach Stück, bar mit "Gegeben" und Rückgeld.
2. Der Bon entsteht an der Hauptkassa: mit ihrer Nummer, ihrer Signatur, in ihrem Protokoll. Er ist Byte für Byte derselbe Bon, den die Kassa für dieselbe Zahlung selbst geschrieben hätte.
3. Der Gast bekommt seinen Beleg am Tisch: als QR-Code am Handgerät (wenn die Kassa auf "digital" steht) oder gedruckt am Bondrucker der Kassa. Kein Bon bleibt ohne Beleg.
4. Jede Zahlung wird genau einmal gebucht, auch wenn die Verbindung beim Tippen abreißt. Der Kellner erfährt immer, ob bezahlt ist.
5. "Meine Abrechnung" am Handgerät: was ich heute kassiert habe und was ich abgeben muss.
6. Ein fremdes Gerät im WLAN kann die Kassa und die Handgeräte nicht mehr stören (Punkte aus 4b-1).
7. Wer kein Handgerät verbindet, arbeitet wie in 1.17.0. Wer am Handgerät nur bestellt, auch.

**Nicht-Ziele (4b-2a)**

- Karte am Handgerät (4b-2b). In 4b-2a sagt das Handgerät bei "Karte": "Karte bitte an der Kassa."
- Am Handgerät: Rabatt, freier Betrag, Gutschein verkaufen oder einlösen, Pfand zurück, "Teil bar, Rest Karte", Rechnung an Firma, einen Bon stornieren, "Sofort kassieren". Das alles bleibt an der Kassa.
- Bondrucker am Handgerät (ein Handgerät mit eingebautem Drucker). Kommt, wenn Niko so ein Gerät verkaufen will.
- Wechselgeld je Kellner, Schichten, eigene Geldtasche als Zahl in der Kassa (offene Frage aus 4a).
- Sitzplätze (4b-3), zweite Kassa (4b-4), Übungsmodus (4c).

**Anti-Ziele**

- Eine Zahlung ist am Handgerät "bezahlt", aber an der Kassa gibt es keinen Bon.
- Eine Zahlung wird zweimal gebucht, weil die Verbindung gewackelt hat.
- Ein Tisch wird am Handgerät und an der Kassa gleichzeitig kassiert, und ein Stück ist zweimal bezahlt.
- Ein Betrag, den das Handgerät anzeigt, ist ein anderer als der, den die Kassa bucht.
- Ein Bon, ein Betrag oder die Signatur eines Verkaufs an der Kassa selbst ändert sich.
- Die Lade der Kassa springt auf, während jemand anderer an der Kassa steht, weil ein Kellner im Garten kassiert.

## 3. Rahmenbedingungen

- **Recht (gelesen am 26.11.2026, Claude ist kein Steuerberater):** Das Handgerät ist eine Eingabestation (§ 3 Z 6 RKSV). Die Registrierkassa ist die Hauptkassa: Sie vergibt die Belegnummer, signiert und führt das Protokoll. Das Handgerät signiert nichts. Der digitale Beleg ist seit 1.10.2026 erlaubt (§ 132a BAO): Es reicht, ihn dem Gast zu zeigen oder zu übermitteln; Papier gibt es auf Verlangen; die Art der Belegerteilung wird festgehalten. Das tut die Kassa seit 1.12.0.
- **Die Kassa kassiert schon ohne Bildschirm.** `SaleService` und `ReceiptRepository` nehmen einen Bon (`Cart.forOrder` aus einer Bestellung und ihren Stück) und schließen ihn ab; dieselbe Kennung ein zweites Mal gibt denselben Bon zurück. 4b-2 ruft genau diese Stellen. Es entsteht kein zweiter Weg zum Bon.
- **Die Summe rechnet die Kassa.** Das Handgerät schickt die Bestellung, die Stück und was der Gast gegeben hat, keine Preise. Es schickt dazu die Summe, die es angezeigt hat, nur zum Vergleich.
- **Signatur:** Die Signaturkarte steckt an der Kassa. Fällt sie aus, schreibt die Kassa den Bon wie bisher mit "Sicherheitseinrichtung ausgefallen". Für das Handgerät ändert das nichts.
- **Drucker und Lade** hängen an der Kassa. Das Handgerät hat keine.
- **Belegerteilung** steht in den Einstellungen der Kassa ("Kundenbon": Immer drucken, Drucken und digital, Digital mit Druck auf Wunsch). Der QR-Code braucht Internet an der Kassa und eine gekoppelte Kassa.
- Touch, keine Tastatur. Beträge kommen über Tasten mit Vorschlägen und ein Zahlenfeld, wie an der Kassa. Tippflächen mindestens 56 dp. Die Haupttaste liegt unten. Nikos zwei Regel-Listen gelten.
- Fünf Sprachen, Arabisch von rechts nach links, große Schrift (1,3), Telefon ab 360 x 640 dp.
- Nur bei "Restaurant".
- Das Repo ist öffentlich: keine Schlüssel, keine Adresse.
- Alte Tests und Bilder ändern sich nur an den Stellen, die der Bauplan nennt, und nur mit Nikos Ja für genau diese Version.

## 4. Wege, die zur Wahl standen

**Wo der Bon entsteht**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Das Handgerät schickt einen Auftrag "kassieren", die Hauptkassa schreibt den Bon. (gewählt)** | Eine Wahrheit, eine Signatur, eine Belegnummer, ein Protokoll. Derselbe Code wie beim Kassieren an der Kassa. Passt zu § 3 Z 6 RKSV. | Ohne Verbindung zur Kassa kann niemand am Tisch kassieren. |
| B. Das Handgerät schreibt den Bon selbst und gleicht später ab. | Kassieren ginge auch ohne Verbindung. | Dann wäre das Handgerät eine eigene Registrierkassa: eigene Kassen-ID, eigene Signatur, eigenes Protokoll. Das ist 4b-4, nicht 4b-2. |

**Wie der Gast am Tisch seinen Beleg bekommt**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. So, wie es an der Kassa eingestellt ist: QR-Code am Handgerät, sonst Druck an der Kassa. (gewählt)** | Keine neue Einstellung. Bei "digital" bekommt der Gast den Beleg sofort am Tisch. Der Betrieb, der Papier will, bekommt Papier. | Bei "Immer drucken" holt der Kellner den Bon an der Kassa. |
| B. Am Handgerät immer der QR-Code. | Nie zur Kassa gehen. | Übergeht die Einstellung des Betriebs und braucht immer Internet. |
| C. Drucker am Handgerät. | Papier am Tisch. | Braucht ein Gerät, das Niko noch nicht gewählt hat. Später. |

**Karte am Tisch (für 4b-2b)**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Der Kartenleser hängt am Handgerät; das Handgerät ruft SumUp, die Kassa bucht. (gewählt)** | Der Gast zahlt am Tisch. Die Kassa sperrt den Tisch vorher, wie heute. | SumUp muss an jedem Handgerät angemeldet sein, das Karte nimmt. Je Handgerät ein Leser, oder die Kellner teilen sich einen. |
| B. Karte nur an der Kassa. | Nichts zu bauen. | Der halbe Nutzen fehlt: Der Kellner geht für jede Kartenzahlung zur Kassa oder der Gast kommt mit. |
| C. Der Leser bleibt mit der Kassa verbunden, der Kellner trägt ihn zum Tisch. | Nur ein Leser, nur eine Anmeldung. | Bluetooth reicht nicht durch ein Lokal. |

**Bar: wohin mit dem Geld**

| Weg | Dafür | Dagegen |
|---|---|---|
| **A. Die Kassa bucht bar wie immer, die Lade bleibt bei Zahlungen vom Handgerät zu. "Meine Abrechnung" sagt, was der Kellner abgibt. (gewählt)** | Kein neues Modell. Passt zur Geldtasche des Kellners: Er gibt das Geld am Ende ab. Der Abschluss rechnet wie bisher. | Eine Taste "Lade öffnen" gibt es an der Kassa nicht. Wer das Geld nach jeder Zahlung gleich in die Lade legen will, hat dafür heute keinen Weg (Frage an Niko, Abschnitt 10). |
| B. Die Lade geht bei jeder Bar-Zahlung auf. | Wie an der Kassa. | Die Lade springt auf, während niemand oder jemand anderer davorsteht. |

## 5. Der Entwurf für 4b-2a

### 5.1 Was der Kellner sieht

**Bestellung** (Tisch oder Theke; kassiert wird beides gleich, der Name ist der der Bestellung, zum Beispiel "Tisch 5" oder "Theke 3"). Der Balken unten zeigt wie bisher "Bestellen", solange in "Neu" etwas liegt. Ist "Neu" leer und an der Bestellung ist etwas offen, zeigt er "Zahlen" mit dem offenen Betrag (dieselbe Regel wie an der Kassa). Erst bestellen, dann zahlen.

```
┌──────────────────────────────┐
│ ← Tisch 5 · Anna       Mehr  │
│ [ Karte ]  [ Bestellt (4) ]  │
│   …                          │
│┌────────────────────────────┐│
││ Offen · 61,00 €            ││
││ [         Zahlen          ] ││
│└────────────────────────────┘│
└──────────────────────────────┘
```

**Zahlen: alles oder getrennt.** Zwei große Tasten wie an der Kassa: "Alles" mit dem offenen Betrag und "Getrennt". Hat die Bestellung nur ein offenes Stück, entfällt die Wahl.

**Getrennt.** Die offenen Stück der Bestellung als Liste. Ein Tipp auf eine Zeile legt ein Stück auf "Dieser Bon" (bei Menge 3 zählt die Zeile "1 von 3", "2 von 3"; ein Tipp auf die Zahl nimmt eines zurück). Unten: "Dieser Bon: 2 Stück · 18,40 €" und "Weiter". Nach dem Bezahlen kommt das Handgerät hierher zurück, mit dem, was noch offen ist, bis nichts mehr offen ist.

**Bar.**

```
┌──────────────────────────────┐
│ ← Tisch 5 · bar              │
│ Zu zahlen           18,40 €  │
│ Gegeben             20,00 €  │
│ Rückgeld             1,60 €  │
│ [Passend][ 20 ][ 50 ][ 100 ] │
│ [ 1 ][ 2 ][ 3 ]              │
│ [ 4 ][ 5 ][ 6 ]              │
│ [ 7 ][ 8 ][ 9 ]              │
│ [ , ][ 0 ][ ⌫ ]              │
│ [      Bar abschließen     ] │
└──────────────────────────────┘
```

- Vorschläge wie an der Kassa ("Passend" und die nächsten runden Beträge), darunter das Zahlenfeld. "Bar abschließen" ist gesperrt, solange "Gegeben" unter dem Betrag liegt.
- Über "Bar abschließen" steht in 4b-2a klein "Karte bitte an der Kassa." (in 4b-2b steht dort die Taste "Karte").
- Die Taste zeigt für die Dauer des Wegs "Wird gebucht …".

**Bezahlt.**

```
┌──────────────────────────────┐
│ ✓ Tisch 5 · Bon 1042         │
│ Bezahlt             18,40 €  │
│ Rückgeld             1,60 €  │
│                              │
│      ┌──────────────┐        │
│      │   QR-Code    │        │
│      └──────────────┘        │
│ Der Gast scannt den Code.    │
│                              │
│ [ Bon drucken ]              │
│ [          Fertig          ] │
└──────────────────────────────┘
```

- Das Rückgeld steht groß da, bis der Kellner "Fertig" tippt. Es verschwindet nicht von selbst.
- **Beleg, je nach "Kundenbon" an der Kassa:**
  - "Immer drucken": Die Kassa druckt den Bon sofort. Am Handgerät steht "Der Bon wird an der Kassa gedruckt." Kein QR-Code.
  - "Drucken und digital": Die Kassa druckt, und das Handgerät zeigt den QR-Code.
  - "Digital, Druck auf Wunsch": Das Handgerät zeigt den QR-Code, sobald der Server den Bon hat (wie an der Kassa; bis dahin ein ruhiger Platzhalter). "Bon drucken" druckt an der Kassa. Kommt der Code nach fünf Sekunden nicht (kein Internet), druckt die Kassa den Bon von selbst, und das Handgerät sagt es.
- "Fertig" führt zurück zu "Getrennt", wenn noch etwas offen ist, sonst zu den Tischen. Dort steht kurz "Tisch 5: bezahlt."
- "Nach jeder Bestellung abmelden" (4a) gilt auch hier: Nach "Fertig" fragt das Handgerät wieder nach der PIN, wenn nichts mehr zu zahlen ist.

**Meine Abrechnung.** Auf dem Bildschirm "Tische" führt ein Tipp auf den eigenen Namen zu einem Blatt mit "Meine Abrechnung" und "Abmelden". Die Abrechnung zeigt dieselben Zahlen wie an der Kassa (Bons, Bar, Karte, Gutschein, Trinkgeld über Karte, "Bar abzugeben", offene Tische) für den offenen Geschäftstag. "Drucken" druckt sie am Bondrucker der Kassa. Die Zahlen rechnet die Kassa in dem Moment, in dem das Blatt aufgeht; "Neu laden" holt sie noch einmal.

**Gesperrt am Handgerät, mit einem Satz:**

- Die Bestellung ist von einer Kartenzahlung gesperrt (das Schloss): "Zahlen" ist gesperrt, wie alles andere.
- Der offene Betrag ist 0 oder darunter (etwa nur Artikel zu 0,00 €): "Bitte an der Kassa kassieren." Pfand zurück und Gutscheine können an einer Bestellung nicht hängen; die Kassa lehnt solche Runden schon ab.
- An der Kassa wird gerade die Lade gezählt (Tagesabschluss): "Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten."
- Keine Verbindung: "Zahlen" lässt sich öffnen und "Getrennt" wählen, aber "Bar abschließen" ist gesperrt und sagt "Warte auf die Kassa …".

### 5.2 Im Zweifel

Wie beim Bestellen: Bekommt das Handgerät auf "Bar abschließen" keine Antwort, weiß es nicht, ob gebucht ist.

- Es zeigt "Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet." und fragt auf der stehenden Verbindung nach (gleich, dann alle zwei Sekunden). Es schickt die Zahlung nie von selbst noch einmal.
- An diesem Tisch lässt sich an diesem Handgerät solange nichts zahlen und nichts bestellen. Andere Tische gehen weiter.
- Die Kassa antwortet "gebucht": Das Handgerät zeigt "Bezahlt" mit Bon, Rückgeld und Beleg, als wäre die Antwort gleich gekommen. Sie antwortet "nicht gebucht": "Tisch 5 ist noch nicht bezahlt. Bitte noch einmal abschließen."
- Das gilt auch nach einem Neustart der App: Das Handgerät merkt sich die offene Frage (Nummer des Auftrags, Tisch, Betrag, Gegeben).
- Kennt die Kassa den Auftrag nicht mehr (älter als etwa zwei Geschäftstage, 4b-1 Abschnitt 11.1 Punkt 18) und ist die Frage älter als sechs Stunden: "Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist."
- Kommt die Antwort erst, nachdem der Kellner weggegangen ist, erscheint über den Tischen eine Zeile "Tisch 5: bezahlt. Rückgeld 1,60 €" mit "Beleg zeigen", bis er sie antippt. Das Rückgeld darf nicht verloren gehen.

### 5.3 Was an der Hauptkassa geschieht

Für jeden Auftrag "bar kassieren" tut die Kassa der Reihe nach, einen Auftrag nach dem anderen:

1. Prüfen: Die Person darf diesen Tisch öffnen (Regel aus 4a). Die Bestellung ist offen und nicht gesperrt. Die genannten Stück sind noch offen. Die Summe, die die Kassa für diese Stück rechnet, ist die Summe, die das Handgerät angezeigt hat. "Gegeben" reicht.
2. Den Bon schreiben, mit derselben Stelle wie beim Kassieren an der Kassa (`ReceiptRepository.finalizeCashSale` mit `Cart.forOrder`): Belegnummer, Signatur, Zahlung "bar" mit Gegeben und Rückgeld, die Stück sind an der Bestellung bezahlt. Bon und gemerkte Antwort des Auftrags entstehen in einem Schritt: beides oder nichts. Die Person des Bons ist, wer am Handgerät angemeldet ist.
3. Antworten: Bon-Nummer, Summe, Gegeben, Rückgeld, ob gedruckt wird und der Schlüssel für die Seite des Bons (für den QR-Code).
4. Erst danach, im Hintergrund: drucken und zum Server senden wie bei jedem Bon (über `SaleService`, damit derselbe Bon nie zweimal von selbst druckt). **Die Lade bleibt zu.** Was die Kassa sich für ihren eigenen letzten Verkauf merkt ("Verkauf fertig", "Nochmal drucken", die Lade nachholen), bleibt von einem Bon vom Handgerät unberührt.

Absagen, jede mit einem Satz am Handgerät: "Tisch 5 gehört Anna.", "Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten." (solange an der Kassa das Blatt zum Zählen der Lade offen ist; so ändert sich das Soll nicht, während der Chef zählt), "Der Tisch hat sich geändert." (Stück nicht mehr offen, Summe anders; das Handgerät lädt neu), "An Tisch 5 läuft eine Kartenzahlung.", "Bitte an der Kassa kassieren.", "Die Kassa konnte das nicht speichern." (wird nicht als Antwort gemerkt, der nächste Tipp versucht es wieder).

**Derselbe Auftrag zweimal** gibt dieselbe Antwort und bucht nichts noch einmal. Dafür sorgen zwei Dinge: die gemerkte Antwort je Auftragsnummer (wie in 4b-1) und die Kennung des Bons, die das Handgerät mitschickt (derselbe Bon wird nie zweimal geschrieben).

**Beleg bei "Digital, Druck auf Wunsch":** An der Kassa druckt heute eine Uhr den Bon nach drei Sekunden, wenn der QR-Code bis dahin nicht gezeigt wurde. Bei einem Bon vom Handgerät übernimmt das Handgerät diese Aufgabe: Es meldet der Kassa "Code gezeigt" (die Kassa hält "digital" fest) oder verlangt den Druck. Hört die Kassa zwanzig Sekunden lang weder das eine noch das andere (die Verbindung ist weg), druckt sie den Bon. So bleibt kein Bon ohne Beleg. Die Uhr der Kassa mit den drei Sekunden läuft für einen Bon vom Handgerät nicht.

**Ohne Bondrucker an der Kassa** verhält sich das Handgerät wie die Kassa selbst: Der QR-Code steht sofort da, ohne auf den Server zu warten. Gibt es weder Drucker noch Code (die Kassa ist nicht gekoppelt), steht "Kein Bondrucker eingerichtet." wie an der Kassa.

**An der Kassa sichtbar:** Der Tisch wird in der Übersicht frei oder zeigt den neuen offenen Betrag, sofort. Der Bon steht unter "Bons" wie jeder andere, mit der Person. Hat an der Kassa jemand denselben Tisch in der Zahl-Ansicht offen, während das Handgerät kassiert, gilt wie heute bei zwei Zahlungen: Wer zuerst abschließt, bucht; der andere bekommt "Der Tisch hat sich geändert".

**Meine Abrechnung:** Die Kassa rechnet sie für die angemeldete Person mit derselben Stelle wie an der Kassa (`SettlementRepository`) und schickt die Zahlen, dazu ob "Trinkgeld über Karte wird bar ausbezahlt" gilt (für "Bar abzugeben"). "Drucken" druckt denselben Ausdruck wie an der Kassa. Eine fremde Abrechnung kann ein Handgerät nicht verlangen.

### 5.4 Regeln

- **Kassieren darf, wer den Tisch öffnen darf.** Keine eigene Berechtigung.
- **"Gegeben" und Rückgeld:** Das Handgerät rechnet das Rückgeld zum Anzeigen; gebucht wird, was die Kassa rechnet. Stimmen die Summen nicht überein, bucht die Kassa nichts.
- **Getrennt zahlen:** Jeder Teil ist ein eigener Auftrag und ein eigener Bon, wie an der Kassa.
- **Trinkgeld bar** bucht die Kassa nicht (wie bisher).
- **Küchenbon:** Beim Kassieren einer Bestellung kommt keiner (wie an der Kassa).
- **Tagesabschluss:** Bons vom Handgerät zählen wie alle anderen zum Tag und zur Lade ("erwartet in der Lade"). Der Kellner legt das Geld in die Lade, bevor der Chef abschließt; "Meine Abrechnung" sagt ihm, wie viel.
- **Version:** Handgerät und Kassa müssen wie bisher dieselbe Version haben.

### 5.5 Daten

- **Hauptkassa:** kein neuer Aufbau. Die Aufträge und ihre Antworten liegen wie in 4b-1 in `handheld_commands`. Bons, Zahlungen und Protokoll sind die der Kassa.
- **Handgerät:** eine neue Tabelle `handheld_payments`, ein Eintrag je Zahlung, die das Handgerät abgeschickt hat und die der Kellner noch nicht mit "Fertig" bestätigt hat: Kennung des Bons, Nummer des Auftrags, Bestellung und ihr Name, Summe, Gegeben, wann getippt, und sobald bekannt die Antwort der Kassa. So überstehen die offene Frage (5.2) und die Zeile "bezahlt, Rückgeld" einen Neustart. Kein Betrag wird daraus gebucht.
- **Datenbank am Tablet:** Stand 15 (Kassa und Handgerät haben denselben Aufbau; an der Kassa bleibt die neue Tabelle leer).
- **Server:** nichts.

### 5.6 Zwischen den Geräten

Neue Aufträge (das Handgerät schickt, die Kassa antwortet): bar kassieren; Bon drucken; "Code gezeigt"; Meine Abrechnung holen; Meine Abrechnung drucken. Dazu eine Nachfrage, ob der Server einen Bon schon hat. Die genaue Form legt der Bauplan fest. Fest steht: kein Auftrag trägt einen Preis, den die Kassa übernimmt; jeder Auftrag, der Geld bucht, trägt die Kennung des Bons und die erwartete Summe.

### 5.7 Version

App 1.18.0 (Build 20). Prüfliste für Niko: `docs/testen/stufe-4b-2a-pruefliste.md`.

### 5.8 Am Anfang: Punkte aus 4b-1

Diese Punkte aus der Schlussprüfung von 4b-1 kommen vor dem Kassieren, weil ab jetzt Geld über die Verbindung geht:

1. **Suche im WLAN mit Grenze.** Die Kassa beantwortet je Absender nur wenige Suchanfragen in der Sekunde; mehr verwirft sie still.
2. **Wartende Verbindungen je Absender.** Von den acht Plätzen für Verbindungen, die sich noch nicht ausgewiesen haben, bekommt ein Absender höchstens zwei. Springt die Uhr der Kassa zurück, laufen die Fristen trotzdem ab.
3. **Wiederholte Begrüßung.** Eine Begrüßung, die die Kassa schon gesehen hat, bekommt keine Antwort.
4. **Lauschen scheitert sichtbar.** Kann die Kassa nicht lauschen (der Anschluss ist belegt), steht das in der Karte "Handgeräte" mit "Noch einmal versuchen".
5. **Uhr am Telefon zurückgestellt.** Eine offene Frage, deren Alter unter 0 liegt, gilt als alt (Regel mit den sechs Stunden).
6. **"Neu scannen" abgebrochen.** Wer ohne Scan zurückgeht, bleibt angemeldet.
7. **Tests mit echter Zeit** laufen mit gestellter Uhr.

Diese Stellen ändern alte Tests oder Bilder und brauchen darum Nikos Ja für 1.18.0 (der Bauplan nennt sie genau): die Tests der Datenbank-Version (14 wird 15), die Bilder mit der Versionszeile, die Bilder des Handgeräts, an denen sich etwas mit Absicht ändert (der Balken "Zahlen", der Name auf dem Bildschirm "Tische"), die Taste "Mit Beispieldaten starten" am Telefon auf 56 dp, falls ein Bild sie zeigt, und die Namen von zwei Tests in `migration_v13_test.dart`, die noch "13" sagen.

## 6. Was für 4b-2b (Karte) schon feststeht

- **Der Leser hängt am Handgerät.** SumUp wird am Handgerät angemeldet (einmal, durch den Chef, auf einem eigenen Blatt "Kartenleser" am Handgerät). Ohne SumUp-Schlüssel in der Datei oder ohne Anmeldung sagt das Handgerät "Karte bitte an der Kassa."
- **Drei Schritte, die Kassa bucht:** (1) Das Handgerät meldet der Kassa "Kartenzahlung beginnt" (Bestellung, Stück, Trinkgeld, erwartete Summe). Die Kassa schreibt die offene Zahlung und sperrt die Bestellung, wie heute, und antwortet mit dem Betrag. (2) Das Handgerät ruft SumUp. (3) Das Handgerät meldet der Kassa das Ergebnis: bezahlt (die Kassa schreibt den Bon), nicht bezahlt (die Sperre geht weg), unklar.
- **Das Ergebnis ist eine Tatsache, kein neuer Auftrag.** Darum schickt das Handgerät Schritt 3 so lange von selbst nach, bis die Kassa ihn hat, auch nach einem Neustart. Das ist die einzige Ausnahme von "nichts wird von selbst nachgeschickt"; sie bucht nie etwas doppelt, weil die Kennung der Zahlung dieselbe bleibt.
- **Unklar** (die App wurde beendet, während SumUp offen war): Das Handgerät fragt den Kellner, wie heute die Kassa ("Ist die Zahlung angekommen?"), und meldet die Antwort.
- **Handgerät weg oder kaputt:** Der Chef kann an der Kassa eine Kartenzahlung eines Handgeräts übernehmen und dort entscheiden. Solange ein Handgerät verbunden ist und die Zahlung läuft, fragt die Kassa nicht.
- **Trinkgeld über Karte** wie an der Kassa (wenn eingeschaltet).
- Dafür braucht die Kassa an der offenen Zahlung das Handgerät (Datenbank Stand 15, in 1.19.0).

4b-2a baut die Zahl-Bildschirme so, dass "Karte" als zweite Taste neben "Bar" Platz hat.

## 7. Reihenfolge beim Bauen (4b-2a)

1. Punkte aus 4b-1 (5.8).
2. Aufträge an der Kassa ohne Bildschirm: bar kassieren (alles und getrennt), mit allen Absagen; derselbe Auftrag zweimal; Bon gleich dem der Kassa; Lade zu.
3. Beleg: Druck, "Code gezeigt", die Uhr bei Bons vom Handgerät, Nachfrage zum Server.
4. Meine Abrechnung holen und drucken.
5. Handgerät: "Zahlen" im Balken, "Alles oder getrennt", "Getrennt", "Bar", "Bezahlt".
6. Im Zweifel: Nachfragen, Neustart, die Zeile über den Tischen.
7. Meine Abrechnung am Handgerät.
8. Abläufe im Ganzen, fünf Sprachen, kleines Telefon mit großer Schrift, Version, Prüfliste.

## 8. Prüfung

- Ein Bon vom Handgerät und derselbe Bon an der Kassa kassiert: gleiche Zeilen, Beträge, Steuer, Zahlung, Signatur-Daten (bis auf Nummer, Zeit und Kennung).
- Zufall: tausend Aufträge (bestellen, kassieren alles und getrennt, stornieren) von drei Geräten und der Kassa an denselben Tischen, mit abgerissenen Verbindungen, verlorenen Antworten und wiederholten Aufträgen. Kein Stück ist zweimal bezahlt, keines fehlt, die Summe aller Bons ist die Summe aller bestellten und nicht stornierten Stück, die Belegnummern sind lückenlos.
- Verbindung weg mitten in "Bar abschließen": entweder gibt es den Bon und die Nachfrage zeigt ihn, oder es gibt ihn nicht und der nächste Tipp bucht einmal.
- Handgerät und Kassa kassieren denselben Tisch im selben Augenblick: genau ein Bon je Stück.
- Absturz der Kassa mitten im Auftrag: ganz oder gar nicht.
- Ein fremdes Gerät, ein entferntes Handgerät, eine aufgezeichnete Nachricht: nichts wird gebucht. Die Punkte aus 5.8 je mit einem Test, der vorher scheitert.
- Beleg: bei jedem der drei Werte von "Kundenbon" bekommt jeder Bon vom Handgerät einen Druck oder ein festgehaltenes "digital", auch wenn die Verbindung gleich nach dem Buchen abreißt.
- Ohne Handgerät und bei "Imbiss": Bon, Küchenbon und Abschluss wie in 1.17.0.
- Telefon 360 x 640 dp mit Schrift 1,3 in fünf Sprachen: nichts läuft über, die Haupttaste ist immer sichtbar, das Rückgeld ist immer ganz zu lesen.
- An echten Geräten (nur Niko): Tisch am Telefon bar kassieren, alles und getrennt; WLAN aus mitten im Abschließen; Beleg mit dem Telefon eines Gastes scannen.

## 9. Was Claude festgelegt hat (Niko kann widersprechen)

1. 4b-2 ist geteilt: zuerst bar (1.18.0), dann Karte (1.19.0).
2. Der Bon entsteht immer an der Hauptkassa. Ohne Verbindung wird am Tisch nicht kassiert.
3. Bei Zahlungen vom Handgerät bleibt die Lade zu.
4. Der Beleg am Tisch folgt der Einstellung "Kundenbon" der Kassa. Es gibt keine eigene Einstellung für Handgeräte.
5. Am Handgerät gibt es keinen Rabatt, keinen Gutschein, kein Pfand zurück, kein "Teil bar, Rest Karte", keine Rechnung an Firma.
6. Kassieren darf, wer den Tisch öffnen darf.
7. Bei "Digital, Druck auf Wunsch" druckt die Kassa den Bon, wenn der QR-Code am Handgerät nach fünf Sekunden nicht da ist.
8. Für die Karte hängt der Leser am Handgerät, nicht an der Kassa (4b-2b).
9. Der Schutz gegen Störer im WLAN kommt vor dem Kassieren.

## 10. Offen (Fragen an Niko)

1. Nimmt jedes Handgerät Karte, oder teilen sich die Kellner einen Leser? Davon hängt ab, wie viele Leser ein Betrieb braucht.
2. Legen die Kellner bei den Betrieben, die du im Auge hast, das Bargeld gleich in die Lade oder tragen sie es in der Geldtasche bis zum Schluss? Für die Lade bräuchte die Kassa eine Taste "Lade öffnen" (wer darf sie tippen?). Für die Geldtasche fehlt vielleicht noch Wechselgeld am Beginn (Frage aus 4a).
3. Soll der Kellner am Handgerät Rabatt geben oder einen Gutschein einlösen können? Heute nur an der Kassa.
4. Die Fragen aus 4b-1 sind noch offen: Welches Handgerät willst du verkaufen (mit eingebautem Drucker)? Hast du ein Android-Telefon zum Testen?
