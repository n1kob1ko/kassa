// Stufe 2, Task 18: das Protokoll der Bestellungen geht über die Liste
// "noch zu senden" zum Server (Art `order_event`), der Bon aus einer
// Bestellung als `v: 4`. Mit dem Server im Speicher (`fake_server.dart`).

import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/sync/push_wire.dart';
import 'package:kassa/sync/server_api.dart';
import 'package:kassa/sync/server_changes.dart';
import 'package:kassa/sync/sync_service.dart';
import 'package:kassa/sync/token_store.dart';

import '../support/fake_server.dart';
import '../support/orders.dart';
import '../support/sales.dart' show TestShop, cart;

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late OutboxRepository outbox;
  late SyncStateRepository syncState;
  late FakeServer server;
  late SyncService service;

  /// Koppelt das Tablet an den Beispiel-Imbiss, wie nach "Koppeln".
  Future<void> pair() async {
    await syncState.saveRegister(
      registerId: FakeServer.registerId,
      registerName: 'Kassa 1',
      businessId: FakeServer.businessId,
    );
    await ServerChanges(shop.db)
        .replaceAll(server.pages(), at: shop.clock.now());
  }

  Future<void> setUpShop({bool paired = true}) async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    outbox = OutboxRepository(shop.db);
    syncState = SyncStateRepository(shop.db);
    server = FakeServer.beispiel(pageSize: 50);
    final tokens = MemoryTokenStore();
    await tokens.write(FakeServer.token);
    if (paired) await pair();
    service = SyncService(
      api: ServerApi(
        baseUrl: 'https://kassa.example',
        client: server,
        appVersion: '1.13.0',
      ),
      tokens: tokens,
      syncState: syncState,
      changes: ServerChanges(shop.db),
      outbox: outbox,
      payloads: PushPayloads(shop.db),
      clock: shop.clock,
    );
  }

  tearDown(() async {
    service.dispose();
    await shop.close();
  });

  /// Jede gesendete `order_event` als `<orderId>/<eventSeq>`, über alle
  /// Anfragen, auch doppelte.
  List<String> sentEvents() => [
    for (final request in server.pushRequests)
      for (final e in request)
        if (e['kind'] == 'order_event') '${e['orderId']}/${e['eventSeq']}',
  ];

  List<Map<String, Object?>> sentReceipts() => [
    for (final request in server.pushRequests)
      for (final e in request)
        if (e['kind'] == 'receipt') e['receipt']! as Map<String, Object?>,
  ];

  Future<List<OutboxRow>> rows() => shop.db.select(shop.db.outboxRows).get();

  /// Die Kennung des Eintrags der Liste für das Protokoll [orderId]/[seq].
  Future<int> outboxIdOf(String orderId, int seq) async => (await rows())
      .singleWhere((r) => r.kind == 'order_event' && r.ref == '$orderId/$seq')
      .id;

  /// Tisch 5 (zwei Runden), ein Storno, dann alles Offene bar bezahlt: der
  /// Bon trägt die Bestellung, sie ist zu Ende. Gibt die Zahl der Einträge im
  /// Protokoll zurück.
  Future<int> roundCancelPay() async {
    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    final open = (await orders.find(tisch5Id))!;
    await shop.receipts.finalizeCashSale(
      saleId: 'bon-tisch-5',
      cart: billOf(open),
      givenCents: 10000,
      staff: shop.anna,
    );
    final events = await orders.events(tisch5Id);
    expect(
      [for (final e in events) e.kind],
      [
        OrderEventKind.opened,
        OrderEventKind.round,
        OrderEventKind.round,
        OrderEventKind.lineCancelled,
        OrderEventKind.paid,
        OrderEventKind.closed,
      ],
    );
    return events.length;
  }

  test('Runde, Storno und Zahlung: der Server bekommt jeden Eintrag einmal, '
      'die Liste ist danach leer', () async {
    await setUpShop();
    final n = await roundCancelPay();
    // Die Zählung "noch zu senden" zählt die Einträge mit.
    final waiting = await outbox.watchCounts().first;
    final eventRows = (await rows()).where((r) => r.kind == 'order_event');
    expect(eventRows, hasLength(n));
    expect(waiting.pending, (await rows()).length);
    expect(waiting.pending, greaterThanOrEqualTo(n + 1));

    await service.syncNow();

    expect(sentEvents(), [for (var i = 1; i <= n; i++) '$tisch5Id/$i']);
    final receipt = sentReceipts().single;
    expect(receipt['v'], 4);
    expect((receipt['orderId'], receipt['orderName']), (tisch5Id, 'Tisch 5'));
    expect(await rows(), isEmpty);
    final after = await outbox.watchCounts().first;
    expect((after.pending, after.rejected), (0, 0));
    expect((await syncState.current()).lastError, isNull);

    // Ein zweiter Lauf sendet nichts mehr.
    final requests = server.pushRequests.length;
    await service.syncNow();
    expect(server.pushRequests, hasLength(requests));
  });

  test('Antwort duplicate nimmt den Eintrag aus der Liste; rejected markiert '
      'ihn und der Bon geht trotzdem', () async {
    await setUpShop();
    await roundCancelPay();
    final opened = await outboxIdOf(tisch5Id, 1);
    final paid = await outboxIdOf(tisch5Id, 5);
    final closed = await outboxIdOf(tisch5Id, 6);
    final cancelled = await outboxIdOf(tisch5Id, 4);
    server.pushStatuses
      ..[opened] = 'duplicate'
      ..[paid] = 'conflict'
      ..[cancelled] = 'rejected';

    await service.syncNow();

    // Der Bon ist angekommen, obwohl sein Eintrag `paid` abgelehnt ist.
    expect(sentReceipts().single['id'], 'bon-tisch-5');
    final left = await rows();
    expect(
      {for (final r in left) r.id: (r.state, r.reason)},
      {paid: ('rejected', 'conflict'), cancelled: ('rejected', 'invalid')},
    );
    expect(left.any((r) => r.id == opened || r.id == closed), isFalse);
    final counts = await outbox.watchCounts().first;
    expect((counts.pending, counts.rejected), (0, 2));
    // Abgelehnte halten den Lauf nicht auf und gehen nicht noch einmal.
    expect((await syncState.current()).lastError, isNull);
    final sent = sentEvents().length;
    await service.syncNow();
    expect(sentEvents(), hasLength(sent));
  });

  test(
    'nicht gekoppelt: die Einträge warten; nach dem Koppeln gehen sie',
    () async {
      await setUpShop(paired: false);
      final n = await roundCancelPay();

      await service.syncNow();
      expect(server.pushRequests, isEmpty);
      final waiting = await outbox.watchCounts().first;
      expect(waiting.pending, (await rows()).length);
      expect(
        (await rows()).where((r) => r.kind == 'order_event'),
        hasLength(n),
      );

      await pair();
      await service.syncNow();
      expect(sentEvents(), [for (var i = 1; i <= n; i++) '$tisch5Id/$i']);
      expect(sentReceipts().single['v'], 4);
      expect(await rows(), isEmpty);
    },
  );

  test('Eintrag der Liste ohne Eintrag im Protokoll: markiert, kein Absturz, '
      'der Rest geht hinaus', () async {
    await setUpShop();
    await shop.db
        .into(shop.db.outboxRows)
        .insert(
          OutboxRowsCompanion.insert(
            kind: 'order_event',
            ref: 'gibt-es-nicht/1',
          ),
        );
    final n = await roundCancelPay();

    await service.syncNow();

    expect(sentEvents(), [for (var i = 1; i <= n; i++) '$tisch5Id/$i']);
    expect(sentReceipts(), hasLength(1));
    final left = await rows();
    expect(left, hasLength(1));
    expect(
      (left.single.ref, left.single.state, left.single.reason),
      ('gibt-es-nicht/1', 'rejected', 'local'),
    );
    final sent = server.pushRequests.length;
    await service.syncNow();
    expect(server.pushRequests, hasLength(sent));
  });

  test('viele große Einträge: das Paket wird nach Größe geteilt, jede Anfrage '
      'bleibt unter 1 MB und alles kommt an', () async {
    await setUpShop();
    final day = await shop.days.openOrCreateDay();
    // 40 Einträge zu je rund 60 KB: zusammen über 2 MB, jeder für sich unter
    // der Grenze des Servers für die Einzelheiten (64 KB).
    const count = 40;
    final note = 'x' * (60 * 1024);
    await shop.db.transaction(() async {
      for (var seq = 1; seq <= count; seq++) {
        await shop.db
            .into(shop.db.orderEventRows)
            .insert(
              OrderEventRowsCompanion.insert(
                orderId: 'bestellung-gross',
                seq: seq,
                at: shop.clock.now(),
                businessDayId: day.id,
                staffId: shop.anna.id,
                staffName: shop.anna.name,
                kind: 'interim_printed',
                detailsJson: jsonEncode({'totalCents': seq, 'note': note}),
              ),
            );
        await shop.db
            .into(shop.db.outboxRows)
            .insert(
              OutboxRowsCompanion.insert(
                kind: 'order_event',
                ref: 'bestellung-gross/$seq',
              ),
            );
      }
    });
    // Wie der Server: mehr als 2 MB in einer Anfrage ist 413.
    server.pushBodyLimit = 2 * 1024 * 1024;

    await service.syncNow();

    expect(server.pushBodyBytes, everyElement(lessThan(1024 * 1024 + 1024)));
    // Geteilt nach Größe, nicht Eintrag für Eintrag.
    expect(server.pushRequests.length, inInclusiveRange(3, 6));
    expect(
      [
        for (final e in sentEvents())
          if (e.startsWith('bestellung-gross/')) e,
      ],
      [for (var seq = 1; seq <= count; seq++) 'bestellung-gross/$seq'],
    );
    expect(await rows(), isEmpty);
    expect((await syncState.current()).lastError, isNull);
  });

  test('Bon ohne Bestellung geht weiter als v: 3', () async {
    await setUpShop();
    final saved = await shop.receipts.finalizeCashSale(
      saleId: 'bon-sofort',
      cart: cart,
      givenCents: 10000,
      staff: shop.anna,
    );
    expect(saved.orderId, isNull);
    await service.syncNow();
    final receipt = sentReceipts().singleWhere((r) => r['id'] == 'bon-sofort');
    expect(receipt['v'], 3);
    expect(receipt.containsKey('orderId'), isFalse);
    expect(receipt.containsKey('orderName'), isFalse);
    expect(
      (await shop.db
              .customSelect(
                'SELECT COUNT(*) AS n FROM outbox WHERE kind = ?',
                variables: [Variable.withString('receipt')],
              )
              .getSingle())
          .read<int>('n'),
      0,
    );
  });
}
