# Stufe 2: Offene Bestellungen an einer Kassa Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Jede Kassa hat eine Art (Imbiss oder Restaurant). Im Restaurant gibt es offene Bestellungen an Tischen und an der Theke: bonieren, "Bestellen" schickt nur Neues an die Küche, Bestelltes mit Grund stornieren, alles oder getrennt zahlen, Zwischenrechnung, Tisch wechseln, ein Protokoll je Bestellung. Im Imbiss ist nichts anders als in 1.12.0.

**Architecture:** Die Bestellung ist ein eigenes Ding neben dem Bon (`orders`, `order_lines`, `order_events`, `order_payments`, `kitchen_slips`). Eine bestellte Zeile trägt ihren Artikel als Schnappschuss und folgt der Speisekarte nicht mehr. Beim Zahlen entsteht aus gewählten Stück ein `Cart` mit eingefrorenen Zeilen und einem Verweis auf die Bestellung; er läuft durch dieselben Wege wie der Bon von heute (`ReceiptRepository.finalize…`, `SaleService`), und im selben Datenbank-Schritt werden die Stück an der Bestellung als bezahlt vermerkt. Die Kassa von heute bleibt der eine `cartProvider`; er bekommt ein Ziel (Sofort-Bon, Entwurf einer Bestellung, Zahlung einer Bestellung), damit Artikelraster, Blätter und Bezahlen unverändert weiter arbeiten. Jeder Zettel für die Küche hat einen gespeicherten Zustand. Das Protokoll geht über die Liste "noch zu senden" zur Ablage an den Server. Die ersten sieben Aufgaben ändern nur Daten und Regeln, danach kommen Einstellungen und Bildschirme.

**Tech Stack:** Flutter (flutter_riverpod, drift, `package:material_ui`, gen-l10n), Fastify + PostgreSQL (TypeScript, Node 22, zod, vitest), React 19 + TanStack Query (vitest).

**Spec:** `docs/superpowers/specs/2026-11-29-stufe-2-offene-bestellungen-design.md`. Wer eine Aufgabe umsetzt, liest den genannten Abschnitt der Spec mit. Stufe 1a und 1b sind gebaut und gelten weiter.

## Global Constraints

- Zweig `claude/project-thread-jyl5f5`. Kein PR. Unteragenten rollen nichts aus und laden nichts hoch: weder Server noch Installationsdatei.
- Plan und alle Doku auf Deutsch mit einfachen Worten. Namen im Code englisch. Texte an der Kassa deutsch mit österreichischen Begriffen (bonieren, Bon, Storno).
- Jeder neue Text an der Kassa steht in allen fünf ARB-Dateien (`de`, `en`, `zh`, `tr`, `ar`), Schlüssel englisch in lowerCamelCase mit Bereich vorn (`tables…`, `order…`, `split…`). Nach jeder Änderung an den ARB-Dateien: `~/flutter/bin/flutter gen-l10n` (die Datei `build/l10n_untranslated.json` bleibt leer) und `~/flutter/bin/dart run tool/l10n_review.dart` (sonst scheitert `test/l10n_review_test.dart`; die Listen in `docs/uebersetzungen/*.md` gehören in denselben Commit). Wörter: Tisch = Table, 桌, Masa, طاولة. Theke = Counter, 柜台, Tezgâh, الكاونتر. Bestellung = Order, 订单, Sipariş, طلب. Bestellen = Send order, 下单, Sipariş ver, إرسال الطلب. Zahlen = Pay, 结账, Öde, دفع. Getrennt = Split, 分开付, Ayrı, منفصل. Zwischenrechnung = Interim bill, 预结单, Ara hesap, فاتورة مؤقتة. Tisch wechseln = Move table, 换桌, Masa değiştir, تغيير الطاولة. Stornieren = Cancel, 取消, İptal et, إلغاء. Imbiss = Snack bar, 快餐店, Büfe, مطعم وجبات سريعة. Restaurant = Restaurant, 餐厅, Restoran, مطعم.
- Deutsch bleiben: Kundenbon und Zwischenrechnung (`receipt_layout.dart`, `interim_layout.dart`), Berichte (`report_layout.dart`), der Name der Bestellung am Bon ("Tisch 5", "Theke 3"), die Bildschirme der Einrichtung. Der Küchenbon steht in der Küchensprache, auch "Tisch 5".
- Tests zuerst (TDD). "Vorhanden" heißt: Den Test oder das Bild gab es schon in 1.12.0 (Commit `832ef94`). Kein vorhandener Test verliert eine Erwartung. Vorhandene Erwartungen und Bilder ändern sich nur an den Stellen, die dieser Plan beim Namen nennt, **Niko hat sie am 29.11.2026 um 11:55 (Wien) erlaubt** (Karte "Erlaube die Anpassungen an alten Tests und Bildern für Version 1.13.0?", Antwort "Ja, alles anpassen": Datenbank 9 auf 10, Server-Liste auf 0006, Form des Bons, Bilder der Einstellungen, zwei Stellen im Browser-Test). Wer eine Aufgabe umsetzt, ändert genau die genannte Stelle und nichts sonst, und schreibt jede geänderte Stelle (Datei, Zeile, alter Wert, neuer Wert) in `old-tests.md` neben seinen Bericht. Braucht ein vorhandener Test eine Änderung, die hier nicht genannt ist: nicht ändern, rot lassen, in `old-tests.md` unter "nicht genannt" listen. Lehnt die Sitzung eine genannte Änderung ab: HARD STOP (siehe unten). Wo weiter unten "nur mit Nikos Ja" steht, ist dieses Ja gemeint und liegt vor. Die genannten Stellen: Task 1 (Datenbank-Version 9 wird 10 in den Migrationstests; Vergleiche aller Trigger bekommen die neuen Schutz-Trigger dazu), Task 8 und 21 (Bilder der Einstellungen: neue Karte oben, Versionsnummer), Task 17 (Liste der Server-Migrationen bekommt `0006`; Vergleiche ganzer Bons in `server/test/receipts.test.ts` bekommen `orderId` und `orderName` mit `null`), Task 21 (zwei Stellen in `web/e2e`, offen seit 1.12.0).
- **HARD STOP:** Lehnt die Sitzung einen Befehl oder eine Änderung ab (Sicherheitsprüfung, Berechtigung), wird nichts umgangen: nicht derselbe Schritt auf anderem Weg, kein anderer Dateiname, kein anderes Werkzeug, kein Weiterreichen an einen anderen Agenten. Die Aufgabe endet mit `BLOCKED` und dem Wortlaut der Ablehnung. `.claude/settings.json` gehört Niko und wird nie angefasst. Nichts wird gelöscht außer Dateien, die die Aufgabe selbst angelegt hat.
- Datenbank am Tablet: Version 9 wird 10, mit Migration und Test auf einer Datenbank aus 1.12.0 (`test/data/fixtures/kassa_v9.sqlite`). Der Schlüssel der Installationsdatei wird nicht angefasst. `app/lib/rksv/` wird nicht angefasst.
- Version: App `1.13.0+15`, Server-Migration `0006`. `0001` bis `0005` nie ändern.
- **Bon im Abgleich:** Ein Bon aus einer Bestellung geht als `v: 4` (wie `v: 3`, dazu `orderId` und `orderName`). Jeder andere Bon geht weiter als `v: 3`, Byte für Byte wie in 1.12.0. So ändert sich im Imbiss auch im Abgleich nichts, und kein vorhandener Test zum Abgleich und keine gemeinsame Datei in `shared/fixtures` ändert sich. (Das ist enger als Spec 5.10 und wird dort in Task 21 nachgetragen.)
- **Imbiss bleibt gleich.** Steht die Kassa auf Imbiss (Vorgabe nach Update und bei neuer Installation), ist kein Tipp, kein Bildschirm und kein Ausdruck anders als in 1.12.0: `test/features/stufe_2_off_test.dart` (Task 8), `stufe_1a_off_test.dart` und `stufe_1b_off_test.dart` bleiben in jeder späteren Aufgabe grün, vorhandene Goldens ändern sich nicht (Ausnahme: Einstellungen, siehe oben).
- Nur Tippen: kein neues Textfeld. `test/no_text_field_test.dart` bleibt, wie es ist. Eingaben über Tasten, Plus und Minus und die vorhandenen Zahlenfelder. Tippflächen mindestens 48 dp. Farben und Maße nur aus `KassaTokens`/`KassaColors`, im Web aus `styles/tokens.css`. Jedes Zeichen auf einer Kachel hat Text, nicht nur Farbe.
- Feste Regeln der Bestellung (Spec 5.10), im Code geprüft und getestet: Für jede Zeile gilt immer `ordered = paid + cancelled + open` und `open >= 0`. Bon schreiben, Stück als bezahlt vermerken, Protokoll schreiben und Bestellung beenden geschehen in einer Transaktion. Ein Tisch hat höchstens eine offene Bestellung. Jeder Eintrag im Protokoll hat einen Kassentag (`DayRepository.openOrCreateDay()` in derselben Transaktion). `order_events` und `order_payments` nehmen kein UPDATE und kein DELETE an.
- Die Geld-Regeln aus 1b und die Absicherung der Kartenzahlung gelten unverändert: Die offene Zahlung steht in `pending_card_payments`, bevor das Terminal etwas erfährt; ab dem Aufruf des Terminals endet jeder Fehler als "unklar".
- Küche: Nichts druckt von selbst ein zweites Mal. Ein Zettel, dessen Ergebnis nicht feststeht, zeigt "Küchenbon fehlt" und fragt.
- Tests laufen so: am Tablet einzelne Dateien mit `cd app && ~/flutter/bin/flutter test <pfad>`; am Server `server/tool/test-db.sh start`, dann `cd server && npx vitest run test/<datei>` und `npm run typecheck`; im Web `cd web && npm test && npm run typecheck`. Die ganzen Suiten laufen auf GitHub (Workflows `app` und `server`) nach einem Push. Nie Flutter-Tests starten, während im selben Ordner ein APK-Bau läuft.
- Bekannt rot seit 1.12.0 und nicht Teil dieser Aufgaben: 20 Bilder `einstellungen_server_*` (zeigen die Versionsnummer). Wackelig und älter: `server/test/push_report.test.ts` (scheitert selten an "990").
- Kleine Helfer in den Test-Beispielen, die es noch nicht gibt, entstehen im selben Schritt: in der Test-Datei selbst, oder in `test/support/`, wenn eine zweite Datei sie braucht. Sie enthalten keine Erwartungen. Vorhandene Helfer: `pumpKassa`, `pumpKassaWith`, `setSettings`, `cartOf`, `tapKeys`, `textOf`, `buttonOf`, `queryRows`, `printerOf`, `shop` (`test/support/sales.dart`, `kassa_pump.dart`), `randomCart` (`test/support/random_cart.dart`). Neue gemeinsame Helfer für Bestellungen kommen nach `test/support/orders.dart` (Task 4 legt sie an).
- Nach Änderungen an `database.dart`: `~/flutter/bin/dart run build_runner build`. `flutter analyze` ohne Befund vor jedem Commit.
- Commit-Nachrichten deutsch, Form `Stufe 2 Task N: <was>`, jede endet mit genau diesen zwei Zeilen:
  ```
  Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01DHykqgFLoUjNABiyhcqtuv
  ```
- Das Repo ist öffentlich: keine Schlüssel, keine Server-Adresse, keine echten Umsätze, keine echten Firmen. Beispiele sind erfunden ("Beispiel-Gasthaus").

## Review Focus

1. **Speisekarte ändert sich zwischen Bestellen und Zahlen:** Preis geändert, Artikel gelöscht, Option gelöscht, Kategorie von "Küche" auf "ohne Küche" gestellt. Keine bestellte Zeile ändert sich: nicht in der Bestellung, nicht in der Zahl-Ansicht, nicht in einer gemerkten Kartenzahlung, nicht am Storno-Zettel (Tests in Task 3, 5, 6, 7).
2. **Absturz zwischen "Runde gespeichert" und "Ergebnis des Drucks":** Nach dem Neustart steht "Küchenbon fehlt" an der Kachel und in der Bestellung; nichts druckt von selbst. "Drucken" druckt genau einmal, "Ausblenden" nimmt den Hinweis weg (Tests in Task 7 und 10).
3. **Zwei Tipps kurz hintereinander:** zweimal "Bestellen" mit derselben Runde, zweimal "Bar" für dieselben Stück, "Stornieren" während die Zahl-Ansicht derselben Stück offen ist. Es gibt genau eine Runde, genau einen Bon, und nie mehr bezahlt oder storniert als offen (Tests in Task 4, 5, 13).
4. **Storno eines Bons, dessen Bestellung schon zu Ende ist, während der Tisch neu besetzt ist:** Die Zeilen stehen wieder offen, die Bestellung kommt als "Theke N" zurück (nächste freie Nummer), die neue Bestellung am Tisch bleibt unberührt; die Küche bekommt nichts (Tests in Task 5 und 16).
5. **Unklare Kartenzahlung einer Bestellung über einen Neustart:** Die Bestellung bleibt gesperrt (kein Nachbonieren, kein Storno, kein Zahlen, kein Tischwechsel). "Bezahlt" schreibt den Bon und vermerkt die Stück; "Nicht bezahlt" gibt die Bestellung frei und legt nichts auf den Sofort-Bon (Tests in Task 6 und 13).

---

## File Structure

Neu am Tablet (`app/lib/`):

| Datei | Aufgabe der Datei |
| --- | --- |
| `domain/order_line_snapshot.dart` | Der Artikel einer Zeile so, wie er bestellt wurde (mit Optionen und Gruppennamen), als JSON |
| `domain/order.dart` | `Order`, `OrderLine`, `OrderEvent`, Arten und Gründe, Name der Bestellung, `OrderSplit` |
| `domain/order_replay.dart` | Rechnet den Stand einer Bestellung allein aus dem Protokoll nach |
| `domain/interim_layout.dart` | Der gedruckte Zettel "Zwischenrechnung" |
| `data/order_repository.dart` | Bestellungen lesen und schreiben: Entwurf, Runde, Storno, Tischwechsel, Zahlung vermerken, wieder öffnen, Sperre, Protokoll |
| `data/kitchen_slip_repository.dart` | Zettel für die Küche und ihr Zustand |
| `features/orders/order_kitchen.dart` | Druckt Zettel für Runde, Storno, Tischwechsel, Kopie und hält das Ergebnis fest |
| `features/orders/restaurant_kassa.dart` | Der Bereich "Kassa" im Restaurant: Übersicht, Bestellung, Getrennt, Zahl-Ansicht, "Sofort kassieren" |
| `features/orders/tables_screen.dart` | Übersicht "Tische" mit Kacheln |
| `features/orders/ordered_lines.dart` | Der Teil "Bestellt" der Spalte, nach Runden |
| `features/orders/cancel_sheet.dart` | Blatt "Stornieren" |
| `features/orders/order_more_sheet.dart` | Blatt "Mehr" einer Bestellung |
| `features/orders/pay_choice_sheet.dart` | "Alles" oder "Getrennt" |
| `features/orders/split_screen.dart` | Zwei Spalten "Am Tisch" und "Diese Rechnung" |
| `features/orders/move_table_sheet.dart` | Freie Tische zum Wechseln |
| `features/orders/kitchen_missing_notice.dart` | Hinweis "Küchenbon fehlt" mit "Drucken" und "Ausblenden" |
| `features/orders/interim_print.dart` | Druckt die Zwischenrechnung und trägt sie ins Protokoll ein |
| `features/bons/order_list.dart`, `features/bons/order_log.dart` | Reiter "Bestellungen" mit Protokoll |
| `features/settings/register_kind_section.dart` | Karten "Art der Kassa" und "Tische" |

Geändert am Tablet: `data/database.dart` (Version 10), `data/{receipt,card_payment,day,settings,outbox}_repository.dart`, `data/providers.dart`, `domain/{cart,receipt,day,kitchen_ticket,receipt_layout,report_layout}.dart`, `core/app_language.dart`, `devices/kitchen_ticket_image.dart`, `ui/kitchen_texts.dart`, `features/kassa/{cart_controller,cart_panel,kassa_screen,sale_service,sale_done,unclear_card_payment}.dart`, `features/shell/shell_screen.dart`, `features/bons/{bons_screen,receipt_list,receipt_detail,void_question}.dart`, `features/close/{close_screen,day_closed_view,income_card,month_view,report_print}.dart`, `features/settings/settings_screen.dart`, `sync/{push_wire,sync_service}.dart`, `l10n/app_*.arb`.

Server: neu `server/migrations/0006_orders.sql`, `server/src/device/push_order_event.ts`; geändert `server/src/device/{push,push_schema}.ts`, `server/src/admin/{receipts,receipt_sql}.ts`. Gemeinsam: neu `shared/fixtures/sync/push_request_v4.json`, `shared/fixtures/sync/order_events.json`. Web: geändert `web/src/api/receipts.ts`, `web/src/pages/{ReceiptsPage,ReceiptDetail}.tsx`.

Doku: neu `docs/testen/stufe-2-pruefliste.md`; geändert die Spec (neuer Abschnitt 10, Nachtrag in 5.10), `PRODUCT.md`.

Beispiel-Speisekarte in den Tests (aus `app/test/support/sales.dart`): Cola 2,90 zu 20 % mit Pfand 0,25 (Kategorie Getränke), Huhn Bowl 11,90 zu 10 % mit Optionen, Teigtaschen 6,50 zu 10 %. In den Tests dieses Plans steht "Tisch 5" für eine Bestellung mit Runde 1 (2 × Cola, 1 × Huhn Bowl XXL Nudeln) und Runde 2 (1 × Teigtaschen), offen 5,80 + 0,50 + 11,90 + 6,50 = 24,70.

---

## Teil 1: Kern ohne Bildschirm

### Task 1: Datenbank 10 am Tablet mit Migration

Spec 5.10 (am Tablet), 5.1 (Vorgaben), 7 (Update).

**Files:**
- Create: `app/tool/make_kassa_v9_fixture.dart`, `app/test/data/fixtures/kassa_v9.sqlite`, `app/test/data/migration_v10_test.dart`, `app/drift_schemas/drift_schema_v10.json`, `app/test/data/generated_migrations/schema_v10.dart`
- Modify: `app/lib/data/database.dart` (+ `.g.dart`), `app/lib/data/settings_repository.dart`, `app/lib/core/app_language.dart`, `app/test/data/generated_migrations/schema.dart`
- Test: `app/test/data/migration_v10_test.dart`, `app/test/data/settings_repository_test.dart`

**Interfaces:**
- Produces:

```dart
// core/app_language.dart (neben KitchenMode und ReceiptMode)
enum RegisterKind { imbiss, restaurant }
// RegisterSettings, neue Felder mit copyWith; withoutPrinter() und withoutKitchenPrinter() reichen sie durch:
final RegisterKind registerKind;      // imbiss
final int tableCount;                 // 12, erlaubt 1 bis 99
final bool orderCancelChefOnly;       // false ("Alle")
```

| Tabelle (Name in der Datei) | Neu (Vorgabe) |
| --- | --- |
| `SettingsRows` | `registerKind` text (`'imbiss'`), `tableCount` int (12), `orderCancelChefOnly` bool (false) |
| `ReceiptRows` | `orderId` text, `orderName` text (beide leer erlaubt) |
| `BusinessDayRows` | `openOrderCount` int, `openOrderCents` int (beide leer erlaubt; beim Abschließen geschrieben) |
| `PendingCardPaymentRows` | `orderId` text (leer erlaubt) |
| `OrderRows` (neu, `orders`) | `id` text Schlüssel, `kind` text (`table`, `counter`), `number` int, `state` text (`open`, `closed`), `openedAt`, `openedById`, `openedByName`, `closedAt` (leer erlaubt), `draftJson` text (leer erlaubt), `lockedByPaymentId` text (leer erlaubt), `interimCurrent` bool (false), `nextSeq` int (1). Eindeutiger Teil-Index `orders_open_table` auf `number` für `kind = 'table' AND state = 'open'` |
| `OrderLineRows` (neu, `order_lines`) | `id` text Schlüssel, `orderId` text, `roundId` text, `round` int, `position` int, `itemId` text, `snapshotJson` text, `unitPriceCents` int, `unitDepositCents` int, `forKitchen` bool, `orderedQuantity` int, `cancelledQuantity` int (0), `paidQuantity` int (0), `createdAt`, `staffId`, `staffName`. Index auf `orderId`. `CHECK (cancelled_quantity >= 0 AND paid_quantity >= 0 AND cancelled_quantity + paid_quantity <= ordered_quantity)` |
| `OrderEventRows` (neu, `order_events`) | `orderId` text, `seq` int, `at`, `businessDayId` text, `staffId`, `staffName`, `kind` text, `detailsJson` text. Schlüssel `{orderId, seq}`. Index auf `businessDayId` |
| `OrderPaymentRows` (neu, `order_payments`) | `receiptId` text, `orderLineId` text, `quantity` int (mit Vorzeichen: der Storno-Bon trägt Minus), `orderId` text. Schlüssel `{receiptId, orderLineId}` |
| `KitchenSlipRows` (neu, `kitchen_slips`) | `id` text Schlüssel, `orderId` text, `kind` text (`round`, `cancel`, `move`), `eventSeq` int, `state` text (`pending`, `printed`, `failed`, `hidden`), `createdAt`, `updatedAt` |

Regeln für Schritt 10 (`_stepTo10`):
- Bestehende Zeilen bekommen die Vorgaben. Kein Bon aus 1.12.0 bekommt eine Bestellung. Entwurf des offenen Bons, offene Kartenzahlungen, Kopplung und Stand des Abgleichs bleiben.
- `order_events` und `order_payments` nehmen kein UPDATE und kein DELETE an (Trigger wie bei den Bons, Meldung "Das Protokoll der Bestellungen ist unveränderlich"). `order_lines` nimmt kein DELETE an und kein UPDATE von `snapshot_json`, `unit_price_cents`, `unit_deposit_cents`, `ordered_quantity`.
- Für die neuen Tabellen gibt es **keine** Trigger für die Liste "noch zu senden"; Task 4 trägt `order_event` selbst ein. Die Trigger für "noch zu senden" sind dieselben wie in 1.12.0.
- `kassa_v9.sqlite` entsteht mit `tool/make_kassa_v9_fixture.dart` aus dem Code von 1.12.0, **bevor** `database.dart` geändert wird (Muster: `tool/make_kassa_v8_fixture.dart`). Inhalt: alles aus `kassa_v8.sqlite`, dazu ein verkaufter und teilweise eingelöster Gutschein, ein Bon mit "Pfand zurück", ein Rechnungsempfänger, eine Belegerteilung, alle Schalter aus 1b an, ein offener Bon als Entwurf, eine unklare Kartenzahlung.

- [ ] **Step 1: `kassa_v9.sqlite` aus dem jetzigen Stand erzeugen** (`cd app && ~/flutter/bin/dart run tool/make_kassa_v9_fixture.dart`), Datei einchecken.

- [ ] **Step 2: Die Tests schreiben, die scheitern**

```dart
// migration_v10_test.dart
test('9 → 10: Bons, Gutscheine, Entwurf und offene Kartenzahlung aus 1.12.0 bleiben', () async {
  final db = KassaDatabase(NativeDatabase(await copyFixture('kassa_v9.sqlite')));
  expect(await userVersion(db), 10);
  expect(await rows(db, 'SELECT COUNT(*) AS c FROM receipts WHERE order_id IS NOT NULL'), [{'c': 0}]);
  expect(await rows(db, 'SELECT register_kind, table_count, order_cancel_chef_only FROM settings'),
      [{'register_kind': 'imbiss', 'table_count': 12, 'order_cancel_chef_only': 0}]);
  expect(await rows(db, 'SELECT deposit_return_access, voucher, invoice, receipt_mode FROM settings'), fixtureSwitches1b);  // wie vorher
  expect(await SettingsRepository(db).readDraft(), isNotNull);
  expect(await CardPaymentRepository(db, clock).pending(), hasLength(1));
  expect(await rows(db, 'SELECT order_id FROM pending_card_payments'), [{'order_id': null}]);
  expect(await rows(db, 'SELECT COUNT(*) AS c FROM orders'), [{'c': 0}]);
  expect(await rows(db, 'SELECT id, amount_cents FROM receipts ORDER BY number'), fixtureReceipts);   // wie vorher
});
test('Protokoll und Zahlungen der Bestellungen nehmen kein UPDATE und kein DELETE', ...);   // je ein INSERT, dann UPDATE und DELETE: beide werfen
test('eine bestellte Zeile behält Schnappschuss, Preis und bestellte Menge; Mengen storniert und bezahlt lassen sich ändern', ...);
test('storniert + bezahlt über bestellt wirft (CHECK)', ...);
test('zwei offene Bestellungen am selben Tisch wirft; eine offene und eine beendete geht; zwei an der Theke mit derselben Nummer geht', ...);
test('die Trigger für "noch zu senden" sind dieselben wie in 1.12.0; neu sind nur Schutz-Trigger der neuen Tabellen', ...);
test('frische Installation und Migration haben dasselbe Schema (drift_schema_v10)', ...);   // Muster aus migration_v9_test.dart
// settings_repository_test.dart
test('Art der Kassa: Vorgabe Imbiss, 12 Tische, alle stornieren; speichern und lesen', ...);   // restaurant, 30, chefOnly
test('tableCount außerhalb 1 bis 99 wird beim Speichern auf die Grenze gesetzt', ...);
```

- [ ] **Step 3: Laufen lassen, sie scheitern**

Run: `cd app && ~/flutter/bin/flutter test test/data/migration_v10_test.dart`
Expected: FAIL (Version ist 9).

- [ ] **Step 4: Umsetzen.** `schemaVersion => 10`, `_stepTo10`, Schema-Dateien erzeugen wie in 1b Task 1. Die vorhandenen Migrationstests erwarten an vielen Stellen die Endversion 9 (`migration_test.dart`, `migration_v6_test.dart`, `migration_v7_test.dart`, `migration_v8_test.dart`, `migration_v9_test.dart`) und vergleichen an drei Stellen alle Trigger: Das sind genannte Änderungen (9 wird 10; die neuen Schutz-Trigger kommen dazu). Nur mit Nikos Ja ändern, sonst rot lassen und in `old-tests.md` listen.

- [ ] **Step 5: Laufen lassen**

Run: `cd app && ~/flutter/bin/flutter test test/data/migration_v10_test.dart test/data/settings_repository_test.dart && ~/flutter/bin/flutter analyze`
Expected: PASS. In `test/data/` sind danach nur die genannten Stellen rot.

- [ ] **Step 6: Commit** `Stufe 2 Task 1: Datenbank 10 am Tablet mit Migration`.

### Task 2: Bestellung, Schnappschuss, Protokoll und "Getrennt" als reines Dart

Spec 5.3 (Preis steht fest), 5.5, 5.6 (Getrennt), 5.10.

**Files:**
- Create: `app/lib/domain/order_line_snapshot.dart`, `app/lib/domain/order.dart`, `app/lib/domain/order_replay.dart`
- Test: `app/test/domain/order_line_snapshot_test.dart`, `app/test/domain/order_test.dart`, `app/test/domain/order_split_test.dart`, `app/test/domain/order_replay_test.dart`

**Interfaces:**
- Consumes: `Item`, `ModifierOption`, `TaxRate` (`domain/catalog.dart`). `order.dart` importiert `cart.dart` (für den Entwurf), `order_line_snapshot.dart` importiert nur `catalog.dart`.
- Produces:

```dart
// order_line_snapshot.dart
class OrderOptionSnapshot {
  final String id, groupName, name; final int surchargeCents; final TaxRate? taxRate; final int? depositCents;
}
class OrderLineSnapshot {
  final String itemId, name; final String? info; final int priceCents; final TaxRate taxRate;
  final int depositCents; final String categoryId; final List<OrderOptionSnapshot> options;
  Item get item;                          // Artikel ohne Katalog: position 0, keine Vorlage
  List<ModifierOption> get modifierOptions;
  Map<String, String> get groupNames;     // Options-Id → Gruppenname
  Map<String, dynamic> toJson();
  static OrderLineSnapshot? fromJson(Object? raw);   // null bei allem Unlesbaren, wirft nie
}

// order.dart
enum OrderKind { table, counter }
enum OrderState { open, closed }
enum CancelReason { wrongEntry, guestDeclined, soldOut, complaint, notPaid }   // im Protokoll: wrong_entry, guest_declined, sold_out, complaint, not_paid
enum OrderEventKind { opened, round, lineCancelled, interimPrinted, moved, paid, paymentVoided, reopened, closed }
// im Protokoll: opened, round, line_cancelled, interim_printed, moved, paid, payment_voided, reopened, closed
String orderNameDe(OrderKind kind, int number);   // "Tisch 5", "Theke 3"
const tableCountMin = 1, tableCountMax = 99, tableCountDefault = 12;

class OrderLine {
  final String id, orderId, roundId; final int round, position; final OrderLineSnapshot snapshot;
  final int unitPriceCents, unitDepositCents;       // mit Aufpreisen und Pfand der Optionen, wie CartLine
  final bool forKitchen; final int orderedQuantity, cancelledQuantity, paidQuantity;
  final DateTime createdAt; final String staffId, staffName;
  int get openQuantity; int get unitTotalCents; int get openCents; int get cancelledCents;
}
class OrderRound { final int number; final DateTime at; final String staffName; final List<OrderLine> lines; }
class Order {
  final String id; final OrderKind kind; final int number; final OrderState state;
  final DateTime openedAt; final String openedById, openedByName; final DateTime? closedAt;
  final List<OrderLine> lines; final Cart draft; final String? lockedByPaymentId; final bool interimCurrent;
  String get nameDe; List<OrderRound> get rounds; List<OrderLine> get openLines;
  int get openCents; bool get hasOpen; bool get hasRounds; bool get isLocked;
}
class OrderEvent {
  final String orderId; final int seq; final DateTime at; final String businessDayId, staffId, staffName;
  final OrderEventKind kind; final Map<String, dynamic> details;
}

/// Welche Stück gerade auf "Diese Rechnung" liegen. Unveränderlich.
class OrderSplit {
  OrderSplit(List<OrderLine> openLines);
  OrderSplit take(String lineId);       // ein Stück nach rechts; nichts mehr am Tisch: unverändert
  OrderSplit giveBack(String lineId);   // ein Stück zurück
  OrderSplit takeAll();
  int billQuantity(String lineId); int tableQuantity(String lineId);
  int get tableCents; int get billCents; bool get isEmpty;
  Map<String, int> get units;           // nur Zeilen mit Stück > 0
}

// order_replay.dart
class ReplayedLine { final String lineId; final int ordered, cancelled, paid; }
class ReplayedOrder { final OrderKind kind; final int number; final OrderState state; final List<ReplayedLine> lines; final int interimCount; }
ReplayedOrder replayOrder(List<OrderEvent> events);   // wirft FormatException bei Lücken in seq oder unbekannter Zeile
```

Einzelheiten je Eintrag im Protokoll (`details`), die `replayOrder` liest und Task 4 und 5 schreiben:

| `kind` | `details` |
| --- | --- |
| `opened` | `{kind, number, name}` |
| `round` | `{round, roundId, lines: [{lineId, itemId, name, quantity, unitPriceCents, unitDepositCents, taxPercent, options: [name…], forKitchen}]}` |
| `line_cancelled` | `{lineId, name, quantity, reason, cents}` |
| `interim_printed` | `{totalCents}` |
| `moved` | `{fromKind, fromNumber, toKind, toNumber, fromName, toName}` |
| `paid` | `{receiptId, receiptNumber, totalCents, units: [{lineId, quantity}]}` |
| `payment_voided` | `{receiptId, voidReceiptId, units: [{lineId, quantity}]}` |
| `reopened` | `{kind, number, name}` |
| `closed` | `{}` |

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// order_line_snapshot_test.dart
test('toJson und fromJson geben denselben Schnappschuss, mit Optionen, eigenem Satz und Pfand einer Option', ...);
test('fromJson: fehlendes Feld, falscher Typ, unbekannter Satz → null, wirft nie', ...);
test('item und modifierOptions tragen Preis, Satz, Pfand und Kategorie des Schnappschusses', ...);
// order_test.dart
test('orderNameDe', () { expect(orderNameDe(OrderKind.table, 5), 'Tisch 5'); expect(orderNameDe(OrderKind.counter, 3), 'Theke 3'); });
test('Tisch 5: offen 24,70; nach Storno 1 Cola 21,55; nach Zahlung der Bowl 9,65', ...);   // openCents rechnet Preis + Pfand je offenem Stück
test('rounds: nach Runde und Stelle geordnet; openLines ohne Zeilen mit offen 0', ...);
// order_split_test.dart
test('take legt ein Stück nach rechts, bis am Tisch 0 ist; giveBack legt zurück, nie unter 0', ...);
test('takeAll: alles rechts, tableCents 0, billCents 24,70', ...);
test('3 Bier auf drei Rechnungen: jede Rechnung 1 Stück', ...);
test('units enthält nur Zeilen mit Stück über 0', ...);
// order_replay_test.dart
test('Runde, Storno, Zahlung, Storno des Bons, zweite Zahlung, Ende: der Stand stimmt Zeile für Zeile', ...);
test('Tischwechsel und Wieder-Öffnen ändern Art und Nummer', ...);
test('Lücke in seq oder Storno einer unbekannten Zeile wirft FormatException', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/order_test.dart test/domain/order_split_test.dart test/domain/order_replay_test.dart test/domain/order_line_snapshot_test.dart`. Expected: FAIL (Dateien fehlen).
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen, alles grün**, dazu `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 2 Task 2: Bestellung, Schnappschuss, Protokoll und Getrennt als reines Dart`.

### Task 3: Eingefrorene Zeilen im offenen Bon

Spec 5.6 ("Zeilen aus einer Bestellung sind im Bon eingefroren").

**Files:**
- Modify: `app/lib/domain/cart.dart`
- Test: `app/test/domain/cart_order_test.dart` (neu); `app/test/domain/cart_test.dart` und alle vorhandenen Tests zum Entwurf bleiben grün und unverändert

**Interfaces:**
- Consumes: `OrderLineSnapshot`, `OrderLine` (Task 2).
- Produces:

```dart
class CartOrderRef { const CartOrderRef({required this.orderId, required this.name}); final String orderId; final String name; }   // name deutsch, "Tisch 5"
// CartLine: neues Feld
final OrderLineSnapshot? frozen;     // nicht null: die Zeile kommt aus einer Bestellung; lineId ist die Kennung der Bestellzeile
// CartLine: neu
OrderLineSnapshot snapshot(Map<String, String> groupNames);   // aus item und options, für Task 4
// Cart: neues Feld und neue Fabrik
final CartOrderRef? order;
static Cart forOrder(CartOrderRef order, List<({OrderLine line, int quantity})> units);   // wirft ArgumentError bei leerer Liste, Menge unter 1 oder über offen
```

Regeln:
- Ein `Cart` mit `order` hat nur eingefrorene Zeilen. `add`, `addOpenAmount`, `setDepositReturn`, `addVoucherSale`, `setQuantity` und `remove` werfen darauf `StateError`. `setLineDiscount`, `setReceiptDiscount`, `applyVoucher`, `removeVoucher`, `withVoucherBalance` gehen wie heute.
- `pricing`, `totalCents`, `goodsCents`, `depositCents` rechnen aus `item` und `options` der Zeile wie heute; bei einer eingefrorenen Zeile kommen beide aus dem Schnappschuss.
- `toJson`: `order` als `{'id', 'name'}`, jede eingefrorene Zeile mit `'frozen': snapshot.toJson()`. Ein `Cart` ohne `order` schreibt genau dasselbe JSON wie in 1.12.0.
- `fromJson`: Mit lesbarem `order` entsteht jede Zeile aus `frozen`, ohne den Katalog; eine Zeile ohne lesbares `frozen` fällt weg. Ohne `order` fallen Zeilen mit `frozen` weg. Das Lesen wirft nie.
- `rebind(catalog)` lässt einen `Cart` mit `order` unverändert.
- Ein freier Betrag auf einer Bestellung ist eingefroren wie jede Zeile; `isOpenAmount` gilt weiter (Kennung `open-amount-…`).

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
test('forOrder: 1 von 2 Cola und die Bowl: Summe 3,15 + 11,90, Zeilen tragen die Kennung der Bestellzeile', ...);
test('forOrder mit Menge über offen oder leerer Liste wirft ArgumentError', ...);
test('Preis in der Speisekarte geändert, Artikel gelöscht, Option gelöscht: rebind und fromJson(toJson) geben denselben Bon', ...);
test('add, setQuantity, remove, addOpenAmount, setDepositReturn, addVoucherSale werfen StateError', ...);
test('Rabatt auf Zeile und Bon und ein gewählter Gutschein rechnen wie beim Bon von heute', ...);   // dieselben Zahlen wie derselbe Bon ohne Bestellung
test('toJson eines Bons ohne Bestellung ist gleich dem JSON aus 1.12.0', ...);   // festes Beispiel aus cart_test.dart
test('fromJson: frozen ohne order fällt weg; order mit einer unlesbaren Zeile behält die anderen; wirft nie', ...);
test('CartLine.snapshot trägt Gruppennamen, eigenen Satz und Pfand der Optionen', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/cart_order_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** `~/flutter/bin/flutter test test/domain/ && ~/flutter/bin/flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `Stufe 2 Task 3: Eingefrorene Zeilen im offenen Bon`.

### Task 4: Bestellungen speichern: Entwurf, Runde, Storno, Tischwechsel, Protokoll

Spec 5.2 (Theke-Nummern), 5.3, 5.5, 5.7, 5.8, 5.9 (Kassentag), 5.10.

**Files:**
- Create: `app/lib/data/order_repository.dart`, `app/lib/data/kitchen_slip_repository.dart`, `app/test/support/orders.dart`
- Modify: `app/lib/data/providers.dart`
- Test: `app/test/data/order_repository_test.dart`, `app/test/data/kitchen_slip_repository_test.dart`

**Interfaces:**
- Consumes: Task 1 bis 3, `DayRepository.openOrCreateDay()`, `Staff`, `Clock`.
- Produces:

```dart
class TableTakenException implements Exception { final int number; }
class OrderLockedException implements Exception {}
class OrderClosedException implements Exception {}
class QuantityNotOpenException implements Exception {}
class NothingToOrderException implements Exception {}

class OrderSummary {   // eine Kachel
  final String id; final OrderKind kind; final int number; final DateTime openedAt; final String openedByName;
  final int openCents; final bool hasDraft, kitchenMissing, interimCurrent, locked;
}
enum KitchenSlipKind { round, cancel, move }
enum KitchenSlipState { pending, printed, failed, hidden }
class KitchenSlip { final String id, orderId; final KitchenSlipKind kind; final int eventSeq; final KitchenSlipState state; final DateTime createdAt; }

class OrderRepository {
  OrderRepository(this._db, this._clock, this._days);
  Stream<List<OrderSummary>> watchOpen();                 // Tische nach Nummer, dann Theke nach Nummer
  Stream<Order?> watch(String orderId);
  Future<Order?> find(String orderId);
  Future<int> openCount();
  Future<({int count, int cents})> openTotals();
  Future<int> highestOpenTable();                         // 0 ohne
  Future<int> nextCounterNumber();
  Future<void> saveDraft({required String orderId, required OrderKind kind, required int number, required Cart draft, required Staff staff});
  Future<({Order order, int round, KitchenSlip? slip})> placeRound({
    required String orderId, required OrderKind kind, required int number, required String roundId,
    required Cart lines, required Staff staff, required bool kitchenOn, required Set<String> kitchenSkipCategories});
  Future<({Order order, KitchenSlip? slip})> cancel(String orderId, {required String lineId, required int quantity, required CancelReason reason, required Staff staff, required bool kitchenOn});
  Future<({Order order, KitchenSlip? slip})> cancelAllOpen(String orderId, {required CancelReason reason, required Staff staff, required bool kitchenOn});
  Future<({Order order, KitchenSlip? slip})> moveToTable(String orderId, int tableNumber, {required Staff staff, required bool kitchenOn});
  Future<Order> recordInterim(String orderId, {required Staff staff});
  Future<List<OrderEvent>> events(String orderId);
  Future<List<Order>> forBons();                          // alle offenen, dazu die mit einem Eintrag am offenen Kassentag; neueste zuerst
  Future<({int units, int cents})> cancelledOn(String businessDayId);
  Future<({int units, int cents})> cancelledBetween(DateTime from, DateTime to);   // Kassentage, die in [from, to) geöffnet wurden
}
class KitchenSlipRepository {
  KitchenSlipRepository(this._db, this._clock);
  Stream<List<KitchenSlip>> watchMissing(String orderId);   // pending und failed, ältester zuerst
  Future<KitchenSlip?> find(String id);
  Future<void> setState(String id, KitchenSlipState state);
}
// providers.dart
final orderRepositoryProvider, kitchenSlipRepositoryProvider, openOrdersProvider (StreamProvider<List<OrderSummary>>), orderProvider (StreamProvider.family<Order?, String>)
// test/support/orders.dart (keine Erwartungen)
Future<Order> tisch5(OrderRepository orders, {Staff? staff});   // Runde 1 (2 × Cola, Bowl), Runde 2 (Teigtaschen), Küche an
```

Regeln:
- `saveDraft`: Gibt es die Bestellung nicht und der Entwurf ist nicht leer, entsteht sie (ohne Eintrag im Protokoll). Ist der Tisch von einer anderen offenen Bestellung besetzt: `TableTakenException`. Gibt es sie, wird nur der Entwurf geschrieben. Ist der Entwurf leer und es gibt keine Zeile: Die Bestellung wird gelöscht (es war nie etwas bestellt). Ein Entwurf ist kein Bon und folgt der Speisekarte wie der offene Bon von heute.
- `placeRound`: in einer Transaktion. Gibt es schon Zeilen mit `roundId`: nichts schreiben, den Stand zurückgeben (zweiter Tipp). `lines` leer: `NothingToOrderException`. Sonst: Kassentag öffnen oder holen; Bestellung anlegen, wenn sie fehlt; beim ersten Mal Eintrag `opened`; je Zeile von `lines` eine `order_lines`-Zeile mit Schnappschuss (Gruppennamen aus dem Katalog der Datenbank), `forKitchen` = `kitchenOn` und Kategorie nicht in `kitchenSkipCategories` und keine reservierte Kennung (`isReservedItemId`); Eintrag `round`; ist eine Zeile `forKitchen`: ein `kitchen_slips`-Eintrag `round` im Zustand `pending`; Entwurf leeren; `interimCurrent = false`. "Pfand zurück" und Gutschein-Zeilen in `lines`: `ArgumentError`.
- `cancel`: Menge 1 bis offen, sonst `QuantityNotOpenException`. Erhöht `cancelledQuantity`, schreibt `line_cancelled`, legt bei `forKitchen` einen Zettel `cancel` an. Ist danach nichts offen und der Entwurf leer: Eintrag `closed`, Bestellung zu Ende. `cancelAllOpen` storniert jede offene Zeile (ein Eintrag je Zeile, ein gemeinsamer Zettel) und beendet die Bestellung.
- `moveToTable`: nur auf einen freien Tisch (`TableTakenException`), auch von der Theke. Eintrag `moved`. Zettel `move`, wenn `kitchenOn` und die Bestellung eine Zeile mit `forKitchen` hat.
- `recordInterim`: Eintrag `interim_printed` mit der offenen Summe, `interimCurrent = true`. Jede spätere Runde, jedes Storno, jede Zahlung und jedes Storno eines Bons setzt es auf falsch.
- Jede Änderung außer `saveDraft` wirft bei einer gesperrten Bestellung `OrderLockedException` und bei einer beendeten `OrderClosedException`.
- Jeder Eintrag im Protokoll: `seq` aus `orders.nextSeq` (dann um 1 erhöht), Kassentag aus `openOrCreateDay()`, und im selben Schritt eine Zeile in der Liste "noch zu senden" mit `kind = 'order_event'` und `ref = '<orderId>/<seq>'`.
- `nextCounterNumber`: 1 + die höchste Nummer aller Bestellungen an der Theke, die seit Beginn des Kassentags geöffnet wurden (Beginn: `openedAt` des offenen Tages, sonst `closedAt` des letzten beendeten Tages, sonst der Anfang der Zeit). Trägt eine noch offene Bestellung an der Theke diese Nummer, weiter zählen, bis eine frei ist.
- `OrderSummary.kitchenMissing`: Es gibt einen Zettel der Bestellung im Zustand `pending` oder `failed`. (Ob gerade einer druckt, weiß Task 7.)

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
test('saveDraft legt an, schreibt, und löscht eine Bestellung ohne Zeilen bei leerem Entwurf; kein Eintrag im Protokoll', ...);
test('saveDraft auf einen besetzten Tisch wirft TableTakenException', ...);
test('placeRound: Zeilen mit Schnappschuss, Einträge opened und round, Kassentag geöffnet, Entwurf leer, Zettel pending', ...);
test('placeRound zweimal mit derselben roundId: eine Runde, ein Zettel', ...);
test('placeRound nur mit Cola bei Getränke ohne Küche: Runde gespeichert, kein Zettel; Küche aus: kein Zettel', ...);
test('Preis der Cola nach der Runde geändert: die Zeile behält 2,90 und 0,25', ...);
test('cancel 1 von 2 Cola mit soldOut: offen 21,55, Eintrag mit Grund und 3,15, Zettel cancel', ...);
test('cancel über die offene Menge wirft; cancel einer Zeile ohne Küche legt keinen Zettel an', ...);
test('cancelAllOpen mit notPaid: jede Zeile ein Eintrag, Bestellung zu Ende, Tisch frei', ...);
test('moveToTable: Tisch 5 wird Tisch 8, Eintrag moved, Zettel move; auf einen besetzten Tisch wirft', ...);
test('recordInterim setzt interimCurrent, die nächste Runde nimmt es weg', ...);
test('gesperrt: placeRound, cancel, moveToTable und recordInterim werfen OrderLockedException', ...);
test('Theke: 1, 2, 3 am selben Kassentag; nach dem Abschluss wieder 1; offene Theke 1 von gestern: die nächste ist 2', ...);
test('watchOpen: Tische vor Theke, mit Summe, hasDraft, kitchenMissing, interimCurrent', ...);
test('jeder Eintrag steht einmal in der Liste "noch zu senden" (order_event, orderId/seq)', ...);
test('zufällige Folgen aus Runde, Storno, Tischwechsel: replayOrder(events) ergibt den Stand der Datenbank', ...);   // 200 Folgen, fester Zufall
test('cancelledOn und openTotals rechnen Stück und Summe', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/data/order_repository_test.dart test/data/kitchen_slip_repository_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen, alles grün**, dazu `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 2 Task 4: Bestellungen speichern mit Runde, Storno, Tischwechsel und Protokoll`.

### Task 5: Der Bon aus einer Bestellung und das Storno, das wieder öffnet

Spec 5.6 (Zahlen, Storno eines Bons), 5.10 (Regeln), 7 (Geld, Absturz).

**Files:**
- Modify: `app/lib/domain/receipt.dart`, `app/lib/data/receipt_repository.dart`, `app/lib/data/order_repository.dart`
- Test: `app/test/data/order_payment_test.dart`, `app/test/data/order_money_property_test.dart`

**Interfaces:**
- Consumes: `Cart.order`, `CartLine.frozen` (Task 3), `OrderRepository` (Task 4).
- Produces:

```dart
// Receipt: neue Felder
final String? orderId; final String? orderName;
// OrderRepository, nur innerhalb der Transaktion des Bons aufgerufen:
Future<void> applyPayment({required Receipt receipt, required Cart cart, required Staff staff});
Future<({Order order, bool reopened})?> revertPayment({required Receipt original, required Receipt voidReceipt, required Staff staff});
class OrderPaymentConflictException implements Exception {}   // Stück nicht mehr offen, Bestellung zu Ende oder von einer anderen Zahlung gesperrt
// ReceiptRepository: der Konstruktor bleibt, wie er ist; die Bestellungen holt er sich wie _vouchers.
```

Regeln:
- `_writeSale` mit `cart.order != null`: Der Bon bekommt `orderId` und `orderName`. Die Gruppennamen der Optionen kommen aus `frozen`, nicht aus dem Katalog. Danach `applyPayment` in derselben Transaktion: je Zeile `paidQuantity` erhöhen (mehr als offen: `OrderPaymentConflictException`, nichts ist geschrieben), eine `order_payments`-Zeile, Eintrag `paid`; ist nichts mehr offen und der Entwurf leer: Eintrag `closed`, Bestellung zu Ende, Sperre weg.
- Alle vier Wege (`finalizeCashSale`, `finalizeVoucherSale`, `finalizePayout`, `finalizeCardSale`) lassen bei `cart.order != null` den Entwurf des Sofort-Bons stehen (`_clearDraft()` läuft nicht).
- Ein zweiter Aufruf mit derselben `saleId` gibt den gespeicherten Bon zurück und vermerkt nichts noch einmal.
- `voidReceipt` eines Bons mit `orderId`: Der Storno-Bon trägt dieselbe `orderId` und denselben `orderName`. In derselben Transaktion `revertPayment`: `order_payments`-Zeilen mit Minus für den Storno-Bon, `paidQuantity` senken, Eintrag `payment_voided`. War die Bestellung zu Ende: Eintrag `reopened`, Zustand offen; an ihrem Tisch, wenn der frei ist, sonst als Theke mit ihrer alten Nummer, und ist die an eine andere offene Bestellung vergeben, mit `nextCounterNumber()`.
- Ein Storno-Bon eines Bons ohne Bestellung bleibt wie in 1.12.0.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// order_payment_test.dart
test('Alles bar: ein Bon über 24,70 mit orderName "Tisch 5", alle Stück bezahlt, Bestellung zu Ende, Einträge paid und closed', ...);
test('Getrennt: Bon 1 (1 Cola, Bowl), Bon 2 (1 Cola, Teigtaschen): nach Bon 1 offen 9,65, nach Bon 2 zu Ende', ...);
test('der Entwurf des Sofort-Bons bleibt nach dem Zahlen einer Bestellung liegen (bar, Karte, Gutschein, Summe 0)', ...);
test('zweimal finalizeCashSale mit derselben saleId: ein Bon, einmal bezahlt', ...);
test('zwei Bons über dasselbe letzte Stück: der zweite wirft OrderPaymentConflictException, kein Bon, keine Nummer verbraucht', ...);
test('Preis geändert und Artikel gelöscht vor dem Zahlen: der Bon trägt Namen, Preis, Optionen und Gruppennamen der Bestellung', ...);
test('Rabatt 10 % auf den Bon und ein Gutschein: Bon wie in 1b, Stück bezahlt', ...);
test('Storno von Bon 1 bei offener Bestellung: seine Stück sind wieder offen, Eintrag payment_voided, Storno-Bon trägt "Tisch 5"', ...);
test('Storno nach dem Ende, Tisch frei: wieder offen an Tisch 5, Eintrag reopened', ...);
test('Storno nach dem Ende, Tisch 5 neu besetzt: wieder offen als Theke, die neue Bestellung an Tisch 5 unberührt', ...);
test('Storno eines Bons einer Theke, deren Nummer inzwischen vergeben ist: nächste freie Nummer', ...);
test('Fehler mitten im Schreiben (Signatur wirft): kein Bon, kein Vermerk, kein Eintrag', ...);
// order_money_property_test.dart (fester Zufall, 300 Bestellungen)
test('zufällig: Runden, Stornos, getrennte Zahlungen (bar, Karte, Gutschein, mit Rabatt), Stornos von Bons in beliebiger Reihenfolge', () {
  // nach jedem Schritt, für jede Zeile: ordered == paid + cancelled + open, open >= 0
  // paid je Zeile == Summe der order_payments == Summe der Stück auf gültigen Bons
  // Summe (Stück × Preis+Pfand) der gültigen Bons vor Rabatt + offen + storniert == bestellt
  // replayOrder(events) == Stand der Datenbank
});
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/data/order_payment_test.dart test/data/order_money_property_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die zwei Dateien, dazu `test/data/receipt_repository_test.dart` und `test/data/` (nur die in Task 1 genannten Stellen dürfen rot sein), `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 2 Task 5: Bon aus einer Bestellung, Storno öffnet wieder`.

### Task 6: Kartenzahlung einer Bestellung: Sperre, unklar, Neustart

Spec 5.6 (Kartenzahlung unterwegs oder unklar), 7 (Absturz).

**Files:**
- Modify: `app/lib/data/card_payment_repository.dart`, `app/lib/data/receipt_repository.dart`, `app/lib/data/order_repository.dart`, `app/lib/features/kassa/sale_service.dart`
- Test: `app/test/data/order_card_payment_test.dart`, `app/test/features/order_sale_service_test.dart`

**Interfaces:**
- Consumes: Task 5.
- Produces:

```dart
// PendingCardPayment: neues Feld
final String? orderId;
// CardPaymentRepository.begin: neuer benannter Parameter
String? orderId,   // setzt orders.lockedByPaymentId in derselben Transaktion; ist die Bestellung schon gesperrt oder zu Ende: OrderLockedException / OrderClosedException, nichts geschrieben
// OrderRepository
Future<void> unlockByPayment(String paymentId);
```

Regeln:
- `SaleService.payByCard` gibt `cart.order?.orderId` an `begin`. `CardPaymentRepository.discard` gibt die Sperre frei. `finalizeCardSale` gibt sie frei (auch wenn die Bestellung offen bleibt).
- `SaleService._withKitchen`: Ein Bon mit `orderId` (Verkauf und Storno) druckt nichts in der Küche.
- `SaleService._clearRegister` und `discardUnclear`: Ein `Cart` mit `order` wird nie auf den Sofort-Bon gelegt und leert ihn nie. Nach "Nicht bezahlt" ist die Bestellung frei wie vorher.
- `cartOfPending` und `cartToRestore` lesen einen `Cart` mit `order` ohne den Katalog (das leistet Task 3).
- Eine bestätigte unklare Zahlung schreibt den Bon auch dann, wenn an der Bestellung inzwischen etwas anders wäre: Solange die Sperre steht, kann nichts anders sein. Steht die Sperre nicht mehr (Fehler im Bestand), endet der Aufruf mit dem Fehler von heute für einen Bon, der sich nicht zusammenstellen lässt.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// order_card_payment_test.dart
test('begin mit orderId sperrt; placeRound, cancel, moveToTable, eine zweite Zahlung werfen', ...);
test('discard gibt frei; finalizeCardSale schreibt den Bon, vermerkt die Stück, gibt frei', ...);
test('Neustart (neue Datenbank-Verbindung) mit offener Zahlung: Bestellung weiter gesperrt, pending() trägt orderId', ...);
test('begin auf eine gesperrte Bestellung wirft und schreibt nichts', ...);
// order_sale_service_test.dart
test('payByCard für Tisch 5, Terminal bestätigt: Bon mit Karte, Küche druckt nichts, Sofort-Bon unberührt', ...);
test('Terminal wirft nach dem Aufruf: unklar, Sofort-Bon unberührt, Bestellung gesperrt', ...);
test('confirmUnclear: Bon entsteht, Stück bezahlt; Speisekarte inzwischen geändert: der Bon trägt die Bestellung', ...);
test('discardUnclear: Bestellung frei, nichts liegt auf dem Sofort-Bon', ...);
test('voidReceipt eines Bons aus einer Bestellung: kein Küchen-Zettel STORNO; eines Bons ohne Bestellung: wie in 1.12.0', ...);
test('completeCash für eine Bestellung: Lade und Bon wie heute, kein Küchenbon', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/data/order_card_payment_test.dart test/features/order_sale_service_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die zwei Dateien, dazu `test/features/sale_service_test.dart`, `test/features/unclear_card_test.dart`, `test/features/card_test.dart`, `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `Stufe 2 Task 6: Kartenzahlung einer Bestellung mit Sperre`.

### Task 7: Küche: Zettel für Runde, Storno, Tischwechsel und Kopie

Spec 5.4, 5.5, 5.8, 7 (Küche).

**Files:**
- Create: `app/lib/features/orders/order_kitchen.dart`
- Modify: `app/lib/domain/kitchen_ticket.dart`, `app/lib/devices/kitchen_ticket_image.dart`, `app/lib/ui/kitchen_texts.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/domain/order_kitchen_ticket_test.dart`, `app/test/features/order_kitchen_test.dart`, `app/test/golden/order_kitchen_ticket_golden_test.dart` (neue Bilder)

**Interfaces:**
- Consumes: `OrderRepository`, `KitchenSlipRepository` (Task 4), `KitchenService` (Warteschlange und Drucker von heute).
- Produces:

```dart
// kitchen_ticket.dart
enum KitchenTicketKind { order, voided, copy, sample, moved }     // moved ist neu
// KitchenTicket: number wird int? (null bei einem Zettel einer Bestellung); neu:
final String? orderName;   // "Tisch 5" in der Küchensprache
final String? note;        // bei moved: "Tisch 5 ist jetzt Tisch 8" in der Küchensprache
// KitchenTexts: neu
final String Function(int number) table; final String Function(int number) counter;
final String Function(String from, String to) movedTo;
KitchenTicket? buildRoundTicket(Order order, int round, {required AppLanguage language, required KitchenTexts texts, required MenuDictionary dictionary, required DateTime time, required String staffName, bool copy = false});
KitchenTicket? buildCancelTicket(Order order, List<({OrderLine line, int quantity})> cancelled, {…dieselben…});
KitchenTicket buildMoveTicket({required String fromName, required String toName, …});

// order_kitchen.dart
class OrderKitchen {
  Future<PrintOutcome?> printSlip(String slipId);                 // baut den Zettel aus der Datenbank, druckt, schreibt printed oder failed
  Future<PrintOutcome?> reprintRound(String orderId, int round);  // "KOPIE", ändert keinen Zustand
  Future<void> hide(String slipId);
  bool isPrinting(String slipId);
}
final orderKitchenProvider; final printingSlipsProvider (Notifier<Set<String>>);
```

Regeln:
- Auf einem Zettel stehen nur Zeilen mit `forKitchen` (so, wie es bei "Bestellen" galt). Namen und Optionen aus dem Schnappschuss, übersetzt über das Wörterbuch wie heute.
- Oben steht groß der Name der Bestellung statt der Bon-Nummer, darunter Uhrzeit und wer boniert hat. Der Zettel eines Bons (Sofort kassieren, Imbiss) sieht aus wie in 1.12.0: vorhandene Bilder und Tests zum Küchenbon ändern sich nicht.
- `printSlip` druckt einen Zettel im Zustand `printed` oder `hidden` nicht. Läuft schon ein Druck dieses Zettels, startet kein zweiter. Wirft nie.
- Ist die Küche inzwischen ausgeschaltet oder kein Drucker da: Ergebnis `failed` mit dem Grund von heute.
- Nach einem Neustart druckt nichts von selbst: `pending` ohne laufenden Druck zeigt sich als "Küchenbon fehlt" (Task 9 und 10).

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// order_kitchen_ticket_test.dart
test('Runde 2 von Tisch 5: nur Teigtaschen, orderName "Tisch 5", number null, kein Banner', ...);
test('Runde nur mit Getränken ohne Küche: null', ...);
test('Küchensprache zh: orderName "桌 5", Zeilen aus dem Wörterbuch', ...);
test('Storno 1 Cola: Banner STORNO, Menge 1; Kopie: Banner KOPIE', ...);
test('Tischwechsel: kind moved, note "Tisch 5 ist jetzt Tisch 8"', ...);
test('Kategorie nach dem Bestellen auf "ohne Küche" gestellt: der Storno-Zettel kommt trotzdem (forKitchen der Zeile)', ...);
// order_kitchen_test.dart
test('printSlip: druckt einmal, Zustand printed', ...);
test('Drucker nicht erreichbar: Zustand failed; noch einmal printSlip: druckt, printed', ...);
test('zwei Aufrufe zugleich: ein Druck', ...);
test('pending nach "Neustart": nichts druckt von selbst; hide setzt hidden; ein verborgener Zettel druckt nicht', ...);
test('reprintRound druckt KOPIE und ändert keinen Zustand', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/order_kitchen_ticket_test.dart test/features/order_kitchen_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.** Neue Bilder: `--update-goldens` nur für `test/golden/order_kitchen_ticket_golden_test.dart`.
- [ ] **Step 4: Laufen lassen:** die drei Dateien, dazu `test/features/kitchen_service_test.dart`, `test/domain/kitchen_ticket_test.dart` und die vorhandenen Goldens des Küchenbons, `flutter analyze`. Expected: PASS, kein vorhandenes Bild geändert.
- [ ] **Step 5: Commit** `Stufe 2 Task 7: Küchen-Zettel für Runde, Storno, Tischwechsel und Kopie`.

---

## Teil 2: Einstellungen

### Task 8: Art der Kassa, Tische, wer storniert; und der Test "Imbiss ist wie 1.12.0"

Spec 5.1, 7 (Imbiss bleibt gleich).

**Files:**
- Create: `app/lib/features/settings/register_kind_section.dart`, `app/test/features/register_kind_settings_test.dart`, `app/test/features/stufe_2_off_test.dart`
- Modify: `app/lib/features/settings/settings_screen.dart`, `app/lib/l10n/app_*.arb`
- Test: die zwei neuen Dateien; neue Bilder `einstellungen_art_*` in `app/test/golden/`

**Interfaces:**
- Consumes: `RegisterSettings.registerKind`, `tableCount`, `orderCancelChefOnly` (Task 1), `OrderRepository.openCount()`, `highestOpenTable()` (Task 4).
- Produces: `RegisterKindSection({required RegisterSettings settings, required ValueChanged<RegisterSettings> onChange})`, ganz oben in den Einstellungen, vor "Sprache". Schlüssel der Widgets: `register-kind-section`, `register-kind-imbiss`, `register-kind-restaurant`, `register-kind-blocked` (Hinweis), `tables-section`, `table-count-minus`, `table-count-plus`, `table-count-value`, `order-cancel-all`, `order-cancel-chef`.

Regeln:
- Karte "Art der Kassa": zwei große Wahl-Tasten. **Imbiss** mit "Bonieren und sofort kassieren", **Restaurant** mit "Tische und offene Bestellungen". Nur der Chef kann umstellen; für andere ist die Karte zu sehen, aber gesperrt (wie die anderen Karten der Einstellungen heute).
- Zurück auf Imbiss mit offenen Bestellungen geht nicht: Die Wahl bleibt, darunter steht der Hinweis "3 Bestellungen sind offen. Zuerst bezahlen oder stornieren." (Einzahl: "1 Bestellung ist offen. …").
- Bei Restaurant erscheint darunter die Karte "Tische": "Anzahl Tische" mit Minus, Zahl, Plus (1 bis 99; Minus ist gesperrt bei 1 und beim höchsten besetzten Tisch) und "Bestelltes stornieren" mit "Alle" und "Nur Chef".
- Im Imbiss gibt es die Karte "Tische" nicht.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// register_kind_settings_test.dart
testWidgets('Vorgabe Imbiss; Tipp auf Restaurant speichert und zeigt die Karte "Tische" mit 12', ...);
testWidgets('Plus und Minus: 12 → 13 → 12; bei 1 und bei 99 ist die Taste gesperrt', ...);
testWidgets('Tisch 9 ist besetzt: Minus geht bis 9, dann gesperrt', ...);
testWidgets('zurück auf Imbiss mit 3 offenen Bestellungen: bleibt Restaurant, Hinweis mit "3 Bestellungen sind offen"', ...);
testWidgets('ohne offene Bestellung zurück auf Imbiss: gespeichert, Karte "Tische" weg', ...);
testWidgets('Mitarbeiter (nicht Chef): die Tasten sind gesperrt', ...);
testWidgets('"Nur Chef" speichert orderCancelChefOnly', ...);
testWidgets('alle fünf Sprachen: kein Überlauf bei 1024 x 600 und großer Schrift', ...);
// stufe_2_off_test.dart (Muster: stufe_1b_off_test.dart). Nennt schon jetzt alle Schlüssel, die spätere Aufgaben bringen:
const _newKeys = ['tables-screen', 'table-tile-1', 'instant-sale', 'new-counter-order', 'order-header', 'back-to-tables',
  'ordered-lines', 'place-order', 'pay-order', 'order-more-button', 'kitchen-missing', 'pay-choice', 'split-screen',
  'next-bill', 'receipt-order-name', 'bons-tab-orders', 'close-open-orders', 'close-cancelled-before'];
testWidgets('Imbiss: Kassa, Bezahlen bar und Karte, Verkauf fertig, Bons, Bon-Detail, Abschluss: kein neuer Schlüssel', ...);
testWidgets('Imbiss mit allen Schaltern aus 1a und 1b an: kein neuer Schlüssel', ...);
test('Imbiss: gedruckter Bon, Küchenbon, Tagesabschluss und Monatsabrechnung sind Byte für Byte wie die Vorlagen aus 1.12.0', ...);   // vergleicht mit den vorhandenen Goldens und Textvorlagen, legt keine neuen an
```

- [ ] **Step 2: Laufen lassen.** `register_kind_settings_test.dart` scheitert; `stufe_2_off_test.dart` ist grün und bleibt es.
- [ ] **Step 3: Umsetzen.** Neue Bilder nur für `einstellungen_art_*`. Die vorhandenen Bilder der Einstellungen zeigen jetzt oben die neue Karte: Das ist eine genannte Änderung. Nur mit Nikos Ja neu erzeugen, sonst rot lassen und in `old-tests.md` listen (welche Dateien, je ein Satz, was sich im Bild ändert).
- [ ] **Step 4: Laufen lassen:** die zwei Dateien, `test/features/settings_test.dart`, `test/features/payment_settings_test.dart`, `test/l10n_review_test.dart`, `flutter analyze`. Scheitert ein vorhandener Test der Einstellungen, weil er eine Karte erst sichtbar scrollen müsste: nicht ändern, in `old-tests.md` listen.
- [ ] **Step 5: Commit** `Stufe 2 Task 8: Art der Kassa und Tische in den Einstellungen`.

---

## Teil 3: Bildschirme im Restaurant

Für alle Aufgaben dieses Teils gilt: vor dem Bauen die Skills `impeccable`, `emil-design-eng` und `minimalist-ui` lesen und anwenden, dazu Nikos Regel-Listen in `PRODUCT.md` (Fitts, Hick, große Tippflächen, Zahlen in Tabellenziffern, optimistische Anzeige, Rückgängig-Hinweis, sichere Ränder, unterbrechbare Bewegung, System-Zurück). Jeder neue Bildschirm bekommt Bilder in `test/golden/` (hell und dunkel, 1280 x 800 und 1024 x 600, Deutsch und Arabisch) und einen Test in allen fünf Sprachen ohne Überlauf bei großer Schrift.

### Task 9: Ziel des offenen Bons, Übersicht "Tische", "Sofort kassieren"

Spec 5.2, 5.3 (zurück zur Übersicht), 5.6 (Entwurf von "Sofort kassieren" bleibt).

**Files:**
- Create: `app/lib/features/orders/restaurant_kassa.dart`, `app/lib/features/orders/tables_screen.dart`
- Modify: `app/lib/features/kassa/cart_controller.dart`, `app/lib/features/kassa/kassa_screen.dart`, `app/lib/features/shell/shell_screen.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/features/cart_target_test.dart`, `app/test/features/tables_screen_test.dart`, `app/test/golden/tables_golden_test.dart`

**Interfaces:**
- Consumes: `openOrdersProvider`, `OrderRepository.saveDraft`, `nextCounterNumber` (Task 4), `KitchenSlip` (für "Küchenbon fehlt"), `printingSlipsProvider` (Task 7).
- Produces:

```dart
// cart_controller.dart
sealed class CartTarget { const CartTarget(); }
class InstantTarget extends CartTarget { const InstantTarget(); }
class OrderDraftTarget extends CartTarget { final String orderId; final OrderKind kind; final int number; }
class OrderPaymentTarget extends CartTarget { final String orderId; }
final cartTargetProvider;   // Notifier<CartTarget>, Vorgabe InstantTarget
// CartController, neu:
void editOrder({required String orderId, required OrderKind kind, required int number, required Cart draft});
void payOrder(Cart orderCart);          // orderCart.order darf nicht null sein
Future<void> backToInstant();           // liest den Sofort-Bon neu aus der Datenbank, wie beim Start

// kassa_screen.dart
sealed class KassaMode { const KassaMode(); }
class InstantMode extends KassaMode { const InstantMode({this.onTables}); final VoidCallback? onTables; }   // Imbiss: onTables null
class OrderMode extends KassaMode { /* Task 10 */ }
class OrderPayMode extends KassaMode { /* Task 13 */ }
const KassaScreen({super.key, this.mode = const InstantMode()});

// restaurant_kassa.dart
class RestaurantKassa extends ConsumerStatefulWidget { const RestaurantKassa({super.key}); }
// tables_screen.dart
class TablesScreen extends ConsumerWidget { const TablesScreen({super.key, required this.onInstant, required this.onOpenTable, required this.onOpenOrder, required this.onNewCounter}); }
```

Regeln:
- Ziel `InstantTarget`: alles wie in 1.12.0 (der Entwurf liegt in den Einstellungen).
- Ziel `OrderDraftTarget`: Jede Änderung schreibt über `saveDraft` an die Bestellung, nie in den Sofort-Bon. Der Bon folgt der Speisekarte wie heute. "Pfand zurück" und "Gutschein verkaufen" sind in diesem Ziel nicht erreichbar; der Controller nimmt sie nicht an.
- Ziel `OrderPaymentTarget`: nichts wird gespeichert; `add`, `setQuantity`, `remove`, `clear` und Verwandte ändern nichts (kein Wurf bis zum Bildschirm). `clear()` in diesem Ziel leert nur den Zustand im Speicher.
- Der Sofort-Bon in der Datenbank wird in keinem anderen Ziel angefasst. Nach `backToInstant()` steht er wieder da, mit den Preisen von jetzt.
- `shell_screen.dart`: Bereich "Kassa" zeigt `RestaurantKassa` bei Art Restaurant, sonst `KassaScreen()` wie heute. Wechselt jemand in den Einstellungen die Art, steht die Kassa danach auf der Übersicht beziehungsweise auf dem Sofort-Bon.
- `TablesScreen` (Schlüssel `tables-screen`): oben "Sofort kassieren" (`instant-sale`) und "Neue Bestellung Theke" (`new-counter-order`), beide mindestens 56 dp hoch. Darunter ein Raster mit einer Kachel je Tisch (`table-tile-<n>`), dann je offener Bestellung an der Theke (`counter-tile-<n>`). Freie Kachel: nur der Name. Besetzte Kachel: Name, offene Summe (Tabellenziffern), Uhrzeit "seit 18:42", Name der Person; dazu höchstens die Zeichen mit Text "Nicht bestellt", "Küchenbon fehlt", "Zwischenrechnung". "Küchenbon fehlt" steht nicht, solange genau dieser Zettel gerade druckt. Eine gesperrte Bestellung (Kartenzahlung) zeigt "Kartenzahlung offen" und öffnet nicht.
- "Sofort kassieren" öffnet `KassaScreen(mode: InstantMode(onTables: …))`; im Kopf der Bon-Spalte steht dann die Taste "Tische" (`back-to-tables`). Nach "Verkauf fertig" und "Nächster Kunde" bleibt die Kassa im Sofort-Bon, bis jemand "Tische" tippt.
- Ein Tipp auf einen freien Tisch oder auf "Neue Bestellung Theke" öffnet die Bestellung (Task 10 baut ihren Bildschirm; in dieser Aufgabe reicht der Aufruf von `onOpenTable(n)` und `onNewCounter()`).
- Liegt im Sofort-Bon etwas, zeigt die Taste "Sofort kassieren" die Zahl der Zeilen als kleines Zeichen, damit niemand einen halben Bon vergisst.
- System-Zurück in der Übersicht tut, was es heute im Bereich "Kassa" tut.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// cart_target_test.dart
test('editOrder: add schreibt den Entwurf der Bestellung, der Sofort-Bon in der Datenbank bleibt', ...);
test('backToInstant: der Sofort-Bon von vorher steht wieder da; Preis inzwischen geändert: neuer Preis', ...);
test('payOrder: add, remove, setQuantity und clear schreiben nichts; Rabatt und Gutschein gehen', ...);
test('OrderDraftTarget nimmt keine Gutschein-Zeile und kein Pfand zurück an', ...);
test('Imbiss (nie ein anderes Ziel): der Entwurf wird geschrieben und gelesen wie in 1.12.0', ...);
// tables_screen_test.dart
testWidgets('Restaurant mit 12 Tischen: 12 Kacheln, zwei Tasten oben; Imbiss: KassaScreen wie heute, kein tables-screen', ...);
testWidgets('Tisch 5 besetzt: 24,70, "seit 18:42", "Anna"; frei: nur der Name', ...);
testWidgets('Zeichen: Entwurf → "Nicht bestellt"; Zettel failed → "Küchenbon fehlt"; nach recordInterim → "Zwischenrechnung"', ...);
testWidgets('Theke 1 und Theke 2 stehen nach den Tischen', ...);
testWidgets('Sofort kassieren: Kassa von heute mit Taste "Tische"; Bon bar bezahlen geht wie heute; "Tische" führt zurück', ...);
testWidgets('halber Sofort-Bon: zurück zur Übersicht, wieder hinein: die Zeilen stehen da; die Taste zeigt "2"', ...);
testWidgets('gesperrte Bestellung: Kachel zeigt "Kartenzahlung offen", Tipp öffnet nichts', ...);
testWidgets('Neustart (Widget neu aufbauen): die Übersicht steht da wie vorher', ...);
testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf; jede Kachel mindestens 48 dp', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/cart_target_test.dart test/features/tables_screen_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.** Neue Bilder nur in `tables_golden_test.dart`.
- [ ] **Step 4: Laufen lassen:** die drei Dateien, `test/features/kassa_test.dart`, `test/features/stufe_2_off_test.dart`, `test/features/back_gesture_test.dart`, `test/l10n_review_test.dart`, `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `Stufe 2 Task 9: Übersicht Tische und Sofort kassieren`.

### Task 10: Die Bestellung am Bildschirm: "Bestellt", "Neu", "Bestellen"

Spec 5.3, 5.4 (Hinweis, Kopie), 5.9 (erstes "Bestellen" öffnet den Kassentag).

**Files:**
- Create: `app/lib/features/orders/ordered_lines.dart`, `app/lib/features/orders/kitchen_missing_notice.dart`
- Modify: `app/lib/features/kassa/kassa_screen.dart`, `app/lib/features/kassa/cart_panel.dart`, `app/lib/features/orders/restaurant_kassa.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/features/order_screen_test.dart`, `app/test/golden/order_screen_golden_test.dart`

**Interfaces:**
- Consumes: `CartController.editOrder` (Task 9), `OrderRepository.placeRound` (Task 4), `OrderKitchen` (Task 7), `orderProvider`.
- Produces:

```dart
class OrderMode extends KassaMode {
  const OrderMode({required this.orderId, required this.kind, required this.number, required this.onTables, required this.onPay});
  final String orderId; final OrderKind kind; final int number;
  final VoidCallback onTables; final void Function(Order order) onPay;
}
class OrderedLines extends StatelessWidget { const OrderedLines({super.key, required this.order, this.onTapLine, this.onTapRound}); }
class KitchenMissingNotice extends ConsumerWidget { const KitchenMissingNotice({super.key, required this.orderId}); }
```

Schlüssel: `order-header` (Name der Bestellung), `back-to-tables`, `ordered-lines`, `ordered-round-<n>`, `ordered-line-<lineId>`, `new-lines` (die Zeilen von "Neu", sonst der Bon von heute), `place-order`, `pay-order`, `order-more-button`, `kitchen-missing`, `kitchen-missing-print`, `kitchen-missing-hide`, `round-reprint`.

Regeln:
- Die linke Seite (Kategorien, Artikel, Optionen) ist die von heute und boniert in "Neu".
- Rechte Spalte von oben: Kopf mit "Tisch 5" und "Tische"; Hinweis "Küchenbon fehlt" (wenn es einen gibt); "Bestellt" nach Runden mit Uhrzeit ("Runde 1, 18:42"), stornierte Stück durchgestrichen mit Grund, bezahlte Stück mit "bezahlt"; "Neu" mit den Zeilen des Entwurfs wie am Bon heute (Menge, Optionen, wegwischen, Rückgängig-Hinweis); darunter die offene Summe der Bestellung (bestellt und offen, plus "Neu").
- Unten: Liegt etwas in "Neu": große Taste "Bestellen" (`place-order`). Sonst, wenn etwas offen ist: große Taste "Zahlen" (`pay-order`, ruft `onPay`). Daneben immer "Mehr" (`order-more-button`; das Blatt baut Task 14, bis dahin ohne Wirkung und nicht sichtbar).
- "Bestellen": vergibt eine `roundId` je Versuch (bleibt bei einem neuen Versuch nach einem Fehler dieselbe), ruft `placeRound` mit den Küchen-Einstellungen von jetzt, stößt `OrderKitchen.printSlip` an, ohne auf den Drucker zu warten, und geht sofort zurück zur Übersicht. Scheitert das Speichern: Die Bestellung bleibt offen am Bildschirm, mit dem Fehlertext von heute für "nicht gespeichert".
- "Tische" mit Zeilen in "Neu": nichts geht verloren, die Kachel zeigt "Nicht bestellt".
- Eine leere Bestellung (nichts bestellt, "Neu" leer) verlässt man mit "Tische", der Tisch bleibt frei.
- Freier Betrag: wie heute über die Taste am Bon, wenn der Schalter es erlaubt. Rabatt, "Pfand zurück", "Gutschein" und die Bezahl-Tasten gibt es in der Bestellung nicht.
- Hinweis "Küchenbon fehlt": Text "Ein Küchenbon für Tisch 5 ist nicht gedruckt. Bitte in der Küche nachsehen.", Tasten "Drucken" und "Ausblenden". Bei mehreren zeigt er den ältesten und zählt die übrigen.
- Ein Tipp auf die Uhrzeit einer Runde zeigt "Küchenbon noch einmal" (`round-reprint`), nur wenn die Runde etwas für die Küche hatte und die Küche an ist.
- Abmelden und Anmelden lässt die Bestellung stehen; die nächste Runde trägt die Person von dann.
- Ist die Bestellung gesperrt oder zu Ende, während sie offen am Bildschirm ist (unklare Kartenzahlung bestätigt): zurück zur Übersicht.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('freier Tisch 5: 2 × Cola und Bowl bonieren, "Bestellen": zurück zur Übersicht, Kachel 18,20, Küche druckt einen Zettel nur mit der Bowl', ...);
testWidgets('nachbonieren: Tisch 5 öffnen, Teigtaschen, "Bestellen": zweite Runde, der Zettel trägt nur Teigtaschen', ...);
testWidgets('"Bestellt" zeigt Runde 1 und 2 mit Uhrzeit; ohne "Neu" steht "Zahlen" statt "Bestellen"', ...);
testWidgets('zwei schnelle Tipps auf "Bestellen": eine Runde, ein Zettel', ...);
testWidgets('"Tische" mit Zeilen in "Neu": Kachel "Nicht bestellt"; wieder öffnen: die Zeilen stehen da; die Küche hat nichts', ...);
testWidgets('leere Bestellung verlassen: der Tisch bleibt frei, keine Zeile in orders', ...);
testWidgets('Küchendrucker aus: Runde gespeichert, Kachel "Küchenbon fehlt", in der Bestellung der Hinweis; "Drucken" druckt, Hinweis weg', ...);
testWidgets('"Ausblenden" nimmt den Hinweis weg, ohne zu drucken', ...);
testWidgets('Neustart mit Zettel pending: Hinweis steht da, nichts druckt von selbst', ...);
testWidgets('"Küchenbon noch einmal" druckt KOPIE', ...);
testWidgets('erstes "Bestellen" des Tages öffnet den Kassentag', ...);
testWidgets('keine Taste für Rabatt, Pfand zurück, Gutschein, Bar, Karte in der Bestellung', ...);
testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/order_screen_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die zwei Dateien, `test/features/kassa_test.dart`, `test/features/stufe_2_off_test.dart`, `test/no_text_field_test.dart`, `test/l10n_review_test.dart`, `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `Stufe 2 Task 10: Bestellung am Bildschirm mit Bestellen`.

### Task 11: Bestelltes stornieren

Spec 5.5.

**Files:**
- Create: `app/lib/features/orders/cancel_sheet.dart`
- Modify: `app/lib/features/kassa/kassa_screen.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/features/order_cancel_test.dart`, Bilder in `app/test/golden/order_cancel_golden_test.dart`

**Interfaces:**
- Consumes: `OrderRepository.cancel`, `cancelAllOpen` (Task 4), `OrderKitchen.printSlip` (Task 7), `RegisterSettings.orderCancelChefOnly`, `sessionProvider`.
- Produces: `CancelSheet({required Order order, required OrderLine line, required VoidCallback onDone, required VoidCallback onBack})` als Blatt in der rechten Spalte (wie die Blätter "Rabatt" und "Pfand zurück" heute). Schlüssel: `cancel-sheet`, `cancel-minus`, `cancel-plus`, `cancel-quantity`, `cancel-reason-wrongEntry`, `cancel-reason-guestDeclined`, `cancel-reason-soldOut`, `cancel-reason-complaint`, `cancel-confirm`, `cancel-all-open`, `cancel-reason-notPaid`, `cancel-chef-only`.

Regeln:
- Ein Tipp auf eine Zeile in "Bestellt" mit offener Menge öffnet das Blatt. Menge 1 bis offen (Vorgabe 1). Kein Grund gewählt: "Stornieren" ist gesperrt.
- Gründe als große Tasten: "Falsch boniert", "Gast will es nicht mehr", "Ist aus", "Reklamation".
- Bei "Nur Chef" und einer anderen Person: statt des Blatts der Hinweis "Nur der Chef storniert Bestelltes." mit "Zurück".
- "Stornieren" speichert, stößt den Zettel STORNO an (ohne zu warten) und geht zurück in die Bestellung. Ist die Bestellung damit zu Ende: zurück zur Übersicht.
- "Alles Offene stornieren" (unten im Blatt, klein, mit Rückfrage "Alle 4 offenen Stück stornieren? Das lässt sich nicht zurücknehmen."): Der Grund "Nicht bezahlt" ist dort vorgewählt, die vier anderen gehen auch.
- Ein Storno lässt sich nicht zurücknehmen: kein Rückgängig-Hinweis.
- Eine Zeile ohne offene Menge (ganz bezahlt oder storniert) öffnet nichts.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('1 von 2 Cola mit "Ist aus": Zeile zeigt 1 offen und 1 durchgestrichen mit "Ist aus", Summe 21,55', ...);
testWidgets('ohne Grund ist "Stornieren" gesperrt; Plus geht nur bis zur offenen Menge', ...);
testWidgets('Zeile für die Küche: Zettel STORNO mit "Tisch 5"; Cola (ohne Küche): kein Zettel', ...);
testWidgets('"Nur Chef": Mitarbeiter sieht den Hinweis, Chef das Blatt', ...);
testWidgets('"Alles Offene stornieren" mit Rückfrage und "Nicht bezahlt": Bestellung zu Ende, zurück zur Übersicht, Tisch frei', ...);
testWidgets('letztes offenes Stück storniert: zurück zur Übersicht', ...);
testWidgets('bezahlte Zeile: Tipp öffnet nichts', ...);
testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/order_cancel_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die zwei Dateien, `test/features/order_screen_test.dart`, `test/features/stufe_2_off_test.dart`, `test/l10n_review_test.dart`, `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 2 Task 11: Bestelltes stornieren mit Grund`.

### Task 12: "Zahlen": Alles oder Getrennt

Spec 5.6 (erster Teil).

**Files:**
- Create: `app/lib/features/orders/pay_choice_sheet.dart`, `app/lib/features/orders/split_screen.dart`
- Modify: `app/lib/features/orders/restaurant_kassa.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/features/order_split_screen_test.dart`, Bilder in `app/test/golden/order_split_golden_test.dart`

**Interfaces:**
- Consumes: `OrderSplit` (Task 2), `Cart.forOrder` (Task 3), `Order`.
- Produces: `PayChoiceSheet({required Order order, required VoidCallback onAll, required VoidCallback onSplit, required VoidCallback onBack})`, `SplitScreen({required Order order, required void Function(Cart orderCart) onContinue, required VoidCallback onBack})`. `RestaurantKassa` führt von "Zahlen" zur Wahl, von dort zur Zahl-Ansicht (Task 13 baut sie; in dieser Aufgabe reicht, dass `RestaurantKassa` den fertigen `Cart` hält und `OrderPayMode` öffnet). Schlüssel: `pay-choice`, `pay-all`, `pay-split`, `split-screen`, `split-table-<lineId>`, `split-bill-<lineId>`, `split-take-all`, `split-table-total`, `split-bill-total`, `split-continue`, `split-back`.

Regeln:
- Hat die Bestellung genau ein offenes Stück, entfällt die Wahl: gleich "Alles".
- "Alles": `Cart.forOrder` mit allen offenen Stück.
- "Getrennt": zwei Spalten über die ganze Breite. Links "Am Tisch", rechts "Diese Rechnung". Jede Zeile zeigt Menge, Name, Optionen, Betrag der Stück in dieser Spalte. Ein Tipp links legt ein Stück nach rechts, ein Tipp rechts eines zurück; die Zeile bewegt sich sichtbar (kurz, unterbrechbar). "Alles" legt den Rest nach rechts. Unter jeder Spalte die Summe (Preis plus Pfand, vor Rabatt). "Weiter" ist gesperrt, solange rechts nichts liegt.
- "Zurück" verwirft die Auswahl. An der Bestellung ändert sich in dieser Aufgabe nie etwas.
- Zeilen bleiben in der Reihenfolge der Bestellung; gleiche Artikel aus zwei Runden bleiben zwei Zeilen.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('"Zahlen" bei Tisch 5: Wahl mit "Alles" und "Getrennt"; ein einziges offenes Stück: gleich zur Zahl-Ansicht', ...);
testWidgets('"Alles": der Bon trägt alle offenen Stück, 24,70', ...);
testWidgets('Getrennt: Tipp auf Cola links: rechts 1 Cola 3,15, links 1 Cola; Summen 21,55 und 3,15', ...);
testWidgets('Tipp rechts legt zurück; "Alles" legt alles nach rechts', ...);
testWidgets('"Weiter" gesperrt bei leerer Rechnung; mit Auswahl: onContinue bekommt einen Cart mit genau diesen Stück', ...);
testWidgets('"Zurück": Bestellung unverändert, nichts im Protokoll', ...);
testWidgets('schon bezahlte und stornierte Stück stehen nicht zur Wahl', ...);
testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf, jede Zeile mindestens 48 dp', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/order_split_screen_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die zwei Dateien, `test/features/stufe_2_off_test.dart`, `test/l10n_review_test.dart`, `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 2 Task 12: Zahlen mit Alles oder Getrennt`.

### Task 13: Zahl-Ansicht und "Verkauf fertig" mit "Nächste Rechnung"

Spec 5.6 (Zahl-Ansicht, nach "Verkauf fertig", Kartenzahlung).

**Files:**
- Modify: `app/lib/features/kassa/kassa_screen.dart`, `app/lib/features/kassa/cart_panel.dart`, `app/lib/features/kassa/sale_done.dart`, `app/lib/features/kassa/unclear_card_payment.dart`, `app/lib/features/orders/restaurant_kassa.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/features/order_pay_test.dart`, Bilder in `app/test/golden/order_pay_golden_test.dart`

**Interfaces:**
- Consumes: `CartController.payOrder`, `backToInstant` (Task 9), alles aus Task 5 und 6, die Bezahl-Wege von heute in `KassaScreen`.
- Produces:

```dart
class OrderPayMode extends KassaMode {
  const OrderPayMode({required this.orderId, required this.name, required this.onBack, required this.onNext});
  final String orderId; final String name;      // name in der Sprache der Kassa
  final VoidCallback onBack;                     // "Zurück": Auswahl verworfen
  final void Function({required bool orderOpen}) onNext;   // nach "Verkauf fertig"
}
// SaleDone: neuer Parameter
final String? nextLabel;   // null: "Nächster Kunde" wie heute
```

Schlüssel: `order-pay-header` (Name), `order-pay-back`, `next-bill` (die Taste nach "Verkauf fertig", wenn noch etwas offen ist), `order-done` (wenn alles bezahlt ist).

Regeln:
- Die Zahl-Ansicht ist `KassaScreen` im Modus `OrderPayMode`: links statt des Artikelrasters eine ruhige Fläche mit Name der Bestellung und "Zurück" (kein Bonieren), rechts die Bon-Spalte von heute mit den eingefrorenen Zeilen. Zeilen lassen sich nicht in der Menge ändern und nicht wegwischen; "Bon leeren" gibt es nicht.
- Alles Übrige nach denselben Schaltern wie heute: Rabatt auf Zeile und Bon, "Gutschein einlösen", Bar, Karte, "Teil bar", Trinkgeld, "Abschließen" bei Summe 0, danach QR-Code und "Rechnung an Firma". "Pfand zurück", "Gutschein verkaufen" und freier Betrag gibt es hier nicht.
- "Zurück": `backToInstant()`, dann zur Bestellung. Rabatt und gewählte Gutscheine sind weg.
- Nach dem Bezahlen "Verkauf fertig" wie heute. Die Taste heißt "Nächste Rechnung" (`next-bill`), wenn an der Bestellung noch etwas offen ist, und führt zu "Getrennt"; sonst "Fertig" (`order-done`) und führt zur Übersicht. In beiden Fällen läuft vorher `backToInstant()`.
- Scheitert das Abschließen mit `OrderPaymentConflictException` (die Stück sind nicht mehr offen): Hinweis "Diese Bestellung hat sich geändert. Bitte neu wählen.", zurück zur Bestellung, kein Bon.
- Kartenzahlung unklar: Die Zahl-Ansicht schließt, die Übersicht zeigt die Kachel gesperrt, das Blatt zur unklaren Zahlung liegt über der Kassa wie heute und nennt zusätzlich den Namen der Bestellung. "Bezahlt": Bon, Stück bezahlt. "Nicht bezahlt": Bestellung frei.
- Der Sofort-Bon ist vor, während und nach dem Zahlen einer Bestellung derselbe.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
testWidgets('Alles bar: Zahl-Ansicht zeigt "Tisch 5" und 24,70; Bar 30: Rückgeld 5,30, "Fertig", Übersicht, Tisch frei', ...);
testWidgets('Getrennt: Rechnung 1 bar, Taste "Nächste Rechnung" führt zu "Getrennt" mit dem Rest; Rechnung 2 Karte mit Trinkgeld: "Fertig"', ...);
testWidgets('Zeilen der Zahl-Ansicht: kein Plus und Minus, kein Wegwischen, kein "Bon leeren", links kein Artikelraster', ...);
testWidgets('Rabatt 10 % auf den Bon und Gutschein einlösen gehen; "Zurück": beides weg, Bestellung unverändert', ...);
testWidgets('halber Sofort-Bon vorher: nach dem Zahlen von Tisch 5 liegt er noch unter "Sofort kassieren"', ...);
testWidgets('Karte unklar: Übersicht mit gesperrter Kachel, Blatt nennt "Tisch 5"; "Bezahlt": Bon, Tisch frei; "Nicht bezahlt": Kachel wieder offen mit 24,70', ...);
testWidgets('zwei schnelle Tipps auf "Passend": ein Bon', ...);
testWidgets('Stück inzwischen storniert (Datenbank direkt): Hinweis "hat sich geändert", kein Bon', ...);
testWidgets('Summe 0 nach Rabatt 100 %: "Abschließen" schreibt den Bon, Stück bezahlt', ...);
testWidgets('digitaler Beleg und "Rechnung an Firma" stehen nach dem Bezahlen wie heute da', ...);
testWidgets('Küche druckt beim Zahlen nichts', ...);
testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/features/order_pay_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die zwei Dateien, dazu `test/features/cash_test.dart`, `card_test.dart`, `split_payment_test.dart`, `tip_test.dart`, `discount_test.dart`, `voucher_redeem_test.dart`, `unclear_card_test.dart`, `digital_receipt_test.dart`, `invoice_test.dart`, `stufe_2_off_test.dart`, `flutter analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `Stufe 2 Task 13: Zahl-Ansicht und Nächste Rechnung`.

### Task 14: "Mehr": Zwischenrechnung und Tisch wechseln

Spec 5.7, 5.8.

**Files:**
- Create: `app/lib/domain/interim_layout.dart`, `app/lib/features/orders/order_more_sheet.dart`, `app/lib/features/orders/move_table_sheet.dart`, `app/lib/features/orders/interim_print.dart`
- Modify: `app/lib/features/kassa/kassa_screen.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/domain/interim_layout_test.dart`, `app/test/features/order_more_test.dart`, Bilder in `app/test/golden/order_more_golden_test.dart`

**Interfaces:**
- Consumes: `OrderRepository.recordInterim`, `moveToTable` (Task 4), `OrderKitchen.printSlip` (Task 7), der Bondrucker von heute (`devices/printer.dart`), `PrintBuilder`.
- Produces:

```dart
List<PrintOp> layoutInterimBill(Order order, {required BusinessInfo business, required int columns, required DateTime printedAt});
class InterimPrint { Future<PrintOutcome> print(String orderId, {required Staff staff}); }   // druckt, und trägt nur nach gelungenem Druck ins Protokoll ein
final interimPrintProvider;
class OrderMoreSheet extends ConsumerWidget; class MoveTableSheet extends ConsumerWidget;
```

Schlüssel: `order-more-sheet`, `order-more-interim`, `order-more-move`, `order-more-back`, `move-table-sheet`, `move-table-<n>`, `interim-print-state`.

Regeln:
- Zwischenrechnung, immer deutsch: Name des Betriebs, groß "Zwischenrechnung. Keine Rechnung.", Name der Bestellung, Datum und Uhrzeit, alle offenen Zeilen mit Menge, Optionen, Betrag, Pfand, Summe, noch einmal groß "Zwischenrechnung. Keine Rechnung." Keine Bon-Nummer, kein QR-Code, keine Signatur, keine Steuer-Tabelle, keine Kassen-ID.
- "Zwischenrechnung" gibt es nur mit Bondrucker und nur, wenn etwas offen ist und "Neu" leer ist. Scheitert der Druck: Fehlertext von heute, kein Eintrag im Protokoll, kein Zeichen auf der Kachel.
- "Tisch wechseln": Blatt mit den freien Tischen als Kacheln (1 bis `tableCount`). Tipp verschiebt, stößt den Zettel für die Küche an und geht zurück in die Bestellung; der Kopf zeigt den neuen Namen. Kein freier Tisch: Text "Kein Tisch ist frei."
- "Tisch wechseln" geht nur, wenn "Neu" leer ist (sonst gesperrt mit dem Satz "Zuerst bestellen.").

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// interim_layout_test.dart
test('Tisch 5: Kopf, zweimal "Zwischenrechnung. Keine Rechnung.", vier offene Stück, Summe 24,70; kein QR, keine Bon-Nummer, kein "Kassen-ID"', ...);
test('stornierte und bezahlte Stück stehen nicht darauf', ...);
test('42 und 32 Spalten: keine Zeile zu lang', ...);
// order_more_test.dart
testWidgets('"Mehr" zeigt Zwischenrechnung und Tisch wechseln; ohne Bondrucker fehlt Zwischenrechnung', ...);
testWidgets('Zwischenrechnung druckt am Bondrucker, Eintrag interim_printed mit 24,70, Kachel "Zwischenrechnung"; nachbonieren nimmt das Zeichen weg', ...);
testWidgets('Druck scheitert: kein Eintrag, kein Zeichen', ...);
testWidgets('Tisch wechseln: nur freie Tische; Tipp auf 8: Kopf "Tisch 8", Kachel 5 frei, Küche druckt "Tisch 5 ist jetzt Tisch 8"', ...);
testWidgets('Theke 1 an Tisch 3: geht', ...);
testWidgets('mit Zeilen in "Neu" ist Tisch wechseln gesperrt', ...);
testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/interim_layout_test.dart test/features/order_more_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die drei Dateien, `test/features/order_screen_test.dart`, `test/features/more_sheet_test.dart`, `test/features/stufe_2_off_test.dart`, `test/l10n_review_test.dart`, `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 2 Task 14: Zwischenrechnung und Tisch wechseln`.

---

## Teil 4: Abschluss, Berichte, Bons

### Task 15: Tagesabschluss und Monatsabrechnung zeigen offene Bestellungen und Storniertes

Spec 5.9.

**Files:**
- Modify: `app/lib/domain/day.dart`, `app/lib/data/day_repository.dart`, `app/lib/domain/report_layout.dart`, `app/lib/features/close/{close_screen,day_closed_view,income_card,month_view,report_print}.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/data/day_orders_test.dart`, `app/test/domain/report_layout_orders_test.dart`, `app/test/features/close_orders_test.dart`

**Interfaces:**
- Consumes: `OrderRepository.openTotals`, `cancelledOn`, `cancelledBetween` (Task 4), `BusinessDayRows.openOrderCount/openOrderCents` (Task 1).
- Produces:

```dart
// DaySummary: neue Felder, Vorgabe 0
final int openOrderCount; final int openOrderCents;        // offener Tag: Stand von jetzt; beendeter Tag: beim Abschließen festgehalten
final int cancelledBeforeUnits; final int cancelledBeforeCents;   // aus dem Protokoll des Kassentags
// layoutPeriodReport: neuer benannter Parameter
({int units, int cents})? cancelledBefore,
```

Schlüssel: `close-open-orders`, `close-open-orders-hint`, `close-cancelled-before`, `month-cancelled-before`.

Regeln:
- `DayRepository.close` schreibt Zahl und Summe der offenen Bestellungen in den Tag, in derselben Transaktion wie der Abschluss. Abschließen bleibt erlaubt.
- Bildschirm und Ausdruck des Abschlusses zeigen "Offene Bestellungen" (Anzahl, Summe) und "Vor der Rechnung storniert" (Stück, Summe), jede Zeile nur, wenn sie nicht 0 ist. Vor dem Abschließen steht der Satz "3 Bestellungen bleiben offen und stehen morgen wieder da." (Einzahl: "1 Bestellung bleibt offen und steht morgen wieder da.").
- Offene Bestellungen zählen in keiner Summe des Tages (Umsatz, Bar, Karte, Steuer, Soll in der Lade bleiben wie in 1.12.0).
- Monatsabrechnung (Bildschirm und Ausdruck): die Zeile "Vor der Rechnung storniert" für den Zeitraum, nur wenn nicht 0. Sie wird beim Anzeigen und Drucken aus dem Protokoll gerechnet. Die gespeicherte Abrechnung und was davon zum Server geht, bleiben wie in 1.12.0.
- Ein Tag, an dem es keine Bestellungen gab (jeder Tag im Imbiss), sieht am Bildschirm und im Ausdruck aus wie in 1.12.0.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// day_orders_test.dart
test('offener Tag mit Tisch 5 offen und 1 Cola storniert: openOrderCount 1, openOrderCents 21,55, cancelledBefore 1 Stück 3,15', ...);
test('close hält Zahl und Summe fest; danach bezahlt: der beendete Tag zeigt weiter 1 und 21,55', ...);
test('Umsatz, Bar, Karte, Steuer und Soll in der Lade sind mit und ohne offene Bestellung gleich', ...);
test('Storno nach dem Abschluss zählt zum neuen Tag', ...);
test('Tag ohne Bestellungen: alle vier Zahlen 0', ...);
// report_layout_orders_test.dart
test('Abschluss mit offenen Bestellungen und Storniertem: zwei neue Zeilen; ohne: der Ausdruck ist Zeile für Zeile der aus 1.12.0', ...);
test('Monatsabrechnung mit cancelledBefore: eine Zeile; mit null oder 0: wie 1.12.0', ...);
// close_orders_test.dart
testWidgets('Abschluss zeigt "Offene Bestellungen 1 · 21,55" und den Satz; Abschließen geht; morgen steht Tisch 5 in der Übersicht', ...);
testWidgets('Monat zeigt "Vor der Rechnung storniert"', ...);
testWidgets('Imbiss: kein neuer Schlüssel im Abschluss und im Monat', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/data/day_orders_test.dart test/domain/report_layout_orders_test.dart test/features/close_orders_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die drei Dateien, `test/features/close_test.dart`, `close_print_test.dart`, `close_month_test.dart`, `report_print_test.dart`, `test/data/day_repository_test.dart`, `stufe_2_off_test.dart`, vorhandene Goldens des Abschlusses, `flutter analyze`. Expected: PASS, kein vorhandenes Bild geändert.
- [ ] **Step 5: Commit** `Stufe 2 Task 15: Abschluss und Monat mit offenen Bestellungen und Storniertem`.

### Task 16: Bons: Name der Bestellung, Rückfrage beim Storno, Reiter "Bestellungen"

Spec 5.6 (am Bon, Storno eines Bons), 5.9 (Bons).

**Files:**
- Create: `app/lib/features/bons/order_list.dart`, `app/lib/features/bons/order_log.dart`
- Modify: `app/lib/domain/receipt_layout.dart`, `app/lib/features/bons/{bons_screen,receipt_list,receipt_detail,void_question}.dart`, `app/lib/l10n/app_*.arb`
- Test: `app/test/domain/receipt_layout_order_test.dart`, `app/test/features/bons_orders_test.dart`, Bilder in `app/test/golden/bons_orders_golden_test.dart`

**Interfaces:**
- Consumes: `Receipt.orderName` (Task 5), `OrderRepository.forBons`, `events` (Task 4), `SaleService.voidReceipt` (Task 6).
- Produces: `OrderList` (Liste) und `OrderLog({required String orderId})` (Protokoll einer Bestellung, nur lesen). Schlüssel: `receipt-order-name` (Liste und Detail), `bons-tab-receipts`, `bons-tab-orders`, `order-list`, `order-row-<orderId>`, `order-log`, `order-log-entry-<seq>`, `void-reopens-hint`.

Regeln:
- Gedruckter Bon (auch Storno-Bon und "Rechnung an Firma"): direkt unter der Zeile mit der Bon-Nummer eine Zeile mit dem Namen der Bestellung, zum Beispiel "Tisch 5". Ein Bon ohne Bestellung druckt Byte für Byte wie in 1.12.0. Die Seite des digitalen Belegs am Server bekommt den Namen in Task 17.
- "Bons": Liste und Detail zeigen den Namen der Bestellung (in der Sprache der Kassa: "Tisch 5" → "Table 5").
- Rückfrage vor dem Storno eines Bons aus einer Bestellung, zusätzlich zum Text von heute: "Die Zeilen stehen danach wieder offen an Tisch 5." Ist die Bestellung zu Ende und der Tisch besetzt: "…wieder offen als Bestellung an der Theke." Die Küche bekommt nichts.
- Reiter: Im Restaurant hat "Bons" oben zwei Reiter, "Bons" und "Bestellungen". Im Imbiss gibt es keine Reiter (Bildschirm wie 1.12.0), außer es gibt noch Bestellungen des offenen Tages (nach dem Umstellen): dann auch dort.
- "Bestellungen": je Bestellung eine Zeile mit Name, Zustand ("offen", "bezahlt", "storniert"), offener Summe und Uhrzeit. Ein Tipp zeigt das Protokoll in der Reihenfolge der Einträge, je Eintrag Uhrzeit, Person und ein Satz: "Geöffnet", "Runde 2: 1 × Teigtaschen", "Storniert: 1 × Cola, Ist aus", "Zwischenrechnung 24,70", "Tisch 5 ist jetzt Tisch 8", "Bezahlt mit Bon 1042: 15,05", "Bon 1042 storniert", "Wieder geöffnet", "Zu Ende". Nur lesen. Ein Tipp auf "Bezahlt mit Bon 1042" öffnet das Detail dieses Bons.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// receipt_layout_order_test.dart
test('Bon mit orderName: nach "Bon Nr. 1042" kommt die Zeile "Tisch 5"; Storno-Bon und Rechnung ebenso', ...);
test('Bon ohne Bestellung: derselbe Ausdruck wie die Vorlage aus 1.12.0', ...);
// bons_orders_test.dart
testWidgets('Liste und Detail zeigen "Tisch 5" beim Bon aus der Bestellung, nichts bei einem Bon aus Sofort kassieren', ...);
testWidgets('Storno eines Bons bei offener Bestellung: Rückfrage nennt "wieder offen an Tisch 5"; danach Kachel 24,70; Küche druckt nichts', ...);
testWidgets('Storno nach dem Ende, Tisch neu besetzt: Rückfrage nennt die Theke; danach gibt es "Theke 1", Tisch 5 unverändert', ...);
testWidgets('Reiter "Bestellungen": Tisch 5 offen, Theke 1 bezahlt; Protokoll zeigt Runde, Storno mit Grund, Zahlung mit Bon-Nummer', ...);
testWidgets('Tipp auf "Bezahlt mit Bon …" öffnet das Bon-Detail', ...);
testWidgets('Imbiss ohne Bestellungen: keine Reiter', ...);
testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/domain/receipt_layout_order_test.dart test/features/bons_orders_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** die drei Dateien, `test/features/bons_test.dart`, `bons_rksv_test.dart`, `void_question_test.dart`, `test/domain/receipt_layout_test.dart`, `stufe_2_off_test.dart`, vorhandene Goldens der Bons, `flutter analyze`. Expected: PASS, kein vorhandenes Bild geändert.
- [ ] **Step 5: Commit** `Stufe 2 Task 16: Bons mit Name der Bestellung und Reiter Bestellungen`.

---

## Teil 5: Server und Abgleich

### Task 17: Server: Migration 0006, Bon `v: 4`, Ablage des Protokolls; der Browser zeigt den Namen

Spec 5.10 (Zum Server).

**Files:**
- Create: `server/migrations/0006_orders.sql`, `server/src/device/push_order_event.ts`, `server/test/push_order_event.test.ts`, `server/test/push_v4.test.ts`, `shared/fixtures/sync/push_request_v4.json`, `shared/fixtures/sync/order_events.json`
- Modify: `server/src/device/{push,push_schema}.ts`, `server/src/admin/{receipts,receipt_sql}.ts`, `server/src/public/receipt_page.ts`, `web/src/api/receipts.ts`, `web/src/pages/{ReceiptsPage,ReceiptDetail}.tsx`
- Test: die zwei neuen Dateien, `server/test/receipts.test.ts`, `server/test/receipt_page.test.ts`, `server/test/tenant.test.ts`, `web/src/api/receipts.test.ts`, neu `web/src/pages/receipt_order_name.test.ts`

**Interfaces:**
- Produces (Form im Abgleich, die Task 18 am Tablet schreibt):

```ts
// Bon v: 4 = v: 3 und zusätzlich
orderId: uuid, orderName: string (1 bis 40 Zeichen)      // beide Pflicht in v: 4
// Eintrag der Art 'order_event'
{ seq, kind: 'order_event', orderId: uuid, eventSeq: int >= 1, at: ISO-Zeit, businessDayId: uuid,
  staffId: string, staffName: string,
  event: 'opened' | 'round' | 'line_cancelled' | 'interim_printed' | 'moved' | 'paid' | 'payment_voided' | 'reopened' | 'closed',
  details: object (höchstens 64 KB als JSON) }
// Antworten wie bei den anderen Arten: accepted, duplicate, rejected (invalid | conflict)
// Verwaltung: Bon in Liste und Detail bekommt orderId: string | null, orderName: string | null
```

`0006_orders.sql`:
- `receipts`: `order_id uuid`, `order_name text` (beide leer erlaubt).
- `order_events`: `business_id`, `register_id`, `order_id uuid`, `seq int`, `at timestamptz`, `business_day_id uuid`, `staff_id text`, `staff_name text`, `kind text` mit `CHECK` auf die neun Arten, `details jsonb`, `received_at timestamptz default now()`. Schlüssel `(business_id, register_id, order_id, seq)`. Getrennt je Betrieb wie jede Tabelle mit `business_id` in `0005` (dieselbe Art von Regel und dieselben Rechte für die Rolle der App). Kein UPDATE, kein DELETE (Trigger wie bei den Bewegungen der Gutscheine in `0005`).

Regeln:
- Der Server nimmt `v: 1` bis `v: 4`. Ein Bon `v: 4` wird geprüft und gespeichert wie `v: 3`, dazu die zwei Spalten. Ein Bon `v: 3` hat beide leer.
- Derselbe Bon noch einmal: `duplicate`. Dieselbe Kennung mit anderem Inhalt (auch mit anderer Bestellung): `conflict`.
- `order_event`: Der Server prüft nur die Form. Derselbe Eintrag noch einmal (gleicher Schlüssel, gleicher Inhalt): `duplicate`. Gleicher Schlüssel, anderer Inhalt: `rejected`/`conflict`, und der gespeicherte Eintrag bleibt. Kein Abgleich mit Bons, Tagen oder Artikeln; ein Eintrag zu einem Tag, den der Server nicht kennt, wird angenommen.
- `order_event` zählt nicht zu den Arten, die den Stand des Abholens anderer Kassen ändern (nicht in `WRITE_KINDS`).
- Ein Tablet mit 1.12.0 arbeitet mit dem neuen Server weiter: alle vorhandenen Tests zum Abgleich bleiben grün und unverändert.
- Verwaltung im Browser: In der Liste der Bons steht der Name der Bestellung als kleine Angabe bei der Bon-Nummer, im Detail als eigene Zeile "Bestellung: Tisch 5". Ohne Bestellung steht nichts da. Die Seite des digitalen Belegs zeigt den Namen unter der Bon-Nummer.
- Genannte Änderungen an vorhandenen Tests (nur mit Nikos Ja, sonst rot lassen und listen): die Liste der Migrationen in `server/test/migrate.test.ts` und `schema.test.ts` bekommt `0006`; Vergleiche ganzer Bons in `server/test/receipts.test.ts` bekommen `orderId: null, orderName: null`.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```ts
// push_v4.test.ts
it('nimmt einen Bon v: 4 an und speichert order_id und order_name', ...);
it('derselbe Bon v: 4 noch einmal: duplicate; mit anderem orderName: conflict', ...);
it('v: 4 ohne orderId oder mit orderName über 40 Zeichen: rejected invalid mit Pfad', ...);
it('ein Bon v: 3 aus push_request_v3.json wird angenommen wie vorher und hat beide Spalten leer', ...);
it('Storno-Bon v: 4 zu einem Bon v: 4: angenommen, der Bon gilt als storniert', ...);
// push_order_event.test.ts
it('legt jeden Eintrag aus order_events.json ab', ...);
it('derselbe Eintrag noch einmal: duplicate, eine Zeile', ...);
it('gleicher Schlüssel, anderer Inhalt: conflict, der erste bleibt', ...);
it('unbekannte Art, fehlendes Feld, details über 64 KB: rejected invalid', ...);
it('ein anderer Betrieb sieht die Einträge nicht (RLS)', ...);
it('UPDATE und DELETE auf order_events scheitern', ...);
// receipts.test.ts (neue Fälle)
it('Liste und Detail tragen orderName "Tisch 5" beim Bon v: 4 und null sonst', ...);
// receipt_page.test.ts (neuer Fall)
it('die Seite eines Bons aus einer Bestellung zeigt "Tisch 5" unter der Bon-Nummer', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `server/tool/test-db.sh start && cd server && npx vitest run test/push_v4.test.ts test/push_order_event.test.ts`. Expected: FAIL.
- [ ] **Step 3: Umsetzen** (Server, dann Web mit Test `receipt_order_name.test.ts`: Liste und Detail zeigen den Namen, ohne Bestellung nichts).
- [ ] **Step 4: Laufen lassen:** `cd server && npx vitest run && npm run typecheck`; `cd web && npm test && npm run typecheck`. Expected: PASS bis auf die genannten Stellen.
- [ ] **Step 5: Commit** `Stufe 2 Task 17: Server nimmt Bon v: 4 und das Protokoll der Bestellungen`.

### Task 18: Abgleich am Tablet: `v: 4` und das Protokoll senden

Spec 5.10 (Zum Server), 7 (Zusammenspiel).

**Files:**
- Modify: `app/lib/sync/{push_wire,sync_service}.dart`, `app/lib/data/outbox_repository.dart`
- Test: `app/test/sync/push_wire_orders_test.dart`, `app/test/sync/order_event_sync_test.dart`

**Interfaces:**
- Consumes: die Form aus Task 17, die Einträge `order_event` in der Liste "noch zu senden" (Task 4), `Receipt.orderId/orderName` (Task 5).

Regeln:
- Ein Bon mit `orderId` geht als `v: 4`. Ein Bon ohne geht als `v: 3`: Das JSON ist Byte für Byte das aus 1.12.0 (`app/test/sync/push_wire_test.dart` und die gemeinsamen Dateien bleiben unverändert und grün).
- Ein Eintrag `order_event` mit `ref = '<orderId>/<seq>'` wird aus `order_events` gelesen und in der Form aus Task 17 gesendet. `accepted` und `duplicate` nehmen ihn aus der Liste. `rejected` markiert ihn wie die anderen Arten (er blockiert nichts anderes).
- Reihenfolge: wie die Liste heute (nach Kennung). Ein Bon und sein Eintrag `paid` dürfen in beliebiger Reihenfolge ankommen.
- Die Zählung "noch zu senden" in den Einstellungen zählt die Einträge mit.
- Ohne Server (nicht gekoppelt) sammeln sich die Einträge wie alles andere und gehen nach dem Koppeln hinaus.

- [ ] **Step 1: Die Tests schreiben, die scheitern**

```dart
// push_wire_orders_test.dart
test('Bon aus Tisch 5 geht als v: 4 mit orderId und orderName; gleich shared/fixtures/sync/push_request_v4.json', ...);
test('Bon ohne Bestellung: dasselbe JSON wie in 1.12.0 (v: 3, keine neuen Felder)', ...);
test('Einträge opened, round, line_cancelled, paid, closed in der Form aus shared/fixtures/sync/order_events.json', ...);
// order_event_sync_test.dart (mit test/support/fake_server.dart)
test('Runde, Storno und Zahlung: der Server bekommt jeden Eintrag einmal, die Liste ist danach leer', ...);
test('Antwort duplicate nimmt den Eintrag aus der Liste; rejected markiert ihn und der Bon geht trotzdem', ...);
test('nicht gekoppelt: die Einträge warten; nach dem Koppeln gehen sie', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** Run: `cd app && ~/flutter/bin/flutter test test/sync/push_wire_orders_test.dart test/sync/order_event_sync_test.dart`. Expected: FAIL.
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen:** `~/flutter/bin/flutter test test/sync/ && ~/flutter/bin/flutter analyze`. Expected: PASS, keine vorhandene Datei in `test/sync/` und `shared/fixtures/` geändert.
- [ ] **Step 5: Commit** `Stufe 2 Task 18: Abgleich sendet Bon v: 4 und das Protokoll`.

---

## Teil 6: Prüfung

### Task 19: Ein ganzer Abend im Test: Absturz, Geld, Küche

Spec 7 (Absturz, Geld, Küche, Update).

**Files:**
- Create: `app/test/features/order_evening_test.dart`, `app/test/features/order_crash_test.dart`, `app/test/features/order_update_test.dart`
- Modify: nur, was die Tests an Fehlern finden (jede Stelle im Bericht)

Regeln: Diese Aufgabe schreibt Tests über mehrere Bildschirme hinweg und behebt, was sie finden. Sie fügt keine Funktion dazu.

- [ ] **Step 1: Die Tests schreiben**

```dart
// order_evening_test.dart (ein Lauf über die Bildschirme, Restaurant, Küche an, alle Schalter aus 1a und 1b an)
testWidgets('Abend: Tisch 5 zwei Runden, Theke 1 bestellt und sofort bar bezahlt, Tisch 5 wechselt auf 8, Zwischenrechnung, getrennt auf drei Bons (bar, Karte mit Trinkgeld, Gutschein), ein Bon storniert und neu bezahlt, Abschluss', () {
  // am Ende: jede Küchen-Zeile steht auf genau einem Zettel (Kopien nicht gezählt)
  // Summe der gültigen Bons von Tisch 8 == bestellt − storniert (vor Rabatt); kein Stück auf zwei gültigen Bons
  // replayOrder(events) == Stand der Datenbank für jede Bestellung
  // Abschluss: Umsatz == Summe der gültigen Bons des Tages; "Offene Bestellungen" fehlt (alles bezahlt)
});
testWidgets('Sofort kassieren zwischen zwei Tischen: Küchenbon mit Bon-Nummer wie in 1.12.0, Tische unberührt', ...);
// order_crash_test.dart (Datenbank bleibt, die App wird neu aufgebaut; "Absturz" = Fehler an einer gesetzten Stelle)
test('Absturz nach "Runde gespeichert", vor dem Druck: nach dem Neustart "Küchenbon fehlt", nichts gedruckt, Runde da', ...);
test('Absturz an jeder Stelle innerhalb des Abschließens (vor Bon, nach Bon vor Vermerk, nach Vermerk vor Protokoll): nach dem Neustart entweder alles oder nichts', ...);
test('Absturz nach dem Aufruf des Terminals: unklare Zahlung, Bestellung gesperrt; bestätigen und verwerfen wie in Task 6', ...);
test('Absturz mitten im Tischwechsel und mitten im Storno: alles oder nichts', ...);
// order_update_test.dart
test('kassa_v9.sqlite öffnet in 1.13.0: Kassa steht auf Imbiss, offener Bon und unklare Kartenzahlung wie vorher, erster Verkauf danach geht als v: 3', ...);
```

- [ ] **Step 2: Laufen lassen.** Was scheitert, ist ein Fehler im Bau: mit `superpowers:systematic-debugging` suchen, beheben, Stelle und Ursache in den Bericht.
- [ ] **Step 3: Laufen lassen:** die drei Dateien grün, `flutter analyze`.
- [ ] **Step 4: Commit** `Stufe 2 Task 19: Ein ganzer Abend, Absturz und Update im Test`.

### Task 20: Prüfwerkzeug des BMF, Zusammenspiel von Tablet und Server, Texte und Bilder

Spec 7 (Signatur, Zusammenspiel, Bedienung).

**Files:**
- Create: `app/test/rksv/pruefwerkzeug_orders_test.dart`, `server/test/sync_orders.test.ts`, `app/test/features/l10n_orders_test.dart`
- Modify: `app/test/support/pruefwerkzeug.dart` (nur neue Helfer), `shared/fixtures/sync/*` (nur die neuen Dateien aus Task 17)

Regeln:
- Prüfwerkzeug (Muster: `app/test/rksv/pruefwerkzeug_test.dart`): eine eigene Kette mit Startbeleg, dann Tisch 5 mit zwei Runden, getrennt bezahlt auf drei Bons (bar; Karte mit Trinkgeld; Gutschein, der vorher über "Sofort kassieren" verkauft wurde), ein Bon storniert und neu bezahlt, ein Storno vor der Rechnung dazwischen. Das Werkzeug meldet jeden Beleg als gültig und die Kette als lückenlos. Der Test läuft nur, wo das Werkzeug da ist (wie der vorhandene).
- Zusammenspiel (Muster: `server/test/sync_fixtures.test.ts`): Die Dateien `push_request_v4.json` und `order_events.json` sind dieselben, die das Tablet in Task 18 erzeugt und der Server in Task 17 annimmt. Ein Test am Server spielt sie ein: Bon mit Name in der Verwaltung, Protokoll abgelegt, zweimal senden ändert nichts; danach `push_request_v3.json` (ein Tablet mit 1.12.0): angenommen wie vorher.
- Texte: `l10n_orders_test.dart` baut jeden neuen Bildschirm (Übersicht, Bestellung, Stornieren, Wahl, Getrennt, Zahl-Ansicht, Mehr, Tisch wechseln, Reiter Bestellungen, Karten der Einstellungen, Zeilen im Abschluss) in allen fünf Sprachen, hell und dunkel, mit Textgröße 1,0 und 1,3, auf 1280 x 800 und 1024 x 600: kein Überlauf, keine Tippfläche unter 48 dp, in Arabisch von rechts nach links und Beträge von links nach rechts. Kein deutscher Text bleibt in einer anderen Sprache stehen (Muster: `test/features/l10n_kassa_test.dart`).
- `dart run tool/l10n_review.dart` ist ohne Befund; die Listen in `docs/uebersetzungen/` sind eingecheckt.

- [ ] **Step 1: Die Tests schreiben.**
- [ ] **Step 2: Laufen lassen, Fehler beheben** (jede Stelle im Bericht).
- [ ] **Step 3: Laufen lassen:** `cd app && ~/flutter/bin/flutter test test/rksv/pruefwerkzeug_orders_test.dart test/features/l10n_orders_test.dart test/l10n_review_test.dart`; `cd server && npx vitest run test/sync_orders.test.ts test/sync_fixtures.test.ts`. Expected: PASS.
- [ ] **Step 4: Commit** `Stufe 2 Task 20: Prüfwerkzeug, Zusammenspiel und Texte`.

### Task 21: Prüfliste für Niko, Version 1.13.0, Nachträge in der Spec

**Files:**
- Create: `docs/testen/stufe-2-pruefliste.md`
- Modify: `app/pubspec.yaml` (Version `1.13.0+15`), die Spec (neuer Abschnitt 10 "Beim Bau festgelegt und offen"; Nachtrag in 5.10: `v: 4` nur für Bons aus einer Bestellung; Art `payment_voided` im Protokoll), `PRODUCT.md` (Art der Kassa, Bestellungen)

Regeln:
- Prüfliste: Deutsch, einfache Worte, zum Abhaken am Tablet, in der Form von `docs/testen/stufe-1b-pruefliste.md`. Teile: A Update (Kassa steht auf Imbiss, alles wie vorher). B Restaurant einschalten, Tische. C Bestellen und nachbonieren mit Küchenbon. D Stornieren mit Grund. E Zahlen: alles, getrennt, Karte, Gutschein, Rabatt. F Bon stornieren, Zeilen wieder offen. G Zwischenrechnung, Tisch wechseln. H Küchendrucker aus: "Küchenbon fehlt". I Tagesabschluss mit offener Bestellung. J Bons: Name und Reiter "Bestellungen". K Verwaltung im Browser zeigt den Namen. L Zurück auf Imbiss. Jeder Schritt sagt, was zu tippen ist und was zu sehen sein muss.
- Version: Die Bilder `einstellungen_server_*` zeigen die Versionsnummer; sie sind seit 1.12.0 rot. Genannte Änderung, nur mit Nikos Ja: genau diese Bilder neu erzeugen (dann mit 1.13.0). Ebenso die zwei Stellen aus 1.12.0: `web/e2e/receipts.spec.ts:584` (Liste im Handy-Menü "Mehr" bekommt "Firmenkunden" und "Gutscheine" nach "Mitarbeiter") und `web/e2e/support/fixtures.ts:13` (der Wert der Adress-Kopfzeile wird eine IP-Adresse). Ohne Ja: rot lassen und listen.
- Abschnitt 10 der Spec sammelt jede Festlegung beim Bau (aus den Berichten der Aufgaben) und alles Offene.

- [ ] **Step 1: Prüfliste schreiben.**
- [ ] **Step 2: Version setzen, `flutter analyze`, `flutter test test/features/stufe_2_off_test.dart test/widget_test.dart`.**
- [ ] **Step 3: Spec und `PRODUCT.md` nachtragen.**
- [ ] **Step 4: Commit** `Stufe 2 Task 21: Prüfliste, Version 1.13.0, Nachträge`.

---

## Abdeckung der Spec

| Spec | Aufgabe |
| --- | --- |
| 5.1 Art der Kassa, Tische, wer storniert | 1, 8 |
| 5.2 Übersicht "Tische", Theke-Nummern | 4, 9 |
| 5.3 Bestellung am Bildschirm, Preis steht fest, Entwurf bleibt | 2, 3, 4, 9, 10 |
| 5.4 Küche: nur Neues, Zustand je Zettel, Hinweis, Kopie, nichts von selbst | 4, 7, 10 |
| 5.5 Bestelltes stornieren mit Grund, "Alles Offene stornieren" | 4, 7, 11 |
| 5.6 Zahlen: Alles, Getrennt, Zahl-Ansicht, ein Schritt, Kartenzahlung, eingefroren, Sofort-Bon bleibt, Storno eines Bons | 2, 3, 5, 6, 12, 13, 16 |
| 5.7 Zwischenrechnung | 4, 14 |
| 5.8 Tisch wechseln | 4, 7, 14 |
| 5.9 Abschluss, Monat, Bons, Reiter "Bestellungen", Kassentag | 4, 15, 16 |
| 5.10 Daten am Tablet | 1, 4, 5 |
| 5.10 Zum Server: `v: 4`, Protokoll, Migration 0006, Browser | 17, 18 |
| 5.11 Version | 21 |
| 7 Imbiss bleibt gleich | 8 und jede spätere Aufgabe |
| 7 Geld, Absturz, Küche, eingefrorene Zeilen, Protokoll | 3, 4, 5, 6, 7, 19 |
| 7 Signatur, Zusammenspiel, Bedienung, Update | 19, 20 |
| 8 Festlegungen 1 bis 18 | 1 bis 16 (jede bei ihrer Aufgabe) |
