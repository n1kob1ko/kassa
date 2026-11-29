// Stufe 2, Task 19 (Spec 7 "Update"): Eine Datenbank aus 1.12.0
// (`kassa_v9.sqlite`, Bons, offener Bon-Entwurf, unklare Kartenzahlung mit
// Bar-Teil und Trinkgeld, gekoppelt) öffnet in 1.13.0. Die Kassa steht auf
// Imbiss, die neuen Einstellungen haben ihre Vorgaben, nichts geht verloren,
// und der erste Bon danach geht im Abgleich als `v: 3` in der Form von 1.12.0
// hinaus (Global Constraints: jeder Bon ohne Bestellung bleibt `v: 3`).
// Die Datei selbst bleibt, wie sie ist: der Test arbeitet auf einer Kopie.

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/sync/push_wire.dart';
import 'package:kassa/sync/server_api.dart';
import 'package:kassa/sync/server_changes.dart';
import 'package:kassa/sync/sync_service.dart';
import 'package:kassa/sync/token_store.dart';

import '../data/migration_test.dart' show copyFixture;
import '../support/fake_devices.dart';
import '../support/fake_server.dart';

/// Anna aus der Datei von 1.12.0.
const _anna = Staff(id: 'staff-anna', name: 'Anna', role: StaffRole.staff);

/// Die Schlüssel (mit Reihenfolge) des ersten Bons aus
/// `push_request_v3.json`: so sieht ein Bon von 1.12.0 im Abgleich aus.
({
  List<String> entry,
  List<String> receipt,
  List<String> line,
  List<String> payment,
})
_v3Shape() {
  final file = jsonDecode(
    File('../shared/fixtures/sync/push_request_v3.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final e = (file['entries'] as List).first as Map<String, dynamic>;
  final r = e['receipt'] as Map<String, dynamic>;
  return (
    entry: e.keys.toList(),
    receipt: r.keys.toList(),
    line: ((r['lines'] as List).first as Map<String, dynamic>).keys.toList(),
    payment: ((r['payments'] as List).first as Map<String, dynamic>).keys
        .toList(),
  );
}

void main() {
  test('kassa_v9.sqlite öffnet in 1.13.0: Kassa steht auf Imbiss, offener Bon '
      'und unklare Kartenzahlung wie vorher, erster Verkauf danach geht als '
      'v: 3', () async {
    final file = await copyFixture('kassa_v9.sqlite');
    // Was 1.12.0 hinterlassen hat, gelesen ohne den Code von heute.
    final raw = sqlite.sqlite3.open(file.path);
    final draftBefore =
        raw.select('SELECT receipt_draft FROM settings').single.values.single
            as String;
    final receiptsBefore =
        raw.select('SELECT COUNT(*) FROM receipts').single.values.single as int;
    final pendingBefore = raw
        .select(
          'SELECT id, cart_json, amount_cents, cash_part_cents, tip_cents, '
          'state FROM pending_card_payments',
        )
        .single;
    raw.close();

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final clock = FixedClock(DateTime.utc(2026, 11, 30, 9));
    final printer = FakePrinter();
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        receiptPrinterProvider.overrideWithValue(printer),
        kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
        cardTerminalProvider.overrideWithValue(FakeCardTerminal()),
      ],
    );
    addTearDown(c.dispose);

    // Imbiss mit den Vorgaben der neuen Einstellungen.
    final settings = await c.read(settingsRepositoryProvider).current();
    expect(
      (
        settings.registerKind,
        settings.tableCount,
        settings.orderCancelChefOnly,
      ),
      (RegisterKind.imbiss, 12, false),
    );
    // Die Schalter aus 1.12.0 bleiben an.
    expect(
      (settings.splitPaymentEnabled, settings.cardTipEnabled),
      (true, true),
    );
    expect(await c.read(orderRepositoryProvider).watchOpen().first, isEmpty);

    // Der offene Bon steht da wie vorher, mit seinem Rabatt.
    final catalog = (await c.read(catalogRepositoryProvider).current())!;
    expect(await c.read(settingsRepositoryProvider).readDraft(), draftBefore);
    final draft = Cart.fromJson(
      jsonDecode(draftBefore) as Map<String, dynamic>,
      catalog,
    );
    expect(
      [for (final l in draft.lines) (l.item.id, l.quantity)],
      [('huhn-bowl', 1), ('cola', 1)],
    );
    expect(draft.order, isNull);

    // Die unklare Kartenzahlung wie vorher: kein Bon, keine Bestellung.
    final pending = await c.read(cardPaymentRepositoryProvider).pending();
    final p = pending.single;
    expect(
      (p.id, p.cartJson, p.amountCents, p.cashPartCents, p.tipCents),
      (
        pendingBefore['id'],
        pendingBefore['cart_json'],
        pendingBefore['amount_cents'],
        pendingBefore['cash_part_cents'],
        pendingBefore['tip_cents'],
      ),
    );
    expect((p.unknown, pendingBefore['state']), (true, 'unknown'));
    expect(p.orderId, isNull);

    // Die Person bestätigt die Zahlung, dann wird der offene Bon bar
    // kassiert: die ersten zwei Bons in 1.13.0.
    final sales = c.read(saleServiceProvider);
    final card = await sales.confirmUnclear(p, catalog: catalog);
    expect(card.receipt.orderId, isNull);
    final cash = await sales.completeCash(
      saleId: 'erster-bar-bon-1-13-0',
      cart: draft,
      givenCents: 5000,
      staff: _anna,
    );
    expect(cash.receipt.orderId, isNull);
    expect(
      (await db.customSelect('SELECT COUNT(*) AS c FROM receipts').getSingle())
          .read<int>('c'),
      receiptsBefore + 2,
    );
    expect(
      (await db.customSelect('SELECT COUNT(*) AS c FROM orders').getSingle())
          .read<int>('c'),
      0,
    );

    // Abgleich mit dem Server im Speicher.
    final server = FakeServer.beispiel(pageSize: 50);
    final tokens = MemoryTokenStore();
    await tokens.write(FakeServer.token);
    final sync = SyncService(
      api: ServerApi(
        baseUrl: 'https://kassa.example',
        client: server,
        appVersion: '1.13.0',
      ),
      tokens: tokens,
      syncState: SyncStateRepository(db),
      changes: ServerChanges(db),
      outbox: OutboxRepository(db),
      payloads: PushPayloads(db),
      clock: clock,
    );
    addTearDown(sync.dispose);
    await sync.syncNow();

    final sent = [
      for (final request in server.pushRequests)
        for (final e in request)
          if (e['kind'] == 'receipt') e,
    ];
    final ids = [
      for (final e in sent) (e['receipt']! as Map<String, Object?>)['id'],
    ];
    expect(ids, containsAll([card.receipt.id, cash.receipt.id]));
    final shape = _v3Shape();
    for (final e in sent) {
      final json = jsonDecode(jsonEncode(e)) as Map<String, dynamic>;
      final r = json['receipt'] as Map<String, dynamic>;
      final id = r['id'];
      expect(json.keys.toList(), shape.entry, reason: '$id');
      expect(r['v'], 3, reason: '$id');
      expect(r.keys.toList(), shape.receipt, reason: '$id');
      expect(r.containsKey('orderId'), isFalse, reason: '$id');
      expect(r.containsKey('orderName'), isFalse, reason: '$id');
      for (final l in (r['lines'] as List).cast<Map<String, dynamic>>()) {
        expect(l.keys.toList(), shape.line, reason: '$id');
      }
      for (final pay in (r['payments'] as List).cast<Map<String, dynamic>>()) {
        expect(pay.keys.toList(), shape.payment, reason: '$id');
      }
    }
    // Kein Eintrag des Protokolls der Bestellungen.
    expect([
      for (final request in server.pushRequests)
        for (final e in request)
          if (e['kind'] == 'order_event') e,
    ], isEmpty);
  });
}
