# Prüfliste: Mehrere Kellner an einer Kassa (Stufe 4a, Version 1.16.0)

Diese Liste ist zum Abhaken am echten Tablet und am Bondrucker. Bei jedem Punkt steht, was du tun sollst und was du sehen solltest. Wenn etwas anders aussieht oder nicht geht: Punkt offen lassen und kurz dazuschreiben, was passiert ist. Ein Foto vom Bildschirm oder vom Zettel hilft.

**Reihenfolge beim Ausrollen: zuerst der Server, dann das Tablet.** Der Server bekommt einen neuen Schritt (0009) für den Eintrag "Übergeben" im Protokoll einer Bestellung. Ein alter Server lehnt diesen Eintrag ab. Am Tablet fehlt dann nichts, aber der Server hat die Übergabe nicht im Protokoll. Spiel also zuerst den Server ein und lade danach die neue Version aufs Tablet.

Was neu ist:

- **Tisch übergeben:** Jede Bestellung gehört einer Person (der, die sie geöffnet hat). Unter "Mehr" gibst du den Tisch mit einem Tipp an eine andere Person weiter. "Rückgängig" nimmt es zurück.
- **Nur wer zuständig ist:** Eine neue Einstellung. Dann öffnet jede Person nur ihre eigenen Tische. Der Chef öffnet immer alle.
- **Filter "Alle" und "Meine":** Über den Tischen blendet "Meine" die Tische der anderen ab.
- **Nach jeder Bestellung abmelden:** Eine neue Einstellung. Nach "Bestellen" und nach dem Kassieren fragt die Kassa wieder nach der PIN.
- **Abrechnung je Person:** Jede Person sieht, was sie heute kassiert hat und wie viel Bargeld sie abgeben muss. Der Chef sieht alle. Die Abrechnung lässt sich am Bondrucker ausdrucken.

Wer nichts einstellt, merkt kaum etwas. Alle drei neuen Einstellungen stehen nach dem Update auf dem Stand von 1.15.0. Neu zu sehen sind nur die Karte "Mitarbeiter" in den Einstellungen, die Taste "Meine Abrechnung" unter "Bons", die Zeile "Tisch übergeben" unter "Mehr" (wenn es eine zweite Person gibt), die Tasten "Alle" und "Meine" (wenn Tische von zwei Personen offen sind) und die Karte "Mitarbeiter heute" im Abschluss (wenn außer dem Chef noch jemand kassiert hat oder Tische offen hat). Bei "Imbiss" ist nichts anders.

**Wichtig: Teil I ist ein echter Tagesabschluss.** Mach die Teile A bis H in dieser Reihenfolge, zum Beispiel am Vormittag. Teil I machst du zuletzt, am Ende desselben Tages, wenn du sowieso abschließen würdest.

Wichtig zum Test:

- Mach den Test am besten außerhalb der Öffnungszeit. Stornos sind erlaubt.
- Du brauchst zwei Personen an der Kassa: dich als Chef und eine zweite Person. In dieser Liste heißt sie "Anna". Die PIN von Anna legst du in Teil B fest.
- Für die Einstellungen musst du als Chef angemeldet sein. Zum Wechseln der Person tippst du oben rechts auf den Namen. Die Kassa fragt dann nach der PIN.
- Die Kassa muss auf "Restaurant" stehen (Einstellungen, Karte "Art der Kassa").
- Bezahle bei jedem Punkt bar, wenn nichts anderes dasteht. Dann musst du nichts zurückbuchen.
- Wo "Tisch 1", "Tisch 2" steht, nimm irgendeinen freien Tisch. Die Speisen und Getränke sind nur Beispiele.
- Die Abrechnung am Bondrucker druckt immer Deutsch, auch wenn die Bedienung eine andere Sprache hat.

Du brauchst: das Tablet mit der Kassa (Version 1.15.0 ist installiert, das Tablet ist mit dem Server gekoppelt), die neue Version zum Laden (bekommst du von mir), den Bondrucker mit Papier, einen Computer mit Browser für Teil B, WLAN.

## A. Update von 1.15.0: nichts ist anders

Der Server ist beim Test schon neu. In diesem Teil gibt es nur dich als Person. Hast du schon eine zweite Person angelegt, steht unter "Mehr" auch jetzt schon die Zeile "Tisch übergeben". Das ist dann richtig.

- [ ] Die neue Version am Tablet laden und antippen. Android fragt, ob die App aktualisiert werden soll: ja.
  Die Kassa startet wie vorher. Bons, Artikel, Preise, Einstellungen und offene Bestellungen sind noch da. Jede offene Bestellung gehört der Person, die sie geöffnet hat.
- [ ] Einstellungen öffnen (Regler-Symbol oben rechts) und ganz nach unten sehen.
  Unten steht "Kassa Version 1.16.0".
- [ ] Steht die Kassa auf "Imbiss", tippe in der Karte "Art der Kassa" auf "Restaurant". Dann die neue Karte "Mitarbeiter" ansehen. Sie steht unter der Karte "Räume".
  In der Karte steht die Frage "Wer darf einen besetzten Tisch öffnen?" mit den zwei Tasten "Alle" und "Nur wer zuständig ist". "Alle" ist gewählt. Darunter stehen die zwei Schalter "Nach jeder Bestellung abmelden" und "Trinkgeld über Karte wird bar ausbezahlt". Beide sind aus. Jede Taste und jeder Schalter ist groß genug zum Tippen.
- [ ] Zur Kassa gehen. "Tisch 1" öffnen, einen Artikel bonieren, "Bestellen" tippen.
  Es kommt keine Meldung, und du bleibst angemeldet. Der Küchenbon kommt wie vorher (wenn er an ist).
- [ ] "Tisch 1" wieder öffnen und unten "Mehr" tippen.
  Es stehen dieselben Tasten da wie vorher ("Zwischenrechnung" nur mit Bondrucker, und "Tisch wechseln"). Es gibt keine Zeile "Tisch übergeben", denn es gibt keine zweite Person. Geh mit "Zurück" im Blatt zur Bestellung zurück.
- [ ] "Zahlen", "Alles", bar bezahlen, "Abschließen" und dann "Fertig" tippen.
  Alles wie immer: Der Kundenbon kommt, die Lade springt auf, die Kassa bleibt angemeldet. "Tisch 1" ist wieder frei.
- [ ] "Bons" öffnen.
  Der Bon ist so wie immer. Neu ist nur die Taste "Meine Abrechnung" mit einem Symbol. Sie steht oben im Kopf, bei den Bons und auch beim Reiter "Bestellungen", jedes Mal an demselben Platz. Am Tablet steht sie in einer eigenen Zeile über den Reitern und dem Tag. Nur auf einem sehr breiten Bildschirm steht sie am Ende derselben Zeile.
- [ ] "Abschluss" öffnen und ansehen (nicht abschließen). Fragt die Kassa im Abschluss nach dem Wechselgeld vom Morgen, gib einen Betrag ein und tippe "Wechselgeld speichern".
  Alles wie bisher. Die Karte "Mitarbeiter heute" steht nicht da, solange nur du kassiert hast.

## B. Tisch übergeben

Vorher: Die Kassa steht auf "Restaurant", du bist als Chef angemeldet, nichts ist offen.

- [ ] Am Computer in der Verwaltung die Seite "Mitarbeiter" öffnen und "Mitarbeiter anlegen" klicken. Als Name "Anna" eintragen, die Rolle "Mitarbeiter" wählen, eine PIN mit vier Ziffern festlegen (merk sie dir) und "Anlegen" klicken.
  Anna steht in der Liste.
- [ ] Am Tablet in den Einstellungen in der Karte "Server" "Jetzt abgleichen" tippen.
  Der Abgleich läuft durch. Anna kann sich jetzt mit ihrer PIN anmelden.
- [ ] "Tisch 1" öffnen, zwei Artikel bonieren, "Bestellen" tippen. "Tisch 1" wieder öffnen und "Mehr" tippen.
  Unter "Tisch wechseln" steht neu die Zeile "Tisch übergeben". Sie ist groß genug zum Tippen.
- [ ] "Tisch übergeben" tippen.
  Ein Blatt "Tisch übergeben" kommt. Es zeigt die anderen Personen als große Tasten, mit einem Kreis mit dem ersten Buchstaben und dem Namen. "Anna" steht da. Du selbst stehst nicht in der Liste, denn der Tisch gehört dir. Oben steht "Zurück".
- [ ] "Zurück" tippen.
  Du bist wieder bei "Mehr". Nichts hat sich geändert.
- [ ] Noch einmal "Tisch übergeben" und dann "Anna" tippen.
  Das Blatt geht zu, die Kassa zeigt die Übersicht der Tische. Unten steht "Tisch 1 gehört jetzt Anna." mit der Taste "Rückgängig". Die Meldung bleibt etwa sieben Sekunden. An der Kachel "Tisch 1" steht jetzt der Name "Anna". Es druckt nichts.
- [ ] Gleich "Rückgängig" tippen.
  Die Meldung geht weg. An der Kachel "Tisch 1" steht wieder dein Name.
- [ ] "Tisch 1" noch einmal an Anna übergeben (Mehr, Tisch übergeben, "Anna") und diesmal die Meldung weggehen lassen.
  "Tisch 1" gehört Anna.
- [ ] Theke: "Neue Bestellung Theke" tippen, einen Artikel bonieren, "Bestellen" tippen, die Bestellung wieder öffnen und "Mehr" tippen.
  Die Zeile heißt hier "Bestellung übergeben" statt "Tisch übergeben". Geh mit "Zurück" zur Bestellung und weiter zur Übersicht. "Theke 1" bleibt bei dir.
- [ ] Mit Entwurf: "Tisch 2" öffnen, einen Artikel bonieren, "Bestellen" tippen. Wieder öffnen, noch einen Artikel bonieren, aber nicht "Bestellen" tippen, sondern "Mehr".
  Die Zeile "Tisch übergeben" steht trotzdem da. Tippe sie und übergib "Tisch 2" an Anna.
- [ ] Melde dich ab (oben rechts auf deinen Namen tippen) und mit Annas PIN an. "Tisch 2" öffnen.
  Der Artikel, den du noch nicht bestellt hattest, steht bei Anna unter "Neu". Er ging mit. Tippe "Bestellen". Die Kassa meldet nicht ab.
- [ ] Als Anna "Tisch 2" wieder öffnen, "Mehr" und "Tisch übergeben" tippen.
  Im Blatt steht der Chef, also du. Unter deinem Namen steht klein "Chef-Rechte". Anna selbst steht nicht in der Liste.
- [ ] Deinen Namen tippen.
  Die Kassa geht zur Übersicht. Unten steht "Tisch 2 gehört jetzt" und dein Name. "Tisch 2" gehört wieder dir. Melde Anna ab und dich wieder an.
- [ ] "Bons" und dort den Reiter "Bestellungen" öffnen. Die Bestellung von "Tisch 2" antippen und das Protokoll ansehen.
  Im Protokoll stehen die Einträge "Übergeben von" (dein Name) "an Anna" und "Übergeben von Anna an" (dein Name). Zu jedem gehören die Uhrzeit und der Name der Person, die getippt hat.

Offen nach Teil B: "Tisch 1" (Anna), "Tisch 2" (du), "Theke 1" (du).

## C. Nur eigene Tische

Vorher: Du bist als Chef angemeldet. "Tisch 1" gehört Anna, "Tisch 2" und "Theke 1" gehören dir.

- [ ] In den Einstellungen in der Karte "Mitarbeiter" auf "Nur wer zuständig ist" tippen.
  Die Taste ist gewählt, "Alle" nicht mehr. Die Wahl ist sofort gespeichert.
- [ ] Melde dich ab und als Anna an. In der Übersicht auf "Tisch 2" (der Tisch von dir) tippen.
  Er öffnet nicht. Unten steht kurz "Tisch 2 gehört" und dein Name, mit einem Warnzeichen. Die Kachel sieht aus wie vorher.
- [ ] Auf "Theke 1" tippen.
  Auch sie öffnet nicht. Es steht kurz "Theke 1 gehört" und dein Name.
- [ ] Auf "Tisch 1" tippen.
  Annas eigener Tisch öffnet wie immer. Geh zur Übersicht zurück.
- [ ] Einen freien Tisch öffnen ("Tisch 3"), einen Artikel bonieren und "Bestellen" tippen.
  Freie Tische öffnet jede Person. "Tisch 3" gehört jetzt Anna.
- [ ] Als Anna "Tisch 3" öffnen, "Mehr" und "Tisch wechseln" tippen.
  Es stehen nur freie Tische da. Kein besetzter Tisch ist dabei. Geh zurück, ohne zu wechseln.
- [ ] Melde Anna ab und dich wieder an. Tippe auf "Tisch 1" (den Tisch von Anna).
  Als Chef öffnest du jeden Tisch. Geh zur Übersicht zurück.
- [ ] Hast du Räume und einen Tischplan: Als Anna einen fremden besetzten Tisch im Plan antippen.
  Es gilt dieselbe Regel: Er öffnet nicht, und es steht kurz der Hinweis "gehört".
- [ ] Melde dich ab und wieder als Chef an. Tippe in den Einstellungen in der Karte "Mitarbeiter" wieder auf "Alle". Melde dich als Anna an und tippe "Tisch 2" an.
  Er öffnet wie vorher. Geh zur Übersicht und melde dich wieder als Chef an.

Offen nach Teil C: "Tisch 1" (Anna), "Tisch 3" (Anna), "Tisch 2" (du), "Theke 1" (du).

## D. Filter "Alle" und "Meine"

Vorher: Du bist als Chef angemeldet, die Einstellung steht auf "Alle", und Tische von beiden Personen sind offen.

- [ ] Die Übersicht "Tische" ansehen.
  Über den Tischen stehen die zwei Tasten "Alle" und "Meine". "Alle" ist gewählt. Mit Räumen stehen sie in der Reihe der Räume, ohne Räume rechts oben. Alle Tische sehen aus wie sonst.
- [ ] "Meine" tippen.
  "Tisch 1" und "Tisch 3" (Annas Tische) sind abgeblendet. "Tisch 2" und "Theke 1" und die freien Tische sehen aus wie vorher. Haben die Räume eine kleine Zahl an der Taste, zählt sie jetzt nur deine Tische.
- [ ] Auf einen abgeblendeten Tisch tippen.
  Er öffnet trotzdem, denn abgeblendet heißt nicht gesperrt. Mit "Alle" in den Einstellungen darf jede Person öffnen. Geh zur Übersicht zurück.
- [ ] Melde dich ab und als Anna an.
  Es steht wieder "Alle". Die Wahl gilt nur für die Person, die sich angemeldet hat. Tippe "Meine": Jetzt sind "Tisch 2" und "Theke 1" abgeblendet. Tippe wieder "Alle" und melde dich als Chef an.
- [ ] Gib "Tisch 1" und "Tisch 3" an dich (Mehr, Tisch übergeben, dein Name), sodass alle offenen Tische dir gehören. Die Übersicht ansehen.
  Die Tasten "Alle" und "Meine" sind weg und nichts ist abgeblendet. Sie stehen nur da, wenn Tische von mindestens zwei Personen offen sind.
- [ ] Gib "Tisch 1" wieder an Anna (Mehr, Tisch übergeben, "Anna"), damit beide Personen Tische haben.
  Die Tasten sind wieder da.

Offen nach Teil D: "Tisch 1" (Anna), "Tisch 2", "Tisch 3" und "Theke 1" (du).

## E. Abmelden nach dem Bonieren

Vorher: Du bist als Chef angemeldet. Offen sind "Tisch 1" (Anna), "Tisch 2", "Tisch 3" und "Theke 1" (du).

- [ ] In den Einstellungen in der Karte "Mitarbeiter" den Schalter "Nach jeder Bestellung abmelden" einschalten.
  Der Schalter ist an. Darunter steht klein "Nach dem Bestellen und nach dem Kassieren fragt die Kassa wieder nach der PIN."
- [ ] Zur Kassa gehen, "Tisch 4" öffnen, einen Artikel bonieren und "Bestellen" tippen.
  Sofort steht die PIN-Eingabe da ("PIN eingeben"). Es gibt keine Meldung dazu. Der Küchenbon kommt trotzdem (wenn er an ist). Scheitert er, steht "Küchenbon fehlt" in der Übersicht wie immer.
- [ ] Mit Annas PIN anmelden.
  Du siehst die Übersicht der Tische, nicht eine Bestellung.
- [ ] Als Anna "Tisch 1" öffnen, einen Artikel bonieren, aber nicht "Bestellen" tippen, sondern oben links auf "Tische".
  Anna bleibt angemeldet. Abgemeldet wird nur nach "Bestellen" und nach dem Kassieren.
- [ ] "Tisch 1" wieder öffnen, "Mehr" und "Zwischenrechnung" tippen (nur mit Bondrucker). Danach "Mehr" und "Tisch wechseln" tippen und das Blatt ohne zu wechseln verlassen.
  Der Zettel kommt, und Anna bleibt angemeldet. Auch "Tisch wechseln" und "Tisch übergeben" melden nicht ab.
- [ ] "Zahlen" tippen, "Getrennt" wählen, ein Stück nach rechts legen, "Weiter" tippen, bar bezahlen und "Abschließen" tippen.
  Es steht "Nächste Rechnung". Tippe sie, und dann "Zurück". Die Bestellung steht da, Anna ist angemeldet, denn sie ist nur zum Teil bezahlt.
- [ ] Zahl den Rest: "Zahlen", "Alles", bar bezahlen, einen Betrag über dem Preis als "Gegeben" wählen und "Abschließen" tippen.
  Der Bildschirm mit dem Rückgeld steht da. Anna ist noch angemeldet.
- [ ] Auf diesem Bildschirm "Fertig" tippen.
  Jetzt steht die PIN-Eingabe da. Erst das Schließen des Bildschirms meldet ab, wenn alles bezahlt ist. Melde dich als Chef an: Du siehst die Übersicht.
- [ ] Nur wenn der Schalter an ist (Restaurant): In der Übersicht "Sofort kassieren" tippen, einen Artikel bonieren, bar bezahlen und "Abschließen" tippen.
  Der Bildschirm mit dem Rückgeld steht da, du bist noch angemeldet. Tippe "Nächster Kunde": Jetzt steht die PIN-Eingabe da. Melde dich als Chef an. Bei "Imbiss" bleibt es nach "Nächster Kunde" ohne Abmelden (Teil H).
- [ ] Nur wenn du es sicher kannst (zum Beispiel Kartenterminal aus): Eine Karte zahlen lassen, die nicht klappt.
  Bei einer abgelehnten oder unklaren Kartenzahlung steht keine PIN-Eingabe. Du bleibst angemeldet. Sonst lass diesen Punkt aus, er ist in den Tests geprüft.
- [ ] Schalte den Schalter "Nach jeder Bestellung abmelden" wieder aus.
  Nach "Bestellen" bleibst du angemeldet wie in Teil A.

Offen nach Teil E: "Tisch 2", "Tisch 3", "Tisch 4" und "Theke 1" (du). "Tisch 1" ist bezahlt: Anna hat zwei Bons.

## F. Abrechnung

Vorher: Du bist als Chef angemeldet. Die Einstellung "Trinkgeld über Karte wird bar ausbezahlt" ist aus.

- [ ] "Tisch 2" bar bezahlen ("Zahlen", "Alles", "Abschließen", "Fertig"). Dann "Tisch 3" an Anna übergeben (Mehr, Tisch übergeben, "Anna").
  Du hast zwei Bons ("Tisch 1" aus Teil A und "Tisch 2") und zwei offene Tische ("Tisch 4" und "Theke 1"). Anna hat zwei Bons und einen offenen Tisch ("Tisch 3").
- [ ] Als Anna anmelden, "Bons" öffnen und "Meine Abrechnung" tippen.
  Ein hohes Blatt "Abrechnung" kommt. Unter dem Titel stehen "Anna" und der Tag. Es gibt die Zeilen "Bons", "Bar", "Karte" und "Gutschein".
- [ ] Im selben Blatt die übrigen Zeilen ansehen.
  Es folgen "Zusammen" (fett) und "Trinkgeld über Karte". Dazu die Zeile "Noch offen" mit der Zahl der Tische und der Summe. Ganz unten fest steht "Bar abzugeben" mit dem Betrag groß. Die Zeile "Storniert" steht noch nicht da, denn es wurde nichts storniert. Eine Taste "Alle übergeben" ist bei Anna da, wenn es eine zweite Person gibt.
- [ ] Vergleiche die Zahlen mit dem, was Anna kassiert hat.
  "Bar" ist die Summe ihrer Barzahlungen, "Zusammen" ist Bar plus Karte plus Gutschein. "Bar abzugeben" ist gleich "Bar", denn der Schalter für das Trinkgeld ist aus. Der Betrag steht nie unter 0,00 €.
- [ ] Das Blatt mit dem Pfeil oben links schließen. Melde Anna ab und dich an. Öffne "Bons", den Reiter "Bestellungen", und tippe dort "Meine Abrechnung".
  Es ist deine Abrechnung mit deinem Namen. Die Taste steht in beiden Reitern an demselben Platz, der Kopf springt beim Wechseln nicht.
- [ ] Im Blatt die Zeile "Noch offen" ansehen und darunter "Alle übergeben" tippen.
  Ein Blatt "Alle übergeben" kommt mit den anderen Personen. Du stehst nicht in der Liste. Tippe "Anna".
  Die Kassa sagt unten "2 Tische gehören jetzt Anna." mit "Rückgängig". Im Blatt steht keine Zeile "Noch offen" mehr, denn bei dir ist nichts mehr offen.
- [ ] "Rückgängig" tippen.
  "Tisch 4" und "Theke 1" gehören wieder dir. Im Blatt steht die Zeile "Noch offen" wieder da.
- [ ] Storno: Das Blatt schließen. Unter "Bons" einen Bon von Anna öffnen, "Stornieren" tippen und "Ja, stornieren" wählen (als Chef). Nimm einen Bon von "Tisch 1". In der Frage steht "Die Zeilen stehen danach wieder offen an Tisch 1." (steht "Tisch 1" nicht mehr frei da, steht dort der Satz zur Theke).
  Der Bon ist storniert. Der Tisch steht wieder offen, und er gehört Anna.
- [ ] Anna anmelden und "Meine Abrechnung" öffnen.
  Der Storno zieht bei Anna ab, nicht bei dir. "Bons", "Bar" und "Zusammen" sind kleiner. Neu steht die Zeile "Storniert" mit der Zahl der Bons und der Summe, nur zur Auskunft (abgezogen ist es oben schon). "Noch offen" zählt den wieder geöffneten Tisch mit.
- [ ] Hast du am Test eine Kartenzahlung mit Trinkgeld gemacht: Schalte als Chef in den Einstellungen "Trinkgeld über Karte wird bar ausbezahlt" ein und öffne die Abrechnung der Person noch einmal.
  "Bar abzugeben" ist Bar minus das Trinkgeld über Karte. Es steht nie unter 0,00 €. Ist das Trinkgeld höher als die Bar-Einnahmen, steht "Bar abzugeben 0,00 €". Darunter steht "Du bekommst noch" und der Betrag und "Trinkgeld." Schaust du als Chef in die Abrechnung von Anna, steht dort "Anna bekommt noch" und der Betrag und "Trinkgeld." Schalte den Schalter danach wieder aus.
- [ ] Zahlst du Anna das Trinkgeld über Karte bar aus, buche das wie in 1.15.0 als Entnahme aus der Lade: "Abschluss" öffnen, "Bargeld entnehmen" tippen, den Betrag eingeben, als Grund "Trinkgeld" wählen und "Entnahme speichern" tippen.
  Die Entnahme steht im Abschluss bei den Bewegungen der Lade. Der Schalter bucht selbst nichts; ohne die Entnahme stimmt der erwartete Betrag der Lade beim Abschluss nicht.
- [ ] Als Chef "Abschluss" öffnen und ansehen.
  Über den offenen Bestellungen steht die Karte "Mitarbeiter heute". Je Person steht eine Zeile mit dem Namen und dem Betrag "Zusammen". Ein Tipp auf eine Zeile öffnet dasselbe Blatt "Abrechnung" für diese Person. Die Beträge für Bar und Karte von dir und Anna zusammen sind gleich den Beträgen im Abschluss. Schließ das Blatt.

Offen nach Teil F: "Tisch 3" und der wieder geöffnete Tisch (Anna), "Tisch 4" und "Theke 1" (du).

## G. Abrechnung drucken

Der erste echte Ausdruck. Sieh genau hin, die Prüfung vorher war nur am Bildschirm.

- [ ] Als Chef im Abschluss die Zeile "Anna" tippen und im Blatt "Abrechnung" unten die Taste "Drucken" suchen.
  Sie steht da, weil ein Bondrucker eingerichtet ist. Ohne Bondrucker gibt es die Taste nicht.
- [ ] "Drucken" tippen.
  Am Bondrucker kommt ein Zettel. Die Kassa sagt unten kurz "Abrechnung gedruckt." Die Lade bleibt zu.
- [ ] Den Zettel von oben nach unten ansehen.
  Oben stehen der Name des Betriebs, "ABRECHNUNG" und der Name "Anna". Dann "Geschäftstag:" mit Wochentag und Datum und "Gedruckt:" mit Datum und Uhrzeit. Danach stehen die Zeilen "Bons", "Bar", "Karte", "Gutschein", "Zusammen", "Trinkgeld über Karte", wenn es sie gibt "Storniert" und "Noch offen", dann ein Strich. Dann kommt "Bar abzugeben" in doppelter Höhe, noch ein Strich und ganz unten "Kein Beleg."
- [ ] Die Zahlen auf dem Zettel mit dem Bildschirm vergleichen.
  Sie sind gleich. Ist Trinkgeld offen (Schalter an, Trinkgeld höher als Bar), steht unter "Bar abzugeben" der Satz "Anna bekommt noch" mit dem Betrag.
- [ ] Sieh dir besonders an: Namen mit Umlauten (ä, ö, ü, ß), lange Namen, große Beträge.
  Nichts ist abgeschnitten, die Umlaute sind richtig, die Beträge stehen rechts untereinander. Mach ein Foto, wenn etwas schief aussieht.
- [ ] Stell die Sprache der Bedienung auf Englisch (Einstellungen, Karte "Sprache") und drucke noch einmal.
  Der Zettel bleibt Deutsch. Stell die Sprache danach wieder zurück.
- [ ] "Bons" öffnen.
  Die Abrechnung steht dort nicht. Sie ist kein Bon und hat keine Nummer, keine Signatur und keinen QR-Code. Sie steht auch nicht im Protokoll einer Bestellung.
- [ ] Schalte den Bondrucker aus und tippe "Drucken".
  Statt "Abrechnung gedruckt." steht der Hinweis zum Drucker. Schalte den Drucker wieder ein und tippe noch einmal "Drucken": Jetzt kommt der Zettel.

## H. Imbiss: nichts neu

Vorher: Zahl alle offenen Tische und die Theke bar (oder storniere sie), damit nichts mehr offen ist. Sonst lässt sich die Art der Kassa nicht ändern.

- [ ] In der Karte "Mitarbeiter" den Schalter "Nach jeder Bestellung abmelden" einschalten. Dann in der Karte "Art der Kassa" auf "Imbiss" tippen.
  Die Karte "Mitarbeiter" ist weg.
- [ ] Zur Kassa gehen. Einen Artikel bonieren, bar bezahlen, "Abschließen" und "Nächster Kunde" tippen.
  Alles wie in 1.15.0. Du bleibst angemeldet, denn im Imbiss gilt der Schalter nie. Es gibt keine Tischübersicht, keine Zeile "Tisch übergeben" und keine Tasten "Alle" und "Meine".
- [ ] "Bons" und "Abschluss" öffnen.
  Unter "Bons" gibt es keine Taste "Meine Abrechnung". Im Abschluss steht keine Karte "Mitarbeiter heute".
- [ ] Zurück auf "Restaurant" stellen und den Schalter "Nach jeder Bestellung abmelden" wieder ausschalten.
  Die Karte "Mitarbeiter" ist wieder da, mit den Einstellungen, die du zuletzt gewählt hast.

## I. Tagesabschluss (zuletzt, am Ende des Testtags)

- [ ] "Tische" ansehen. Ist noch ein Tisch besetzt, gib ihn an dich (oder lass ihn bei Anna) und bezahl ihn bar ("Zahlen", "Alles", "Abschließen", "Fertig").
  Kein Tisch ist besetzt. Alle Tische und die Theke sind bezahlt.
- [ ] "Abschluss" öffnen. Fragt die Kassa zuerst nach dem Wechselgeld vom Morgen ("Wie viel Wechselgeld war am Morgen in der Lade?"), gib den Betrag ein und tippe "Wechselgeld speichern".
  Es steht "Schritt 1 von 2" mit dem Soll, dem Feld "Gezählt" und der Taste "Weiter". Die Karte "Mitarbeiter heute" steht noch über den offenen Bestellungen, damit du vor dem Abschließen drucken kannst.
- [ ] Zähl das Geld in der Lade, tippe den Betrag ein und tippe "Weiter".
  Es steht "Schritt 2 von 2" mit der Frage "Wie viel bleibt als Wechselgeld in der Lade?" und der Taste "Tag abschließen".
- [ ] Tippe ein, wie viel Wechselgeld in der Lade bleibt, und tippe "Tag abschließen".
  Es steht "Tag abgeschlossen" und "Der Tag ist abgeschlossen." Die Beträge stimmen wie ohne Stufe 4a: Die Summen der Personen ergeben die Beträge für Bar und Karte des Abschlusses.
- [ ] "Bons" öffnen und "Meine Abrechnung" tippen.
  Das Blatt zeigt den neuen Tag, alles bei null. Die Abrechnung eines abgeschlossenen Tages gibt es am Tablet nicht mehr. Der Tagesbericht hat das Trinkgeld je Person wie bisher.
- [ ] Die Bons des Tages ansehen.
  Sie sind in der Form wie vorher. Am Bon steht weiter, wer kassiert hat. Der Küchenbon und der Kundenbon sind in der Form von 1.15.0.

Offen nach Teil I: nichts.

## Nur durch Tests geprüft, am Tablet nicht zu sehen

- "Tisch übergeben" ist abgeblendet mit dem Satz "Kartenzahlung offen.", solange an der Bestellung eine Kartenzahlung hängt. "Alle übergeben" lässt solche Bestellungen aus und sagt es.
- Gibt es die zuständige Person nicht mehr (in der Verwaltung gelöscht), darf jede angemeldete Person den Tisch öffnen und übergeben, auch bei "Nur wer zuständig ist".
- Die Zeile "Küchenbon fehlt" über der Übersicht zeigt bei "Nur wer zuständig ist" auch fremde Bestellungen. Sie öffnet keine.
- "Rückgängig", nachdem der Tisch inzwischen bezahlt oder weitergegeben wurde: Der Tisch bleibt, wie er ist.
- Abmelden nie mitten in der Zahlung: Bei einer unklaren Kartenzahlung, einer abgelehnten Karte, einer Runde, die sich nicht speichern ließ, und einem Absturz zwischen Zahlung und Abmelden bleibt es, wie es war.
- Ein neues Tablet an einem alten Server: Der Eintrag "Übergeben" wird abgelehnt und gilt als erledigt. Am Tablet fehlt nichts.
- Die Karte "Mitarbeiter heute" hat nur Zeilen für Personen mit Bons, Trinkgeld oder offenen Tischen. Hat außer dem Chef niemand etwas, steht die Karte nicht da. Ein Mitarbeiter sieht die Karte nicht und kommt nicht in die Abrechnung eines anderen.
- Die Summe der Abrechnungen aller Personen ist je Zahlungsart gleich dem Tagesabschluss, auch bei vielen zufälligen Bons, Stornos, Gutscheinen und Pfand zurück.
- Ein Storno zieht bei der Person des ursprünglichen Bons ab, auch wenn ein anderer storniert oder der Bon von gestern ist.
- Die fünf Sprachen, Arabisch und 1024 x 600 mit großer Schrift: nichts läuft über.

## Am Ende

Das sind nur Einstellungen.

- [ ] In der Karte "Mitarbeiter" "Wer darf einen besetzten Tisch öffnen?" so stellen, wie du es im Betrieb willst. Ebenso "Nach jeder Bestellung abmelden" und "Trinkgeld über Karte wird bar ausbezahlt".
- [ ] Die Frage zum Trinkgeld an dich: Zahlt ihr das Trinkgeld über Karte am Abend bar aus? Davon hängt ab, wie der Schalter stehen soll. Nach dem Update ist er aus.
- [ ] Zwei weitere Fragen an dich: Arbeiten die Kellner mit eigener Geldtasche oder mit einer gemeinsamen Lade? Reicht "Mitarbeiter" und "Chef", oder braucht ihr eine dritte Rolle (zum Beispiel Schichtleitung)?
