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
- **Preis:** 0,00 bis 99.999,99 €; 0 € ist erlaubt (z. B. Leitungswasser).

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

(wird beim Bau ergänzt)
