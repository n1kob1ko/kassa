# Stufe 4b-1: Handgeräte bestellen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ein Kellner bestellt am Tisch mit einem Android-Telefon. Das Telefon ist eine Fernbedienung der Hauptkassa im WLAN: Es zeigt ihren Stand und schickt ihr Aufträge. Die Runde ist sofort an der Hauptkassa, der Küchenbon druckt dort im Hintergrund. Wer kein Handgerät verbindet, arbeitet wie in 1.16.0; beim Imbiss ändert sich nichts.

**Architecture:** Eine Wahrheit: die Datenbank der Hauptkassa. Dort führt ein Dienst ohne Bildschirm (`CommandRunner`) jeden Auftrag einmal aus (jeder Auftrag hat eine eigene Nummer; die Antwort wird mit dem Auftrag gespeichert) und stößt den Küchenbon an. Ein zweiter Dienst (`MirrorPublisher`) hält den Stand für die Handgeräte bereit und meldet jede Änderung. Die Zentrale (`HandheldHub`) lauscht im WLAN, prüft jedes Gerät an seinem eigenen Schlüssel, verschlüsselt alles (AES-256-GCM, Zähler je Richtung) und prüft die PIN. Das Handgerät ist dieselbe App mit der Rolle "Handgerät": Es hält die Kopie nur im Speicher (`RegisterMirror`), hat eigene Bildschirme für hochkant und speichert nur "Neu" je Tisch. Der Server ändert sich nicht.

**Tech Stack:** Flutter (flutter_riverpod 3, drift, `package:material_ui`, gen-l10n), `dart:io` (TCP und UDP), `pointycastle` (AES-GCM), `crypto` (HKDF mit HMAC-SHA256), `qr` (Code zeigen), neu `mobile_scanner` (Code scannen), `flutter_secure_storage` (Schlüssel).

**Spec:** `docs/superpowers/specs/2026-11-30-stufe-4b-handgeraete-bestellen-design.md`. Wer eine Aufgabe umsetzt, liest den genannten Abschnitt der Spec mit. Die Stufen 1a bis 4a sind gebaut und gelten weiter.

## Global Constraints

- Zweig `claude/project-thread-jyl5f5`. Kein PR. Unteragenten rollen nichts aus, laden nichts hoch und bauen keine Installationsdatei.
- Plan und alle Doku auf Deutsch mit einfachen Worten. Namen im Code englisch. Texte an der Kassa deutsch mit österreichischen Begriffen (bonieren, Bon, Storno).
- Jeder neue Text steht in allen fünf ARB-Dateien, Schlüssel englisch in lowerCamelCase mit Bereich vorn (`handheld…`, `handheldCard…`, `setupHandheld…`, `link…`). Nach jeder Änderung an den ARB-Dateien: `~/flutter/bin/flutter gen-l10n` und `~/flutter/bin/dart run tool/l10n_review.dart`; die Listen in `docs/uebersetzungen/*.md` gehören in denselben Commit. Jede Übersetzung, bei der das Wort unsicher ist, kommt in `tool/l10n_review.dart` unter "Unsicher". Für "Kassa", "Bestellen", "Bestellt", "Neu", "Mehr", "Tisch", "Theke", "Entfernen", "Rückgängig", "Drucken", "Abmelden" gelten die Wörter, die schon in den ARB-Dateien stehen.
- Wörter (de = en, zh, tr, ar). Handgerät = Handheld, 手持设备, El terminali, الجهاز المحمول. Handgeräte = Handhelds, 手持设备, El terminalleri, الأجهزة المحمولة. Als Handgerät verbinden = Connect as handheld, 作为手持设备连接, El terminali olarak bağla, الاتصال كجهاز محمول. Handgerät verbinden = Connect handheld, 连接手持设备, El terminali bağla, ربط جهاز محمول. Karte = Menu, 菜单, Menü, القائمة. Keine Verbindung zur Kassa = No connection to the register, 未连接到收银机, Kasaya bağlantı yok, لا يوجد اتصال بالكاشير. Kassa nicht gefunden = Register not found, 未找到收银机, Kasa bulunamadı, لم يُعثر على الكاشير. Noch einmal suchen = Search again, 重新搜索, Yeniden ara, البحث مرة أخرى. Neu scannen = Scan again, 重新扫描, Yeniden tara, المسح من جديد. Wird gesendet … = Sending …, 正在发送…, Gönderiliyor …, جارٍ الإرسال ….
- Tests zuerst (TDD). **"Vorhanden"** heißt: Den Test oder das Bild gibt es schon in 1.16.0 (Commit `8182fee`). Kein vorhandener Test verliert eine Erwartung. Vorhandene Erwartungen und Bilder ändern sich nur an den Stellen, die dieser Abschnitt beim Namen nennt, **und nur, wenn Nikos Ja dazu vorliegt** (steht im Auftrag der Aufgabe). Ohne Ja: nicht ändern, rot lassen, in `old-tests.md` neben dem Bericht unter "genannt, ohne Ja" listen; Task 18 holt sie nach. Braucht ein vorhandener Test eine Änderung, die hier nicht genannt ist: nicht ändern, rot lassen, unter "nicht genannt" listen. Nie eine Erwartung über einen Betrag ändern, nie einen Test schwächen. Die genannten Stellen:
  - **A (Task 1):** in `app/test/data/migration_test.dart` und `migration_v6_test.dart` bis `migration_v13_test.dart` die erwartete Endversion (13 wird 14) und die Vergleiche mit einer frischen Installation.
  - **S (Task 10):** das Bild `einrichtung_start.png` und die vorhandenen Tests des ersten Bildschirms, die seine Tasten zählen oder ihre Lage prüfen (aus drei Wegen werden vier).
  - **E (Task 11):** die Bilder der Einstellungen bei "Restaurant", auf denen die neue Karte "Handgeräte" im Bild liegt.
  - **C (Task 17):** die Bilder `einstellungen_server_*` (Versionszeile).
- **Lehre aus 4a:** Nach jeder Aufgabe mit einer sichtbaren Änderung laufen auch die vorhandenen Bild-Tests desselben Bildschirms einmal (`test/golden/<bildschirm>_golden_test.dart`), nicht nur die neuen. Was dabei rot wird, steht in `old-tests.md`.
- **HARD STOP:** Lehnt die Sitzung einen Befehl oder eine Änderung ab, wird nichts umgangen: nicht derselbe Schritt auf anderem Weg, kein anderer Dateiname, kein anderes Werkzeug, kein Weiterreichen an einen anderen Agenten. Die Aufgabe endet mit `BLOCKED` und dem Wortlaut der Ablehnung. `.claude/settings.json` wird nie angefasst. `app/test/golden/failures/` wird nie geleert. Nichts wird gelöscht außer Dateien, die die Aufgabe selbst angelegt hat. Kein `dart format`. Außerhalb des Repos liest eine Aufgabe nur Dateien, die ihr Auftrag einzeln beim Namen nennt.
- **Ohne Handgerät nichts anders.** Solange die Tabelle `handhelds` leer ist, öffnet die Kassa keinen Anschluss im WLAN (kein TCP, kein UDP), und kein Bon, kein Küchenbon, kein Bericht, kein Eintrag im Protokoll und kein gespeicherter Entwurf ist anders als in 1.16.0. Bei "Imbiss" ist auch kein Bildschirm anders. Neu sichtbar sind genau: die Taste `setup-handheld` am ersten Bildschirm einer frischen Installation und bei "Restaurant" für den Chef die Karte `handheld-card` in den Einstellungen. `test/features/stufe_4b1_off_test.dart` (Task 1) und alle `stufe_*_off_test.dart` bleiben in jeder Aufgabe grün.
- **Alte Aufrufe bleiben.** Jede Methode von `OrderRepository`, `OrderKitchen`, `SaleService`, `SettingsRepository`, `DayRepository`, `CatalogRepository`, `StaffRepository`, `KitchenSlipRepository`, `InterimPrint` und `CartController` aus 1.16.0 behält ihre Signatur, ohne Ausnahme (vorhandene Tests erben von diesen Klassen und überschreiben ihre Methoden). Neues ist eine neue Methode mit neuem Namen, zum Beispiel `OrderRepository.placeRemoteRound` (Task 2). `RegisterSettings` bekommt kein neues Feld.
- **Feste Regeln zwischen den Geräten**, im Code geprüft und getestet (Spec 5.5): Nur die Hauptkassa ändert Bestellungen. Jeder Auftrag wird höchstens einmal ausgeführt; derselbe Auftrag bekommt dieselbe Antwort. Das Handgerät schickt nie von selbst etwas nach. Preise rechnet nur die Hauptkassa. Die Regeln aus 4a (wer darf öffnen und übergeben, Stornieren nur Chef, Schloss der Kartenzahlung) prüft die Hauptkassa bei jedem Auftrag selbst, auch wenn das Handgerät die Taste schon versteckt.
- **Sicherheit:** Kein Schlüssel, keine PIN und kein Abdruck einer PIN steht je in der Datenbank, in einem Protokoll, in einer Meldung an den Server oder in einem Test als echter Wert. Schlüssel liegen nur im geschützten Speicher (`kassaSecureStorage`). Ohne gültigen Schlüssel schickt die Kassa kein einziges Byte zurück. Zufall für Schlüssel und Kennungen kommt aus `Random.secure()`.
- `app/lib/rksv/` und `server/` werden nicht angefasst. Die Form des Bons ändert sich nicht. Kein Betrag wird neu gerechnet. `shared/fixtures` ändert sich nicht.
- Datenbank am Tablet: Version 13 wird 14, mit Test auf einer Datenbank aus 1.16.0 (`test/data/fixtures/kassa_v13.sqlite`, Task 1 legt sie zuerst an). Version: App `1.17.0+19` (Task 17).
- Nur Tippen: kein neues Textfeld (`test/no_text_field_test.dart` bleibt grün). Am Handgerät jede Tippfläche mindestens 56 dp; nichts auf einem geänderten Bildschirm der Kassa unter 48 dp. Farben und Maße nur aus `KassaTokens`/`KassaColors`. Bildschirme des Handgeräts gehen hochkant ab 360 x 640 dp, hell und dunkel, bei Schrift 1,3 und von rechts nach links; "Bestellen" ist immer sichtbar.
- Neue Bild-Tests nutzen `testWidgets` oder `expectGoldenImage`. Neue Bilder entstehen nur für eigene neue Tests, mit `--update-goldens` und dem Pfad der eigenen neuen Testdatei.
- Tests laufen so: einzelne Dateien mit `cd app && ~/flutter/bin/flutter test <pfad>`. Die ganze Suite läuft auf GitHub nach einem Push. Vor dem Commit: alle Testdateien suchen, die eine geänderte Funktion aufrufen (`grep -rl`), und jede einmal laufen lassen.
- Nach Änderungen an `database.dart`: `~/flutter/bin/dart run build_runner build`; die erzeugten Dateien unter `app/drift_schemas/` und `app/test/data/generated_migrations/` gehören in den Commit. `flutter analyze` ohne Befund vor jedem Commit.
- Commit-Nachrichten deutsch, Form `Stufe 4b-1 Task N: <was>`, mit den zwei Zeilen `Co-Authored-By` und `Claude-Session`, die der Auftrag nennt.
- Das Repo ist öffentlich: keine Schlüssel, keine Server-Adresse, keine echten Umsätze, keine echten Firmen. Adressen in Tests sind `127.0.0.1` oder aus `192.0.2.0/24`.

## Review Focus

1. **Die Kassa war im Hintergrund.** Android hält den Anschluss einer App im Hintergrund nicht sicher offen. Kommt die Kassa wieder nach vorn, lauscht sie wieder (derselbe Anschluss), und die Handgeräte verbinden sich von selbst, ohne neue PIN (Tests in Task 6 und 11).
2. **Die Person gibt es nicht mehr oder ist nicht mehr Chef**, während sie am Handgerät angemeldet ist. Der nächste Auftrag wird nicht ausgeführt; das Handgerät geht zur PIN. Ein früherer Chef storniert nicht mehr (Tests in Task 6).
3. **Die App am Handgerät wird beendet, während ein "Bestellen" ohne Antwort ist.** Nach dem Start ist "Neu" dieses Tisches weiter gesperrt, bis die Kassa gesagt hat, ob die Runde bei ihr ist. Nie doppelt, nie verloren (Tests in Task 7 und 15).
4. **Die Uhr am Handgerät geht falsch** (Stunden daneben). Nichts hängt an ihr: Die fünf Minuten des Codes, "zuletzt gesehen" und die Uhrzeit des abgeblendeten Stands kommen von der Uhr der Kassa (Tests in Task 6 und 7).
5. **Eine große Speisekarte** (2000 Artikel mit Extras und vier Sprachen). Der Stand passt in eine Nachricht, kommt an und ist am Handgerät gleich dem der Kassa; die Kassa bleibt dabei bedienbar (Tests in Task 5 und 8).

---

## File Structure

Neu (`app/lib/`):

| Datei | Aufgabe der Datei |
| --- | --- |
| `domain/device_role.dart` | `DeviceRole` (Kassa oder Handgerät). Reines Dart |
| `data/handheld_repository.dart` | Tabellen `handhelds` und `handheld_commands` an der Kassa |
| `data/handheld_draft_repository.dart` | Tabelle `handheld_drafts` am Handgerät ("Neu" je Tisch) |
| `remote/command.dart` | Die Aufträge und Antworten als Werte mit JSON. Reines Dart |
| `remote/command_runner.dart` | Führt Aufträge an der Kassa aus, einmal, einen nach dem anderen |
| `remote/pairing_code.dart` | Inhalt des QR-Codes. Reines Dart |
| `remote/frame_channel.dart` | Nachrichten mit Länge über TCP oder im Speicher (für Tests) |
| `remote/secure_link.dart` | Begrüßung, Verschlüsselung, Zähler |
| `remote/mirror.dart`, `remote/mirror_wire.dart` | Der Stand für das Handgerät, seine Änderungen, JSON |
| `remote/mirror_publisher.dart` | Liest den Stand an der Kassa und meldet Änderungen |
| `remote/handheld_keys.dart` | Schlüssel im geschützten Speicher (Kassa und Handgerät) |
| `remote/hub.dart`, `remote/hub_listener.dart` | Die Zentrale an der Kassa und ihr Anschluss im WLAN |
| `remote/finder.dart` | Die Kassa im WLAN wiederfinden (beide Seiten) |
| `remote/client.dart` | Das Handgerät: verbinden, Stand halten, Aufträge senden |
| `remote/remote_providers.dart` | Provider für beide Rollen |
| `core/orientation_policy.dart` | Welche Lage des Bildschirms gilt |
| `devices/qr_scanner.dart`, `devices/screen_on.dart` | Kamera für den Code; Bildschirm an |
| `features/settings/handheld_section.dart`, `handheld_pair_sheet.dart` | Karte "Handgeräte" und das Blatt mit dem Code |
| `features/handheld/*.dart` | Die Bildschirme des Handgeräts (Tasks 10, 12 bis 15) |
| `tool/make_kassa_v13_fixture.dart` (unter `app/`) | Erzeugt die Datenbank aus 1.16.0 für den Test des Schritts |

Neu unter `app/android/`: `ScreenChannel.kt`. Geändert: `data/database.dart` (Version 14), `data/{order,settings,day}_repository.dart`, `data/providers.dart`, `features/login/session.dart`, `features/orders/restaurant_kassa.dart`, `features/kassa/kassa_screen.dart`, `features/setup/setup_screen.dart`, `features/settings/settings_screen.dart`, `app.dart`, `main.dart`, `MainActivity.kt`, `AndroidManifest.xml`, `pubspec.yaml`, `core/app_info.dart`, `l10n/app_*.arb`.

Feste Werte, die mehrere Aufgaben teilen (alle in `remote/command.dart` oder `remote/secure_link.dart`, wie genannt):

```dart
const remoteProtocol = 1;          // "v" in jeder Nachricht
const handheldPort = 47816;        // TCP, die Zentrale
const finderPort = 47817;          // UDP, Wiederfinden
const maxFrameBytes = 4 * 1024 * 1024;
const pairingValid = Duration(minutes: 5);
const pingEvery = Duration(seconds: 2);
const silenceLimit = Duration(seconds: 5);   // so lange ohne Nachricht: Verbindung weg
const answerTimeout = Duration(seconds: 5);
const pinTries = 5;                // falsche PINs je Handgerät
const pinPause = Duration(minutes: 1);
```

---

### Task 1: Daten (Stand 14) und Rolle des Geräts

Spec 5.1, 5.6.

**Files:**
- Create: `app/tool/make_kassa_v13_fixture.dart`, `app/test/data/fixtures/kassa_v13.sqlite`, `app/test/data/migration_v14_test.dart`, `app/test/data/handheld_repository_test.dart`, `app/test/data/handheld_draft_repository_test.dart`, `app/test/features/stufe_4b1_off_test.dart`, `app/lib/domain/device_role.dart`, `app/lib/data/handheld_repository.dart`, `app/lib/data/handheld_draft_repository.dart`
- Modify: `app/lib/data/database.dart`, `app/lib/data/settings_repository.dart`, `app/lib/data/providers.dart`

**Interfaces (Produces):**

```dart
// domain/device_role.dart
enum DeviceRole { register('register'), handheld('handheld'); const DeviceRole(this.wire); final String wire;
  /// Unbekanntes und null ergeben [register].
  static DeviceRole fromWire(String? s); }

// database.dart, Schritt 14
// settings: device_role TEXT NOT NULL DEFAULT 'register', register_name TEXT NULL,
//           register_address TEXT NULL, handheld_number INTEGER NULL
// handhelds: id TEXT PK (32 Hex-Zeichen), number INTEGER NOT NULL UNIQUE, install_id TEXT NULL,
//            created_at, expires_at NULL, connected_since NULL, last_seen_at NULL, removed_at NULL
// handheld_commands: id TEXT PK, handheld_id TEXT, staff_id TEXT, kind TEXT, at, answer_json TEXT
// handheld_drafts: place TEXT PK, cart_json TEXT, pending_command_id TEXT NULL, updated_at

// settings_repository.dart (neue Methoden)
Future<DeviceRole> deviceRole();
Stream<DeviceRole> watchDeviceRole();
/// Macht dieses Gerät zum Handgerät Nummer [number] der Kassa [registerName] an [registerAddress].
Future<void> becomeHandheld({required String registerName, required String registerAddress, required int number});
Future<void> setRegisterAddress(String address);
Future<({String name, String address, int number})?> handheldLink();

// data/handheld_repository.dart (an der Kassa)
class Handheld { final String id; final int number; final String? installId; final DateTime createdAt;
  final DateTime? expiresAt, connectedSince, lastSeenAt, removedAt; bool get isPaired => connectedSince != null; }
class HandheldRepository {
  /// Neue Zeile, noch nicht gekoppelt. Nummer: die kleinste Zahl ab 1, die keine Zeile trägt.
  Future<Handheld> createPending({required String id, required DateTime expiresAt});
  Future<Handheld?> find(String id);
  /// Gekoppelt und nicht entfernt, nach Nummer.
  Stream<List<Handheld>> watchPaired();
  /// Zeilen, die nicht entfernt sind (gekoppelt oder wartend und nicht abgelaufen).
  Stream<int> watchLiveCount();
  /// Erste Begrüßung: bindet die Zeile an [installId]. false, wenn sie fehlt, entfernt oder abgelaufen ist
  /// oder schon an eine andere Installation gebunden ist. Mit derselben Installation: true, nichts ändert sich.
  Future<bool> bind(String id, {required String installId});
  Future<void> touch(String id);
  Future<void> remove(String id);
  Future<void> restore(String id);
  /// Löscht abgelaufene wartende Zeilen und Zeilen, die länger als eine Minute entfernt sind. Ergebnis: ihre Ids.
  Future<List<String>> purge();
  Future<String?> answerOf(String commandId);
  Future<void> saveAnswer({required String commandId, required String handheldId, required String staffId,
      required String kind, required String answerJson});
  Future<int> pruneCommands({required DateTime before});
}

// data/handheld_draft_repository.dart (am Handgerät). place: 'table:5', 'order:<id>' (Theke, gibt es schon), 'counter:new'
class StoredDraft { final String place; final String cartJson; final String? pendingCommandId; }
class HandheldDraftRepository {
  Future<StoredDraft?> find(String place);
  Future<List<StoredDraft>> all();
  /// Leerer Bon und kein offener Auftrag: die Zeile wird gelöscht.
  Future<void> save(String place, {required String cartJson});
  /// Merkt die Nummer des gesendeten Auftrags, bis die Antwort da ist.
  Future<void> setPending(String place, {required String commandId});
  Future<void> clearPending(String place);
  Future<void> delete(String place);
}
```

Provider in `data/providers.dart`: `deviceRoleProvider` (StreamProvider), `handheldRepositoryProvider`, `handheldDraftRepositoryProvider`.

- [ ] **Step 1: Zuerst die Datenbank aus 1.16.0 festhalten.** `tool/make_kassa_v13_fixture.dart` nach dem Muster von `make_kassa_v12_fixture.dart`, mit Stand 13: Einstellungen "Restaurant", zwei Personen, drei offene Bestellungen (eine nur mit Entwurf, eine übergeben), ein Tag mit Bons. Datei erzeugen und einchecken, **bevor** `database.dart` geändert wird.
- [ ] **Step 2: Tests schreiben, die scheitern**

```dart
test('Schema: Version 5 bis 13 wird zu Version 14', ...);
test('Schritt 14 an kassa_v13.sqlite: device_role ist register, die drei neuen Tabellen sind leer, jede Zeile jeder alten Tabelle ist gleich', ...);
test('frisch und hochgezogen haben dasselbe Schema', ...);
test('Schritt 14 ein zweites Mal ändert nichts; halb fertig kommt auf 14', ...);
test('DeviceRole.fromWire: unbekannt und null sind register', ...);
test('becomeHandheld setzt Rolle, Name, Adresse, Nummer; watchDeviceRole meldet es; handheldLink liest es', ...);
test('createPending zählt 1, 2, 3; nach purge einer entfernten 2 ist die nächste wieder 2', ...);
test('bind: erste Installation bindet und setzt connected_since; dieselbe noch einmal true; eine andere false; abgelaufen false; entfernt false', ...);
test('remove und restore; purge löscht entfernte erst nach einer Minute und abgelaufene wartende sofort', ...);
test('saveAnswer und answerOf; dieselbe Nummer ein zweites Mal wirft; pruneCommands löscht nur Ältere', ...);
test('Entwurf: save, find, all; leer löscht; setPending und clearPending; ein leerer Bon mit offenem Auftrag bleibt', ...);
test('stufe_4b1_off: ein Abend bei "Restaurant" ohne Handgerät (bestellen, Gang, Storno, kassieren, Abschluss): Bons, Küchenbons, Protokoll und Bericht Byte für Byte wie die festgehaltenen Werte aus 1.16.0; handhelds und handheld_commands bleiben leer', ...);
```

Für `stufe_4b1_off_test.dart` gilt das Muster von `stufe_4a_off_test.dart`: Die erwarteten Bytes entstehen einmal am Stand `8182fee` (vor jeder Änderung dieser Aufgabe) und stehen fest im Test.

- [ ] **Step 3: Laufen lassen, sie scheitern.**
- [ ] **Step 4: Umsetzen**, `build_runner` laufen lassen.
- [ ] **Step 5: Laufen lassen**, dazu `test/data/settings_repository_test.dart` und alle `stufe_*_off_test.dart`. Stelle A ist rot ohne Nikos Ja (in `old-tests.md` listen).
- [ ] **Step 6: Commit** `Stufe 4b-1 Task 1: Daten für Handgeräte, Rolle des Geräts`.

### Task 2: Aufträge an der Kassa ohne Bildschirm

Spec 5.5, 6 (Punkt 1), 8.10 bis 8.12.

**Files:**
- Create: `app/lib/remote/command.dart`, `app/lib/remote/command_runner.dart`, `app/test/remote/command_test.dart`, `app/test/remote/command_runner_test.dart`, `app/test/remote/command_runner_random_test.dart`
- Modify: `app/lib/data/order_repository.dart` (neue Methode `placeRemoteRound`), `app/lib/data/day_repository.dart` (Aufräumen beim Abschluss)

**Interfaces:**
- Consumes: `HandheldRepository` (Task 1); `OrderRepository`, `SettingsRepository.current()`, `CatalogRepository.current()`, `SoldOutRepository`, `StaffRepository.all()`, `KitchenSlipRepository`, `canOpenOrder`, `canHandOver`, `Cart.fromJson`.
- Produces:

```dart
// remote/command.dart
class RemoteLine { final String lineId, itemId; final int quantity; final List<String> optionIds; final int course; }
sealed class RemotePlace {}   // RemotePlace.table(int number) | RemotePlace.counterNew() | RemotePlace.order(String orderId)
sealed class RemoteCommand { String get kind; Map<String, dynamic> toJson();
  /// Wirft FormatException bei unbekannter Art, fehlendem Feld, falschem Typ, Menge unter 1 oder über 99.
  static RemoteCommand fromJson(Map<String, dynamic> json); }
class PlaceRound extends RemoteCommand { place, List<RemoteLine> lines, String menuStamp }      // kind 'placeRound'
class CancelLine extends RemoteCommand { orderId, lineId, int quantity, CancelReason reason }   // 'cancel'
class CallCourse extends RemoteCommand { orderId }                                              // 'callCourse'
class MoveTable extends RemoteCommand { orderId, int table }                                    // 'move'
class HandOverOrder extends RemoteCommand { orderId, toStaffId }                                // 'handOver'
class HandBackOrder extends RemoteCommand { orderId, backStaffId, backStaffName }               // 'handBack'
class PrintInterim extends RemoteCommand { orderId }                                            // 'interim'
class PrintSlip extends RemoteCommand { slipId }                                                // 'printSlip'

enum Refusal { notYours, locked, closed, menuChanged, soldOut, changed, tableTaken, notAllowed, nothingToOrder, noPrinter, failed }
class RemoteAnswer { const RemoteAnswer.ok([this.data = const {}]); const RemoteAnswer.refused(this.refusal, [this.data = const {}]);
  bool get ok; final Refusal? refusal; final Map<String, dynamic> data;
  Map<String, dynamic> toJson(); static RemoteAnswer fromJson(Map<String, dynamic> json); }

// remote/command_runner.dart
class CommandRunner {
  CommandRunner({required KassaDatabase db, required OrderRepository orders, required SettingsRepository settings,
      required CatalogRepository catalog, required SoldOutRepository soldOut, required StaffRepository staff,
      required KitchenSlipRepository slips, required HandheldRepository handhelds, required Clock clock,
      required String Function(Catalog) menuStamp,
      required void Function(String orderId, int eventSeq) printKitchen,
      required void Function(String slipId) printSlip,
      required void Function(String orderId, Staff staff, String handheldId) printInterim});
  /// Führt [command] aus, einen Auftrag nach dem anderen. Gibt es zu [commandId] schon eine Antwort, kommt sie
  /// unverändert zurück und nichts wird ausgeführt. Ausführen und Antwort speichern sind eine Transaktion.
  /// Ein unerwarteter Fehler: nichts ist geschrieben, Antwort `failed`, nicht gespeichert.
  Future<RemoteAnswer> run(String commandId, RemoteCommand command, {required String handheldId, required Staff staff});
  /// Die gespeicherte Antwort, null wenn die Kassa den Auftrag nicht kennt. Reiht sich hinter laufende Aufträge.
  Future<RemoteAnswer?> known(String commandId);
}

// order_repository.dart: neue Methode placeRemoteRound mit denselben Parametern und demselben Ergebnis wie placeRound.
// Einziger Unterschied: draft_json der Bestellung (der Entwurf der Kassa) bleibt stehen. placeRound selbst bleibt wie in 1.16.0.
```

Was die Aufträge tun (jeder nur bei "Restaurant", sonst `notAllowed`; jeder liest [staff] frisch aus `StaffRepository.all()`, fehlt die Person: `notAllowed`):

| Auftrag | Ablauf | Antworten |
| --- | --- | --- |
| `placeRound` | Stempel vergleichen (`menuStamp(catalog)`). Zeilen mit `Cart.fromJson` gegen die Speisekarte der Kassa bauen, nur aus `lineId`, `itemId`, `quantity`, `optionIds`, `course` (kein Rabatt, kein freier Betrag, kein Pfand zurück, kein Gutschein). Platz: `table` mit offener Bestellung dort: an sie anhängen, wenn `canOpenOrder`; ohne Bestellung: neue Kennung, [staff] ist zuständig. `counterNew`: `nextCounterNumber()`. `order`: diese Bestellung. Dann `placeRemoteRound(roundId: commandId, …)` mit den Küchen-Einstellungen von jetzt und `printKitchen` nach der Transaktion. | ok `{orderId, kind, number, round}`; `menuChanged` (Stempel anders oder eine Zeile fiel weg); `soldOut {itemIds}`; `notYours {ownerName}`; `locked`; `closed`; `nothingToOrder` |
| `cancel` | `orderCancelChefOnly` ("Nur der Chef storniert Bestelltes", dieselbe Einstellung wie im Blatt "Stornieren" der Kassa) und kein Chef: `notAllowed`. `canOpenOrder`. `orders.cancel`, `printKitchen`. | ok; `changed` (Zeile oder Menge nicht mehr offen); `notYours`; `locked`; `closed`; `notAllowed` |
| `callCourse` | `canOpenOrder`, `orders.callCourse`, `printKitchen`. | ok `{course}`; `changed` (nichts wartet); `notYours`; `locked`; `closed` |
| `move` | `canOpenOrder`, `orders.moveToTable`, `printKitchen`. | ok; `tableTaken`; `notYours`; `locked`; `closed` |
| `handOver` | `canHandOver`; Person [toStaffId] muss es geben, sonst `changed`. `orders.handOver`. | ok `{fromId, fromName}`; `notYours`; `locked`; `closed`; `changed` |
| `handBack` | `orders.handBack([orderId], ownerId: <jetzt zuständig>, backId, backName, by: staff)`; nur wenn [staff] die Übergabe selbst gemacht hat oder Chef ist, sonst `notAllowed`. | ok `{count}` |
| `interim` | `canOpenOrder`; Bestellung offen, nicht gesperrt, mit Offenem, sonst `changed`; kein Bondrucker eingerichtet: `noPrinter`. Dann `printInterim` nach der Transaktion (wartet nicht auf den Drucker). | ok; `changed`; `noPrinter`; `notYours`; `locked` |
| `printSlip` | Zettel gibt es und er fehlt (`pending` ohne laufenden Druck oder `failed`), sonst ok ohne Druck. `printSlip`. | ok |

Beim Tagesabschluss löscht `DayRepository` in derselben Transaktion alle Zeilen von `handheld_commands`, die älter sind als der Beginn des Geschäftstags vor dem, der gerade schließt (gibt es keinen davor: nichts).

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('jeder Auftrag: toJson und fromJson ergeben denselben Auftrag; unbekannte Art, fehlendes Feld, Menge 0 und 100 werfen FormatException', ...);
test('placeRound an freiem Tisch 5: Bestellung entsteht, zuständig ist die Person des Handgeräts, Runde 1, ein Zettel, printKitchen einmal gerufen', ...);
test('derselbe Auftrag noch einmal: dieselbe Antwort, keine zweite Runde, printKitchen nicht noch einmal', ...);
test('zwei Geräte, erste Runde für denselben freien Tisch: die erste legt an; die zweite hängt an (Alle) oder bekommt notYours mit dem Namen (Nur wer zuständig ist, kein Chef)', ...);
test('die Preise kommen von der Kassa: ein Auftrag mit erfundenem Preis, Rabatt, freiem Betrag, Pfand zurück oder Gutschein im JSON speichert nur Artikel, Extras, Menge, Gang zum Preis der Kassa', ...);
test('Stempel anders: menuChanged, nichts gespeichert; Artikel gibt es nicht mehr: menuChanged; Artikel ausverkauft: soldOut mit den Ids', ...);
test('Tisch nur mit Entwurf der Kassa (Anna): Chef hängt an, der Entwurf der Kassa bleibt stehen (placeRemoteRound); placeRound löscht ihn weiter wie in 1.16.0', ...);
test('counterNew bekommt die nächste Nummer der Theke; die Antwort nennt sie', ...);
test('gesperrte Bestellung: locked bei placeRound, cancel, callCourse, move, handOver, interim; nichts ändert sich', ...);
test('cancel: Menge größer als offen ist changed; Stornieren nur Chef und kein Chef ist notAllowed; sonst Storno mit Zettel', ...);
test('callCourse, move (frei, besetzt), handOver, handBack wie an der Kassa; die Person im Protokoll ist die Person des Handgeräts', ...);
test('die Person gibt es nicht mehr: notAllowed bei jedem Auftrag, nichts gespeichert', ...);
test('bei "Imbiss": jeder Auftrag notAllowed', ...);
test('interim: ohne Bondrucker noPrinter; sonst ok und printInterim einmal; printSlip für einen gedruckten Zettel druckt nicht', ...);
test('ein Fehler mitten im Auftrag (Datenbank wirft beim Speichern der Antwort): nichts ist geschrieben, Antwort failed, der nächste Versuch mit derselben Nummer führt einmal aus', ...);
test('zwanzig Aufträge zugleich abgeschickt laufen nacheinander: das Protokoll hat lückenlose Nummern, keine Runde doppelt', ...);
test('known: bekannte Nummer gibt die Antwort, unbekannte null; known wartet auf einen laufenden Auftrag mit dieser Nummer', ...);
test('Tagesabschluss löscht Aufträge, die älter sind als der Beginn des vorigen Geschäftstags; jüngere bleiben', ...);
test('Zufall (Samen fest, 1000 Aufträge von drei Geräten, jeder dritte doppelt, jeder zehnte mit altem Stempel): keine Runde doppelt, replayOrder wirft nie, jede Antwort einer Wiederholung ist gleich der ersten', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/data/order_repository_test.dart test/data/day_repository_test.dart test/data/order_hand_over_test.dart`, alle `stufe_*_off_test.dart` und `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 2: Aufträge der Handgeräte an der Kassa ausführen`.

### Task 3: Die Kassa hält Schritt

Spec 5.4.

Bis 1.16.0 ändert nur der Bildschirm der Kassa selbst eine Bestellung. Ab jetzt ändert sie auch ein Handgerät, während sie an der Kassa offen ist. Diese Aufgabe macht den Bildschirm der Kassa dafür fest. Der zweite Schreiber ist im Test ein direkter Aufruf von `OrderRepository` (so, wie ihn `CommandRunner` macht).

**Files:**
- Create: `app/test/features/kassa_outside_changes_test.dart`
- Modify: `app/lib/features/orders/restaurant_kassa.dart`, `app/lib/features/kassa/kassa_screen.dart`, bei Bedarf `app/lib/features/kassa/cart_controller.dart` (nur neue Methoden)

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Tisch 5 ist an der Kassa offen, zwei Zeilen unter "Neu": eine Runde von außen (placeRemoteRound) steht nach einem Pump unter "Bestellt"; "Neu" hat weiter zwei Zeilen, am Bildschirm und in der Datenbank; "Bestellen" an der Kassa macht daraus die nächste Runde', ...);
testWidgets('freier Tisch 5 ist an der Kassa offen, noch nichts unter "Neu": von außen entsteht die Bestellung an Tisch 5. Der erste Artikel an der Kassa liegt unter "Neu" dieser Bestellung (eine Bestellung am Tisch, nicht zwei)', ...);
testWidgets('dasselbe mit "Nur wer zuständig ist" und Anna an der Kassa, Chef von außen: Die Kassa geht zur Übersicht mit "Tisch 5 gehört Chef.", nichts ist geschrieben', ...);
testWidgets('die offene Bestellung wird von außen an Tisch 7 verschoben: Kopf und Ziel von "Zurück" zeigen Tisch 7, "Bestellen" speichert an Tisch 7', ...);
testWidgets('von außen wird alles Offene storniert, "Neu" ist leer: Die Kassa verlässt die Bestellung wie nach dem letzten Gang; mit Zeilen unter "Neu" bleibt sie offen', ...);
testWidgets('das Blatt "Stornieren" ist offen, die Zeile wird von außen storniert: "Stornieren" zeigt den vorhandenen Hinweis und storniert nicht doppelt', ...);
testWidgets('von außen übergeben an eine andere Person, während die Bestellung offen ist: Die Kassa bleibt in der Bestellung', ...);
testWidgets('ein Küchenbon von außen scheitert: Kachel und Zeile "Küchenbon fehlt" stehen an der Kassa, "Drucken" druckt ihn', ...);
```

- [ ] **Step 2: Laufen lassen.** Tests, die schon grün sind, bleiben als Sicherung stehen; im Bericht steht, welche rot waren.
- [ ] **Step 3: Umsetzen**, so klein wie möglich: keine neue Regel, nur die Reaktion des Bildschirms.
- [ ] **Step 4: Laufen lassen**, dazu alle Testdateien unter `test/features/`, die `RestaurantKassa` oder `KassaScreen` aufbauen, und die Bild-Tests `order_screen_golden_test.dart`, `tables_golden_test.dart`, `order_cancel_golden_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 3: Die Kassa folgt Änderungen von außen`.

### Task 4: Sichere Verbindung

Spec 5.2 (Sicherheit), 5.6 (zwischen den Geräten), 7.

**Files:**
- Create: `app/lib/remote/pairing_code.dart`, `app/lib/remote/frame_channel.dart`, `app/lib/remote/secure_link.dart`, `app/test/remote/pairing_code_test.dart`, `app/test/remote/frame_channel_test.dart`, `app/test/remote/secure_link_test.dart`

**Die Form (fest):**

- **QR-Code:** der Text `KASSAHG1.` und dahinter base64url (ohne `=`) von JSON `{"v":1,"a":["192.0.2.20"],"p":47816,"i":"<32 Hex>","k":"<base64url von 32 Bytes>","n":2,"b":"YICHI","app":"1.17.0"}`. `a`: bis zu drei IPv4-Adressen der Kassa. Fehlerkorrektur M.
- **Nachricht auf der Leitung:** 4 Bytes Länge (big endian), dann so viele Bytes. Länge 0 oder über `maxFrameBytes`: Verbindung zu.
- **Begrüßung vom Handgerät:** `0x01 | deviceId (16) | nonce (12) | GCM(deviceKey, nonce, aad = "kassa-hh1-hello" + deviceId, JSON {"proto":1,"app":"1.17.0","install":"<32 Hex>","rnd":"<base64 von 32 Bytes>"})`.
- **Antwort der Kassa:** `0x02 | nonce (12) | GCM(deviceKey, nonce, aad = "kassa-hh1-welcome" + deviceId + nonce der Begrüßung (12), JSON {"ok":true,"rnd":"<base64 von 32 Bytes>","number":2,"name":"YICHI"})` oder `{"ok":false,"reason":"version","app":"1.17.0"}`. Unbekannte `deviceId`, falsches Siegel, entferntes Gerät, andere Installation: die Kassa schließt, ohne ein Byte zu senden. Diese Prüfungen kommen vor der Prüfung der Version. Eine Begrüßung über 1024 Bytes: die Kassa schließt ebenso still. Weil die Nonce der Begrüßung im aad der Antwort steht, passt eine alte Antwort nie zu einer neuen Begrüßung (das Handgerät behandelt sie wie keine Antwort).
- **Schlüssel der Sitzung:** HKDF-SHA256 mit `ikm = deviceKey`, `salt = rnd des Handgeräts + rnd der Kassa`, `info = "kassa-hh1 c2r"` (Handgerät an Kassa) und `"kassa-hh1 r2c"`, je 32 Bytes.
- **Danach jede Nachricht:** `0x03 | GCM(Schlüssel der Richtung, nonce = 4 Nullbytes + Zähler (8 Bytes, big endian), kein aad, UTF-8 von JSON)`. Der Zähler beginnt je Richtung bei 0 und steigt um 1; er steht nicht in der Nachricht, der Empfänger zählt selbst mit. Passt das Siegel nicht (verändert, wiederholt, ausgelassen, vertauscht): Verbindung zu. Jedes JSON trägt `"v":1`; ein anderes `v`: Verbindung zu.
- **Prüfwert** (mit einer zweiten Umsetzung gerechnet): `deviceKey` = die Bytes 00 bis 1f, rnd des Handgeräts = 32 mal 01, rnd der Kassa = 32 mal 02. Dann ist c2r = `0fe40cb805fe67dfc884caf98364d46d7a6164dbeb23d893d604d1eefccc5403`, r2c = `012da6a094b654d7230e35057569754045016a5fcc9fbe2954b31d13426b5190`, und `{"t":"ping"}` als erste Nachricht des Handgeräts (Zähler 0) ist `0390dd67d285eb98211e185cda5b21f504cb01e0c1afdd422406e4f86b`, als zweite (Zähler 1) `0376004f7d5840ee924fa1cd2ee359f74fcc22eff2d08c21b246a723fd`.

**Interfaces (Produces):**

```dart
// remote/pairing_code.dart
class PairingCode { final List<String> addresses; final int port; final String deviceId; final Uint8List key;
  final int number; final String businessName; final String appVersion;
  String encode();
  /// null bei allem, was kein Code dieser Kassa-App ist (anderer Anfang, kein JSON, falsche Längen, v nicht 1).
  static PairingCode? tryParse(String text); }

// remote/frame_channel.dart
abstract interface class FrameChannel {
  /// Schließt ohne Fehler, wenn die andere Seite schließt oder eine Nachricht zu groß ist.
  Stream<Uint8List> get frames;
  void send(Uint8List frame);
  Future<void> close();
  /// Die Adresse der anderen Seite, null im Speicher.
  String? get remoteAddress; }
class SocketFrameChannel implements FrameChannel { SocketFrameChannel(Socket socket); }
/// Zwei verbundene Enden im Speicher, für Tests. [cut] trennt beide; [dropNext] lässt die nächsten n Nachrichten
/// dieser Richtung verschwinden; [onSend] sieht jede Nachricht (zum Aufzeichnen und Verändern).
class MemoryFrameChannel implements FrameChannel { static (MemoryFrameChannel, MemoryFrameChannel) pair(); void cut(); void dropNext(int n);
  Uint8List? Function(Uint8List frame)? onSend; }

// remote/secure_link.dart
class DeviceIdentity { final String deviceId; final Uint8List key; final String installId; }
class LinkRefused implements Exception { final String reason; final String? requiredApp; }   // reason: 'silent' | 'version'
/// Eine fertige, verschlüsselte Verbindung. [messages] endet, wenn die Verbindung endet oder ein Siegel nicht passt.
class SecureLink { Stream<Map<String, dynamic>> get messages; void send(Map<String, dynamic> message); Future<void> close(); String? get remoteAddress; }
/// Handgerät: begrüßt die Kassa. Wirft LinkRefused('silent'), wenn die Kassa ohne Antwort schließt oder [timeout]
/// (3 s) vergeht, LinkRefused('version', requiredApp) bei anderer Version.
Future<({SecureLink link, int number, String registerName})> openLink(FrameChannel channel,
    {required DeviceIdentity identity, required String appVersion, Duration timeout});
/// Kassa: nimmt eine Begrüßung an. [lookup] gibt den Schlüssel des Geräts, null für unbekannt oder entfernt;
/// [bind] bindet die Installation (false: ablehnen). null: abgelehnt, nichts gesendet, Verbindung zu.
Future<({SecureLink link, String deviceId})?> acceptLink(FrameChannel channel,
    {required Future<Uint8List?> Function(String deviceId) lookup, required Future<bool> Function(String deviceId, String installId) bind,
     required String appVersion, required Future<({int number, String name})> Function(String deviceId) info, Duration timeout});
```

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('PairingCode: encode und tryParse; ein fremder QR-Code, abgeschnittener Text, v 2, Schlüssel mit 31 Bytes, Anschluss 0 ergeben null', ...);
test('SocketFrameChannel über 127.0.0.1: drei Nachrichten kommen einzeln an, auch wenn sie in Stücken oder zusammen gesendet werden; Länge über 4 MiB schließt', ...);
test('MemoryFrameChannel: cut beendet beide Enden; dropNext lässt Nachrichten verschwinden', ...);
test('Prüfwert: die zwei Schlüssel der Sitzung und die ersten zwei Nachrichten sind genau die Bytes aus dem Plan', ...);
test('openLink und acceptLink: beide Seiten lesen, was die andere sendet; number und name kommen an', ...);
test('unbekanntes Gerät, falscher Schlüssel, entferntes Gerät, andere Installation: acceptLink ist null, auf der Leitung liegt kein Byte von der Kassa, openLink wirft LinkRefused silent', ...);
test('andere App-Version oder proto 2: openLink wirft LinkRefused version mit der Version der Kassa', ...);
test('eine aufgezeichnete Nachricht noch einmal, eine veränderte, eine ausgelassene, zwei vertauschte: messages endet, nichts davon kommt als Nachricht an', ...);
test('eine aufgezeichnete Begrüßung noch einmal an eine neue Verbindung: Die Kassa antwortet, aber was der Angreifer danach sendet, kommt nie als Nachricht an', ...);
test('Nachricht mit v 2 oder ohne v: Verbindung zu', ...);
test('1000 Nachrichten in beide Richtungen, auch 1 MiB groß: alle kommen in der Reihenfolge an', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.** AES-GCM mit `pointycastle` (`GCMBlockCipher(AESEngine())`, Siegel 128 Bit), HKDF mit `crypto` (`Hmac(sha256, …)`).
- [ ] **Step 4: Laufen lassen** und `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 4: Verschlüsselte Verbindung zwischen Handgerät und Kassa`.

### Task 5: Der Stand für das Handgerät

Spec 5.1, 5.5 (eine Wahrheit, Speisekarte ändert sich).

**Files:**
- Create: `app/lib/remote/mirror.dart`, `app/lib/remote/mirror_wire.dart`, `app/lib/remote/mirror_publisher.dart`, `app/test/remote/mirror_wire_test.dart`, `app/test/remote/mirror_test.dart`, `app/test/remote/mirror_publisher_test.dart`

**Interfaces (Produces):**

```dart
// remote/mirror.dart
class MirrorConfig { final int tableCount; final List<Room> rooms; final bool coursesEnabled; final TableAccess tableAccess;
  final bool logoutAfterOrder; final bool orderCancelChefOnly; }
class MissingSlip { final String slipId, orderId, station; }
class RegisterMirror { final int seq; final DateTime at; final Catalog catalog; final String menuStamp; final MenuDictionary dictionary;
  final List<Staff> staff; final MirrorConfig config; final Set<String> soldOut; final List<Order> orders; final List<MissingSlip> missingSlips;
  /// Wirft MirrorGapException, wenn change.seq nicht seq + 1 ist.
  RegisterMirror apply(MirrorChange change);
  Map<String, dynamic> toJson(); static RegisterMirror fromJson(Map<String, dynamic> json); }
class MirrorChange { final int seq; final DateTime at; /* jeder Abschnitt wahlfrei: */ catalog + menuStamp, dictionary, staff, config, soldOut,
  missingSlips, ordersPut (List<Order>), ordersDrop (List<String>);
  Map<String, dynamic> toJson(); static MirrorChange fromJson(Map<String, dynamic> json); }
/// Was sich von [from] zu [to] geändert hat, mit seq = from.seq + 1; null, wenn nichts.
MirrorChange? diffMirror(RegisterMirror from, RegisterMirror to);

// remote/mirror_wire.dart
/// Speisekarte ohne Fotos, Adresse und UID: Name des Betriebs, Kategorien, Artikel im Verkauf, Vorlagen der Extras.
Map<String, dynamic> catalogToWire(Catalog c); Catalog catalogFromWire(Map<String, dynamic> json);
/// 16 Hex-Zeichen: der Anfang von SHA-256 über das JSON von [catalogToWire].
String menuStampOf(Catalog c);
/// Bestellung ohne den Entwurf der Kassa und ohne die Kennung der Zahlung: `locked` ist nur ja oder nein.
Map<String, dynamic> orderToWire(Order o); Order orderFromWire(Map<String, dynamic> json);

// remote/mirror_publisher.dart
class MirrorPublisher {
  MirrorPublisher({required CatalogRepository catalog, required TranslationRepository translations, required StaffRepository staff,
      required SettingsRepository settings, required SoldOutRepository soldOut, required OrderRepository orders,
      required KitchenSlipRepository slips, required Clock clock, Duration settle = const Duration(milliseconds: 50)});
  /// Der Stand von jetzt (frisch gelesen beim ersten Aufruf, danach der gehaltene).
  Future<RegisterMirror> current();
  /// Jede Änderung nach [current]. Änderungen, die innerhalb von [settle] kommen, sind eine.
  Stream<MirrorChange> get changes;
  Future<void> close();
}
```

Im Stand stehen nur offene Bestellungen. Eine Bestellung, die an der Kassa nur einen Entwurf hat, steht darin ohne Zeilen (der Tisch ist besetzt und hat eine zuständige Person). Personen stehen mit Kennung, Name und Rolle darin, nie mit PIN. `orderFromWire` gibt eine `Order` mit leerem Entwurf und, wenn gesperrt, mit `lockedByPaymentId: 'locked'`.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('catalogToWire und zurück: Artikel, Preise, Pfand, Steuersatz, Extras mit Aufpreis und Pflicht, Allergene, Reihenfolge sind gleich; kein Foto, keine Adresse, keine UID im JSON', ...);
test('menuStampOf: gleich für dieselbe Speisekarte; anders nach Preis, Name, neuem Artikel, "nicht im Verkauf", geändertem Extra; gleich nach "ausverkauft"', ...);
test('orderToWire und zurück: Zeilen, Mengen (bestellt, storniert, bezahlt), Gang, abgerufener Gang, Gründe, zuständige Person, gesperrt; openCents, waitingCourses, rounds rechnen gleich wie am Original', ...);
test('im JSON eines Stands steht nirgends "pin", "draft" oder eine Kennung einer Zahlung', ...);
test('RegisterMirror toJson und fromJson; apply mit jedem Abschnitt einzeln; ordersPut ersetzt oder fügt an, ordersDrop entfernt; Lücke in seq wirft', ...);
test('diffMirror: nichts geändert ist null; from.apply(diffMirror(from, to)) ist gleich to (zwanzig Paare aus einem Zufallsabend)', ...);
test('MirrorPublisher: Runde, Storno, Gang, Wechsel, Übergabe, Ende einer Bestellung, "ausverkauft", Einstellung "Nur wer zuständig ist", neue Person, geänderter Preis, gescheiterter Küchenbon: je eine Änderung mit genau dem betroffenen Abschnitt', ...);
test('zehn Änderungen in 20 ms sind eine Änderung; current und alle changes der Reihe nach ergeben den Stand der Datenbank', ...);
test('2000 Artikel mit Extras und vier Sprachen, 60 offene Bestellungen: das JSON des Stands ist kleiner als 3 MiB', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen** und `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 5: Stand und Änderungen für das Handgerät`.

### Task 6: Die Zentrale an der Kassa

Spec 5.2, 5.5, 5.6, 7.

**Files:**
- Create: `app/lib/remote/handheld_keys.dart`, `app/lib/remote/hub.dart`, `app/lib/remote/hub_listener.dart`, `app/test/remote/hub_test.dart`, `app/test/remote/hub_listener_test.dart`

**Nachrichten (JSON, jede mit `"v":1` und `"t"`):**

| Richtung | `t` | Felder | Bedeutung |
| --- | --- | --- | --- |
| H an K | `ping` | | Lebenszeichen alle 2 s |
| K an H | `pong` | | |
| K an H | `state` | `mirror` | Der ganze Stand, gleich nach der ersten gültigen Nachricht des Handgeräts |
| K an H | `change` | `change` | Eine Änderung |
| H an K | `login` | `pin` | |
| K an H | `loginResult` | `ok`, bei ja `staff {id,name,role}`, `token`; bei nein `reason` (`wrongPin`, `paused`), `retrySeconds` | |
| H an K | `resume` | `token` | Nach neuem Verbinden: dieselbe Person ohne PIN |
| K an H | `resumeResult` | `ok`, `staff` | nein: zur PIN |
| H an K | `logout` | | |
| K an H | `sessionEnded` | | Die Person gibt es nicht mehr: zur PIN |
| H an K | `cmd` | `id`, `c` (Auftrag) | Nur angemeldet, sonst Antwort `notAllowed` |
| K an H | `answer` | `id`, `a` (Antwort) | |
| H an K | `ask` | `id` | "Kennst du diesen Auftrag?" |
| K an H | `askResult` | `id`, `known`, `a` | |
| K an H | `notice` | `k` (`interimFailed`), `orderId` | Die Zwischenrechnung druckt nicht |
| K an H | `removed` | | Das Gerät wurde entfernt; danach schließt die Kassa |

**Interfaces:**
- Consumes: `acceptLink`, `SecureLink`, `PairingCode` (Task 4); `MirrorPublisher` (Task 5); `CommandRunner` (Task 2); `HandheldRepository` (Task 1).
- Produces:

```dart
// remote/handheld_keys.dart
abstract interface class HandheldKeys {                       // an der Kassa: ein Schlüssel je Gerät
  Future<Uint8List?> keyOf(String deviceId); Future<void> put(String deviceId, Uint8List key); Future<void> delete(String deviceId); }
class SecureHandheldKeys implements HandheldKeys { const SecureHandheldKeys([FlutterSecureStorage storage = kassaSecureStorage]); }
class MemoryHandheldKeys implements HandheldKeys {}
abstract interface class IdentityStore {                      // am Handgerät: das eigene Gerät
  Future<DeviceIdentity?> read(); Future<void> write(DeviceIdentity identity); Future<void> clear(); }
class SecureIdentityStore implements IdentityStore {}  class MemoryIdentityStore implements IdentityStore {}

// remote/hub.dart
class HubPresence { final String handheldId; final int number; final bool connected; final DateTime? lastSeenAt; final String? staffName; }
class HandheldHub {
  HandheldHub({required HandheldRepository handhelds, required HandheldKeys keys, required StaffRepository staff,
      required CommandRunner runner, required MirrorPublisher publisher, required Future<String> Function() businessName,
      required Clock clock, required String appVersion, Random? random});
  /// Eine neue Verbindung (vom Lauscher oder aus einem Test). Kehrt zurück, wenn sie zu Ende ist.
  Future<void> attach(FrameChannel channel);
  /// Je gekoppeltem, nicht entferntem Gerät eine Zeile, nach Nummer.
  ValueListenable<List<HubPresence>> get presence;
  /// Legt Zeile und Schlüssel für ein neues Gerät an (gilt [pairingValid]) und gibt den Code für den QR.
  Future<PairingCode> startPairing({required List<String> addresses, required int port});
  /// Meldet einmal, sobald das Gerät von [code] zum ersten Mal verbunden ist.
  Future<void> paired(PairingCode code);
  Future<void> remove(String handheldId);      // sendet `removed`, schließt, sperrt
  Future<void> restore(String handheldId);
  /// Sagt dem Handgerät, dass die Zwischenrechnung nicht gedruckt wurde (wenn es verbunden ist).
  void interimFailed(String handheldId, String orderId);
  Future<void> close();
}

// remote/hub_listener.dart
class HubListener {
  /// Lauscht auf TCP [port] (alle IPv4-Adressen) und reicht jede Verbindung an hub.attach.
  static Future<HubListener> bind(HandheldHub hub, {int port = handheldPort, InternetAddress? address});
  int get port;
  /// Prüft, ob der Anschluss noch lebt (verbindet sich kurz mit sich selbst); wenn nicht, lauscht neu auf demselben Anschluss.
  Future<void> ensureAlive();
  Future<void> close();
}
```

Regeln der Zentrale: Ein Gerät gilt als verbunden, sobald nach der Begrüßung die erste gültige Nachricht da ist; erst dann ersetzt die neue Verbindung eine alte desselben Geräts, und erst dann wird `touch` gerufen. Von der ersetzten Verbindung wird ab dann nichts mehr gelesen und nichts mehr ausgeführt (ein Auftrag, der dort noch unterwegs war, kommt nie mehr an; so kann das Handgerät mit `ask` sicher klären, ob er da ist). Kommt 6 s lang nichts, schließt die Zentrale. `login` prüft mit `StaffRepository.findByPin`; nach `pinTries` falschen PINs eines Geräts gilt `pinPause` (auch nach neuem Verbinden; die Zeit kommt von der Uhr der Kassa). Das `token` (16 zufällige Bytes) gilt im Speicher der Zentrale, bis `logout`, Entfernen oder Neustart der Kassa. Vor jedem `cmd` liest die Zentrale die Person frisch; gibt es sie nicht mehr: `sessionEnded`, kein Auftrag. `cmd` und `ask` laufen über `runner.run` und `runner.known`. `state` kommt erst, wenn die Verbindung gilt (nach der ersten gültigen Nachricht des Handgeräts; es schickt gleich nach der Begrüßung ein `ping`), danach jede Änderung in ihrer Reihenfolge. Vorher liest die Zentrale für diese Verbindung keinen Stand und hält keinen Strom; je Gerät gibt es höchstens eine Verbindung, die noch nicht gilt (eine neue schließt die alte wartende). So bekommt, wer nur eine mitgeschnittene Begrüßung wiederholt, nie mehr als die kurze Antwort. `login` nimmt nur vier Ziffern (alles andere ist `wrongPin`, ohne Suche); mehr als 32 offene Nachrichten einer Verbindung beenden sie. Beim Start und nach jedem Koppeln und Entfernen ruft die Zentrale `handhelds.purge()` und löscht die Schlüssel der gelöschten Zeilen.

- [ ] **Step 1: Tests schreiben, die scheitern** (ein Handgerät ist im Test ein `openLink` über `MemoryFrameChannel` und rohe Nachrichten)

```dart
test('startPairing legt Zeile und Schlüssel an; der Code trägt Nummer, Name, Adressen; paired meldet beim ersten Verbinden', ...);
test('nach fünf Minuten (Uhr der Kassa) wird der Code abgelehnt, ohne ein Byte; die Uhr des Handgeräts spielt keine Rolle', ...);
test('ein zweites Gerät mit demselben Code (andere Installation) wird abgelehnt', ...);
test('nach der Begrüßung kommt state mit dem Stand der Datenbank; eine Runde an der Kassa kommt als change', ...);
test('login: richtige PIN gibt staff und token; falsche wrongPin; nach fünf falschen paused mit retrySeconds; nach einer Minute geht es wieder; die Pause gilt auch nach neuem Verbinden', ...);
test('resume mit token nach neuem Verbinden: dieselbe Person; nach logout, nach restore oder mit erfundenem token: nein', ...);
test('cmd ohne Anmeldung: notAllowed; angemeldet: Antwort des Runners; derselbe cmd auf einer neuen Verbindung: dieselbe Antwort, einmal ausgeführt', ...);
test('ask: bekannte Nummer mit Antwort, unbekannte known false', ...);
test('die Person wird an der Kassa gelöscht: der nächste cmd wird nicht ausgeführt, sessionEnded kommt; ein früherer Chef bekommt bei cancel notAllowed', ...);
test('remove: das Gerät bekommt removed und wird getrennt; neues Verbinden wird ohne ein Byte abgelehnt; restore lässt es wieder herein; nach einer Minute ist der Schlüssel gelöscht', ...);
test('presence: verbunden mit Name der Person; nach 6 s ohne Nachricht getrennt mit lastSeenAt', ...);
test('eine aufgezeichnete Begrüßung trennt die lebende Verbindung des echten Geräts nicht', ...);
test('das Gerät verbindet sich neu, während auf der alten Verbindung noch ein cmd unterwegs ist: kommt er vor dem Ersetzen an, kennt ask ihn; kommt er danach an, wird er nie ausgeführt', ...);
test('acht Geräte zugleich, je 50 Aufträge: jeder Stand am Ende gleich dem der Datenbank', ...);
test('HubListener über 127.0.0.1 (Anschluss 0): ein Gerät verbindet sich über einen echten Socket; nach close des inneren Sockets lauscht ensureAlive neu auf demselben Anschluss, das Gerät kommt mit resume ohne PIN wieder', ...);
test('interimFailed schickt notice an genau dieses Gerät', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/remote/` ganz und `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 6: Zentrale für Handgeräte an der Kassa`.

### Task 7: Das Handgerät ohne Bildschirm

Spec 5.2 (Wiederfinden), 5.3 (Keine Verbindung), 5.5, 8.5.

**Files:**
- Create: `app/lib/remote/finder.dart`, `app/lib/remote/client.dart`, `app/lib/features/handheld/handheld_drafts.dart`, `app/test/remote/finder_test.dart`, `app/test/remote/client_test.dart`, `app/test/features/handheld/handheld_drafts_test.dart`

**Wiederfinden (fest):** Anfrage als UDP an `finderPort`: `0x11 | deviceId (16) | nonce (12) | GCM(deviceKey, nonce, aad = "kassa-hh1-find" + deviceId, 16 zufällige Bytes)`. Antwort der Kassa an den Absender: `0x12 | nonce (12) | GCM(deviceKey, nonce, aad = "kassa-hh1-here" + deviceId, dieselben 16 Bytes + Anschluss (2 Bytes, big endian))`. Die Kassa antwortet nur auf ein gültiges Siegel eines gekoppelten, nicht entfernten Geräts. Reihenfolge am Handgerät, zusammen höchstens zehn Sekunden: (1) die zuletzt bekannte Adresse, 1,5 s; (2) Anfrage an `255.255.255.255` und an die Broadcast-Adresse jedes eigenen IPv4-Netzes, 1,5 s warten; (3) jede Adresse der eigenen /24-Netze auf `handheldPort` (32 zugleich, je 400 ms), an jeder, die annimmt, die echte Begrüßung.

**Interfaces:**
- Consumes: `openLink`, `DeviceIdentity`, `LinkRefused` (Task 4); `RegisterMirror`, `MirrorChange` (Task 5); `RemoteCommand`, `RemoteAnswer` (Task 2); Nachrichten aus Task 6; `HandheldDraftRepository` (Task 1).
- Produces:

```dart
// remote/finder.dart
class FinderResponder {      // Kassa
  static Future<FinderResponder> bind({required Future<Uint8List?> Function(String deviceId) lookup, required int tcpPort,
      int port = finderPort, InternetAddress? address});
  Future<void> close(); }
abstract interface class RegisterFinder { /// Die Adresse der Kassa oder null nach höchstens zehn Sekunden.
  Future<String?> find({required DeviceIdentity identity, String? lastAddress}); }
class LanRegisterFinder implements RegisterFinder {
  LanRegisterFinder({int tcpPort = handheldPort, int udpPort = finderPort, Future<List<String>> Function()? ownAddresses}); }

// remote/client.dart
enum LinkPhase { connecting, online, offline, notFound, unknownDevice, removed, versionMismatch }
class ClientState { final LinkPhase phase; final RegisterMirror? mirror; final Staff? staff; final String? requiredApp;
  final int? pinRetrySeconds; final String? registerName; final int? number; }
sealed class LoginResult {}   // LoginOk(staff) | LoginWrongPin() | LoginPaused(seconds) | LoginNoLink()
class HandheldClient {
  HandheldClient({required Future<FrameChannel> Function(String address) dial, required IdentityStore identities,
      required RegisterFinder finder, required String appVersion,
      required Future<void> Function(String address) onAddress,          // neue Adresse der Kassa merken
      void Function(String kind, String orderId)? onNotice,
      Duration ping = pingEvery, Duration silence = silenceLimit, Duration answer = answerTimeout});
  ValueListenable<ClientState> get state;
  /// Beginnt zu verbinden und hört nicht auf, es wieder zu versuchen (alle 2 s die bekannte Adresse, alle 10 s suchen),
  /// bei `removed`, `unknownDevice`, `versionMismatch` nur noch still alle 10 s (die Phase bleibt, bis es gelingt).
  void start({String? lastAddress});
  void searchAgain();
  Future<LoginResult> login(String pin);
  void logout();
  /// Sendet den Auftrag. null: keine Antwort (keine Verbindung oder [answer] lang still). Wiederholt nie von selbst.
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command);
  /// Fragt die Kassa nach dem Auftrag. `(known: false)`: sie kennt ihn nicht. null: keine Verbindung.
  Future<({bool known, RemoteAnswer? answer})?> ask(String commandId);
  Future<void> stop();
}

// features/handheld/handheld_drafts.dart
class HandheldDraft { final String place; final Cart cart; final bool inDoubt; final List<String> droppedNames; }
/// "Neu" je Platz am Handgerät: im Speicher und in handheld_drafts.
class HandheldDrafts {
  HandheldDrafts({required HandheldDraftRepository repo, required HandheldClient client, required Uuid uuid});
  ValueListenable<Map<String, HandheldDraft>> get drafts;
  Future<void> load();                                   // beim Start: liest alle, mit der Speisekarte des Stands, sobald er da ist
  Future<void> update(String place, Cart Function(Cart) change);   // tut nichts, solange der Platz inDoubt ist
  /// "Bestellen": merkt den Auftrag (setPending), sendet ihn, und je nach Antwort: ok leert "Neu";
  /// eine Ablehnung lässt "Neu" stehen und löscht den gemerkten Auftrag; keine Antwort lässt den Platz inDoubt.
  Future<PlaceOutcome> place(String place, RemotePlace target);
  /// Klärt jeden Platz, der inDoubt ist, mit client.ask: bekannt und ok leert "Neu", bekannt und abgelehnt oder
  /// unbekannt gibt "Neu" wieder frei. Sendet nie den Auftrag selbst noch einmal.
  Future<void> resolveDoubts();
  /// Die Speisekarte hat sich geändert: jeden Entwurf neu binden; weggefallene Artikel mit Namen merken.
  void rebind(Catalog catalog);
}
sealed class PlaceOutcome {}   // Placed(orderId, kind, number) | Refused(Refusal, data) | NoAnswer() | Blocked(soldOutNames, droppedNames)
```

Regeln des Handgeräts: Gleich nach der Begrüßung schickt es ein `ping`; erst darauf schickt die Kassa `state`. Die Kopie ändert sich nur durch `state` und `change`. Eine Lücke in `seq` trennt und verbindet neu. Ohne Nachricht für `silence`: Verbindung zu, Phase `offline`; der Stand bleibt stehen (er trägt `at`, die Uhr der Kassa). Nach neuem Verbinden: `resume` mit dem Token, dann `resolveDoubts`. Lehnt die Kassa `resume` ab oder kommt `sessionEnded`: `staff` ist null (zur PIN), "Neu" bleibt. Schließt die Kassa bei der Begrüßung ohne Antwort, versucht es das Handgerät im Abstand von 2 s noch zweimal; erst das dritte stille Schließen hintereinander ist `unknownDevice` (ein stilles Schließen sieht das Handgerät auch, wenn die Kassa gerade neu startet oder viele Geräte zugleich kommen). In `unknownDevice`, `removed` und `versionMismatch` versucht es das Handgerät still alle 10 s weiter; gelingt es ("Rückgängig" an der Kassa, neue Version), ist es wieder `online`. Findet die Suche die Kassa in zehn Sekunden nicht, ist die Phase `notFound`, auch nach einem Abriss (der Stand bleibt stehen); es sucht weiter. Ein Platz in Zweifel wird geklärt, sobald es geht: gleich nach einem "Bestellen" ohne Antwort auf derselben Verbindung (`ask`), nach `ask` ohne Antwort alle 2 s wieder, beim Laden, wenn die Verbindung schon steht, und nach jedem neuen Verbinden. `known` ohne Antwort dazu lässt den Platz in Zweifel. Jeder Versuch zu verbinden hat eine Frist (`answer`). `place` prüft vor dem Senden: Verbindung da, kein Artikel in "Neu" ausverkauft (laut Stand), keine weggefallenen Artikel, die noch nicht gezeigt wurden; sonst `Blocked` oder `NoAnswer`, ohne zu senden. Die Nummer des Auftrags entsteht beim Tipp auf "Bestellen" (`uuid.v4()`).

- [ ] **Step 1: Tests schreiben, die scheitern** (die Kassa ist im Test die echte `HandheldHub` mit einer Datenbank im Speicher, verbunden über `MemoryFrameChannel`)

```dart
test('FinderResponder und LanRegisterFinder über 127.0.0.1: gültige Anfrage bekommt den Anschluss; falscher Schlüssel, entferntes Gerät, verändertes Paket bekommen nichts', ...);
test('find: die zuletzt bekannte Adresse zuerst; sonst UDP; sonst die Suche im eigenen Netz; nichts da: null nach höchstens zehn Sekunden (falsche Uhr)', ...);
test('start: Phase connecting, dann online mit Stand, Name der Kassa und Nummer; onAddress bekommt die Adresse', ...);
test('Änderungen an der Kassa kommen an; der Stand am Handgerät ist nach jeder gleich dem der Kassa', ...);
test('login, logout; falsche PIN; Pause mit Sekunden; ohne Verbindung LoginNoLink', ...);
test('Verbindung reißt: nach 5 s Phase offline, der Stand und at bleiben; sie kommt wieder: online, dieselbe Person ohne PIN', ...);
test('die Kassa startet neu (neue Zentrale, dieselbe Datenbank): online, aber staff null', ...);
test('die Adresse der Kassa hat sich geändert: der Finder liefert die neue, onAddress merkt sie', ...);
test('entfernt, während verbunden: Phase removed; entfernt, während getrennt: unknownDevice erst nach dem dritten stillen Schließen; nach restore an der Kassa kommt das Gerät von selbst wieder online', ...);
test('die Kassa schließt einmal still (Zentrale gerade zu, Lauscher offen): das Handgerät bleibt nicht hängen, der nächste Versuch gelingt', ...);
test('andere Version: Phase versionMismatch mit der Version der Kassa; hat die Kassa später dieselbe Version, kommt das Gerät von selbst online', ...);
test('nach einem Abriss findet die Suche die Kassa nicht: Phase notFound, der Stand bleibt; die Kassa ist wieder da: online', ...);
test('die Antwort kommt zu spät, die Verbindung bleibt: der Platz wird ohne neues Verbinden geklärt, die Kassa hat genau eine Runde; ask ohne Antwort: wieder fragen; known ohne Antwort: bleibt in Zweifel', ...);
test('die App endet zwischen dem Merken des Auftrags und dem Senden: nach dem Start klärt ask (unbekannt), "Neu" ist frei und unverändert', ...);
test('eine Lücke in seq: das Handgerät trennt, verbindet neu und hat danach den Stand der Kassa', ...);
test('send: Antwort kommt; Verbindung weg oder 5 s still: null; es wird nie von selbst noch einmal gesendet (die Kassa sieht genau eine Nachricht cmd)', ...);
test('Entwurf: update speichert; nach neuem Aufbau aus der Datenbank ist "Neu" wieder da', ...);
test('place ok: "Neu" ist leer, die Bestellung steht im Stand; Ablehnung menuChanged: "Neu" bleibt mit den neuen Preisen, der nächste Tipp hat eine neue Nummer', ...);
test('place, die Antwort geht verloren: inDoubt, update tut nichts; nach neuem Verbinden klärt resolveDoubts: die Runde ist an der Kassa, "Neu" ist leer, keine zweite Runde', ...);
test('place, der Auftrag geht verloren: inDoubt; resolveDoubts: unbekannt, "Neu" ist wieder frei und unverändert, die Kassa hat keine Runde', ...);
test('die App wird beendet, während ein Platz inDoubt ist (neue HandheldDrafts auf derselben Datenbank): weiter inDoubt, bis resolveDoubts klärt', ...);
test('ohne Verbindung: update geht weiter, place sendet nichts und gibt NoAnswer; nach neuem Verbinden wird nichts von selbst gesendet', ...);
test('ein Artikel in "Neu" wird ausverkauft: place gibt Blocked mit seinem Namen, sendet nichts; ein Artikel fällt weg: rebind merkt den Namen, place gibt einmal Blocked, danach geht es ohne ihn', ...);
test('die Uhr des Handgeräts geht drei Stunden vor: nichts ändert sich an Phase, Stand und Antworten', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/remote/` ganz und `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 7: Handgerät verbindet sich, hält den Stand, sendet Aufträge`.

### Task 8: Drei Programme in einem Test

Spec 7.

**Files:**
- Create: `app/test/support/remote_harness.dart`, `app/test/remote/evening_test.dart`, `app/test/remote/remote_random_test.dart`, `app/test/remote/register_crash_test.dart`, `app/test/remote/large_menu_test.dart`

**Interfaces (Produces, nur für Tests):**

```dart
// test/support/remote_harness.dart
class RegisterUnderTest { KassaDatabase db; OrderRepository orders; HandheldHub hub; FakeKitchenPrinter printer; /* … */
  static Future<RegisterUnderTest> start({File? file}); Future<void> crash(); /* schließt ohne Aufräumen */ }
class HandheldUnderTest { HandheldClient client; HandheldDrafts drafts; MemoryFrameChannel? wire; /* … */
  static Future<HandheldUnderTest> pair(RegisterUnderTest register, {required String pin}); void cutWire(); void dropAnswers(int n); }
/// true, wenn der Stand des Handgeräts gleich dem der Datenbank der Kassa ist (als JSON verglichen, ohne seq und at).
Future<bool> sameState(RegisterUnderTest r, HandheldUnderTest h);
```

- [ ] **Step 1: Tests schreiben**

```dart
test('ein Abend: Anna und Ben mit je einem Handgerät, Chef an der Kassa; bestellen an acht Tischen, Gang abrufen, stornieren, Tisch wechseln, übergeben, an der Kassa kassieren. Am Ende zeigen alle drei denselben Stand; das Protokoll der Kassa hat lückenlose Nummern; jede Runde hat genau einen Zettel je Station', ...);
test('die Kassa kassiert Tisch 3 mit Karte (Schloss), während ein Handgerät an Tisch 4 bestellt: Der Küchenbon für Tisch 4 druckt, die Zahlung läuft durch; ein Auftrag an Tisch 3 bekommt locked', ...);
test('Zufall (Samen fest): 1000 Aufträge von drei Handgeräten und der Kassa, mit abgerissenen Verbindungen, verlorenen Antworten, verlorenen Aufträgen und wiederholten Tipps. Keine Runde doppelt, keine bestätigte fehlt, kein Platz bleibt inDoubt, jede Kopie ist gleich dem Stand der Kassa, replayOrder wirft nie', ...);
test('Absturz der Kassa mitten in einem Auftrag (Datenbank in einer Datei, die Zentrale wird nach dem Schreiben der Zeilen und vor der Antwort beendet): nach dem Neustart ist der Auftrag ganz da oder gar nicht; das Handgerät verbindet sich von selbst, klärt den Zweifel und hat am Ende genau eine Runde', ...);
test('2000 Artikel, vier Sprachen, 60 offene Bestellungen: Koppeln, Stand und eine Runde gehen; der Stand am Handgerät ist gleich; das Verschicken des Stands hält den Ereignislauf der Kassa nie länger als 200 ms am Stück an', ...);
test('ohne Handgerät: nach einem Abend an der Kassa allein gibt es keine Zentrale, keinen Lauscher und keine Zeile in handhelds', ...);
```

- [ ] **Step 2: Laufen lassen.** Jeder rote Test ist ein Fehler in Task 2, 4, 5, 6 oder 7 und wird dort behoben (im Bericht nennen, was es war).
- [ ] **Step 3: Laufen lassen**, `test/remote/` ganz, dreimal hintereinander (kein Test darf wackeln).
- [ ] **Step 4: Commit** `Stufe 4b-1 Task 8: Kassa und Handgeräte im Ganzen geprüft`.

### Task 9: Kamera, Hochformat, Bildschirm an

Spec 3 (Geräte, Querformat), 5.2.

**Files:**
- Create: `app/lib/devices/qr_scanner.dart`, `app/lib/devices/screen_on.dart`, `app/lib/core/orientation_policy.dart`, `app/android/app/src/main/kotlin/io/github/n1kob1ko/kassa/ScreenChannel.kt`, `app/test/core/orientation_policy_test.dart`, `app/test/devices/screen_on_test.dart`, `app/test/android_camera_test.dart`
- Modify: `app/pubspec.yaml` (`mobile_scanner`), `app/android/app/src/main/AndroidManifest.xml`, `MainActivity.kt`, `app/lib/app.dart`, `app/lib/main.dart`

**Interfaces (Produces):**

```dart
// core/orientation_policy.dart
/// Handgerät: nur hochkant. Noch nicht eingerichtet und kurze Seite unter 600 dp: nur hochkant. Sonst quer (beide).
List<DeviceOrientation> orientationsFor({required DeviceRole role, required bool setUp, required double shortestSideDp});

// devices/qr_scanner.dart
/// Baut das Bild der Kamera. [onCode] bekommt jeden gelesenen Text; [onDenied], wenn die Kamera nicht erlaubt ist.
typedef QrScanBuilder = Widget Function({required void Function(String text) onCode, required VoidCallback onDenied});
final qrScanBuilderProvider = Provider<QrScanBuilder>(...);   // in der App: mobile_scanner; Tests setzen eine Attrappe ein

// devices/screen_on.dart
abstract interface class ScreenOn { Future<void> set(bool on); }
class ChannelScreenOn implements ScreenOn {}     // MethodChannel 'kassa/screen', Methode 'keepOn' mit bool; ohne Android: nichts
final screenOnProvider = Provider<ScreenOn>(...);
```

Im Manifest: `<uses-permission android:name="android.permission.CAMERA"/>` und `<uses-feature android:name="android.hardware.camera" android:required="false"/>` (ein Tablet ohne Kamera kann die App weiter installieren). `android:screenOrientation="sensorLandscape"` bleibt stehen; `main.dart` setzt vor dem Start weiter Querformat. Neu setzt `app.dart` die Lage nach `orientationsFor`, sobald Rolle, Einrichtung und Größe bekannt sind, und bei jeder Änderung. `mobile_scanner` in der Fassung, die den Leser mitbringt (die Vorgabe des Pakets; nicht die Fassung, die Google Play-Dienste braucht: Geräte aus China haben sie oft nicht). Vor dem Einbau die Anleitung der aufgelösten Version lesen.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
test('orientationsFor: Handgerät hochkant, auch am Tablet; Kassa quer, auch am Telefon; nicht eingerichtet am Telefon (kurze Seite 360) hochkant, am Tablet (kurze Seite 600) quer', ...);
testWidgets('die App setzt beim Wechsel der Rolle auf Handgerät hochkant (SystemChrome-Aufruf aufgezeichnet); eine Kassa setzt nie hochkant', ...);
test('ChannelScreenOn ruft keepOn mit true und false; ein Fehler des Kanals wirft nicht', ...);
test('AndroidManifest: CAMERA steht darin; die Kamera ist nicht Pflicht; sensorLandscape steht weiter an der Activity', ...);
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/android_backup_test.dart test/android_usb_filter_test.dart test/widget_test.dart` und `flutter analyze`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 9: Kamera für den Code, Hochformat für das Handgerät, Bildschirm an`.

Nach dieser Aufgabe baut der Steuernde einmal die Installationsdatei (`KASSA_ALLOW_NO_SUMUP=1 tool/build_apk.sh arm64`), um zu sehen, dass das neue Paket in der Cloud baut. Scheitert der Bau, geht die Aufgabe mit dem Fehler zurück.

### Task 10: Erster Start: "Als Handgerät verbinden"

Spec 5.1, 5.2 (Am Handgerät).

**Files:**
- Create: `app/lib/remote/remote_providers.dart`, `app/lib/features/handheld/handheld_scan_screen.dart`, `app/lib/features/handheld/handheld_home.dart`, `app/lib/features/handheld/link_status.dart`, `app/test/features/handheld/handheld_scan_test.dart`, `app/test/golden/handheld_setup_golden_test.dart`
- Modify: `app/lib/features/setup/setup_screen.dart`, `app/lib/app.dart`, `app/lib/features/login/session.dart`, `l10n/app_*.arb`

**Interfaces:**
- Consumes: `qrScanBuilderProvider`, `orientationsFor` (Task 9); `PairingCode`, `openLink` (Task 4); `HandheldClient`, `HandheldDrafts`, `LanRegisterFinder`, `IdentityStore` (Task 6, 7); `SettingsRepository.becomeHandheld` (Task 1).
- Produces:

```dart
// remote/remote_providers.dart (Handgerät)
final identityStoreProvider = Provider<IdentityStore>(...);
final dialProvider = Provider<Future<FrameChannel> Function(String address)>(...);   // TCP an handheldPort, 1,5 s
final handheldClientProvider = Provider<HandheldClient>(...);      // startet mit der gemerkten Adresse, sobald die Rolle Handgerät ist
final clientStateProvider = Provider<ClientState>(...);            // folgt client.state
final mirrorProvider = Provider<RegisterMirror?>(...);
final handheldDraftsProvider = Provider<HandheldDrafts>(...);

// features/login/session.dart: neue Methode
/// Übernimmt die Person, die die Kassa nach der PIN am Handgerät genannt hat; null meldet ab.
void adopt(Staff? staff);

// features/handheld/handheld_home.dart
/// Wurzel des Handgeräts. Zeigt je nach Phase und Anmeldung: Verbinden, PIN, Tische (Task 12), die gesperrten
/// Bildschirme (Task 15). In dieser Aufgabe: Verbinden und ein Platzhalter mit `Key('handheld-pin')`.
class HandheldHome extends ConsumerWidget {}
// features/handheld/link_status.dart
/// Kleine Zeile mit Punkt und Text: "Verbunden mit YICHI" (grün), "Verbinde …", "Keine Verbindung zur Kassa" (rot).
class LinkStatus extends ConsumerWidget {}
```

Ablauf: Am ersten Bildschirm steht als vierter Weg die Taste `setup-handheld` "Als Handgerät verbinden". Der Bildschirm passt hochkant auf 360 x 640 dp (er rollt, wenn nötig) und sieht am Tablet quer bis auf die neue Taste aus wie bisher. Die Taste öffnet `HandheldScanScreen`: das Bild der Kamera, darüber der Satz "Den Code an der Kassa scannen: Einstellungen, Handgeräte, Handgerät verbinden.", unten "Zurück". Ein gelesener Text, der kein Code der Kassa ist, ändert nichts. Bei einem Code: "Verbinde …", dann der Reihe nach jede Adresse des Codes versuchen (je 1,5 s) mit der echten Begrüßung und einer neuen `installId`. Gelingt es: Kennung, Schlüssel und Installation in den geschützten Speicher, `becomeHandheld`, dann drei Sekunden "Verbunden mit YICHI. Dieses Gerät ist Handgerät 2." (`handheld-paired`) und weiter zu `HandheldHome`. Scheitert es: ein Satz und die Taste `scan-again` "Noch einmal scannen". Die Sätze: keine Adresse nimmt an: "Die Kassa ist in diesem WLAN nicht erreichbar."; die Kassa schließt ohne Antwort: "Der Code gilt nicht mehr. An der Kassa einen neuen Code zeigen."; andere Version: "Dieses Handgerät braucht Version {version}."; Kamera nicht erlaubt: "Die Kassa darf die Kamera nicht verwenden." mit der Taste "Noch einmal". `_Home` in `app.dart` zeigt bei der Rolle Handgerät `HandheldHome` und fragt `setupCompleteProvider` dann nicht.

- [ ] **Step 1: Tests schreiben, die scheitern** (Kamera als Attrappe, die Kassa als echte Zentrale über `MemoryFrameChannel`)

```dart
testWidgets('der erste Bildschirm hat die Taste setup-handheld; die drei alten Wege gehen wie bisher', ...);
testWidgets('360 x 640 hochkant, Schrift 1,0 und 1,3: kein Überlauf, jede der vier Tasten ist erreichbar (rollen)', ...);
testWidgets('scannen eines gültigen Codes: "Verbunden mit YICHI. Dieses Gerät ist Handgerät 2.", die Rolle ist Handgerät, der Schlüssel liegt im geschützten Speicher und nicht in der Datenbank, danach steht handheld-pin', ...);
testWidgets('ein fremder QR-Code ändert nichts; ein abgelaufener Code zeigt "Der Code gilt nicht mehr …" und scan-again; keine Adresse erreichbar zeigt "… nicht erreichbar."; andere Version nennt die Version', ...);
testWidgets('die zweite Adresse des Codes nimmt an: verbunden, und diese Adresse ist gemerkt', ...);
testWidgets('Kamera nicht erlaubt: der Satz und "Noch einmal"; "Zurück" geht zum ersten Bildschirm, die Rolle bleibt Kassa', ...);
testWidgets('Neustart als Handgerät: HandheldHome steht ohne den ersten Bildschirm, LinkStatus zeigt erst "Verbinde …", dann "Verbunden mit YICHI"', ...);
testWidgets('eine Kassa (Rolle register) sieht nach dem Start nie HandheldHome', ...);
testWidgets('ein Handgerät startet keinen Abgleich mit dem Server, keine Signatur und keine Zentrale, und es schreibt keine Bestellung, keinen Bon und keinen Tag in seine Datenbank', ...);
// Bilder (neu): erster Bildschirm hochkant 360 x 640 hell; Scannen hell und dunkel; "Verbunden mit …" arabisch;
// Fehler "Der Code gilt nicht mehr" Schrift 1,3
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/golden/setup_golden_test.dart test/golden/pairing_golden_test.dart`, alle Tests unter `test/features/`, die `SetupScreen` aufbauen, `test/no_text_field_test.dart`, `test/l10n_review_test.dart`. Stelle S ist rot ohne Nikos Ja.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 10: Erster Start als Handgerät mit QR-Code`.

### Task 11: Karte "Handgeräte" an der Kassa

Spec 5.2 (An der Hauptkassa), 3 (Hauptkassa muss an sein).

**Files:**
- Create: `app/lib/features/settings/handheld_section.dart`, `app/lib/features/settings/handheld_pair_sheet.dart`, `app/test/features/handheld_section_test.dart`, `app/test/features/hub_lifecycle_test.dart`, `app/test/golden/handheld_settings_golden_test.dart`
- Modify: `app/lib/remote/remote_providers.dart`, `app/lib/features/settings/settings_screen.dart`, `app/lib/app.dart`, `l10n/app_*.arb`

**Interfaces (Produces):**

```dart
// remote/remote_providers.dart (Kassa)
final handheldKeysProvider = Provider<HandheldKeys>(...);
final commandRunnerProvider = Provider<CommandRunner>(...);   // printKitchen: orderKitchenProvider.printEvent (ohne zu warten);
    // printSlip: orderKitchenProvider.printSlip; printInterim: interimPrintProvider.print, bei Misserfolg hub.interimFailed
final mirrorPublisherProvider = Provider<MirrorPublisher>(...);
final handheldHubProvider = Provider<HandheldHub>(...);
/// Die eigenen IPv4-Adressen im WLAN (ohne 127.0.0.1), höchstens drei.
final ownAddressesProvider = Provider<Future<List<String>> Function()>(...);
/// Lauscht (TCP und UDP), solange die Rolle Kassa ist, die Art "Restaurant" und handhelds.watchLiveCount() über 0.
/// Sonst ist nichts offen. Bei AppLifecycleState.resumed: ensureAlive.
final hubListeningProvider = ...;
```

Die Karte `handheld-card` "Handgeräte" steht in den Einstellungen direkt unter der Karte "Mitarbeiter", nur bei "Restaurant" und nur für den Chef. Darin: ein Satz ("Kellner bestellen am Tisch mit einem Telefon. Die Kassa muss an sein."), die Taste `handheld-pair` "Handgerät verbinden", darunter je gekoppeltem Gerät eine Zeile `handheld-row-<nummer>`: "Handgerät 2", ein Punkt (grün "verbunden", grau "zuletzt gesehen um 19:42"), der Name der angemeldeten Person, die Taste "Entfernen". "Entfernen" sperrt sofort aus und zeigt "Handgerät 2 entfernt." mit "Rückgängig" (7 s; `restore`). "Handgerät verbinden" öffnet das Blatt `handheld-pair-sheet`: der QR-Code groß (mindestens 240 dp, immer dunkel auf hell, auch im dunklen Modus), der Satz "Am Handgerät die Kassa öffnen, 'Als Handgerät verbinden' tippen und diesen Code scannen.", "Der Code gilt fünf Minuten und für ein Gerät." und "Schließen". Ist die Kassa in keinem WLAN: kein Code, der Satz "Die Kassa ist in keinem WLAN." Sobald das Gerät verbunden ist, schließt das Blatt, und unten steht "Handgerät 2 ist verbunden." Nach fünf Minuten zeigt das Blatt "Der Code ist abgelaufen." und die Taste "Neuer Code". Solange mindestens ein Handgerät verbunden ist, bleibt der Bildschirm der Kassa an (`ScreenOn.set(true)`), sonst wie bisher.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('bei "Imbiss" und für Anna (kein Chef) gibt es handheld-card nicht; bei "Restaurant" für den Chef steht sie unter "Mitarbeiter"', ...);
testWidgets('"Handgerät verbinden" zeigt einen QR-Code, dessen Text PairingCode.tryParse liest; ein Handgerät verbindet sich damit: das Blatt schließt, die Zeile "Handgerät 1" steht mit grünem Punkt', ...);
testWidgets('ohne WLAN (keine eigene Adresse): kein Code, der Satz; nach fünf Minuten: "Der Code ist abgelaufen." und "Neuer Code"; "Schließen" vor dem Verbinden lässt keine Zeile in der Liste', ...);
testWidgets('Anna meldet sich am Handgerät an: ihr Name steht in der Zeile; die Verbindung reißt: grauer Punkt mit der Uhrzeit der Kassa', ...);
testWidgets('"Entfernen": die Zeile ist weg, das Gerät ist getrennt; "Rückgängig" bringt sie zurück, das Gerät verbindet sich wieder; ohne "Rückgängig" bleibt es ausgesperrt', ...);
test('ohne Zeile in handhelds lauscht nichts (ein Verbindungsversuch an handheldPort wird abgewiesen, finderPort ist frei); mit dem ersten startPairing lauscht die Kassa; nach dem Entfernen des letzten Geräts und purge nicht mehr', ...);
test('Art wechselt auf "Imbiss": der Lauscher schließt, die Zeilen in handhelds bleiben; zurück auf "Restaurant": er lauscht wieder', ...);
test('die Kassa kommt aus dem Hintergrund (resumed): ensureAlive wird gerufen; war der Anschluss tot, lauscht sie neu, das Handgerät ist ohne PIN wieder online', ...);
test('ScreenOn: true mit dem ersten verbundenen Gerät, false, wenn keines mehr verbunden ist; ohne Handgerät nie gerufen', ...);
test('ein Auftrag über die echten Provider: Küchenbon druckt am Küchendrucker (Attrappe), ohne dass ein Bildschirm der Kassa offen ist; scheitert die Zwischenrechnung, bekommt das Handgerät notice', ...);
// Bilder (neu): Karte ohne Gerät hell; mit zwei Geräten (eines verbunden mit Anna, eines grau) hell, dunkel, arabisch,
// 1024 x 600; Blatt mit Code hell und dunkel; "Der Code ist abgelaufen" Schrift 1,3
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/golden/settings_golden_test.dart test/golden/staff_settings_golden_test.dart test/golden/room_settings_golden_test.dart test/golden/station_settings_golden_test.dart`, alle `stufe_*_off_test.dart`. Stelle E ist rot ohne Nikos Ja.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 11: Karte "Handgeräte", Koppeln, Entfernen, Lauschen`.

### Task 12: Handgerät: Anmelden und Tische

Spec 5.3 (Anmelden, Tische).

**Files:**
- Create: `app/lib/features/handheld/handheld_pin_screen.dart`, `app/lib/features/handheld/handheld_tables_screen.dart`, `app/lib/features/handheld/handheld_table_tile.dart`, `app/test/features/handheld/handheld_pin_test.dart`, `app/test/features/handheld/handheld_tables_test.dart`, `app/test/golden/handheld_tables_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_home.dart`, `l10n/app_*.arb`

**Interfaces:**
- Consumes: `clientStateProvider`, `mirrorProvider`, `handheldClientProvider`, `sessionProvider.adopt`, `LinkStatus` (Task 10); `PinCard`, die Sprachtaste der Anmeldung, `canOpenOrder`, `TablesFilterButtons`, `tablesFilterProvider`, `RoomTabs` oder ihre Bausteine (vorhanden).
- Produces: `HandheldTablesScreen({required void Function(HandheldTarget target) onOpen})`; `class HandheldTarget { final String place; final RemotePlace remote; final String? orderId; final OrderKind kind; final int? number; }` (für Task 13).

Anmelden: `LinkStatus` oben, darunter Name des Betriebs und das PIN-Feld wie an der Kassa (`PinCard`), die Sprachtaste wie an der Kassa. Die vierte Ziffer ruft `client.login`. Falsche PIN: wie an der Kassa. Pause: "Zu viele falsche PINs. Noch {n} Sekunden." (zählt herunter). Ohne Verbindung sind die Ziffern gesperrt, und es steht "Keine Verbindung zur Kassa". Tische: Kopf mit Punkt, Name der Person und "Abmelden"; Räume als Tasten zum Wischen (ohne Räume keine Zeile); "Alle" und "Meine" unter denselben Bedingungen wie in 4a; Kacheln drei nebeneinander, bei Schrift ab 1,15 zwei. Eine Kachel (`hh-table-<n>`) zeigt Nummer, bei besetzt die zuständige Person und die offene Summe, dazu dieselben Zeichen wie an der Kassa (Gang wartet, Küchenbon fehlt, Kartenzahlung offen). Tipp auf eine Kachel: `onOpen`, außer `canOpenOrder` sagt nein; dann unten "Tisch 5 gehört Anna." Unter den Tischen die offenen Bestellungen der Theke als Kacheln und die Taste `hh-counter-new` "+ Bestellung an der Theke". Fehlt ein Küchenbon, steht über den Tischen die Zeile `hh-slip-missing` "Küchenbon fehlt: Tisch 5" mit "Drucken" (Auftrag `PrintSlip`); kommt sie neu dazu, brummt das Handgerät einmal kurz (`HapticFeedback.vibrate`). Liegt an einem Tisch etwas unter "Neu" dieses Geräts, trägt die Kachel einen Punkt mit der Zahl der Artikel. Kein "Sofort kassieren", kein Plan.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('richtige PIN: die Tische stehen, der Kopf nennt Anna; falsche PIN: wie an der Kassa; fünf falsche: "Noch 60 Sekunden", die Ziffern sind gesperrt und zählen herunter', ...);
testWidgets('ohne Verbindung sind die Ziffern gesperrt; die Sprache lässt sich wählen und gilt nur an diesem Gerät', ...);
testWidgets('zwölf Tische: drei je Reihe bei Schrift 1,0, zwei bei 1,3; besetzter Tisch zeigt Person und Summe; die drei Zeichen stehen an den richtigen Kacheln', ...);
testWidgets('zwei Räume: die Tasten wechseln die Tische; ohne Räume gibt es die Zeile nicht', ...);
testWidgets('"Alle" und "Meine" erscheinen erst mit offenen Bestellungen von zwei Personen; "Meine" blendet fremde ab', ...);
testWidgets('"Nur wer zuständig ist": Tipp auf Annas Tisch als Ben zeigt "Tisch 5 gehört Anna." und öffnet nicht; der Chef öffnet', ...);
testWidgets('eine Runde an der Kassa: die Kachel zeigt nach einem Pump die neue Summe', ...);
testWidgets('ein Küchenbon scheitert: die Zeile steht, es brummt genau einmal, "Drucken" schickt PrintSlip; druckt er, verschwindet die Zeile', ...);
testWidgets('"+ Bestellung an der Theke" öffnet mit place counter:new; eine offene Bestellung der Theke steht als Kachel', ...);
testWidgets('"Abmelden" geht zur PIN; "Neu" an Tisch 5 bleibt und zeigt nach neuer Anmeldung den Punkt mit 2', ...);
// Bilder (neu, 360 x 640): PIN hell; PIN Pause; Tische hell, dunkel, arabisch, Schrift 1,3; Tische mit Räumen;
// Tische mit "Küchenbon fehlt"; "Tisch 5 gehört Anna."
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/golden/tables_filter_golden_test.dart`, `test/features/` der Anmeldung, `test/no_text_field_test.dart`, `test/l10n_review_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 12: Handgerät mit Anmelden und Tischen`.

### Task 13: Handgerät: "Karte", "Neu" und "Bestellen"

Spec 5.3 (Bestellung, Bestellen), 5.5.

**Files:**
- Create: `app/lib/features/handheld/handheld_order_screen.dart`, `app/lib/features/handheld/handheld_menu_tab.dart`, `app/lib/features/handheld/handheld_modifier_screen.dart`, `app/lib/features/handheld/handheld_new_sheet.dart`, `app/lib/features/handheld/handheld_order_bar.dart`, `app/test/features/handheld/handheld_order_test.dart`, `app/test/golden/handheld_order_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_home.dart`, `l10n/app_*.arb`

**Interfaces:**
- Consumes: `HandheldTarget` (Task 12); `handheldDraftsProvider`, `HandheldDraft`, `PlaceOutcome` (Task 7); `mirrorProvider`; `ModifierPanel` oder ihr Inhalt, `Selection`, `Cart`, `menuTextProvider` (vorhanden).
- Produces: `HandheldOrderScreen({required HandheldTarget target, required VoidCallback onTables})` mit den Reitern `hh-tab-menu` "Karte" und `hh-tab-ordered` "Bestellt (n)"; der Inhalt von "Bestellt" kommt in Task 14 (hier ein leerer Platz).

Damit `menuTextProvider` am Handgerät die Übersetzungen der Speisekarte kennt, schreibt das Handgerät das Wörterbuch des Stands bei jeder Änderung in seine eigene Tabelle der Übersetzungen (ersetzen, in einer Transaktion; neue Methode `TranslationRepository.replaceAll`).

"Karte": Kategorien als Tasten zum Wischen, Artikel in zwei Spalten (bei Schrift ab 1,15 eine), jede Kachel mit Name und Preis, ohne Foto. Ein Tipp legt den Artikel in "Neu" (`drafts.update`); die Kachel zeigt die Menge in "Neu". Hat der Artikel Extras: `HandheldModifierScreen` über den ganzen Bildschirm mit demselben Inhalt wie an der Kassa, oben "Zurück", unten "Übernehmen" (gesperrt, bis jede Pflichtgruppe gewählt ist). Ausverkauft: gesperrt und so bezeichnet wie an der Kassa. Unten immer der Balken `hh-order-bar`: "3 Artikel · 31,70 €", ein Pfeil, die Taste `hh-place` "Bestellen" (mindestens 64 dp hoch, volle Breite). Der Pfeil öffnet das Blatt "Neu": Zeilen mit Minus und Plus, bei eingeschalteten Gängen die Wahl des Gangs wie an der Kassa, "Entfernen" je Zeile mit "Rückgängig" (7 s). Kein Rabatt, kein freier Betrag, kein Pfand zurück, kein Gutschein.

"Bestellen": Die Taste zeigt "Wird gesendet …" und nimmt keinen Tipp. `Placed`: zurück zu den Tischen mit "Tisch 5: bestellt." (bei der Theke mit ihrer Nummer); gilt "Nach jeder Bestellung abmelden", danach zur PIN. `Refused`: der Bildschirm bleibt, unten steht der Satz: `menuChanged` "Die Speisekarte hat sich geändert. Bitte ansehen und noch einmal bestellen."; `soldOut` "Ausverkauft: {namen}."; `notYours` "Tisch 5 gehört Anna."; `locked` "An Tisch 5 läuft eine Kartenzahlung."; `closed` und `changed` "Der Tisch hat sich geändert." (der Bildschirm lädt neu); `failed` "Die Kassa konnte das nicht speichern. Bitte noch einmal." `Blocked`: "Ausverkauft: {namen}." oder "Nicht mehr auf der Karte: {namen}."; die Zeilen in "Neu" sind markiert. `NoAnswer` mit Verbindung weg: siehe Task 15 (hier: die Taste bleibt gesperrt). Leeres "Neu": die Taste ist gesperrt.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Tipp auf "Lachs Bowl": der Balken zeigt "1 Artikel" und den Preis der Kassa; zweiter Tipp: 2; die Kachel zeigt die Menge', ...);
testWidgets('Artikel mit Extras: der ganze Bildschirm zeigt die Gruppen; "Übernehmen" ist gesperrt, bis die Pflichtgruppe gewählt ist; "Zurück" legt nichts in "Neu"', ...);
testWidgets('ausverkaufter Artikel nimmt keinen Tipp; wird er an der Kassa wieder freigegeben, nimmt er ihn nach einem Pump', ...);
testWidgets('Blatt "Neu": Plus, Minus bis 1, "Entfernen" mit "Rückgängig"; mit Gängen: Gang 2 wählen, die Zeile trägt Gang 2', ...);
testWidgets('"Bestellen": "Wird gesendet …", dann die Tische mit "Tisch 5: bestellt."; an der Kassa steht die Runde mit Anna als Person und ein Küchenbon; "Neu" ist leer', ...);
testWidgets('zweimal schnell auf "Bestellen": eine Runde', ...);
testWidgets('der Preis ändert sich an der Kassa, während "Neu" gefüllt ist: der Balken zeigt nach einem Pump den neuen Preis; kommt menuChanged zurück, steht der Satz, und der nächste Tipp bestellt', ...);
testWidgets('notYours, locked, soldOut, changed, failed: je der Satz, "Neu" bleibt', ...);
testWidgets('"Nach jeder Bestellung abmelden": nach "bestellt" steht die PIN; nach einer Ablehnung nicht', ...);
testWidgets('"+ Bestellung an der Theke": nach "Bestellen" steht "Theke 3: bestellt."', ...);
testWidgets('nirgends am Handgerät gibt es Rabatt, freien Betrag, Pfand zurück, Gutschein, "Sofort kassieren" oder eine Zahl-Taste', ...);
testWidgets('360 x 640, Schrift 1,3, jede der fünf Sprachen, 40 Artikel: kein Überlauf, hh-place ist immer ganz sichtbar', ...);
// Bilder (neu, 360 x 640): Karte hell, dunkel, arabisch, Schrift 1,3; Extras; Blatt "Neu" mit Gängen;
// "Wird gesendet …"; "Die Speisekarte hat sich geändert."
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/data/translation_repository_test.dart`, `test/no_text_field_test.dart`, `test/l10n_review_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 13: Handgerät bestellt: Karte, Neu, Bestellen`.

### Task 14: Handgerät: "Bestellt" und "Mehr"

Spec 5.3 (Bestellt, Mehr).

**Files:**
- Create: `app/lib/features/handheld/handheld_ordered_tab.dart`, `app/lib/features/handheld/handheld_cancel_sheet.dart`, `app/lib/features/handheld/handheld_more_sheet.dart`, `app/lib/features/handheld/handheld_commands.dart`, `app/test/features/handheld/handheld_ordered_test.dart`, `app/test/features/handheld/handheld_more_test.dart`, `app/test/golden/handheld_ordered_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_order_screen.dart`, `l10n/app_*.arb`

**Interfaces (Produces):**

```dart
// features/handheld/handheld_commands.dart
/// Schickt einen Auftrag, der kein "Bestellen" ist, mit neuer Nummer. Keine Antwort: fragt einmal mit ask nach;
/// bleibt es unklar, null (der Bildschirm sagt "Keine Antwort von der Kassa. Der Stand zeigt, was gilt.").
Future<RemoteAnswer?> sendOnce(WidgetRef ref, RemoteCommand command);
/// Der Satz zu einer Ablehnung in der Sprache des Geräts.
String refusalText(L10n l, RemoteAnswer answer, {required String placeName});
```

"Bestellt": die bestellten Zeilen nach Gängen wie an der Kassa, mit Menge, Extras, Preis; stornierte und bezahlte Stück wie an der Kassa bezeichnet. Bei wartendem Gang die Taste `hh-call-course` "Gang 2 abrufen". Tipp auf eine Zeile mit Offenem öffnet "Stornieren": Menge (1 bis offen) mit Minus und Plus, der Grund wie an der Kassa, "Stornieren". Gilt "Stornieren nur Chef" und die Person ist kein Chef, gibt es den Tipp nicht, und unter den Zeilen steht derselbe Satz wie an der Kassa. "Mehr" (`hh-more`): "Tisch wechseln" (freie Tische als Kacheln zum Tippen), "Tisch übergeben" (die anderen Personen; nur unter den Bedingungen von 4a; danach "Tisch 5 gehört jetzt Ben." mit "Rückgängig", das `HandBackOrder` schickt), "Zwischenrechnung drucken" (danach "Zwischenrechnung für Tisch 5 wird an der Kassa gedruckt."; kommt `notice interimFailed`: "Zwischenrechnung für Tisch 5 wurde nicht gedruckt." und ein Brummen; `noPrinter`: "An der Kassa ist kein Bondrucker eingerichtet."). Ist der Tisch gesperrt (Kartenzahlung), sind alle diese Tasten gesperrt, und oben steht der Satz der Kassa. Ohne bestellte Zeilen gibt es "Mehr" nicht.

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('zwei Runden mit Gang 1 und 2: "Bestellt (5)" zeigt sie nach Gängen; "Gang 2 abrufen" ruft ab, an der Kassa steht der Eintrag mit Anna und ein Zettel', ...);
testWidgets('Stornieren von 1 aus 3 mit Grund: an der Kassa storniert, Zettel "Storno", die Zeile zeigt 2 offen', ...);
testWidgets('"Stornieren nur Chef": Anna kann nicht tippen und sieht den Satz; der Chef kann', ...);
testWidgets('die Zeile wird an der Kassa storniert, während das Blatt offen ist: "Stornieren" zeigt "Der Tisch hat sich geändert.", nichts wird doppelt storniert', ...);
testWidgets('"Tisch wechseln" an freien Tisch 7: der Kopf zeigt Tisch 7; ein eben besetzter Tisch: "Tisch 7 ist besetzt."', ...);
testWidgets('"Tisch übergeben" an Ben: "Tisch 5 gehört jetzt Ben."; "Rückgängig" gibt zurück; bei "Nur wer zuständig ist" geht Anna danach zu den Tischen', ...);
testWidgets('"Zwischenrechnung drucken": der Satz; an der Kassa druckt der Bondrucker (Attrappe) und der Eintrag steht; scheitert der Druck: der zweite Satz und ein Brummen; ohne Bondrucker: der dritte Satz', ...);
testWidgets('Kartenzahlung offen: alle Tasten gesperrt, der Satz steht; nach der Zahlung an der Kassa schließt die Bestellung, das Handgerät geht zu den Tischen', ...);
testWidgets('sendOnce ohne Antwort fragt einmal nach: bekannt gibt die Antwort; unbekannt und Verbindung da: der Satz "Keine Antwort …"; es wird nie zweimal gesendet', ...);
// Bilder (neu, 360 x 640): Bestellt mit zwei Gängen hell, dunkel, arabisch, Schrift 1,3; Stornieren; Mehr; Tisch wechseln
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/handheld/` ganz, `test/no_text_field_test.dart`, `test/l10n_review_test.dart`.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 14: Handgerät mit Bestellt, Storno, Gang, Mehr`.

### Task 15: Keine Verbindung, Wiederfinden, Aussperren, Versionen

Spec 5.2 (Wiederfinden), 5.3 (Keine Verbindung), 5.5 (Versionen).

**Files:**
- Create: `app/lib/features/handheld/connection_bar.dart`, `app/lib/features/handheld/handheld_blocked_screens.dart`, `app/test/features/handheld/handheld_offline_test.dart`, `app/test/golden/handheld_offline_golden_test.dart`
- Modify: `app/lib/features/handheld/handheld_home.dart`, `handheld_order_screen.dart`, `handheld_order_bar.dart`, `handheld_tables_screen.dart`, `l10n/app_*.arb`

Regeln am Bildschirm:
- **Roter Balken** `hh-offline-bar` "Keine Verbindung zur Kassa" oben auf jedem Bildschirm, sobald die Phase eine Sekunde lang nicht `online` ist (so blitzt er nicht bei einem kurzen Wechsel). Darunter ist der Stand abgeblendet, mit der Zeile "Stand von 19:42" (aus `mirror.at`, die Uhr der Kassa).
- Ohne Verbindung lassen sich Artikel weiter in "Neu" legen. `hh-place` ist gesperrt und trägt "Noch nicht in der Küche. Warte auf die Kassa …". Stornieren, Gang abrufen und "Mehr" sind gesperrt. Kommt die Verbindung wieder, wird die Taste frei; gesendet wird erst beim Tipp.
- **Im Zweifel** (ein "Bestellen" ohne Antwort): Der Balken des Tisches zeigt "Ob die Bestellung angekommen ist, zeigt sich, sobald die Kassa antwortet." "Neu" dieses Tisches nimmt keinen Tipp. Andere Tische gehen weiter. Nach dem Klären: angekommen: "Tisch 5: bestellt."; nicht angekommen: "Tisch 5 ist noch nicht bestellt. Bitte noch einmal auf Bestellen tippen."
- **Kassa nicht gefunden** (`hh-not-found`): nur solange niemand angemeldet ist (Start, PIN). Der Satz "Kassa nicht gefunden. Ist die Kassa an und im selben WLAN?" und die Tasten `hh-search-again` "Noch einmal suchen" und `hh-rescan` "Neu scannen". Ist jemand angemeldet, bleibt stattdessen der rote Balken, und das Gerät sucht still weiter.
- **Entfernt** (`removed`, `unknownDevice`): "Dieses Handgerät ist an der Kassa nicht mehr angemeldet." mit "Noch einmal versuchen" und "Neu scannen". "Neu scannen" öffnet `HandheldScanScreen`; ein neuer Code ersetzt Kennung und Schlüssel; "Neu" bleibt.
- **Version** (`versionMismatch`): nur "Dieses Handgerät braucht Version {version}." und "Noch einmal versuchen".
- Kommt `sessionEnded` oder lehnt die Kassa `resume` ab: zur PIN mit "Bitte neu anmelden."

- [ ] **Step 1: Tests schreiben, die scheitern**

```dart
testWidgets('Verbindung reißt in der Bestellung: nach 5 s und einer weiteren Sekunde steht der Balken, der Stand ist abgeblendet mit "Stand von 19:42" (Uhr der Kassa); ein Artikel lässt sich in "Neu" legen; hh-place ist gesperrt mit dem Satz', ...);
testWidgets('die Verbindung kommt wieder: der Balken ist weg, hh-place ist frei, und die Kassa hat keine neue Runde, bis getippt wird', ...);
testWidgets('ein kurzer Abriss unter einer Sekunde zeigt keinen Balken', ...);
testWidgets('"Bestellen", die Antwort geht verloren: der Satz zum Zweifel, "Neu" nimmt keinen Tipp, Tisch 6 geht weiter; die Verbindung kommt wieder: "Tisch 5: bestellt.", an der Kassa eine Runde', ...);
testWidgets('"Bestellen", der Auftrag geht verloren: nach dem Klären "Tisch 5 ist noch nicht bestellt. …", "Neu" ist unverändert, der Tipp bestellt einmal', ...);
testWidgets('die App wird im Zweifel neu gestartet: nach PIN und Verbinden klärt es sich wie oben', ...);
testWidgets('Start ohne Kassa: nach höchstens zehn Sekunden hh-not-found; "Noch einmal suchen" sucht; die Kassa ist jetzt da: PIN', ...);
testWidgets('angemeldet und die Kassa ist lange weg: nie hh-not-found, der Balken bleibt; die Kassa kommt an neuer Adresse wieder: online ohne PIN', ...);
testWidgets('an der Kassa entfernt: "… nicht mehr angemeldet."; "Neu scannen" mit einem neuen Code: verbunden, "Neu" an Tisch 5 ist noch da', ...);
testWidgets('andere Version: nur der Satz mit der Version der Kassa', ...);
testWidgets('die Kassa startet neu: PIN mit "Bitte neu anmelden."; "Neu" bleibt', ...);
// Bilder (neu, 360 x 640): Balken über der Bestellung hell, dunkel, arabisch; im Zweifel; Kassa nicht gefunden Schrift 1,3;
// entfernt; Version
```

- [ ] **Step 2: Laufen lassen, sie scheitern.**
- [ ] **Step 3: Umsetzen.**
- [ ] **Step 4: Laufen lassen**, dazu `test/features/handheld/` und `test/remote/` ganz.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 15: Handgerät ohne Verbindung, Wiederfinden, Aussperren, Versionen`.

### Task 16: Abläufe im Ganzen, fünf Sprachen, kleines Telefon

Spec 6 (Punkt 6), 7.

**Files:**
- Create: `app/test/features/handheld/handheld_evening_test.dart`, `app/test/features/handheld/handheld_touch_test.dart`, `app/test/golden/handheld_l10n_golden_test.dart`
- Modify: nur, was die Tests an Fehlern zeigen (je im Bericht nennen)

- [ ] **Step 1: Tests schreiben**

```dart
testWidgets('zwei Handgeräte und die Kassa mit ihren echten Bildschirmen in einem Test: Anna bestellt Tisch 5 am Handgerät, der Chef sieht ihn an der Kassa und kassiert; Ben bestellt Tisch 6, ruft Gang 2 ab, wechselt an Tisch 8, übergibt an Anna; nach jedem Schritt zeigen alle drei Bildschirme denselben Stand; am Ende stimmt der Tagesabschluss mit den Bons', ...);
testWidgets('Anna hat Tisch 5 am Handgerät offen, der Chef hat ihn an der Kassa offen: beide bestellen; zwei Runden, "Neu" des anderen bleibt je unberührt', ...);
testWidgets('jede Tippfläche jedes Bildschirms des Handgeräts ist mindestens 56 dp hoch und breit (Tische, Karte, Extras, Neu, Bestellt, Stornieren, Mehr, PIN, Balken)', ...);
testWidgets('kein Bildschirm des Handgeräts hat ein Textfeld', ...);
testWidgets('jeder Bildschirm des Handgeräts in jeder der fünf Sprachen bei 360 x 640 und Schrift 1,3: kein Überlauf; arabisch von rechts nach links; hh-place ganz sichtbar', ...);
testWidgets('Vorlesetexte: jede Kachel, jede Taste ohne Text und der Punkt der Verbindung haben einen Namen', ...);
testWidgets('weniger Bewegung (disableAnimations): kein Bildschirm des Handgeräts bleibt in einer Animation hängen', ...);
// Bilder (neu, 360 x 640): Tische, Karte, Bestellt je in en, zh, tr, ar; alle hell, die arabischen auch dunkel
```

- [ ] **Step 2: Laufen lassen**, Fehler dort beheben, wo sie entstanden sind.
- [ ] **Step 3: `~/flutter/bin/dart run tool/l10n_review.dart`**; die Listen in `docs/uebersetzungen/` sind vollständig, jedes unsichere Wort steht unter "Unsicher".
- [ ] **Step 4: Laufen lassen**, `test/features/handheld/`, `test/remote/`, `test/golden/handheld_*` ganz.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 16: Handgerät im Ganzen, fünf Sprachen, kleines Telefon`.

### Task 17: Version 1.17.0, Prüfliste, Nachträge

Spec 5.7.

**Files:**
- Create: `docs/testen/stufe-4b-1-pruefliste.md`
- Modify: `app/pubspec.yaml` (`1.17.0+19`), `app/lib/core/app_info.dart` (`1.17.0`), `docs/superpowers/specs/2026-11-30-stufe-4b-handgeraete-bestellen-design.md` (neuer Abschnitt 11 "Nachträge aus dem Bau")

Die Prüfliste ist für Niko (kein Entwickler, einfache Worte, jeder Schritt mit "Was du tust" und "Was du sehen sollst"). Teile: A Vorbereitung (Tablet mit 1.17.0 und "Restaurant", ein Android-Telefon im selben WLAN, die Datei auch am Telefon installieren); B Handgerät verbinden; C Anmelden und Tische; D Bestellen mit Extras und Gängen, Küchenbon; E Bestellt, Storno, Gang, Tisch wechseln, übergeben, Zwischenrechnung; F Kassa und Handgerät am selben Tisch; G WLAN am Telefon aus und wieder an, mitten im "Bestellen"; H Tablet neu starten; I Handgerät entfernen und neu scannen; J im Lokal bis in die hinterste Ecke gehen; K ohne Handgerät und bei "Imbiss" ist alles wie vorher. Dazu der Hinweis: Ein Gerät, das einmal Handgerät ist, wird nur durch neues Installieren wieder zur Kassa. Abschnitt 11 der Spec nennt jede Stelle, an der der Bau von der Spec abweicht oder etwas festgelegt hat (aus dem Protokoll des Baus), und die Liste der alten Tests und Bilder.

- [ ] **Step 1: Version setzen**, `~/flutter/bin/flutter test test/core/` (der Test, der `pubspec.yaml` und `appVersion` vergleicht).
- [ ] **Step 2: Prüfliste und Abschnitt 11 schreiben.**
- [ ] **Step 3: Laufen lassen**, `test/golden/settings_golden_test.dart` und die Tests der Begrüßung (Version in jeder Begrüßung ist jetzt `1.17.0`). Stelle C ist rot ohne Nikos Ja.
- [ ] **Step 4: Commit** `Stufe 4b-1 Task 17: Version 1.17.0, Prüfliste, Nachträge`.

### Task 18: Alte Tests und Bilder

Nur mit Nikos Ja für Version 1.17.0, das im Auftrag mit Uhrzeit und den erlaubten Stellen steht. Ohne Ja wird diese Aufgabe nicht begonnen.

**Files:**
- Modify: genau die Tests und Bilder der Stellen, die das Ja nennt (A, S, E, C und was ein ganzer Lauf auf GitHub zusätzlich gezeigt hat und Niko erlaubt hat)
- Create: `task-18-old-tests.md` neben dem Bericht (jede geänderte Erwartung mit Datei, alt, neu, Stelle)

- [ ] **Step 1: Liste aus allen `old-tests.md` der Aufgaben 1 bis 17 und dem letzten ganzen Lauf zusammenstellen.** Steht dort etwas, das das Ja nicht nennt: nicht anfassen, im Bericht nennen.
- [ ] **Step 2: Erwartungen anpassen** (Stelle A und die Tests von S). Kein Betrag, kein Test schwächer.
- [ ] **Step 3: Bilder neu aufnehmen**, je Testdatei einzeln mit `--update-goldens` und `--name` für genau die erlaubten Bilder; nach jedem Lauf mit `git status` prüfen, dass nur erlaubte Bilder geändert sind; jedes neue Bild ansehen.
- [ ] **Step 4: Die geänderten Dateien laufen lassen**, alles grün.
- [ ] **Step 5: Commit** `Stufe 4b-1 Task 18: alte Tests und Bilder für 1.17.0`.
