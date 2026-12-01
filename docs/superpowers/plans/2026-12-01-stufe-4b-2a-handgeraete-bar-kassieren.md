# Stufe 4b-2a: Handgeräte kassieren bar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ein Kellner kassiert am Tisch bar mit dem Handgerät: alles oder getrennt, mit Gegeben und Rückgeld. Der Bon entsteht an der Hauptkassa (Nummer, Signatur, Protokoll). Der Gast bekommt den Beleg als QR-Code am Handgerät oder gedruckt an der Kassa. "Meine Abrechnung" gibt es am Handgerät. Davor werden die Punkte aus der Schlussprüfung von 4b-1 behoben (Störer im WLAN). Wer kein Handgerät verbindet oder am Handgerät nur bestellt, arbeitet wie in 1.17.0.

**Architecture:** Wie in 4b-1: eine Wahrheit, die Datenbank der Hauptkassa. `CommandRunner` bekommt neue Aufträge. "Bar kassieren" prüft und ruft in seiner Transaktion `ReceiptRepository.finalizeCashSale` mit `Cart.forOrder`; Bon und gemerkte Antwort entstehen zusammen. Nach der Transaktion stößt `SaleService` Druck und Versand an, ohne Lade und ohne die Uhr der Kassa; stattdessen wacht die Kassa 20 Sekunden auf ein Zeichen des Handgeräts. Am Handgerät hält ein Dienst ohne Bildschirm (`HandheldPayments`) jede abgeschickte Zahlung fest (neue Tabelle `handheld_payments`), fragt im Zweifel nach und schickt nie von selbst neu. Die Bildschirme sind neu und hochkant. Der Server ändert sich nicht.

**Tech Stack:** Flutter (flutter_riverpod 3, drift, `package:material_ui`, gen-l10n), `dart:io`, die Teile aus 4b-1 unter `app/lib/remote/` und `app/lib/features/handheld/`.

**Spec:** `docs/superpowers/specs/2026-12-01-stufe-4b-2-handgeraete-kassieren-design.md` (Abschnitte 1 bis 5, 7 bis 9; Abschnitt 6 ist 4b-2b und wird hier nicht gebaut). Dazu gilt die Spec von 4b-1 weiter (`2026-11-30-stufe-4b-handgeraete-bestellen-design.md`, besonders 5.5 und 11). Wer eine Aufgabe umsetzt, liest den genannten Abschnitt mit.

## Global Constraints

- Zweig `claude/project-thread-jyl5f5`. Kein PR. Unteragenten rollen nichts aus, laden nichts hoch und bauen keine Installationsdatei.
- Plan und alle Doku auf Deutsch mit einfachen Worten. Namen im Code englisch. Texte an der Kassa deutsch mit österreichischen Begriffen (bonieren, Bon, Storno, Kassa).
- Jeder neue Text steht in allen fünf ARB-Dateien, Schlüssel englisch in lowerCamelCase mit Bereich vorn (`handheldPay…`, `handheldPaid…`, `handheldSettlement…`, `handheldCard…`). Nach jeder Änderung an den ARB-Dateien: `~/flutter/bin/flutter gen-l10n` und `~/flutter/bin/dart run tool/l10n_review.dart`; die Listen in `docs/uebersetzungen/*.md` gehören in denselben Commit. Jede Übersetzung, bei der das Wort unsicher ist, kommt in `tool/l10n_review.dart` unter "Unsicher". Wo es das Wort an der Kassa schon gibt, gilt der vorhandene ARB-Schlüssel und kein neuer: "Zahlen" (`orderPay`), "Alles" und "Getrennt" (`orderPayAll`, `orderPaySplit` mit ihren Hinweisen), "Fertig" (`orderPayDone`), "Meine Abrechnung" (`settlementMine`) und alle Zeilen der Abrechnung, "Passend", "Gegeben", "Rückgeld", "Bon drucken", "Drucken", "Tisch", "Theke".
- Neue Wörter (de = en, zh, tr, ar). Bezahlt = Paid, 已付款, Ödendi, تم الدفع. Wird gebucht … = Booking …, 正在入账…, Kaydediliyor …, جارٍ التسجيل …. Karte bitte an der Kassa. = Card at the register, please. 刷卡请到收银机。 Kart lütfen kasada. البطاقة عند الكاشير من فضلك. Bitte an der Kassa kassieren. = Please take payment at the register. 请在收银机收款。 Lütfen kasada tahsil edin. الرجاء التحصيل عند الكاشير. Der Bon wird an der Kassa gedruckt. = The receipt is printing at the register. 小票正在收银机打印。 Fiş kasada yazdırılıyor. تتم طباعة الإيصال عند الكاشير. Neu laden = Reload, 重新加载, Yenile, إعادة التحميل. Beleg zeigen = Show receipt, 显示小票, Fişi göster, عرض الإيصال.
- Tests zuerst (TDD). **"Vorhanden"** heißt: Den Test oder das Bild gibt es schon in 1.17.0 (Commit `0cee8e8`). Kein vorhandener Test verliert eine Erwartung. Vorhandene Erwartungen und Bilder ändern sich nur an den Stellen, die dieser Abschnitt beim Namen nennt, **und nur, wenn Nikos Ja für 1.18.0 dazu vorliegt** (steht im Auftrag der Aufgabe). Ohne Ja: nicht ändern, rot lassen, in `old-tests.md` neben dem Bericht unter "genannt, ohne Ja" listen; Task 16 holt sie nach. Braucht ein vorhandener Test eine Änderung, die hier nicht genannt ist: nicht ändern, rot lassen, unter "nicht genannt" listen. Nie eine Erwartung über einen Betrag ändern, nie einen Test schwächen. Die genannten Stellen:
  - **A (Task 3):** in `app/test/data/migration_test.dart` und `migration_v6_test.dart` bis `migration_v14_test.dart` die erwartete Endversion (14 wird 15) und die Vergleiche mit einer frischen Installation (die neue Tabelle `handheld_payments` wie in 1.17.0 die Tabellen von Schritt 14).
  - **B (Task 10):** vorhandene Tests und Bilder der Bestellung am Handgerät, in denen "Neu" leer ist und an der Bestellung etwas offen ist: Dort steht jetzt "Zahlen" (`hh-pay`) statt der gesperrten Taste "Bestellen" (`hh-place`).
  - **H (Task 13):** vorhandene Bilder und Tests des Bildschirms "Tische" am Handgerät, die den Kopf zeigen oder prüfen (der Name wird zur Taste `hh-me`).
  - **C (Task 15):** die Bilder `einstellungen_server_*` (Versionszeile).
  - **S (Task 16):** Bilder des ersten Bildschirms am Telefon, auf denen die Taste `setup-demo` liegt (48 dp wird 56 dp).
  - **N (Task 16):** in `app/test/data/migration_v13_test.dart` die Namen der zwei Tests, die noch "13" sagen (nur die Namen).
  - **R (Task 16):** in `app/test/remote/hub_test.dart` der Test "eine aufgezeichnete Begrüßung trennt die lebende Verbindung des echten Geräts nicht": Er erwartet auf jede wiederholte Begrüßung eine Antwort; nach Spec 5.8 Punkt 3 kommt keine (0 statt 1). Dass die lebende Verbindung bleibt, wird weiter geprüft.
  - **Z (Task 16):** in `app/test/remote/hub_test.dart`, `hub_listener_test.dart` und `finder_test.dart` die vorhandenen Tests, die auf echte Zeit warten: Sie bekommen die gestellte Uhr (`fakeAsync` oder die Zeitquelle aus Task 1). Nur die Art des Wartens ändert sich, keine Erwartung.
- **Lehre aus 4a:** Nach jeder Aufgabe mit einer sichtbaren Änderung laufen auch die vorhandenen Bild-Tests desselben Bildschirms einmal, nicht nur die neuen. Was dabei rot wird, steht in `old-tests.md`.
- **HARD STOP:** Lehnt die Sitzung einen Befehl oder eine Änderung ab, wird nichts umgangen: nicht derselbe Schritt auf anderem Weg, kein anderer Dateiname, kein anderes Werkzeug, kein Weiterreichen an einen anderen Agenten. Die Aufgabe endet mit `BLOCKED` und dem Wortlaut der Ablehnung. `.claude/settings.json` wird nie angefasst. `app/test/golden/failures/` wird nie geleert. Nichts wird gelöscht außer Dateien, die die Aufgabe selbst angelegt hat. Kein `dart format`. Außerhalb des Repos liest eine Aufgabe nur Dateien, die ihr Auftrag einzeln beim Namen nennt.
- **Ohne Handgerät nichts anders, und Bestellen wie in 1.17.0.** Solange die Tabelle `handhelds` leer ist, ist kein Bon, kein Küchenbon, kein Bericht, kein Eintrag im Protokoll und kein Bildschirm der Kassa anders als in 1.17.0. Ein Verkauf an der Kassa selbst (bar, Karte, Gutschein, getrennt) ist in jedem Fall Byte für Byte wie in 1.17.0, auch während Handgeräte kassieren: derselbe Bon, derselbe Druck, dieselbe Lade, dieselbe Uhr von drei Sekunden. `test/features/stufe_4b2_off_test.dart` (Task 3) und alle `stufe_*_off_test.dart` bleiben in jeder Aufgabe grün.
- **Alte Aufrufe bleiben.** Jede Methode von `OrderRepository`, `ReceiptRepository`, `SaleService`, `SettingsRepository`, `DayRepository`, `SettlementRepository`, `CommandRunner`, `HandheldHub`, `HandheldClient`, `HandheldDrafts` und `CartController` aus 1.17.0 behält ihre Signatur (vorhandene Tests rufen sie und erben von ihnen). Neues ist eine neue Methode mit neuem Namen oder ein neuer benannter Parameter mit Vorgabe. `RegisterSettings` bekommt kein neues Feld.
- **Feste Regeln für Geld**, im Code geprüft und getestet (Spec 5.3, 5.4): Nur die Hauptkassa schreibt Bons. Jeder Auftrag wird höchstens einmal ausgeführt; derselbe Auftrag bekommt dieselbe Antwort; dieselbe Kennung eines Bons schreibt nie zwei Bons. Das Handgerät schickt eine Zahlung nie von selbst noch einmal. Die Summe rechnet nur die Kassa; weicht die Summe des Handgeräts ab, bucht die Kassa nichts. Wer den Tisch nicht öffnen darf, kassiert ihn nicht; das prüft die Kassa bei jedem Auftrag selbst. Bei einer Zahlung vom Handgerät geht die Lade nie auf.
- **Kein Bon ohne Beleg:** Jeder Bon vom Handgerät wird entweder gedruckt, oder "digital" ist für ihn festgehalten, oder die Kassa hat keinen Bondrucker und keinen Server (dann wie an der Kassa selbst).
- **Sicherheit:** wie in 4b-1 (kein Schlüssel, keine PIN in Datenbank, Protokoll, Test). Ohne gültigen Schlüssel schickt die Kassa kein Byte zurück.
- `app/lib/rksv/` und `server/` werden nicht angefasst. Die Form des Bons ändert sich nicht. Kein Betrag wird neu gerechnet. `shared/fixtures` ändert sich nicht.
- Datenbank am Tablet: Version 14 wird 15, mit Test auf einer Datenbank aus 1.17.0 (`test/data/fixtures/kassa_v14.sqlite`, Task 3 legt sie zuerst an). Version: App `1.18.0+20` (Task 15, nur mit Nikos Ja).
- Nur Tippen: kein neues Textfeld (`test/no_text_field_test.dart` bleibt grün). Am Handgerät jede Tippfläche mindestens 56 dp. Farben und Maße nur aus `KassaTokens`/`KassaColors`. Bildschirme des Handgeräts gehen hochkant ab 360 x 640 dp, hell und dunkel, bei Schrift 1,3 und von rechts nach links; die Haupttaste ist immer sichtbar; Beträge stehen in Ziffern gleicher Breite und werden nie abgeschnitten.
- Neue Bild-Tests nutzen `testWidgets` oder `expectGoldenImage`. Neue Bilder entstehen nur für eigene neue Tests, mit `--update-goldens` und dem Pfad der eigenen neuen Testdatei.
- Tests laufen so: einzelne Dateien mit `cd app && ~/flutter/bin/flutter test <pfad>`. Die ganze Suite läuft auf GitHub nach einem Push. Vor dem Commit: alle Testdateien suchen, die eine geänderte Funktion aufrufen (`grep -rl`), und jede einmal laufen lassen. Neue Tests warten nie auf echte Zeit, wenn es mit gestellter Uhr geht (`fakeAsync`).
- Nach Änderungen an `database.dart`: `~/flutter/bin/dart run build_runner build`; die erzeugten Dateien unter `app/drift_schemas/` und `app/test/data/generated_migrations/` gehören in den Commit. `flutter analyze` ohne Befund vor jedem Commit.
- Commit-Nachrichten deutsch, Form `Stufe 4b-2a Task N: <was>`, mit den zwei Zeilen `Co-Authored-By` und `Claude-Session`, die der Auftrag nennt.
- Das Repo ist öffentlich: keine Schlüssel, keine Server-Adresse, keine echten Umsätze, keine echten Firmen. Adressen in Tests sind `127.0.0.1` oder aus `192.0.2.0/24`.

## Review Focus

1. **Die App am Handgerät wird beendet, nachdem "Bar abschließen" getippt wurde und bevor die Antwort da ist.** Nach dem Start ist die Zahlung weiter "im Zweifel", klärt sich durch Nachfragen, und das Rückgeld steht wieder da. Nie doppelt gebucht, nie verloren (Tests in Task 8 und 12).
2. **Kassa und Handgerät kassieren dieselben Stück im selben Augenblick**, oder zwei Handgeräte. Genau ein Bon je Stück; der andere bekommt "Der Tisch hat sich geändert." (Tests in Task 5 und 9).
3. **Die Signaturkarte fällt aus oder fehlt**, während ein Handgerät kassiert. Der Bon entsteht wie an der Kassa mit dem Vermerk zum Ausfall; das Handgerät bekommt "bezahlt" (Test in Task 5).
4. **Kein Geschäftstag ist offen** (gleich nach dem Tagesabschluss). Die erste Zahlung vom Handgerät öffnet den Tag wie eine Zahlung an der Kassa; während die Lade gezählt wird, wird nichts gebucht (Tests in Task 5 und 7).
5. **Die Verbindung reißt gleich nach dem Buchen**, bei "Digital, Druck auf Wunsch". Das Handgerät kann weder "Code gezeigt" melden noch drucken lassen. Nach 20 Sekunden druckt die Kassa den Bon (Test in Task 6).

---

## File Structure

Neu (`app/lib/`):

| Datei | Aufgabe der Datei |
| --- | --- |
| `data/handheld_payment_repository.dart` | Tabelle `handheld_payments` am Handgerät |
| `features/handheld/handheld_payments.dart` | Das Handgerät: Zahlung senden, im Zweifel nachfragen, festhalten |
| `features/handheld/handheld_pay_choice.dart` | "Alles" oder "Getrennt" |
| `features/handheld/handheld_split_screen.dart` | "Getrennt" |
| `features/handheld/handheld_cash_screen.dart` | "Bar" |
| `features/handheld/handheld_paid_screen.dart` | "Bezahlt" mit Beleg |
| `features/handheld/handheld_paid_line.dart` | Die Zeile "Tisch 5: bezahlt. Rückgeld …" über den Tischen |
| `features/handheld/handheld_settlement_screen.dart` | "Meine Abrechnung" |
| `tool/make_kassa_v14_fixture.dart` (unter `app/`) | Erzeugt die Datenbank aus 1.17.0 für den Test des Schritts |

Geändert: `data/database.dart` (Stand 15), `remote/command.dart` (die neuen Aufträge stehen hier, damit `RemoteCommand` versiegelt bleibt), `remote/command_runner.dart`, `remote/finder.dart`, `remote/hub.dart`, `remote/hub_listener.dart`, `remote/secure_link.dart`, `remote/client.dart`, `remote/remote_providers.dart`, `features/kassa/sale_service.dart` (neue Methoden: was die Kassa nach einem Bon vom Handgerät tut, also Beleg planen, ausgeben, wachen), `features/close/close_screen.dart` (meldet, dass die Lade gezählt wird), `features/settings/handheld_section.dart`, `features/handheld/handheld_order_bar.dart`, `handheld_order_screen.dart`, `handheld_tables_screen.dart`, `handheld_home.dart`, `handheld_commands.dart`, `handheld_drafts.dart`, `handheld_scan_screen.dart`, `features/setup/setup_screen.dart`, `l10n/app_*.arb`.

---

### Task 1: Schutz im WLAN

Spec 5.8 Punkte 1 bis 3. Hintergrund (aus der Schlussprüfung von 4b-1): Die Suche der Kassa (`FinderResponder`, `finder.dart`) beantwortet beliebig viele Anfragen; jede Anfrage liest einen Schlüssel aus dem geschützten Speicher. Die acht Plätze für Verbindungen, die sich noch nicht ausgewiesen haben (`HubListener._pending`, `maxPendingGreetings`), kann ein Absender allein belegen. Eine aufgezeichnete Begrüßung bekommt eine versiegelte Antwort und löst einen Schreibzugriff aus (`bind`). Fristen für Stille und wartende Verbindungen laufen nach der Wanduhr; springt sie zurück, laufen sie nicht ab.

**Files:**
- Modify: `app/lib/remote/finder.dart`, `app/lib/remote/hub_listener.dart`, `app/lib/remote/hub.dart`, `app/lib/remote/secure_link.dart`
- Test: `app/test/remote/finder_limit_test.dart`, `app/test/remote/hub_listener_limit_test.dart`, `app/test/remote/greeting_replay_test.dart`

**Interfaces:**
- Produces: `const finderAsksPerSecond = 5` (je Absender-Adresse) und `const finderAsksPerSecondTotal = 40` in `finder.dart`; mehr wird ungelesen verworfen, vor `_lookup`. `FinderResponder.bind` bekommt den benannten Parameter `Duration Function()? elapsed` (Vorgabe: eine `Stopwatch`), damit Tests die Zeit stellen.
- Produces: `const maxPendingPerAddress = 2` in `hub_listener.dart`: Von den `maxPendingGreetings` Plätzen bekommt eine Absender-Adresse (`Socket.remoteAddress`) höchstens zwei.
- Die Grenzen je Absender (`finderAsksPerSecond`, `maxPendingPerAddress`) gelten nicht für die Loopback-Adresse: Von dort kommt nur das Gerät selbst, und die vorhandenen Tests und Gerüste verbinden alle über `127.0.0.1`. Die Grenzen über alle (`maxPendingGreetings`, `finderAsksPerSecondTotal`) gelten auch dort. Damit neue Tests einen fremden Absender stellen können, bekommen `HubListener.bind` und `FinderResponder.bind` den benannten Parameter `InternetAddress Function(InternetAddress real)? senderOf` (Vorgabe: die echte Adresse); Tests geben Adressen aus `192.0.2.0/24`.
- Produces: Die Zentrale merkt sich die Zufallswerte der Begrüßungen der letzten 10 Minuten (höchstens 4096, die ältesten fallen heraus). Gemerkt wird nur eine Begrüßung, die die Prüfung mit dem Schlüssel des Geräts bestanden hat (ein Fremder kann den Speicher also nicht füllen). Eine Begrüßung mit einem schon gesehenen Zufallswert bekommt kein Byte, und `bind` wird nicht gerufen. Der Name der Stelle in `secure_link.dart`/`hub.dart` ist frei; ein neuer benannter Parameter an `acceptLink` hat eine Vorgabe.
- Produces: Stille (`hub.dart`) und die Frist wartender Verbindungen messen mit einer Zeitquelle, die nicht springt (`Stopwatch` oder eine eingereichte Funktion `Duration Function() elapsed`), nicht mit `DateTime.now()`. Die PIN-Pause ist nach einem Sprung der Uhr zurück nie länger als `pinPause`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// finder_limit_test.dart
test('sechs Anfragen eines Absenders (192.0.2.1 über senderOf) in einer Sekunde: fünf Antworten, lookup fünfmal gerufen', ...);
test('nach einer Sekunde antwortet die Kassa demselben Absender wieder', ...);
test('100 Anfragen von 20 Absendern in einer Sekunde: höchstens 40 Antworten', ...);
test('ein gekoppeltes Handgerät bekommt seine Antwort, während ein fremder Absender 1000 Anfragen schickt', ...);
// hub_listener_limit_test.dart
test('acht stumme Verbindungen von 192.0.2.1 (über senderOf): die dritte wird sofort geschlossen', ...);
test('acht stumme Verbindungen von 127.0.0.1: alle acht warten, die neunte wird geschlossen (wie in 1.17.0)', ...);
test('zwei stumme Verbindungen eines Absenders belegen zwei Plätze; ein anderer Absender verbindet sich und wird angenommen', ...);
test('die Uhr der Kassa springt eine Stunde zurück: wartende Verbindungen laufen trotzdem nach der Frist ab', ...);
// greeting_replay_test.dart
test('eine aufgezeichnete Begrüßung, noch einmal geschickt: kein Byte zurück, bind nicht gerufen', ...);
test('eine neue Begrüßung desselben Geräts wird angenommen', ...);
test('eine Begrüßung von vor 9 Minuten bleibt abgelehnt; nach 10 Minuten ist sie vergessen', ...);
test('nach 4097 verschiedenen gültigen Begrüßungen ist die erste vergessen, die zweite noch nicht', ...);
test('eine Begrüßung mit falschem Schlüssel wird nicht gemerkt', ...);
test('die Uhr springt zurück: die PIN-Pause dauert höchstens pinPause', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/remote/` ganz und `test/features/handheld/handheld_evening_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 1: Schutz im WLAN (Suche, wartende Verbindungen, wiederholte Begrüßung)`.

### Task 2: Kleine Punkte aus 4b-1

Spec 5.8 Punkte 4 bis 6.

**Files:**
- Modify: `app/lib/remote/remote_providers.dart`, `app/lib/features/settings/handheld_section.dart`, `app/lib/features/handheld/handheld_drafts.dart`, `app/lib/features/handheld/handheld_home.dart`, `app/lib/features/handheld/handheld_scan_screen.dart`, `l10n/app_*.arb`
- Test: `app/test/remote/hub_listen_failure_test.dart`, `app/test/features/handheld/handheld_small_fixes_test.dart`, `app/test/golden/handheld_listen_failure_golden_test.dart`

**Interfaces:**
- Produces: `hubListenErrorProvider` (`Provider<bool>` oder `NotifierProvider<…, bool>` in `remote_providers.dart`): wahr, solange `HubListener.bind` oder die UDP-Suche zuletzt gescheitert ist. `retryHubListen(ref)` versucht es noch einmal.
- Produces: In der Karte `handheld-card` die Zeile `handheld-listen-error` mit dem Satz "Die Kassa kann im WLAN nicht lauschen. Handgeräte verbinden sich gerade nicht." (`handheldCardListenError`) und der Taste `handheld-listen-retry` "Noch einmal versuchen" (vorhandenes Wort).
- Produces: In `HandheldDrafts._resolve` gilt eine offene Frage mit negativem Alter (Uhr zurückgestellt) als alt (wie über sechs Stunden).
- Produces: Wer in `HandheldScanScreen` nach "Neu scannen" ohne Scan zurückgeht, bleibt angemeldet (keine neue PIN), wenn die Verbindung besteht.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('der Anschluss ist belegt: hubListenErrorProvider ist wahr; retryHubListen nach dem Freiwerden: falsch, ein Handgerät verbindet sich', ...);
testWidgets('Karte "Handgeräte": Zeile handheld-listen-error mit dem Satz und der Taste; ein Tipp ruft retry; ohne Fehler keine Zeile', ...);
test('offene Frage, die Uhr des Handgeräts ist seither zwei Stunden zurückgestellt, die Kassa sagt "unbekannt": Satz "Bitte an der Kassa nachsehen …", "Neu" ist frei, Artikel bleiben', ...);
testWidgets('angemeldet, entfernt und wieder zurückgeholt; "Neu scannen" geöffnet und mit "Zurück" verlassen: keine PIN-Eingabe, die Tische stehen da', ...);
// Bilder (neu): Karte "Handgeräte" mit der Zeile, hell und Arabisch
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/settings/` (alles zur Karte "Handgeräte"), `test/features/handheld/`, `test/remote/hub_test.dart`, `test/remote/hub_listener_test.dart` und die vorhandenen Bild-Tests der Karte "Handgeräte".
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 2: Lauschen scheitert sichtbar, Uhr zurückgestellt, "Neu scannen" abgebrochen`.

### Task 3: Daten (Stand 15)

Spec 5.5.

**Files:**
- Create: `app/tool/make_kassa_v14_fixture.dart`, `app/test/data/fixtures/kassa_v14.sqlite`, `app/lib/data/handheld_payment_repository.dart`, `app/test/data/migration_v15_test.dart`, `app/test/data/handheld_payment_repository_test.dart`, `app/test/features/stufe_4b2_off_test.dart`
- Modify: `app/lib/data/database.dart`, `app/lib/data/providers.dart`

**Interfaces:**
- Produces: Tabelle `handheld_payments` (Klasse `HandheldPaymentRows`): `receipt_id` TEXT Primärschlüssel; `command_id` TEXT; `order_id` TEXT; `order_kind` TEXT (`table` oder `counter`); `order_number` INTEGER; `units_json` TEXT; `due_cents` INTEGER; `given_cents` INTEGER; `staff_id` TEXT; `sent_at` DATETIME; `state` TEXT (`sent`, `paid`, `notPaid`, `check`); `answer_json` TEXT nullable.
- Produces (`handheld_payment_repository.dart`):

```dart
enum HandheldPaymentState { sent, paid, notPaid, check }

class HandheldPaymentRecord {
  final String receiptId, commandId, orderId, staffId;
  final OrderKind orderKind;
  final int orderNumber, dueCents, givenCents;
  final List<({String lineId, int quantity})> units;
  final DateTime sentAt;
  final HandheldPaymentState state;
  final Map<String, dynamic>? answer; // die Angaben der Kassa bei paid
}

class HandheldPaymentRepository {
  HandheldPaymentRepository(KassaDatabase db);
  Future<List<HandheldPaymentRecord>> all();              // nach sentAt
  Future<void> insert(HandheldPaymentRecord record);       // state sent; wirft, wenn receiptId schon da ist
  Future<void> setState(String receiptId, HandheldPaymentState state, {Map<String, dynamic>? answer}); // sentAt bleibt
  Future<void> remove(String receiptId);
}
```

- Produces: `handheldPaymentRepositoryProvider` in `providers.dart`.
- Der Schritt 14 → 15 legt nur die Tabelle an, ist wiederholbar und ändert keine Zeile einer anderen Tabelle.

- [ ] **Step 1: Zuerst die Datenbank aus 1.17.0 anlegen.** `make_kassa_v14_fixture.dart` nach dem Muster von `make_kassa_v13_fixture.dart`, am Code von `0cee8e8` erzeugt (dazu `git stash`/`git worktree` ist nicht nötig: Das Werkzeug schreibt das Schema von Stand 14 selbst, wie das vorhandene es für 13 tut). Inhalt: der Inhalt von `kassa_v13.sqlite` nach Schritt 14, dazu zwei Zeilen in `handhelds`, drei in `handheld_commands`, eine in `handheld_drafts`.
- [ ] **Step 2: Tests schreiben, die scheitern**

```dart
// migration_v15_test.dart (nach dem Muster von migration_v14_test.dart)
test('Schritt 15 an kassa_v14.sqlite: die Tabelle handheld_payments ist da und leer; sonst ist jede Zeile jeder Tabelle gleich', ...);
test('Schema nach dem Schritt ist gleich einer frischen Installation (Spalten, Trigger, Indizes)', ...);
test('Schritt 15 ein zweites Mal ändert nichts; halb fertig kommt auf 15', ...);
test('Update von kassa_v13.sqlite erreicht 15', ...);
test('Schema: Version 14 wird zu Version 15 (migrateAndValidate)', ...);
// handheld_payment_repository_test.dart
test('insert, all, setState mit Antwort, remove; sentAt bleibt bei setState; doppelte receiptId wirft', ...);
// stufe_4b2_off_test.dart (nach dem Muster von stufe_4b1_off_test.dart)
test('ohne Handgerät: ein Abend an der Kassa (bestellen, bar, Karte, getrennt, Storno, Abschluss) ergibt dieselben Bons, Drucke, Lade-Befehle und Protokolle wie die Aufzeichnung aus 1.17.0', ...);
```

Die Aufzeichnung für `stufe_4b2_off_test.dart` entsteht in dieser Aufgabe am Stand vor jeder anderen Änderung dieser Aufgabe (erster Commit der Aufgabe: nur Test und Aufzeichnung; er ist dort grün).

- [ ] **Step 3: Laufen lassen, sie scheitern** (außer dem Off-Test).
- [ ] **Step 4: Umsetzen** (`schemaVersion` 15, `_stepTo15`, `build_runner`).
- [ ] **Step 5: Laufen lassen**, dazu `test/data/` ganz. Die Tests der Stelle A werden rot (Endversion): ohne Ja nicht anfassen, in `old-tests.md` listen.
- [ ] **Step 6: Commit** `Stufe 4b-2a Task 3: Datenbank Stand 15 (Zahlungen am Handgerät)`.

### Task 4: Die neuen Aufträge als Werte

Spec 5.6.

**Files:**
- Modify: `app/lib/remote/command.dart`
- Test: `app/test/remote/pay_command_test.dart`

**Interfaces:**
- Produces (in `command.dart`, neben den vorhandenen Aufträgen; `RemoteCommand` bleibt versiegelt):

```dart
/// Stück einer Bestellzeile in einer Zahlung.
class PayUnit { const PayUnit({required this.lineId, required this.quantity}); final String lineId; final int quantity; } // 1 bis maxQuantity

/// kind 'payCash'
class PayCash extends RemoteCommand {
  const PayCash({required this.orderId, required this.units, required this.givenCents, required this.expectDueCents, required this.receiptId});
  final String orderId, receiptId;
  final List<PayUnit> units;      // nicht leer, keine lineId doppelt, höchstens 200
  final int givenCents;           // 0 bis 99 999 99
  final int expectDueCents;       // über 0
}
/// kind 'printReceipt'
class PrintReceipt extends RemoteCommand { const PrintReceipt({required this.receiptId}); final String receiptId; }
/// kind 'receiptShown'
class ReceiptShown extends RemoteCommand { const ReceiptShown({required this.receiptId}); final String receiptId; }
/// kind 'receiptReady' (lesend)
class ReceiptReady extends RemoteCommand { const ReceiptReady({required this.receiptId}); final String receiptId; }
/// kind 'settlement' (lesend)
class GetSettlement extends RemoteCommand { const GetSettlement(); }
/// kind 'printSettlement'
class PrintSettlement extends RemoteCommand { const PrintSettlement(); }
```

- Produces: `bool get readOnly` an `RemoteCommand` (Vorgabe falsch; wahr bei `ReceiptReady` und `GetSettlement`).
- Produces: neue Werte am Ende von `Refusal`: `counting` (die Lade wird gezählt), `payAtRegister` (Summe 0 oder darunter), `tooLittle` (Gegeben unter der Summe).
- Produces: `refusalText` (`handheld_commands.dart`) kennt die drei neuen Gründe: `counting` → "Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten." (`handheldRefusedCounting`), `payAtRegister` → "Bitte an der Kassa kassieren." (`handheldPayAtRegister`), `tooLittle` → der vorhandene Satz der Kassa für zu wenig Gegeben, sonst `handheldRefusedChanged`.
- `fromJson` wirft `FormatException` bei: leerer Liste, doppelter `lineId`, Menge außerhalb 1 bis `maxQuantity`, mehr als 200 Stück-Einträgen, negativem oder zu großem Betrag, `expectDueCents` unter 1, leerer `receiptId` oder `orderId`. Ein Auftrag trägt weiter nie einen Preis.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('jeder neue Auftrag: toJson und fromJson ergeben denselben Wert', ...);
test('PayCash.fromJson wirft bei leerer Liste, doppelter Zeile, Menge 0 und 100, 201 Einträgen, givenCents -1 und 10000000, expectDueCents 0, leerer receiptId', ...);
test('PayCash.fromJson liest nur seine Felder: ein mitgeschickter Preis (price, totalCents, discount) fällt weg', ...);
test('readOnly: wahr nur bei receiptReady und settlement', ...);
test('Refusal: die drei neuen Namen stehen am Ende, die elf alten behalten Namen und Reihenfolge', ...);
test('refusalText kennt jeden Wert von Refusal in fünf Sprachen (keiner ist leer)', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/remote/command_test.dart` und alle Tests, die `Refusal.values` oder `refusalText` nutzen (`grep -rl`).
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 4: Aufträge für Zahlung, Beleg und Abrechnung`.

### Task 5: Die Kassa kassiert bar für ein Handgerät

Spec 5.3 Schritte 1 bis 3, 5.4. Der Kern dieser Stufe.

**Files:**
- Modify: `app/lib/remote/command_runner.dart`, `app/test/remote/runner_rig.dart` (nur ergänzen)
- Test: `app/test/remote/pay_cash_runner_test.dart`, `app/test/remote/pay_cash_same_receipt_test.dart`, `app/test/remote/pay_cash_random_test.dart`

**Interfaces:**
- Consumes: `PayCash`, `Refusal.counting`/`payAtRegister`/`tooLittle` (Task 4); `ReceiptRepository.finalizeCashSale`, `Cart.forOrder`, `CartOrderRef`, `OrderRepository.find`, `CommandRunner._changeable`.
- Produces: `CommandRunner` bekommt neue benannte Parameter mit Vorgabe (alte Aufrufe bleiben):

```dart
ReceiptRepository? receipts,                       // ohne: jeder Auftrag für Geld endet mit notAllowed
bool Function()? countingDrawer,                   // ohne: nie
Future<Map<String, dynamic>> Function(Receipt receipt)? receiptPlan, // Angaben zum Beleg für die Antwort (Task 6); ohne: {}
void Function(Receipt receipt)? outputRemoteSale,  // nach der Transaktion (Task 6); ohne: nichts
```

- Produces: Antwort auf `PayCash` bei Erfolg, `RemoteAnswer.ok(data)` mit genau diesen Feldern: `receiptId` (String), `number` (int, Belegnummer), `totalCents`, `givenCents`, `changeCents` (int), `publicToken` (String oder fehlt), `orderOpen` (bool: an der Bestellung ist danach noch etwas offen), dazu die Felder aus `receiptPlan` (Task 6: `mode`, `printing`, `printer`).
- Lesende Aufträge (`readOnly`): `run` führt sie aus, ohne die Antwort zu speichern und ohne nach einer gespeicherten zu suchen.
- Ablauf von `PayCash` in der Transaktion von `run`, in dieser Reihenfolge:
  1. `receipts == null` → `notAllowed`. Danach zuerst nachsehen, ob es zu `receiptId` schon einen Bon gibt: Gehört er zu dieser Bestellung und ist seine Summe `expectDueCents`, ist die Antwort ok mit den Angaben dieses Bons (kein zweiter Bon, `outputRemoteSale` nicht noch einmal); sonst `changed`. Erst wenn es keinen gibt, folgen die Schritte 2 bis 7.
  2. `countingDrawer()` → `counting`.
  3. `_changeable(orderId)`: `closed`, `locked`, `notYours` wie bei den anderen Aufträgen.
  4. Jede `lineId` ist eine Zeile dieser Bestellung, und `quantity` ist höchstens ihre offene Menge; sonst `changed`.
  5. `cart = Cart.forOrder(CartOrderRef(orderId: order.id, name: order.nameDe), units)`; `due = cart.pricing.dueCents`. `due <= 0` → `payAtRegister`. `due != expectDueCents` → `changed` mit `data: {'dueCents': due}`. `givenCents < due` → `tooLittle`.
  6. `receipt = await receipts.finalizeCashSale(saleId: receiptId, cart: cart, givenCents: givenCents, staff: staff)`. `OrderPaymentConflictException`, `OrderClosedException`, `OrderLockedException` → `changed` (nichts geschrieben).
  7. Antwort bauen (mit `receiptPlan`), `after.add(() => outputRemoteSale(receipt))`.
- Jede andere Ausnahme: wie bisher `failed`, nichts gespeichert, nichts geschrieben (die Transaktion rollt zurück, auch der Bon).

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// pay_cash_runner_test.dart
test('Tisch 5 mit drei Zeilen, alles bar, gegeben 50,00: ein Bon mit Nummer, Zahlung bar, Gegeben, Rückgeld; die Bestellung ist zu Ende; die Antwort trägt receiptId, number, totalCents, givenCents, changeCents, orderOpen false', ...);
test('getrennt: zwei von drei Stück einer Zeile; danach ist ein Stück offen, orderOpen true; ein zweiter Auftrag zahlt den Rest, die Bestellung ist zu Ende; zwei Bons, lückenlose Nummern', ...);
test('Theke 3 bar: wie am Tisch, der Bon trägt den Namen "Theke 3"', ...);
test('die Person des Bons ist die Person des Auftrags, nicht die an der Kassa angemeldete', ...);
test('derselbe Auftrag zweimal: dieselbe Antwort, ein Bon, outputRemoteSale einmal gerufen', ...);
test('neue Auftragsnummer mit derselben receiptId: kein zweiter Bon, die Antwort nennt denselben Bon, outputRemoteSale nicht noch einmal', ...);
test('Absagen, je ohne Bon und ohne Änderung an der Bestellung: notYours (mit ownerName), locked, closed, changed (Stück nicht mehr offen), changed mit dueCents (Summe anders), tooLittle, payAtRegister (Summe 0), counting, notAllowed (ohne receipts)', ...);
test('unbekannte lineId, lineId einer anderen Bestellung, Menge über offen: changed', ...);
test('finalizeCashSale wirft mitten im Schreiben: Antwort failed, nichts gespeichert, kein Bon, keine Belegnummer verbraucht; derselbe Auftrag danach gelingt', ...);
test('die Signatur ist ausgefallen: der Bon entsteht mit dem Vermerk wie an der Kassa, die Antwort ist ok', ...);
test('kein Geschäftstag offen: die Zahlung öffnet den Tag wie an der Kassa', ...);
test('zwei Aufträge für dieselben Stück hintereinander (zwei Handgeräte): der erste bucht, der zweite bekommt changed', ...);
test('die Kassa kassiert die Stück selbst (SaleService.completeCash), danach kommt der Auftrag: changed', ...);
test('lesender Auftrag: nichts in handheld_commands, zweimal dieselbe Nummer wird zweimal ausgeführt', ...);
// pay_cash_same_receipt_test.dart
test('derselbe Tisch einmal an der Kassa (SaleService.completeCash) und einmal über den Auftrag kassiert, mit derselben Uhr und derselben Kennung: Bon, Zeilen, Steuer, Zahlung, Eintrag im RKSV-Journal und Druckdaten sind gleich', ...);
// pay_cash_random_test.dart (nach dem Muster von command_runner_random_test.dart, fester Samen, 1000 Schritte)
test('Zufall: bestellen, stornieren, kassieren alles und getrennt von drei Handgeräten und der Kassa, mit wiederholten Aufträgen: kein Stück zweimal bezahlt, keines fehlt, Summe aller Bons = Summe aller bestellten, nicht stornierten Stück; Belegnummern lückenlos', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/remote/` ganz, `test/data/receipt_repository*`, `test/features/stufe_4b2_off_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 5: Die Kassa kassiert bar für ein Handgerät`.

### Task 6: Der Beleg zu einem Bon vom Handgerät

Spec 5.3 "Beleg" und "Ohne Bondrucker", 5.1 "Bezahlt".

**Files:**
- Modify: `app/lib/features/kassa/sale_service.dart` (nur neue Methoden), `app/lib/remote/command_runner.dart`, `app/lib/remote/remote_providers.dart`
- Test: `app/test/remote/remote_sale_test.dart`, `app/test/remote/receipt_commands_test.dart`, `app/test/features/kassa/sale_service_remote_test.dart`

**Interfaces:**
- Consumes: `PrintReceipt`, `ReceiptShown`, `ReceiptReady` (Task 4); die neuen Parameter des Runners (Task 5); `effectiveReceiptMode`, `receiptSentProvider`/die Abfrage dahinter, `DeliveryRepository.record`.
- Produces (`sale_service.dart`, neue öffentliche Methoden; keine vorhandene ändert sich):

```dart
/// So lange wartet die Kassa nach einem Bon vom Handgerät bei "Digital, Druck auf Wunsch" auf "Code gezeigt" oder "Bon drucken".
const remoteReceiptWatch = Duration(seconds: 20);

/// Was mit dem Beleg eines Bons vom Handgerät geschieht: `mode` (Name von ReceiptMode, wie er wirklich gilt), `printing` (die Kassa druckt von selbst), `printer` (ein Bondrucker ist eingerichtet). Liest nur.
Future<({ReceiptMode mode, bool printing, bool printer})> remoteReceiptPlan(Receipt receipt);

/// Gibt den Bon aus: bei alwaysPrint und printAndDigital der Druck ohne Lade; bei einem digitalen Wert geht der Bon sofort zum Server; bei digitalOnRequest beginnt die Wache über [remoteReceiptWatch]. Je Bon nur einmal. Wirft nie.
void outputRemoteSale(Receipt receipt);

/// Das Handgerät hat den Code gezeigt: "digital" festhalten, die Wache endet.
Future<void> remoteShown(String receiptId);

/// "Bon drucken" vom Handgerät: druckt ohne Lade; die Wache endet. Läuft für den Bon schon ein Druck, kommt dessen Ergebnis.
Future<PrintOutcome> printRemote(Receipt receipt);
```

- Bons vom Handgerät berühren nicht, was `SaleService` für den Verkauf der Kassa selbst hält (`_sales`, `_firstPrint`, `_fallbacks`, `_drawerMissing`, `_printedOk` und `_forgetOthers`): eigene Felder. Die Uhr `receiptFallbackDelay` läuft für sie nicht. Die Lade geht nie auf.
- Die Wache: Läuft sie ab, ohne dass `remoteShown` oder `printRemote` kam und ohne dass "digital" festgehalten ist, druckt die Kassa den Bon einmal (ohne Drucker: nichts, wie an der Kassa).
- Produces (`command_runner.dart`): `PrintReceipt` → nur für einen Bon, den dieses Handgerät an diesem oder dem vorigen Geschäftstag kassiert hat (gemerkte Antwort eines `payCash` dieses Geräts mit dieser `receiptId`), sonst `notAllowed`; ohne Drucker `noPrinter`; sonst ok, der Druck läuft nach der Transaktion. `ReceiptShown` → dieselbe Prüfung; ok. `ReceiptReady` (lesend) → `ok({'ready': bool})`: ob der Server den Bon hat; ohne Bondrucker an der Kassa immer wahr (wie an der Kassa: der Code steht dann sofort da). Neue benannte Parameter am Runner mit Vorgabe: `printRemote`, `remoteShown`, `receiptSent` (`Future<bool> Function(String receiptId)`).
- Produces (`remote_providers.dart`): Der Runner der Kassa bekommt `receipts`, `receiptPlan` (schreibt `mode` als Name, `printing`, `printer`), `outputRemoteSale`, `printRemote`, `remoteShown`, `receiptSent` aus den Providern der Kassa.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// sale_service_remote_test.dart (mit dem Drucker-Double und der gestellten Uhr der vorhandenen SaleService-Tests)
test('"Immer drucken": outputRemoteSale druckt den Bon einmal, ohne Lade-Befehl; plan: printing true', ...);
test('"Drucken und digital": Druck ohne Lade, der Bon geht sofort zum Server; plan: printing true', ...);
test('"Digital, Druck auf Wunsch": kein Druck; nach remoteShown ist "digital" festgehalten und nach 20 s druckt nichts', ...);
test('"Digital, Druck auf Wunsch", 20 s ohne Zeichen: ein Druck, ohne Lade', ...);
test('"Digital, Druck auf Wunsch", printRemote nach 5 s: ein Druck; nach 20 s kein zweiter', ...);
test('nicht gekoppelt: gilt als "Immer drucken"', ...);
test('ohne Bondrucker: plan printer false; nichts druckt; nichts wirft', ...);
test('outputRemoteSale zweimal für denselben Bon: ein Druck', ...);
test('die Lade ist eingeschaltet: bei keinem Wert von "Kundenbon" geht ein Lade-Befehl hinaus', ...);
test('die Kassa zeigt gerade "Verkauf fertig" für ihren eigenen Bon mit laufender Uhr: ein Bon vom Handgerät dazwischen ändert nichts daran ("Nochmal drucken" holt die Lade nach, die Uhr druckt ihren Bon nach 3 s genau einmal)', ...);
// receipt_commands_test.dart
test('printReceipt für den eigenen Bon: ok, printRemote einmal; für den Bon eines anderen Handgeräts oder der Kassa: notAllowed', ...);
test('receiptShown für den eigenen Bon: remoteShown gerufen; für einen fremden: notAllowed', ...);
test('receiptReady: false, solange der Server den Bon nicht hat, dann true; ohne Bondrucker sofort true; nichts wird gemerkt', ...);
test('payCash: die Antwort trägt mode, printing, printer aus dem Plan', ...);
// remote_sale_test.dart
test('Verbindung weg gleich nach dem Buchen bei "Digital, Druck auf Wunsch": nach 20 s ist der Bon gedruckt (Review Focus 5)', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu alle vorhandenen Tests von `SaleService` (`grep -rl "SaleService\|saleServiceProvider" test`), `test/remote/`, `test/features/stufe_4b2_off_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 6: Beleg zu einem Bon vom Handgerät (Druck, Code gezeigt, Wache)`.

### Task 7: Lade zählen sperrt, Meine Abrechnung für das Handgerät

Spec 5.3 "Absagen" (Tagesabschluss) und "Meine Abrechnung".

**Files:**
- Modify: `app/lib/remote/remote_providers.dart`, `app/lib/remote/command_runner.dart`, `app/lib/features/close/close_screen.dart`
- Test: `app/test/remote/settlement_commands_test.dart`, `app/test/features/close/counting_blocks_handheld_test.dart`

**Interfaces:**
- Produces: `drawerCountingProvider` (`NotifierProvider<DrawerCounting, bool>` in `remote_providers.dart`): wahr, solange an der Kassa das Blatt zum Zählen der Lade (`CountCashSheet`) offen ist. `close_screen.dart` setzt es beim Öffnen und nimmt es beim Schließen zurück (auch wenn das Blatt durch "Zurück", einen Fehler oder den Wechsel des Bildschirms verschwindet). Der Runner der Kassa bekommt `countingDrawer: () => ref.read(drawerCountingProvider)`.
- Produces (`command_runner.dart`): `GetSettlement` (lesend) → `ok(data)` mit `staffName`, `receiptCount`, `cashCents`, `cardCents`, `voucherCents`, `cardTipCents`, `voidCount`, `voidedCents`, `openCount`, `openCents` (aus `SettlementRepository.of(staff.id, name: staff.name)`) und `tipPayoutCash` (bool, aus den Einstellungen). `PrintSettlement` → druckt denselben Ausdruck wie "Drucken" im Blatt der Kassa für diese Person; ohne Drucker `noPrinter`. Neue benannte Parameter am Runner mit Vorgabe: `settlements` (`SettlementRepository?`), `printSettlement` (`void Function(Staff staff)?`).

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('settlement: die Zahlen sind die von SettlementRepository.of für die Person des Auftrags, auch nach einer Zahlung vom Handgerät (Bar steigt um die Summe, nicht um Gegeben)', ...);
test('settlement nennt nie die Zahlen einer anderen Person: der Auftrag hat kein Feld dafür, und die Antwort gilt für staff', ...);
test('printSettlement: derselbe Ausdruck (Bytes) wie "Drucken" an der Kassa für diese Person; ohne Drucker noPrinter', ...);
testWidgets('Abschluss an der Kassa, "Kassa zählen" geöffnet: drawerCountingProvider ist wahr, ein payCash bekommt counting und bucht nichts; Blatt geschlossen: falsch, derselbe Tisch lässt sich kassieren', ...);
testWidgets('das Blatt verschwindet, weil der Bildschirm wechselt: der Provider ist wieder falsch', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/close/` ganz und die vorhandenen Bild-Tests des Abschlusses.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 7: Lade zählen sperrt Zahlungen der Handgeräte, Meine Abrechnung als Auftrag`.

### Task 8: Das Handgerät kassiert, ohne Bildschirm

Spec 5.2.

**Files:**
- Create: `app/lib/features/handheld/handheld_payments.dart`
- Modify: `app/lib/remote/remote_providers.dart`
- Test: `app/test/remote/handheld_payments_test.dart`

**Interfaces:**
- Consumes: `HandheldClient.send`/`ask`/`state`, `PayCash`, `HandheldPaymentRepository` (Task 3), die Antwortfelder aus Task 5 und 6.
- Produces:

```dart
/// Eine Zahlung, die dieses Handgerät abgeschickt hat und die der Kellner noch nicht mit "Fertig" bestätigt hat.
class HandheldPayment {
  final String receiptId, orderId, staffId;
  final OrderKind orderKind;
  final int orderNumber, dueCents, givenCents;
  final DateTime sentAt;
  final HandheldPaymentState state;       // sent = im Zweifel oder unterwegs
  final int? number, changeCents;         // bei paid
  final String? publicToken;              // bei paid, wenn es eine Seite gibt
  final ReceiptMode? mode;                // bei paid
  final bool printing, printer, orderOpen; // bei paid
}

sealed class PayOutcome {}
class PayDone extends PayOutcome { final HandheldPayment payment; }     // gebucht
class PayRefused extends PayOutcome { final Refusal refusal; final Map<String, dynamic> data; } // nichts gebucht, nichts festgehalten
class PayNoAnswer extends PayOutcome { final HandheldPayment payment; } // im Zweifel, festgehalten
class PayBlocked extends PayOutcome {}                                 // keine Verbindung, schon im Zweifel an dieser Bestellung, oder noch nicht geladen

class HandheldPayments {
  HandheldPayments({required HandheldClient client, required HandheldPaymentRepository store, required DateTime Function() now, Duration askEvery = const Duration(seconds: 2)});
  Future<void> tryLoad();                                  // wie HandheldDrafts.tryLoad
  ValueListenable<List<HandheldPayment>> get open;         // alle festgehaltenen, nach Zeit
  bool inDoubt(String orderId);                            // eine Zahlung dieser Bestellung ist `sent`
  Future<PayOutcome> payCash({required Order order, required List<({String lineId, int quantity})> units, required int dueCents, required int givenCents, required String staffId});
  Future<void> resolveDoubts();                            // fragt für jede `sent` nach; ruft sich bei online selbst und dann alle askEvery
  Stream<HandheldPayment> get resolved;                    // jede Klärung (paid, notPaid, check); gepuffert bis zum ersten Zuhörer
  Future<void> acknowledge(String receiptId);              // "Fertig" oder Zeile angetippt: Eintrag weg
  void dispose();
}
```

- Regeln: `payCash` hält die Zahlung fest (`insert`, state `sent`), **bevor** es sendet. Antwort ok → `paid` mit den Angaben. Absage → Eintrag weg, `PayRefused`. `failed` → Eintrag weg (die Kassa hat sicher nichts geschrieben). Keine Antwort → bleibt `sent`, `PayNoAnswer`. Nachfragen mit `client.ask(commandId)`: bekannt und ok → `paid`; bekannt und abgelehnt → `notPaid`; unbekannt und jünger als sechs Stunden → `notPaid`; unbekannt und älter als sechs Stunden oder mit negativem Alter → `check`. Es wird **nie** ein zweites `send` für dieselbe Zahlung geschickt. Scheitert das Festhalten vor dem Senden, wird nicht gesendet (`PayBlocked`).
- Produces: `handheldPaymentsProvider` in `remote_providers.dart`, gebaut und geladen wie `handheldDraftsProvider`; nach "Neu scannen" neu gebaut wie die Entwürfe.

- [ ] **Step 1: Tests schreiben, die scheitern** (mit dem Gerüst `test/remote/handheld_rig.dart`)

```dart
test('payCash, die Kassa antwortet: PayDone mit Nummer, Rückgeld, Angaben zum Beleg; ein Eintrag paid; an der Kassa ein Bon', ...);
test('Absage changed: PayRefused, kein Eintrag, an der Kassa kein Bon', ...);
test('die Antwort geht verloren: PayNoAnswer, Eintrag sent, inDoubt wahr; die Verbindung kommt wieder: resolved meldet paid mit dem Rückgeld; an der Kassa genau ein Bon', ...);
test('der Auftrag geht verloren: nach dem Klären notPaid; an der Kassa kein Bon; ein neues payCash bucht einmal', ...);
test('im Zweifel: ein zweites payCash für dieselbe Bestellung ist PayBlocked und sendet nichts; eine andere Bestellung geht', ...);
test('Neustart im Zweifel: ein neues HandheldPayments mit demselben Speicher lädt die Zahlung, fragt nach und meldet paid', ...);
test('über die ganze Zeit zählt das Gerüst für jede Zahlung genau ein send', ...);
test('die Kassa kennt den Auftrag nicht: jünger als 6 Stunden notPaid; älter check; Uhr zurückgestellt (negatives Alter) check', ...);
test('das Festhalten scheitert: PayBlocked, nichts gesendet', ...);
test('acknowledge entfernt den Eintrag; ein sent-Eintrag lässt sich nicht bestätigen', ...);
test('resolved puffert bis zum ersten Zuhörer', ...);
test('ohne Verbindung: PayBlocked, nichts festgehalten', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/remote/` ganz.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 8: Das Handgerät kassiert ohne Bildschirm (festhalten, nachfragen, nie neu senden)`.

### Task 9: Kassieren in den Tests mit drei Programmen

Spec 8.

**Files:**
- Modify (nur ergänzen, neue Tests und neue Helfer): `app/test/remote/handheld_rig.dart`
- Test: `app/test/remote/pay_evening_test.dart`, `app/test/remote/pay_remote_random_test.dart`, `app/test/remote/pay_register_crash_test.dart`

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
// pay_evening_test.dart: Kassa und zwei Handgeräte als drei Programme
test('ein Abend: Anna bestellt an Tisch 5 und kassiert getrennt in zwei Bons, der Chef kassiert Tisch 6 an der Kassa mit Karte, Ben kassiert Theke 2; am Ende: alle drei zeigen denselben Stand, die Tische sind frei, Bons lückenlos, "Meine Abrechnung" je Person stimmt mit dem Abschluss', ...);
test('Anna und die Kassa kassieren Tisch 5 im selben Augenblick: ein Bon, der andere bekommt "geändert"', ...);
test('Anna und Ben kassieren je die Hälfte von Tisch 7 gleichzeitig (verschiedene Stück): zwei Bons, Tisch frei', ...);
// pay_remote_random_test.dart (nach dem Muster von remote_random_test.dart, Samen fest, 1000 Schritte, mit abgerissenen Verbindungen und verlorenen Antworten)
test('Zufall mit Kassieren: kein Stück zweimal bezahlt, keines fehlt; jede Zahlung im Zweifel klärt sich zu genau einem Ergebnis; Summe der Bons = bestellt minus storniert; die Kopien sind gleich dem Stand der Kassa', ...);
// pay_register_crash_test.dart (nach dem Muster von register_crash_test.dart)
test('die Kassa stürzt mitten im Auftrag payCash ab (nach dem Bon, vor der Antwort; und umgekehrt ist nicht möglich): nach dem Neustart gibt es Bon und Antwort oder keines von beiden; das Handgerät klärt richtig', ...);
```

- [ ] **Step 2: Laufen lassen.** Was hier scheitert, ist ein Fehler aus Task 5 bis 8: beheben, mit Test, der vorher scheitert.
- [ ] **Step 3: Commit** `Stufe 4b-2a Task 9: Kassieren mit drei Programmen im Test`.

### Task 10: Handgerät: "Zahlen", "Alles oder getrennt", "Getrennt"

Spec 5.1.

**Files:**
- Create: `app/lib/features/handheld/handheld_pay_choice.dart`, `app/lib/features/handheld/handheld_split_screen.dart`, `app/test/features/handheld/handheld_pay_test.dart`, `app/test/golden/handheld_pay_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_order_bar.dart`, `handheld_order_screen.dart`, `handheld_home.dart`, `l10n/app_*.arb`

**Interfaces:**
- Consumes: `Order` aus dem Stand (`openLines`, `openCents`, `hasOpen`, `isLocked`), `HandheldPayments.inDoubt` (Task 8).
- Produces: Im Balken (`HandheldOrderBar`): Ist "Neu" leer und `order.hasOpen`, steht statt `hh-place` die Taste `hh-pay` "Zahlen" (`orderPay`), darüber `hh-order-open` mit "Offen" und dem Betrag; sonst alles wie in 1.17.0. `hh-pay` ist gesperrt (mit Satz in `hh-order-message`), wenn: die Bestellung gesperrt ist (vorhandener Satz zum Schloss), eine Zahlung im Zweifel ist (Task 12 bringt den Satz; hier gesperrt), der offene Betrag 0 oder darunter ist ("Bitte an der Kassa kassieren."), die Person den Tisch nicht öffnen darf. Solange das Blatt "Stornieren" oder "Mehr" offen ist, fehlt der Balken wie bisher.
- Produces: `HandheldPayChoice` (`hh-pay-choice`): `hh-pay-all` (mit Betrag) und `hh-pay-split`, "Zurück" `hh-pay-back`. Bei genau einem offenen Stück entfällt die Wahl.
- Produces: `HandheldSplitScreen` (`hh-split`): je offener Zeile eine Reihe `hh-split-line-<lineId>` mit Name, Extras, Einzelpreis und "x von n"; ein Tipp legt ein Stück dazu, `hh-split-less-<lineId>` nimmt eines zurück; `hh-split-sum` "Dieser Bon: 2 Stück · 18,40 €"; `hh-split-next` "Weiter" (gesperrt bei 0 Stück); `hh-split-back`. Ändert sich die Bestellung im Stand (ein Stück ist nicht mehr offen), fällt die Auswahl auf das zurück, was noch offen ist, und der Satz "Der Tisch hat sich geändert." steht da.
- Produces: `onPay(Order order, List<({String lineId, int quantity})> units, int dueCents)` führt zum Bildschirm "Bar" (Task 11; bis dahin ein Platzhalter mit dem Schlüssel `hh-cash`). Die Summe rechnet `Cart.forOrder(...).pricing.dueCents`, dieselbe Stelle wie die Kassa.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Tisch 5, "Neu" leer, vier Stück offen: der Balken zeigt hh-pay und "Offen 61,00 €"; mit einem Artikel in "Neu" zeigt er wieder hh-place', ...);
testWidgets('hh-pay gesperrt mit Satz: Schloss; Summe 0; fremder Tisch bei "Nur wer zuständig ist"', ...);
testWidgets('hh-pay: "Alles" führt mit allen offenen Stück und 61,00 € zu hh-cash', ...);
testWidgets('ein einziges offenes Stück: keine Wahl, gleich hh-cash', ...);
testWidgets('"Getrennt": zwei Tipps auf eine Zeile mit Menge 3 zeigen "2 von 3"; hh-split-less nimmt eines zurück; die Summe stimmt; "Weiter" gibt genau diese Stück weiter', ...);
testWidgets('"Getrennt": die Kassa storniert währenddessen ein gewähltes Stück: die Auswahl schrumpft, der Satz steht da, die Summe stimmt', ...);
testWidgets('die Bestellung wird währenddessen an der Kassa ganz bezahlt: zurück zu den Tischen', ...);
testWidgets('jede Tippfläche auf hh-pay-choice und hh-split ist mindestens 56 dp hoch; hh-split-next ist bei 12 Zeilen und Schrift 1,3 sichtbar', ...);
// Bilder (neu, 360 x 640): Balken "Zahlen" hell und dunkel; Wahl hell, Arabisch; "Getrennt" hell, dunkel, Arabisch, Schrift 1,3
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/handheld/` ganz und die vorhandenen Bild-Tests der Bestellung am Handgerät (`test/golden/handheld_order*_golden_test.dart`, `handheld_offline_golden_test.dart`). Was an Stelle B rot wird: ohne Ja nicht anfassen, listen.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 10: Handgerät: Zahlen, Alles oder Getrennt`.

### Task 11: Handgerät: "Bar" und "Bezahlt"

Spec 5.1 "Bar" und "Bezahlt".

**Files:**
- Create: `app/lib/features/handheld/handheld_cash_screen.dart`, `app/lib/features/handheld/handheld_paid_screen.dart`, `app/test/features/handheld/handheld_cash_test.dart`, `app/test/golden/handheld_cash_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_home.dart`, `handheld_order_screen.dart`, `handheld_tables_screen.dart`, `l10n/app_*.arb`

**Interfaces:**
- Consumes: `HandheldPayments.payCash`, `PayOutcome`, `acknowledge` (Task 8); `sendOnce` mit `PrintReceipt`, `ReceiptShown`, `ReceiptReady` (Task 4, 6); `receiptPageUrl` und `serverUrlProvider`; `QrView`; die Vorschläge und das Zahlenfeld der Kassa (`features/kassa/cash_inputs.dart`: `Suggestions`, `GivenKey`, `TypedAmount`, `ChangeField`), soweit sie hochkant mit 56 dp passen, sonst eigene Widgets mit derselben Rechnung für die Vorschläge.
- Produces: `HandheldCashScreen` (`hh-cash`): `hh-cash-due`, `hh-cash-given`, `hh-cash-change`; `hh-cash-exact` "Passend" und Vorschläge `hh-cash-suggest-<cents>`; Zahlenfeld `hh-key-0` bis `hh-key-9`, `hh-key-comma`, `hh-key-back`; darüber klein `hh-cash-card-hint` "Karte bitte an der Kassa."; Haupttaste `hh-cash-done` (Text wie die Haupttaste des Bar-Blatts der Kassa), gesperrt bei Gegeben unter dem Betrag oder ohne Verbindung (dann mit "Warte auf die Kassa …"); während des Wegs "Wird gebucht …" und gesperrt; `hh-cash-back`.
- Ergebnis von `payCash`: `PayDone` → `HandheldPaidScreen`. `PayRefused` → zurück zur Bestellung (bei `changed`/`closed`/`notYours`/`locked`) oder bleiben (bei `tooLittle`, `counting`, `failed`), je mit dem Satz aus `refusalText` in `hh-cash-message`. `PayNoAnswer` → zu den Tischen (Task 12 zeigt den Zweifel). `PayBlocked` → bleiben, Satz.
- Produces: `HandheldPaidScreen` (`hh-paid`): `hh-paid-title` ("Tisch 5 · Bon 1042"), `hh-paid-total`, `hh-paid-change` (groß; fehlt bei Rückgeld 0 nicht, sondern zeigt 0,00 €). Beleg nach den Angaben der Antwort: `printing` → Satz `hh-paid-printing` "Der Bon wird an der Kassa gedruckt."; `mode` digital und `publicToken` da → `hh-paid-qr` (mit Platzhalter `hh-paid-qr-wait`, bis `ReceiptReady` wahr sagt: gefragt wird gleich und dann jede Sekunde, höchstens fünf Sekunden), darunter "Der Gast scannt den Code." (bei `printAndDigital` steht dazu `hh-paid-printing`; kommt der Code dort nach fünf Sekunden nicht, verschwindet der Platzhalter, der gedruckte Bon ist der Beleg); steht der Code das erste Mal da, schickt das Handgerät einmal `ReceiptShown`. Kommt der Code bei `digitalOnRequest` nach fünf Sekunden nicht, schickt das Handgerät einmal `PrintReceipt` und zeigt `hh-paid-printing` mit "Kein Internet. Der Bon wird an der Kassa gedruckt." `hh-paid-print` "Bon drucken" (bei `printer` wahr und nicht `printing`; nach dem Tipp gesperrt und "Wird gedruckt"; Absage `noPrinter` mit Satz). Ohne Drucker und ohne Code: der vorhandene Satz der Kassa "Kein Bondrucker eingerichtet." `hh-paid-done` "Fertig": `acknowledge`, dann zu "Getrennt" mit dem Rest (`orderOpen`), sonst zu den Tischen mit dem Hinweis `hh-paid-toast` "Tisch 5: bezahlt." Bei "Nach jeder Bestellung abmelden" und nichts mehr offen: abmelden wie nach dem Bestellen.
- "Zurück" (System und Taste) tut auf `hh-paid` dasselbe wie "Fertig" nicht: Der Bildschirm lässt sich nur mit "Fertig" verlassen.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Bar: 18,40 € zu zahlen; "Passend" setzt Gegeben 18,40, Rückgeld 0,00; Vorschlag 20 setzt 20,00 und Rückgeld 1,60; Zahlenfeld 5 0 setzt 50,00', ...);
testWidgets('Gegeben unter dem Betrag: hh-cash-done gesperrt', ...);
testWidgets('hh-cash-done: die Taste zeigt "Wird gebucht …" und nimmt keinen zweiten Tipp; danach hh-paid mit Bon-Nummer, 18,40 € und Rückgeld 1,60 €; an der Kassa ein Bon mit Gegeben 20,00', ...);
testWidgets('"Fertig" nach "Alles": Tische mit "Tisch 5: bezahlt.", der Eintrag ist bestätigt; nach "Getrennt" mit Rest: zurück zu hh-split mit dem Rest', ...);
testWidgets('"Nach jeder Bestellung abmelden": nach "Fertig" ohne Rest die PIN-Eingabe; mit Rest nicht', ...);
testWidgets('Absagen: changed führt zur Bestellung mit "Der Tisch hat sich geändert."; counting bleibt mit dem Satz zum Tagesabschluss; failed bleibt, ein zweiter Tipp bucht einmal', ...);
testWidgets('"Immer drucken": hh-paid-printing, kein Code, kein hh-paid-print', ...);
testWidgets('"Digital, Druck auf Wunsch": zuerst hh-paid-qr-wait; der Server hat den Bon: hh-paid-qr mit der Adresse der Seite; genau ein receiptShown an die Kassa', ...);
testWidgets('"Digital, Druck auf Wunsch", der Server bekommt den Bon nicht: nach 5 s genau ein printReceipt und der Satz "Kein Internet. Der Bon wird an der Kassa gedruckt."', ...);
testWidgets('"Bon drucken": ein printReceipt; die Taste ist danach gesperrt; noPrinter zeigt den Satz', ...);
testWidgets('hh-paid lässt sich mit "Zurück" nicht verlassen', ...);
testWidgets('ohne Verbindung: hh-cash-done gesperrt mit "Warte auf die Kassa …"; die Verbindung kommt wieder: frei, nichts wurde gesendet', ...);
testWidgets('360 x 640, Schrift 1,3, fünf Sprachen: auf hh-cash und hh-paid läuft nichts über, die Haupttaste ist sichtbar, das Rückgeld steht ganz da', ...);
// Bilder (neu, 360 x 640): Bar hell, dunkel, Arabisch, Schrift 1,3; Bezahlt mit Druck; Bezahlt mit Code hell und dunkel; Bezahlt wartet auf den Code
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/handheld/` ganz.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 11: Handgerät: Bar und Bezahlt mit Beleg`.

### Task 12: Handgerät: im Zweifel

Spec 5.2.

**Files:**
- Create: `app/lib/features/handheld/handheld_paid_line.dart`, `app/test/features/handheld/handheld_pay_doubt_test.dart`, `app/test/golden/handheld_pay_doubt_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_home.dart`, `handheld_tables_screen.dart`, `handheld_order_screen.dart`, `handheld_order_bar.dart`, `l10n/app_*.arb`

**Interfaces:**
- Consumes: `HandheldPayments.open`, `resolved`, `inDoubt`, `acknowledge` (Task 8).
- Produces: Über den Tischen je festgehaltener Zahlung eine Zeile `hh-pay-line-<receiptId>` (`HandheldPaidLine`), die älteste zuerst, höchstens drei sichtbar und "+ n weitere":
  - `sent`: "Tisch 5: Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet." (ohne Taste).
  - `paid`: "Tisch 5: bezahlt. Rückgeld 1,60 €" mit `hh-pay-line-show` "Beleg zeigen" (öffnet `hh-paid` für diese Zahlung). Die Zeile bleibt, bis "Fertig" auf `hh-paid` getippt ist.
  - `notPaid`: "Tisch 5 ist noch nicht bezahlt. Bitte noch einmal abschließen." mit `hh-pay-line-ok` "Verstanden" (bestätigt).
  - `check`: "Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist." mit `hh-pay-line-ok`.
  Klärt sich eine Zahlung, während der Kellner zusieht, meldet sich die Zeile mit einem kurzen Brummen (wie "Küchenbon fehlt").
- Produces: An einer Bestellung mit einer Zahlung im Zweifel sind `hh-pay` und `hh-place` gesperrt, und `hh-order-message` zeigt den Satz zum Zweifel; "Neu" nimmt keinen Tipp (wie beim Bestellen im Zweifel). Andere Tische gehen.
- Die Zeilen überstehen Abmelden, Anmelden einer anderen Person (sie sieht nur die Zeilen der eigenen Zahlungen; die anderen bleiben gespeichert) und einen Neustart.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('"Bar abschließen", die Antwort geht verloren: Tische mit der Zeile zum Zweifel; Tisch 5 nimmt weder hh-pay noch hh-place; Tisch 6 lässt sich kassieren', ...);
testWidgets('die Verbindung kommt wieder, gebucht: die Zeile wird "Tisch 5: bezahlt. Rückgeld 1,60 €", es brummt einmal; "Beleg zeigen" öffnet hh-paid; "Fertig" entfernt die Zeile', ...);
testWidgets('nicht gebucht: "Tisch 5 ist noch nicht bezahlt. …"; "Verstanden" entfernt die Zeile; der Tisch lässt sich wieder kassieren und bucht einmal', ...);
testWidgets('Neustart der App im Zweifel: nach PIN und Verbinden steht die Zeile da und klärt sich', ...);
testWidgets('älter als sechs Stunden und der Kassa unbekannt: "Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist."', ...);
testWidgets('Anna hat eine Zahlung im Zweifel und meldet sich ab; Ben meldet sich an: Ben sieht die Zeile nicht, Tisch 5 ist für ihn trotzdem gesperrt; Anna meldet sich wieder an: die Zeile steht da', ...);
testWidgets('fünf festgehaltene Zahlungen: drei Zeilen und "+ 2 weitere"; die Kacheln der Tische bleiben erreichbar (360 x 640, Schrift 1,3)', ...);
// Bilder (neu): Tische mit Zeile im Zweifel hell und Arabisch; Zeile "bezahlt" dunkel; Bestellung gesperrt im Zweifel
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/handheld/` ganz.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 12: Handgerät: Zahlung im Zweifel`.

### Task 13: Handgerät: Meine Abrechnung

Spec 5.1 "Meine Abrechnung".

**Files:**
- Create: `app/lib/features/handheld/handheld_settlement_screen.dart`, `app/test/features/handheld/handheld_settlement_test.dart`, `app/test/golden/handheld_settlement_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_tables_screen.dart`, `handheld_home.dart`, `l10n/app_*.arb`

**Interfaces:**
- Consumes: `GetSettlement`, `PrintSettlement` (Task 4, 7) über `sendOnce`; `StaffSettlement`, `settlementCashDue`, `settlementTipStillOwed` (`domain/staff_settlement.dart`).
- Produces: Im Kopf der Tische (`hh-header`) ist der Name der Person die Taste `hh-me` (Punkt, Name, kleiner Pfeil; mindestens 56 dp hoch); `hh-logout` bleibt. Ein Tipp öffnet `HandheldSettlementScreen`.
- Produces: `HandheldSettlementScreen` (`hh-settlement`): dieselben Zeilen und Wörter wie das Blatt der Kassa (`settlement-…` in `features/close/settlement_sheet.dart`): Bons, Bar, Karte, Gutschein, Summe, Trinkgeld über Karte, Stornos (nur wenn es welche gibt), offene Tische (nur wenn es welche gibt), groß "Bar abzugeben" (`hh-settlement-cash-due`) und gegebenenfalls "Trinkgeld steht noch zu"; Schlüssel `hh-settlement-<zeile>`. Beim Öffnen Platzhalter (Skelett), dann die Zahlen. `hh-settlement-reload` "Neu laden", `hh-settlement-print` "Drucken" (mit "Die Abrechnung wird an der Kassa gedruckt." oder dem Satz zu `noPrinter`), `hh-settlement-back`. Ohne Antwort: "Keine Antwort von der Kassa." mit "Neu laden". Ohne Verbindung sind beide Tasten gesperrt.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('hh-me öffnet die Abrechnung: zuerst das Skelett, dann die Zahlen der Kassa für Anna; "Bar abzugeben" ist Bar minus Trinkgeld, wenn die Einstellung gilt', ...);
testWidgets('Anna kassiert Tisch 5 bar und öffnet die Abrechnung wieder: Bons und Bar sind gestiegen; "Neu laden" holt neue Zahlen', ...);
testWidgets('"Drucken": ein printSettlement, der Satz steht da; ohne Drucker der Satz dazu', ...);
testWidgets('ohne Verbindung: gesperrt; keine Antwort: der Satz und "Neu laden"', ...);
testWidgets('hh-me und hh-logout sind bei 360 dp Breite, Schrift 1,3 und einem langen Namen beide ganz sichtbar und mindestens 56 dp hoch', ...);
// Bilder (neu): Abrechnung hell, dunkel, Arabisch, Schrift 1,3; Kopf der Tische mit hh-me
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/handheld/` ganz und die vorhandenen Bild-Tests der Tische am Handgerät. Was an Stelle H rot wird: ohne Ja nicht anfassen, listen.
- [ ] **Step 5: Commit** `Stufe 4b-2a Task 13: Handgerät: Meine Abrechnung`.

### Task 14: Abläufe im Ganzen, fünf Sprachen, kleines Telefon

Spec 8.

**Files:**
- Test: `app/test/features/handheld/handheld_pay_evening_test.dart`, `app/test/features/handheld/handheld_pay_touch_test.dart`, `app/test/features/l10n_handheld_pay_test.dart`
- Modify: nur, was die Tests an Fehlern finden (mit Test, der vorher scheitert)

- [ ] **Step 1: Tests schreiben**

```dart
// handheld_pay_evening_test.dart: Bildschirme von Kassa und zwei Handgeräten in einem Test (Muster handheld_evening_test.dart)
testWidgets('ein Abend mit Bildschirmen: Anna bestellt Tisch 5 am Handgerät, kassiert getrennt (zwei Bons), zeigt den Code; der Chef sieht an der Kassa den Tisch frei werden und die Bons unter "Bons" mit Annas Namen; Tagesabschluss stimmt mit Annas Abrechnung', ...);
testWidgets('der Chef zählt die Lade, Anna tippt "Bar abschließen": der Satz zum Tagesabschluss; nach dem Schließen des Blatts bucht derselbe Tipp', ...);
testWidgets('WLAN weg mitten in "Bar abschließen" und wieder da: genau ein Bon, das Rückgeld steht in der Zeile', ...);
// handheld_pay_touch_test.dart
testWidgets('jede Tippfläche auf hh-pay-choice, hh-split, hh-cash, hh-paid, hh-settlement und in den Zeilen über den Tischen ist mindestens 56 dp, auch gesperrte, in fünf Sprachen bei Schrift 1,3', ...);
testWidgets('jede Taste hat einen Vorlesetext; Beträge werden als Betrag vorgelesen', ...);
testWidgets('Arabisch: Beträge und Bon-Nummern stehen von links nach rechts, der Rest von rechts nach links', ...);
testWidgets('"weniger Bewegung": kein Übergang zwischen den Zahl-Bildschirmen', ...);
// l10n_handheld_pay_test.dart (mit test/support/l10n_check.dart)
test('jeder neue Schlüssel steht in allen fünf Sprachen, keiner ist leer, Platzhalter stimmen überein', ...);
```

- [ ] **Step 2: Laufen lassen; Fehler beheben, je mit Test.**
- [ ] **Step 3: Laufen lassen**: `test/features/handheld/`, `test/remote/`, `test/features/stufe_*_off_test.dart`.
- [ ] **Step 4: Commit** `Stufe 4b-2a Task 14: Abläufe im Ganzen, fünf Sprachen, kleines Telefon`.

### Task 15: Version 1.18.0, Prüfliste, Nachträge

**Files:**
- Create: `docs/testen/stufe-4b-2a-pruefliste.md`
- Modify: `docs/superpowers/specs/2026-12-01-stufe-4b-2-handgeraete-kassieren-design.md` (neuer Abschnitt 11 "Nachträge aus dem Bau"), `app/pubspec.yaml` und `app/lib/core/app_info.dart` (**nur mit Nikos Ja für 1.18.0; ohne Ja bleibt die Version, und der Bericht sagt es**)

- [ ] **Step 1: Prüfliste schreiben**, für Niko, in einfachen Worten, nach dem Muster von `docs/testen/stufe-4b-1-pruefliste.md`: was er braucht; Teile A bis H (bar alles, getrennt, Theke, Beleg bei jedem der drei Werte von "Kundenbon", WLAN aus mitten im Abschließen, Lade zählen, Meine Abrechnung, Karte "Handgeräte" mit belegtem Anschluss nur wenn leicht nachzustellen). Bei jedem Schritt: was er tut, was er sehen soll.
- [ ] **Step 2: Nachträge** in die Spec: jede Festlegung aus dem Bau, die den Entwurf ergänzt oder von ihm abweicht (aus dem Protokoll des Baus, das der Auftrag nennt).
- [ ] **Step 3: Version** `1.18.0+20`: Diesen Schritt macht nicht die Aufgabe, sondern wer den Bau leitet, als eigenen Commit, und nur wenn das Ja vorliegt; danach `test/core/` laufen lassen.
- [ ] **Step 4: Commit** `Stufe 4b-2a Task 15: Prüfliste, Nachträge`.

### Task 16: Alte Tests und Bilder (nur mit Nikos Ja für 1.18.0)

Diese Aufgabe beginnt erst, wenn Niko auf einer Karte Ja gesagt hat. Der Auftrag nennt das Ja mit Zeit und Wortlaut und die genaue Liste der Stellen (A, B, H, C, S, N, R, Z) mit Dateien, wie sie die `old-tests.md` der Aufgaben 1 bis 15 und ein ganzer Lauf ergeben.

**Files:**
- Modify: nur die Tests und Bilder der genannten Stellen; für Stelle S zuerst `app/lib/features/setup/setup_screen.dart` (die Taste `setup-demo` am Telefon 56 dp hoch, mit Test, der vorher scheitert).

- [ ] **Step 1:** Stelle A nach dem Muster von Task 18 in 4b-1 (Commit `0cee8e8`): Endversion 14 wird 15, die neue Tabelle in den Vergleichen mit einer frischen Installation.
- [ ] **Step 2:** Stelle N: die zwei Testnamen in `migration_v13_test.dart` (nur die Namen).
- [ ] **Step 3:** Stelle S: `setup-demo` am Telefon 56 dp, Test dazu.
- [ ] **Step 4:** Bilder der Stellen B, H, C, S neu aufnehmen, je Testdatei mit `--update-goldens` und `--plain-name` nur für die erlaubten Tests; nach jedem Lauf `git status`: nur erlaubte Bilder geändert, sonst zurücknehmen und melden. Jedes neue Bild neben dem alten ansehen.
- [ ] **Step 5:** Vorhandene Tests der Stelle B (Erwartung `hh-place` gesperrt wird `hh-pay`): jede Änderung einzeln in `task-16-old-tests.md` mit Datei, Zeile, alt, neu.
- [ ] **Step 5b:** Stelle R: die Erwartung des einen Tests in `hub_test.dart` (0 statt 1 Antwort je Wiederholung), in `task-16-old-tests.md` mit alt und neu.
- [ ] **Step 6:** Stelle Z (Spec 5.8 Punkt 7): die vorhandenen Tests mit echter Zeit auf die gestellte Uhr umstellen; jede Änderung einzeln in `task-16-old-tests.md`; keine Erwartung ändert sich, jeder Test läuft danach dreimal hintereinander grün.
- [ ] **Step 7: Laufen lassen**: alle geänderten Testdateien. Commit `Stufe 4b-2a Task 16: alte Tests und Bilder für 1.18.0`.
