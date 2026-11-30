# Stufe 4a: Kellner an einer Kassa Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mehrere Kellner arbeiten an einem Tablet: Jede Bestellung gehört einer Person, lässt sich mit zwei Tipps übergeben, der Chef kann "nur eigene Tische" einstellen, die Kassa kann nach jeder Bestellung zur PIN zurückgehen, und jede Person sieht und druckt ihre Abrechnung für den Tag. Wer nichts einstellt, arbeitet wie in 1.15.0; beim Imbiss ändert sich nichts.

**Architecture:** Die zuständige Person steht an der Bestellung (`orders.owner_id`, `owner_name`), neben der Person, die geöffnet hat. Eine reine Regel (`canOpenOrder`) beantwortet, wer eine Bestellung öffnen und übergeben darf; Übersicht, Plan und Liste fragen nur dort. Übergeben ist ein neuer Eintrag im Protokoll (`handed_over`), der keine Zeile ändert. Die Abrechnung speichert nichts: Sie teilt die Bons des Geschäftstags nach Person auf (ein Storno zur Person des Bons, auf den es zeigt) und rechnet jede Gruppe mit demselben Zählwerk wie der Tagesabschluss (`ReceiptTally`). Alle Aufrufe aus 1.15.0 behalten ihre Signatur; Neues ist eine neue Methode daneben.

**Tech Stack:** Flutter (flutter_riverpod 3, drift, `package:material_ui`, gen-l10n), Fastify + PostgreSQL (TypeScript, Node 22, zod, vitest).

**Spec:** `docs/superpowers/specs/2026-11-30-stufe-4a-kellner-an-einer-kassa-design.md`. Wer eine Aufgabe umsetzt, liest den genannten Abschnitt der Spec mit. Die Stufen 1a bis 3b sind gebaut und gelten weiter.

## Global Constraints

- Zweig `claude/project-thread-jyl5f5`. Kein PR. Unteragenten rollen nichts aus und laden nichts hoch.
- Plan und alle Doku auf Deutsch mit einfachen Worten. Namen im Code englisch. Texte an der Kassa deutsch mit österreichischen Begriffen (bonieren, Bon, Storno).
- Jeder neue Text an der Kassa steht in allen fünf ARB-Dateien, Schlüssel englisch in lowerCamelCase mit Bereich vorn (`handOver…`, `staffCard…`, `tablesFilter…`, `settlement…`). Nach jeder Änderung an den ARB-Dateien: `~/flutter/bin/flutter gen-l10n` und `~/flutter/bin/dart run tool/l10n_review.dart`; die Listen in `docs/uebersetzungen/*.md` gehören in denselben Commit. Jede Übersetzung, bei der das Wort unsicher ist, kommt in `tool/l10n_review.dart` unter "Unsicher".
- Wörter (de = en, zh, tr, ar). Tisch übergeben = Hand over table, 转交餐桌, Masayı devret, تسليم الطاولة. Bestellung übergeben = Hand over order, 转交订单, Siparişi devret, تسليم الطلب. Alle übergeben = Hand over all, 全部转交, Hepsini devret, تسليم الكل. Meine = Mine, 我的, Benim, طاولاتي. Alle = All, 全部, Tümü, الكل. Mitarbeiter = Staff, 员工, Personel, الموظفون. Meine Abrechnung = My settlement, 我的结算, Hesabım, حسابي. Abrechnung = Settlement, 结算, Hesap özeti, التسوية. Bar abzugeben = Cash to hand in, 应上交现金, Teslim edilecek nakit, النقد الواجب تسليمه. Trinkgeld über Karte = Card tips, 刷卡小费, Kartla bahşiş, بقشيش البطاقة. Noch offen = Still open, 未结, Hâlâ açık, ما زال مفتوحًا.
- Deutsch bleibt: die gedruckte Abrechnung (wie die Berichte).
- Tests zuerst (TDD). **"Vorhanden"** heißt: Den Test oder das Bild gibt es schon in 1.15.0 (der Commit, den der Steuernde im Auftrag nennt). Kein vorhandener Test verliert eine Erwartung. Vorhandene Erwartungen und Bilder ändern sich nur an den Stellen, die dieser Abschnitt beim Namen nennt, **und nur, wenn Nikos Ja dazu vorliegt** (steht im Auftrag der Aufgabe). Ohne Ja: nicht ändern, rot lassen, in `old-tests.md` neben dem Bericht unter "genannt, ohne Ja" listen; Task 14 holt sie nach. Braucht ein vorhandener Test eine Änderung, die hier nicht genannt ist: nicht ändern, rot lassen, unter "nicht genannt" listen. Nie eine Erwartung über einen Betrag ändern, nie einen Test schwächen. Die genannten Stellen:
  - **A (Task 1):** in `app/test/data/migration_test.dart` und `migration_v6_test.dart` bis `migration_v12_test.dart` die erwartete Endversion (12 wird 13) und die Vergleiche mit einer frischen Installation.
  - **B (Task 2):** in `server/test/migrate.test.ts` bekommt die Liste der Schritte `0009_order_handed_over.sql`.
  - **C (Task 13):** die Bilder `einstellungen_server_*` (Versionszeile).
  - **E (Task 5):** die Bilder der Einstellungen bei "Restaurant", auf denen die neue Karte "Mitarbeiter" im Bild liegt.
  - **F (Task 9):** die Bilder des Bereichs "Bons" bei "Restaurant" (Taste "Meine Abrechnung").
  - **G (Task 4):** die Bilder des Blatts "Mehr" einer Bestellung (neue Zeile "Tisch übergeben"; in den Tests gibt es Chef und Anna).
- **HARD STOP:** Lehnt die Sitzung einen Befehl oder eine Änderung ab, wird nichts umgangen: nicht derselbe Schritt auf anderem Weg, kein anderer Dateiname, kein anderes Werkzeug, kein Weiterreichen an einen anderen Agenten. Die Aufgabe endet mit `BLOCKED` und dem Wortlaut der Ablehnung. `.claude/settings.json` wird nie angefasst. `app/test/golden/failures/` wird nie geleert. Nichts wird gelöscht außer Dateien, die die Aufgabe selbst angelegt hat. Kein `dart format`. Außerhalb des Repos liest eine Aufgabe nur Dateien, die ihr Auftrag einzeln beim Namen nennt.
- **Nichts eingestellt, nichts anders.** Mit den Vorgaben (`tableAccess: all`, `logoutAfterOrder: false`, `tipPayoutCash: false`) ist kein Bon, kein Küchenbon, kein Bericht, kein Eintrag im Protokoll und kein gespeicherter Entwurf anders als in 1.15.0. Bei "Imbiss" ist auch kein Bildschirm anders. Bei "Restaurant" sind neu sichtbar genau: die Karte `staff-card` in den Einstellungen, `bons-my-settlement` im Bereich "Bons", `order-more-hand-over` unter "Mehr" (bei mindestens zwei Personen), `tables-filter` (bei offenen Bestellungen von zwei Personen), `close-staff-card` im Abschluss (bei Bons von zwei Personen). `test/features/stufe_4a_off_test.dart` (Task 1) und alle `stufe_*_off_test.dart` bleiben in jeder Aufgabe grün.
- **Alte Aufrufe bleiben.** Jede Methode von `OrderRepository`, `OrderKitchen`, `SaleService`, `SettingsRepository`, `DayRepository`, `CatalogRepository`, `OutboxRepository`, `StaffRepository` und `CartController` aus 1.15.0 behält ihre Signatur Zeichen für Zeichen. `ReceiptPrinter` und `KitchenService` bekommen keine neue Methode. Neues ist eine neue Methode mit neuem Namen. Konstruktoren (`Order`, `OrderSummary`, `RegisterSettings`) bekommen nur wahlfreie benannte Parameter mit einer Vorgabe, die den Stand von 1.15.0 ergibt.
- Feste Regeln, im Code geprüft und getestet: Jede Bestellung hat genau eine zuständige Person. Keine offene Bestellung ist für alle gesperrt (gibt es die Person nicht mehr, darf jede Person öffnen). Der Chef darf immer öffnen und übergeben. Die Summe der Abrechnungen aller Personen ist je Zahlungsart gleich dem Tagesabschluss. Die Kassa meldet nie mitten in einer Bestellung oder Zahlung ab.
- `app/lib/rksv/` wird nicht angefasst. Die Form des Bons ändert sich nicht. `shared/fixtures` ändert sich nur um neue Dateien. Kein Betrag wird neu gerechnet: Die Abrechnung nutzt `ReceiptTally` unverändert.
- Datenbank am Tablet: Version 12 wird 13, mit Test auf einer Datenbank aus 1.15.0 (`test/data/fixtures/kassa_v12.sqlite`, Task 1 legt sie zuerst an). Version: App `1.16.0+18`, Server-Schritt `0009`. `0001` bis `0008` nie ändern.
- Nur Tippen: kein neues Textfeld. Jede neue Tippfläche dieser Stufe mindestens 56 dp (Spec 3); nichts auf einem geänderten Bildschirm unter 48 dp. Farben und Maße nur aus `KassaTokens`/`KassaColors`. Neue Bildschirme gehen hell und dunkel, bei Schrift 1,3, von rechts nach links und auf 1024 x 600.
- Neue Bild-Tests nutzen `testWidgets` oder `expectGoldenImage`. Neue Bilder entstehen nur für eigene neue Tests, mit `--update-goldens` und dem Pfad der eigenen neuen Testdatei.
- Tests laufen so: am Tablet einzelne Dateien mit `cd app && ~/flutter/bin/flutter test <pfad>`; am Server `server/tool/test-db.sh start`, dann `cd server && npx vitest run test/<datei>` und `npm run typecheck`. Die ganzen Suiten laufen auf GitHub nach einem Push. Vor dem Commit: alle Testdateien suchen, die eine geänderte Funktion aufrufen (`grep -rl`), und jede einmal laufen lassen, nicht nur die Ordner der Aufgabe.
- Nach Änderungen an `database.dart`: `~/flutter/bin/dart run build_runner build`. `flutter analyze` ohne Befund vor jedem Commit.
- Commit-Nachrichten deutsch, Form `Stufe 4a Task N: <was>`, mit den zwei Zeilen `Co-Authored-By` und `Claude-Session`, die der Auftrag nennt.
- Das Repo ist öffentlich: keine Schlüssel, keine Server-Adresse, keine echten Umsätze, keine echten Firmen.

## Review Focus

1. **Die Person gibt es nicht mehr.** Die Verwaltung löscht Anna, während sie drei Tische offen hat und "Nur wer zuständig ist" gilt. Jede angemeldete Person kann die Tische öffnen und übergeben; die Abrechnung zeigt Annas Bons weiter unter ihrem Namen (Tests in Task 3 und 8).
2. **Storno über Personen und Tage.** Chef storniert heute Annas Bon von gestern: Es zieht heute bei Anna ab, nicht beim Chef, und die Summe aller Personen ist weiter gleich dem Tagesabschluss (Tests in Task 8).
3. **"Rückgängig" nach einer Übergabe, wenn sich inzwischen etwas geändert hat.** Der Tisch ist bezahlt, weitergegeben oder gesperrt: "Rückgängig" lässt ihn, wie er ist, und wirft nicht (Tests in Task 3 und 4).
4. **Abmelden im falschen Moment.** Die Runde lässt sich nicht speichern, Kartenzahlung unklar, Bestellung nur zum Teil bezahlt, Absturz zwischen Zahlung und Abmelden: nie ohne PIN in einer fremden Bestellung, nie abgemeldet mit offener Zahlung (Tests in Task 7 und 11).
5. **Altes Tablet, neuer Server und umgekehrt.** Ein Eintrag `handed_over` an einem Server ohne 0009 wird abgelehnt und gilt als erledigt; die Bestellung am Tablet ist unberührt (Tests in Task 2 und 3).

---

## File Structure

Neu am Tablet (`app/lib/`):

| Datei | Aufgabe der Datei |
| --- | --- |
| `domain/table_access.dart` | `TableAccess`, `canOpenOrder`, `canHandOver`. Reines Dart |
| `domain/staff_settlement.dart` | `StaffSettlement` (die Zahlen einer Person), `settlementCashDue`. Reines Dart |
| `domain/settlement_layout.dart` | Die gedruckte Abrechnung als `List<PrintOp>` |
| `data/settlement_repository.dart` | Liest Bons, Zahlungen und offene Bestellungen des Tages und teilt sie nach Person |
| `features/orders/hand_over_sheet.dart` | Blatt mit den Namen der anderen Personen |
| `features/orders/hand_over.dart` | Ablauf: übergeben, Meldung mit "Rückgängig" |
| `features/orders/tables_filter.dart` | Tasten "Alle" und "Meine", gewählter Filter |
| `features/settings/staff_section.dart` | Karte "Mitarbeiter" mit drei Einstellungen |
| `features/login/auto_logout.dart` | Regel und Auslöser für "Nach jeder Bestellung abmelden" |
| `features/close/settlement_sheet.dart` | Blatt "Abrechnung" mit "Drucken" und "Alle übergeben" |
| `features/close/staff_today_card.dart` | Karte "Mitarbeiter heute" im Abschluss |
| `features/close/settlement_print.dart` | Taste "Drucken" und ihr Ablauf |
| `tool/make_kassa_v12_fixture.dart` (unter `app/`) | Erzeugt die Datenbank aus 1.15.0 für den Test des Schritts |

Geändert am Tablet: `data/database.dart` (Version 13), `data/{order,settings}_repository.dart`, `data/providers.dart`, `domain/{order,order_replay}.dart`, `features/orders/{order_more_sheet,restaurant_kassa,tables_screen,floor_plan,room_tabs}.dart`, `features/kassa/kassa_screen.dart`, `features/bons/bons_screen.dart`, `features/close/close_screen.dart`, `features/settings/settings_screen.dart`, `l10n/app_*.arb`, `pubspec.yaml`, `core/app_info.dart`.

Server: neu `server/migrations/0009_order_handed_over.sql`; geändert `server/src/device/push_order_event.ts`.

---

### Task 1: Daten am Tablet (Stand 13)

Spec 5.1, 5.7.

**Files:**
- Create: `app/tool/make_kassa_v12_fixture.dart`, `app/test/data/fixtures/kassa_v12.sqlite`, `app/test/data/migration_v13_test.dart`, `app/test/domain/table_access_test.dart`, `app/test/features/stufe_4a_off_test.dart`, `app/lib/domain/table_access.dart`
- Modify: `app/lib/data/database.dart`, `app/lib/data/order_repository.dart`, `app/lib/data/settings_repository.dart`, `app/lib/domain/order.dart`, `app/lib/domain/order_replay.dart`

**Interfaces (Produces):**

```dart
// domain/table_access.dart
enum TableAccess { all('all'), own('own'); const TableAccess(this.wire); final String wire;
  /// Unbekanntes und null ergeben [all].
  static TableAccess fromWire(String? s); }
/// Ob [staff] die Bestellung einer Person [ownerId] öffnen darf. [staffIds] sind die Personen, die es am Tablet gibt.
/// all: immer. own: Chef immer; sonst nur, wenn ownerId == staff.id oder ownerId nicht in staffIds steht.
bool canOpenOrder({required TableAccess access, required Staff staff, required String ownerId, required Set<String> staffIds});
/// Wer öffnen darf, darf übergeben; nie bei [locked].
bool canHandOver({required TableAccess access, required Staff staff, required String ownerId, required Set<String> staffIds, required bool locked});
// domain/order.dart
class Order { …; final String ownerId; final String ownerName; }          // wahlfreie Parameter; ohne Wert: openedById, openedByName
enum OrderEventKind { …, handedOver('handed_over') }
// data/order_repository.dart
class OrderSummary { …; final String ownerId; final String ownerName; }   // wahlfrei; ohne Wert: '' und openedByName
// data/settings_repository.dart
class RegisterSettings { …; final TableAccess tableAccess; final bool logoutAfterOrder; final bool tipPayoutCash; }  // Vorgaben all, false, false; in copyWith
```

Regeln:
- **Zuerst** die Datei aus 1.15.0 erzeugen, bevor `database.dart` sich ändert: `make_kassa_v12_fixture.dart` nach dem Muster von `make_kassa_v11_fixture.dart` (Chef und Anna, Räume mit Plan, Stationen, Gänge; drei offene Bestellungen: Tisch 3 von Anna mit einer Runde, Tisch 21 vom Chef mit zwei Gängen, eine an der Theke nur mit Entwurf; zwei geschlossene; Allergene an zwei Artikeln). Ausführen, Datei einchecken.
- Schritt 13 in einer Transaktion: `orders.owner_id`, `orders.owner_name` (Text, ohne Vorgabe im Schema erlaubt: nullable), dann `UPDATE orders SET owner_id = opened_by_id, owner_name = opened_by_name WHERE owner_id IS NULL`; `settings.table_access` (Text, Vorgabe `'all'`), `settings.logout_after_order`, `settings.tip_payout_cash` (bool, Vorgabe false). Läuft ein zweites Mal ohne Schaden (prüft wie Schritt 12 auf die Spalte).
- `_insertOrder` schreibt `ownerId`/`ownerName` = die Person, die öffnet. Lesen: `ownerId ?? openedById`, `ownerName ?? openedByName`.
- `replayOrder` nimmt `handed_over` an und ändert dadurch keine Zeile und keinen Stand.
- `stufe_4a_off_test.dart`: Ein Abend im Restaurant und einer im Imbiss mit den Vorgaben; Bon, Küchenbon, Tagesbericht und das Protokoll der Bestellungen sind Byte für Byte wie die Erwartung, die derselbe Test vor der Änderung an `database.dart` aufzeichnet (Muster: `stufe_3b_off_test.dart`).

- [ ] **Step 1: Datei `kassa_v12.sqlite` erzeugen und einchecken** (vor jeder anderen Änderung).
- [ ] **Step 2: Tests schreiben, die scheitern**

```dart
// migration_v13_test.dart
test('Schritt 13 an kassa_v12.sqlite: jede Bestellung hat owner = opened_by; sonst ist jede Zeile jeder Tabelle gleich', ...);
test('die drei neuen Einstellungen stehen auf all, false, false', ...);
test('Schema nach dem Schritt ist gleich einer frischen Installation (Spalten, Trigger, Indizes)', ...);
test('Schritt 13 ein zweites Mal ändert nichts; halb fertig (Spalten da, Version 12) kommt auf 13', ...);
test('Update von kassa_v11.sqlite erreicht 13', ...);
// table_access_test.dart
test('all: jede Person darf jede Bestellung öffnen', ...);
test('own: Mitarbeiter nur die eigene; Chef jede', ...);
test('own: gibt es die zuständige Person nicht mehr, darf jede Person öffnen', ...);
test('canHandOver: wie öffnen, aber nie bei locked', ...);
test('fromWire: unbekannt und null ergeben all', ...);
// order_repository (neue Datei test/data/order_owner_test.dart)
test('neue Bestellung: owner ist, wer öffnet; OrderSummary und Order tragen ihn', ...);
test('replayOrder mit handed_over: Stand gleich wie ohne den Eintrag', ...);
test('RegisterSettings: die drei Felder überleben Speichern und Neustart; copyWith lässt sie stehen', ...);
```

- [ ] **Step 3: Laufen lassen, sie scheitern.** `cd app && ~/flutter/bin/flutter test test/data/migration_v13_test.dart test/domain/table_access_test.dart test/data/order_owner_test.dart`
- [ ] **Step 4: Umsetzen.**
- [ ] **Step 5: Laufen lassen**, dazu alle `stufe_*_off_test.dart`, `test/data/order_repository_test.dart`, `test/data/settings_repository_test.dart`, `test/domain/` und `flutter analyze`. Stelle A ist rot ohne Nikos Ja: in `old-tests.md` listen.
- [ ] **Step 6: Commit** `Stufe 4a Task 1: Datenbank 13 am Tablet, zuständige Person, Einstellungen`.

### Task 2: Server nimmt `handed_over`

Spec 5.7.

**Files:**
- Create: `server/migrations/0009_order_handed_over.sql`, `server/test/push_order_event_hand_over.test.ts`, `shared/fixtures/sync/order_handed_over.json`
- Modify: `server/src/device/push_order_event.ts`

Regeln: `0009` ersetzt die Prüfung `order_events_kind_check` nach dem Muster von `0007_course_called.sql` um `'handed_over'`. `ORDER_EVENT_KINDS` bekommt `'handed_over'`. Die gemeinsame Datei hält einen Eintrag `{orderId, eventSeq, at, businessDayId, staffId, staffName, event: 'handed_over', details: {fromId, fromName, toId, toName}}`; Task 3 liest sie am Tablet.

- [ ] **Step 1: Tests schreiben, die scheitern**

```ts
it('nimmt einen Eintrag handed_over an und speichert die Einzelheiten', ...);
it('derselbe Eintrag noch einmal ist duplicate', ...);
it('eine unbekannte Art wird weiter abgelehnt', ...);
it('0009 lässt vorhandene Zeilen stehen und läuft auf einer Datenbank mit Einträgen aller alten Arten', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.** `server/tool/test-db.sh start && cd server && npx vitest run test/push_order_event_hand_over.test.ts`
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/push_order_event.test.ts test/push_order_event_course.test.ts test/sync_orders.test.ts` und `npm run typecheck`. Stelle B ist rot ohne Nikos Ja.
- [ ] **Step 5: Commit** `Stufe 4a Task 2: Server nimmt den Eintrag handed_over`.

### Task 3: Übergeben in den Daten

Spec 5.2, 5.3.

**Files:**
- Create: `app/test/data/order_hand_over_test.dart`, `app/test/sync/order_hand_over_sync_test.dart`
- Modify: `app/lib/data/order_repository.dart`

**Interfaces (Produces):**

```dart
/// Übergibt die offene Bestellung an [to]. Schreibt owner und, wenn die Bestellung schon Einträge hat (nextSeq > 1),
/// den Eintrag handed_over {fromId, fromName, toId, toName} mit [by] als Person. Ist [to] schon zuständig: nichts.
/// Wirft OrderClosedException, OrderLockedException wie moveToTable. Kein Küchenbon.
Future<Order> handOver(String orderId, {required Staff to, required Staff by});
/// Übergibt alle offenen, nicht gesperrten Bestellungen von [fromId] an [to], in einer Transaktion.
/// Ergebnis: die Ids der übergebenen und die Zahl der ausgelassenen (gesperrten).
Future<({List<String> handed, int skippedLocked})> handOverAll({required String fromId, required Staff to, required Staff by});
/// "Rückgängig": gibt jede Bestellung aus [orderIds], die noch offen und nicht gesperrt ist und noch [ownerId] gehört
/// (der Person, die sie bekommen hat), an die vorige Person ([backId], [backName]) zurück. Schreibt je Bestellung einen
/// Eintrag handed_over in die andere Richtung. Ergebnis: wie viele zurückgegeben wurden.
/// Wirft nie wegen einer Bestellung, die das nicht mehr erfüllt.
Future<int> handBack(List<String> orderIds, {required String ownerId, required String backId, required String backName, required Staff by});
```

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('handOver: owner wechselt, opened_by bleibt, ein Eintrag handed_over mit von, an und wer getippt hat', ...);
test('handOver an die zuständige Person schreibt nichts', ...);
test('Bestellung nur mit Entwurf (keine Einträge): owner wechselt, kein Eintrag, der Entwurf bleibt', ...);
test('gesperrt wirft OrderLockedException, geschlossen OrderClosedException; nichts ändert sich', ...);
test('handOverAll: drei offene, eine gesperrt: zwei übergeben, skippedLocked 1; fremde Bestellungen unberührt', ...);
test('handBack: zurück an die vorige Person; eine inzwischen bezahlte, eine weitergegebene und eine gesperrte bleiben, nichts wirft', ...);
test('handBack an eine Person, die es nicht mehr gibt: Id und Name stehen trotzdem an der Bestellung', ...);
test('der Eintrag steht in "noch zu senden" und geht als order_event mit event handed_over hinaus (gemeinsame Datei order_handed_over.json)', ...);
test('der Server lehnt ab (ohne 0009): der Eintrag ist erledigt, die Bestellung gehört weiter der neuen Person', ...);
test('Zufall (Samen fest, 300 Schritte): öffnen, bestellen, übergeben, zurück, kassieren: jede offene Bestellung hat genau eine zuständige Person, replayOrder wirft nie', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/data/order_repository_test.dart test/sync/` und `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 4a Task 3: Bestellung übergeben, alle übergeben, zurückgeben`.

### Task 4: "Tisch übergeben" an der Kassa

Spec 5.1, 5.2.

**Files:**
- Create: `app/lib/features/orders/hand_over_sheet.dart`, `app/lib/features/orders/hand_over.dart`, `app/test/features/hand_over_test.dart`, `app/test/golden/hand_over_golden_test.dart`
- Modify: `app/lib/features/orders/order_more_sheet.dart` (neuer wahlfreier Parameter `onHandOver`), `restaurant_kassa.dart`, `tables_screen.dart` und `floor_plan.dart` (Kachel, Theken-Kachel und Vorlesetext in Kachel und Plan zeigen `ownerName`), `l10n/app_*.arb`

Regeln:
- `order-more-hand-over` steht unter `order-more-move`, wenn `onHandOver != null`, die Bestellung gespeichert ist und es außer der zuständigen Person mindestens eine weitere Person gibt. Text "Tisch übergeben" bei einem Tisch, "Bestellung übergeben" an der Theke. Ist die Bestellung gesperrt, ist die Zeile abgeblendet mit dem Grund darunter (`handOverLocked`, "Kartenzahlung offen."). Sagt `canHandOver` aus einem anderen Grund nein, fehlt die Zeile (in eine fremde Bestellung kommt bei "Nur wer zuständig ist" ohnehin niemand).
- Liegt etwas in "Neu", speichert die Kassa es vor dem Übergeben als Entwurf, mit demselben Aufruf, den `_leaveOrder` nutzt.
- `hand-over-sheet` in der rechten Spalte (wie `move-table-sheet`): Kopf mit "Zurück" (`hand-over-back`), darunter je Person eine Taste `hand-over-to-<id>` (56 dp, Kreis mit erstem Buchstaben wie im Kopf der App, Name, bei Chefs klein "Chef"), nach Name geordnet, ohne die zuständige Person. Die Liste rollt.
- Ein Tipp ruft `handOver`, geht zur Übersicht und zeigt `showUndoToast` mit `handOverDone(name, to)` ("Tisch 5 gehört jetzt Anna.") und "Rückgängig" (ruft `handBack`), Schlüssel `hand-over-toast`. Scheitert `handOver` (inzwischen gesperrt oder geschlossen): das Blatt bleibt, darüber der kurze Hinweis `handOverFailed` ("Das ging nicht. Bitte noch einmal ansehen.").
- Neue Bilder: `uebergeben_blatt_hell`, `uebergeben_blatt_dunkel`, `uebergeben_blatt_klein` (1024 x 600, Schrift 1,3), `uebergeben_blatt_arabisch`, `mehr_uebergeben_hell`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('"Mehr" zeigt "Tisch übergeben"; mit nur einer Person nicht', ...);
testWidgets('Tipp auf Anna: Tisch 5 gehört Anna, die Übersicht steht, die Meldung nennt Tisch und Namen', ...);
testWidgets('"Rückgängig": der Tisch gehört wieder dem Chef, im Protokoll stehen zwei Einträge', ...);
testWidgets('etwas in "Neu": nach dem Übergeben liegt es als Entwurf an der Bestellung', ...);
testWidgets('gesperrte Bestellung: die Zeile ist abgeblendet mit "Kartenzahlung offen."', ...);
testWidgets('Theke: die Zeile heißt "Bestellung übergeben"', ...);
testWidgets('die Kachel zeigt nach dem Übergeben den neuen Namen', ...);
testWidgets('zwölf Personen: die Liste rollt, jede Taste ist mindestens 56 dp hoch', ...);
```

- [ ] **Step 2 bis 4** wie oben; dazu `test/features/order_more_test.dart test/features/more_sheet_test.dart test/features/tables_screen_test.dart` und die Bild-Tests zu "Mehr" ohne `--update-goldens` (Stelle G rot ohne Nikos Ja).
- [ ] **Step 5: Commit** `Stufe 4a Task 4: Tisch übergeben mit Rückgängig`.

### Task 5: Karte "Mitarbeiter" und "Nur wer zuständig ist"

Spec 5.3.

**Files:**
- Create: `app/lib/features/settings/staff_section.dart`, `app/test/features/staff_settings_test.dart`, `app/test/features/table_access_flow_test.dart`, `app/test/golden/staff_settings_golden_test.dart`
- Modify: `settings_screen.dart` (Karte nach der Karte "Räume", nur bei "Restaurant"), `tables_screen.dart`, `floor_plan.dart`, `restaurant_kassa.dart`, `l10n/app_*.arb`

Regeln:
- Karte `staff-card`, Titel "Mitarbeiter". Drei Zeilen: (1) "Wer darf einen besetzten Tisch öffnen?" mit zwei Tasten `staff-access-all` ("Alle") und `staff-access-own` ("Nur wer zuständig ist"), Muster: die zwei Tasten "Art der Kassa". (2) Schalter `staff-logout-after-order` "Nach jeder Bestellung abmelden", darunter klein "Nach dem Bestellen und nach dem Kassieren fragt die Kassa wieder nach der PIN." (3) Schalter `staff-tip-payout` "Trinkgeld über Karte wird bar ausbezahlt", darunter klein "Dann zieht die Abrechnung es von 'Bar abzugeben' ab." Für Mitarbeiter gesperrt nach dem Muster der Karte "Räume".
- Bei `own`: Ein Tipp auf eine fremde besetzte Kachel (`table-tile-<n>`), einen fremden Tisch im Plan (auch `plan-rest-<n>`) oder eine fremde Bestellung an der Theke (`counter-tile-<n>`) öffnet nicht und zeigt den kurzen Hinweis `tablesNotYours(name, owner)` ("Tisch 5 gehört Anna.") als Streifen nach dem Muster von "Hier ist kein Platz." (Schlüssel `tables-not-yours`). Die Kachel sieht aus wie immer (kein neues Zeichen). Vorlesetext der Kachel nennt die zuständige Person (das tut er schon).
- Der Weg in eine Bestellung über `_reopen`/`_openOrder` prüft dieselbe Regel noch einmal (Schutz, falls ein anderer Weg dazukommt): bei falsch zurück zur Übersicht mit dem Hinweis.
- Die Zeile "Küchenbon fehlt" bleibt für alle; "Drucken" geht, die Bestellung öffnet sich dabei nicht (ist seit 3b so).
- Neue Bilder: `einstellungen_mitarbeiter_hell`, `_dunkel`, `_klein`, `_arabisch`; `tische_gehoert_anna_hell`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Karte "Mitarbeiter" nur bei Restaurant; drei Einstellungen auf Alle, aus, aus', ...);
testWidgets('Mitarbeiter (kein Chef) kann keine der drei ändern (gespeicherte Werte gleich nach den Tipps)', ...);
testWidgets('own: Anna tippt auf den Tisch des Chefs: Hinweis "Tisch 5 gehört Chef.", keine Bestellung offen', ...);
testWidgets('own: Chef öffnet Annas Tisch', ...);
testWidgets('own: freier Tisch öffnet für Anna und gehört ihr', ...);
testWidgets('own: im Plan und bei einer Bestellung an der Theke gilt dasselbe', ...);
testWidgets('own: "Küchenbon fehlt" zeigt auch fremde Bestellungen; "Drucken" geht, keine Bestellung öffnet sich', ...);
testWidgets('own: "Tisch wechseln" bietet nur freie Tische an (kein Weg in einen fremden Tisch)', ...);
testWidgets('own: die zuständige Person gibt es nicht mehr: Anna öffnet den Tisch', ...);
testWidgets('all: alles wie in 1.15.0', ...);
```

- [ ] **Step 2 bis 4** wie oben; dazu `test/features/register_kind_settings_test.dart test/features/room_settings_test.dart test/features/tables_screen_test.dart test/features/tables_rooms_test.dart test/features/floor_plan_test.dart` (Stelle E rot ohne Nikos Ja).
- [ ] **Step 5: Commit** `Stufe 4a Task 5: Karte Mitarbeiter, nur eigene Tische`.

### Task 6: Filter "Alle" und "Meine"

Spec 5.1.

**Files:**
- Create: `app/lib/features/orders/tables_filter.dart`, `app/test/features/tables_filter_test.dart`, `app/test/golden/tables_filter_golden_test.dart`
- Modify: `tables_screen.dart`, `floor_plan.dart`, `room_tabs.dart`

Regeln: `tables-filter` mit `tables-filter-all` und `tables-filter-mine` steht in der Zeile der Raumtasten am Ende (ohne Räume: in der Zeile über den Kacheln), nur wenn offene Bestellungen mindestens zwei verschiedene `ownerId` haben. Der gewählte Filter ist ein Provider, der auf "Alle" fällt, wenn sich die angemeldete Person ändert. Bei "Meine": fremde besetzte Tische und fremde Bestellungen an der Theke mit Deckkraft 0,4 (Kachel, Plan, Theken-Kachel); ihre Tippfläche bleibt. Die kleine Zahl an der Raumtaste zählt bei "Meine" nur die eigenen. Verschwindet die zweite Person (letzter fremder Tisch bezahlt), verschwinden die Tasten und nichts ist abgeblendet. Neue Bilder: `tische_meine_hell`, `tische_meine_klein`, `tischplan_meine_hell`, `tische_meine_arabisch`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('nur Tische einer Person offen: keine Tasten; zwei Personen: Tasten da, "Alle" gewählt', ...);
testWidgets('"Meine": fremde Tische abgeblendet, eigene und freie nicht; ein Tipp auf einen fremden öffnet (bei all)', ...);
testWidgets('anderer meldet sich an: wieder "Alle"', ...);
testWidgets('die Zahl an der Raumtaste zählt bei "Meine" nur die eigenen', ...);
testWidgets('1024 x 600, Schrift 1,3, sechs Räume, Arabisch: die Tasten sind ganz im Bild oder die Zeile rollt', ...);
```

- [ ] **Step 2 bis 4** wie oben; dazu `test/features/tables_rooms_test.dart test/features/floor_plan_test.dart test/features/tables_kitchen_missing_test.dart` und die Bild-Tests der Übersicht ohne `--update-goldens` (kein vorhandenes Bild darf sich ändern: in den vorhandenen Bildern gehören alle Tische einer Person; wenn doch eines rot wird: nicht anfassen, listen).
- [ ] **Step 5: Commit** `Stufe 4a Task 6: Filter Alle und Meine`.

### Task 7: Abmelden nach dem Bonieren

Spec 5.4.

**Files:**
- Create: `app/lib/features/login/auto_logout.dart`, `app/test/features/auto_logout_test.dart`
- Modify: `features/kassa/kassa_screen.dart` (an genau einer Stelle: im Weg "Bestellen" einer Bestellung, nach gelungenem `placeRound` und nach `_leaveOrder()`; nicht im Weg "Sofort kassieren" und nicht beim Zurückgehen), `features/orders/restaurant_kassa.dart` (an genau einer Stelle: in `_payNext`, wenn die Kassa nach dem Kassieren zur Übersicht geht)

**Interfaces (Produces):**

```dart
/// Meldet ab, wenn settings.logoutAfterOrder an ist und die Art der Kassa Restaurant. Sonst nichts.
void logoutAfterOrderIfSet(WidgetRef ref);
```

Regeln: Abmelden heißt `sessionProvider.notifier.logout()`; die Kassa zeigt die PIN-Eingabe, nach der Anmeldung die Tischübersicht. Der Küchenbon druckt wie in 1.15.0 im Hintergrund (`unawaited`), auch wenn inzwischen die PIN-Eingabe steht; scheitert er, zeigt die Übersicht nach der Anmeldung "Küchenbon fehlt". Nicht abgemeldet wird, wenn `placeRound` wirft ("Neu" bleibt, die Meldung steht), bei unklarer oder abgelehnter Kartenzahlung, solange an der Bestellung noch etwas offen ist und die Kassa in der Bestellung bleibt, bei "Zwischenrechnung", "Tisch wechseln", Übergeben, Zurückgehen. Nach "Bestellen" gibt es wie in 1.15.0 keine Meldung.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Schalter aus: nach "Bestellen" bleibt Anna angemeldet (wie 1.15.0)', ...);
testWidgets('Schalter an: nach "Bestellen" steht die PIN-Eingabe; die Runde ist gespeichert, der Küchenbon gedruckt', ...);
testWidgets('an: Küchenbon scheitert: die PIN-Eingabe steht trotzdem; nach der Anmeldung zeigt die Übersicht "Küchenbon fehlt"', ...);
testWidgets('an: placeRound wirft: keine PIN-Eingabe, "Neu" ist noch da', ...);
testWidgets('an: zurück ohne "Bestellen": keine PIN-Eingabe', ...);
testWidgets('an: ganz bezahlt: nach dem Schließen des Rückgelds steht die PIN-Eingabe', ...);
testWidgets('an: zum Teil bezahlt und zurück in die Bestellung: keine PIN-Eingabe', ...);
testWidgets('an: Kartenzahlung unklar: keine PIN-Eingabe', ...);
testWidgets('an: nach der Anmeldung des Chefs steht die Tischübersicht, nicht Annas Bestellung', ...);
testWidgets('an, aber Imbiss: nie abgemeldet', ...);
```

- [ ] **Step 2 bis 4** wie oben; dazu `test/features/order_screen_test.dart test/features/order_pay_test.dart test/features/order_evening_test.dart test/features/login_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4a Task 7: Abmelden nach dem Bonieren`.

### Task 8: Abrechnung rechnen

Spec 5.5.

**Files:**
- Create: `app/lib/domain/staff_settlement.dart`, `app/lib/data/settlement_repository.dart`, `app/test/domain/staff_settlement_test.dart`, `app/test/data/settlement_repository_test.dart`, `app/test/data/settlement_random_test.dart`
- Modify: `app/lib/data/providers.dart` (`settlementRepositoryProvider`)

**Interfaces (Produces):**

```dart
// domain/staff_settlement.dart
class StaffSettlement {
  final String staffId; final String staffName;
  final int receiptCount;            // ReceiptTally.count
  final int cashCents, cardCents, voucherCents;   // cashCents, cardCents, voucherPaidCents
  int get totalCents;                // Summe der drei
  final int cardTipCents;            // aus tipsByStaff des ganzen Tages, nach staffId
  final int voidCount, voidedCents;
  final int openCount, openCents;    // offene Bestellungen der Person (ownerId), Summe von openCents
}
/// Bar, oder Bar minus Trinkgeld über Karte (bei [tipPayoutCash]), nie unter 0.
int settlementCashDue(StaffSettlement s, {required bool tipPayoutCash});
/// Was der Person noch zusteht, wenn das Trinkgeld höher ist als Bar; sonst 0.
int settlementTipStillOwed(StaffSettlement s, {required bool tipPayoutCash});
// data/settlement_repository.dart
class SettlementRepository {
  /// Alle Personen mit Bons, Trinkgeld oder offenen Bestellungen im offenen Geschäftstag, nach Name. Kein offener Tag: leer.
  Future<List<StaffSettlement>> today();
  /// Die Abrechnung einer Person; ohne Bons eine mit lauter Nullen und [name].
  Future<StaffSettlement> of(String staffId, {required String name});
}
```

Regeln:
- Bons des offenen Geschäftstags mit `kind` sale oder voided (wie `DayRepository._summarize`). Person eines Bons: bei sale `receipt.staffId`; bei voided die `staffId` des Bons, auf den `voidsReceiptId` zeigt (auch wenn der an einem früheren Tag liegt); fehlt der, die `staffId` des Stornos.
- Je Person ein `ReceiptTally` mit `add(r, payments, lines)` für ihre Bons. `ReceiptTally` wird nicht geändert.
- Name der Person: der Name am spätesten ihrer Bons; ohne Bon der Name der offenen Bestellung oder aus `tipsByStaff`.
- `cardTipCents` kommt aus einem `ReceiptTally` über alle Bons des Tages (`tipsByStaff`), damit die Zahl mit dem Tagesabschluss übereinstimmt.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// staff_settlement_test.dart
test('settlementCashDue: aus = Bar; an = Bar minus Trinkgeld; nie unter 0, dann settlementTipStillOwed = der Rest', ...);
// settlement_repository_test.dart
test('Anna: zwei Bons bar, einer Karte mit Trinkgeld, einer gemischt: Zahlen je Zahlungsart', ...);
test('Chef storniert Annas Bon: es zieht bei Anna ab, voidCount 1 bei Anna, beim Chef nichts', ...);
test('Storno heute für einen Bon von gestern zählt heute bei der Person des alten Bons', ...);
test('Gutschein verkauft bar, Gutschein eingelöst, Pfand zurück bar: wie im Tagesabschluss', ...);
test('offene Tische: Anzahl und Summe nach owner, nicht nach opened_by', ...);
test('Person ohne Bons, aber mit offenem Tisch steht in today()', ...);
test('kein offener Tag: today() ist leer, of() lauter Nullen', ...);
test('eine gelöschte Person mit Bons steht weiter mit ihrem Namen da', ...);
// settlement_random_test.dart (Samen fest, 200 Tage)
test('Summe aller Personen = Tagesabschluss: count, cashCents, cardCents, voucherPaidCents, cardTipCents, voidCount, voidedCents', ...);
```

- [ ] **Step 2 bis 4** wie oben; dazu `test/data/day_repository_test.dart test/data/receipt_random_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4a Task 8: Abrechnung je Person rechnen`.

### Task 9: Blatt "Abrechnung", "Meine Abrechnung", "Mitarbeiter heute"

Spec 5.2 (Alle übergeben), 5.5.

**Files:**
- Create: `app/lib/features/close/settlement_sheet.dart`, `app/lib/features/close/staff_today_card.dart`, `app/test/features/settlement_sheet_test.dart`, `app/test/golden/settlement_golden_test.dart`
- Modify: `features/bons/bons_screen.dart`, `features/close/close_screen.dart`, `l10n/app_*.arb`

Regeln:
- `bons-my-settlement` ("Meine Abrechnung") steht im Kopf von "Bons" am Ende der Zeile mit den Filtern, nur bei "Restaurant". Passt sie bei 1024 x 600 mit Schrift 1,3 nicht in die Zeile, steht sie in einer eigenen Zeile darüber (Muster: "Allergenliste drucken" in `items_screen.dart`).
- `settlement-sheet` als hohes Blatt (`showKassaSheet(tall: true)` aus `ui/language_picker.dart`): Kopf "Abrechnung", Name, Geschäftstag. Zeilen wie Spec 5.5 mit den Schlüsseln `settlement-receipts`, `-cash`, `-card`, `-voucher`, `-total`, `-tip`, `-voided` (nur bei voidCount > 0), `-open` (nur bei openCount > 0, mit Taste `settlement-hand-over-all`), `settlement-cash-due` (groß), und bei `settlementTipStillOwed > 0` darunter `settlement-tip-owed` ("Du bekommst noch 3,20 € Trinkgeld."; für den Chef, der eine fremde Abrechnung ansieht: "Anna bekommt noch 3,20 € Trinkgeld."). Beträge mit Tabellenziffern, rechtsbündig. Lädt das Blatt, stehen Platzhalter in der Form der Zeilen.
- "Alle übergeben" öffnet die Namen (dieselbe Liste wie `hand-over-sheet`, als Blatt), ein Tipp ruft `handOverAll`, das Blatt "Abrechnung" rechnet neu, Meldung `handOverAllDone(count, to)` ("3 Tische gehören jetzt Chef.") mit "Rückgängig" (`handBack` für alle); bei `skippedLocked > 0` der Zusatz `handOverAllSkipped(n)` ("1 nicht: Kartenzahlung offen.").
- `close-staff-card` ("Mitarbeiter heute") im Abschluss über der Karte mit den offenen Bestellungen, nur bei "Restaurant", nur für den Chef, nur wenn `today()` mindestens eine andere Person als den angemeldeten Chef enthält (Spec 5.5; so sieht der Chef auch die Abrechnung, wenn nur eine Kellnerin kassiert hat). Je Person eine Zeile `close-staff-<id>` mit Name und "Zusammen"; ein Tipp öffnet das Blatt für diese Person.
- Neue Bilder: `abrechnung_blatt_hell`, `_dunkel`, `_klein`, `_arabisch`, `abrechnung_blatt_trinkgeld_offen_hell`, `abschluss_mitarbeiter_heute_hell`, `bons_meine_abrechnung_hell`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('"Meine Abrechnung" bei Restaurant da, bei Imbiss nicht', ...);
testWidgets('Anna sieht ihre Zahlen; "Bar abzugeben" = Bar (Schalter aus)', ...);
testWidgets('Schalter an: "Bar abzugeben" = Bar minus Trinkgeld; höheres Trinkgeld: 0,00 € und der Satz darunter', ...);
testWidgets('ohne Storno keine Zeile "Storniert"; ohne offene Tische keine Zeile "Noch offen"', ...);
testWidgets('"Alle übergeben" an den Chef: die Zeile verschwindet, die Meldung nennt 3 Tische; "Rückgängig" gibt alle zurück', ...);
testWidgets('Chef: Karte "Mitarbeiter heute" mit Anna und Chef; Tipp auf Anna zeigt Annas Blatt', ...);
testWidgets('Mitarbeiter sieht die Karte nicht und kommt nicht in eine fremde Abrechnung', ...);
testWidgets('nur der Chef selbst hat Bons: keine Karte; nur Anna hat Bons: Karte mit Anna', ...);
testWidgets('1024 x 600, Schrift 1,3, Arabisch: alle Zeilen erreichbar, "Bar abzugeben" bleibt sichtbar', ...);
```

- [ ] **Step 2 bis 4** wie oben; dazu `test/features/bons_test.dart test/features/bons_orders_test.dart test/features/close_test.dart test/features/close_orders_test.dart` (Stelle F rot ohne Nikos Ja).
- [ ] **Step 5: Commit** `Stufe 4a Task 9: Blatt Abrechnung, Meine Abrechnung, Mitarbeiter heute`.

### Task 10: Abrechnung drucken

Spec 5.5.

**Files:**
- Create: `app/lib/domain/settlement_layout.dart`, `app/lib/features/close/settlement_print.dart`, `app/test/domain/settlement_layout_test.dart`, `app/test/features/settlement_print_test.dart`
- Modify: `settlement_sheet.dart`

**Interfaces (Produces):**

```dart
/// Betrieb, "Abrechnung", Name, Geschäftstag, "Gedruckt: <Datum Uhrzeit>", die Zeilen, "Bar abzugeben" hervorgehoben,
/// am Ende "Kein Beleg." Deutsch. [columns] 32 oder 42 wie die Berichte.
List<PrintOp> layoutSettlement(StaffSettlement s, {required BusinessInfo business, required String dayLabel,
    required DateTime printedAt, required bool tipPayoutCash, required int columns});
```

Regeln: Taste `settlement-print` unten im Blatt, sichtbar unter derselben Bedingung wie die Taste "Allergenliste drucken". Ablauf, Sperre während des Drucks, Hinweis bei Scheitern (`settlement-print-failed`) und Meldung nach dem Druck (`settlementPrinted`, "Abrechnung gedruckt.", `settlement-printed-toast`) nach dem Muster von `features/items/allergen_print.dart`. Gedruckt wird mit dem vorhandenen Aufruf, den die Allergenliste nutzt (`receiptPrinterProvider`, `printRaster`). Nichts kommt unter "Bons", nichts wird signiert, nichts gespeichert.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('layoutSettlement: Zeilen in der Reihenfolge der Spec, Beträge rechtsbündig bei 32 und 42 Spalten', ...);
test('ohne Storno und ohne offene Tische fehlen die zwei Zeilen; "Kein Beleg." steht am Ende', ...);
test('tipPayoutCash an: die Zeile "Bar abzugeben" zeigt Bar minus Trinkgeld', ...);
testWidgets('"Drucken" schickt genau layoutSettlement an den Drucker; danach "Abrechnung gedruckt."', ...);
testWidgets('Druck scheitert: Hinweis, keine Meldung; noch ein Tipp druckt', ...);
testWidgets('ohne Bondrucker keine Taste', ...);
testWidgets('nach dem Druck gibt es keinen neuen Bon und keinen Eintrag in "noch zu senden"', ...);
```

- [ ] **Step 2 bis 4** wie oben; dazu `test/features/allergen_print_test.dart test/features/report_print_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4a Task 10: Abrechnung drucken`.

### Task 11: Abläufe im Ganzen

Nur Tests; findet einer einen Fehler, wird er in der Datei behoben, die ihn verursacht, mit Test.

**Files:** Create `app/test/features/stufe_4a_evening_test.dart`, `app/test/features/hand_over_crash_test.dart`

```dart
testWidgets('ein Abend: Anna und Chef öffnen Tische, Anna übergibt Tisch 3, Rückgängig, übergibt wieder, Chef kassiert Tisch 3 bar, Anna kassiert Tisch 7 mit Karte und Trinkgeld, Chef storniert Annas Bon; beide Abrechnungen; Summe = Tagesabschluss', ...);
testWidgets('derselbe Abend mit "Nur wer zuständig ist" und "Nach jeder Bestellung abmelden"', ...);
testWidgets('Absturz zwischen handOver und der Meldung: nach dem Neustart gehört der Tisch der neuen Person, das Protokoll ist lückenlos', ...);
testWidgets('Absturz nach dem Kassieren vor dem Abmelden: nach dem Neustart fragt die Kassa nach der PIN (wie immer), nichts ist doppelt', ...);
testWidgets('Tagesabschluss mit Tischen von Anna offen: der vorhandene Hinweis steht, "Mitarbeiter heute" zeigt Annas offene Tische', ...);
```

- [ ] Schreiben, laufen lassen, Commit `Stufe 4a Task 11: Abläufe im Ganzen`.

### Task 12: Fünf Sprachen, zwei Größen

**Files:** Create `app/test/features/l10n_stufe_4a_test.dart` (Muster `l10n_stufe_3b_test.dart`, `checkScreen` aus `test/support/l10n_check.dart`).

Jeder neue Bildschirm und jedes neue Blatt (Karte "Mitarbeiter", Blatt "Übergeben", "Mehr" mit der neuen Zeile, Übersicht mit Filter und mit dem Hinweis "gehört", Blatt "Abrechnung" in allen Zuständen, Karte "Mitarbeiter heute", "Bons" mit der Taste) in de, en, zh, tr, ar bei 1280 x 800 und bei 1024 x 600 mit Schrift 1,3: kein Überlauf, kein abgeschnittener Text, jede Tippfläche mindestens 48 dp. Was scheitert, wird in der Datei behoben, die es verursacht.

- [ ] Schreiben, laufen lassen, beheben, Commit `Stufe 4a Task 12: fünf Sprachen, zwei Größen`.

### Task 13: Version, Prüfliste, Nachträge

**Files:** Modify `app/pubspec.yaml` (`version: 1.16.0+18`), `app/lib/core/app_info.dart`, `PRODUCT.md`, die Spec (Abschnitt 10 "Nachträge aus dem Bau": was festgelegt wurde, was rot ist und auf Nikos Ja wartet, was offen ist). Create `docs/testen/stufe-4a-pruefliste.md`.

Die Prüfliste ist für Niko am Tablet, in einfachen Worten, mit Teilen: A ohne Einstellung (alles wie vorher, was neu zu sehen ist), B Tisch übergeben, C nur eigene Tische, D Filter, E Abmelden nach dem Bonieren, F Abrechnung, G Drucken, H Imbiss (nichts neu), I Abschluss. **Jeder Schritt wird gegen den Code oder einen Test geprüft, bevor er in der Liste steht**; der Bericht enthält die Tabelle (Schritt, geprüft gegen, Ergebnis). Stelle C ist rot ohne Nikos Ja.

- [ ] Schreiben, prüfen, Commit `Stufe 4a Task 13: Version 1.16.0, Prüfliste, Nachträge`.

### Task 14: Alte Stellen nachziehen (nur mit Nikos Ja)

Nur wenn der Auftrag sagt "Nikos Ja liegt vor" und für welche Stellen. Dann genau die Stellen A, B, C, E, F, G und die im Bau gelisteten weiteren alten Stellen ändern, jedes neue Bild ansehen, jede Änderung in `old-tests.md` (Datei, Zeile oder Bild, alter Wert, neuer Wert). Kein Betrag, kein schwächerer Test.

- [ ] Ändern, ganze Suiten auf GitHub grün, Commit `Stufe 4a Task 14: alte Tests und Bilder für 1.16.0`.
