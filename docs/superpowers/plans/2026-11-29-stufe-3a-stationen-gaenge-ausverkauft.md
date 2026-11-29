# Stufe 3a: Stationen, Gänge, ausverkauft Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bis zu vier Stationen mit eigenem Drucker und eigener Sprache, Gänge mit "WARTEN" und "ABRUF", "Heute ausverkauft" mit einem langen Tipp, und die 17 offenen Punkte aus Stufe 2. Wer nichts einstellt, merkt nichts: Mit einer Station, Gänge aus und nichts ausverkauft ist jeder Bildschirm und jeder Ausdruck wie in 1.13.0.

**Architecture:** Die Küche von heute bleibt in den Einstellungen, wie sie ist, und ist die Station `kitchen`. Weitere Stationen stehen als Liste in derselben Zeile der Einstellungen (`RegisterSettings.stations`), darum liest jede Stelle, die heute die Einstellungen liest, die Stationen mit. Eine reine Regel (`StationRouting`) sagt, zu welcher Station eine Kategorie gehört und welche Stationen gerade drucken. Jede bestellte Zeile merkt sich Station und Gang und ändert beides nie. Jeder Zettel in `kitchen_slips` gehört zu einer Station; je Eintrag im Protokoll und Station gibt es höchstens einen. Ein Zettel wird beim Drucken aus seinem Eintrag im Protokoll gebaut, nicht aus dem Stand von jetzt. Die Aufrufe aus 1.13.0 (`placeRound`, `cancel`, `cancelAllOpen`, `moveToTable`, `printFor`, `printForSale`, `printTicket`, `printSlip`) behalten ihre Signatur Zeichen für Zeichen und gelten weiter für die Küche; die weiteren Stationen liest die Ablage der Bestellungen selbst aus den Einstellungen, und für ihren Druck gibt es neue Aufrufe daneben. So bleiben die Tests aus 1.13.0, wie sie sind. Die ersten sechs Aufgaben ändern nur Daten, Regeln und Druck, danach kommen Einstellungen und Bildschirme.

**Tech Stack:** Flutter (flutter_riverpod 3, drift, `package:material_ui`, gen-l10n), Fastify + PostgreSQL (TypeScript, Node 22, zod, vitest).

**Spec:** `docs/superpowers/specs/2026-11-29-stufe-3a-stationen-gaenge-ausverkauft-design.md`. Wer eine Aufgabe umsetzt, liest den genannten Abschnitt der Spec mit. Stufe 1a, 1b und 2 sind gebaut und gelten weiter (`docs/superpowers/specs/2026-11-29-stufe-2-offene-bestellungen-design.md`).

## Global Constraints

- Zweig `claude/project-thread-jyl5f5`. Kein PR. Unteragenten rollen nichts aus und laden nichts hoch: weder Server noch Installationsdatei.
- Plan und alle Doku auf Deutsch mit einfachen Worten. Namen im Code englisch. Texte an der Kassa deutsch mit österreichischen Begriffen (bonieren, Bon, Storno).
- Jeder neue Text an der Kassa steht in allen fünf ARB-Dateien (`de`, `en`, `zh`, `tr`, `ar`), Schlüssel englisch in lowerCamelCase mit Bereich vorn (`station…`, `course…`, `soldOut…`). Nach jeder Änderung an den ARB-Dateien: `~/flutter/bin/flutter gen-l10n` (die Datei `build/l10n_untranslated.json` bleibt leer) und `~/flutter/bin/dart run tool/l10n_review.dart` (sonst scheitert `test/l10n_review_test.dart`; die Listen in `docs/uebersetzungen/*.md` gehören in denselben Commit). Jede neue Übersetzung, bei der das Wort der Küche unsicher ist, kommt in `tool/l10n_review.dart` unter "Unsicher".
- Wörter (de = en, zh, tr, ar). Station = Station, 档口, İstasyon, محطة. Küche = Kitchen, 厨房, Mutfak, المطبخ. Bar = Bar, 吧台, Bar, البار. Schank = Drinks counter, 酒水台, İçecek tezgâhı, ركن المشروبات. Grill = Grill, 烧烤, Izgara, الشواية. Pizza = Pizza, 披萨, Pizza, البيتزا. Sushi = Sushi, 寿司, Suşi, السوشي. Kalte Küche = Cold kitchen, 冷菜, Soğuk mutfak, المطبخ البارد. Dessert = Dessert, 甜品, Tatlı, الحلويات. Küche 2 = Kitchen 2, 厨房 2, Mutfak 2, المطبخ 2. Kein Zettel = No ticket, 不出单, Fiş yok, بدون ورقة. Gang = Course, 道, Servis, طبق ("2. Gang" = "Course 2", "第2道", "2. servis", "الطبق 2"). Nächster Gang = Next course, 下一道, Sonraki servis, الطبق التالي. WARTEN = HOLD, 等叫, BEKLET, انتظار. ABRUF = FIRE, 起菜, HAZIRLA, ابدأ. "2. Gang abrufen" = "Fire course 2", "起第2道", "2. servisi başlat", "ابدأ الطبق 2". "2. Gang wartet" = "Course 2 on hold", "第2道等叫", "2. servis bekliyor", "الطبق 2 ينتظر". Ausverkauft = Sold out, 售罄, Tükendi, نفد. Heute ausverkauft = Sold out today, 今日售罄, Bugün tükendi, نفد اليوم. Wieder da = Back again, 恢复供应, Yeniden var, متوفر من جديد. Die Wörter aus dem Plan von Stufe 2 gelten weiter.
- Deutsch bleiben: Kundenbon, Zwischenrechnung, Berichte, der Name der Bestellung am Bon. Der Zettel einer Station steht in der Sprache dieser Station, auch ihr Name oben und "WARTEN" und "ABRUF".
- Tests zuerst (TDD). **"Vorhanden"** heißt: Den Test oder das Bild gab es schon in 1.13.0 (Commit `b6b4670`). Kein vorhandener Test verliert eine Erwartung. Vorhandene Erwartungen und Bilder ändern sich nur an den Stellen, die dieser Abschnitt beim Namen nennt, **und nur, wenn Nikos Ja dazu vorliegt.** Ob es vorliegt, steht im Auftrag der Aufgabe (der Steuernde schreibt "Nikos Ja liegt vor" samt Zeit, oder "Nikos Ja liegt nicht vor"). Liegt es nicht vor: die Stelle nicht ändern, rot lassen, in `old-tests.md` neben dem Bericht unter "genannt, ohne Ja" listen; Task 17 holt sie nach. Liegt es vor: genau die genannte Stelle ändern und nichts sonst, und jede geänderte Stelle (Datei, Zeile, alter Wert, neuer Wert) in `old-tests.md` schreiben. Braucht ein vorhandener Test eine Änderung, die hier nicht genannt ist: nicht ändern, rot lassen, in `old-tests.md` unter "nicht genannt" listen. Die genannten Stellen:
  - **A (Task 1):** in `app/test/data/migration_test.dart` und `migration_v6_test.dart` bis `migration_v10_test.dart` die erwartete Endversion der Datenbank (10 wird 11, auch in `migrateAndValidate(db, 10)`); Vergleiche aller Trigger und aller Indizes bekommen die neuen Namen dazu.
  - **B (Task 15):** in `server/test/migrate.test.ts` die Liste der Schritte bekommt `0007_course_called.sql`.
  - **C (Task 17):** die 51 Bilder mit der Versionsnummer: `einstellungen_server_*` (30), `signatur_*` (19), `online_probe_frage_*` (2).
  - **D (Task 7):** die 4 Bilder `einstellungen_kueche_*` (neue Taste "Weitere Station").
  - **E (Task 8):** die Bilder `einstellungen_art_*`, auf denen die Karte "Tische" zu sehen ist (neuer Schalter "Gänge").
  - **F (Task 11):** die 6 Bilder `storno_*`.
  - **G (Task 12):** die 4 Bilder `tische_kuechenbon_*`.
  - **H (Task 14):** der Test "alle Tippflächen im Feld sind mindestens 48 dp hoch" (`app/test/features/printer_settings_test.dart`): Er scrollt zuerst zu seinem Feld, damit er wieder etwas prüft.
  - **I (Task 7 und 8):** vorhandene Tests der Einstellungen, die ohne Scrollen tippen und wegen der neuen Taste oder des neuen Schalters daneben tippen: Sie scrollen zuerst. Keine Erwartung ändert sich.
- **HARD STOP:** Lehnt die Sitzung einen Befehl oder eine Änderung ab (Sicherheitsprüfung, Berechtigung), wird nichts umgangen: nicht derselbe Schritt auf anderem Weg, kein anderer Dateiname, kein anderes Werkzeug, kein Weiterreichen an einen anderen Agenten. Die Aufgabe endet mit `BLOCKED` und dem Wortlaut der Ablehnung. `.claude/settings.json` gehört Niko und wird nie angefasst. `app/test/golden/failures/` wird nie geleert. Nichts wird gelöscht außer Dateien, die die Aufgabe selbst angelegt hat.
- **Nichts eingestellt, nichts anders.** Ohne weitere Station, mit Gängen aus und ohne ausverkauften Artikel ist kein Tipp, kein Bildschirm, kein Ausdruck, kein gespeicherter Entwurf und kein Eintrag im Protokoll anders als in 1.13.0, im Imbiss und im Restaurant: `test/features/stufe_3a_off_test.dart` (Task 6), `stufe_2_off_test.dart`, `stufe_1a_off_test.dart` und `stufe_1b_off_test.dart` bleiben in jeder späteren Aufgabe grün; vorhandene Bilder ändern sich nur an den Stellen C bis G.
- **Alte Aufrufe bleiben.** Tests aus 1.13.0 leiten von `OrderRepository`, `OrderKitchen`, `SaleService`, `SettingsRepository`, `DayRepository` und `CartController` ab und setzen `KitchenService` ganz ein (`FakeKitchenService` in `test/support/fake_devices.dart`). Darum behält jede Methode dieser Klassen aus 1.13.0 ihre Signatur Zeichen für Zeichen (kein neuer Parameter, auch kein wahlfreier), und die App ruft sie weiter an denselben Stellen: Was ein Test dort abfängt, fängt er weiter ab. Neues an diesen Klassen ist eine neue Methode mit neuem Namen. Einer neuen Methode von `KitchenService` folgt dieselbe Methode in `FakeKitchenService` (nur dazu, ohne Erwartung; was die vorhandenen Methoden aufzeichnen, bleibt gleich). Freie Funktionen (`buildKitchenTicket`, `buildRoundTicket`, `buildCancelTicket`, `buildMoveTicket`, `sampleKitchenTicket`) und Konstruktoren (`OrderLine`, `Order`, `OrderSummary`, `KitchenSlip`, `KitchenLine`, `KitchenTicket`, `KitchenTexts`, `CartLine`, `RegisterSettings`, `LateKitchenTicket`, `SaleResult`) dürfen wahlfreie Parameter bekommen, deren Vorgabe das Verhalten von 1.13.0 ergibt.
- Feste Regeln, im Code geprüft und getestet: Station und Gang einer bestellten Zeile ändern sich nie (Schutz in der Datenbank). Je Eintrag im Protokoll und Station gibt es höchstens einen Zettel (eindeutiger Index). Keine Bestellung ist zu Ende, solange eine Zeile wartet. Der abgerufene Gang einer Bestellung sinkt nie. Aus dem Protokoll allein ergeben sich Station und Gang jeder Zeile und der abgerufene Gang. Die Regeln aus Stufe 2 gelten weiter (`ordered = paid + cancelled + open`; Bon, Vermerk, Protokoll und Beenden in einer Transaktion; nichts druckt von selbst ein zweites Mal).
- Datenbank am Tablet: Version 10 wird 11, mit Migration und Test auf einer Datenbank aus 1.13.0 (`test/data/fixtures/kassa_v10.sqlite`). Der Schlüssel der Installationsdatei wird nicht angefasst. `app/lib/rksv/` wird nicht angefasst. Die Form des Bons ändert sich nicht (`v: 3`, `v: 4`), `shared/fixtures` ändert sich nur um neue Dateien.
- Version: App `1.14.0+16`, Server-Migration `0007`. `0001` bis `0006` nie ändern.
- Nur Tippen: kein neues Textfeld. `test/no_text_field_test.dart` bleibt, wie es ist. Tippflächen mindestens 48 dp. Farben und Maße nur aus `KassaTokens`/`KassaColors`. Jedes Zeichen auf einer Kachel hat Text, nicht nur Farbe. Neue Bildschirme gehen hell und dunkel, bei großer Schrift, von rechts nach links (Arabisch) und auf 1024 x 600.
- Tests laufen so: am Tablet einzelne Dateien mit `cd app && ~/flutter/bin/flutter test <pfad>`; am Server `server/tool/test-db.sh start`, dann `cd server && npx vitest run test/<datei>` und `npm run typecheck`. Die ganzen Suiten laufen auf GitHub (Workflows `app` und `server`) nach einem Push. Nie Flutter-Tests starten, während im selben Ordner ein APK-Bau läuft.
- Kleine Helfer in den Test-Beispielen, die es noch nicht gibt, entstehen im selben Schritt: in der Test-Datei selbst, oder in `test/support/`, wenn eine zweite Datei sie braucht. Sie enthalten keine Erwartungen. Vorhandene Helfer: `pumpKassa`, `pumpKassaWith`, `setSettings`, `cartOf`, `tapKeys`, `textOf`, `buttonOf`, `queryRows`, `printerOf`, `shop` (`test/support/sales.dart`, `kassa_pump.dart`), die Helfer für Bestellungen in `test/support/orders.dart`. Neue gemeinsame Helfer für Stationen und Gänge kommen nach `test/support/stations.dart` (Task 3 legt sie an).
- Nach Änderungen an `database.dart`: `~/flutter/bin/dart run build_runner build`. `flutter analyze` ohne Befund vor jedem Commit.
- Commit-Nachrichten deutsch, Form `Stufe 3a Task N: <was>`. Jede endet mit den zwei Zeilen `Co-Authored-By` und `Claude-Session`, die der Auftrag der Aufgabe nennt.
- Das Repo ist öffentlich: keine Schlüssel, keine Server-Adresse, keine echten Umsätze, keine echten Firmen. Beispiele sind erfunden ("Beispiel-Gasthaus").

## Review Focus

1. **Zuordnung ändert sich zwischen Bestellen und später:** Kategorie auf eine andere Station gestellt, Station entfernt, Küche auf "Aus" und wieder ein. Storno, Kopie und Abruf gehen an die Station, die die Zeile beim Bestellen hatte, wenn es sie noch gibt und sie druckt; sonst entsteht kein Zettel. Nie an eine andere Station (Tests in Task 3 und 5).
2. **Zwei Stationen, ein Drucker fällt aus oder die Kassa stürzt zwischen Speichern und Druck ab:** Nur der Zettel dieser Station zeigt "Küchenbon fehlt", mit ihrem Namen. Nichts druckt von selbst. "Drucken" druckt genau diesen Zettel genau einmal, auch bei zwei schnellen Tipps (Tests in Task 5, 6 und 16).
3. **Zettel nach dem Abruf nachgedruckt:** Ein Rundenzettel, der über "Küchenbon fehlt" oder als Kopie nach dem Abruf gedruckt wird, sagt weiter "WARTEN". Ein Zettel "ABRUF", der später gedruckt wird, zeigt die Mengen vom Moment des Abrufs, auch wenn danach storniert wurde (Tests in Task 4 und 5).
4. **Ganz bezahlte Bestellung mit wartendem Gang:** Sie bleibt offen über einen Neustart, zählt im Tagesabschluss als offen mit 0 €, die Kachel öffnet sie, der Abruf beendet sie. Wird die letzte wartende Zeile ganz storniert, geht sie zu Ende. "Gänge" lässt sich so lange nicht ausschalten, "Zurück auf Imbiss" wartet (Tests in Task 3, 8, 9 und 16).
5. **Ausverkauft trifft auf Bestehendes:** Der Artikel liegt schon im Bon, in "Neu" oder ist bestellt (bleibt alles); er ist Favorit (grau); er wird in der Speisekarte gelöscht, während er gesperrt ist (kein Fehler, die Sperre zählt nicht mehr im Satz des Abschlusses); der Abschluss scheitert mittendrin (Tag offen und Sperren da, oder Tag zu und Sperren weg, nie gemischt) (Tests in Task 10).

---

## File Structure

Neu am Tablet (`app/lib/`):

| Datei | Aufgabe der Datei |
| --- | --- |
| `domain/station.dart` | Schlüssel der Stationen, feste Liste der Namen, `StationRouting` (welche Kategorie zu welcher Station, welche drucken). Reines Dart |
| `data/station_settings.dart` | `Station` (Drucker und Sprache einer weiteren Station, als JSON) und die Fragen an `RegisterSettings` (Reihenfolge, Sprache, Breite, `routing`) |
| `data/sold_out_repository.dart` | Sperren "ausverkauft" lesen, setzen, aufheben |
| `features/settings/station_block.dart` | Block einer weiteren Station in der Karte "Küche" |
| `features/settings/station_name_sheet.dart` | Blatt "Weitere Station": Name aus der festen Liste |
| `features/settings/category_station_list.dart` | Liste der Kategorien mit Auswahl der Station |
| `features/orders/course_call.dart` | Taste "2. Gang abrufen" und ihr Ablauf |
| `features/kassa/sold_out_sheet.dart` | Blatt "Heute ausverkauft" / "Wieder da" |
| `features/kassa/open_orders_notice.dart` | Hinweis im Imbiss "1 Bestellung ist offen" mit "Öffnen" |
| `ui/station_texts.dart` | Name einer Station in der Bediensprache (aus `L10n`) |

Geändert am Tablet: `data/database.dart` (Version 11), `data/{settings,order,kitchen_slip,day}_repository.dart`, `data/providers.dart`, `domain/{cart,order,order_replay,kitchen_ticket}.dart`, `devices/{device_providers,kitchen_ticket_image}.dart`, `ui/kitchen_texts.dart`, `features/kassa/{kitchen_service,sale_service,late_kitchen,sale_done,kassa_screen,cart_controller,cart_panel,item_tile,item_grid,unclear_card_payment}.dart`, `features/orders/{order_kitchen,order_panel,ordered_lines,tables_screen,cancel_sheet,kitchen_missing_notice,order_more_sheet,restaurant_kassa,split_screen}.dart`, `features/settings/{kitchen_section,register_kind_section}.dart`, `features/items/{item_row,item_detail}.dart`, `features/close/close_screen.dart`, `features/bons/{order_log,receipt_detail,void_question}.dart`, `features/shell/shell_screen.dart`, `l10n/app_*.arb`.

Server: neu `server/migrations/0007_course_called.sql`; geändert `server/src/device/push_order_event.ts`. Gemeinsam: neu `shared/fixtures/sync/order_events_courses.json`.

Doku: neu `docs/testen/stufe-3a-pruefliste.md`; geändert die Spec (Nachträge), `PRODUCT.md`.

Beispiel in den Tests (Speisekarte aus `app/test/support/sales.dart`): Cola 2,90 (Kategorie Getränke), Huhn Bowl 11,90 mit Optionen, Teigtaschen 6,50. Station "Bar" (`bar`) bekommt die Getränke, die Küche den Rest. "Tisch 5 mit Gängen": Runde 1 mit 2 × Cola (sofort, Bar), 1 × Teigtaschen (sofort, Küche), Trennlinie, 1 × Huhn Bowl (2. Gang, Küche).

---

## Teil 1: Kern ohne Bildschirm

### Task 1: Datenbank 11 am Tablet, Stationen in den Einstellungen

Spec 5.4 (am Tablet), 7 (Update).

**Files:**
- Create: `app/tool/make_kassa_v10_fixture.dart`, `app/test/data/fixtures/kassa_v10.sqlite`, `app/test/data/migration_v11_test.dart`, `app/drift_schemas/drift_schema_v11.json`, `app/test/data/generated_migrations/schema_v11.dart`, `app/lib/domain/station.dart`, `app/lib/data/station_settings.dart`, `app/test/domain/station_test.dart`
- Modify: `app/lib/data/database.dart` (+ `.g.dart`), `app/lib/data/settings_repository.dart`, `app/test/data/generated_migrations/schema.dart`
- Test: `app/test/data/migration_v11_test.dart`, `app/test/data/settings_repository_test.dart` (neue Tests ans Ende), `app/test/domain/station_test.dart`

**Interfaces:**
- Produces:

```dart
// domain/station.dart (importiert nichts aus data/)
const kitchenStation = 'kitchen';
const maxStations = 4;                         // mit der Küche
const stationKeys = ['bar', 'schank', 'grill', 'pizza', 'sushi', 'cold', 'dessert', 'kitchen2'];
bool isStationKey(String key);                 // kitchen oder einer aus stationKeys

class StationRouting {
  const StationRouting({required this.printing, this.categoryStations = const {}, this.skipCategories = const {}});
  /// Das Verhalten von 1.13.0: nur die Küche, an oder aus.
  factory StationRouting.legacy({required bool kitchenOn, required Set<String> skipCategories});
  final Set<String> printing;                  // Stationen, die gerade drucken
  final Map<String, String> categoryStations;  // Kategorie → weitere Station
  final Set<String> skipCategories;            // "Kein Zettel"
  /// Station der Kategorie nach Spec 5.4, ohne Rücksicht darauf, ob sie druckt:
  /// Eintrag in categoryStations → sonst '' bei skip → sonst kitchen.
  String assigned(String categoryId);
  /// Station, zu der eine neue Zeile gehört: assigned, wenn diese Station druckt, sonst ''. reserved (freier Betrag, Pfand zurück, Gutschein): immer ''.
  String stationOf(String categoryId, {bool reserved = false});
}

// data/station_settings.dart
class Station {
  const Station({required this.key, this.ownPrinter = false, this.printerKind = PrinterKind.none,
      this.printerAddress, this.printerName, this.printerColumns = 48, this.language = AppLanguage.de});
  final String key; final bool ownPrinter; final PrinterKind printerKind; final String? printerAddress, printerName;
  final int printerColumns; final AppLanguage language;
  Station copyWith({...});
  Map<String, dynamic> toJson();
  static Station? fromJson(Object? raw);       // null bei Unlesbarem oder unbekanntem Schlüssel, wirft nie
}
extension StationSettings on RegisterSettings {
  List<String> get stationOrder;               // kitchen, dann stations in ihrer Reihenfolge
  Set<String> get printingStations;            // kitchen nur wenn kitchenMode != off; jede weitere Station immer
  StationRouting get routing;                  // categoryStations nur für Stationen, die es gibt
  Station? station(String key);                // null für kitchen und Unbekanntes
  AppLanguage stationLanguage(String key);     // kitchen: kitchenLanguage
  bool get hasExtraStations;
}

// RegisterSettings, neue Felder mit copyWith; withoutPrinter() und withoutKitchenPrinter() reichen sie durch:
final List<Station> stations;                  // const [], höchstens 3
final Map<String, String> categoryStations;    // const {}
final bool coursesEnabled;                     // false
```

| Tabelle (Name in der Datei) | Neu (Vorgabe) |
| --- | --- |
| `SettingsRows` | `stations` text (`'[]'`), `categoryStations` text (`'{}'`), `courses` bool (false) |
| `OrderRows` | `courseCalled` int (1) |
| `OrderLineRows` | `station` text (`''`), `course` int (1). Die Datenbank lässt nur Gang 1 bis 9 zu |
| `KitchenSlipRows` | `station` text (`'kitchen'`). Eindeutiger Index `kitchen_slips_event_station` auf `(order_id, event_seq, station)`. Neue Art `course` in `kind` |
| `SoldOutItemRows` (neu, `sold_out_items`) | `itemId` text Schlüssel, `since`, `staffId`, `staffName` |

Regeln für Schritt 11 (`_stepTo11`):
- Zeilen aus 1.13.0: `station = 'kitchen'`, wo `for_kitchen` wahr ist, sonst `''`; `course = 1`. Bestellungen: `course_called = 1`. Zettel: `station = 'kitchen'`. Alles andere bleibt.
- Neuer Schutz-Trigger `order_lines_no_update_route` (`BEFORE UPDATE OF station, course ON order_lines`, Meldung "Station und Gang einer bestellten Zeile sind unveränderlich"). Der Trigger `order_lines_no_update_fixed` aus 1.13.0 bleibt Zeichen für Zeichen. Die Vorgabe füllt der Schritt, bevor der Trigger entsteht.
- Der Schritt darf an keiner Datenbank aus 1.13.0 scheitern. Hätte eine doch zwei Zettel zum selben Eintrag (der Code von 1.13.0 legt je Eintrag höchstens einen an; im Bericht mit den Stellen in `order_repository.dart` belegen), behält der Schritt den ältesten und löscht die übrigen, bevor der Index entsteht.
- `sold_out_items` hat keinen Trigger für die Liste "noch zu senden". Die Trigger für "noch zu senden" sind dieselben wie in 1.13.0.
- `SettingsRepository.save` schreibt `stations` als JSON-Liste (höchstens 3; doppelte und unbekannte Schlüssel fallen weg) und `categoryStations` als JSON-Objekt mit sortierten Schlüsseln (Einträge für Stationen, die es nicht gibt, fallen weg). Lesen wirft nie: Unlesbares ergibt die Vorgabe.
- `kassa_v10.sqlite` entsteht mit `tool/make_kassa_v10_fixture.dart` aus dem Code von 1.13.0, **bevor** `database.dart` geändert wird (Muster: `tool/make_kassa_v9_fixture.dart`). Inhalt: alles aus `kassa_v9.sqlite`, dazu Art der Kassa Restaurant, eine Kategorie in `kitchenSkipCategories`, "Tisch 5" offen mit zwei Runden (eine Zeile für die Küche, eine ohne; ein Stück storniert, ein Stück bezahlt), "Theke 1" offen nur mit Entwurf, eine beendete Bestellung, je ein Zettel in den Zuständen `failed`, `pending`, `printed`, `hidden`.

- [ ] **Step 1: `kassa_v10.sqlite` aus dem jetzigen Stand erzeugen** (`cd app && ~/flutter/bin/dart run tool/make_kassa_v10_fixture.dart`), Datei einchecken. `git diff --stat` zeigt danach nur das Werkzeug und die Datei.

- [ ] **Step 2: Die Tests schreiben, die scheitern**

```dart
// migration_v11_test.dart (Muster: migration_v10_test.dart)
test('10 → 11: offene Bestellungen, Zeilen, Zettel und Entwurf aus 1.13.0 bleiben', () async {
  final db = KassaDatabase(NativeDatabase(await copyFixture('kassa_v10.sqlite')));
  expect(await userVersion(db), 11);
  expect(await rows(db, 'SELECT for_kitchen, station, course FROM order_lines ORDER BY id'), everyElement(anyOf(
      {'for_kitchen': 1, 'station': 'kitchen', 'course': 1}, {'for_kitchen': 0, 'station': '', 'course': 1})));
  expect(await rows(db, 'SELECT DISTINCT course_called FROM orders'), [{'course_called': 1}]);
  expect(await rows(db, 'SELECT DISTINCT station FROM kitchen_slips'), [{'station': 'kitchen'}]);
  expect(await rows(db, 'SELECT state FROM kitchen_slips ORDER BY state'), fixtureSlipStates);        // wie vorher
  expect(await rows(db, 'SELECT stations, category_stations, courses FROM settings'),
      [{'stations': '[]', 'category_stations': '{}', 'courses': 0}]);
  expect(await rows(db, 'SELECT id, state, draft_json FROM orders ORDER BY id'), fixtureOrders);       // wie vorher
  expect(await rows(db, 'SELECT order_id, seq, kind, details_json FROM order_events ORDER BY order_id, seq'), fixtureEvents);
  expect(await rows(db, 'SELECT COUNT(*) AS c FROM sold_out_items'), [{'c': 0}]);
});
test('Station und Gang einer bestellten Zeile nehmen kein UPDATE an; storniert und bezahlt weiter schon', ...);
test('Gang 0 und Gang 10 werden abgelehnt', ...);
test('zwei Zettel für denselben Eintrag und dieselbe Station werden abgelehnt; zwei Stationen gehen', ...);
test('Datenbank aus 1.13.0 mit zwei Zetteln zum selben Eintrag (von Hand eingefügt): Schritt läuft, der älteste bleibt', ...);
test('die Trigger für "noch zu senden" sind dieselben wie in 1.13.0; neu ist nur order_lines_no_update_route', ...);
test('frische Installation und Migration haben dasselbe Schema (drift_schema_v11)', ...);
// settings_repository_test.dart
test('Stationen: Vorgabe leer; Bar mit eigenem Drucker und Sushi am Bondrucker speichern und lesen, Reihenfolge bleibt', ...);
test('eine vierte weitere Station, ein doppelter und ein unbekannter Schlüssel fallen beim Speichern weg', ...);
test('categoryStations: Eintrag für eine Station, die es nicht gibt, fällt beim Speichern weg', ...);
test('unlesbares JSON in stations oder category_stations ergibt die Vorgabe und wirft nicht', ...);
test('Gänge: Vorgabe aus; speichern und lesen', ...);
// station_test.dart
test('assigned: Eintrag gewinnt vor "Kein Zettel"; ohne Eintrag und ohne skip die Küche', ...);
test('stationOf: Station druckt nicht → leer; reserved → leer', ...);
test('legacy(kitchenOn: true, skip: {getraenke}): bowl → kitchen, getraenke → leer; kitchenOn false: alles leer', ...);
test('printingStations: Küche aus und Bar da → {bar}; Küche an → {kitchen, bar}', ...);
```

- [ ] **Step 3: Laufen lassen, sie scheitern**

Run: `cd app && ~/flutter/bin/flutter test test/data/migration_v11_test.dart test/domain/station_test.dart`
Expected: FAIL (Version ist 10, `station.dart` fehlt).

- [ ] **Step 4: Umsetzen.** `schemaVersion => 11`, `_stepTo11`, Schema-Dateien erzeugen wie in Stufe 2 Task 1. Stelle A (siehe Global Constraints) nur mit Nikos Ja.

- [ ] **Step 5: Laufen lassen**

Run: `cd app && ~/flutter/bin/flutter test test/data/migration_v11_test.dart test/data/settings_repository_test.dart test/domain/station_test.dart && ~/flutter/bin/flutter analyze`
Expected: PASS. In `test/data/` sind danach nur die Stellen aus A rot (ohne Ja) oder nichts (mit Ja).

- [ ] **Step 6: Commit** `Stufe 3a Task 1: Datenbank 11 am Tablet, Stationen in den Einstellungen`.

### Task 2: Station und Gang in Bestellung, Protokoll und Entwurf (reines Dart)

Spec 5.2 (Bonieren, Was "wartet" heißt), 5.4.

**Files:**
- Modify: `app/lib/domain/order.dart`, `app/lib/domain/order_replay.dart`, `app/lib/domain/cart.dart`
- Test: `app/test/domain/order_course_test.dart`, `app/test/domain/order_replay_course_test.dart`, `app/test/domain/cart_course_test.dart` (alle neu)

**Interfaces:**
- Consumes: `kitchenStation` (Task 1).
- Produces:

```dart
// order.dart
const maxCourse = 9;
enum OrderEventKind { …, courseCalled }        // im Protokoll: course_called (zehnte Art, am Ende)
class OrderLine {
  // neu, wahlfrei im Konstruktor: station (Vorgabe: forKitchen ? kitchenStation : ''), course (Vorgabe 1)
  final String station; final int course;
  bool get isFullyCancelled;                    // cancelledQuantity == orderedQuantity
}
class Order {
  final int courseCalled;                       // wahlfrei im Konstruktor, Vorgabe 1
  bool isWaiting(OrderLine line);               // line.course > courseCalled && !line.isFullyCancelled
  List<int> get waitingCourses;                 // aufsteigend, ohne Doppelte
  int? get nextWaitingCourse;                   // der niedrigste, null wenn nichts wartet
  bool get hasWaiting;
  bool get isDone;                              // !hasOpen && !hasWaiting && draft leer: darf zu Ende gehen
}
// order_replay.dart: ReplayedLine bekommt station und course, ReplayedOrder bekommt courseCalled und hasWaiting.
// Fehlt eine Angabe im Eintrag (Einträge aus 1.13.0): Station kitchen wenn forKitchen, sonst ''; Gang 1; abgerufen 1.

// cart.dart
class CartLine { final int course; }            // wahlfrei, Vorgabe 0 = "sofort"; sonst der Gang der Trennlinie (2 bis 9)
class Cart {
  final int course;                             // Gang der letzten Trennlinie, 0 = keine
  bool canNextCourse(int courseCalled);         // max(courseCalled, course) < maxCourse && (course == 0 || eine Zeile hat course)
  Cart nextCourse(int courseCalled);            // course = max(courseCalled, course) + 1; geht es nicht: unverändert
  List<int> get courseDividers;                 // Gänge > 0 mit Zeilen, dazu course selbst wenn > 0; aufsteigend
}
```

Regeln:
- `Cart.add` legt eine neue Zeile in den Gang `course` und legt gleiche Artikel nur innerhalb desselben Gangs zusammen. `addOpenAmount` ebenso.
- `Cart.remove` und `setQuantity(…, 0)`: Hat danach keine Zeile mehr den Gang `course`, fällt die Trennlinie weg: `course` wird der höchste Gang > 0, den noch eine Zeile hat, sonst 0.
- JSON: `course` einer Zeile und `course` des Entwurfs stehen nur im JSON, wenn sie nicht 0 sind. Ein Entwurf ohne Gänge ist Byte für Byte wie in 1.13.0. `fromJson` liest fehlende Angaben als 0 und klemmt alles andere auf 0 bis 9.
- Sonderzeilen (Pfand zurück, Gutschein-Verkauf) und eingefrorene Zeilen (`frozen`, Zahl-Ansicht) haben immer Gang 0. `Cart.forOrder` setzt keinen Gang.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// order_course_test.dart
test('wartet: Gang 2 bei abgerufen 1 wartet; bei abgerufen 2 nicht; ganz storniert wartet nie; bezahlt wartet weiter', ...);
test('waitingCourses [2, 3], nextWaitingCourse 2; nach Abruf 2: [3]', ...);
test('isDone: alles bezahlt, Gang 2 wartet → false; nach Abruf → true', ...);
test('OrderLine ohne station: forKitchen true → kitchen, false → leer; course 1 (Konstruktor aus 1.13.0 geht weiter)', ...);
// order_replay_course_test.dart
test('round mit station/course je Zeile und courseCalled, dann course_called {course: 2}: Stand wie in der Datenbank', ...);
test('Einträge aus 1.13.0 (ohne die neuen Angaben): Station aus forKitchen, Gang 1, abgerufen 1', ...);
test('course_called senkt den abgerufenen Gang nie (2 nach 3 bleibt 3)', ...);
// cart_course_test.dart
test('add Cola, nextCourse(1), add Cola: zwei Zeilen, Gänge 0 und 2', ...);
test('nextCourse ist gesperrt, solange nach der letzten Trennlinie nichts liegt; am Anfang geht sie', ...);
test('abgerufen ist 2: die erste Trennlinie ist der 3. Gang', ...);
test('nach dem 9. Gang ist Schluss: canNextCourse false, nextCourse unverändert', ...);
test('letzte Zeile nach der Trennlinie entfernt: Trennlinie weg (course 0 oder der vorige Gang mit Zeilen)', ...);
test('toJson ohne Gänge ist Byte für Byte wie in 1.13.0 (Vorlage aus cart_test)', ...);
test('toJson/fromJson mit Gängen und offener letzter Trennlinie: gleich nach hin und zurück', ...);
test('fromJson mit course 12 oder "x": 9 und 0, wirft nicht', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/order_course_test.dart test/domain/order_replay_course_test.dart test/domain/cart_course_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Run: dieselben drei Dateien, dazu `test/domain/` ganz und `flutter analyze`. Expected: PASS, kein vorhandener Test in `test/domain/` rot.
- [ ] **Step 5: Commit** `Stufe 3a Task 2: Station und Gang in Bestellung, Protokoll und Entwurf`.

### Task 3: Bestellungen je Station und mit Gängen speichern

Spec 5.1 (Drucken, Station entfernen), 5.2 (Abrufen, Was "wartet" heißt), 5.4, 5.5 Punkt 14.

**Files:**
- Modify: `app/lib/data/order_repository.dart`, `app/lib/data/kitchen_slip_repository.dart`, `app/lib/data/settings_repository.dart`
- Create: `app/test/support/stations.dart`
- Test: `app/test/data/order_station_test.dart`, `app/test/data/order_course_repository_test.dart`, `app/test/data/station_remove_test.dart` (alle neu)

**Interfaces:**
- Consumes: Task 1 und 2.
- Produces:

```dart
// kitchen_slip_repository.dart
enum KitchenSlipKind { round, cancel, move, course }
class KitchenSlip { final String station; }     // wahlfrei im Konstruktor, Vorgabe kitchenStation
Future<List<KitchenSlip>> forEvent(String orderId, int eventSeq);   // Küche zuerst, dann nach Station

// order_repository.dart: placeRound, cancel, cancelAllOpen, moveToTable behalten ihre Signatur aus 1.13.0 Zeichen für Zeichen.
// kitchenOn und kitchenSkipCategories gelten weiter für die Küche. Die weiteren Stationen und categoryStations liest jede
// dieser Methoden in ihrer Transaktion aus der Zeile der Einstellungen:
//   routing  = StationRouting(printing: {kitchen wenn kitchenOn} ∪ weitere Stationen, categoryStations (nur für Stationen, die es gibt), skipCategories: kitchenSkipCategories)
//   printing = {kitchen wenn kitchenOn} ∪ weitere Stationen
// Ohne weitere Station ist das genau das Verhalten von 1.13.0.
// Im Ergebnis ist slip der erste Zettel des Eintrags (Küche zuerst), null wenn keiner entstand. Die übrigen: forEvent(orderId, slip.eventSeq).

Future<({Order order, int course, KitchenSlip? slip})> callCourse(String orderId, {required Staff staff, required bool kitchenOn});
Future<int> waitingOrderCount();                // offene Bestellungen mit wartendem Gang
class OrderSummary { final int? waitingCourse; }   // wahlfrei, der niedrigste wartende Gang; watchOpen füllt ihn

// settings_repository.dart
/// Entfernt eine weitere Station. Wirft StationInUse(openOrders), wenn eine Bestellung offen ist.
Future<void> removeStation(String key);
class StationInUse implements Exception { final int openOrders; }
```

Regeln:
- Unten heißen `routing` und `printing` die zwei Werte aus dem Block oben.
- **Runde:** Jede neue Zeile bekommt `station = routing.stationOf(Kategorie, reserved: …)` und `forKitchen = station != ''`. Ihr Gang: `line.course == 0 ? order.courseCalled : line.course`. Je Station mit Zeilen in dieser Runde entsteht ein Zettel (`round`). Der Eintrag `round` nennt je Zeile `station` und `course` und einmal `courseCalled`, jede Angabe nur, wenn sie von der Vorgabe abweicht (Station: `kitchen` wenn `forKitchen`, sonst `''`; Gang 1; abgerufen 1).
- **Storno einer Zeile:** Zettel (`cancel`) nur, wenn `line.station` in `printing` ist. **Alles Offene:** je Station der stornierten Zeilen, die in `printing` ist, ein Zettel mit dem ersten `seq`, wie heute der eine.
- **Tischwechsel:** je Station, die in `printing` ist und für diese Bestellung schon eine Zeile hat, ein Zettel (`move`).
- **Abruf:** In einer Transaktion: Sperre prüfen (gesperrt: derselbe Fehler wie bei `cancel`); `c = nextWaitingCourse`, sonst `StateError('Nichts wartet')`; Eintrag `course_called` mit `{"course": c, "lines": [{"lineId", "quantity"}]}` (`quantity` = bestellt minus storniert, nur Zeilen des Gangs `c` mit Menge > 0); `orders.course_called = c`; je Station in `printing` mit solchen Zeilen ein Zettel (`course`); dann `_closeIfDone`.
- **Zu Ende gehen:** `_closeIfDone` beendet nur, wenn `order.isDone`. Das gilt überall, wo es heute gerufen wird (Zahlung, Storno, leerer Entwurf). Storno der letzten wartenden Zeile einer bezahlten Bestellung beendet sie.
- **Punkt 14:** `saveDraft` wirft bei einer gesperrten Bestellung denselben Fehler wie `placeRound`, außer der Entwurf ist derselbe wie gespeichert.
- **Station entfernen:** in einer Transaktion: offene Bestellungen zählen (> 0: `StationInUse`); Station aus `stations`, ihre Einträge aus `categoryStations`; Zettel dieser Station in `pending` oder `failed` werden `hidden`.
- `test/support/stations.dart`: `withBar(RegisterSettings s, {Set<String> categories})` (fügt `Station(key: 'bar')` an und hängt die Kategorien um; der Test speichert das Ergebnis mit `SettingsRepository.save`), `placeWithCourses(…)` (legt "Tisch 5 mit Gängen" an). Keine Erwartungen.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// order_station_test.dart
test('Runde mit Cola (Bar) und Bowl (Küche): zwei Zettel, Zeilen tragen bar und kitchen, slip im Ergebnis ist der der Küche', ...);
test('ohne weitere Station: genau ein Zettel kitchen, Eintrag round Byte für Byte wie in 1.13.0 (Vorlage aus order_repository_test)', ...);
test('Küche aus, Bar da: Cola bekommt den Zettel der Bar, Bowl hat station leer und forKitchen false', ...);
test('Kategorie nach dem Bestellen von Bar auf Küche gestellt: Storno der Cola geht an bar', ...);
test('Bar gibt es nicht mehr (aus den Einstellungen entfernt): Storno der Cola schreibt das Protokoll und keinen Zettel', ...);
test('Küche beim Bestellen aus (Bowl ohne Station), danach an: Storno der Bowl schreibt keinen Zettel', ...);
test('alles Offene stornieren mit zwei Stationen: je Station ein Zettel mit dem ersten seq', ...);
test('Tischwechsel: Zettel nur für Stationen, die schon eine Zeile haben', ...);
test('dieselbe Runde zweimal (gleiche roundId): weiter genau eine Runde und je Station ein Zettel', ...);
test('forEvent: Küche zuerst', ...);
test('saveDraft bei gesperrter Bestellung wirft; derselbe Entwurf noch einmal geht', ...);   // Punkt 14
// order_course_repository_test.dart
test('Tisch 5 mit Gängen: Bowl hat Gang 2, Bestellung abgerufen 1, Eintrag round nennt course 2 nur bei der Bowl', ...);
test('callCourse: Eintrag course_called {course 2, lines [Bowl 1]}, abgerufen 2, Zettel course für kitchen, keiner für bar', ...);
test('callCourse, wenn nichts wartet: wirft, kein Eintrag', ...);
test('callCourse nach Storno eines von zwei Stück: quantity 1; ganz stornierte Zeile fehlt im Eintrag', ...);
test('Gänge 2 und 3 warten: zwei Abrufe der Reihe nach, 2 dann 3', ...);
test('alles bezahlt, Gang 2 wartet: Bestellung bleibt offen, openCents 0, waitingCourse 2; nach callCourse zu Ende', ...);
test('alles bezahlt, die wartende Zeile wird ganz storniert: Bestellung geht zu Ende', ...);
test('Nachbonieren ohne Trennlinie bei abgerufen 2: Zeile hat Gang 2 und wartet nicht', ...);
test('Zeile in "Neu" für Gang 2, dann Abruf 2, dann Bestellen: Gang 2, wartet nicht', ...);
test('callCourse bei gesperrter Bestellung wirft', ...);
test('Storno einer wartenden Zeile: Zettel an ihre Station', ...);
test('alles bezahlt, Gang 2 wartet: Datenbank neu geöffnet, Bestellung weiter offen; DayRepository.close zählt sie als offen mit 0 Cent', ...);
test('waitingOrderCount zählt nur offene Bestellungen mit wartender Zeile', ...);
test('nach jedem Schritt: replayOrder(events) ergibt Station, Gang, abgerufen und Mengen der Datenbank', ...);
// station_remove_test.dart
test('offene Bestellung: StationInUse(1), nichts geändert', ...);
test('keine offene Bestellung: Station weg, Kategorien ohne Eintrag, fehlender Zettel der Bar hidden, der der Küche bleibt failed', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/data/order_station_test.dart test/data/order_course_repository_test.dart test/data/station_remove_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Run: dieselben Dateien, dazu `test/data/order_repository_test.dart`, `test/sync/order_event_sync_test.dart`, `test/features/order_crash_test.dart`, `flutter analyze`. Expected: PASS, die vorhandenen ohne Änderung.
- [ ] **Step 5: Commit** `Stufe 3a Task 3: Bestellungen je Station und mit Gängen speichern`.

### Task 4: Zettel je Station, "WARTEN" und "ABRUF"

Spec 5.1 (Der Zettel), 5.2 (Küche, Abrufen).

**Files:**
- Modify: `app/lib/domain/kitchen_ticket.dart`, `app/lib/devices/kitchen_ticket_image.dart`, `app/lib/ui/kitchen_texts.dart`
- Test: `app/test/domain/kitchen_ticket_station_test.dart`, `app/test/golden/station_ticket_golden_test.dart` (beide neu)

**Interfaces:**
- Consumes: Task 1 bis 3.
- Produces:

```dart
enum KitchenTicketKind { order, voided, copy, sample, moved, call }
class KitchenLine { final String? heading; }    // wahlfrei: dicke Überschrift über dieser Zeile ("2. GANG: WARTEN")
class KitchenTexts {
  // neu, wahlfrei mit deutschen Vorgaben:
  final String Function(String stationKey) station;   // "KÜCHE", "BAR", "KALTE KÜCHE" … in der Sprache des Zettels
  final String Function(int course) courseHold;       // "2. GANG: WARTEN"
  final String call;                                  // "ABRUF"
  final String Function(int course) course;           // "2. Gang"
}
// Neue wahlfreie Parameter (ohne sie: Zettel der Küche wie in 1.13.0):
buildKitchenTicket(receipt, {…, required Set<String> skipCategories, StationRouting? routing, String station = kitchenStation})
sampleKitchenTicket(catalog, {…, StationRouting? routing, String station = kitchenStation})
buildRoundTicket(order, round, {…, String station = kitchenStation, int courseCalledThen = 1})
buildCancelTicket(order, cancelled, {…, String station = kitchenStation})
buildMoveTicket({…, String station = kitchenStation})
KitchenTicket? buildCallTicket(Order order, {required int course, required List<({OrderLine line, int quantity})> lines,
    required String station, required AppLanguage language, required KitchenTexts texts,
    required MenuDictionary dictionary, required DateTime time, required String staffName});
```

Regeln:
- Jeder Zettel nimmt nur Zeilen seiner Station (`line.station == station`; beim Bon aus dem Imbiss: `routing.stationOf(Kategorie) == station`). Ohne Zeile: `null`.
- `title` ist `texts.station(station)`. Für `kitchen` ist das der Titel von heute, Zeichen für Zeichen.
- Rundenzettel: zuerst die Zeilen mit `course <= courseCalledThen`, dann je höherem Gang aufsteigend seine Zeilen; die erste Zeile jedes wartenden Gangs trägt `heading = texts.courseHold(gang)`. Ganz stornierte Zeilen stehen wie heute.
- Zettel "ABRUF": Art `call`, `banner = texts.call`, `note = texts.course(course)`, Name der Bestellung, Zeit, Person, die Zeilen mit der Menge aus dem Eintrag.
- Das Bild zeichnet `heading` in der Schrift des Banners "STORNO", über die ganze Breite, mit einer Linie darüber. `call` zeichnet das Banner wie "STORNO".
- `kitchenTextsFor(language)` liefert die neuen Texte in allen fünf Sprachen (Wörter aus den Global Constraints, in Großbuchstaben, wo die Sprache welche hat).

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// kitchen_ticket_station_test.dart
test('Tisch 5 mit Gängen, Station kitchen: Teigtaschen, dann heading "2. GANG: WARTEN" an der Bowl; Cola fehlt', ...);
test('derselbe Zettel mit courseCalledThen 2: keine Überschrift', ...);
test('Station bar: title "BAR", nur Cola; Station bar ohne Zeile in der Runde: null', ...);
test('ohne neue Parameter: Zettel gleich dem aus 1.13.0 (Vergleich Feld für Feld mit der Vorlage aus kitchen_ticket_test)', ...);
test('buildCallTicket: kind call, banner "ABRUF", note "2. Gang", Menge aus lines, orderName "Tisch 5"', ...);
test('buildCallTicket ohne Zeile dieser Station: null', ...);
test('buildCancelTicket und buildMoveTicket tragen den Titel der Station', ...);
test('kitchenTextsFor: station, courseHold, call, course in de, en, zh, tr, ar nicht leer und je Sprache verschieden von de (außer Namen wie Bar, Pizza, Sushi)', ...);
test('Bon aus dem Imbiss mit Cola und Bowl, routing mit bar: Zettel bar hat nur Cola, Zettel kitchen nur Bowl', ...);
```

Bilder (`station_ticket_golden_test.dart`, neu): `station_runde_warten_de_576`, `station_runde_warten_ar_576`, `station_bar_runde_zh_576`, `station_abruf_de_576`, `station_abruf_tr_384`, `station_storno_bar_de_576`.

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/kitchen_ticket_station_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.** Bilder erzeugen mit `--update-goldens` nur für die neue Datei, jedes Bild ansehen (Read): "WARTEN" und "ABRUF" sind die größten Wörter nach dem Titel.
- [ ] **Step 4: Laufen lassen.** Run: beide neuen Dateien, dazu `test/domain/kitchen_ticket_test.dart`, `test/golden/kitchen_ticket_golden_test.dart`, `test/golden/order_kitchen_ticket_golden_test.dart`, `flutter analyze`. Expected: PASS, kein vorhandenes Bild geändert (`git status app/test/golden/goldens` zeigt nur neue Dateien).
- [ ] **Step 5: Commit** `Stufe 3a Task 4: Zettel je Station, WARTEN und ABRUF`.

### Task 5: Drucker je Station, Zettel einer Bestellung drucken

Spec 5.1 (Drucken, Ein Drucker eine Warteschlange, Jeder Zettel zeigt den Stand seines Eintrags, "Küchenbon fehlt").

**Files:**
- Modify: `app/lib/devices/device_providers.dart`, `app/lib/features/kassa/kitchen_service.dart`, `app/lib/features/orders/order_kitchen.dart`, `app/test/support/fake_devices.dart` (nur neue Methoden dazu)
- Test: `app/test/devices/station_printer_test.dart`, `app/test/features/order_kitchen_station_test.dart` (beide neu)

**Interfaces:**
- Consumes: Task 1 bis 4.
- Produces:

```dart
// device_providers.dart
/// Ein Drucker je Gerät: gleiche Art und gleiche Adresse (ohne Leerzeichen am Rand) → dieselbe Instanz, dieselbe Warteschlange.
final devicePrinterProvider = Provider.family<ReceiptPrinter, ({PrinterKind kind, String address})>(…);
/// Der Drucker einer Station. null: Sie druckt nicht (Küche auf "Aus", Station gibt es nicht).
final stationPrinterProvider = Provider.family<ReceiptPrinter?, String>(…);
bool stationSharesReceiptPrinter(RegisterSettings s, String station);   // kitchen: wie kitchenSharesReceiptPrinter
int stationColumns(RegisterSettings s, String station);                 // am Bondrucker: printerColumns

// kitchen_service.dart (printTicket und printSample bleiben, wie sie sind, und gelten für die Küche)
Future<PrintOutcome> printStationTicket(KitchenTicket ticket, RegisterSettings settings, String station);   // jede Station, auch kitchen
Future<PrintOutcome> printStationSample(String station);
// test/support/fake_devices.dart: FakeKitchenService bekommt beide Methoden dazu (zeichnet auf wie printTicket, mit der Station).

// order_kitchen.dart
/// Druckt jeden Zettel des Eintrags, der noch pending ist, jeden an seinem Drucker. Wirft nie.
Future<Map<String, PrintOutcome>> printEvent(String orderId, int eventSeq);   // Schlüssel: Station
/// "Küchenbon noch einmal": die Kopie der Runde an jeder Station der Runde, die druckt. null: keine.
Future<PrintOutcome?> reprintRound(String orderId, int round);                // Ergebnis: alle gut → gut, sonst der erste Fehler (Küche zuerst)
```

Regeln:
- `stationPrinterProvider(kitchenStation)` ist der Wert von `kitchenPrinterProvider`. Eine weitere Station: "Am Bondrucker" → `receiptPrinterProvider`; eigener Drucker mit Art und Adresse des Bondruckers → `receiptPrinterProvider`; sonst `devicePrinterProvider`. Der eigene Drucker der Küche kommt ab jetzt auch aus `devicePrinterProvider`, damit Küche und eine Station mit demselben Drucker eine Warteschlange teilen. Eigener Drucker ohne Adresse: Der Druck endet mit `notSetUp`.
- `OrderKitchen._ticketOf` baut den Zettel aus dem Eintrag im Protokoll: `round` mit `courseCalledThen` aus dem Eintrag (fehlt es: 1) und `slip.station`; `cancel` mit den Zeilen der Station; `move`; `course` mit Gang und Mengen aus dem Eintrag `course_called`. Sprache und Texte: `settings.stationLanguage(slip.station)`.
- `_print` druckt nur, wenn `slip.station` in `settings.printingStations` ist; sonst wie heute bei "Aus".
- `printSlip(slipId)` bleibt und druckt genau diesen einen Zettel (für "Küchenbon fehlt"). `printEvent` ruft je Zettel `printSlip`: Ein Test, der `printSlip` überschreibt, fängt damit auch `printEvent` ab. Einen Zettel der Küche druckt `OrderKitchen` weiter über `KitchenService.printTicket`, den einer weiteren Station über `printStationTicket`.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// station_printer_test.dart
test('Bar "Am Bondrucker": dieselbe Instanz wie der Bondrucker', ...);
test('Bar und Sushi mit derselben Netz-Adresse: dieselbe Instanz; mit verschiedenen: zwei', ...);
test('Bar mit der Adresse des Küchendruckers: dieselbe Instanz wie die Küche', ...);
test('Küche aus: stationPrinter(kitchen) null, stationPrinter(bar) da', ...);
test('Bar mit eigenem Drucker ohne Adresse: Druck endet notSetUp, nie am Bondrucker', ...);
test('zwei Stationen an einem Drucker: zwei Aufträge nacheinander, nie zugleich (Reihenfolge im falschen Transport)', ...);
// order_kitchen_station_test.dart
test('printEvent nach einer Runde mit Bar und Küche: zwei Drucke an zwei Druckern, beide Zettel printed', ...);
test('Drucker der Bar fällt aus: Zettel bar failed, Zettel kitchen printed; watchMissing zeigt nur bar', ...);
test('printEvent zweimal schnell: jeder Zettel genau einmal gedruckt', ...);
test('Rundenzettel der Küche nach callCourse über printSlip gedruckt: heading "2. GANG: WARTEN" steht noch da', ...);
test('Zettel ABRUF nach einem späteren Storno gedruckt: Menge vom Moment des Abrufs', ...);
test('Zettel der Bar steht in der Sprache der Bar, der der Küche in der Küchensprache', ...);
test('Station bar inzwischen entfernt: printSlip ihres Zettels druckt nichts und lässt ihn, wie er ist (wie heute bei "Aus")', ...);
test('reprintRound: Kopie an Bar und Küche; Küche aus: nur Bar', ...);
test('printStationSample(bar) druckt am Drucker der Bar mit Titel "BAR"; printSample() ist wie in 1.13.0', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/devices/station_printer_test.dart test/features/order_kitchen_station_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Run: beide Dateien, dazu `test/features/order_kitchen_test.dart`, `test/features/kitchen_service_test.dart`, `test/features/sale_service_test.dart`, `test/devices/`, `flutter analyze`. Expected: PASS, die vorhandenen ohne Änderung.
- [ ] **Step 5: Commit** `Stufe 3a Task 5: Drucker je Station, Zettel einer Bestellung drucken`.

### Task 6: Imbiss und Bestellung an die Stationen anschließen

Spec 5.1 (Imbiss und "Sofort kassieren", "Küchenbon fehlt"), 7 ("Nichts eingestellt, nichts anders").

**Files:**
- Modify: `app/lib/features/kassa/{kitchen_service,sale_service,late_kitchen,sale_done,kassa_screen,unclear_card_payment}.dart`, `app/lib/features/orders/{cancel_sheet,kitchen_missing_notice,order_panel}.dart`, `app/lib/features/bons/receipt_detail.dart`, `app/lib/l10n/app_*.arb`, `app/test/support/fake_devices.dart` (nur neue Methoden dazu)
- Create: `app/lib/ui/station_texts.dart`, `app/test/features/stufe_3a_off_test.dart`, `app/test/features/station_sale_test.dart`, `app/test/features/station_order_flow_test.dart`

**Interfaces:**
- Consumes: Task 1 bis 5.
- Produces:

```dart
// ui/station_texts.dart
String stationName(L10n l, String key);         // "Küche", "Bar", "Kalte Küche" … in der Bediensprache

// kitchen_service.dart (printFor und printForSale bleiben, wie sie sind: der Küchenbon der Küche)
typedef StationOutcomes = Map<String, PrintOutcome>;      // nur Stationen, die einen Zettel bekamen
/// Reiht ohne await je weiterer Station einen Küchenbon zum Bon ein (nie für die Küche). atReceiptPrinter: nur die Stationen
/// in der Warteschlange des Bondruckers (true), nur die anderen (false), alle (null). only: nur diese Stationen.
Future<StationOutcomes> queueExtraStations(Receipt receipt, RegisterSettings settings, {bool? atReceiptPrinter, Set<String>? only, bool copy = false});
Future<StationOutcomes> printExtraStations(Receipt receipt, {bool copy = false, Set<String>? only});   // liest die Einstellungen selbst
// test/support/fake_devices.dart: FakeKitchenService bekommt beide Methoden dazu (Vorgabe: leeres Ergebnis).

// sale_service.dart
class SaleResult { final Future<StationOutcomes> extraStations; }   // wahlfrei, Vorgabe leer; kitchen bleibt der Küchenbon der Küche

// late_kitchen.dart
class LateKitchenTicket { final Set<String> stations; }   // wahlfrei, Vorgabe {kitchenStation}: die Stationen, deren Zettel fehlt
void follow(Receipt receipt, Future<PrintOutcome?> kitchen, {Future<StationOutcomes>? extra});
// reprint(receiptId) druckt nur die Stationen des Hinweises (Küche über printFor, weitere über printExtraStations); was danach noch fehlt, bleibt im Hinweis.
```

Regeln:
- **Imbiss und "Sofort kassieren":** Für die Küche bleibt alles, wie es ist (`printForSale`, dieselbe Stelle, dieselbe Reihenfolge). Dazu kommen die weiteren Stationen, wenn der Bon nicht aus einer Bestellung kommt: Stationen in der Warteschlange des Bondruckers werden direkt hinter dem Bon und dem Küchenbon der Küche eingereiht, die anderen gehen sofort los. Steht die Küche auf "Aus", drucken die weiteren Stationen trotzdem.
- **Bestellung:** `kassa_screen.dart` (Bestellen, Tischwechsel, Zahl-Ansicht) und `cancel_sheet.dart` rufen die Ablage wie in 1.13.0 und danach `printEvent(orderId, slip.eventSeq)` statt `printSlip(slip.id)`. "Küchenbon noch einmal" gibt es, wenn die Runde eine Zeile mit einer Station hat, die druckt.
- **Hinweise:** Gibt es mehr als eine Station (`settings.hasExtraStations`), nennt jeder Hinweis die Station: "Küchenbon fehlt: Bar" (`kitchen_missing_notice.dart`, Kachel, Bestellung), "Küchenbon nicht gedruckt: Bar, Küche" (`late_kitchen.dart`, "Verkauf fertig", Bon-Detail). Ohne weitere Station sind alle Texte wie in 1.13.0.
- Neue Texte: `stationKitchen`, `stationBar`, `stationSchank`, `stationGrill`, `stationPizza`, `stationSushi`, `stationCold`, `stationDessert`, `stationKitchen2`, `stationSlipMissing` ("Küchenbon fehlt: {station}"), `stationNotPrinted` ("Küchenbon nicht gedruckt: {stations}").
- `stufe_3a_off_test.dart` (Muster: `stufe_2_off_test.dart`): ohne weitere Station, Gänge aus, nichts ausverkauft. Imbiss: Kassa, Bezahlen bar und Karte, "Verkauf fertig", Bons: kein neuer Schlüssel im Baum (Liste der neuen Schlüssel dieser Stufe als Konstante oben in der Datei, jede spätere Aufgabe ergänzt sie); der gedruckte Bon und der Küchenbon sind Byte für Byte die aus 1.13.0; der gespeicherte Entwurf ist Byte für Byte der aus 1.13.0. Restaurant: Übersicht, Bestellung mit zwei Runden, Storno, Tischwechsel, Zahlen: kein neuer Schlüssel; die Einträge im Protokoll (`details_json`) und die gedruckten Zettel sind Byte für Byte die aus 1.13.0 (Vorlagen aus den vorhandenen Tests).

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// station_sale_test.dart
testWidgets('Imbiss mit Bar am eigenen Drucker: Cola + Bowl bar bezahlt → Bon, Küchenbon mit Bowl, Zettel BAR mit Cola', ...);
testWidgets('Bar am Bondrucker: Reihenfolge am Bondrucker ist Bon, dann Zettel der Bar, dann der Bon des nächsten Verkaufs', ...);
testWidgets('Küche aus, Bar da: nur der Zettel der Bar; nur Bowl im Bon: kein Zettel', ...);
testWidgets('Drucker der Bar fällt aus, "Nächster Kunde": Hinweis "Küchenbon nicht gedruckt: Bar"; "Küchenbon drucken" druckt nur an der Bar', ...);
testWidgets('Bon-Detail "Küchenbon drucken": Kopie an beiden Stationen', ...);
testWidgets('bestätigte unklare Kartenzahlung: Zettel je Station', ...);
// station_order_flow_test.dart
testWidgets('Restaurant mit Bar: "Bestellen" druckt an beiden Druckern', ...);
testWidgets('Drucker der Bar aus: Kachel und Bestellung zeigen "Küchenbon fehlt: Bar"; "Drucken" druckt nur diesen Zettel', ...);
testWidgets('Storno der Cola: Zettel STORNO nur an der Bar; alles Offene: je Station einer', ...);
testWidgets('Tischwechsel: Zettel an beiden Stationen', ...);
testWidgets('"Küchenbon noch einmal" steht auch bei Küche aus da, wenn die Runde eine Zeile der Bar hat', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/station_sale_test.dart test/features/station_order_flow_test.dart test/features/stufe_3a_off_test.dart`. Expected: die zwei Stations-Dateien FAIL; `stufe_3a_off_test.dart` muss schon vor dem Umsetzen grün sein (es beschreibt 1.13.0). Ist es rot, stimmt die Vorlage nicht: zuerst das klären.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Run: die drei Dateien, dazu `test/features/sale_service_test.dart`, `kitchen_service_test.dart`, `order_screen_test.dart`, `order_cancel_test.dart`, `order_more_test.dart`, `tables_kitchen_missing_test.dart`, `unclear_card_test.dart`, `bons_test.dart`, `stufe_2_off_test.dart`, `test/l10n_review_test.dart`, `flutter analyze`. Expected: PASS, die vorhandenen ohne Änderung.
- [ ] **Step 5: Commit** `Stufe 3a Task 6: Imbiss und Bestellung drucken je Station`.

---

## Teil 2: Einstellungen und Bildschirme

Für jede Aufgabe ab hier gilt: Vor dem Bau die Skills `impeccable`, `emil-design-eng` und `design-taste-frontend` lesen und anwenden, dazu Nikos zwei Regel-Listen (der Steuernde legt sie dem Auftrag bei): große Tippflächen, die häufigste Taste am größten und am nächsten, kurze Wege, Rückmeldung sofort, Rückgängig statt Rückfrage, wo es geht.

### Task 7: Einstellungen: weitere Stationen und Kategorien

Spec 5.1 (Einrichten).

**Files:**
- Create: `app/lib/features/settings/{station_block,station_name_sheet,category_station_list}.dart`, `app/test/features/station_settings_test.dart`, `app/test/golden/station_settings_golden_test.dart`
- Modify: `app/lib/features/settings/kitchen_section.dart`, `app/lib/l10n/app_*.arb`, `app/test/features/stufe_3a_off_test.dart` (Liste der Schlüssel)

**Interfaces:**
- Consumes: `RegisterSettings.stations`, `categoryStations`, `SettingsRepository.removeStation`, `StationInUse`, `KitchenService.printStationSample`, `stationName`, `OrderRepository.openCount()`.
- Produces: Schlüssel `station-add`, `station-name-sheet`, `station-name-$key`, `station-block-$key`, `station-printer-receipt-$key`, `station-printer-own-$key`, `station-language-$key`, `station-sample-$key`, `station-remove-$key`, `station-remove-question`, `station-remove-confirm`, `station-remove-back`, `station-remove-blocked`, `category-station-$categoryId-$stationKey`, `category-station-$categoryId-none`.

Regeln:
- Die Karte "Küche" bleibt oben, wie sie ist. Am Ende der Karte steht "Weitere Station" (`station-add`, nur Chef, weg bei vier Stationen). Das Blatt zeigt die Namen der festen Liste als große Tasten; vergebene sind gesperrt. Ein Tipp legt die Station an (am Bondrucker, Sprache der Küche) und schließt das Blatt.
- Der Block einer Station: Name als Überschrift, "Druckt" (zwei Segmente "Am Bondrucker", "Eigener Drucker"), bei "Eigener Drucker" dieselbe Drucker-Auswahl wie beim Küchendrucker (vorhandene Bausteine aus `kitchen_section.dart` und `printer_panel.dart` wiederverwenden, nicht kopieren), Sprache (vorhandene Auswahl), "Probe drucken" mit Ergebnis wie bei der Küche, "Station entfernen".
- "Station entfernen": Rückfrage "Station Bar entfernen? Ihre Kategorien gehören danach wieder zur Küche. Küchenbons dieser Station, die noch fehlen, werden ausgeblendet." mit "Entfernen" und "Zurück". Ist eine Bestellung offen (`StationInUse`): "Das geht erst, wenn keine Bestellung mehr offen ist. Offen: 2." (`station-remove-blocked`).
- Kategorien: Ohne weitere Station ist die Liste wie heute (Schalter, nur bei Küche an). Mit einer weiteren Station steht die Liste immer da; jede Kategorie hat eine Reihe Tasten: je Station eine und "Kein Zettel". Tipp auf "Küche": Eintrag aus `categoryStations` und aus `kitchenSkipCategories` weg. Tipp auf eine weitere Station: Eintrag in `categoryStations`. Tipp auf "Kein Zettel": in `kitchenSkipCategories`, Eintrag aus `categoryStations` weg.
- Neue Texte (Bereich `station…`): "Weitere Station", "Druckt", "Am Bondrucker", "Eigener Drucker", "Station entfernen", die Rückfrage, "Entfernen", der Satz zur Sperre, "Kein Zettel", "Station".

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('ohne weitere Station: Karte "Küche" wie bisher, dazu nur "Weitere Station" am Ende', ...);
testWidgets('"Weitere Station" → Blatt mit acht Namen → "Bar": Block Bar da, gespeichert, am Bondrucker, Sprache der Küche', ...);
testWidgets('zweite Station: "Bar" im Blatt gesperrt; mit drei weiteren Stationen ist "Weitere Station" weg', ...);
testWidgets('Mitarbeiter (kein Chef): keine Taste "Weitere Station", Blöcke gesperrt wie die Karte heute', ...);
testWidgets('"Eigener Drucker" zeigt die Drucker-Auswahl; Netz-Adresse über die Zifferntasten; gespeichert', ...);
testWidgets('"Probe drucken" im Block Bar druckt am Drucker der Bar; Fehler steht im Block', ...);
testWidgets('Kategorie Getränke auf "Bar": categoryStations {getraenke: bar}; auf "Kein Zettel": in skip, Eintrag weg; auf "Küche": beides weg', ...);
testWidgets('mit weiterer Station steht die Liste der Kategorien auch bei Küche "Aus" da', ...);
testWidgets('"Station entfernen" mit offener Bestellung: Satz mit der Zahl, Station bleibt', ...);
testWidgets('"Station entfernen" → "Entfernen": Block weg, Getränke wieder bei der Küche', ...);
testWidgets('kein Textfeld; jede Tippfläche mindestens 48 dp; Arabisch von rechts nach links ohne Überlauf; 1024 x 600 ohne Überlauf', ...);
```

Bilder (neu): `einstellungen_station_bar_hell`, `_dunkel`, `_arabisch`, `_klein`, `einstellungen_station_namen_hell`, `einstellungen_station_kategorien_hell`, `einstellungen_station_entfernen_hell`.

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/station_settings_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.** Stellen D und I nur mit Nikos Ja.
- [ ] **Step 4: Laufen lassen.** Run: die neuen Dateien, dazu `test/features/kitchen_settings_test.dart`, `settings_test.dart`, `printer_settings_test.dart`, `register_kind_settings_test.dart`, `test/golden/settings_golden_test.dart`, `stufe_3a_off_test.dart`, `test/no_text_field_test.dart`, `flutter analyze`. Expected: PASS; rot höchstens die Stellen D und I (ohne Ja), in `old-tests.md` gelistet.
- [ ] **Step 5: Commit** `Stufe 3a Task 7: Einstellungen für weitere Stationen und Kategorien`.

### Task 8: Gänge bonieren ("Nächster Gang")

Spec 5.2 (Einschalten, Bonieren, Zeigen).

**Files:**
- Modify: `app/lib/features/settings/register_kind_section.dart`, `app/lib/features/kassa/{cart_controller,cart_panel,kassa_screen}.dart`, `app/lib/features/orders/{order_panel,ordered_lines}.dart`, `app/lib/l10n/app_*.arb`, `app/test/features/stufe_3a_off_test.dart`
- Test: `app/test/features/course_order_test.dart`, `app/test/features/course_settings_test.dart` (beide neu)

**Interfaces:**
- Consumes: `Cart.nextCourse`, `canNextCourse`, `courseDividers`, `Order.courseCalled`, `isWaiting`, `RegisterSettings.coursesEnabled`, `OrderRepository.waitingOrderCount`.
- Produces: Schlüssel `courses-toggle`, `courses-blocked`, `next-course`, `course-divider-$n`, `line-waiting-$lineId`, `line-course-$lineId`. `CartController.nextCourse()` (nur im Ziel `OrderDraftTarget`; sonst tut es nichts).

Regeln:
- Schalter "Gänge" (`courses-toggle`) am Ende der Karte "Tische", nur Chef, mit dem Satz "Vorspeise und Hauptspeise zusammen bestellen. Die Küche wartet auf den Abruf." Ausschalten mit wartenden Gängen: Schalter bleibt an, darunter "An 2 Bestellungen wartet noch ein Gang. Zuerst abrufen." (`courses-blocked`).
- In der Bestellung, Teil "Neu": Taste "Nächster Gang" (`next-course`) unter den Zeilen von "Neu", nur wenn `coursesEnabled`, die Art Restaurant ist und das Ziel der Entwurf einer Bestellung ist. Gesperrt nach `canNextCourse`; nach dem 9. Gang ist sie weg. Trennlinie `course-divider-$n` mit "2. Gang" vor den Zeilen dieses Gangs; die offene letzte Trennlinie steht auch ohne Zeile da.
- Der Entwurf wird nach "Nächster Gang" gespeichert wie nach jedem Tipp (über "Tische" und einen Neustart bleibt die Trennlinie).
- In "Bestellt": bei einer wartenden Zeile die Marke "wartet · 2. Gang" (`line-waiting-$lineId`); bei einer Zeile mit Gang > 1, die nicht mehr wartet, "2. Gang" (`line-course-$lineId`). Zeilen im 1. Gang zeigen nichts.
- Neue Texte (Bereich `course…`): "Gänge", der Satz, der Satz zur Sperre (Mehrzahl-Formen), "Nächster Gang", "{n}. Gang", "wartet".

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// course_settings_test.dart
testWidgets('Restaurant: Schalter "Gänge" am Ende der Karte "Tische", Vorgabe aus; an und gespeichert', ...);
testWidgets('Imbiss: kein Schalter', ...);
testWidgets('ausschalten, während an Tisch 5 der 2. Gang wartet: bleibt an, Satz mit "1"', ...);
testWidgets('Tisch 5 ganz bezahlt, 2. Gang wartet: "Imbiss" bleibt gesperrt (register-kind-blocked)', ...);
// course_order_test.dart
testWidgets('Gänge aus: keine Taste "Nächster Gang"', ...);
testWidgets('Cola, Teigtaschen, "Nächster Gang", Bowl, "Bestellen": Bowl hat Gang 2 und die Marke "wartet · 2. Gang"', ...);
testWidgets('"Nächster Gang" zweimal hintereinander: die zweite ist gesperrt', ...);
testWidgets('am Anfang von "Neu" geht "Nächster Gang": nur die Bowl für den 2. Gang nachbonieren', ...);
testWidgets('Cola vor und nach der Trennlinie: zwei Zeilen', ...);
testWidgets('letzte Zeile nach der Trennlinie mit Minus weg: Trennlinie weg', ...);
testWidgets('Trennlinie ohne Zeile, zu "Tische" und zurück, Neustart: Trennlinie steht noch da', ...);
testWidgets('abgerufen ist 2: die Trennlinie heißt "3. Gang"', ...);
testWidgets('"Sofort kassieren" und Zahl-Ansicht: keine Taste', ...);
testWidgets('Tippflächen mindestens 48 dp, Arabisch und 1024 x 600 ohne Überlauf, kein Textfeld', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/course_order_test.dart test/features/course_settings_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.** Stellen E und I nur mit Nikos Ja.
- [ ] **Step 4: Laufen lassen.** Run: beide Dateien, dazu `test/features/order_screen_test.dart`, `cart_target_test.dart`, `register_kind_settings_test.dart`, `kassa_test.dart`, `stufe_3a_off_test.dart`, `stufe_2_off_test.dart`, `flutter analyze`. Expected: PASS; rot höchstens E und I (ohne Ja).
- [ ] **Step 5: Commit** `Stufe 3a Task 8: Gänge bonieren mit "Nächster Gang"`.

### Task 9: Gang abrufen und zeigen

Spec 5.2 (Abrufen, Zeigen).

**Files:**
- Create: `app/lib/features/orders/course_call.dart`, `app/test/features/course_call_test.dart`, `app/test/golden/course_golden_test.dart`
- Modify: `app/lib/features/orders/{order_panel,tables_screen,restaurant_kassa}.dart`, `app/lib/features/kassa/kassa_screen.dart`, `app/lib/features/bons/order_log.dart`, `app/lib/l10n/app_*.arb`, `app/test/features/stufe_3a_off_test.dart`

**Interfaces:**
- Consumes: `OrderRepository.callCourse`, `OrderKitchen.printEvent`, `OrderSummary.waitingCourse`, `Order.nextWaitingCourse`.
- Produces: Schlüssel `call-course`, `call-course-failed`, `tile-waiting-$orderId`, `log-course-called-$seq`.

Regeln:
- Wartet etwas, steht in der Bestellung über "Zahlen" die Taste "2. Gang abrufen" (`call-course`, mindestens 56 dp hoch, ganze Breite der Spalte). Sie hängt nicht am Schalter "Gänge" und nicht an der Art der Kassa. Hat "Neu" Zeilen, bleibt "Bestellen" die große Taste; "Abrufen" steht darüber und geht.
- Tipp: `callCourse(orderId, staff: …, kitchenOn: settings.kitchenMode != KitchenMode.off)`, dann `printEvent`. Die Taste ist gesperrt, während der Aufruf läuft (zwei schnelle Tipps rufen nur einen Gang ab). Rückmeldung sofort: Die Taste zeigt den nächsten wartenden Gang oder geht weg. Fehler beim Speichern: Satz `call-course-failed` unter der Taste, nichts ist abgerufen. Gesperrte Bestellung: Taste gesperrt.
- Geht die Bestellung durch den Abruf zu Ende (alles bezahlt), führt die Kassa zur Übersicht und sagt kurz "Tisch 5 ist erledigt." (Text aus Task 12; bis dahin ohne Satz).
- Kachel: fünftes Zeichen "2. Gang wartet" (`tile-waiting-$orderId`), nach "Küchenbon fehlt". Eine Kachel mit 0 € und wartendem Gang öffnet die Bestellung. Auf 1024 x 600 passen zwölf Tische ohne Rollen, auch wenn eine Kachel alle fünf Zeichen trägt (bei wenig Platz kürzt die Kachel von hinten: zuerst "Zwischenrechnung", dann "Nicht bestellt"; "Kartenzahlung offen", "Küchenbon fehlt" und "wartet" bleiben immer).
- Protokoll im Reiter "Bestellungen": "2. Gang abgerufen" mit Zeit und Person.
- Neue Texte: "{n}. Gang abrufen", "{n}. Gang wartet", "{n}. Gang abgerufen", "Der Abruf wurde nicht gespeichert. Bitte noch einmal."

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('Tisch 5 mit Gängen: Taste "2. Gang abrufen" über "Zahlen"; Tipp druckt ABRUF in der Küche, nichts an der Bar; Marke "wartet" weg, "2. Gang" bleibt', ...);
testWidgets('zwei schnelle Tipps: ein Eintrag course_called, ein Zettel', ...);
testWidgets('Gänge 2 und 3: nach dem ersten Abruf heißt die Taste "3. Gang abrufen"', ...);
testWidgets('Küchendrucker aus beim Abruf: "Küchenbon fehlt"; "Drucken" druckt den Zettel ABRUF einmal', ...);
testWidgets('Schalter "Gänge" nach dem Bestellen ausgeschaltet (über die Datenbank): Taste steht trotzdem da', ...);
testWidgets('Kachel zeigt "2. Gang wartet" nach "Küchenbon fehlt"; zwölf Tische auf 1024 x 600 ohne Rollen mit allen fünf Zeichen an einer Kachel', ...);
testWidgets('alles bezahlt, Gang 2 wartet: Kachel 0,00 € und "2. Gang wartet"; Tipp öffnet; Abruf → Übersicht, Tisch 5 frei', ...);
testWidgets('gesperrte Bestellung (unklare Kartenzahlung): Taste gesperrt', ...);
testWidgets('Speicherfehler: Satz steht da, kein Eintrag, Taste geht wieder', ...);
testWidgets('Reiter "Bestellungen": "2. Gang abgerufen" mit Zeit und Person', ...);
testWidgets('Bildschirmleser: Taste sagt "2. Gang abrufen", Kachel sagt "2. Gang wartet"', ...);
```

Bilder (neu): `bestellung_gaenge_hell`, `_dunkel`, `_arabisch_klein_dunkel`, `_klein_hell`, `tische_gang_wartet_hell`, `_klein_dunkel`, `einstellungen_gaenge_hell`.

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/course_call_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Run: die neuen Dateien, dazu `test/features/tables_screen_test.dart`, `order_screen_test.dart`, `order_pay_test.dart`, `bons_orders_test.dart`, `close_orders_test.dart`, `test/golden/tables_golden_test.dart`, `order_screen_golden_test.dart`, `stufe_3a_off_test.dart`, `flutter analyze`. Expected: PASS, kein vorhandenes Bild geändert.
- [ ] **Step 5: Commit** `Stufe 3a Task 9: Gang abrufen, Zeichen an der Kachel, Protokoll`.

### Task 10: Ausverkauft

Spec 5.3.

**Files:**
- Create: `app/lib/data/sold_out_repository.dart`, `app/lib/features/kassa/sold_out_sheet.dart`, `app/test/data/sold_out_repository_test.dart`, `app/test/features/sold_out_test.dart`, `app/test/golden/sold_out_golden_test.dart`
- Modify: `app/lib/data/{providers,day_repository}.dart`, `app/lib/features/kassa/{item_tile,item_grid,kassa_screen}.dart`, `app/lib/features/items/{item_row,item_detail}.dart`, `app/lib/features/orders/cancel_sheet.dart`, `app/lib/features/close/close_screen.dart`, `app/lib/l10n/app_*.arb`, `app/test/features/stufe_3a_off_test.dart`

**Interfaces:**
- Produces:

```dart
class SoldOutRepository {
  Stream<Set<String>> watch();                              // Kennungen der gesperrten Artikel
  Future<void> mark(String itemId, {required Staff staff}); // schon gesperrt: nichts
  Future<void> clear(String itemId);
  Future<int> countInCatalog();                             // gesperrte Artikel, die es in der Speisekarte noch gibt
}
final soldOutRepositoryProvider; final soldOutProvider = StreamProvider<Set<String>>(…);
```
Schlüssel: `sold-out-sheet`, `sold-out-mark`, `sold-out-clear`, `sold-out-label-$itemId`, `sold-out-row-$itemId`, `sold-out-detail-toggle`, `cancel-sold-out-toggle`, `close-sold-out-hint`.

Regeln:
- `DayRepository.close` leert `sold_out_items` in derselben Transaktion, in der der Tag geschlossen wird.
- Kassa: langer Tipp auf eine Artikelkachel (auch bei den Favoriten) öffnet das Blatt mit dem Namen des Artikels und "Heute ausverkauft" (`sold-out-mark`, mindestens 64 dp) oder, wenn gesperrt, "Wieder da" (`sold-out-clear`). Jede angemeldete Person. Der lange Tipp löst kein Bonieren aus; der kurze Tipp bleibt so schnell wie heute.
- Gesperrte Kachel: grau wie "Nicht im Verkauf", mit "Ausverkauft" statt des Preises (`sold-out-label-$itemId`); ein Tipp boniert nichts. Ein Artikel, der nicht im Verkauf ist, zeigt weiter "Nicht im Verkauf" und hat kein Blatt.
- Freier Betrag, Pfand zurück und Gutschein haben keinen langen Tipp.
- "Artikel": Zeile zeigt "Ausverkauft" (`sold-out-row-$itemId`); im Detail der Schalter "Heute ausverkauft" (`sold-out-detail-toggle`).
- Storno-Blatt: Bei Grund "Ist aus" steht darunter der Schalter "Für heute sperren" (`cancel-sold-out-toggle`), an. Mit "Stornieren" wird der Artikel gesperrt (auch bei "Alles Offene stornieren": alle Artikel der stornierten Zeilen). Bei einer Zeile mit freiem Betrag gibt es den Schalter nicht. Scheitert das Sperren, bleibt der Storno gültig.
- Tagesabschluss: vor "Jetzt abschließen" der Satz "2 Artikel sind heute ausverkauft und morgen wieder da." (`close-sold-out-hint`, Mehrzahl-Formen, Zahl aus `countInCatalog`, nur wenn > 0).
- Neue Texte (Bereich `soldOut…`): "Heute ausverkauft", "Wieder da", "Ausverkauft", "Für heute sperren", der Satz im Abschluss.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// sold_out_repository_test.dart
test('mark zweimal: eine Zeile; clear; watch meldet jede Änderung', ...);
test('Tagesabschluss leert die Sperren', ...);
test('Abschluss scheitert in der Transaktion (Fehler erzwungen): Tag offen und Sperren noch da', ...);
test('countInCatalog zählt keinen Artikel, den es in der Speisekarte nicht mehr gibt', ...);
test('Neustart (Datenbank neu geöffnet) behält die Sperre', ...);
// sold_out_test.dart
testWidgets('langer Tipp auf Bowl → Blatt → "Heute ausverkauft": Kachel grau mit "Ausverkauft", Tipp boniert nichts', ...);
testWidgets('langer Tipp boniert nicht; kurzer Tipp boniert wie bisher', ...);
testWidgets('gesperrte Bowl: langer Tipp → "Wieder da": Kachel wie vorher', ...);
testWidgets('Bowl ist Favorit: auch dort grau', ...);
testWidgets('Bowl liegt schon im Bon und ist an Tisch 5 bestellt: beides bleibt; Bon lässt sich bezahlen', ...);
testWidgets('Mitarbeiter (kein Chef) darf sperren und freigeben', ...);
testWidgets('"Artikel": Zeile zeigt "Ausverkauft"; Schalter im Detail gibt frei', ...);
testWidgets('Storno mit Grund "Ist aus": Schalter an → Bowl gesperrt; Schalter aus → nicht; anderer Grund: kein Schalter; freier Betrag: kein Schalter', ...);
testWidgets('Abschluss: Satz mit "2"; nach dem Abschließen ist nichts mehr gesperrt', ...);
testWidgets('gesperrter Artikel in der Speisekarte gelöscht: kein Fehler, Satz zählt ihn nicht', ...);
testWidgets('Restaurant, in einer Bestellung: gesperrter Artikel lässt sich nicht nachbonieren', ...);
testWidgets('Blatt: Tasten mindestens 64 dp, Arabisch, 1024 x 600, Bildschirmleser sagt "Ausverkauft" an der Kachel', ...);
```

Bilder (neu): `kassa_ausverkauft_hell`, `_dunkel`, `_arabisch`, `ausverkauft_blatt_hell`, `ausverkauft_blatt_wieder_da_klein_dunkel`, `storno_ist_aus_sperren_hell`, `abschluss_ausverkauft_hell`.

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/data/sold_out_repository_test.dart test/features/sold_out_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Run: die neuen Dateien, dazu `test/features/kassa_test.dart`, `items_test.dart`, `order_cancel_test.dart`, `close_test.dart`, `test/golden/kassa_golden_test.dart`, `items_golden_test.dart`, `close_golden_test.dart`, `stufe_3a_off_test.dart`, `stufe_2_off_test.dart`, `flutter analyze`. Expected: PASS, kein vorhandenes Bild geändert.
- [ ] **Step 5: Commit** `Stufe 3a Task 10: Ausverkauft mit einem langen Tipp`.

---

## Teil 3: Offene Punkte aus Stufe 2

Die genauen Stellen im Code zu jedem Punkt stehen in `/mnt/project-files/kassa-build/stufe-2-alte-tests/stufe-2-bald-beheben.md` (nur lesen; der Ordner ist ein Netz-Laufwerk, Pfad mit Schrägstrich am Ende, nicht den ganzen Ordner durchsuchen). Für jeden Punkt gilt Spec 7: ein Test, der vorher rot ist.

### Task 11: Storno-Blatt und Rückfragen (Punkte 1, 2, 4, 5, 10)

**Files:**
- Modify: `app/lib/features/orders/cancel_sheet.dart`, `app/lib/features/bons/void_question.dart`, `app/lib/features/kassa/unclear_card_payment.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/features/stufe_3a_points_sheets_test.dart` (neu)

Regeln:
- **1:** Auf 1024 x 600 ist `cancel-all-open` ohne Rollen im Blatt "Stornieren" zu sehen, mit allen Gründen und mit dem Schalter aus Task 10. Das Blatt ordnet sich bei wenig Höhe in zwei Spalten (Menge und Gründe links, Tasten rechts) oder rückt zusammen; kein Maß unter 48 dp.
- **2:** Die Rückfrage `cancel-all-question` nennt die Zeilen unter "Neu", die mit wegfallen ("Dazu fallen 2 Zeilen unter Neu weg: 1 × Cola, 1 × Bowl."), nur wenn es welche gibt.
- **4:** "Ja, stornieren" in `void_question.dart` ist gesperrt, bis der Satz zur Bestellung (`placeAfterVoid`) geladen ist; scheitert das Laden, geht die Taste, und der Satz fehlt.
- **5:** Im Blatt zur unklaren Kartenzahlung steht immer der Name der Bestellung; ist er leer, wird er aus der Bestellung gelesen (`orderNameDe`-Entsprechung in der Bediensprache), nie ein Satz mit leerem Namen.
- **10:** Solange die Einstellungen laden, ist das Storno im Blatt gesperrt (nicht erlaubt wie heute).

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('1: 1024 x 600, Blatt "Stornieren": "Alles Offene stornieren" ist ohne Rollen sichtbar und tippbar, hell und Arabisch', ...);
testWidgets('2: Rückfrage nennt "1 × Cola" aus "Neu"; ohne Zeilen in "Neu" kein Satz dazu', ...);
testWidgets('4: "Ja, stornieren" gesperrt, solange placeAfterVoid lädt; danach frei; Ladefehler: frei', ...);
testWidgets('5: unklare Kartenzahlung mit leerem orderName am Bon: Blatt zeigt "Tisch 5"', ...);
testWidgets('10: Einstellungen laden noch: "Stornieren" gesperrt; geladen mit "Alle": frei', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/stufe_3a_points_sheets_test.dart`. Expected: FAIL (fünf Tests).
- [ ] **Step 3: Umsetzen.** Stelle F nur mit Nikos Ja.
- [ ] **Step 4: Laufen lassen.** Run: die neue Datei, dazu `test/features/order_cancel_test.dart`, `void_question_test.dart`, `unclear_card_test.dart`, `test/golden/order_cancel_golden_test.dart`, `unclear_card_golden_test.dart`, `flutter analyze`. Expected: PASS; rot höchstens F (ohne Ja).
- [ ] **Step 5: Commit** `Stufe 3a Task 11: Storno-Blatt und Rückfragen (Punkte 1, 2, 4, 5, 10)`.

### Task 12: Übersicht und Imbiss mit offener Bestellung (Punkte 6, 7, 12, 16)

**Files:**
- Create: `app/lib/features/kassa/open_orders_notice.dart`, `app/test/features/stufe_3a_points_overview_test.dart`, `app/test/golden/imbiss_open_orders_golden_test.dart`
- Modify: `app/lib/features/orders/{kitchen_missing_notice,tables_screen,restaurant_kassa,course_call}.dart`, `app/lib/features/kassa/{kassa_screen,cart_controller}.dart`, `app/lib/features/shell/shell_screen.dart`, `app/lib/l10n/app_*.arb`, `app/test/features/stufe_3a_off_test.dart`

**Interfaces:**
- Produces: Schlüssel `open-orders-notice`, `open-orders-open`, `open-orders-screen`, `open-orders-back`, `order-done-toast`. `TablesScreen` bekommt den wahlfreien Parameter `onlyOpen` (Vorgabe false).

Regeln:
- **6:** Der Hinweis "Küchenbon fehlt" oben in der Übersicht hat eine Zeile je Zettel: Name der Bestellung, bei mehreren Stationen die Station, rechts "Drucken" und "Ausblenden" (je mindestens 48 dp breit und hoch). Bei 1024 x 600 bleiben mit einem Hinweis alle zwölf Tische ohne Rollen im Bild. Der Hinweis in der Bestellung bleibt, wie er ist.
- **7:** Während die offenen Bestellungen laden, steht der Hinweis nie doppelt da.
- **12:** Imbiss mit mindestens einer offenen Bestellung: über dem Bon der Hinweis "1 Bestellung ist offen" (`open-orders-notice`, Mehrzahl-Formen) mit "Öffnen" (`open-orders-open`). "Öffnen" zeigt die Übersicht mit `onlyOpen`: nur Kacheln offener Bestellungen, keine freien Tische, keine Taste "Neue Bestellung Theke", kein "Sofort kassieren", dafür "Zurück zur Kassa" (`open-orders-back`). In der Bestellung geht alles wie im Restaurant; dafür öffnet `CartTargetController.editOrder` im Imbiss eine Bestellung, die es schon gibt (heute tut es dort nichts), und beginnt dort weiter keine neue. Geht die letzte offene Bestellung zu Ende, führt die Kassa zurück zum Bon des Imbiss, und der Hinweis ist weg. Ohne offene Bestellung ist der Imbiss wie in 1.13.0 (`stufe_3a_off_test.dart`).
- **16:** Tipp auf die Kachel einer Bestellung, an der nichts offen ist, nichts wartet und "Neu" leer ist: Die Bestellung geht zu Ende, und die Kassa sagt kurz "Tisch 2 ist erledigt." (`order-done-toast`, vorhandener `undo_toast.dart` ohne "Rückgängig", `liveRegion`). Derselbe Satz nach einem Abruf, der die Bestellung beendet (Task 9).
- Neue Texte: "{count} Bestellung ist offen" / "{count} Bestellungen sind offen", "Öffnen", "Zurück zur Kassa", "{name} ist erledigt."

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('6: 1024 x 600, ein fehlender Zettel: alle zwölf Tische ohne Rollen sichtbar; "Drucken" und "Ausblenden" mindestens 48 dp', ...);
testWidgets('6: zwei fehlende Zettel an zwei Stationen: zwei Zeilen mit "Bar" und "Küche"', ...);
testWidgets('7: während watchOpen lädt, steht der Hinweis genau einmal im Baum', ...);
testWidgets('12: Imbiss, Bon aus Bestellung storniert: Hinweis "1 Bestellung ist offen"; "Öffnen" zeigt nur diese Kachel, keinen freien Tisch, kein "Neue Bestellung Theke"', ...);
testWidgets('12: in der Bestellung nachbonieren, stornieren, zahlen; danach zurück beim Bon des Imbiss, Hinweis weg', ...);
testWidgets('12: Imbiss ohne offene Bestellung: kein Hinweis', ...);
testWidgets('12: Imbiss, wieder geöffnete Bestellung mit wartendem Gang: "2. Gang abrufen" steht da und geht', ...);
testWidgets('12: im Imbiss lässt sich über keinen Weg eine neue Bestellung beginnen', ...);
testWidgets('16: Kachel einer Bestellung ohne Offenes getippt: "Tisch 2 ist erledigt.", Tisch frei; in fünf Sprachen nicht leer', ...);
testWidgets('16: Kachel mit 0 € und wartendem Gang: öffnet, kein Satz', ...);
```

Bilder (neu): `imbiss_bestellung_offen_hell`, `_arabisch_klein_dunkel`, `imbiss_offene_bestellungen_hell`.

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/stufe_3a_points_overview_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.** Stelle G nur mit Nikos Ja.
- [ ] **Step 4: Laufen lassen.** Run: die neuen Dateien, dazu `test/features/tables_screen_test.dart`, `tables_kitchen_missing_test.dart`, `kassa_test.dart`, `bons_orders_test.dart`, `back_gesture_test.dart`, `test/golden/tables_golden_test.dart`, `kassa_golden_test.dart`, `stufe_3a_off_test.dart`, `stufe_2_off_test.dart`, `flutter analyze`. Expected: PASS; rot höchstens G (ohne Ja) und vorhandene Tests zum alten Aufbau des Hinweises (unter "nicht genannt" listen).
- [ ] **Step 5: Commit** `Stufe 3a Task 12: Übersicht und Imbiss mit offener Bestellung (Punkte 6, 7, 12, 16)`.

### Task 13: Abläufe (Punkte 3, 8, 9, 11, 13, 15)

**Files:**
- Modify: `app/lib/features/orders/{order_more_sheet,restaurant_kassa,split_screen,order_panel}.dart`, `app/lib/features/kassa/{kassa_screen,cart_controller}.dart`, `app/lib/data/providers.dart`
- Test: `app/test/features/stufe_3a_points_flows_test.dart` (neu)

Regeln:
- **3:** "Tisch wechseln" im Blatt "Mehr" ist gesperrt, solange die Zwischenrechnung druckt (`InterimPrinting`).
- **8:** Beim Zurück aus der Zahl-Ansicht und aus "Getrennt" zeigt die Spalte der Bestellung im ersten Bild die Runden von vorher (kein leerer Zustand, keine Taste "Bestellen" ohne Wirkung dazwischen).
- **9:** Im Aufteilen sagt der Bildschirmleser je Zeile Menge, Namen, Optionen, Betrag und Spalte ("1 mal Huhn Bowl, XXL, 11,90 Euro, Am Tisch, tippen verschiebt auf Diese Rechnung").
- **11:** `_show` → `_reopen` → `_edit` bricht nach einem Versuch ab und zeigt die Übersicht, wenn `editOrder` nichts tut.
- **13:** Im Restaurant kommt die Frage nach dem Drucker (Bluetooth- oder USB-Erlaubnis) nach einer Ablehnung nicht öfter als im Imbiss: höchstens einmal je Start der App, bis jemand "Geräte testen" oder die Drucker-Einstellungen öffnet.
- **15:** Ein Tipp auf einen Artikel direkt nach "Neu leeren" (`clear-new`) geht nicht verloren: Die Zeile steht in "Neu" und ist gespeichert.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('3: Zwischenrechnung druckt (Drucker hält an): "Tisch wechseln" gesperrt; nach dem Druck frei', ...);
testWidgets('8: Zahl-Ansicht → Zurück: im ersten Bild danach stehen Runde 1 und Runde 2, kein leerer Zustand', ...);
testWidgets('8: "Getrennt" → Zurück: ebenso', ...);
testWidgets('9: Semantik einer Zeile links und rechts enthält Menge, Namen, Option, Betrag und Spalte', ...);
testWidgets('11: Art der Kassa wird Imbiss, während RestaurantKassa lebt: _show endet in der Übersicht, kein Hänger (pumpAndSettle kehrt zurück)', ...);
testWidgets('13: Erlaubnis abgelehnt, dreimal "Bestellen": die Frage kam genau einmal', ...);
testWidgets('15: "Neu leeren", im selben Bild Tipp auf Cola: Cola steht in "Neu" und im gespeicherten Entwurf', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/stufe_3a_points_flows_test.dart`. Expected: FAIL (sieben Tests). Ist einer schon grün, beschreibt er den Fehler nicht: so lange schärfen, bis er auf dem Stand vor der Änderung rot ist, oder im Bericht belegen, dass der Fehler nicht mehr besteht.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Run: die neue Datei, dazu `test/features/order_more_test.dart`, `order_pay_test.dart`, `order_split_screen_test.dart`, `order_screen_test.dart`, `printer_access_test.dart`, `cart_target_test.dart`, `flutter analyze`. Expected: PASS, die vorhandenen ohne Änderung.
- [ ] **Step 5: Commit** `Stufe 3a Task 13: Abläufe (Punkte 3, 8, 9, 11, 13, 15)`.

### Task 14: Fehlende Tests aus Stufe 2 (Punkt 17)

**Files:**
- Create: `app/test/features/stufe_2_gaps_test.dart`, `app/test/data/stufe_2_gaps_repository_test.dart`
- Modify (nur ergänzen): `app/test/features/order_crash_test.dart`, `app/test/features/l10n_orders_test.dart`; Stelle H in `app/test/features/printer_settings_test.dart`

Regeln: Diese Aufgabe schreibt Tests. Findet ein Test einen Fehler im Code, wird er im selben Commit behoben und im Bericht genannt. In vorhandenen Dateien kommen nur neue Tests und neue Erwartungen dazu.

- [ ] **Step 1: Die Tests schreiben**

```dart
// stufe_2_gaps_test.dart
testWidgets('abgelehnte Karte bei einem Bon aus einer Bestellung: Sperre weg, pending weg, Stück weiter offen', ...);
testWidgets('Karte bezahlt, aber finalizeCardSale wirft: Sperre bleibt, Zahlung unklar', ...);
testWidgets('Rabatt und Gutschein-Einlösen im Entwurf einer Bestellung werden abgelehnt', ...);
testWidgets('"Bestellen" scheitert beim Speichern, zweiter Tipp: dieselbe roundId geht an placeRound (genau eine Runde)', ...);
testWidgets('zweiter Tipp auf "Stornieren", während gespeichert wird: ein Eintrag; Speicherfehler zeigt cancel-failed', ...);
testWidgets('"Bestellen" nach einem Tischwechsel druckt "Tisch 8"', ...);
testWidgets('"Tisch wechseln" bei gesperrter Bestellung: gesperrt, mit dem Satz zur Kartenzahlung', ...);
testWidgets('Bon-Detail eines stornierten Bons aus einer Bestellung zeigt den Zustand "storniert"', ...);
testWidgets('"Nächste Rechnung" mit genau einem Stück führt zu "Getrennt"', ...);
testWidgets('Tippflächen ab 48 dp: Blatt "Mehr", Blatt "Zahlen", "Tisch wechseln", Karte "Tische"', ...);
// stufe_2_gaps_repository_test.dart
test('Imbiss im Abschluss: Tag mit einer offenen Bestellung aus einem Storno zählt sie mit Betrag (nicht trivial wahr)', ...);
// order_crash_test.dart (ergänzen)
test('Absturz bei Karte: alle Tabellen vor und nach dem Neustart gleich, auch order_events und outbox Zeile für Zeile', ...);
// l10n_orders_test.dart (ergänzen)
test('Arabisch: in jedem geprüften Bild wird mindestens ein Betrag gefunden', ...);
```

- [ ] **Step 2: Laufen lassen.** Run: `cd app && ~/flutter/bin/flutter test test/features/stufe_2_gaps_test.dart test/data/stufe_2_gaps_repository_test.dart test/features/order_crash_test.dart test/features/l10n_orders_test.dart`. Expected: PASS oder ein belegter Fehler im Code, der dann behoben wird.
- [ ] **Step 3: Stelle H** (nur mit Nikos Ja): Der Test "alle Tippflächen im Feld sind mindestens 48 dp hoch" scrollt zu seinem Feld; die Warnung "would not hit test" ist weg.
- [ ] **Step 4:** `flutter analyze`, dann **Commit** `Stufe 3a Task 14: fehlende Tests aus Stufe 2 (Punkt 17)`.

---

## Teil 4: Server, Zusammenspiel, Abschluss

### Task 15: Server nimmt `course_called` an

Spec 5.4 (Zum Server), 7 (Server).

**Files:**
- Create: `server/migrations/0007_course_called.sql`, `shared/fixtures/sync/order_events_courses.json`, `server/test/push_order_event_course.test.ts`, `app/test/sync/order_event_course_sync_test.dart`
- Modify: `server/src/device/push_order_event.ts`; Stelle B in `server/test/migrate.test.ts`

Regeln:
- `0007`: Die Prüfung der Art in `order_events` nimmt zusätzlich `course_called` an (Prüfung ersetzen, keine Zeile ändern). Der Schritt läuft auf einer Datenbank mit Stand `0006` und Einträgen aus 1.13.0 ohne Verlust und nur einmal.
- `ORDER_EVENT_KINDS` bekommt `course_called`. Sonst ändert sich am Server nichts: Bons, `v: 3`, `v: 4`, alle anderen Wege.
- `order_events_courses.json`: die Einträge von "Tisch 5 mit Gängen" (Runde mit Station und Gang, `course_called`), so wie das Tablet sie sendet. Das Tablet erzeugt genau diese Datei (`order_event_course_sync_test.dart` vergleicht), der Server nimmt genau sie an.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```ts
// push_order_event_course.test.ts
test('course_called kommt an und steht mit Gang und Mengen in order_events', …);
test('derselbe Eintrag zweimal gesendet: einmal gespeichert, beide Antworten gut', …);
test('round mit station und course je Zeile kommt unverändert an (Einzelheiten Byte für Byte)', …);
test('eine unbekannte Art wird weiter abgelehnt', …);
test('Sendung eines Tablets mit 1.13.0 (shared/fixtures/sync/order_events.json) geht wie vorher', …);
test('0007 auf Stand 0006 mit Einträgen: nichts geht verloren, läuft nur einmal', …);
```
```dart
// order_event_course_sync_test.dart
test('Tisch 5 mit Gängen und Abruf: die gesendeten Einträge sind genau order_events_courses.json', ...);
test('ohne Stationen und Gänge: die gesendeten Einträge sind genau order_events.json aus 1.13.0', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `server/tool/test-db.sh start && cd server && npx vitest run test/push_order_event_course.test.ts`. Expected: FAIL (Art abgelehnt).
- [ ] **Step 3: Umsetzen.** Stelle B nur mit Nikos Ja.
- [ ] **Step 4: Laufen lassen.** Run: `cd server && npx vitest run test/push_order_event_course.test.ts test/push_order_event.test.ts test/sync_orders.test.ts test/migrate.test.ts test/schema.test.ts && npm run typecheck`; `cd app && ~/flutter/bin/flutter test test/sync/`. Expected: PASS; rot höchstens B (ohne Ja).
- [ ] **Step 5: Commit** `Stufe 3a Task 15: Server nimmt course_called an (Migration 0007)`.

### Task 16: Ganzer Abend, Absturz, Zufall, fünf Sprachen

Spec 7 (alle Punkte).

**Files:**
- Create: `app/test/features/station_evening_test.dart`, `app/test/features/station_crash_test.dart`, `app/test/data/course_random_test.dart`, `app/test/features/l10n_stufe_3a_test.dart`, `app/test/golden/stufe_3a_l10n_golden_test.dart`
- Modify: `app/test/features/stufe_3a_off_test.dart` (vervollständigen)

- [ ] **Step 1: Die Tests schreiben**

```dart
// station_evening_test.dart
testWidgets('ein Abend mit Bar und Küche und Gängen: drei Tische, Nachbonieren, Storno, Abruf, getrennt zahlen, Tischwechsel, '
    'ein ausverkaufter Artikel, Tagesabschluss. Am Ende: jede Zeile mit Station steht auf genau einem Rundenzettel ihrer Station '
    'und auf keinem einer anderen; jede Zeile aus Gang 2 oder 3 auf genau einem Zettel ABRUF; Summen des Tages wie ohne Stationen; '
    'nichts mehr gesperrt; replayOrder jeder Bestellung gleich der Datenbank', ...);
// station_crash_test.dart
test('Absturz nach "Runde gespeichert" vor dem Druck, zwei Stationen: nach dem Neustart zwei Hinweise, nichts druckt von selbst; '
    '"Drucken" je Zettel genau einmal', ...);
test('Absturz nach callCourse vor dem Druck: Hinweis für den Zettel ABRUF; Gang ist abgerufen; "Drucken" druckt ihn einmal', ...);
test('Absturz mitten im Tagesabschluss: Sperren und Tag passen zusammen', ...);
// course_random_test.dart (fester Startwert, 300 Folgen)
test('zufällige Folgen aus Bonieren mit Trennlinien, Bestellen, Abrufen, Stornieren, Zahlen, Tischwechsel, Storno eines Bons: '
    'nie ist eine Bestellung zu Ende, solange etwas wartet; jede wartende Zeile lässt sich abrufen; abgerufen sinkt nie; '
    'ordered = paid + cancelled + open; replayOrder gleich der Datenbank; je Eintrag und Station höchstens ein Zettel', ...);
// l10n_stufe_3a_test.dart
testWidgets('jeder neue Bildschirm in de, en, zh, tr, ar: kein deutsches Wort außer Eigennamen in den vier anderen Sprachen, '
    'kein Überlauf bei 1024 x 600 und bei Schrift 1,3; Arabisch von rechts nach links', ...);
```

Bilder (neu, `stufe_3a_l10n_golden_test.dart`): Karte "Küche" mit Bar, Bestellung mit Gängen, Kachel mit "wartet", Blatt "Ausverkauft", Imbiss mit offener Bestellung, je in en, zh, tr, ar (hell).

`stufe_3a_off_test.dart` vervollständigen: Liste aller neuen Schlüssel aus Task 6 bis 13; Imbiss und Restaurant ohne weitere Station, Gänge aus, nichts ausverkauft: kein neuer Schlüssel außer `station-add` (Einstellungen, Chef), `courses-toggle` (Einstellungen, Restaurant); Bon, Küchenbon, Zettel der Bestellung, Entwurf, Protokoll Byte für Byte wie in 1.13.0.

- [ ] **Step 2: Laufen lassen.** Run: `cd app && ~/flutter/bin/flutter test test/features/station_evening_test.dart test/features/station_crash_test.dart test/data/course_random_test.dart test/features/l10n_stufe_3a_test.dart test/features/stufe_3a_off_test.dart`. Expected: PASS. Ein roter Test hier ist ein Fehler im Code: beheben (Fehler zuerst mit einem kleinen Test in der Datei der betroffenen Aufgabe festhalten), im Bericht nennen.
- [ ] **Step 3:** Jedes neue Bild ansehen (Read) und im Bericht je Bild einen Satz schreiben, was zu sehen ist und ob etwas abgeschnitten ist.
- [ ] **Step 4:** `flutter analyze`, dann **Commit** `Stufe 3a Task 16: ganzer Abend, Absturz, Zufall, fünf Sprachen`.

### Task 17: Erlaubte alte Stellen, Version 1.14.0, Prüfliste, Nachträge

**Files:**
- Create: `docs/testen/stufe-3a-pruefliste.md`
- Modify: `app/pubspec.yaml` (`1.14.0+16`), `PRODUCT.md`, die Spec (Nachträge), alle Stellen A bis I, die noch offen sind

Regeln:
- **Nur mit Nikos Ja** (steht im Auftrag): alle Stellen A bis I nachholen, die frühere Aufgaben in ihren `old-tests.md` unter "genannt, ohne Ja" gelistet haben, und Stelle C (51 Bilder mit der Versionsnummer neu erzeugen: nur diese Dateien mit `--update-goldens`, danach `git status app/test/golden/goldens` prüfen: nur die genannten Familien sind geändert). Jede geänderte Stelle in `old-tests.md`. Ohne Ja: Version, Prüfliste und Nachträge machen, die Stellen rot lassen und im Bericht nennen.
- Was in "nicht genannt" steht, bleibt rot und kommt als Liste in den Bericht (für eine neue Karte an Niko).
- Prüfliste (`docs/testen/stufe-3a-pruefliste.md`, Muster `stufe-2-pruefliste.md`): einfache Worte, in einem Zug am Tablet machbar, Teile: A Update (nichts ist anders), B Station "Bar" einrichten und bestellen, C Drucker der Bar aus ("Küchenbon fehlt: Bar"), D Gänge (bonieren, "WARTEN", abrufen, "ABRUF", vor dem Dessert zahlen), E Ausverkauft (sperren, Storno "Ist aus", Tagesabschluss), F Imbiss mit offener Bestellung, G die kleinen Punkte, die man sieht (1, 2, 6, 16). Der Server ist beim Test schon neu.
- Nachträge in der Spec, Abschnitt "10. Nachträge aus dem Bau": jede Abweichung und jede Festlegung aus dem Bau (aus dem Ledger), dazu was offen bleibt ("bald beheben").
- `PRODUCT.md`: Stationen, Gänge, ausverkauft in zwei bis drei Sätzen.

- [ ] **Step 1:** Version setzen, `flutter analyze`, `cd app && ~/flutter/bin/flutter test test/features/stufe_3a_off_test.dart test/data/migration_v11_test.dart`.
- [ ] **Step 2:** Stellen A bis I (nur mit Ja), `old-tests.md` schreiben.
- [ ] **Step 3:** Prüfliste, Nachträge, `PRODUCT.md`.
- [ ] **Step 4:** Commit `Stufe 3a Task 17: Version 1.14.0, Prüfliste, Nachträge`, Push. Die ganzen Suiten laufen auf GitHub (`app`, `server`); das Ergebnis liest der Steuernde.
