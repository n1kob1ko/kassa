# Stufe 3b: Räume, Tischplan, Allergene Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bis zu sechs Räume mit eigenen Tischnummern, ein Tischplan je Raum auf einem Raster, die 14 Hauptallergene je Artikel (Datei, Schalter, Abgleich, Blatt in der Kassa, gedruckte Liste) und die zwölf offenen Punkte aus Stufe 3a. Wer nichts einstellt, merkt nichts: Ohne Raum und ohne erfasste Allergene ist jeder Bildschirm und jeder Ausdruck wie in 1.14.0.

**Architecture:** Räume liegen als JSON-Liste in der Zeile der Einstellungen (`RegisterSettings.rooms`), wie die Stationen seit 3a. Eine einzige reine Regel (`TableLayout`) beantwortet, welche Tische es gibt und zu welchem Raum sie gehören; Übersicht, "Tisch wechseln" und Einstellungen fragen nur dort. Eine Bestellung kennt weiter nur Art und Nummer, darum bleiben Bon, Küchenzettel, Protokoll und Abgleich unberührt. Der Plan ist Teil des Raums (`Room.plan`, je Tischnummer ein Platz auf einem Raster 12 x 6). Allergene sind ein Feld am Artikel mit drei Zuständen (kein Wert, leer, Buchstaben) und gehen den Weg der Kennzeichen: Änderung am Tablet in die Liste "noch zu senden", Server merkt Wert und Zeitpunkt, Abruf liefert das Feld. Alle Aufrufe aus 1.14.0 behalten ihre Signatur; Neues ist eine neue Methode daneben. Die ersten zwei Aufgaben ändern nur Daten und Regeln, danach kommen die Bildschirme.

**Tech Stack:** Flutter (flutter_riverpod 3, drift, `package:material_ui`, gen-l10n), Fastify + PostgreSQL (TypeScript, Node 22, zod, vitest).

**Spec:** `docs/superpowers/specs/2026-11-30-stufe-3b-raeume-tischplan-allergene-design.md`. Wer eine Aufgabe umsetzt, liest den genannten Abschnitt der Spec mit. Die Stufen 1a, 1b, 2 und 3a sind gebaut und gelten weiter (`docs/superpowers/specs/2026-11-29-stufe-3a-stationen-gaenge-ausverkauft-design.md`).

## Global Constraints

- Zweig `claude/project-thread-jyl5f5`. Kein PR. Unteragenten rollen nichts aus und laden nichts hoch: weder Server noch Installationsdatei.
- Plan und alle Doku auf Deutsch mit einfachen Worten. Namen im Code englisch. Texte an der Kassa deutsch mit österreichischen Begriffen (bonieren, Bon, Storno).
- Jeder neue Text an der Kassa steht in allen fünf ARB-Dateien (`de`, `en`, `zh`, `tr`, `ar`), Schlüssel englisch in lowerCamelCase mit Bereich vorn (`room…`, `plan…`, `allergen…`). Nach jeder Änderung an den ARB-Dateien: `~/flutter/bin/flutter gen-l10n` (die Datei `build/l10n_untranslated.json` bleibt leer) und `~/flutter/bin/dart run tool/l10n_review.dart` (sonst scheitert `test/l10n_review_test.dart`; die Listen in `docs/uebersetzungen/*.md` gehören in denselben Commit). Jede neue Übersetzung, bei der das Wort unsicher ist, kommt in `tool/l10n_review.dart` unter "Unsicher". **Alle 14 Namen der Allergene in en, zh, tr und ar stehen unter "Unsicher"** (Spec 5.3, letzter Absatz).
- Wörter (de = en, zh, tr, ar). Raum = Room, 区域, Bölüm, قسم. Raum hinzufügen = Add room, 添加区域, Bölüm ekle, إضافة قسم. Raum entfernen = Remove room, 删除区域, Bölümü kaldır, إزالة القسم. Erster Tisch = First table, 起始桌号, İlk masa, أول طاولة. Anzahl = Count, 数量, Adet, العدد. "Tisch 20 bis 27" = "Tables 20 to 27", "20 至 27 号桌", "Masa 20 - 27", "الطاولات 20 إلى 27". Anordnen = Arrange, 摆放, Yerleştir, ترتيب. Fertig = Done, 完成, Bitti, تم. Aus dem Plan nehmen = Take off the plan, 移出平面图, Plandan çıkar, إزالة من المخطط. Namen der Räume: Lokal = Dining room, 店内, Salon, الصالة. Gastgarten = Garden, 花园, Bahçe, الحديقة. Terrasse = Terrace, 露台, Teras, التراس. Bar = Bar, 吧台, Bar, البار. Saal = Hall, 大厅, Büyük salon, القاعة. Stüberl = Parlour, 小厅, Küçük oda, الغرفة الصغيرة. Wintergarten = Conservatory, 阳光房, Kış bahçesi, الحديقة الشتوية. Oben = Upstairs, 楼上, Üst kat, الطابق العلوي. Keller = Cellar, 地下室, Bodrum katı, القبو. Nebenraum = Side room, 侧厅, Yan oda, الغرفة الجانبية. Allergene = Allergens, 过敏原, Alerjenler, مسببات الحساسية. Nicht erfasst = Not recorded, 未登记, Girilmedi, غير مسجّلة. Keine = None, 无, Yok, لا يوجد. Allergenliste drucken = Print allergen list, 打印过敏原表, Alerjen listesini yazdır, طباعة قائمة مسببات الحساسية. Die 14 Namen: A Glutenhaltiges Getreide = Cereals containing gluten, 含麸质谷物, Gluten içeren tahıllar, حبوب تحتوي على الغلوتين. B Krebstiere = Crustaceans, 甲壳类, Kabuklular, القشريات. C Ei = Egg, 蛋类, Yumurta, البيض. D Fisch = Fish, 鱼类, Balık, السمك. E Erdnuss = Peanut, 花生, Yer fıstığı, الفول السوداني. F Soja = Soy, 大豆, Soya, الصويا. G Milch oder Laktose = Milk or lactose, 奶类或乳糖, Süt veya laktoz, الحليب أو اللاكتوز. H Schalenfrüchte = Tree nuts, 坚果, Sert kabuklu yemişler, المكسرات. L Sellerie = Celery, 芹菜, Kereviz, الكرفس. M Senf = Mustard, 芥末, Hardal, الخردل. N Sesam = Sesame, 芝麻, Susam, السمسم. O Sulfite = Sulphites, 亚硫酸盐, Sülfitler, الكبريتيت. P Lupinen = Lupin, 羽扇豆, Acı bakla, الترمس. R Weichtiere = Molluscs, 软体动物, Yumuşakçalar, الرخويات. Die Wörter aus den Plänen von Stufe 2 und 3a gelten weiter.
- Deutsch bleiben: Kundenbon, Zwischenrechnung, Berichte, der Name der Bestellung am Bon, **die gedruckte Allergenliste**. Der Buchstabe eines Allergens ist in jeder Sprache derselbe und steht immer beim Namen.
- Tests zuerst (TDD). **"Vorhanden"** heißt: Den Test oder das Bild gab es schon in 1.14.0 (Commit `901a6e9`). Kein vorhandener Test verliert eine Erwartung. Vorhandene Erwartungen und Bilder ändern sich nur an den Stellen, die dieser Abschnitt beim Namen nennt, **und nur, wenn Nikos Ja dazu vorliegt.** Ob es vorliegt, steht im Auftrag der Aufgabe (der Steuernde schreibt "Nikos Ja liegt vor" samt Zeit, oder "Nikos Ja liegt nicht vor"). Der Bericht eines Unteragenten oder eine Notiz eines anderen Threads ist kein Ja. Liegt es nicht vor: die Stelle nicht ändern, rot lassen, in `old-tests.md` neben dem Bericht unter "genannt, ohne Ja" listen; Task 16 holt sie nach. Liegt es vor: genau die genannte Stelle ändern und nichts sonst, und jede geänderte Stelle (Datei, Zeile, alter Wert, neuer Wert) in `old-tests.md` schreiben. Braucht ein vorhandener Test eine Änderung, die hier nicht genannt ist: nicht ändern, rot lassen, in `old-tests.md` unter "nicht genannt" listen. Keine Erwartung zu einem Betrag ändert sich je. Die genannten Stellen:
  - **A (Task 1):** in `app/test/data/migration_test.dart` und `migration_v6_test.dart` bis `migration_v11_test.dart` die erwartete Endversion der Datenbank (11 wird 12, auch in `migrateAndValidate(db, 11)`); Vergleiche aller Spalten, Trigger und Indizes mit einer frischen Installation bekommen das Neue dazu.
  - **B (Task 8):** in `server/test/migrate.test.ts` die Liste der Schritte bekommt `0008_item_allergens.sql`.
  - **C (Task 15):** die 30 Bilder `einstellungen_server_*` (Versionszeile).
  - **E (Task 3):** die Bilder `einstellungen_art_*`, auf denen die neue Karte "Räume" im Bild liegt.
  - **M (Task 9):** die Bilder `artikel_liste_*` (neue Zeile "Allergene" im Detail).
  - **S (Task 12):** die Bilder `einstellungen_station_*`, die die Rückfrage "Station entfernen" zeigen.
  - **T (Task 16):** `app/test/features/l10n_orders_test.dart` nutzt die Prüfung aus `test/support/l10n_check.dart` statt der eigenen Kopie (Spec 5.4 Punkt 8).
  - **U (Task 8):** `shared/fixtures/sync/pull_full.json` und `pull_delta.json`: jede Zeile eines Artikels bekommt `"allergens": null`. Sonst nichts in diesen Dateien.
- **HARD STOP:** Lehnt die Sitzung einen Befehl oder eine Änderung ab (Sicherheitsprüfung, Berechtigung), wird nichts umgangen: nicht derselbe Schritt auf anderem Weg, kein anderer Dateiname, kein anderes Werkzeug, kein Weiterreichen an einen anderen Agenten. Die Aufgabe endet mit `BLOCKED` und dem Wortlaut der Ablehnung. `.claude/settings.json` gehört Niko und wird nie angefasst. `app/test/golden/failures/` wird nie geleert. Nichts wird gelöscht außer Dateien, die die Aufgabe selbst angelegt hat. Kein `dart format`: neue Zeilen stehen von Hand im Stil der Datei. Außerhalb des Repos liest eine Aufgabe nur Dateien, die ihr Auftrag einzeln beim Namen nennt.
- **Nichts eingestellt, nichts anders.** Ohne Raum und ohne erfasste Allergene ist kein Tipp, kein Bildschirm, kein Ausdruck, kein gespeicherter Entwurf und kein Eintrag im Protokoll anders als in 1.14.0, im Imbiss und im Restaurant. Neu sichtbar sind dann genau zwei Dinge: die Karte "Räume" mit `room-add` in den Einstellungen (nur "Restaurant") und die Zeile `detail-allergens` im Detail unter "Artikel". `test/features/stufe_3b_off_test.dart` (Task 1), `stufe_3a_off_test.dart`, `stufe_2_off_test.dart`, `stufe_1a_off_test.dart` und `stufe_1b_off_test.dart` bleiben in jeder Aufgabe grün; vorhandene Bilder ändern sich nur an den Stellen C, E, M und S.
- **Alte Aufrufe bleiben.** Tests aus 1.14.0 leiten von `OrderRepository`, `OrderKitchen`, `SaleService`, `SettingsRepository`, `DayRepository`, `CatalogRepository`, `OutboxRepository` und `CartController` ab und setzen `KitchenService` und `ReceiptPrinter` ganz ein (`FakeKitchenService`, `FakePrinter` in `test/support/fake_devices.dart`; `_ThrowingPrinter` in `test/features/device_test_test.dart` setzt `ReceiptPrinter` direkt ein). Darum behält jede Methode dieser Klassen aus 1.14.0 ihre Signatur Zeichen für Zeichen (kein neuer Parameter, auch kein wahlfreier), **`ReceiptPrinter` und `KitchenService` bekommen keine neue Methode**, und die App ruft die alten Methoden weiter an denselben Stellen, außer wo dieser Plan eine Stelle beim Namen nennt. Neues an den übrigen Klassen ist eine neue Methode mit neuem Namen. Freie Funktionen und Konstruktoren (`Item`, `Catalog`, `RegisterSettings`, `WireItem`, `LateKitchenTicket`, `TablesScreen`, `MoveTableSheet`) dürfen wahlfreie Parameter bekommen, deren Vorgabe das Verhalten von 1.14.0 ergibt.
- Feste Regeln, im Code geprüft und getestet: Tischnummern sind 1 bis 99 und über alle Räume eindeutig. Kein Tisch mit offener Bestellung ist je unsichtbar oder nicht tippbar. Eine offene Bestellung verliert nie ihren Tisch. Jeder Tisch eines Raums ist im Plan oder in der Reihe darunter, nie in beiden und nie in keinem. "Nicht erfasst" und "keine" sind auf dem ganzen Weg zwei Zustände. Die Regeln aus Stufe 2 und 3a gelten weiter.
- Datenbank am Tablet: Version 11 wird 12, mit Migration und Test auf einer Datenbank aus 1.14.0 (`test/data/fixtures/kassa_v11.sqlite`). Der Schlüssel der Installationsdatei wird nicht angefasst. `app/lib/rksv/` wird nicht angefasst. Die Form des Bons ändert sich nicht (`v: 3`, `v: 4`). `shared/fixtures` ändert sich nur um neue Dateien und an Stelle U.
- Version: App `1.15.0+17`, Server-Migration `0008`. `0001` bis `0007` nie ändern.
- Nur Tippen: kein neues Textfeld. `test/no_text_field_test.dart` bleibt, wie es ist. Tippflächen mindestens 48 dp, Zähler und Schalter dieser Stufe 56 dp. Farben und Maße nur aus `KassaTokens`/`KassaColors`. Jedes Zeichen auf einer Kachel oder im Plan hat Text für Vorlese-Hilfen, nicht nur Farbe. Neue Bildschirme gehen hell und dunkel, bei Schrift 1,3, von rechts nach links (Arabisch) und auf 1024 x 600.
- Neue Bild-Tests nutzen `testWidgets` oder `expectGoldenImage` (`test/support/golden_image.dart`). `matchesGoldenFile` in einem schlichten `test()` kann nicht scheitern und ist verboten.
- Tests laufen so: am Tablet einzelne Dateien mit `cd app && ~/flutter/bin/flutter test <pfad>`; am Server `server/tool/test-db.sh start`, dann `cd server && npx vitest run test/<datei>` und `npm run typecheck`. Die ganzen Suiten laufen auf GitHub (Workflows `app` und `server`) nach einem Push. Nie Flutter-Tests starten, während im selben Ordner ein APK-Bau läuft.
- Kleine Helfer in den Test-Beispielen, die es noch nicht gibt, entstehen im selben Schritt: in der Test-Datei selbst, oder in `test/support/`, wenn eine zweite Datei sie braucht. Sie enthalten keine Erwartungen. Vorhandene Helfer: `pumpKassa`, `pumpKassaWith`, `setSettings`, `cartOf`, `tapKeys`, `textOf`, `buttonOf`, `queryRows`, `printerOf`, `shop` (`test/support/sales.dart`, `kassa_pump.dart`), die Helfer für Bestellungen in `test/support/orders.dart`, für Stationen in `test/support/stations.dart`, für Einstellungen und Artikel in `settings_pump.dart` und `items_pump.dart`, für Sprachen `checkScreen` in `l10n_check.dart`. Neue gemeinsame Helfer für Räume kommen nach `test/support/rooms.dart` (Task 2 legt sie an).
- Nach Änderungen an `database.dart`: `~/flutter/bin/dart run build_runner build`. `flutter analyze` ohne Befund vor jedem Commit.
- Commit-Nachrichten deutsch, Form `Stufe 3b Task N: <was>`. Jede endet mit den zwei Zeilen `Co-Authored-By` und `Claude-Session`, die der Auftrag der Aufgabe nennt.
- Das Repo ist öffentlich: keine Schlüssel, keine Server-Adresse, keine echten Umsätze, keine echten Firmen. Beispiele sind erfunden ("Beispiel-Gasthaus").

## Review Focus

1. **Raum geändert oder entfernt, während Bestellungen offen sind:** Kein Zähler und kein "Entfernen" lässt einen besetzten Tisch aus allen Räumen fallen. Steht doch eine offene Bestellung an einer Nummer ohne Raum (alte Daten, von Hand geändertes JSON), steht sie im ersten Raum am Ende und lässt sich öffnen (Tests in Task 2 und 4).
2. **Unlesbare oder widersprüchliche Räume in der Datenbank:** doppelte Namen, überschneidende Bereiche, ein Platz außerhalb des Rasters, zwei Tische auf demselben Feld, ein Platz für eine Nummer außerhalb des Raums. Lesen wirft nie, das Fehlerhafte fällt weg, und die betroffenen Tische stehen in der Reihe unter dem Plan (Tests in Task 1 und 5).
3. **Allergene über Versionen hinweg:** Abruf ohne das Feld (Server ohne 0008) lässt den Wert am Tablet stehen; ausdrückliches `null` setzt auf "nicht erfasst"; eine Änderung, die noch auf das Senden wartet, überschreibt der Abruf nicht; lehnt ein alter Server die Änderung ab, bleibt der Wert am Tablet (Tests in Task 7 und 8).
4. **Speisekarten-Datei ohne den Schlüssel `allergene`, neu eingespielt:** Was am Tablet oder am Server erfasst ist, bleibt, auch "keine". Ein Artikel, der neu dazukommt, ist "nicht erfasst" und nicht "keine" (Tests in Task 7 und 8).
5. **Kleiner Bildschirm:** 1024 x 600 mit Schrift 1,3, sechs Räume, Arabisch. Die Reihe der Räume bricht um oder rollt und schneidet keinen Namen ab; ein Feld im Plan ist nie unter 48 dp, der Plan rollt; die 14 Schalter der Allergene sind alle erreichbar und "Speichern" bleibt sichtbar (Tests in Task 4, 5, 9, 10 und 14).

---

## File Structure

Neu am Tablet (`app/lib/`):

| Datei | Aufgabe der Datei |
| --- | --- |
| `domain/room.dart` | Namen der Räume, `Room`, `TablePlace`, `TableShape`, das Raster, Säubern und JSON, die Regeln für "Erster Tisch", "Anzahl" und einen Platz im Plan, `TableLayout`. Reines Dart |
| `domain/allergen.dart` | Die 14 Buchstaben, deutsche Namen, Lesen und Schreiben der drei Zustände, Lesen aus der Datei. Reines Dart |
| `domain/allergen_list_layout.dart` | Die gedruckte Allergenliste als `List<PrintOp>` |
| `data/room_settings.dart` | `RegisterSettings.tableLayout` und was die Einstellungen sonst zu Räumen fragen |
| `features/settings/room_section.dart` | Karte "Räume" mit einem Block je Raum |
| `features/settings/room_name_sheet.dart` | Blatt "Raum hinzufügen": Name aus der festen Liste |
| `features/orders/room_tabs.dart` | Reihe der Räume in der Übersicht, gewählter Raum |
| `features/orders/floor_plan.dart` | Der Plan eines Raums (zeigen) |
| `features/orders/floor_plan_arrange.dart` | "Anordnen" |
| `features/items/allergen_sheet.dart` | Blatt mit den 14 Schaltern |
| `features/items/allergen_print.dart` | Taste "Allergenliste drucken" und ihr Ablauf |
| `ui/room_texts.dart`, `ui/allergen_texts.dart` | Name eines Raums und eines Allergens in der Bediensprache (aus `L10n`) |

Geändert am Tablet: `data/database.dart` (Version 12), `data/{settings,catalog,outbox}_repository.dart`, `data/providers.dart`, `domain/{catalog,menu_import}.dart`, `sync/{wire,server_changes}.dart`, `devices/device_providers.dart`, `features/orders/{tables_screen,move_table_sheet,order_kitchen}.dart`, `features/settings/{settings_screen,register_kind_section,station_block,printer_panel}.dart`, `features/items/{item_detail,item_row,items_screen}.dart`, `features/kassa/{sold_out_sheet,kassa_screen,late_kitchen,item_tile,cart_panel,customer_form}.dart`, `ui/{tokens,language_picker}.dart`, `features/orders/cancel_sheet.dart` (nur Kommentar), `l10n/app_*.arb`, `pubspec.yaml`.

Server: neu `server/migrations/0008_item_allergens.sql`; geändert `server/src/device/{push_item_change,pull}.ts`, `server/src/menu/{parse_menu,import_menu}.ts`. Gemeinsam: neu `shared/fixtures/menu/{inputs,expected}/allergene*.json` und `fehler-allergen-unbekannt.json`, `shared/fixtures/sync/item_allergens.json`.

Doku: neu `docs/testen/stufe-3b-pruefliste.md`; geändert die Spec (Nachträge), `PRODUCT.md`.

Beispiel in den Tests: "Beispiel-Gasthaus" mit `tableCount` 12. Räume: Lokal (Tisch 1 bis 12), Gastgarten (Tisch 20 bis 27). Plan im Lokal: Tisch 1 Quadrat auf (0,0), Tisch 2 rund auf (2,0), Tisch 3 quer auf (4,0) (belegt (4,0) und (5,0)), Tisch 4 hoch auf (0,2) (belegt (0,2) und (0,3)); Tisch 5 bis 12 ohne Platz. Speisekarte aus `app/test/support/sales.dart`: Huhn Bowl mit `{A, F, N}`, Cola mit "keine", Teigtaschen nicht erfasst.

---

## Teil 1: Daten und Regeln

### Task 1: Datenbank 12 am Tablet, Räume und Allergene als Daten

Spec 5.5, 7 (Umstellung, "nichts eingestellt").

**Files:**
- Create: `app/tool/make_kassa_v11_fixture.dart`, `app/test/data/fixtures/kassa_v11.sqlite`, `app/test/data/migration_v12_test.dart`, `app/drift_schemas/drift_schema_v12.json`, `app/test/data/generated_migrations/schema_v12.dart`, `app/lib/domain/room.dart`, `app/lib/domain/allergen.dart`, `app/test/domain/room_test.dart`, `app/test/domain/allergen_test.dart`, `app/test/features/stufe_3b_off_test.dart`
- Modify: `app/lib/data/database.dart` (+ `.g.dart`), `app/lib/data/settings_repository.dart`, `app/lib/domain/catalog.dart`, `app/lib/data/catalog_repository.dart` (nur Lesen der neuen Spalte), `app/test/data/generated_migrations/schema.dart`
- Test: die neuen Dateien; `app/test/data/settings_repository_test.dart` und `catalog_repository_test.dart` (neue Tests ans Ende)

**Interfaces:**
- Produces:

```dart
// domain/room.dart (importiert nichts aus data/)
const maxRooms = 6;
const roomKeys = ['lokal', 'gastgarten', 'terrasse', 'bar', 'saal', 'stueberl', 'wintergarten', 'oben', 'keller', 'nebenraum'];
const planColumns = 12;
const planRows = 6;
const newRoomTables = 8;                       // Vorgabe für jeden weiteren Raum

enum TableShape { square, round, wide, tall } // wide: 2 breit, 1 hoch; tall: 1 breit, 2 hoch
extension TableShapeSize on TableShape { int get width; int get height; }

class TablePlace {
  const TablePlace({required this.x, required this.y, this.shape = TableShape.square});
  final int x, y;                              // linke obere Ecke, 0-basiert
  final TableShape shape;
  Iterable<(int, int)> get cells;              // alle belegten Felder
}

class Room {
  const Room({required this.key, required this.first, required this.count, this.plan = const {}});
  final String key;
  final int first, count;
  final Map<int, TablePlace> plan;             // Tischnummer → Platz
  int get last;                                // first + count - 1
  bool contains(int table);
  List<int> get tables;                        // first..last
  bool get hasPlan;                            // mindestens ein Platz
  List<int> get unplaced;                      // Tische des Raums ohne Platz, aufsteigend
  Room copyWith({int? first, int? count, Map<int, TablePlace>? plan});
  Map<String, dynamic> toJson();               // {"key":…,"first":…,"count":…,"plan":{"3":{"x":4,"y":0,"shape":"wide"}}}
  static Room? fromJson(Object? raw);          // null bei Unlesbarem, wirft nie
}

/// Die Regeln aus Spec 5.5, in dieser Reihenfolge: unbekannter Name weg, doppelter Name weg (der erste bleibt),
/// Bereich außerhalb 1..99 oder count < 1 weg, Bereich überschneidet einen früheren Raum weg, mehr als sechs weg.
/// Je Raum: Platz für eine Nummer außerhalb des Raums weg, Platz außerhalb des Rasters weg, Platz auf einem
/// Feld, das ein Tisch mit kleinerer Nummer schon belegt, weg.
List<Room> cleanRooms(List<Room> rooms);
String encodeRooms(List<Room> rooms);          // JSON-Liste von cleanRooms(rooms)
List<Room> decodeRooms(String? raw);           // wirft nie; Unlesbares ergibt []

// domain/allergen.dart
const allergenLetters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'L', 'M', 'N', 'O', 'P', 'R'];
const allergenNamesDe = {'A': 'Glutenhaltiges Getreide', 'B': 'Krebstiere', 'C': 'Ei', 'D': 'Fisch', 'E': 'Erdnuss', 'F': 'Soja',
  'G': 'Milch oder Laktose', 'H': 'Schalenfrüchte', 'L': 'Sellerie', 'M': 'Senf', 'N': 'Sesam', 'O': 'Sulfite', 'P': 'Lupinen', 'R': 'Weichtiere'};
/// null = nicht erfasst, leere Menge = keine.
List<String> sortedAllergens(Set<String> letters);   // in der Reihenfolge von allergenLetters
String? encodeAllergens(Set<String>? letters);       // null → null, {} → '', {G, A} → 'A,G'
Set<String>? decodeAllergens(String? stored);        // null → null, '' → {}; unbekannte Buchstaben fallen weg; wirft nie
String allergenLettersText(Set<String> letters);     // 'A, C, G'

// domain/catalog.dart
class Item { …; final Set<String>? allergens; }      // wahlfrei, Vorgabe null; copyWith reicht den Wert durch
// RegisterSettings: neues Feld mit copyWith; withoutPrinter() und withoutKitchenPrinter() reichen es durch
final List<Room> rooms;                               // const []
```

| Tabelle (Name in der Datei) | Neu (Vorgabe) |
| --- | --- |
| `SettingsRows` | `rooms` text (`'[]'`) |
| `ItemRows` | `allergens` text, darf fehlen (kein Wert) |

Regeln für Schritt 12 (`_stepTo12`):
- Nur die zwei Spalten kommen dazu. Jeder Artikel aus 1.14.0 hat danach keinen Wert in `allergens`, die Einstellungen `rooms = '[]'`. Keine Zeile sonst ändert sich, kein Trigger und kein Index kommt dazu oder fällt weg. Die Trigger für "noch zu senden" sind dieselben wie in 1.14.0.
- `SettingsRepository.save` schreibt `rooms` als `encodeRooms(s.rooms)`; Lesen nimmt `decodeRooms`. Beide werfen nie.
- Das Lesen der Speisekarte (`CatalogRepository`, überall wo ein `Item` aus einer Zeile entsteht) füllt `Item.allergens` mit `decodeAllergens`. Geschrieben wird die Spalte erst in Task 7.
- `kassa_v11.sqlite` entsteht mit `tool/make_kassa_v11_fixture.dart` aus dem Code von 1.14.0, **bevor** `database.dart` geändert wird (Muster: `tool/make_kassa_v10_fixture.dart`; das Werkzeug läuft mit `cd app && ~/flutter/bin/flutter test tool/make_kassa_v11_fixture.dart`). Inhalt: alles aus `kassa_v10.sqlite`, dazu die Station Bar mit eigenem Drucker, eine Kategorie bei der Bar, Gänge an, "Tisch 5" offen mit wartendem 2. Gang, ein abgerufener Gang an einem zweiten Tisch, ein Artikel "heute ausverkauft", je ein Zettel der Bar in den Zuständen `failed` und `printed`.
- `stufe_3b_off_test.dart` entsteht hier nach dem Muster von `stufe_3a_off_test.dart` und trägt schon die ganze Liste der neuen Schlüssel dieser Stufe (unten). Er prüft ohne Raum und ohne Allergene: Imbiss und Restaurant durch Kassa, Übersicht "Tische", eine Bestellung mit "Tisch wechseln", langer Tipp auf einen Artikel, "Artikel" (Liste), Einstellungen. Kein neuer Schlüssel taucht auf außer `room-section`, `room-add` (nur in den Einstellungen bei "Restaurant") und `detail-allergens`, `detail-allergens-value` (nur im Detail unter "Artikel"). Bon, Küchenzettel, gespeicherter Entwurf und Protokoll eines Verkaufs und einer Bestellung sind Zeichen für Zeichen wie die Erwartungen in `stufe_3a_off_test.dart` (dieselben Helfer, dieselben Werte). Spätere Aufgaben ändern die Liste nicht, außer ein Schlüssel dieses Plans ändert sich; dann steht das im Bericht.

Die neuen Schlüssel der Stufe (ein Eintrag mit `-` am Ende steht für alle mit diesem Anfang): `room-section`, `room-add`, `room-name-sheet`, `room-name-`, `room-block-`, `room-first-`, `room-count-`, `room-range-`, `room-remove-`, `room-tables-hint`, `room-tabs`, `room-tab-`, `move-room-`, `floor-plan`, `plan-table-`, `plan-rest`, `plan-rest-`, `plan-arrange`, `plan-arrange-view`, `plan-arrange-done`, `plan-cell-`, `plan-shape-`, `plan-take-out`, `plan-no-space`, `detail-allergens`, `detail-allergens-value`, `row-allergens-`, `allergen-sheet`, `allergen-toggle-`, `allergen-save`, `allergen-reset`, `allergen-back`, `allergen-print`, `allergen-print-failed`, `sold-out-allergens`, `sold-out-allergens-`, `station-printer-search-`.

- [ ] **Step 1: `kassa_v11.sqlite` aus dem jetzigen Stand erzeugen**, Datei einchecken. `git diff --stat` zeigt danach nur das Werkzeug und die Datei.

- [ ] **Step 2: Die Tests schreiben, die scheitern**

```dart
// migration_v12_test.dart (Muster: migration_v11_test.dart)
test('11 → 12: Einstellungen, Artikel, offene Bestellungen, Zettel und Sperren aus 1.14.0 bleiben', () async {
  final db = KassaDatabase(NativeDatabase(await copyFixture('kassa_v11.sqlite')));
  expect(await userVersion(db), 12);
  expect(await rows(db, 'SELECT rooms FROM settings'), [{'rooms': '[]'}]);
  expect(await rows(db, 'SELECT DISTINCT allergens FROM items'), [{'allergens': null}]);
  expect(await rows(db, 'SELECT stations, category_stations, courses, table_count FROM settings'), fixtureSettings);   // wie vorher
  expect(await rows(db, 'SELECT id, name, price_cents, tags, favorite, in_sale FROM items ORDER BY id'), fixtureItems);
  expect(await rows(db, 'SELECT id, state, course_called, draft_json FROM orders ORDER BY id'), fixtureOrders);
  expect(await rows(db, 'SELECT id, station, state FROM kitchen_slips ORDER BY id'), fixtureSlips);
  expect(await rows(db, 'SELECT item_id FROM sold_out_items'), fixtureSoldOut);
});
test('die Trigger und Indizes sind dieselben wie in 1.14.0', ...);
test('frische Installation und Migration haben dasselbe Schema (drift_schema_v12)', ...);
// room_test.dart
test('cleanRooms: unbekannter und doppelter Name fallen weg, der erste bleibt', ...);
test('cleanRooms: Bereich 0..5, 95..104 und count 0 fallen weg', ...);
test('cleanRooms: Gastgarten 10..17 überschneidet Lokal 1..12 und fällt weg; 13..20 bleibt', ...);
test('cleanRooms: der siebte Raum fällt weg', ...);
test('cleanRooms: Platz für Tisch 30 im Lokal 1..12 fällt weg', ...);
test('cleanRooms: Platz auf (12,0), (0,6), quer auf (11,0) und hoch auf (0,5) fallen weg', ...);
test('cleanRooms: Tisch 2 auf dem zweiten Feld des queren Tisch 1 fällt weg, Tisch 1 bleibt', ...);
test('decodeRooms: kein Wert, "", "{", "[1,2]", Liste mit einem Text ergeben [] und werfen nicht', ...);
test('encode und decode: Lokal mit dem Plan aus dem Beispiel und Gastgarten kommen gleich zurück, Reihenfolge bleibt', ...);
test('unplaced: im Beispiel 5 bis 12', ...);
// allergen_test.dart
test('encode: null → null, {} → "", {G, A, C} → "A,C,G"', ...);
test('decode: null → null, "" → {}, "A,C,G" → {A, C, G}, "A,X,g" → {A}', ...);
test('es sind 14 Buchstaben und zu jedem ein deutscher Name', ...);
// settings_repository_test.dart
test('Räume: Vorgabe leer; Lokal mit Plan und Gastgarten speichern und lesen', ...);
test('unlesbares JSON in rooms ergibt die Vorgabe und wirft nicht', ...);
// catalog_repository_test.dart
test('Artikel aus 1.14.0 liest sich mit allergens == null; "" liest sich als leere Menge; "A,G" als {A, G}', ...);  // Spalte von Hand gesetzt
```

- [ ] **Step 3: Laufen lassen, sie scheitern**

Run: `cd app && ~/flutter/bin/flutter test test/data/migration_v12_test.dart test/domain/room_test.dart test/domain/allergen_test.dart`
Expected: FAIL (Version ist 11, `room.dart` und `allergen.dart` fehlen).

- [ ] **Step 4: Umsetzen.** `schemaVersion => 12`, `_stepTo12`, Schema-Dateien erzeugen wie in Stufe 3a Task 1. Stelle A (siehe Global Constraints) nur mit Nikos Ja.

- [ ] **Step 5: Laufen lassen**

Run: `cd app && ~/flutter/bin/flutter test test/data/migration_v12_test.dart test/data/settings_repository_test.dart test/data/catalog_repository_test.dart test/domain/room_test.dart test/domain/allergen_test.dart test/features/stufe_3b_off_test.dart test/features/stufe_3a_off_test.dart && ~/flutter/bin/flutter analyze`
Expected: PASS. In `test/data/` sind danach nur die Stellen aus A rot (ohne Ja) oder nichts (mit Ja).

- [ ] **Step 6: Commit** `Stufe 3b Task 1: Datenbank 12 am Tablet, Räume und Allergene als Daten`.

### Task 2: Welche Tische es gibt, und die Regeln für Räume

Spec 5.1 (Einstellungen, erster und weiterer Raum, Zähler, Entfernen), 5.2 (ein Platz im Plan), 5.5 ("eine einzige Stelle").

**Files:**
- Create: `app/lib/data/room_settings.dart`, `app/test/domain/table_layout_test.dart`, `app/test/data/room_repository_test.dart`, `app/test/support/rooms.dart`
- Modify: `app/lib/domain/room.dart`, `app/lib/data/settings_repository.dart`, `app/test/domain/room_test.dart`

**Interfaces:**
- Consumes: Task 1 (`Room`, `TablePlace`, `cleanRooms`, `RegisterSettings.rooms`).
- Produces:

```dart
// domain/room.dart
class TableLayout {
  const TableLayout({required this.tableCount, this.rooms = const []});
  final int tableCount;
  final List<Room> rooms;                       // schon gesäubert
  bool get hasRooms;
  /// Alle Tische, die es gibt. Ohne Räume 1..tableCount, mit Räumen die Bereiche in der Reihenfolge der Räume.
  List<int> get tables;
  Room? roomOf(int table);
  /// Was die Übersicht ohne Räume zeigt: 1..max(tableCount, höchste besetzte Nummer). Wie in 1.14.0.
  List<int> shownWithoutRooms(Iterable<int> occupied);
  /// Was die Übersicht in einem Raum zeigt: seine Tische aufsteigend; im ersten Raum dahinter jede besetzte
  /// Nummer, die zu keinem Raum gehört, aufsteigend.
  List<int> shownIn(String roomKey, Iterable<int> occupied);
  /// Freie Tische für "Tisch wechseln", je Raum (ohne Räume ein Eintrag mit key '').
  List<({String key, List<int> tables})> freeByRoom(Iterable<int> occupied);
}

/// Der Raum, den "Raum hinzufügen" anlegt, oder null, wenn es nicht geht (Name vergeben oder unbekannt,
/// schon sechs Räume, 99 erreicht). Erster Raum: first 1, count tableCount. Weiterer Raum: first = höchste
/// vergebene Nummer + 1, count = min(newRoomTables, 99 - höchste).
Room? proposeRoom(List<Room> rooms, String key, {required int tableCount});
/// Ob der Raum [key] auf [first] und [count] gehen darf: 1..99, count >= 1, keine Überschneidung mit einem
/// anderen Raum, und kein Tisch aus [occupied], der jetzt im Raum liegt, fällt heraus.
bool canSetRoomRange(List<Room> rooms, String key, {required int first, required int count, required Set<int> occupied});
/// Der Raum mit neuem Bereich; Plätze für Nummern außerhalb des neuen Bereichs fallen weg.
Room withRange(Room room, {required int first, required int count});
/// Ob [table] mit [place] in den Plan von [room] passt (Raster, kein Feld eines anderen Tischs).
bool canPlace(Room room, int table, TablePlace place);

// data/room_settings.dart
extension RoomSettings on RegisterSettings {
  TableLayout get tableLayout;                  // rooms durch cleanRooms
  Room? room(String key);
}

// data/settings_repository.dart, neue Methoden. Jede liest in einer Transaktion die Einstellungen und die
// offenen Tische neu und schreibt nur, wenn die Regel dann noch gilt.
class RoomInUse implements Exception { const RoomInUse(this.open); final int open; }   // offene Bestellungen im Raum
Future<bool> addRoom(String key);                                   // false: proposeRoom ergab null
Future<bool> setRoomRange(String key, {required int first, required int count});   // false: canSetRoomRange sagt nein
Future<void> removeRoom(String key);                                // wirft RoomInUse; letzter Raum: tableCount = seine höchste Nummer
Future<bool> placeTable(String roomKey, int table, TablePlace? place);   // null nimmt aus dem Plan; false: passt nicht
```

- Die offenen Tische liest das Repository selbst aus der Datenbank (offene Bestellungen der Art Tisch), wie `removeStation` es mit den Zetteln tut. Kein neuer Parameter an vorhandenen Methoden.
- `removeRoom` für einen Raum, den es nicht gibt, tut nichts. `removeRoom` des letzten Raums setzt `tableCount` auf `last` des Raums (höchstens 99).
- `test/support/rooms.dart`: `beispielRooms()` (Lokal mit dem Plan aus dem Beispiel, Gastgarten), `setRooms(tester oder container, rooms)`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// table_layout_test.dart
test('ohne Räume: tables ist 1..12; shownWithoutRooms mit besetztem Tisch 15 ist 1..15', ...);
test('mit Lokal 1..12 und Gastgarten 20..27: tables hat 20 Einträge, roomOf(21) ist gastgarten, roomOf(15) ist null', ...);
test('shownIn(lokal) mit besetztem Tisch 15 (kein Raum): 1..12, dann 15; shownIn(gastgarten): 20..27', ...);
test('freeByRoom: besetzt 3 und 21 → lokal ohne 3, gastgarten ohne 21; ohne Räume ein Eintrag mit key leer', ...);
// room_test.dart (ans Ende)
test('proposeRoom: erster Raum übernimmt 1..tableCount', ...);
test('proposeRoom: zweiter Raum nach Lokal 1..12 ist 13..20; nach Gastgarten 20..27 der dritte 28..35', ...);
test('proposeRoom: höchste Nummer 95 → count 4; höchste 99 → null; sechs Räume → null; Name vergeben → null', ...);
test('canSetRoomRange: Lokal auf count 20 überschneidet Gastgarten ab 20 → false; count 19 → true', ...);
test('canSetRoomRange: Tisch 12 besetzt → Lokal count 11 false; first 2 mit count 11 true', ...);
test('canSetRoomRange: first 0, last 100, count 0 → false', ...);
test('withRange: Lokal auf count 3 verliert den Platz von Tisch 4; Tisch 1 bis 3 behalten ihn', ...);
test('canPlace: quer auf (11,0) nein; auf das Feld von Tisch 3 nein; Tisch 3 selbst von (4,0) auf (5,0) ja', ...);
// room_repository_test.dart
test('addRoom(lokal) bei tableCount 12: Lokal 1..12; addRoom(gastgarten): 13..20; addRoom(lokal) noch einmal: false', ...);
test('setRoomRange: Gastgarten auf 20..27 geht; Lokal auf 1..25 geht nicht und ändert nichts', ...);
test('setRoomRange lässt keinen Tisch mit offener Bestellung fallen (Tisch 12 offen, Lokal auf 1..11: false)', ...);
test('removeRoom mit zwei offenen Bestellungen im Raum wirft RoomInUse(2) und ändert nichts', ...);
test('removeRoom des letzten Raums (Lokal 1..15): rooms leer, tableCount 15', ...);
test('placeTable: Tisch 5 quer auf (6,0) wird gespeichert; auf (4,0) (belegt) false; null nimmt ihn heraus', ...);
test('eine offene Bestellung behält Art und Nummer über addRoom, setRoomRange und removeRoom', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/table_layout_test.dart test/domain/room_test.dart test/data/room_repository_test.dart`. Expected: FAIL (`TableLayout` fehlt).
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dieselben Dateien, dazu `test/data/settings_repository_test.dart test/features/stufe_3b_off_test.dart` und `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `Stufe 3b Task 2: Regeln für Räume und Tische`.

---

## Teil 2: Räume

### Task 3: Karte "Räume" in den Einstellungen

Spec 5.1 (Einstellungen), 5.4 Punkt 2 (Form von "Raum entfernen").

**Files:**
- Create: `app/lib/features/settings/room_section.dart`, `app/lib/features/settings/room_name_sheet.dart`, `app/lib/ui/room_texts.dart`, `app/test/features/room_settings_test.dart`, `app/test/golden/room_settings_golden_test.dart`
- Modify: `app/lib/features/settings/settings_screen.dart`, `app/lib/features/settings/register_kind_section.dart`, `app/lib/l10n/app_*.arb`, `tool/l10n_review.dart`

**Interfaces:**
- Consumes: `SettingsRepository.addRoom`, `setRoomRange`, `removeRoom`, `RoomInUse`, `canSetRoomRange`, `proposeRoom`, `RegisterSettings.tableLayout`.
- Produces: `String roomName(L10n l, String key)` in `ui/room_texts.dart` (unbekannter Schlüssel: der Schlüssel selbst).

Was zu sehen ist:
- Die Karte `room-section` steht direkt unter `tables-section`, nur bei "Restaurant". Titel "Räume". Ändern kann nur der Chef (`sessionProvider`, wie `register_kind_section.dart` es für die Tische macht); für andere ist alles gesperrt und halb durchsichtig.
- Ohne Raum: der Satz "Mehrere Räume? Lege den ersten an." und die Taste "Raum hinzufügen" (`room-add`). Mit sechs Räumen oder wenn 99 erreicht ist, ist `room-add` gesperrt.
- `room-add` öffnet das Blatt `room-name-sheet` mit den zehn Namen als große Tasten (`room-name-<key>`, mindestens 56 dp; vergebene Namen gesperrt), Muster `station_name_sheet.dart`. Ein Tipp legt den Raum an und schließt das Blatt.
- Je Raum ein Block `room-block-<key>`: Name, Zähler "Erster Tisch" (`room-first-minus-<key>`, `room-first-value-<key>`, `room-first-plus-<key>`), Zähler "Anzahl" (`room-count-minus-<key>`, `room-count-value-<key>`, `room-count-plus-<key>`), darunter `room-range-<key>` ("Tisch 20 bis 27", bei einem Tisch "Tisch 20"), und "Raum entfernen" (`room-remove-<key>`). Tasten der Zähler 56 dp. Eine Taste ist gesperrt, wenn `canSetRoomRange` für den Schritt nein sagt.
- "Raum entfernen" fragt nach (`room-remove-back`, `room-remove-confirm`). "Entfernen" ist umrandet in der Warnfarbe, nicht die gefüllte Haupttaste. Bei `RoomInUse`: "Das geht erst, wenn in diesem Raum keine Bestellung mehr offen ist. Offen: N." (`room-remove-blocked`), nichts ändert sich.
- Solange es Räume gibt, zeigt `tables-section` statt des Zählers `table-count-*` den Satz "Die Tische stehen bei den Räumen." (`room-tables-hint`). Der gespeicherte Wert `tableCount` bleibt. Ohne Raum ist `tables-section` wie in 1.14.0.
- Räume gehen über die neuen Methoden des Repositorys, nicht über die Kopie der Einstellungen im Bildschirm (`settings_screen.dart` reicht beim Speichern nur einzelne Felder durch; ein Raum darf dabei nie verloren gehen: Test unten).

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// room_settings_test.dart
testWidgets('Imbiss: keine Karte "Räume"; Restaurant: Karte mit Satz und room-add, kein Block', ...);
testWidgets('room-add → Blatt mit zehn Namen → "Lokal": Block lokal mit Erster Tisch 1, Anzahl 12, "Tisch 1 bis 12"; tables-section zeigt room-tables-hint und keinen Zähler', ...);
testWidgets('zweiter Raum Gastgarten: 13 bis 20; im Blatt ist "Lokal" gesperrt', ...);
testWidgets('room-first-plus-gastgarten siebenmal: "Tisch 20 bis 27"', ...);
testWidgets('room-count-plus-lokal ist gesperrt, sobald Lokal an Gastgarten stößt; room-first-minus-lokal ist bei 1 gesperrt', ...);
testWidgets('Tisch 12 hat eine offene Bestellung: room-count-minus-lokal ist gesperrt', ...);
testWidgets('Raum entfernen: Rückfrage; "Entfernen" ist umrandet; Zurück ändert nichts; Entfernen nimmt den Block weg', ...);
testWidgets('Raum entfernen mit offener Bestellung: Satz mit "Offen: 1", Block bleibt', ...);
testWidgets('letzter Raum entfernt: tables-section zeigt wieder den Zähler mit der höchsten Nummer des Raums', ...);
testWidgets('Mitarbeiter (kein Chef): room-add und die Zähler nehmen keinen Tipp an', ...);
testWidgets('eine andere Einstellung ändern und speichern (Geldlade aus): die Räume sind danach noch da', ...);
testWidgets('alle Tippflächen der Karte sind mindestens 48 dp hoch, auf 1024 x 600 mit Schrift 1,3', ...);
// room_settings_golden_test.dart (testWidgets): einstellungen_raeume_leer_hell, einstellungen_raeume_zwei_hell,
// _zwei_dunkel, _zwei_klein (1024 x 600), _zwei_arabisch, einstellungen_raeume_entfernen_hell, einstellungen_raeume_name_blatt_hell
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/room_settings_test.dart`. Expected: FAIL (`room-section` fehlt).
- [ ] **Step 3: Umsetzen.** ARB, `gen-l10n`, `l10n_review`.
- [ ] **Step 4: Laufen lassen.** Dazu `test/features/stufe_3b_off_test.dart test/features/stufe_3a_off_test.dart test/l10n_review_test.dart` und die vorhandenen Tests der Einstellungen (`test/features/settings*_test.dart`, `register_kind*_test.dart`). Expected: PASS; rot höchstens Bilder der Stelle E (ohne Ja gelistet).
- [ ] **Step 5: Commit** `Stufe 3b Task 3: Karte "Räume" in den Einstellungen`.

### Task 4: Übersicht "Tische" mit Räumen, "Tisch wechseln" nach Räumen

Spec 5.1 (Übersicht, "Tisch wechseln").

**Files:**
- Create: `app/lib/features/orders/room_tabs.dart`, `app/test/features/tables_rooms_test.dart`, `app/test/golden/tables_rooms_golden_test.dart`
- Modify: `app/lib/features/orders/tables_screen.dart`, `app/lib/features/orders/move_table_sheet.dart`, `app/lib/data/providers.dart`, `app/lib/l10n/app_*.arb`

**Interfaces:**
- Consumes: `RegisterSettings.tableLayout`, `TableLayout.shownWithoutRooms`, `shownIn`, `freeByRoom`, `roomName`.
- Produces:

```dart
// data/providers.dart: der gewählte Raum, nur im Speicher. null heißt: der erste Raum.
final selectedRoomProvider = NotifierProvider<SelectedRoom, String?>(SelectedRoom.new);
class SelectedRoom extends Notifier<String?> { String? build() => null; void select(String key); }
// features/orders/room_tabs.dart
/// Der Raum, der jetzt gilt: der gewählte, wenn es ihn noch gibt, sonst der erste. null ohne Räume.
String? currentRoomKey(TableLayout layout, String? selected);
class RoomTabs extends StatelessWidget {       // key 'room-tabs'
  const RoomTabs({super.key, required this.layout, required this.current, required this.occupiedByRoom, required this.onSelect, this.trailing});
  final Map<String, int> occupiedByRoom;       // besetzte Tische je Raum
  final Widget? trailing;                      // Platz für "Anordnen" (Task 5 und 6)
}
```

Was zu sehen ist:
- Ohne Räume: `tables_screen.dart` zeigt, was `shownWithoutRooms` liefert. Schlüssel, Reihenfolge und Aussehen wie in 1.14.0 (die vorhandenen Tests und Bilder `tische_*` bleiben grün und unverändert).
- Mit Räumen (nicht bei `onlyOpen`): Unter "Sofort kassieren" und "Neue Theke" steht `room-tabs` mit einer Taste je Raum (`room-tab-<key>`, mindestens 56 dp). Jede zeigt den Namen und, wenn Tische besetzt sind, deren Zahl. Die gewählte ist gefüllt. Bei nur einem Raum gibt es keine Tasten (Task 6 stellt dort nur "Anordnen" hin). Reichen die Tasten nicht in eine Zeile, brechen sie um; kein Name wird abgeschnitten.
- Der gewählte Raum zeigt die Kacheln aus `shownIn`, mit denselben Schlüsseln wie heute (`table-tile-N`), danach in jedem Raum die Kacheln `counter-tile-N`.
- Die Zeilen "Küchenbon fehlt" (`KitchenMissingNotices`) bleiben über der Reihe der Räume und zeigen alle Räume.
- Mit `onlyOpen` (Imbiss mit offenen Bestellungen) gibt es nie eine Reihe der Räume: alle offenen Kacheln wie in 1.14.0.
- Jede Taste eines Raums liest sich für Vorlese-Hilfen als "Gastgarten, 2 Tische besetzt" (eigener Text mit Mehrzahl in allen fünf Sprachen).
- "Tisch wechseln": ohne Räume wie heute, nur fragt das Blatt `TableLayout` statt selbst zu zählen. Mit Räumen je Raum eine Überschrift `move-room-<key>` mit dem Namen und darunter die freien Tische des Raums (`move-table-N`). Ein Raum ohne freien Tisch hat keine Überschrift. Kein freier Tisch in allen Räumen: `move-table-none` wie heute.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// tables_rooms_test.dart
testWidgets('ohne Räume: keine room-tabs; Kacheln table-tile-1 bis -12 wie bisher', ...);
testWidgets('Lokal und Gastgarten: room-tabs mit zwei Tasten; Lokal ist gewählt und zeigt table-tile-1 bis -12, nicht -20', ...);
testWidgets('Tipp auf room-tab-gastgarten: table-tile-20 bis -27, nicht -1; Tipp auf table-tile-21 öffnet eine neue Bestellung an Tisch 21', ...);
testWidgets('zwei Tische im Gastgarten besetzt: die Taste zeigt 2 und liest sich "Gastgarten, 2 Tische besetzt"', ...);
testWidgets('die Kachel Theke 1 steht in jedem Raum am Ende', ...);
testWidgets('offene Bestellung an Tisch 15 (gehört zu keinem Raum): steht im Lokal nach Tisch 12 und öffnet sich', ...);
testWidgets('nur ein Raum: keine room-tab-Taste', ...);
testWidgets('der gewählte Raum bleibt nach dem Öffnen und Schließen einer Bestellung; nach einem Neustart ist es der erste', ...);
testWidgets('der gewählte Raum wird entfernt: die Übersicht zeigt den ersten Raum', ...);
testWidgets('"Küchenbon fehlt" für Tisch 21 steht da, während das Lokal gewählt ist', ...);
testWidgets('Imbiss mit offenen Bestellungen (onlyOpen): keine room-tabs, alle offenen Kacheln', ...);
testWidgets('sechs Räume auf 1024 x 600 mit Schrift 1,3, Arabisch: kein Name abgeschnitten, jede Taste mindestens 56 dp', ...);
testWidgets('Tisch wechseln ohne Räume: move-table-1 bis -12 ohne den eigenen Tisch, keine move-room-Überschrift', ...);
testWidgets('Tisch wechseln mit Räumen: Überschriften lokal und gastgarten, darunter die freien Tische; Tipp auf move-table-21 setzt um', ...);
testWidgets('Tisch wechseln: Gastgarten ganz besetzt → keine Überschrift gastgarten', ...);
// tables_rooms_golden_test.dart: tische_raeume_hell, _dunkel, _klein, _arabisch, tisch_wechseln_raeume_hell, _klein
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/tables_rooms_test.dart`. Expected: FAIL (`room-tabs` fehlt).
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dazu die vorhandenen Tests der Übersicht und des Blatts (`test/features/tables*_test.dart`, `order_more_test.dart`, `test/golden/*tische*`, `*tisch_wechseln*`), `stufe_3b_off_test.dart`, `stufe_2_off_test.dart`. Expected: PASS, kein vorhandenes Bild anders.
- [ ] **Step 5: Commit** `Stufe 3b Task 4: Übersicht mit Räumen, "Tisch wechseln" nach Räumen`.

---

## Teil 3: Tischplan

### Task 5: Der Plan in der Übersicht

Spec 5.2 ("Wann der Plan zu sehen ist", "Der Plan in der Übersicht").

**Files:**
- Create: `app/lib/features/orders/floor_plan.dart`, `app/test/features/floor_plan_test.dart`, `app/test/golden/floor_plan_golden_test.dart`
- Modify: `app/lib/features/orders/tables_screen.dart`, `app/lib/ui/tokens.dart`, `app/lib/l10n/app_*.arb`

**Interfaces:**
- Consumes: `Room.plan`, `Room.unplaced`, `TablePlace.cells`, `planColumns`, `planRows`, `RoomTabs.trailing`.
- Produces:

```dart
// ui/tokens.dart
static const planCellMin = 48.0;
// features/orders/floor_plan.dart
/// Was ein Tisch im Plan zeigt. Dieselben Angaben, aus denen die Kachel heute gebaut wird.
class PlanTable {
  const PlanTable({required this.number, required this.name, this.order, this.kitchenMissing = false, this.onTap, required this.semantics});
  final int number; final String name; final OrderSummary? order; final bool kitchenMissing;
  final VoidCallback? onTap;                   // null: gesperrt (Kartenzahlung offen)
  final String semantics;                      // derselbe Satz wie die Kachel
}
class FloorPlan extends StatelessWidget {      // key 'floor-plan'
  const FloorPlan({super.key, required this.room, required this.tables, required this.rest});
  final Room room;
  final Map<int, PlanTable> tables;            // alle Tische des Raums
  final List<Widget> rest;                     // kleine Kacheln unter dem Plan (ohne Platz, fremde Nummern, Theke)
}
```

Was zu sehen ist:
- Ein Raum mit `hasPlan` zeigt statt der Kacheln `floor-plan`. Ein Raum ohne Platz zeigt die Kacheln aus Task 4. Kein Umschalter.
- Das Raster hat immer 12 x 6 Felder. Seitenlänge eines Felds: das kleinere von (Breite / 12) und (Höhe der freien Fläche / 6), aber nie unter `planCellMin`. Ist das Raster dann größer als die Fläche, rollt es (waagrecht und senkrecht). Die Reihe darunter rollt nicht mit dem Raster weg: Sie bleibt unter dem Plan sichtbar.
- Ein Tisch (`plan-table-N`) liegt auf seinen Feldern mit kleinem Abstand zum Nachbarn. Quadrat, quer und hoch haben die Ecken der Kacheln, rund ist ein Kreis. Frei: umrandet, Nummer. Besetzt: gefüllt, Nummer und offener Betrag (Zahlen tabellarisch, Betrag von links nach rechts in jeder Sprache). Der Betrag steht in einer `FittedBox` (wird kleiner, nie abgeschnitten).
- Zeichen, höchstens zwei, in dieser Reihenfolge: Schloss (Kartenzahlung offen; der Tisch nimmt dann keinen Tipp an), Warnzeichen (Küchenbon fehlt), Uhr (Gang wartet), Punkt (noch nicht bestellt). "Zwischenrechnung" hat kein Zeichen. Die Zustände kommen aus denselben Feldern von `OrderSummary`, die `_OrderTile` heute liest.
- Jeder Tisch im Plan hat den Satz für Vorlese-Hilfen, den die Kachel heute hat (derselbe Baustein; dafür den Satz aus `_OrderTile` und `_FreeTile` in eine Funktion ziehen, die beide nutzen; die Kacheln bleiben im Bild gleich).
- Unter dem Plan `plan-rest`: in einer Reihe, die umbricht, kleine Kacheln mit Nummer und Betrag für die Tische des Raums ohne Platz (`plan-rest-N`), im ersten Raum dahinter besetzte Nummern ohne Raum (`plan-rest-N`), dann die Theken (`counter-tile-N`). Jede mindestens 48 dp hoch. Ist nichts davon da, entfällt die Reihe.
- Das Raster läuft in jeder Sprache von links nach rechts (`Directionality` ltr um das Raster; Feld (0,0) ist links oben). Die Reihe darunter und die Reihe der Räume folgen der Sprache.
- Ein Tipp auf einen Tisch im Plan oder in der Reihe darunter tut dasselbe wie der Tipp auf die Kachel (`onOpenTable`, `onOpenOrder`).

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// floor_plan_test.dart (Räume aus beispielRooms())
testWidgets('Lokal hat einen Plan: floor-plan ist da, table-tile-1 nicht; Gastgarten ohne Plan zeigt table-tile-20', ...);
testWidgets('jeder Tisch des Lokals ist genau einmal da: 1 bis 4 als plan-table, 5 bis 12 als plan-rest', ...);
testWidgets('Tisch 3 (quer) ist doppelt so breit wie Tisch 1, Tisch 4 (hoch) doppelt so hoch; keine zwei Tische überlappen', ...);
testWidgets('Tipp auf plan-table-2 (frei) öffnet eine neue Bestellung an Tisch 2; auf plan-rest-7 an Tisch 7', ...);
testWidgets('Tisch 1 besetzt mit 21,55 €: zeigt Nummer und Betrag, liest sich wie die Kachel; Tipp öffnet die Bestellung', ...);
testWidgets('Tisch 1 mit Kartenzahlung offen: Schloss, kein Tipp', ...);
testWidgets('Küchenbon fehlt und Gang wartet: Warnzeichen und Uhr, kein drittes Zeichen', ...);
testWidgets('noch nicht bestellt: Punkt', ...);
testWidgets('Betrag 1.234,50 € auf einem Feld von 48 dp: kein Überlauf, Text nicht abgeschnitten', ...);
testWidgets('1024 x 600 mit Schrift 1,3: jedes Feld mindestens 48 dp, der Plan rollt, plan-rest bleibt sichtbar', ...);
testWidgets('Arabisch: Tisch 1 auf (0,0) liegt links von Tisch 2 auf (2,0); die Reihe darunter läuft von rechts', ...);
testWidgets('besetzter Tisch 15 ohne Raum und Theke 1 stehen in plan-rest des Lokals', ...);
testWidgets('ein Platz für Tisch 30 im JSON des Lokals (von Hand): Lesen wirft nicht, Tisch 30 taucht nicht auf', ...);
// floor_plan_golden_test.dart: tischplan_hell, _dunkel, _klein, _arabisch, tischplan_besetzt_hell (alle vier Zeichen, Betrag)
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/floor_plan_test.dart`. Expected: FAIL (`floor-plan` fehlt).
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dazu `test/features/tables_rooms_test.dart`, die vorhandenen Tests und Bilder der Übersicht, `stufe_3b_off_test.dart`. Expected: PASS, kein vorhandenes Bild anders.
- [ ] **Step 5: Commit** `Stufe 3b Task 5: Tischplan in der Übersicht`.

### Task 6: "Anordnen"

Spec 5.2 ("Anordnen").

**Files:**
- Create: `app/lib/features/orders/floor_plan_arrange.dart`, `app/test/features/floor_plan_arrange_test.dart`, `app/test/golden/floor_plan_arrange_golden_test.dart`
- Modify: `app/lib/features/orders/tables_screen.dart`, `app/lib/features/orders/room_tabs.dart`, `app/lib/l10n/app_*.arb`

**Interfaces:**
- Consumes: `SettingsRepository.placeTable`, `canPlace`, `FloorPlan`, `RoomTabs.trailing`, `sessionProvider`.
- Produces: `class FloorPlanArrange extends ConsumerStatefulWidget` (`plan-arrange-view`) mit `roomKey` und `onDone`.

Was zu sehen ist:
- Die Taste "Anordnen" (`plan-arrange`) steht rechts in der Reihe der Räume, nur für den Chef, nie bei `onlyOpen` und nie ohne Räume. Bei nur einem Raum steht sie allein in der Reihe. Sie öffnet das Anordnen für den gewählten Raum, auch wenn er noch keinen Plan hat (leeres Raster, alle Tische in der Reihe darunter).
- Oben der Satz "Tisch antippen, dann den Platz antippen." und "Fertig" (`plan-arrange-done`). "Fertig" und der Zurück-Knopf von Android verlassen das Anordnen.
- Ein Tipp auf einen Tisch (im Raster `plan-table-N` oder in der Reihe `plan-rest-N`) wählt ihn (sichtbar markiert, mit Text für Vorlese-Hilfen "gewählt"). Dann zeigt das Raster jedes freie Feld als Ziel (`plan-cell-<x>-<y>`). Ein Tipp auf ein Ziel setzt den Tisch dorthin (linke obere Ecke; ein Tisch ohne Platz kommt als Quadrat). Passt er nicht: nichts ändert sich und kurz steht "Hier ist kein Platz." (`plan-no-space`).
- Ist ein Tisch gewählt, stehen unten vier Tasten für die Form (`plan-shape-square`, `-round`, `-wide`, `-tall`, jede mit Wort und Zeichen) und "Aus dem Plan nehmen" (`plan-take-out`). Eine Form, die an der Stelle nicht passt, ist gesperrt. Für einen Tisch ohne Platz sind die Formen und "Aus dem Plan nehmen" gesperrt.
- Jede Änderung geht sofort über `placeTable` in die Datenbank. Kein "Speichern".
- Beim Anordnen öffnet kein Tipp eine Bestellung. Besetzte Tische lassen sich anordnen. Theken stehen beim Anordnen nicht da.
- Scheitert `placeTable` (Rückgabe false), bleibt die Ansicht beim alten Stand und zeigt `plan-no-space`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// floor_plan_arrange_test.dart
testWidgets('Mitarbeiter sieht plan-arrange nicht; Chef schon; ohne Räume und im Imbiss niemand', ...);
testWidgets('Gastgarten ohne Plan: Anordnen zeigt das leere Raster und alle acht Tische in der Reihe', ...);
testWidgets('Tisch 20 antippen, Feld (3,2) antippen: Tisch 20 liegt als Quadrat auf (3,2), ist gespeichert und nicht mehr in der Reihe', ...);
testWidgets('danach plan-shape-wide: Tisch 20 belegt (3,2) und (4,2)', ...);
testWidgets('Tisch 1 im Lokal gewählt: plan-shape-tall geht (Feld (0,1) frei); Tisch 4 hoch auf (0,2) verschoben auf (0,1): geht nicht, "Hier ist kein Platz."', ...);
testWidgets('Tisch 2 (rund auf (2,0)) gewählt: plan-shape-wide geht ((3,0) frei); Tisch 3 quer auf (11,0): kein Platz, Tisch 3 bleibt auf (4,0)', ...);
testWidgets('plan-take-out: Tisch 3 steht wieder in der Reihe; ist es der letzte Platz, zeigt der Raum nach "Fertig" wieder Kacheln', ...);
testWidgets('Tipp auf einen besetzten Tisch beim Anordnen öffnet keine Bestellung und wählt ihn', ...);
testWidgets('"Fertig" und der Zurück-Knopf verlassen das Anordnen; der Plan zeigt den neuen Stand', ...);
testWidgets('zwei schnelle Tipps auf dasselbe Feld setzen den Tisch einmal und werfen nicht', ...);
testWidgets('nach jedem Schritt ist jeder Tisch des Raums genau einmal da (Raster oder Reihe)', ...);       // zufällige Folge von 60 Schritten, fester Samen
testWidgets('1024 x 600 mit Schrift 1,3: alle Tasten mindestens 48 dp, "Fertig" und die Formen sichtbar', ...);
// floor_plan_arrange_golden_test.dart: tischplan_anordnen_leer_hell, tischplan_anordnen_gewaehlt_hell, _dunkel, _klein, _arabisch
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/floor_plan_arrange_test.dart`. Expected: FAIL (`plan-arrange` fehlt).
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dazu `floor_plan_test.dart`, `tables_rooms_test.dart`, `stufe_3b_off_test.dart`, `test/no_text_field_test.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `Stufe 3b Task 6: Tischplan anordnen`.

---

## Teil 4: Allergene

### Task 7: Allergene am Tablet: Speichern, Datei, Senden, Abruf

Spec 5.3 ("Woher sie kommen", "Abgleich"), 5.5.

**Files:**
- Create: `app/test/data/item_allergens_test.dart`, `app/test/domain/menu_import_allergens_test.dart`, `app/test/sync/item_allergens_sync_test.dart`, `shared/fixtures/menu/inputs/allergene.json`, `shared/fixtures/menu/expected/allergene.json`, `shared/fixtures/menu/inputs/fehler-allergen-unbekannt.json`, `shared/fixtures/menu/expected/fehler-allergen-unbekannt.json`, `shared/fixtures/sync/item_allergens.json`
- Modify: `app/lib/domain/allergen.dart`, `app/lib/domain/catalog.dart`, `app/lib/domain/menu_import.dart`, `app/lib/data/catalog_repository.dart`, `app/lib/data/outbox_repository.dart`, `app/lib/sync/wire.dart`, `app/lib/sync/server_changes.dart`

**Interfaces:**
- Consumes: `encodeAllergens`, `decodeAllergens`, `sortedAllergens`, `Item.allergens`.
- Produces:

```dart
// domain/allergen.dart
/// Der Wert des Schlüssels `allergene` aus der Datei. Text ("A, C, G"; Komma, Strichpunkt oder Leerzeichen trennen;
/// klein geschrieben geht) oder Liste von Texten. "" und "keine" (ohne Rücksicht auf Groß und Klein) und [] ergeben
/// die leere Menge. Wirft FormatException mit dem unbekannten Stück als message.
Set<String> parseAllergenInput(Object raw);
// domain/catalog.dart
class Catalog { …; final Set<String> allergensGiven; }   // wahlfrei, Vorgabe const {}: Kennungen der Artikel, deren Eintrag in der Datei den Schlüssel `allergene` hatte
// data/catalog_repository.dart
/// Setzt die Allergene eines Artikels: null = nicht erfasst, {} = keine. Wirft StateError, wenn es den Artikel nicht gibt.
/// Ändert sich der Wert und ist das Tablet gekoppelt, entsteht in derselben Transaktion ein Eintrag "noch zu senden"
/// mit field 'allergens' und dem Wert als JSON: `null`, `[]` oder `["A","C","G"]`.
Future<void> setItemAllergens(String itemId, Set<String>? allergens);
// data/outbox_repository.dart
/// Wie addItemChange, aber mit dem fertigen JSON-Text (auch `null`). addItemChange ruft diese Methode.
Future<void> addItemChangeJson({required String itemId, required String field, required String valueJson, required DateTime changedAt});
// sync/wire.dart
class WireItem { …; final bool allergensPresent; final Set<String>? allergens; }   // wahlfrei: false und null
```

Regeln:
- **Datei am Tablet** (`parseMenuFile`): Fehlt `allergene` oder ist der Wert `null`, bleibt `Item.allergens` null und die Kennung steht nicht in `allergensGiven`. Sonst steht sie darin und `Item.allergens` hat die Menge. Unbekanntes: `Artikel "<id>": Allergen "<Stück>" kennt die Kassa nicht.` (dieselbe Vorsilbe, die `fail` für `kennzeichen` setzt). Eine Zahl oder ein Objekt als Wert, oder ein Stück der Liste, das kein Text ist, gibt dieselbe Meldung mit dem Wert als Stück.
- **Einspielen** (`importCatalog`): Für eine Kennung in `allergensGiven` schreibt es `allergens`. Für jede andere bleibt, was in der Zeile steht (neuer Artikel: kein Wert). Ein Eintrag "noch zu senden" entsteht dabei nicht (wie bei den Kennzeichen beim Einspielen).
- **Senden:** `setItemAllergens` schreibt nur bei geändertem Wert. `{}` und null sind verschiedene Werte. Der Eintrag geht hinaus als `{'change': {'itemId', 'field': 'allergens', 'value': null | [] | ['A','C','G'], 'changedAt'}}`; `push_wire.dart` braucht dafür keine Änderung, wenn der gespeicherte JSON-Text `null` lautet (dort prüfen und im Test festhalten).
- **Abruf** (`WireItem.fromJson`): fehlt der Schlüssel `allergens`: `allergensPresent` false. Steht er da: true, und `null` heißt nicht erfasst, eine Liste die Menge. Ein unbekannter Buchstabe wirft `FormatException('Unbekanntes Allergen: X')` wie bei den Kennzeichen.
- **Abruf anwenden** (`server_changes.dart`): `allergens` wird nur geschrieben, wenn `allergensPresent` und das Feld nicht in der Liste der wartenden Änderungen steht (`held.contains('allergens')`). Sonst bleibt die Spalte, auch beim ersten Anlegen eines Artikels (dann kein Wert).
- **Antwort des Servers "abgelehnt"** (alter Server): der Eintrag gilt als erledigt wie jeder abgelehnte, der Wert am Tablet bleibt.
- `shared/fixtures/menu/inputs/allergene.json`: Beispiel-Gasthaus mit fünf Artikeln: `"allergene": "A, F, N"`, `"allergene": ["g", "A"]` (ergibt A, G), `"allergene": ""`, `"allergene": "keine"`, und einer ohne den Schlüssel. `expected/allergene.json` hält unter `menu.items` je Artikel `"allergens": ["A","F","N"]`, `["A","G"]`, `[]`, `[]`; der fünfte Artikel hat den Schlüssel `allergens` **nicht**. Sonst dieselbe Form wie `expected/beispiel-imbiss.json`. `fehler-allergen-unbekannt.json`: ein Artikel `huhn-bowl` mit `"allergene": "A, X"`, erwartet `{"problems": ["Artikel \"huhn-bowl\": Allergen \"X\" kennt die Kassa nicht."]}`. Die vorhandenen Dateien unter `expected/` ändern sich nicht.
- `shared/fixtures/sync/item_allergens.json`: `{"push": [drei Einträge item_change für denselben Artikel mit value ["A","C","G"], [] und null, aufsteigende changedAt], "pullRows": [die Zeile `items` desselben Artikels nach jedem der drei Schritte, mit "allergens": ["A","C","G"], [] und null], "pullRowOld": dieselbe Zeile ohne den Schlüssel allergens}`. Task 8 liest dieselbe Datei am Server.
- Die zwei neuen Dateien unter `shared/fixtures/menu/` liest auch der vorhandene Test `server/test/parse_menu.test.ts` (er läuft über alle Dateien im Ordner). Bis Task 8 den Leser am Server erweitert, scheitert er dort an genau diesen zwei Dateien. Das ist erwartet und steht im Bericht; an `parse_menu.test.ts` ändert sich nichts.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// item_allergens_test.dart
test('setItemAllergens({A, G}) → lesen {A, G}; ({}) → {}; (null) → null; nach Neustart der Datenbank gleich', ...);
test('unbekannter Artikel wirft StateError', ...);
test('gekoppelt: je Änderung ein Eintrag mit field allergens und value ["A","G"], [] und null (JSON-Text "null")', ...);
test('gleicher Wert noch einmal schreibt keinen Eintrag; {} nach null schreibt einen', ...);
test('nicht gekoppelt: kein Eintrag', ...);
test('der Eintrag wird als {"change": {"field": "allergens", "value": null, …}} gesendet (push_wire)', ...);
test('addItemChange (alt) schreibt dieselbe Zeile wie vorher', ...);
// menu_import_allergens_test.dart
test('gemeinsame Datei allergene.json: Mengen wie expected, der fünfte Artikel ist nicht in allergensGiven und hat null', ...);
test('gemeinsame Datei fehler-allergen-unbekannt.json: problems wie expected', ...);
test('Wert 5, Wert {"a":1} und Liste ["A", 5] sind Fehler; "a;c g" ergibt {A, C, G}; "KEINE" ergibt {}', ...);
test('importCatalog: Datei ohne Schlüssel lässt {A, G} und {} am Artikel stehen; ein neuer Artikel hat null', ...);
test('importCatalog: Datei mit "allergene": "" setzt einen Artikel mit {A} auf {}', ...);
test('importCatalog schreibt keinen Eintrag "noch zu senden" für allergens', ...);
// item_allergens_sync_test.dart (FakeServer, gemeinsame Datei item_allergens.json)
test('Abruf mit allergens ["A","C","G"], dann [], dann null: der Artikel hat {A, C, G}, dann {}, dann null', ...);
test('Abruf ohne den Schlüssel (pullRowOld): {A, G} am Tablet bleibt; ein neuer Artikel hat null', ...);
test('eine wartende Änderung ({D}) überschreibt der Abruf mit ["A"] nicht; nach dem Senden schon', ...);
test('der Server lehnt den Eintrag ab: der Eintrag ist erledigt, der Artikel hat weiter {D}', ...);
test('Abruf mit allergens ["X"] wirft FormatException und ändert keinen Artikel', ...);
test('pull_full.json (heutige Form, mit oder ohne den Schlüssel) wird gelesen wie bisher', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/data/item_allergens_test.dart test/domain/menu_import_allergens_test.dart test/sync/item_allergens_sync_test.dart`. Expected: FAIL (`setItemAllergens` fehlt).
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dazu `test/domain/menu_import_test.dart test/sync/ test/data/catalog_repository_test.dart test/data/outbox_repository_test.dart test/features/stufe_3b_off_test.dart` und `flutter analyze`. Expected: PASS, kein vorhandener Test anders.
- [ ] **Step 5: Commit** `Stufe 3b Task 7: Allergene am Tablet speichern, einspielen, senden, abrufen`.

### Task 8: Allergene am Server

Spec 5.3 ("Abgleich"), 5.5 (Server), 5.6.

**Files:**
- Create: `server/migrations/0008_item_allergens.sql`, `server/test/item_allergens.test.ts`
- Modify: `server/src/device/push_item_change.ts`, `server/src/device/pull.ts`, `server/src/menu/parse_menu.ts`, `server/src/menu/import_menu.ts`
- Stellen B und U nur mit Nikos Ja (siehe Global Constraints).

**Interfaces:**
- Consumes: `shared/fixtures/menu/{inputs,expected}/allergene.json`, `fehler-allergen-unbekannt.json`, `shared/fixtures/sync/item_allergens.json` (Task 7).
- Produces:

```sql
-- 0008_item_allergens.sql
alter table items add column allergens text;                                   -- kein Wert = nicht erfasst, '' = keine, sonst 'A,C,G'
alter table items add column allergens_changed_at timestamptz not null default now();
```

```ts
// push_item_change.ts
export const ALLERGEN_LETTERS = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'L', 'M', 'N', 'O', 'P', 'R'] as const;
export type ItemField = … | 'allergens';
// Eintrag: { field: 'allergens', value: z.array(z.enum(ALLERGEN_LETTERS)).max(14).nullable() }
// parse_menu.ts
// ParsedMenu['items'][number] bekommt `allergens?: AllergenLetter[]` (sortiert). Die Eigenschaft fehlt, wenn der
// Schlüssel `allergene` in der Datei fehlt oder null ist.
```

Regeln:
- `applyItemField` für `allergens`: gespeichert wird `null` für `null`, `''` für `[]`, sonst die Buchstaben ohne Doppelte in der Reihenfolge von `ALLERGEN_LETTERS` mit Komma. Der Vergleich "derselbe Wert" unterscheidet `null` und `''`. Sonst gilt die Regel der anderen Felder (später gewinnt; älter mit anderem Wert hebt nur die Änderungs-Nummer).
- `pull.ts`: jede Zeile `items` trägt `allergens`: `null` oder die Liste. Immer, auch bei `null`.
- `parse_menu.ts`: dieselben Regeln und dieselben Meldungen wie am Tablet (Task 7). Die vorhandenen Dateien unter `shared/fixtures/menu/expected/` bleiben, wie sie sind, weil die Eigenschaft ohne Schlüssel fehlt.
- `import_menu.ts`: neuer Artikel: `allergens` aus der Datei oder kein Wert, `allergens_changed_at = now`. Vorhandener Artikel: Hat die Datei den Schlüssel und weicht der Wert ab, zählt der Artikel als geändert, `allergens` und `allergens_changed_at` werden gesetzt. Hat die Datei den Schlüssel nicht, bleibt `allergens` und zählt nicht als Unterschied. Die Zusammenfassung des Einspielens (`summary`) behält ihre Form.
- Die Verwaltung im Browser (`server/src/admin/items.ts`, `web/`) bleibt unverändert.
- `0008` läuft auf einer Datenbank mit Artikeln: jeder Artikel hat danach kein `allergens`, und `change_seq` ändert sich nicht (ein Tablet holt deswegen nichts neu).

- [ ] **Step 1: Tests schreiben, die scheitern** (`server/test/item_allergens.test.ts`, Muster `push_item_change.test.ts` und `push_order_event_course.test.ts`)

```ts
test('0008 auf Stand 0007 mit Artikeln: allergens ist null, change_seq bleibt, läuft nur einmal', …);
test('Tablet sendet ["G","A","A"]: gespeichert "A,G"; der Abruf liefert ["A","G"]', …);
test('Tablet sendet []: gespeichert ""; der Abruf liefert []', …);
test('Tablet sendet null: kein Wert; der Abruf liefert null', …);
test('gemeinsame Datei item_allergens.json: nach jedem der drei Einträge liefert der Abruf die Zeile aus pullRows', …);
test('eine ältere Änderung gewinnt nicht; bei anderem Wert steigt nur die Änderungs-Nummer', …);
test('["X"], "A" (Text statt Liste) und 15 Einträge werden als ungültig abgelehnt', …);
test('Einspielen von allergene.json: vier Artikel mit Wert, der fünfte ohne; der Abruf liefert sie so', …);
test('erneutes Einspielen ohne den Schlüssel: "A,G" und "" bleiben; nichts zählt als geändert', …);
test('Einspielen mit anderem Wert: zählt als geändert, allergens_changed_at ist neu; eine ältere Änderung vom Tablet verliert danach', …);
test('Tablet mit 1.14.0 (kennt das Feld nicht): der Abruf hat dieselben übrigen Felder wie bisher', …);
// parse_menu.test.ts läuft unverändert über alle Dateien, auch die neuen.
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `server/tool/test-db.sh start && cd server && npx vitest run test/item_allergens.test.ts`. Expected: FAIL (Spalte fehlt).
- [ ] **Step 3: Umsetzen.** Stellen B und U nur mit Nikos Ja.
- [ ] **Step 4: Laufen lassen.** Run: `cd server && npx vitest run test/item_allergens.test.ts test/parse_menu.test.ts test/import_menu.test.ts test/push_item_change.test.ts test/pull.test.ts test/sync_fixtures.test.ts test/migrate.test.ts test/schema.test.ts && npm run typecheck`. Expected: PASS; ohne Ja sind genau die Tests rot, die an B und U hängen (im Bericht mit Namen nennen).
- [ ] **Step 5: Commit** `Stufe 3b Task 8: Allergene am Server (0008, Senden, Abruf, Speisekarte)`.

### Task 9: Allergene unter "Artikel"

Spec 5.3 ("Am Tablet unter Artikel", "Unter Artikel").

**Files:**
- Create: `app/lib/features/items/allergen_sheet.dart`, `app/lib/ui/allergen_texts.dart`, `app/test/features/item_allergens_ui_test.dart`, `app/test/golden/item_allergens_golden_test.dart`
- Modify: `app/lib/features/items/item_detail.dart`, `app/lib/features/items/item_row.dart`, `app/lib/l10n/app_*.arb`, `tool/l10n_review.dart`

**Interfaces:**
- Consumes: `CatalogRepository.setItemAllergens`, `allergenLetters`, `allergenLettersText`, `Item.allergens`.
- Produces: `String allergenName(L10n l, String letter)` und `String allergenStateText(L10n l, Set<String>? allergens)` ("Nicht erfasst", "Keine", "A, C, G") in `ui/allergen_texts.dart`.

Was zu sehen ist:
- Im Detail steht nach `toggle-spicy` die Zeile `detail-allergens` (mindestens 56 dp, ganze Zeile tippbar, Pfeil am Ende) mit "Allergene" und dem Stand `detail-allergens-value`. Die Buchstaben stehen in jeder Sprache von links nach rechts.
- Ein Tipp öffnet `allergen-sheet`: Titel mit dem Namen des Artikels, Zurück (`allergen-back`), 14 Schalter `allergen-toggle-<Buchstabe>` (je 56 dp; Buchstabe groß vorn, dahinter der Name in der Bediensprache; die ganze Zeile schaltet), in der Reihenfolge A bis R. Unten fest, nicht mitrollend: "Speichern" (`allergen-save`); ist kein Schalter an, heißt sie "Speichern: keine Allergene". Daneben, nur wenn beim Artikel schon etwas erfasst ist: "Wieder auf nicht erfasst" (`allergen-reset`, umrandet).
- Das Blatt startet mit dem Stand des Artikels (nicht erfasst: alle aus). Erst `allergen-save` schreibt (`setItemAllergens` mit der Menge, auch der leeren); `allergen-reset` schreibt null. Beide schließen das Blatt nur, wenn es noch oben liegt (`lib/ui/close_if_current.dart`). Zurück, der Zurück-Knopf von Android und ein Tipp daneben ändern nichts. Zwei schnelle Tipps auf "Speichern" schreiben einmal.
- Scheitert das Schreiben, bleibt das Blatt offen und zeigt den Satz, den das Detail heute bei `write-failed` zeigt.
- In der Liste (`item_row.dart`) steht klein `row-allergens-<itemId>` mit den Buchstaben, nur wenn der Artikel Buchstaben hat. "Keine" und "nicht erfasst" zeigen in der Liste nichts (die Liste bleibt ohne Allergene wie in 1.14.0).
- Der Bereich "Artikel" ist wie bisher nur für den Chef da; es gibt keinen zweiten Weg zu dem Blatt.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// item_allergens_ui_test.dart
testWidgets('Detail eines Artikels aus 1.14.0: Zeile "Allergene" mit "Nicht erfasst", direkt nach "Scharf"', ...);
testWidgets('Blatt: 14 Schalter in der Reihenfolge A bis R, alle aus, Taste heißt "Speichern: keine Allergene", kein allergen-reset', ...);
testWidgets('A, F und N an, Speichern: Detail zeigt "A, F, N", die Zeile der Liste zeigt "A, F, N", gespeichert ist {A, F, N}', ...);
testWidgets('kein Schalter an, Speichern: Detail zeigt "Keine", gespeichert ist die leere Menge, die Liste zeigt nichts', ...);
testWidgets('erfasst {A}: Blatt startet mit A an; "Wieder auf nicht erfasst" → Detail zeigt "Nicht erfasst", gespeichert null', ...);
testWidgets('Schalter ändern und Zurück: nichts gespeichert, kein Eintrag "noch zu senden"', ...);
testWidgets('zwei schnelle Tipps auf Speichern: ein Eintrag "noch zu senden"', ...);
testWidgets('Schreiben scheitert: Blatt bleibt, Satz steht da, Detail zeigt den alten Stand', ...);
testWidgets('1024 x 600 mit Schrift 1,3: R ist durch Rollen erreichbar, "Speichern" bleibt sichtbar, alle Tippflächen mindestens 48 dp', ...);
testWidgets('Arabisch: Namen arabisch, Buchstaben und "A, F, N" von links nach rechts', ...);
testWidgets('jede der fünf Sprachen hat 14 Namen, keiner leer und keiner gleich dem Buchstaben', ...);
// item_allergens_golden_test.dart: artikel_allergene_blatt_hell, _dunkel, _klein, _arabisch, _chinesisch, artikel_allergene_detail_hell
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/item_allergens_ui_test.dart`. Expected: FAIL (`detail-allergens` fehlt).
- [ ] **Step 3: Umsetzen.** ARB, `gen-l10n`, `l10n_review` (alle 14 Namen in vier Sprachen unter "Unsicher").
- [ ] **Step 4: Laufen lassen.** Dazu die vorhandenen Tests unter "Artikel" (`test/features/items*_test.dart`, `test/golden/*artikel*`), `stufe_3b_off_test.dart`, `test/l10n_review_test.dart`, `test/no_text_field_test.dart`. Expected: PASS; rot höchstens Bilder der Stelle M (ohne Ja gelistet).
- [ ] **Step 5: Commit** `Stufe 3b Task 9: Allergene unter "Artikel"`.

### Task 10: Allergene in der Kassa und die gedruckte Liste

Spec 5.3 ("Wo man sie sieht").

**Files:**
- Create: `app/lib/domain/allergen_list_layout.dart`, `app/lib/features/items/allergen_print.dart`, `app/test/domain/allergen_list_layout_test.dart`, `app/test/features/allergen_kassa_test.dart`, `app/test/features/allergen_print_test.dart`, `app/test/golden/allergen_kassa_golden_test.dart`
- Modify: `app/lib/features/kassa/sold_out_sheet.dart`, `app/lib/features/items/items_screen.dart`, `app/lib/devices/printer.dart` (nur der Kommentar an `printRaster`), `app/lib/l10n/app_*.arb`

**Interfaces:**
- Consumes: `Item.allergens`, `allergenName`, `allergenNamesDe`, `catalogStreamProvider`, `receiptPrinterProvider`, `encodeEscPos`, `PrintOp`.
- Produces:

```dart
// domain/allergen.dart
bool anyAllergensRecorded(Iterable<Item> items);     // irgendein Artikel mit allergens != null
// domain/allergen_list_layout.dart
/// Die Liste, immer Deutsch. Artikel: nur im Verkauf, nicht stillgelegt, je Kategorie in der Reihenfolge der Speisekarte.
List<PrintOp> layoutAllergenList(Catalog catalog, {required DateTime printedAt, required int columns});
```

Was zu sehen ist:
- **Blatt beim langen Tipp** (`sold-out-sheet`): Unter dem Namen steht der Block `sold-out-allergens`. Hat der Artikel Buchstaben: je Zeile Buchstabe und Name in der Bediensprache (`sold-out-allergens-<Buchstabe>`). Hat er "keine": "Keine der 14 Hauptallergene (laut Speisekarte)" (`sold-out-allergens-none`). Ist nichts erfasst: "Allergene nicht erfasst" (`sold-out-allergens-unknown`), aber nur, wenn `anyAllergensRecorded` für die Speisekarte gilt. Gilt es nicht, gibt es den Block nicht, und das Blatt ist wie in 1.14.0 (Bilder `ausverkauft_blatt_*` unverändert). Mit vielen Allergenen rollt der Block; die Tasten `sold-out-mark` und `sold-out-clear` bleiben sichtbar.
- Der lange Tipp geht weiter nur bei Artikeln im Verkauf. Für Mitarbeiter und Chef gleich.
- **"Allergenliste drucken"** (`allergen-print`) steht oben in `items_screen.dart`, nur wenn `anyAllergensRecorded` gilt. Ein Tipp druckt am Bondrucker: `receiptPrinterProvider.printRaster(() async => encodeEscPos(layoutAllergenList(…), columns: settings.printerColumns))`. `ReceiptPrinter` bekommt dafür keine neue Methode (siehe "Alte Aufrufe bleiben"); der Kommentar an `printRaster` sagt künftig, dass auch fertige Text-Aufträge so gehen. Die Taste ist gesperrt, solange der Druck läuft. Scheitert er, steht der Satz für das Druckproblem da (`allergen-print-failed`, Text aus `printProblemText`).
- **Die Liste:** Name des Betriebs; "Stand: TT.MM.JJJJ"; die Überschrift "Allergeninformation gemäß Codex-Empfehlung"; die Legende, 14 Zeilen "A  Glutenhaltiges Getreide" bis "R  Weichtiere"; dann je Kategorie ihr Name und darunter je Artikel der Name links und rechts "A, F, N", "keine" oder "nicht erfasst" (ein langer Name bricht um, die Buchstaben stehen nie abgeschnitten); am Ende Schnitt. Kein Preis, keine Nummer, keine Signatur, kein QR, kein Eintrag im Protokoll, die Lade öffnet nicht. Eine Kategorie ohne Artikel im Verkauf steht nicht da.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// allergen_list_layout_test.dart (Zeilen als Text vergleichen, 48 und 32 Spalten)
test('Kopf: Betrieb, Stand, Überschrift wörtlich, 14 Zeilen Legende in der Reihenfolge A bis R', ...);
test('Huhn Bowl "A, F, N", Cola "keine", Teigtaschen "nicht erfasst", je unter ihrer Kategorie', ...);
test('ein Artikel nicht im Verkauf und ein stillgelegter stehen nicht da; eine Kategorie ohne Artikel auch nicht', ...);
test('ein Name mit 60 Zeichen bricht um, keine Zeile ist länger als die Spalten, die Buchstaben stehen ganz da', ...);
test('kein PrintQr, kein PrintDrawerKick, genau ein PrintCut am Ende', ...);
// allergen_kassa_test.dart
testWidgets('nirgends etwas erfasst: langer Tipp zeigt das Blatt ohne sold-out-allergens', ...);
testWidgets('Huhn Bowl {A, F, N}: Block mit drei Zeilen, Buchstabe und Name', ...);
testWidgets('Cola "keine": "Keine der 14 Hauptallergene (laut Speisekarte)"', ...);
testWidgets('Teigtaschen nicht erfasst, aber Huhn Bowl erfasst: "Allergene nicht erfasst"', ...);
testWidgets('Sprache Türkisch: Namen türkisch, Buchstaben gleich', ...);
testWidgets('alle 14 Allergene auf 1024 x 600 mit Schrift 1,3: der Block rollt, sold-out-mark bleibt sichtbar und tippbar', ...);
testWidgets('"Heute ausverkauft" geht mit dem Block wie vorher', ...);
// allergen_print_test.dart
testWidgets('nirgends etwas erfasst: keine Taste allergen-print', ...);
testWidgets('erfasst: Tipp druckt einen Auftrag (FakePrinter: raster), kein Bon, keine Lade, kein Eintrag im Protokoll', ...);
testWidgets('Drucker meldet Papier leer: Satz steht da, Taste wieder frei', ...);
testWidgets('zwei schnelle Tipps drucken einmal', ...);
testWidgets('Sprache Englisch: gedruckt wird Deutsch', ...);
// allergen_kassa_golden_test.dart: ausverkauft_blatt_allergene_hell, _dunkel, _klein, _arabisch, _nicht_erfasst_hell, _keine_hell
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/allergen_list_layout_test.dart test/features/allergen_kassa_test.dart test/features/allergen_print_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dazu die vorhandenen Tests zu "Ausverkauft" (`test/features/sold_out*_test.dart`, `test/golden/*ausverkauft*`), `stufe_3b_off_test.dart`, `stufe_3a_off_test.dart`. Expected: PASS, kein vorhandenes Bild anders.
- [ ] **Step 5: Commit** `Stufe 3b Task 10: Allergene in der Kassa, Allergenliste drucken`.

---

## Teil 5: Offene Punkte aus Stufe 3a

### Task 11: Stationen und Druck (Spec 5.4 Punkte 1, 3, 4, 11)

**Files:**
- Create: `app/test/features/stufe_3b_station_points_test.dart`
- Modify: `app/lib/features/settings/printer_panel.dart`, `app/lib/features/settings/station_block.dart`, `app/lib/features/kassa/late_kitchen.dart`, `app/lib/features/kassa/kassa_screen.dart`, `app/lib/features/orders/order_kitchen.dart`, `app/lib/devices/device_providers.dart`, `app/lib/l10n/app_*.arb`
- Test: die neue Datei; `app/test/devices/` für Punkt 11 (neuer Test ans Ende der passenden Datei)

**Interfaces:**
- Produces:

```dart
// features/orders/order_kitchen.dart: neuer Weg neben reprintRound; reprintRound bleibt Zeichen für Zeichen und liefert weiter dasselbe.
/// Wie reprintRound, sagt aber dazu, an welcher Station der erste Fehler war (null, wenn alles gut ging oder
/// keine Station druckt).
Future<({PrintOutcome outcome, String? station})?> reprintRoundAt(String orderId, int round);
// features/kassa/late_kitchen.dart: LateKitchenTicket bekommt wahlfrei
final Map<String, PrintProblem> problems;     // Grund je Station; Vorgabe const {}
PrintProblem problemOf(String station);       // aus problems, sonst problem
```

Regeln:
- **Punkt 1:** `PrinterPanel` startet für eine Station mit "Eigener Drucker" ohne gewählten Drucker keine Suche beim Öffnen der Einstellungen. Die Suche startet beim Tipp auf "Eigener Drucker" (`station-printer-own-<key>`) und beim Tipp auf die neue Taste "Drucker suchen" (`station-printer-search-<key>`), die dort steht, wo sonst die Liste der gefundenen Drucker stünde. Der Bondrucker und die Küche verhalten sich wie in 1.14.0 (ihre vorhandenen Tests bleiben grün).
- **Punkt 3:** Der Hinweis über dem Bon merkt sich den Grund je Station. Fehlen mehrere Zettel, zeigt er den Grund der Station, die in `compareStations` zuerst kommt (die Küche zuerst). Wird der Zettel einer Station nachgedruckt, fällt ihr Grund weg und der Hinweis zeigt den Grund einer Station, die noch fehlt.
- **Punkt 4a:** Die zwei Stellen `kitchenOn:` in `kassa_screen.dart` nehmen die Einstellung der Küche, die für die Bestellung gilt (`kitchenModeFor`), nicht `settings.kitchenMode`.
- **Punkt 4b:** `kassa_screen.dart` ruft für "Küchenbon noch einmal" `reprintRoundAt`. Scheitert der Druck an einer weiteren Station, nennt der Satz diese Station und ihren Grund ("Bar: Drucker nicht erreichbar"), nicht "Kein Küchendrucker eingerichtet". Scheitert die Küche oder gibt es keine weiteren Stationen, ist der Satz wie in 1.14.0.
- **Punkt 11:** `kitchenSharesReceiptPrinter` vergleicht über `printerDeviceAddress` (mit und ohne `:9100` gleich).

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Punkt 1: Einstellungen öffnen mit Bar "Eigener Drucker" ohne Drucker: die Suche startet nicht; "Drucker suchen" startet sie einmal', ...);
testWidgets('Punkt 1: Tipp auf "Eigener Drucker" startet die Suche einmal', ...);
testWidgets('Punkt 3: Küche "Papier leer" und Bar "nicht erreichbar": der Hinweis nennt "Papier leer"; nach dem Nachdruck der Küche "nicht erreichbar"', ...);
testWidgets('Punkt 4a: Küche für die Bestellung aus, allgemein an: "Küchenbon noch einmal" steht nicht da', ...);
test('Punkt 4b: reprintRoundAt: Küche gut, Bar scheitert → station bar; beide gut → station null; reprintRound liefert wie bisher', ...);
testWidgets('Punkt 4b: scheitert die Bar, nennt der Satz die Bar und ihren Grund', ...);
test('Punkt 11: Bondrucker "192.0.2.10" und Küche "192.0.2.10:9100" teilen ein Gerät (eine Warteschlange)', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/stufe_3b_station_points_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dazu `test/features/order_kitchen_test.dart test/features/order_kitchen_station_test.dart test/features/printer_settings_test.dart test/features/stufe_3a_off_test.dart test/features/stufe_3b_off_test.dart` und die vorhandenen Tests zu Stationen (`test/features/station*_test.dart`). Expected: PASS, kein vorhandener Test anders.
- [ ] **Step 5: Commit** `Stufe 3b Task 11: offene Punkte zu Stationen und Druck`.

### Task 12: Kleine Punkte an Bildschirmen (Spec 5.4 Punkte 2, 5, 6, 7, 9, 10, 12)

**Files:**
- Create: `app/test/features/stufe_3b_small_points_test.dart`
- Modify: `app/lib/features/settings/station_block.dart`, `app/lib/features/kassa/cart_panel.dart` (oder die Datei, in der das x der Trennlinie liegt), `app/lib/features/kassa/customer_form.dart`, `app/lib/features/kassa/item_tile.dart`, `app/lib/ui/language_picker.dart`, `app/lib/ui/tokens.dart`, `app/lib/features/orders/cancel_sheet.dart` (nur Kommentar)

Regeln:
- **Punkt 2:** In der Rückfrage "Station entfernen" ist `station-remove-confirm` umrandet in der Warnfarbe, nicht mehr die gefüllte Haupttaste; dieselbe Form wie `room-remove-confirm` aus Task 3 (ein gemeinsamer Baustein). Bilder der Stelle S nur mit Nikos Ja.
- **Punkt 5:** Das x einer neuen Trennlinie "Nächster Gang" nimmt in den ersten 300 ms nach dem Anlegen keinen Tipp an (`KassaTokens.courseSeparatorGuard = Duration(milliseconds: 300)`). Danach wie bisher.
- **Punkt 6:** `customer_form.dart` schließt nach dem Speichern nur, wenn das Blatt noch oben liegt (`lib/ui/close_if_current.dart`, wie `sold_out_sheet.dart`).
- **Punkt 7:** zwei neue Tests: Neustart im Imbiss mit offener Bestellung (der Hinweis und die Bestellung sind nach dem Neustart da, der Betrag stimmt); der Drucker einer Station hängt (antwortet nie): nur der Zettel dieser Station zeigt "Küchenbon fehlt" mit ihrem Namen, der Zettel der Küche ist gedruckt, nichts druckt doppelt.
- **Punkt 9:** Die Stückzahl auf der Kachel eines Artikels wird nicht abgeschnitten: Sie steht in einer `FittedBox` (wird kleiner) ohne Auslassungspunkte. Wo sie heute passt, sieht die Kachel gleich aus.
- **Punkt 10:** Die gewählte Sprachtaste zeigt den Namen bei 1024 x 600 und Schrift 1,3 in derselben Schriftgröße wie die anderen Tasten (der Haken nimmt dem Namen keinen Platz weg).
- **Punkt 12:** Die Kommentare zu `KassaTokens.cancelCompactBelow` (in `tokens.dart` und über dem Blatt in `cancel_sheet.dart`) sagen, dass die Grenze die Höhe des Blatts misst und 1280 x 720 auch bei normaler Schrift kompakt ist. Kein Code ändert sich.
- Zeigt ein vorhandenes Bild nach Punkt 9 oder 10 etwas anderes: nicht anpassen, in `old-tests.md` unter "nicht genannt" listen, im Bericht nennen.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Punkt 2: station-remove-confirm ist umrandet, nicht gefüllt', ...);
testWidgets('Punkt 5: Tipp auf das x 100 ms nach "Nächster Gang" tut nichts; nach 400 ms entfernt er die Trennlinie', ...);
testWidgets('Punkt 6: Kundendaten speichern, während ein anderes Blatt darüber liegt: das obere Blatt bleibt offen', ...);
testWidgets('Punkt 7: Neustart im Imbiss mit offener Bestellung', ...);
testWidgets('Punkt 7: hängender Drucker der Bar', ...);
testWidgets('Punkt 9: Stückzahl 12 bei Schrift 1,3 auf der schmalsten Kachel: der ganze Text steht da, kein "…"', ...);
testWidgets('Punkt 10: 1024 x 600, Schrift 1,3: der Name auf der gewählten Sprachtaste ist so groß wie auf den anderen', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/stufe_3b_small_points_test.dart`. Expected: FAIL (außer den zwei Tests zu Punkt 7, die neu sind und grün sein dürfen; dann im Bericht sagen, mit welcher Probe sie rot werden).
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen.** Dazu `test/features/l10n_*_test.dart test/features/stufe_3a_off_test.dart test/features/stufe_3b_off_test.dart test/features/room_settings_test.dart` und die Bilder mit Sprachtasten und Kacheln (`test/golden/`: nur die Dateien, die `language_picker` oder `item_tile` zeigen). Expected: PASS; rot höchstens Bilder der Stelle S (ohne Ja gelistet) und was unter "nicht genannt" steht.
- [ ] **Step 5: Commit** `Stufe 3b Task 12: kleine Punkte aus Stufe 3a`.

---

## Teil 6: Große Tests, Version, Nachträge

### Task 13: Abläufe im Ganzen

Spec 7 (Räume, Plan, Allergene im Ganzen).

**Files:**
- Create: `app/test/features/stufe_3b_evening_test.dart`, `app/test/features/room_crash_test.dart`, `app/test/data/room_random_test.dart`
- Modify: `app/test/features/stufe_3b_off_test.dart` (nur wenn ein Weg fehlt, den dieser Plan beschreibt)

Regeln (nur Tests; findet ein Test einen Fehler, wird der Fehler behoben und im Bericht genannt):
- **Ein Abend:** Restaurant, Lokal 1 bis 12 mit Plan, Gastgarten 20 bis 27 ohne Plan, Bar als Station, Gänge an. Bestellung an Tisch 3 im Plan, an Tisch 21 im Gastgarten, "Tisch wechseln" von 21 auf 5 (Blatt nach Räumen), langer Tipp auf Huhn Bowl zeigt die Allergene, getrennt zahlen an Tisch 3, Tagesabschluss. Am Ende: Jeder Bon nennt "Tisch N" ohne Raum; die Summe des Tages ist die Summe der Bons; Protokoll und Liste "noch zu senden" enthalten keinen Raum.
- **Neustart:** Räume, Plan und der Stand "Anordnen" (jede Änderung ist gespeichert) sind nach einem Neustart da; der gewählte Raum ist wieder der erste; ein Absturz zwischen zwei Schritten beim Anordnen lässt einen lesbaren Plan zurück.
- **Zufall (fester Samen, 300 Schritte):** `addRoom`, `setRoomRange`, `removeRoom`, `placeTable`, Bestellung öffnen und schließen in zufälliger Folge. Nach jedem Schritt gilt: Bereiche überschneiden sich nicht; alle Nummern 1 bis 99; jede offene Bestellung hat ihre Nummer wie beim Öffnen; jede offene Bestellung ist in genau einem Raum der Übersicht sichtbar (`shownIn`) oder ohne Räume in `shownWithoutRooms`; je Raum ist jeder Tisch genau einmal in `plan` oder `unplaced`; kein Feld ist doppelt belegt.
- **Mit Räumen bleibt das Alte:** `stufe_2_off_test.dart` und `stufe_3a_off_test.dart` laufen unverändert. Ein neuer Test wiederholt den Ablauf "Bon, Küchenzettel, Entwurf, Protokoll" aus `stufe_3b_off_test.dart` **mit** zwei Räumen und Plan und erwartet dieselben Ausdrucke und Einträge.

- [ ] **Step 1: Tests schreiben und laufen lassen.** Run: `cd app && ~/flutter/bin/flutter test test/features/stufe_3b_evening_test.dart test/features/room_crash_test.dart test/data/room_random_test.dart test/features/stufe_3b_off_test.dart`.
- [ ] **Step 2: Jeden Test einmal rot sehen** (eine Zeile im Code kurz ändern, Test scheitert, Änderung zurück); die Probe je Test steht im Bericht.
- [ ] **Step 3: Gefundene Fehler beheben, jeder mit eigenem kleinen Test.**
- [ ] **Step 4: Commit** `Stufe 3b Task 13: Abläufe im Ganzen`.

### Task 14: Fünf Sprachen, zwei Größen, hell und dunkel

Spec 3 (fünf Sprachen), 7.

**Files:**
- Create: `app/test/features/l10n_stufe_3b_test.dart`
- Modify: `tool/l10n_review.dart`, `docs/uebersetzungen/*.md` (nur wenn ein Text sich ändert)

Regeln:
- Muster `l10n_stufe_3a_test.dart`, mit `checkScreen` aus `test/support/l10n_check.dart`. Bildschirme: Karte "Räume" (leer, zwei Räume, Rückfrage), Blatt der Namen, Übersicht mit sechs Räumen, Plan (frei und besetzt mit allen Zeichen), "Anordnen" mit gewähltem Tisch, "Tisch wechseln" mit Räumen, Blatt der Allergene, Detail mit der Zeile "Allergene", Blatt beim langen Tipp mit allen 14 Allergenen. Je Bildschirm: fünf Sprachen, 1280 x 800 und 1024 x 600, Schrift 1,0 und 1,3. Geprüft wird wie in 3a: kein deutscher Text in einer anderen Sprache, kein Überlauf, kein abgeschnittener Text, Tippflächen mindestens 48 dp, Beträge und Buchstaben von links nach rechts.
- Arabisch: Die Reihe der Räume und alle Blätter laufen von rechts; das Raster des Plans nicht.
- Der Test räumt seine Handles mit `try/finally` auf.
- Findet der Test einen Fehler im Bildschirm, wird der Bildschirm behoben, nicht der Test gelockert.

- [ ] **Step 1: Test schreiben und laufen lassen.** Run: `cd app && ~/flutter/bin/flutter test test/features/l10n_stufe_3b_test.dart test/l10n_review_test.dart`.
- [ ] **Step 2: Je Prüfung eine Probe, die rot wird** (ein deutsches Wort in `app_en.arb`, ein zu langer Text, eine Taste mit 40 dp); Proben zurücknehmen; im Bericht nennen.
- [ ] **Step 3: Gefundene Fehler beheben.**
- [ ] **Step 4: Commit** `Stufe 3b Task 14: fünf Sprachen, zwei Größen`.

### Task 15: Version, Prüfliste, Nachträge

Spec 5.6, 9.

**Files:**
- Create: `docs/testen/stufe-3b-pruefliste.md`
- Modify: `app/pubspec.yaml` (`version: 1.15.0+17`), `PRODUCT.md`, `docs/superpowers/specs/2026-11-30-stufe-3b-raeume-tischplan-allergene-design.md` (neuer Abschnitt 10 "Beim Bau festgelegt" und "Offen (bald beheben)")
- Stelle C nur mit Nikos Ja.

Regeln:
- Die Prüfliste ist für Niko am Tablet, in einfachen Worten, Muster `docs/testen/stufe-3a-pruefliste.md`. Teile: A Update (alles wie vorher, wenn nichts eingestellt ist), B Räume anlegen und ändern, C Übersicht mit Räumen und "Tisch wechseln", D Plan anordnen, E Plan im Betrieb (besetzt, Zeichen), F Allergene eintragen und in der Kassa ansehen, G Allergenliste drucken, H Speisekarten-Datei mit `allergene`, I die kleinen Punkte aus 5.4, J ein echter Tagesabschluss. Oben steht: zuerst der Server, dann das Tablet.
- In der Prüfliste steht der Hinweis aus Spec 5.3: Extras haben keine eigenen Allergene; Schulung und Aushang bleiben Sache des Betriebs; die Namen in Englisch, Chinesisch, Türkisch und Arabisch muss jemand gegenlesen.
- Abschnitt 10 der Spec sammelt alles, was der Bau anders oder genauer festgelegt hat als die Abschnitte 1 bis 9 (aus den Berichten der Aufgaben), und die Punkte, die offen bleiben.
- Keine Server-Adresse, kein Link zur Installationsdatei im Repo.

- [ ] **Step 1: Version setzen**, `cd app && ~/flutter/bin/flutter test test/features/server_settings_test.dart` (oder die Datei, die die Versionszeile prüft) und `flutter analyze`.
- [ ] **Step 2: Prüfliste, `PRODUCT.md`, Abschnitt 10 der Spec schreiben.**
- [ ] **Step 3: Commit** `Stufe 3b Task 15: Version 1.15.0, Prüfliste, Nachträge`.

### Task 16: Die genannten Stellen nachholen (nur mit Nikos Ja)

Diese Aufgabe läuft nur, wenn im Auftrag steht "Nikos Ja liegt vor" samt Zeit und den Buchstaben, für die es gilt. Ohne Ja läuft sie nicht, und die Stellen bleiben rot und gelistet.

**Files:**
- Modify (nur die Stellen, für die das Ja gilt): A `app/test/data/migration_test.dart`, `migration_v6_test.dart` bis `migration_v11_test.dart`; B `server/test/migrate.test.ts`; C die 30 Bilder `app/test/golden/**/einstellungen_server_*`; E Bilder `einstellungen_art_*`; M Bilder `artikel_liste_*`; S Bilder `einstellungen_station_*` mit der Rückfrage; T `app/test/features/l10n_orders_test.dart`, `app/test/support/l10n_check.dart`; U `shared/fixtures/sync/pull_full.json`, `pull_delta.json`
- Create: `old-tests.md` neben dem Bericht (Datei, Zeile oder Bild, alter Wert, neuer Wert, Buchstabe der Stelle)

Regeln:
- Je Stelle genau das, was die Global Constraints nennen, und nichts sonst. Keine Erwartung zu einem Betrag ändert sich, kein Test verliert eine Erwartung.
- **Bilder (C, E, M, S):** Vor dem Erneuern jedes Bild alt und neu ansehen und im Bericht je Gruppe einen Satz schreiben, was anders ist (C: nur die Versionszeile; E: die Karte "Räume" unter "Tische"; M: die Zeile "Allergene"; S: die Taste "Entfernen" umrandet). Ist auf einem Bild mehr anders als das: nicht erneuern, unter "nicht genannt" listen. Nur die genannten Dateien erneuern (`--update-goldens` mit `--plain-name` oder dem Pfad einer Datei, nie über den ganzen Ordner).
- **T:** `l10n_orders_test.dart` ruft `arbTexts`, `checkScreen` und `smallTapTargets` aus `test/support/l10n_check.dart` und verliert die eigene Kopie. Beleg im Bericht: die Zahl der Tests in der Datei vorher und nachher (gleich), die Liste der Testnamen vorher und nachher (gleich), und je Prüfung (deutscher Text, Überlauf, abgeschnittener Text, kleine Tippfläche) eine Probe, die den Test rot macht. Was die Kopie strenger prüfte als der Helfer, wandert in den Helfer, nicht weg.
- **U:** nur `"allergens": null` je Artikel-Zeile dazu, Reihenfolge der Schlüssel wie der Server sie liefert (der Test `sync_fixtures.test.ts` sagt, wie).
- Danach laufen die betroffenen Dateien einzeln; die ganzen Suiten laufen auf GitHub.

- [ ] **Step 1: Je Stelle ändern, einzeln laufen lassen, in `old-tests.md` eintragen.**
- [ ] **Step 2: Commit** je Stelle oder Gruppe: `Stufe 3b Task 16: Stelle <Buchstabe> nachgeholt`.

---

## Reihenfolge und Abhängigkeiten

Task 1 bis 15 der Reihe nach, dann Task 16, sobald Nikos Ja vorliegt. Task 8 (Server) braucht die gemeinsamen Dateien aus Task 7. Task 12 Punkt 2 braucht den Baustein der Rückfrage aus Task 3. Task 13 und 14 brauchen alles davor.

## Selbstprüfung des Plans

- Spec 5.1: Task 2, 3, 4. Spec 5.2: Task 5, 6. Spec 5.3: Task 7, 8, 9, 10. Spec 5.4: Punkte 1, 3, 4, 11 in Task 11; 2, 5, 6, 7, 9, 10, 12 in Task 12; 8 in Task 16 (Stelle T). Spec 5.5: Task 1, 2, 7, 8. Spec 5.6: Task 15. Spec 7: Task 1 (Umstellung, "nichts eingestellt"), 13, 14, 16.
- Review Focus 1: Task 2, 4, 13. 2: Task 1, 5. 3: Task 7, 8. 4: Task 7, 8. 5: Task 4, 5, 9, 10, 14.
