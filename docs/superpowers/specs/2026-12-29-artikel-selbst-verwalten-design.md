# Artikel in der Kassa selbst verwalten (1.22.0)

Stand: 2026-12-29. Auftrag von niko im Thread "Artikel in der Kassa selbst verwalten":

> Kunde soll selbst dann auch Artikeln hinzufügen können oder entfernen da muss natürlich auch Steuersatz auch geändert
> werden können usw. Und für Restaurant wäre wichtig auch trennen zu können welche Bons zu Schank kommen und welche
> Küche usw.

"Kunde" heißt hier der Chef des Betriebs (Lesart des Koordinators). Der Vorschlag ging am 2026-12-29 an niko; der
Koordinator hat das Losbauen ohne eigenes "passt" freigegeben (nikos Vorgabe vom 2026-11-29: Routinepunkte selbst
entscheiden). Meldet niko Änderungen, gelten seine.

## 1. Warum

Bisher kommen neue Artikel, Namen, Kategorien und Steuersätze nur aus der Speisekarten-Datei, die niko einspielt. Der
Betrieb soll sein Angebot selbst pflegen können, ohne niko zu fragen. Für Restaurants soll beim Anlegen einer Kategorie
gleich klar sein, ob ihre Bons an die Küche, die Schank oder eine andere Station gehen.

## 2. Ziele

- Am Tablet unter "Artikel" (nur Chef, wie heute):
  - neuen Artikel anlegen: Name, Preis, Steuersatz, Kategorie;
  - Name, Steuersatz und Kategorie eines Artikels ändern (Preis, Pfand, Vegan, Scharf, Allergene gehen schon);
  - Artikel entfernen (stilllegen) mit "Rückgängig", und entfernte Artikel zurückholen;
  - neue Kategorie anlegen mit "Bon geht an" (Küche, weitere Stationen dieser Kassa, Kein Zettel);
  - Kategorie umbenennen, ihren Bon-Ort ändern, eine leere Kategorie entfernen.
- Gekoppelte Kassa: alles geht über den Server an alle Geräte des Betriebs (andere Tablets, Handgeräte über die
  Hauptkassa, Verwaltung im Browser zeigt es).
- Nicht gekoppelte Kassa: alles bleibt am Tablet.

## 3. Nicht-Ziele

- Auswahl und Extras (Vorlagen) bearbeiten, Fotos am Tablet, Reihenfolge per Ziehen.
- Anlegen und Ändern in der Verwaltung im Browser (eigener Schritt danach; der Server bekommt die Regeln jetzt schon).
- Station pro Artikel. Die Trennung Schank/Küche bleibt pro Kategorie (gibt es seit 1.14.0).
- Steuersatz 4,9 % (siehe 9).

## 4. Anti-Ziele

- Ein Bon oder eine offene Bestellung ändert sich nachträglich (Name, Preis, Satz bleiben wie beim Bonieren).
- Ein Artikel verschwindet aus alten Bons oder Berichten, weil er entfernt wurde.
- Ein Einspielen der Speisekarten-Datei löscht, was der Betrieb selbst angelegt hat.
- Tippen im Kassenablauf. Die Tastatur kommt nur beim Anlegen und Umbenennen vor.

## 5. Ansätze

1. **Pro Feld am Server, wie Preis und Allergene heute (gewählt).** Neue Einträge "noch zu senden": `item_create`,
   `category_create`, `category_change`; `item_change` bekommt die Felder `name`, `taxPercent`, `categoryId`,
   `archived`. Pro Feld gewinnt die spätere Änderung, wie bisher. Passt zum bestehenden Abgleich und zu mehreren Geräten.
2. Das Tablet schickt jedes Mal die ganze Speisekarte. Einfach, aber zwei Geräte überschreiben sich gegenseitig, und es
   bricht mit "Die Datei gewinnt" am Server.
3. Nur in der Verwaltung im Browser. Der Chef steht aber an der Kassa, nicht am Computer.

## 6. Wie es aussieht (Tablet, Bereich "Artikel")

- **Liste der Artikel:** unter dem letzten Artikel der Kategorie eine Zeile "+ Neuer Artikel" (volle Breite, 64 dp).
  Darunter, wenn es entfernte Artikel in der Kategorie gibt: "Entfernte Artikel (n)", aufklappbar; jede Zeile mit
  "Zurückholen".
- **Kopf:** neben dem Namen der Kategorie eine Taste "Kategorie" (Stift), die das Blatt der Kategorie öffnet.
- **Leiste der Kategorien:** unten "+ Kategorie".
- **Neuer Artikel (Dialog):** Name (Tastatur), Preis (Zahlenfeld, Komma erlaubt), Steuersatz als vier große Tasten
  20 % / 10 % / 13 % / 0 % (vorgewählt: der Satz, den die meisten Artikel der Kategorie haben, sonst 20 %), Kategorie
  (vorgewählt die offene). "Anlegen" ist erst möglich, wenn Name und Preis gültig sind. Der neue Artikel steht am Ende
  der Kategorie, ist im Verkauf und gewählt.
- **Rechte Spalte (gewählter Artikel):** der Name oben ist antippbar ("Name ändern", gleicher Dialog nur mit Name). Die
  Zeile Steuersatz wird zu vier Tasten (19 % als fünfte nur, wenn der Artikel 19 % hat). Neue Zeile "Kategorie ›"
  öffnet eine Liste der Kategorien. Unten statt "Kommt aus der Speisekarten-Datei" die Taste "Artikel entfernen";
  danach ein Hinweis mit "Rückgängig" (wie bei den anderen Rückgängig-Hinweisen der Kassa).
- **Blatt der Kategorie:** Name (Tastatur), "Bon geht an" als große Tasten: Küche, jede weitere Station dieser Kassa,
  Kein Zettel. "Kategorie entfernen" nur, wenn keine Artikel darin im Verkauf stehen; sonst ein Satz, warum nicht.
  Beim Anlegen dasselbe Blatt mit "Anlegen".

## 7. Regeln

- **Steuersatz:** erlaubt sind die Sätze der Kassa (20, 10, 13, 0, 19). Bonierte Zeilen offener Bestellungen behalten
  ihren Satz (Schnappschuss seit Stufe 2). Ein Artikel im Bon der Kassa, der noch nicht boniert ist, nimmt den neuen
  Satz nicht an; der Wechsel gilt für neu getippte Artikel.
- **Entfernen** heißt stilllegen (`archived`). Der Artikel verschwindet aus Kassa, Handgeräten und Allergenliste, alte
  Bons und Berichte zeigen ihn weiter. Zurückholen hebt das auf.
- **Kategorie entfernen** geht nur ohne aktive Artikel. Sie ist dann stillgelegt.
- **Bon geht an** ist eine Einstellung dieser Kassa (wie seit 1.14.0 in Einstellungen › Küche) und wird dort auch
  angezeigt. Andere Tablets schicken eine neue Kategorie an die Küche, bis man es dort einstellt.
- **Speisekarten-Datei:** was die Datei nennt, bestimmt die Datei (wie bisher, auch einen am Tablet entfernten Artikel,
  der in der Datei steht). Was am Tablet angelegt wurde (`origin = 'kassa'`) und nicht in der Datei steht, bleibt
  stehen. Eine Kategorie, in der noch ein aktiver Kassa-Artikel steht, legt die Datei nicht still.
- **Neue Kennungen** entstehen am Tablet: `k-` und 12 zufällige Zeichen (a-z, 0-9).
- **Namen:** 1 bis 60 Zeichen nach dem Kürzen der Leerzeichen am Rand. Gleiche Namen sind erlaubt.
- **Preis:** am Tablet 0,00 bis 9.999,99 € (Eingabe wie beim Preis ändern; der Server erlaubt bis 99.999,99 €); 0 € ist erlaubt (z. B. Leitungswasser).

## 8. Technik

**Server (Migration `0011_kassa_items.sql`):**
- `items`: `origin text not null default 'menu' check (origin in ('menu','kassa'))`, `name_changed_at`,
  `tax_changed_at`, `category_changed_at`, `archived_changed_at` (timestamptz, default now()).
- `categories`: `origin` wie oben, `name_changed_at`, `archived_changed_at`.
- `item_change` nimmt zusätzlich `name` (1..120), `taxPercent` (20/10/13/0/19), `categoryId` (muss es geben, sonst
  abgelehnt `unknown_category`), `archived` (bool).
- `item_create` `{ item: { id, name, priceCents, categoryId, taxPercent, depositCents, tags, position, createdAt } }`:
  legt mit `origin = 'kassa'` an; gibt es die Kennung schon, angenommen ohne Änderung (Wiederholung). Unbekannte
  Kategorie: abgelehnt `unknown_category`.
- `category_create` `{ category: { id, name, position, createdAt } }` und `category_change`
  `{ change: { categoryId, field: name|archived, value, changedAt } }`, gleiche Regeln (pro Feld spätere gewinnt).
- Import der Datei: setzt die neuen `*_changed_at` mit, wenn sich der Wert ändert; legt `origin = 'kassa'` nicht still.

**Tablet (Datenbank 17):**
- `item_rows.origin`, `category_rows.origin` (Text, Vorgabe `menu`).
- `CatalogRepository`: `createItem`, `updateItem` mit `name`, `taxRate`, `categoryId`, `archived`; `createCategory`,
  `updateCategory`, `archivedItems(categoryId)`. Gekoppelt: Einträge "noch zu senden" in derselben Transaktion.
- Outbox: neue Arten `item_create`, `category_create` (Inhalt aus der Zeile beim Senden), `category_change` (Feld,
  Wert, Zeitpunkt wie `item_change`). Das Holen überschreibt Felder mit wartenden Änderungen nicht (wie heute), auch
  bei Kategorien. Ein noch nicht gesendeter neuer Artikel bleibt beim Holen unberührt.
- Import am Tablet (nicht gekoppelt): gleiche Regel zu `origin` wie am Server.

**Reihenfolge beim Ausrollen:** Server vor Tablet. Ein Tablet 1.20.x versteht die neuen Zeilen (nur bekannte Felder).

## 9. Zum Steuersatz 4,9 %

Die Kassa kann 4,9 % heute nicht (Sätze sind ganze Zahlen 20/10/13/0/19, am Server und am Tablet). Laut WKO gilt 4,9 %
seit 1.7.2026 für ausgewählte Nahrungsmittel im Handel und bei Abholung ohne Dienstleistung, aber nicht für
Restaurationsleistungen; beim Imbiss "idR 10 %"
(wko.at/ooe/tourismus-freizeitwirtschaft/gastronomie/umsatzsteuersenkung-ab-1.-juli-2026). Für Imbiss und Restaurant
braucht es den Satz also kaum; für den Handel später ja. Das ist ein eigener Schritt (Satz mit Komma durch Bon,
Signatur, Berichte, DEP, Server).

## 10. Beim Bau festgelegt

- Version 1.22.0 Build 27, Tablet-Datenbank 17 (`origin` an `categories` und `items`, Vorgabe `menu`), Server-Migration `0011_kassa_items.sql`.
- Neuer Artikel in zwei Schritten in der rechten Spalte: erst Name (Weiter), dann Steuersatz und Preis (Anlegen). Vorgewählt ist der häufigste Satz der Kategorie (`usualTaxRate`), sonst 20 %. Preis 0 ist erlaubt (zum Beispiel Leitungswasser). Abbrechen im zweiten Schritt geht zurück zum Namen.
- Namen am Tablet 1 bis 60 Zeichen (nach Trim), am Server 1 bis 120. Die einzige Texteingabe liegt in `features/items/name_entry.dart` (eingetragen in `no_text_field_test.dart`): einen Namen kann man nicht über Tasten wählen.
- Kennungen neuer Artikel und Kategorien: `k-` und 12 Zeichen a–z0–9 (`Random.secure`).
- Entfernen = stilllegen mit Hinweis "Rückgängig"; darunter die aufklappbare Liste "Entfernte Artikel (n)" mit "Zurückholen". Zurückholen geht nur, wenn die Kategorie noch aktiv ist.
- Kategorie entfernen geht nur, wenn keine aktiven Artikel darin stehen (Taste grau mit Satz).
- "Bon geht an" im Blatt der Kategorie schreibt dieselbe Einstellung wie Einstellungen › Küche (pro Kassa, nicht über den Server).
- Steuersatz-Tasten 20/10/13/0; 19 % nur, wenn der Artikel ihn schon hat. 4,9 % nicht (Sätze sind ganze Zahlen; laut WKO nicht für Gastronomie).
- Server: unbekannte Kategorie wird mit `unknown_category` abgelehnt (Browser-Bericht: "die Kategorie gibt es am Server nicht"). `item_create`/`category_create` sind idempotent; alle `*_changed_at` = Zeitpunkt des Anlegens, höchstens jetzt.
- Datei-Import (Server und Tablet) legt nie still: Artikel mit `origin = kassa` und Kategorien, in denen ein aktiver Kassa-Artikel steht.
- Beim Abholen hält das Tablet Felder mit wartenden Änderungen (Name, Kategorie, Steuersatz, stillgelegt; bei Kategorien Name und stillgelegt).

### Alte Tests und Bilder (Routine, nach nikos Regel selbst entschieden)

- Migrations-Tests v6 bis v16: Zielversion 16 auf 17; ganze Zeilen von `categories`/`items` mit `origin = 'menu'` (`afterStep17` in `migration_test.dart`).
- Dabei gefunden und behoben: Schritt 6 (Update von 1.5.0 oder älter) las die Artikel mit der heutigen Tabellenklasse und scheiterte an der neuen Spalte `origin`. Er liest jetzt mit rohem SQL (`_fillOutboxWithExisting`).
- `items_test.dart`: der Hinweis "Artikel kommen aus der Speisekarten-Datei" ist ersetzt durch "Artikel entfernen"; `_FailingCatalog.updateItem` mit den neuen Feldern.
- Bilder: 30 Einstellungs-Bilder nur Versionszeile; Artikel-Bilder (Liste hell/dunkel, Preis ändern) und Allergen-Bilder (Blatt, Detail, Rückfrage, Allergenliste drucken) wegen der neuen Tasten unten, Steuersatz und Kategorie in der Detailspalte. Neu: Neuer Artikel (Name, Preis), Kategorie bearbeiten, Entfernte Artikel.

### Nach der Gegenprüfung (ein Prüfer über den ganzen Zweig)

Behoben:
- `item_create` merkt die Kategorie beim Anlegen (Wert des Eintrags) und sendet diese; eine spätere Verschiebung in eine noch nicht gesendete Kategorie geht als `item_change` hinter deren `category_create`. Sonst lehnte der Server den Artikel als `unknown_category` für immer ab.
- Scheitert in einem Lauf etwas nur vorübergehend (`error`), bleiben danach als `unknown_item`/`unknown_category` abgelehnte Einträge wartend und gehen im nächsten Lauf noch einmal.
- Doppeltipp auf "Anlegen" legt nur einen Artikel an. "Rückgängig" nach dem Entfernen geht auch, wenn der Bereich Artikel schon zu ist. Die Spalte "Neuer Artikel" verliert das Getippte nicht, wenn der Abgleich den gewählten Artikel ändert.
- Kategorie mit langem Namen aus der Datei: ein unveränderter Name sperrt "Speichern" nicht ("Bon geht an" geht). Das Namensfeld zählt Unicode-Zeichen wie `cleanCatalogName`.
- Server: eine Kategorie mit aktiven Artikeln wird nicht stillgelegt (wie eine ältere Änderung, das Holen bringt sie zurück); landet ein aktiver Artikel in einer stillgelegten Kategorie, kommt sie zurück.

Bewusst gelassen (für später): Steuersatz-Tipp ohne Rückfrage/Rückgängig (bonierte Zeilen bleiben ja gleich); `origin` wird nicht über den Server geholt (nur wichtig, wenn ein anderes Tablet entkoppelt und selbst eine Datei einspielt); Preis am Tablet höchstens 9.999,99 € wie bisher beim Preis ändern (Server erlaubt mehr); beim Umbenennen steht der deutsche Name im Feld, Übersetzungen des alten Namens gelten nicht mehr.
