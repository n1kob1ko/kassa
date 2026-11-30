// Stufe 4a, Task 3: der Eintrag `handed_over` geht über die Liste "noch zu
// senden" zum Server (Art `order_event`). Gegenstück am Server:
// `push_order_event.ts` mit dem Schritt 0009; es prüft sich an derselben
// Datei `shared/fixtures/sync/order_handed_over.json`. Ein Server ohne 0009
// lehnt ab: der Eintrag gilt als erledigt, die Bestellung bleibt, wie sie ist.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/sync/push_wire.dart';
import 'package:kassa/sync/server_api.dart';
import 'package:kassa/sync/server_changes.dart';
import 'package:kassa/sync/sync_service.dart';
import 'package:kassa/sync/token_store.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_server.dart';
import '../support/sales.dart' show TestShop;

const _path = '../shared/fixtures/sync/order_handed_over.json';
const _orderId = '9d4c7a21-5e8b-4f36-a1c2-6b0e3d7f9a58';
const _dayId = '7c1e0d34-2a5b-4c86-8d19-0f3e6b9a7d21';

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late Staff ben;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    ben = await shop.staffRepo.create(
      name: 'Ben',
      pin: '3333',
      role: StaffRole.staff,
    );
  });
  tearDown(() => shop.close());

  /// Anna öffnet Tisch 5 mit einer Runde (Einträge 1 und 2), dann übergibt
  /// der Chef ihn an Ben (Eintrag 3).
  Future<void> openAndHandOver() async {
    shop.clock.value = DateTime.utc(2026, 11, 30, 19);
    await orders.placeRound(
      orderId: _orderId,
      kind: OrderKind.table,
      number: 5,
      roundId: '9d4c7a21-0000-4000-8000-0000000000b1',
      lines: const Cart.empty().add(cola),
      staff: shop.anna,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    shop.clock.value = DateTime.utc(2026, 11, 30, 19, 30);
    await orders.handOver(_orderId, to: ben, by: shop.chef);
  }

  test('der Eintrag steht in "noch zu senden" und geht als order_event mit '
      'event handed_over hinaus (gemeinsame Datei order_handed_over.json)', () async {
    await openAndHandOver();
    final queued = [
      for (final e in await OutboxRepository(shop.db).nextBatch())
        if (e.kind == 'order_event') e,
    ];
    expect([for (final e in queued) e.ref], [
      '$_orderId/1',
      '$_orderId/2',
      '$_orderId/3',
    ]);

    final built = await PushPayloads(shop.db).build(
      OutboxEntry(
        id: 301,
        kind: queued.last.kind,
        ref: queued.last.ref,
        rev: queued.last.rev,
      ),
    );
    // Die Kennungen der Personen und des Tages vergibt die Kassa selbst: sie
    // werden auf die der Datei abgebildet.
    final replace = {
      shop.anna.id: 'staff-anna',
      shop.chef.id: 'staff-chef',
      ben.id: 'staff-ben',
      (await shop.days.openOrCreateDay()).id: _dayId,
    };
    var json = jsonEncode(built);
    for (final e in replace.entries) {
      json = json.replaceAll(e.key, e.value);
    }
    final actual = {
      'deviceId': '0b8f6a52-3c1d-4e7a-9f21-5d6c8a1e4b90',
      'entries': [jsonDecode(json)],
    };
    final expected = jsonDecode(File(_path).readAsStringSync());
    // Mit Reihenfolge der Schlüssel: gleiche Werte, gleiche Arten der Zahlen.
    expect(jsonEncode(actual), jsonEncode(expected));
  });

  test('der Server lehnt ab (ohne 0009): der Eintrag ist erledigt, die '
      'Bestellung gehört weiter der neuen Person', () async {
    final outbox = OutboxRepository(shop.db);
    final syncState = SyncStateRepository(shop.db);
    final server = FakeServer.beispiel(pageSize: 50);
    final tokens = MemoryTokenStore();
    await tokens.write(FakeServer.token);
    await syncState.saveRegister(
      registerId: FakeServer.registerId,
      registerName: 'Kassa 1',
      businessId: FakeServer.businessId,
    );
    await ServerChanges(
      shop.db,
    ).replaceAll(server.pages(), at: shop.clock.now());
    final service = SyncService(
      api: ServerApi(
        baseUrl: 'https://kassa.example',
        client: server,
        appVersion: '1.16.0',
      ),
      tokens: tokens,
      syncState: syncState,
      changes: ServerChanges(shop.db),
      outbox: outbox,
      payloads: PushPayloads(shop.db),
      clock: shop.clock,
    );
    addTearDown(service.dispose);

    await openAndHandOver();
    final handed = (await shop.db.select(shop.db.outboxRows).get())
        .singleWhere((r) => r.ref == '$_orderId/3')
        .id;
    // Ein Server ohne 0009 kennt die Art nicht.
    server.pushStatuses[handed] = 'rejected';

    await service.syncNow();

    List<String> sent() => [
      for (final request in server.pushRequests)
        for (final e in request)
          if (e['kind'] == 'order_event') '${e['orderId']}/${e['eventSeq']}',
    ];
    expect(sent(), contains('$_orderId/3'));
    final left = await shop.db.select(shop.db.outboxRows).get();
    expect({for (final r in left) r.ref: r.state}, {
      '$_orderId/3': 'rejected',
    });
    final counts = await outbox.watchCounts().first;
    expect((counts.pending, counts.rejected), (0, 1));
    expect((await syncState.current()).lastError, isNull);
    // Er geht nicht noch einmal.
    final before = sent().length;
    await service.syncNow();
    expect(sent(), hasLength(before));

    final order = (await orders.find(_orderId))!;
    expect(order.state, OrderState.open);
    expect((order.ownerId, order.ownerName), (ben.id, 'Ben'));
    final e = (await orders.events(_orderId)).last;
    expect((e.kind, e.details['toId']), (OrderEventKind.handedOver, ben.id));
  });
}
