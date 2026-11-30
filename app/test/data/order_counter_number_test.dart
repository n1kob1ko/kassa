// Stufe 4b-1, Task 8: Die Kassa nennt die Nummer der Theke schon bei
// "+ Theke" und speichert erst beim ersten Tipp. Ist die Nummer bis dahin
// offen belegt (etwa von einem Handgerät), bekommt die neue Bestellung die
// nächste freie. An einem Tisch bleibt alles wie bisher. Dass der Küchenbon
// die neue Nummer trägt, prüft test/remote/evening_test.dart (Theke).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';

import '../support/demo_fixtures.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
  });
  tearDown(() => shop.close());

  Future<Order> round(String id, OrderKind kind, int number) async =>
      (await orders.placeRound(
        orderId: id,
        kind: kind,
        number: number,
        roundId: '$id-1',
        lines: const Cart.empty().add(cola),
        staff: shop.anna,
        kitchenOn: true,
        kitchenSkipCategories: const {},
      )).order;

  Future<Order> draft(String id, OrderKind kind, int number) async {
    await orders.saveDraft(
      orderId: id,
      kind: kind,
      number: number,
      draft: const Cart.empty().add(cola),
      staff: shop.anna,
    );
    return (await orders.find(id))!;
  }

  Future<Map<String, dynamic>> opened(String id) async =>
      (await orders.events(id))
          .firstWhere((e) => e.kind == OrderEventKind.opened)
          .details;

  test('Theke: saveDraft und placeRound mit einer Nummer, die schon offen '
      'belegt ist, legen die Bestellung mit der nächsten freien Nummer an; '
      'eine freie Nummer bleibt, wie sie ist; an einem Tisch ändert sich '
      'nichts (TableTakenException wie bisher)', () async {
    // Eine freie Nummer bleibt.
    final a = await round('theke-a', OrderKind.counter, 1);
    expect(a.number, 1);
    expect((await opened('theke-a'))['number'], 1);

    // saveDraft mit der belegten 1: die nächste freie.
    final b = await draft('theke-b', OrderKind.counter, 1);
    expect(b.number, 2);

    // placeRound mit der belegten 1: die nächste freie; Protokoll und
    // Küchenbon tragen sie.
    final placed = await orders.placeRound(
      orderId: 'theke-c',
      kind: OrderKind.counter,
      number: 1,
      roundId: 'theke-c-1',
      lines: const Cart.empty().add(cola),
      staff: shop.anna,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    expect(placed.order.number, 3);
    expect(await opened('theke-c'), containsPair('number', 3));
    expect(await opened('theke-c'), containsPair('name', 'Theke 3'));
    expect(placed.slip?.orderId, 'theke-c');

    // Eine freie Nummer bleibt, auch weit oben.
    final d = await draft('theke-d', OrderKind.counter, 7);
    expect(d.number, 7);

    // Die Bestellung mit ihrer eigenen Nummer: weiter wie bisher.
    await round('theke-b', OrderKind.counter, 2);
    expect((await orders.find('theke-b'))!.number, 2);

    expect(
      {for (final o in await orders.watchOpen().first) o.id: o.number},
      {'theke-a': 1, 'theke-b': 2, 'theke-c': 3, 'theke-d': 7},
    );

    // Am Tisch: wie bisher.
    final t4 = await round('tisch-4', OrderKind.table, 4);
    expect(t4.number, 4);
    await expectLater(
      round('tisch-4-zwei', OrderKind.table, 4),
      throwsA(isA<TableTakenException>()),
    );
    await expectLater(
      draft('tisch-4-drei', OrderKind.table, 4),
      throwsA(isA<TableTakenException>()),
    );
    expect(await orders.find('tisch-4-zwei'), isNull);
    expect(await orders.find('tisch-4-drei'), isNull);
    final t5 = await draft('tisch-5', OrderKind.table, 5);
    expect(t5.number, 5);
  });
}
