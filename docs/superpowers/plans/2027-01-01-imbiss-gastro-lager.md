# Imbisskasse mit Lager, Gastrokasse getrennt: Bauplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.
> Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Zwei Installationsdateien (Kassa Imbiss mit Lager, Kassa Gastro) aus einem Code, 1.23.0.

**Architecture:** Eine Angabe beim Bauen (`KASSA_EDITION`) wählt die Ausgabe; Dart liest sie über `--dart-define`,
Gradle über die Umgebung. Das Lager sind drei Tabellen am Tablet (Waren, Rezepte, Bewegungen); der Bon schreibt die
Bewegungen in seiner Transaktion.

**Tech Stack:** Flutter, Riverpod, Drift (SQLite), Gradle (Kotlin DSL).

**Spec:** `docs/superpowers/specs/2027-01-01-imbiss-gastro-lager-design.md`

## Global Constraints

- Version 1.23.0; Build Imbiss 28, Gastro 29; Tablet-Datenbank 18.
- Ausgabe ohne Angabe (`all`) verhält sich wie 1.22.0 und hat kein Lager: alte Tests und Bilder bleiben.
- Kennung Gastro `io.github.n1kob1ko.kassa.gastro`, Name "Kassa Gastro"; Imbiss behält `io.github.n1kob1ko.kassa`.
- Mengen in Tausendsteln der Einheit (`*_milli`, int).
- Keine Tastatur außer dem Namen einer neuen Ware (über `CatalogNameField`).
- Alle neuen Texte in de, en, zh, tr, ar, sr, hr, hi; `dart run tool/l10n_review.dart` danach.

## Review Focus

- Bon mit Artikel, dessen Ware stillgelegt ist: Bon geht durch, keine Bewegung für die stillgelegte Ware (Task 4).
- Storno eines Bons von vor dem Update (ohne Bewegungen): Storno geht, keine Bewegung (Task 4).
- Gleiche Ware in Rezept des Artikels und der Option: eine Bewegung mit der Summe (Task 4).
- Gezählt bei Bestand unter 0: Differenz stimmt, Bestand = Gezählt (Task 3).
- Einheit ändern nach der ersten Bewegung: abgelehnt (Task 3).

---

### Task 1: Ausgaben Imbiss und Gastro

**Files:** Create `app/lib/core/edition.dart`; Modify `app/lib/data/providers.dart` (`planProvider`),
`app/lib/features/settings/register_kind_section.dart`, `app/lib/sync/server_changes.dart` (`_writePlan`),
`app/lib/main.dart` (Gastro-Start), Versionszeile in den Einstellungen, `app/android/app/build.gradle.kts`,
`tool/build_apk.sh`, `tool/test_build_apk.sh`; Test `app/test/core/edition_test.dart`, `app/test/features/edition_settings_test.dart`.

**Interfaces:** Produces `enum AppEdition { all, imbiss, gastro }` mit `static AppEdition parse(String)`,
`bool get hasStock` (nur imbiss), `bool get imbissOnly`, `String get productName`; `const buildEdition`;
`final editionProvider = Provider<AppEdition>((_) => buildEdition)`; `SettingsRepository.initRegisterKind(RegisterKind)`
(legt die Zeile nur an, wenn sie fehlt).

- [ ] Tests: `parse('')==all`, `parse('imbiss')`, `parse('gastro')`, Unbekanntes → all; `planProvider` mit
  Ausgabe imbiss ungekoppelt = `BusinessPlan.imbiss`; Einstellungen mit Ausgabe imbiss zeigen
  `register-kind-section` nicht; `initRegisterKind(restaurant)` ohne Zeile → restaurant, mit Zeile → unverändert.
- [ ] Umsetzen. Gradle: `KASSA_EDITION=gastro` → `applicationIdSuffix = ".gastro"`, `resValue app_name`; Manifest-Label
  `@string/app_name`. Skript: Angabe Pflicht, Dateiname `kassa-<edition>-<version><suffix>.apk`, `--dart-define`.
- [ ] Tests grün, Commit.

### Task 2: Lager-Domäne

**Files:** Create `app/lib/domain/stock.dart`; Test `app/test/domain/stock_test.dart`.

**Interfaces:** `enum StockUnit { piece, kg, liter }`; `class StockItem {id, name, unit, minMilli?, targetMilli?,
packMilli?, position}`; `class StockLevel {item, milli}` mit `StockStatus status` (`empty`, `low`, `ok`) und
`int? buyMilli`; `String formatStockAmount(int milli, StockUnit unit, {bool recipe = false})`; `QuantityInput`
(Ziffern, Komma, bis 3 Stellen, `milli`).

- [ ] Tests mit den Werten der Spec 8 und 9: Ziel = target ?? 2·min ?? pack; Gebinde 24, Bestand 5, min 24 → kaufen
  48 (2 Kisten); ≤ 0 immer auf der Liste; "3,25 kg", "120 g", "1,5 l", "330 ml", "12 Stk.", "0,5 Stk.".
- [ ] Umsetzen, grün, Commit.

### Task 3: Datenbank 18 und StockRepository

**Files:** Modify `app/lib/data/database.dart` (Tabellen `stock_items`, `stock_recipes`, `stock_moves`,
`_stepTo18` wiederholbar); Dump `app/drift_schemas/drift_schema_v18.json`, `test/data/generated_migrations/`;
Create `app/lib/data/stock_repository.dart`, `app/test/data/stock_repository_test.dart`,
`app/test/data/migration_v18_test.dart`.

**Interfaces:** `StockRepository(KassaDatabase, Clock)`: `createItem(name, unit) → String`, `updateItem(id, {name,
minMilli, targetMilli, packMilli, unit})` (Einheit nur ohne Bewegung, sonst `StockUnitLockedException`),
`archiveItem/restoreItem`, `book(id, StockMoveKind, milli, {staff})` (delivery +, waste −, count setzt),
`setRecipe(ownerKind, ownerId, stockItemId, milli)` (0 löscht), `watchLevels() → Stream<List<StockLevel>>`,
`watchRecipes()`, `countSelf(Item) `, `countSelfCategory(List<Item>)`, `bookSale(receiptId, Cart, staff)`,
`bookVoid(originalId, voidId, staff)`.

- [ ] Migrationstest 17 → 18 (Tabellen neu, alles andere gleich), Repository-Tests inkl. Review Focus 4 und 5.
- [ ] Umsetzen, `dart run build_runner build`, Schema-Dump, grün, Commit.

### Task 4: Abbuchen beim Bon

**Files:** Modify `app/lib/data/receipt_repository.dart` (`_writeSale`, `voidReceipt`, Konstruktor `stock`);
Test `app/test/data/stock_booking_test.dart`.

- [ ] Tests: Verkauf Kebap×2 bucht 2×Rezept; Option-Rezept zählt mit; Storno spiegelt; ohne Rezept keine Bewegung;
  Übungs-Bon keine; Review Focus 1–3.
- [ ] Umsetzen, grün, Commit.

### Task 5: Bereich Lager

**Files:** Create `app/lib/features/stock/` (`stock_screen.dart`, `stock_list.dart`, `stock_detail.dart`,
`shopping_list.dart`, `recipe_editor.dart`, `quantity_sheet.dart`, `shopping_print.dart`); Modify
`app/lib/ui/app_header.dart` (`AppArea.stock`, Zahl am Reiter, nur bei `hasStock`),
`app/lib/features/shell/shell_screen.dart`, `app/lib/data/providers.dart`; Test `app/test/features/stock_screen_test.dart`,
Bild `app/test/golden/stock_golden_test.dart`.

- [ ] Widget-Tests: Reiter nur bei Ausgabe imbiss; Ware anlegen, Lieferung +24, Nachkaufen zeigt Zahl; Zählt sich selbst;
  Rezept-Zutat hinzufügen; Einkaufsliste drucken ruft den Drucker.
- [ ] Umsetzen, grün, Commit.

### Task 6: Texte, Version, Unterlagen, Bau

- [ ] Alle Texte in 8 Sprachen, Gegenlese-Listen erzeugen; Version 1.23.0 (pubspec +28, `app_info.dart`), Bilder mit
  Versionszeile; `PRODUCT.md`, Prüfliste `docs/testen/imbiss-gastro-lager-pruefliste.md`.
- [ ] Zweig hochladen, GitHub `app` grün; beide Dateien bauen, prüfen (Kennung, Zertifikat), hochladen lassen.
