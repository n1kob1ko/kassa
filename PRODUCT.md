# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Stack

delegated: Niko hat die Technik ausdrücklich abgegeben ("ob Software oder App, weiß ich selbst nicht"). Entschieden wurde gemeinsam: App für Tablets und Kassengeräte plus Verwaltung im Browser. Die App startet auf Android, derselbe Code soll später auch auf iPad und Windows laufen können. Das konkrete Framework wird im Entwurfsdokument festgelegt.

## Users

- **Kassierende im Imbiss oder am Stand** (zum Beispiel Kebabstand). Sie stehen an der Theke, haben oft fettige oder nasse Hände, Kunden warten in der Schlange. Ihr Job: Bestellung antippen, bar oder Karte kassieren, Bon drucken, nächster Kunde.
- **Kellnerinnen und Kellner in großen Restaurants** (spätere Ausbaustufe). Mehrere Geräte, Tische, Stationen wie Küche und Bar.
- **Betreiber des Lokals.** Pflegt Artikel und Preise und sieht Umsätze, meist am PC im Browser.
- **Kunde an der Theke.** Sieht auf der Kundenanzeige, was boniert wurde, und den Gesamtpreis.

## Product Purpose

Kassa ist ein Kassensystem für die Gastronomie in Österreich, das Niko als Produkt an viele unterschiedliche Betriebe verkauft, vom Imbiss bis zum großen Restaurant. Erfolg heißt: Ein Imbiss boniert schneller und mit weniger Geräten als mit seiner alten Windows-Kassa, und derselbe Kern trägt später auch ein Restaurant mit Kellnern und Stationen.

## Positioning

Kartenzahlung in einem Schritt. Der Betrag geht von der Kassa direkt ans SumUp-Terminal, die Bestätigung kommt zurück, der Bon druckt von selbst. Der erste Pilotbetrieb braucht dafür heute ein Extra-Handy, tippt den Betrag doppelt ein und drückt danach in der Windows-Kassa noch einmal auf Kartenzahlung.

## Operating Context

- Theke mit Tablet auf Ständer oder Kassengerät mit zwei Bildschirmen, Bondrucker, Geldlade am Bondrucker, SumUp-Terminal.
- Ablauf Imbiss: Kunde bestellt, es wird boniert, dann bar oder Karte. Bei Barzahlung druckt der Bon und die Geldlade springt auf.
- Internet kann ausfallen. Bar bonieren muss dann weiter funktionieren.
- Österreich: Registrierkassenpflicht nach RKSV (Signatur, Datenerfassungsprotokoll, QR-Code am Beleg).

## Capabilities and Constraints

Version 1 (Imbiss-Modus), mit Niko abgestimmt:

- Artikel als große Tasten, sortiert nach Kategorien
- Extras und Sonderwünsche per Schalter, nie per Tastatur (zum Beispiel "ohne Zwiebel", "extra Käse")
- Auswahlgruppen pro Artikel für Menüs, Beilagenwahl und Baukasten-Artikel wie Bowls oder Sandwiches (zum Beispiel "Beilage, genau 1" oder "Toppings, bis zu 4"). Eine Auswahl wird einmal als Vorlage angelegt und hängt an vielen Artikeln, mit Vorgabe (zum Beispiel Größe Normal) und Aufpreisen pro Option
- Pfand pro Artikel, am Bon getrennt ausgewiesen
- Kennzeichen auf der Taste (zum Beispiel VEGAN, SCHARF) und Stückangaben beim Preis
- Menge ändern, Position löschen, Storno
- Bezahlen bar mit Rückgeldanzeige oder mit Karte über SumUp
- Bon drucken, Geldlade öffnet bei Barzahlung. Die Geldlade ist pro Kassa in den Einstellungen abschaltbar (Betriebe ohne Platz für eine Lade): dann kein Öffnen-Signal, das Bargeld wird beim Tagesabschluss trotzdem gezählt
- Tagesabschluss
- Zuschaltbare Kundenanzeige (zweites Gerät oder eingebauter zweiter Bildschirm)
- Verwaltung im Browser für Artikel, Preise und Umsätze
- Eigenes Konto pro Betrieb, Mitarbeiter melden sich mit PIN an

Ab 1.11.0 (Stufe 1a "Zahlen") kann die Kassa vier weitere Dinge beim Bezahlen, jedes mit eigenem Schalter in der Karte "Zahlen" der Einstellungen, nach dem Update und bei neuer Installation aus: Trinkgeld bei Kartenzahlung (der Gast sagt den Endbetrag, das Trinkgeld steht am Bon und im Abschluss je Person), Teil bar und Rest Karte (höchstens eine Kartenzahlung pro Bon, zuletzt), Rabatt auf eine Zeile oder den ganzen Bon, immer mit einem von fünf festen Gründen, und Freier Betrag als Zeile "Diverses" mit Steuersatz. Bei Rabatt und Freiem Betrag legt der Schalter fest, wer es darf: "Aus", "Alle" oder "Nur Chef". Sind alle vier aus, arbeitet die Kassa wie in 1.10.0.

Ab 1.12.0 (Stufe 1b) kann die Kassa vier weitere Dinge, jedes mit eigenem Schalter, nach dem Update und bei neuer Installation aus: Pfand zurück (Schalter "Pfand zurück" in der Karte "Zahlen" mit "Aus", "Alle" oder "Nur Chef"; zurückgegebenes Pfand steht als Zeile mit Minus am Bon, fällt der Bon unter 0, zahlt die Kassa bar aus), Gutschein (Schalter "Gutschein"; Wertgutscheine mit 8-stelligem Code verkaufen und ganz oder zum Teil als Zahlung einlösen, das Guthaben gilt an allen Kassen des Betriebs, ein verkaufter Gutschein ist kein Umsatz), Rechnung an Firma (Schalter "Rechnung an Firma"; nach dem Bezahlen Name, Adresse und UID einer Firma zum Bon geben und den Bon als Rechnung drucken, Firmenkunden werden gespeichert und lassen sich auch im Browser pflegen) und digitaler Beleg (Abschnitt "Kundenbon" mit "Immer drucken", "Drucken und digital" oder "Digital und Druck auf Wunsch"; der Kunde nimmt den Bon über einen QR-Code am Bildschirm als Seite im Internet mit). Sind alle Schalter aus und steht "Kundenbon" auf "Immer drucken", arbeitet die Kassa wie in 1.11.0.

Ab 1.13.0 (Stufe 2) hat jede Kassa eine Art, gewählt in der Karte "Art der Kassa" ganz oben in den Einstellungen, nur durch den Chef: "Imbiss" (bonieren und sofort kassieren, die Kassa von bisher) oder "Restaurant" (Tische und offene Bestellungen). Nach dem Update und bei neuer Installation steht jede Kassa auf Imbiss und arbeitet genau wie in 1.12.0. Im Restaurant ist der erste Bildschirm unter "Kassa" die Übersicht "Tische": eine Kachel je Tisch (Anzahl 1 bis 99, Vorgabe 12) und je offener Bestellung an der Theke ("Theke 1", "Theke 2"), dazu "Sofort kassieren" für den Gast ohne Tisch. Eine Bestellung bleibt offen, bis sie bezahlt ist: "Bestellen" schickt nur die neuen Zeilen an die Küche, Bestelltes lässt sich nur mit Grund stornieren (wer es darf, sagt der Schalter "Bestelltes stornieren"), gezahlt wird alles auf einmal oder getrennt Stück für Stück auf mehrere Bons, mit allem aus Stufe 1. Dazu Zwischenrechnung (ein Zettel ohne Signatur, "Keine Rechnung") und Tisch wechseln. Erst beim Zahlen entsteht ein Bon; eine Bestellung ist kein Umsatz. Jede Bestellung führt ein Protokoll, das sich nicht ändern lässt, am Tablet und zur Ablage am Server. Zurück auf Imbiss geht nur, wenn keine Bestellung offen ist. Eine zweite Kassa mit denselben Tischen und Küchenmonitor kommen erst mit späteren Stufen (der Tischplan kam mit 1.15.0, mehrere Kellner an einer Kassa mit 1.16.0).

Ab 1.14.0 (Stufe 3a) kann die Kassa drei weitere Dinge. **Stationen:** Zur Küche kommen bis zu drei weitere (Bar, Schank, Grill, Pizza, Sushi, Kalte Küche, Dessert, Küche 2), jede mit eigenem Drucker und eigener Sprache; jede Kategorie gehört zu einer Station, und jede druckt nur ihren Teil der Bestellung. **Gänge** (Schalter "Gänge" in der Karte "Tische"): Mit "Nächster Gang" legt die Kassa Speisen für später zurück, die Küche liest sie unter "WARTEN", und "Abrufen" schickt sie mit einem Zettel "ABRUF" los. **Ausverkauft:** Ein langer Tipp auf einen Artikel sperrt ihn für heute, der Tagesabschluss hebt die Sperre auf. Wer nichts einstellt, merkt nichts: Die Kassa arbeitet dann wie in 1.13.0.

Ab 1.15.0 (Stufe 3b) kann die Kassa drei weitere Dinge. **Räume** (Karte "Räume" in den Einstellungen, nur "Restaurant", nur der Chef): bis zu sechs Räume mit festem Namen (Lokal, Gastgarten, Terrasse, Bar, Saal, Stüberl, Wintergarten, Oben, Keller, Nebenraum), jeder mit einem Bereich von Tischnummern ("Tisch 13 bis 20"); die Nummern bleiben über alle Räume eindeutig, Bon und Küchenzettel nennen weiter nur "Tisch 14". Die Übersicht "Tische" zeigt eine Taste je Raum. **Tischplan:** Je Raum liegen die Tische auf einem Raster (Quadrat, rund, quer, hoch); der Chef ordnet sie mit zwei Tipps unter "Anordnen" an, kein Tisch mit offener Bestellung ist je unsichtbar. **Allergene:** Jeder Artikel kann die 14 Hauptallergene (A bis R) tragen, aus der Speisekarten-Datei (Schlüssel `allergene`) oder mit Schaltern unter "Artikel"; "nicht erfasst" und "keine" sind zwei Zustände. Ein langer Tipp auf einen Artikel zeigt sie der Bedienung in ihrer Sprache, und "Allergenliste drucken" druckt die Liste (immer Deutsch, kein Bon) am Bondrucker. Extras haben keine eigenen Allergene; Schulung und Aushang bleiben Sache des Betriebs. Wer nichts einstellt, merkt kaum etwas: Die Kassa arbeitet dann wie in 1.14.0. Neu zu sehen sind nur die Karte "Räume" in den Einstellungen (bei "Restaurant") und die Zeile "Allergene" im Detail eines Artikels unter "Artikel". Räume und Plan liegen nur am Tablet, die Allergene gehen wie die anderen Felder eines Artikels zum Server und zurück. Beim Ausrollen zuerst der Server (Schritt 0008), dann das Tablet.

Ab 1.16.0 (Stufe 4a) können mehrere Kellner an einer Kassa arbeiten, nur bei "Restaurant". **Zuständige Person:** Jede Bestellung gehört der Person, die sie geöffnet hat; die Kachel zeigt ihren Namen. Unter "Mehr" gibt "Tisch übergeben" (bei der Theke "Bestellung übergeben") den Tisch mit einem Tipp an eine andere Person, mit "Rückgängig" für sieben Sekunden; jede Übergabe steht im Protokoll der Bestellung. **Karte "Mitarbeiter"** (Einstellungen, nur der Chef) mit drei Einstellungen: "Wer darf einen besetzten Tisch öffnen?" ("Alle" oder "Nur wer zuständig ist"; der Chef öffnet immer alle), "Nach jeder Bestellung abmelden" (nach "Bestellen" und nach dem Kassieren fragt die Kassa wieder nach der PIN, nie mitten in einer Zahlung) und "Trinkgeld über Karte wird bar ausbezahlt". **Filter:** "Alle" und "Meine" über den Tischen, sobald Tische von zwei Personen offen sind. **Abrechnung:** "Meine Abrechnung" unter "Bons" zeigt, was die Person heute kassiert hat (Bons, Bar, Karte, Gutschein, Trinkgeld über Karte, Storniert, Noch offen) und "Bar abzugeben" (nie unter null); der Chef sieht im Abschluss die Karte "Mitarbeiter heute" mit allen Personen. Die Abrechnung lässt sich am Bondrucker drucken (deutsch, "Kein Beleg."), wird nicht gespeichert und rechnet mit demselben Zählwerk wie der Tagesabschluss: Die Summe aller Personen ist gleich dem Tagesabschluss. Wer nichts einstellt, merkt kaum etwas: Die drei Einstellungen stehen auf dem Stand von 1.15.0, bei "Imbiss" ist nichts anders. Beim Ausrollen zuerst der Server (Schritt 0009), dann das Tablet.

Nicht in Version 1: Kellner-Handgeräte, Lagerstand, Online-Bestellungen. Gutscheine gibt es seit 1.12.0, Tische mit offenen Bestellungen an einer Kassa seit 1.13.0, Stationen und Gänge seit 1.14.0, Räume, Tischplan und Allergene seit 1.15.0, mehrere Kellner an einer Kassa seit 1.16.0.

Begriffe: bonieren, Bon, Storno, Tagesabschluss, Geldlade, Kundenanzeige, Bestellung, Tisch, Theke, Zwischenrechnung, Station, Gang, ausverkauft, Raum, Tischplan, Allergen, zuständige Person, übergeben, Abrechnung.

Offen: genaues Framework, Fiskalisierungsdienst für die RKSV, steuerliche Behandlung von Pfand am Beleg, welches Kassengerät Niko als Komplettpaket verkauft.

## Brand Commitments

Name: Kassa. Sprache der Oberfläche: Deutsch, österreichische Begriffe. Ab 1.10.0 kann die Bedienung auch Englisch, Chinesisch, Türkisch oder Arabisch (von rechts nach links) wählen; Einrichtung, Kundenbon und Berichte bleiben Deutsch, der Küchenbon hat seine eigene Sprache. Niko hat als Vorbilder Square POS, Clover POS und Toast genannt und ein Foto einer klassischen Kasse gezeigt, bei der Kategorien links, Artikel in der Mitte und der Bon rechts stehen. Dieser Aufbau ist der Ausgangspunkt.

Stil, von Niko am 17.11.2026 über Beispielbilder vorgegeben (Tasty Station, Restroq, DineDash, ByteCaisse): hell, viel Weißraum, weiche weiße Karten mit runden Ecken, eine einzige Akzentfarbe, Produktfotos auf den Artikeltasten. Bunte Tasten pro Kategorie sind damit verworfen. Fotos sind pro Artikel freiwillig, jede Kassa kann zwischen "Mit Bildern" und "Kompakt" umschalten, Artikel ohne Foto bekommen einen ruhigen Platzhalter. Die Kundenanzeige folgt demselben Stil.

Akzentfarbe: Petrol (#0F766E). Niko hat die Wahl am 17.11.2026 abgegeben ("Farbe ist mir egal, es soll einfach angenehm zum Ansehen sein"). Schrift: Figtree. Das Aussehen des Kassenbildschirms hat Niko am selben Tag bestätigt. Noch nicht festgelegt: Logo.

Bereiche der App, als Reiter in der Kopfleiste: Kassa, Bons, Übersicht (Umsatz, Verlauf, Zahlungsarten, meistverkaufte Artikel), Artikel (Schalter und Zahlenfeld, Namen und Fotos nur im Browser) und Abschluss (Tagesabschluss mit Bargeld zählen). Dazu Einstellungen pro Kassa (Geräte, Geldlade, Kundenanzeige, Anzeige).

## Evidence on Hand

Die Speisekarte des ersten Pilotbetriebs liegt seit 17.11.2026 vor (asiatische Küche: 14 Bowls mit gleicher Auswahl aus Größe, Basis, Extra-Topping und Extra-Sauce, dazu Dumplings, Ramen, Sushi, Rolls und 21 Getränke mit Pfand, insgesamt 78 Artikel in 9 Kategorien). Die Entwürfe verwenden diese Karte. Fotos, Favoriten und MwSt-Sätze in den Entwürfen sind Annahmen. Kundenstimmen und Zahlen gibt es noch keine. Preise für Kassa selbst sind nicht festgelegt und dürfen nicht erfunden werden.

## Product Principles

1. Geschwindigkeit an der Theke schlägt alles. Jeder zusätzliche Tipp kostet in der Schlange.
2. Eine Kassa für klein und groß. Der Imbiss sieht nur, was er braucht, das Restaurant schaltet mehr dazu.
3. Vorhandene Geräte weiterverwenden, wo es geht.
4. Die Kassa darf nie stehen, auch nicht ohne Internet.
5. Rechtssicher ohne Zutun des Betriebs.
6. Alles ist für Touch gebaut. An der Theke wird nie auf einer Tastatur getippt, jede Eingabe geht über große Tasten und Schalter.

## Accessibility & Inclusion

Große Tippflächen für eilige und nicht perfekt saubere Finger. Gut lesbar bei grellem Tageslicht am Stand und bei wenig Licht am Abend. Personal mit unterschiedlichen Deutschkenntnissen: kurze, eindeutige Beschriftungen und Zahlen, die man auf einen Blick erfasst.
