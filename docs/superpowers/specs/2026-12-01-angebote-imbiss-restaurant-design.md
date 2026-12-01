# Kassa: Angebote Imbiss und Restaurant getrennt

Stand: 1.12.2026. Entwurf von Claude. Gebaut wird nach diesem Entwurf, außer Niko widerspricht (Niko am 29.11.2026: "geh einfach alles durch ohne um erlaubnis zu fragen").

## 1. Worum es geht

Niko am 1.12.2026 auf die Frage, ob der Kunde die Art der Kassa beim Start selbst wählt: "ich möchte das getrennt haben und jeweils auf der kassa website das auch so deutlich getrennt haben damit der kunde weiß was wir anbieten und wie etwas funktoniert."

Heute (seit 1.13.0) startet jede Kassa als "Imbiss", und der Chef stellt am Tablet in den Einstellungen auf "Restaurant" um. Die Verwaltung im Browser weiß davon nichts. Damit kann jeder Kunde selbst zum Restaurant werden, und Niko sieht nicht, wer was nutzt.

Neu: **Die Art ist ein Angebot.** Niko legt beim Einrichten in der Verwaltung pro Betrieb fest, welches Angebot der Betrieb hat (Imbiss oder Restaurant, später Handel). Das Tablet richtet sich danach. Die Website zeigt die Angebote deutlich getrennt, jedes mit "was es kann" und "so funktioniert es".

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele**

1. Verwaltung: Beim Anlegen eines Betriebs wählt Niko das Angebot. Bei bestehenden Betrieben legt er es auf der Seite "Betrieb" fest oder ändert es. Die Liste der Betriebe zeigt das Angebot jedes Betriebs.
2. Nur Niko (Rolle Anbieter) stellt das Angebot ein. Ein Chef sieht es in der Verwaltung, kann es aber nicht ändern.
3. Das Tablet bekommt das Angebot beim Abgleich und richtet sich danach (Abschnitt 5.3).
4. Website: ein eigener Teil "Angebote" mit Imbiss, Restaurant und Handel (bald), jedes mit Zielgruppe, Funktionen und Ablauf. Was in jedem Angebot gleich ist (Bezahlen, Finanzamt, ohne Internet, Verwaltung, Geräte), steht als "In jedem Angebot".

**Nicht-Ziele**

- Preise der Angebote, Abrechnung mit dem Kunden, Bezahlen in der Verwaltung. Preise stehen nirgends, bis Niko sie nennt.
- Handel selbst (Stufe 6). In Verwaltung und Website steht Handel als "kommt bald", wählen lässt es sich nicht.
- Einzelne Funktionen frei zu- und abschalten (etwa Handgeräte ohne Restaurant). Das Angebot ist ein Paket.
- Das Angebot in der Speisekarten-Datei. Es wird in der Verwaltung gewählt.

**Anti-Ziele**

- Ein Betrieb, der heute am Tablet auf Restaurant steht, verliert nach dem Update seine Tische, weil Niko das Angebot noch nicht eingetragen hat.
- Eine offene Bestellung geht verloren oder lässt sich nicht mehr kassieren, weil das Angebot auf Imbiss wechselt.
- Ein Imbiss sieht nach dem Update etwas anderes als vorher.
- Die Website verspricht etwas, das es nicht gibt (Handel, Kartenzahlung am Handgerät).

## 3. Rahmenbedingungen

- Server: Tabelle `businesses` (Migration `0001`), jede Änderung zieht eine Änderungs-Nummer (`change_seq`), `GET /api/device/sync/pull` schickt die Zeile `business` mit, wenn ihre Nummer neuer ist. Migrationen `0000` bis `0009` sind ausgerollt und bleiben unverändert. Der Server wird vor der App ausgerollt.
- Tablet: `settings.registerKind` (Imbiss oder Restaurant) je Kassa; die Karte "Art der Kassa" in den Einstellungen; zurück auf Imbiss geht nur ohne offene Bestellung. `wire.dart` liest aus `business` nur die bekannten Schlüssel, ein neuer Schlüssel stört 1.17.0 also nicht.
- Eine Kassa ohne Kopplung an den Server (Ersteinrichtung nur mit Datei) kennt keine Verwaltung.
- Gleichzeitig baut der Thread "Kassa für Restaurant und Handel ausbauen" Stufe 4b-2a als App 1.18.0 mit Datenbank 15 (ohne Server-Änderung). Abgesprochen am 1.12.2026: Der App-Teil dieses Entwurfs wird **1.19.0 mit Datenbank 16** und kommt nach 1.18.0; 4b-2b wird 1.20.0. Die Server-Migration hier ist `0010`.

## 4. Wege, die zur Wahl standen

1. **Angebot pro Betrieb in der Verwaltung, Tablet folgt (gewählt).** Niko macht das Einrichten ohnehin selbst. Ein Wert je Betrieb passt zu "was wir anbieten" und lässt sich später abrechnen.
2. Angebot pro Kassa in der Verwaltung. Feiner, aber ein Betrieb hat ein Angebot, nicht jede Kassa eins; eine Abholtheke im Restaurant deckt Abschnitt 5.3 ab.
3. Getrennte Apps je Angebot. Doppelte Arbeit bei jeder Stufe, Updates doppelt, kein Wechsel ohne Neuinstallation. Verworfen.

## 5. Entwurf

### 5.1 Server

- Migration `0010_business_plan.sql`: `businesses.plan text null`, erlaubt `'imbiss'` und `'restaurant'`. `null` heißt "noch nicht festgelegt" und ist der Wert jedes bestehenden Betriebs. Später erweitert eine eigene Migration die erlaubten Werte um `'handel'`.
- `POST /api/admin/businesses` nimmt wahlweise `plan` mit. Die Verwaltung schickt es immer mit.
- Neu: `PUT /api/admin/businesses/:b/plan` mit `{ "plan": "imbiss" | "restaurant" }`. Nur Anbieter. Zieht eine neue Änderungs-Nummer für die Zeile des Betriebs, schreibt `business.plan` in den Verlauf (alt und neu). Gleicher Wert wie vorher: nichts ändert sich, keine neue Nummer. Zurück auf "nicht festgelegt" geht nicht.
- `GET /api/admin/businesses` und `GET /api/admin/businesses/:b` liefern `plan`.
- Pull: die Zeile `business` trägt `plan`, sobald ein Angebot festgelegt ist. Ohne Angebot fehlt der Schlüssel (so bleiben die gemeinsamen Beispieldaten und die App-Tests gleich); das Tablet liest einen fehlenden Schlüssel wie `null`.

### 5.2 Verwaltung im Browser

- **Betrieb anlegen:** Der Dialog zeigt zuerst das Angebot als zwei große Wahlflächen (Imbiss, Restaurant) und ausgegraut "Handel, kommt bald". Vorgewählt ist nichts; die Datei lässt sich erst wählen, wenn ein Angebot gewählt ist.
- **Seite "Betrieb":** neue Karte "Angebot" ganz oben. Die gleichen Wahlflächen, jede mit einer Zeile, was sie bringt. Für den Anbieter tippbar, für den Chef nur zu lesen ("Festgelegt von deinem Anbieter"). Ohne Wert steht oben ein Hinweis "Noch nicht festgelegt. Bis dahin wählt der Chef am Tablet selbst." Ein Wechsel speichert sofort (optimistisch, mit Rückgängig im Hinweis) und sagt, wann die Tablets ihn übernehmen. Beim Wechsel von Restaurant auf Imbiss steht dabei: "Offene Bestellungen am Tablet bleiben, bis sie bezahlt sind."
- **Liste der Betriebe:** jede Karte zeigt das Angebot als kleines Schild ("Imbiss", "Restaurant" oder "Angebot fehlt").

### 5.3 Tablet (App 1.19.0, Datenbank 16)

- Datenbank 16: Spalte `business.plan` (Text, leer erlaubt). Der Schritt 15 → 16 fügt nur die Spalte an.
- Der Abgleich speichert `plan` aus der Zeile `business`. Kommt die Zeile, gilt ihr Wert; fehlt der Schlüssel darin, ist kein Angebot festgelegt (`null`). Der Server ist seit 1.12.2026 auf `0010`, und ein festgelegtes Angebot lässt sich nicht zurücknehmen; einen älteren Server, der den Schlüssel nie schickt, gibt es nicht mehr. (Bei der Umsetzung so festgelegt, statt "fehlt der Schlüssel, bleibt der gespeicherte Wert": so gilt nach einem neuen Koppeln an einen anderen Betrieb nie das Angebot des alten.)
- Nach dem Update holt eine gekoppelte Kassa einmal alles ab 0 nach (Schritt 16 setzt `catch_up_pending` wie Schritt 9), denn 1.18.0 hat ein schon festgelegtes Angebot überlesen und den Cursor weitergerückt. Beim Nachholen kommt nur das Angebot dazu (und wie bisher Kunden und Gutscheine).
- **Kein Angebot (`null`) oder Kassa ohne Kopplung:** alles wie in 1.17.0. Der Chef wählt am Tablet.
- **Angebot Imbiss:** Die Kassa steht auf Imbiss. In der Karte "Art der Kassa" ist "Restaurant" gesperrt (Schloss, Satz "Restaurant ist ein eigenes Angebot. Frag deinen Anbieter."). Steht die Kassa noch auf Restaurant und ist eine Bestellung offen, bleibt sie auf Restaurant, bis alle Bestellungen bezahlt oder storniert sind, und stellt dann selbst auf Imbiss. Bis dahin sagt die Karte, wie viele noch offen sind.
- **Angebot Restaurant:** Wenn das Angebot neu auf Restaurant kommt (vorher leer oder Imbiss), stellt jede Kassa einmal selbst auf Restaurant. Danach darf der Chef eine einzelne Kassa auf Imbiss stellen (zum Beispiel eine Abholtheke oder die Bar) und zurück. Das ist Claudes Entscheidung: Es bleibt innerhalb des Angebots, und Niko verliert keinen Überblick, weil der Betrieb Restaurant bleibt.
- Die Umstellung prüft die Kassa nach jedem Abgleich, beim Start und wenn sich die Zahl der offenen Bestellungen ändert. Ein Handgerät folgt seiner Hauptkassa wie bisher.

### 5.4 Website

- Neuer Teil **"Angebote"** gleich nach der Kassa zum Antippen: drei Karten nebeneinander (am Telefon untereinander), Imbiss, Restaurant, Handel (bald). Jede Karte: für wen, drei bis vier Kernpunkte, Sprung zu ihrem Teil.
- **Teil "Imbiss":** für Imbiss, Kebap, Würstelstand, Café zum Mitnehmen. Ablauf in Schritten: antippen, Extras als Schalter, bar oder Karte, Bon und Küchenbon. Funktionen: Sofort-Bon, Extras, Küchenbon in der Sprache der Küche, Pfand, Gutschein, Rabatt, Tagesabschluss.
- **Teil "Restaurant":** für Lokale mit Tischen und Bedienung. Ablauf: Tisch öffnen, bestellen (Küche bekommt nur Neues, nach Stationen und Gängen), nachbestellen, Zwischenrechnung, zahlen (alles oder getrennt). Funktionen: Tischplan mit Räumen, Stationen, Gänge, ausverkauft, Allergene, mehrere Kellner mit eigener Abrechnung, Handgeräte zum Bestellen am Tisch. Alles aus dem Imbiss ist dabei. Kassieren am Handgerät steht als "kommt bald".
- **Teil "Handel":** kurz, als "kommt bald": Barcode, Suche, Bestand, Rückgabe. Mit Aufforderung "Interesse melden".
- Die bestehenden Teile Bezahlen, Finanzamt, Ohne Internet, Verwaltung, Geräte bekommen die Überschrift "In jedem Angebot".
- "Loslegen" sagt: Du sagst uns, welches Angebot passt, wir richten alles ein.

## 6. Prüfen

- Server: Tests für Migration, Anlegen mit und ohne `plan`, `PUT plan` (Anbieter ja, Chef 403, falscher Wert 422, gleicher Wert ohne neue Nummer, Verlauf), Pull mit `plan`.
- Verwaltung: Tests für die Wahl beim Anlegen und die Karte "Angebot"; Playwright-Bilder.
- Tablet: Migration 15 → 16 mit Test an einer Datenbank aus 1.18.0, Abgleich speichert `plan`, die drei Fälle aus 5.3 mit Tests, die Imbiss-Bildschirme bleiben gleich.
- Website: Bilder in Breite Telefon und Rechner, beide Farbschemen.

## 7. Offen bei Niko (hält den Bau nicht auf)

- Preise der Angebote, und ob sie auf die Website kommen.
- Ob ein Restaurant-Kunde einzelne Kassen auf Imbiss stellen darf (so gebaut) oder nicht.
- Welches Angebot YICHI und Nikos Testbetrieb bekommen (Niko trägt es in der Verwaltung ein).

## 8. Stand (1.12.2026)

- **Server** (Migration `0010`, `PUT /api/admin/businesses/:b/plan`, `plan` in Liste, Einzelansicht und Pull): gebaut, 10 neue Tests, ganze Server-Prüfung grün (722 Tests). Ausgerollt am 1.12.2026, 14:39 Wien, Zweig `claude/project-thread-7pguhy`@f1adf50.
- **Verwaltung** (Wahl beim Anlegen, Karte "Angebot", Schild in der Liste): gebaut, eigene Browser-Prüfung `web/e2e/plan.spec.ts`. Angepasst wurden drei alte Server-Tests (neues Feld `plan` in Liste, Einzelansicht, Dateiliste, Migrationsliste) und zwei alte Browser-Prüfungen (`flow.spec.ts`, `shots.spec.ts`: der Dialog "Betrieb anlegen" verlangt jetzt zuerst das Angebot).
- **Website**: Abschnitt "Angebote" mit Reitern Imbiss, Restaurant, Handel (bald); Links `#imbiss`, `#restaurant`, `#handel` öffnen den Reiter. Ausgerollt am 1.12.2026 (`kassa-website`, Zweig 7pguhy@54921b1).
- **Tablet** (5.3): gebaut als 1.19.0 (Build 21), Datenbank 16, auf 1.18.0 aufgebaut. `business.plan`; `ServerChanges._writePlan` schreibt das Angebot und stellt einmal auf Restaurant, wenn es neu Restaurant ist; `planGuardProvider` stellt beim Angebot Imbiss auf Imbiss, sobald nichts mehr offen ist (beim Start, nach jedem Abgleich, bei jeder Änderung der offenen Bestellungen); `planProvider` gilt nur an einer gekoppelten Kassa, nicht am Handgerät. Karte "Art der Kassa": Schloss und Satz bei Imbiss, Hinweis mit der Zahl offener Bestellungen, Satz zur Abholtheke bei Restaurant; drei neue Texte in fünf Sprachen. Tests: `test/sync/business_plan_sync_test.dart`, `test/features/business_plan_test.dart`, `test/data/migration_v16_test.dart` (mit `kassa_v15.sqlite` = `kassa_v14.sqlite` plus Schritt 15 von 1.18.0), Bilder `test/golden/business_plan_golden_test.dart`. Alte Tests angepasst: Versionszahl 15 auf 16 in den Migrations-Tests, und dort, wo sie ganze Zeilen vergleichen, kommen `business.plan` (leer) und das Nachholen dazu (`afterStep16` in `migration_test.dart`); Bilder mit der Versionszeile. Prüfliste: `docs/testen/angebote-pruefliste.md`.
