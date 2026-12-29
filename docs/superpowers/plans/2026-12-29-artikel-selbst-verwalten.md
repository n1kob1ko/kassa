# Artikel selbst verwalten (1.22.0) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Der Chef legt am Tablet Artikel und Kategorien an, ändert Name, Steuersatz, Kategorie, entfernt und holt zurück; gekoppelt geht alles über den Server an alle Geräte.

**Architecture:** Wie Preis und Allergene heute: pro Feld ein Eintrag "noch zu senden", am Server pro Feld spätere Änderung gewinnt (`*_changed_at`). Neue Einträge `item_create`, `category_create`, `category_change`; `item_change` bekommt `name`, `taxPercent`, `categoryId`, `archived`. `origin` ('menu'|'kassa') schützt am Tablet Angelegtes vor dem Stilllegen durch die Datei.

**Tech Stack:** Flutter/Dart (drift, riverpod), Node 22/Fastify/PostgreSQL (vitest), wie bisher.

**Spec:** `docs/superpowers/specs/2026-12-29-artikel-selbst-verwalten-design.md`

## Global Constraints

- Version 1.22.0 Build 27, Datenbank am Tablet 17, Server-Migration `0011_kassa_items.sql`. Alte Migrationen nie ändern.
- Erlaubte Sätze: 20, 10, 13, 0, 19. Tasten 20/10/13/0, 19 nur wenn der Artikel 19 hat.
- Namen 1 bis 60 Zeichen nach `trim()` am Tablet, Server nimmt 1 bis 120. Preis 0 bis 9.999.999 Cent.
- Neue Kennung: `k-` + 12 Zeichen aus `a-z0-9` (`Random.secure`).
- Texte in allen Sprachen der App (de, en, zh, tr, ar; sr, hr, hi nach dem Merge des Sprachen-Zweigs), Listen zum Gegenlesen neu erzeugen (`dart run tool/l10n_review.dart`).
- Tastatur nur in `lib/features/items/name_dialog.dart` (in `_allowed` von `test/no_text_field_test.dart` aufnehmen).
- Touch: Tasten mindestens 56 dp hoch, Rückgängig-Hinweis mit `undo_toast.dart`.

## Review Focus

- Wiederholte Sendung (gleicher `item_create` zweimal, nach Zeitüberschreitung): Server nimmt an, ändert nichts.
- `item_create` kommt an, bevor die selbst angelegte Kategorie da ist (Reihenfolge der Outbox): Kategorie-Eintrag muss vorher entstehen; Test, dass `category_create` vor `item_create` gesendet wird.
- Holen vom Server während ein neuer Artikel noch nicht gesendet ist: Artikel bleibt am Tablet und aktiv (auch bei `replaceAll` nach dem Koppeln nicht, dort verfällt er wie alle wartenden Artikel-Änderungen; so dokumentiert).
- Datei-Import legt Kategorie mit aktivem Kassa-Artikel nicht still.
- Kategorie entfernen mit Artikeln darin: Taste gesperrt, Satz warum.

---

### Task S1: Migration 0011

**Files:** Create `server/migrations/0011_kassa_items.sql`; Test `server/test/schema.test.ts` (Spalten), `server/test/migrate.test.ts` falls dort die Liste steht.

- [ ] Test: nach Migration haben `items` die Spalten `origin` (default `'menu'`), `name_changed_at`, `tax_changed_at`, `category_changed_at`, `archived_changed_at`; `categories` `origin`, `name_changed_at`, `archived_changed_at`. Check `origin in ('menu','kassa')`.
- [ ] Migration schreiben (nur `alter table ... add column`, Trigger und Rechte bleiben wie 0008).
- [ ] `cd server && npx vitest run test/schema.test.ts test/migrate.test.ts` grün. Commit.

### Task S2: Push der neuen Einträge

**Files:** Modify `server/src/device/push_item_change.ts`, `server/src/device/push.ts` (Handler, `WRITE_KINDS`); Create `server/src/device/push_catalog.ts`; Test `server/test/push_item_change.test.ts`, Create `server/test/push_catalog.test.ts`.

**Interfaces:** `ItemField` += `'name' | 'taxPercent' | 'categoryId' | 'archived'`; `applyItemField` wie bisher, für `categoryId` vorher Prüfung → `'unknown_category'`. `applyCategoryField(c, businessId, categoryId, field: 'name'|'archived', value, changedAt)` gleiche Regel. Handler `item_create`, `category_create`, `category_change`.

- [ ] Tests: `item_change` name/taxPercent/archived gesetzt, älterer abgewiesen; `categoryId` unbekannt → rejected `unknown_category`; `taxPercent: 5` → invalid. `item_create` legt mit `origin='kassa'`, `in_sale=true`, `favorite=false`, alle `*_changed_at = createdAt` an, zweimal → einmal da, Ergebnis accepted; unbekannte Kategorie → rejected `unknown_category`. `category_create` analog; `category_change` name/archived. Jede Annahme erhöht `change_seq` (Holen liefert die Zeile).
- [ ] Umsetzen. Zeitpunkt in der Zukunft gilt als jetzt (wie `handleItemChange`).
- [ ] `npx vitest run test/push_item_change.test.ts test/push_catalog.test.ts test/push.test.ts` grün, `npm run typecheck`. Commit.

### Task S3: Import mit origin und Zeitpunkten

**Files:** Modify `server/src/menu/import_menu.ts`; Test `server/test/import_menu.test.ts`.

- [ ] Tests: Kassa-Artikel nicht in der Datei bleibt aktiv; Menü-Artikel nicht in der Datei wird stillgelegt (wie bisher); Kategorie mit aktivem Kassa-Artikel bleibt aktiv; Kassa-Kategorie nicht in der Datei bleibt; geänderter Name/Satz/Kategorie/Wiederaufnahme setzt `name_changed_at`/`tax_changed_at`/`category_changed_at`/`archived_changed_at` auf `now`, unveränderte bleiben.
- [ ] Umsetzen. Grün, Commit.

### Task A1: Tablet Datenbank 17

**Files:** Modify `app/lib/data/database.dart` (`origin` in `CategoryRows`, `ItemRows`, Vorgabe `'menu'`, `_stepTo17` wiederholbar), Dump `app/drift_schemas/drift_schema_v17.json`, `app/test/data/generated_migrations/`; Create `app/test/data/migration_v17_test.dart`, Fixture `kassa_v16.sqlite` (aus v15 + Schritt 16, wie v16-Test es beschreibt).

- [ ] Test: von 16 auf 17 bleiben alle Zeilen, `origin = 'menu'`; Schema gleich dem frisch erzeugten.
- [ ] Umsetzen, `dart run build_runner build`, Dump und `schema generate`. Grün, Commit.

### Task A2: Katalog, Outbox, Abgleich

**Files:** Modify `app/lib/data/catalog_repository.dart`, `app/lib/data/outbox_repository.dart`, `app/lib/sync/push_wire.dart`, `app/lib/sync/server_changes.dart`, `app/lib/domain/catalog.dart` (`newCatalogId()`); Tests `app/test/data/catalog_repository_test.dart`, Create `app/test/data/catalog_edit_test.dart`, `app/test/sync/` (push_wire, server_changes).

**Interfaces (Produces):**
- `String newCatalogId([Random? r])` in `domain/catalog.dart`.
- `CatalogRepository.createItem({required String name, required int priceCents, required String categoryId, required TaxRate taxRate}) → Future<String>` (Kennung; Position = max+1; origin kassa).
- `updateItem(..., String? name, TaxRate? taxRate, String? categoryId, bool? archived)` (Erweiterung).
- `createCategory(String name) → Future<String>`, `updateCategory(String id, {String? name, bool? archived})` (archived nur ohne aktive Artikel, sonst `StateError`).
- `Stream<List<Item>> watchArchivedItems(String categoryId)`.
- `TaxRate usualTaxRate(Iterable<Item> items)` (häufigster, Gleichstand: höherer Satz, leer: 20) in `domain/catalog.dart`.
- Outbox: `addItemCreate(String itemId)`, `addCategoryCreate(String id)`, `addCategoryChange({id, field, value, changedAt})`; `pendingCategoryFields()`, `pendingCreatedItems()`; `clearItemChanges` löscht auch die drei neuen Arten.

- [ ] Tests: anlegen ungekoppelt → keine Outbox; gekoppelt → `category_create` vor `item_create`; `updateItem(name:)` gekoppelt → `item_change` name; Kategorie entfernen mit aktivem Artikel wirft; `push_wire` baut `item_create` aus der Zeile beim Senden (spätere Preisänderung vor dem Senden steht drin); Holen überschreibt wartende Felder von Kategorien nicht; Import am Tablet legt `origin='kassa'` nicht still; `usualTaxRate`.
- [ ] Umsetzen. `flutter test test/data/catalog_edit_test.dart test/data/catalog_repository_test.dart test/sync` grün. Commit.

### Task A3: Oberfläche Artikel

**Files:** Modify `app/lib/features/items/items_screen.dart`, `item_detail.dart`, `item_row.dart` (Zeile "+ Neuer Artikel", "Entfernte Artikel"), `app/lib/features/kassa/category_rail.dart` (optionale Endtaste); Create `app/lib/features/items/name_dialog.dart` (Dialog Neuer Artikel / Name ändern, einziges Textfeld), `category_sheet.dart` (Name, Bon geht an, Entfernen), `tax_rate_buttons.dart`, `category_picker.dart`; l10n alle `.arb`; `test/no_text_field_test.dart` (`_allowed` + `name_dialog.dart`); Tests `app/test/features/items/`.

- [ ] Widget-Tests: "+ Neuer Artikel" → Name, Preis "3,50", 10 % → Anlegen → Artikel in Liste, gewählt, 350 Cent, 10 %; "Anlegen" gesperrt ohne Namen; Steuersatz-Taste ändert Satz; Kategorie wechseln; Entfernen → weg, Rückgängig → wieder da; Entfernte Artikel → Zurückholen; neue Kategorie mit "Schank" → `categoryStations[id] == 'schank'`, mit "Kein Zettel" → in `skipCategories`; Kategorie mit Artikeln: Entfernen gesperrt mit Satz.
- [ ] Umsetzen mit den Bausteinen der App (`Pressable`, `AppToggle`, `KassaTokens`, `undo_toast`), Design-Regeln (Fitts, Hick, tabellarische Ziffern, Rückgängig statt Rückfrage).
- [ ] Gezielte Tests grün, `flutter analyze` ohne Befund. Commit.

### Task A4: Bilder, Version, Prüfliste

**Files:** Goldens unter `app/test/golden/` (Artikel-Bereich, Versionsnummer), `app/pubspec.yaml` (1.22.0+27), `app/lib/core/app_info.dart`, Create `docs/testen/artikel-selbst-pruefliste.md`; Spec Abschnitt 10.

- [ ] Neue Bilder für den Artikel-Bereich (leer, mit Dialog, Kategorie-Blatt); alte nur wo sich Versionsnummer oder Fußzeile "Kommt aus der Speisekarten-Datei" ändert, im Bericht nennen.
- [ ] Ganze Suite auf GitHub (Prüfungen `app`, `server`) grün.
- [ ] Commit, Push.

### Ausrollen (nach grünem GitHub)

- Server zuerst: `connect-service-source` auf den Commit; Log `/healthz` 200, Migration 0011 durch.
- Sprachen-Zweig mergen, sr/hr/hi der neuen Texte, Bau `tool/build_apk.sh arm64`, Datei über den RKSV-Thread hochladen, niko Bescheid.
