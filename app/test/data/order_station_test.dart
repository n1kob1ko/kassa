// Bestellungen je Station (Stufe 3a, Task 3): welche Zeile zu welcher
// Station gehört, welche Zettel entstehen und was im Protokoll steht.

import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/station.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late KitchenSlipRepository slips;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    slips = KitchenSlipRepository(shop.db, shop.clock);
  });
  tearDown(() => shop.close());

  /// Küche und Bar drucken; die Getränke gehören zur Bar.
  final kitchenAndBar = StationRouting(
    printing: const {kitchenStation, 'bar'},
    categoryStations: {cola.categoryId: 'bar'},
  );

  Future<({Order order, int round, KitchenSlip? slip})> round(
    String orderId,
    String roundId,
    Cart lines, {
    StationRouting? routing,
    bool kitchenOn = true,
  }) => orders.placeRound(
    orderId: orderId,
    kind: OrderKind.table,
    number: 5,
    roundId: roundId,
    lines: lines,
    staff: shop.anna,
    kitchenOn: kitchenOn,
    kitchenSkipCategories: const {},
    routing: routing,
  );

  final colaAndBowl = const Cart.empty()
      .add(cola)
      .add(huhnBowl, options: [xxl, nudeln]);

  Future<List<String>> rawDetails(String orderId, String kind) async => [
    for (final r
        in await shop.db
            .customSelect(
              'SELECT details_json FROM order_events WHERE order_id = ? '
              'AND kind = ? ORDER BY seq',
              variables: [
                Variable.withString(orderId),
                Variable.withString(kind),
              ],
            )
            .get())
      r.read<String>('details_json'),
  ];

  OrderLine lineOf(Order o, String itemId) =>
      o.lines.firstWhere((l) => l.snapshot.itemId == itemId);

  test('Runde mit Cola (Bar) und Bowl (Küche): zwei Zettel, Zeilen tragen bar '
      'und kitchen, slip im Ergebnis ist der der Küche', () async {
    final r = await round('t5', 'r1', colaAndBowl, routing: kitchenAndBar);
    expect(lineOf(r.order, 'cola').station, 'bar');
    expect(lineOf(r.order, 'cola').forKitchen, isTrue);
    expect(lineOf(r.order, 'huhn-bowl').station, kitchenStation);
    expect(lineOf(r.order, 'huhn-bowl').forKitchen, isTrue);
    expect(r.slip!.station, kitchenStation);
    expect(r.slip!.kind, KitchenSlipKind.round);
    expect(r.slip!.eventSeq, 2);
    final all = await slips.forEvent('t5', 2);
    expect([for (final s in all) s.station], [kitchenStation, 'bar']);
    expect(all.every((s) => s.kind == KitchenSlipKind.round), isTrue);
    expect(all.every((s) => s.state == KitchenSlipState.pending), isTrue);
    expect(await shop.count('kitchen_slips'), 2);

    // Das Protokoll nennt die Station nur bei der Bar.
    final lines = (await orders.events('t5'))[1].details['lines'] as List;
    expect((lines[0] as Map)['station'], 'bar');
    expect((lines[1] as Map).containsKey('station'), isFalse);
  });

  group('Byte für Byte wie in 1.13.0', () {
    Future<void> expectLegacyJson(Future<Object?> Function() place) async {
      await place();
      final o = (await orders.find('t5'))!;
      final cola0 = lineOf(o, 'cola');
      final bowl = lineOf(o, 'huhn-bowl');
      // Die Vorlage: wie order_repository_test sie für 1.13.0 prüft.
      final expected = jsonEncode({
        'round': 1,
        'roundId': 'r1',
        'lines': [
          {
            'lineId': cola0.id,
            'itemId': 'cola',
            'name': 'Cola 0,33 l',
            'quantity': 1,
            'unitPriceCents': 290,
            'unitDepositCents': 25,
            'taxPercent': 20,
            'options': <String>[],
            'forKitchen': true,
          },
          {
            'lineId': bowl.id,
            'itemId': 'huhn-bowl',
            'name': 'Huhn Bowl',
            'quantity': 1,
            'unitPriceCents': 1190,
            'unitDepositCents': 0,
            'taxPercent': 10,
            'options': ['XXL', 'Nudeln'],
            'forKitchen': true,
          },
        ],
      });
      expect(await rawDetails('t5', 'round'), [expected]);
      expect(cola0.station, kitchenStation);
      expect(cola0.course, 1);
      expect((await orders.find('t5'))!.courseCalled, 1);
      expect(await shop.count('kitchen_slips'), 1);
      expect((await slips.forOrder('t5')).single.station, kitchenStation);
    }

    test(
      'ohne routing: genau ein Zettel kitchen, Eintrag round wie in 1.13.0',
      () => expectLegacyJson(() => round('t5', 'r1', colaAndBowl)),
    );

    test(
      'mit routing nur für die Küche und ohne Gänge: derselbe Eintrag',
      () => expectLegacyJson(
        () => round(
          't5',
          'r1',
          colaAndBowl,
          routing: const StationRouting(printing: {kitchenStation}),
        ),
      ),
    );
  });

  test('Küche aus, Bar da: Cola bekommt den Zettel der Bar, Bowl hat station '
      'leer und forKitchen false', () async {
    final r = await round(
      't5',
      'r1',
      colaAndBowl,
      routing: StationRouting(
        printing: const {'bar'},
        categoryStations: {cola.categoryId: 'bar'},
      ),
    );
    expect(lineOf(r.order, 'cola').station, 'bar');
    expect(lineOf(r.order, 'huhn-bowl').station, '');
    expect(lineOf(r.order, 'huhn-bowl').forKitchen, isFalse);
    expect(r.slip!.station, 'bar');
    expect(await shop.count('kitchen_slips'), 1);
    final lines = (await orders.events('t5'))[1].details['lines'] as List;
    expect((lines[0] as Map)['station'], 'bar');
    expect((lines[1] as Map)['forKitchen'], isFalse);
    expect((lines[1] as Map).containsKey('station'), isFalse);
  });

  test('Kategorie nach dem Bestellen von Bar auf Küche gestellt: Storno der '
      'Cola geht an bar', () async {
    final r = await round('t5', 'r1', colaAndBowl, routing: kitchenAndBar);
    final c = await orders.cancel(
      't5',
      lineId: lineOf(r.order, 'cola').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
      printing: const {kitchenStation, 'bar'},
    );
    expect(c.slip!.station, 'bar');
    expect(c.slip!.kind, KitchenSlipKind.cancel);
  });

  test('Bar druckt nicht mehr (nicht in printing): Storno der Cola schreibt '
      'das Protokoll und keinen Zettel', () async {
    final r = await round('t5', 'r1', colaAndBowl, routing: kitchenAndBar);
    final before = await shop.count('kitchen_slips');
    final c = await orders.cancel(
      't5',
      lineId: lineOf(r.order, 'cola').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
      printing: const {kitchenStation},
    );
    expect(c.slip, isNull);
    expect(await shop.count('kitchen_slips'), before);
    expect((await orders.events('t5')).last.kind, OrderEventKind.lineCancelled);
  });

  test('Küche beim Bestellen aus (Bowl ohne Station), danach an: Storno der '
      'Bowl schreibt keinen Zettel', () async {
    final r = await round('t5', 'r1', colaAndBowl, kitchenOn: false);
    expect(lineOf(r.order, 'huhn-bowl').station, '');
    expect(r.slip, isNull);
    final c = await orders.cancel(
      't5',
      lineId: lineOf(r.order, 'huhn-bowl').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
    );
    expect(c.slip, isNull);
    expect(await shop.count('kitchen_slips'), 0);
  });

  test('alles Offene stornieren mit zwei Stationen: je Station ein Zettel mit '
      'dem ersten seq', () async {
    await round('t5', 'r1', colaAndBowl, routing: kitchenAndBar);
    final c = await orders.cancelAllOpen(
      't5',
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
      printing: const {kitchenStation, 'bar'},
    );
    final events = await orders.events('t5');
    final firstCancel = events
        .firstWhere((e) => e.kind == OrderEventKind.lineCancelled)
        .seq;
    expect(c.slip!.station, kitchenStation);
    expect(c.slip!.eventSeq, firstCancel);
    final all = await slips.forEvent('t5', firstCancel);
    expect([for (final s in all) s.station], [kitchenStation, 'bar']);
    expect(all.every((s) => s.kind == KitchenSlipKind.cancel), isTrue);
    expect(c.order.state, OrderState.closed);
  });

  test(
    'Tischwechsel: Zettel nur für Stationen, die schon eine Zeile haben',
    () async {
      await round(
        't5',
        'r1',
        const Cart.empty().add(cola),
        routing: kitchenAndBar,
      );
      final m = await orders.moveToTable(
        't5',
        8,
        staff: shop.anna,
        kitchenOn: true,
        printing: const {kitchenStation, 'bar'},
      );
      expect(m.slip!.station, 'bar');
      expect(m.slip!.kind, KitchenSlipKind.move);
      expect(await slips.forEvent('t5', m.slip!.eventSeq), hasLength(1));

      await round(
        't5',
        'r2',
        const Cart.empty().add(teigtaschen),
        routing: kitchenAndBar,
      );
      final back = await orders.moveToTable(
        't5',
        9,
        staff: shop.anna,
        kitchenOn: true,
        printing: const {kitchenStation, 'bar'},
      );
      final all = await slips.forEvent('t5', back.slip!.eventSeq);
      expect([for (final s in all) s.station], [kitchenStation, 'bar']);

      // Eine Station, die nicht druckt, bekommt keinen.
      final third = await orders.moveToTable(
        't5',
        10,
        staff: shop.anna,
        kitchenOn: true,
        printing: const {kitchenStation},
      );
      expect(
        [
          for (final s in await slips.forEvent('t5', third.slip!.eventSeq))
            s.station,
        ],
        [kitchenStation],
      );
    },
  );

  test('dieselbe Runde zweimal (gleiche roundId): weiter genau eine Runde und '
      'je Station ein Zettel', () async {
    final first = await round('t5', 'r1', colaAndBowl, routing: kitchenAndBar);
    final again = await round('t5', 'r1', colaAndBowl, routing: kitchenAndBar);
    expect(first.slip, isNotNull);
    expect(again.slip, isNull);
    expect(again.round, 1);
    expect(await shop.count('order_lines'), 2);
    expect(await shop.count('kitchen_slips'), 2);
    expect(await shop.count('order_events'), 2);
  });

  test('forEvent: Küche zuerst, dann nach Station', () async {
    await round('t5', 'r1', colaAndBowl, routing: kitchenAndBar);
    final all = await slips.forEvent('t5', 2);
    // "bar" kommt im Alphabet vor "kitchen"; die Küche steht trotzdem vorn.
    expect([for (final s in all) s.station], [kitchenStation, 'bar']);
    expect(await slips.forEvent('t5', 99), isEmpty);
    expect(await slips.forEvent('andere', 2), isEmpty);
  });

  test('saveDraft bei gesperrter Bestellung wirft; derselbe Entwurf noch '
      'einmal geht', () async {
    final o = await tisch5(orders);
    final draft = const Cart.empty().add(cola);
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: draft,
      staff: shop.anna,
    );
    await orders.lockForPayment(
      cart: billOf(o, {'cola': 1}),
      paymentId: 'karte-1',
    );
    await expectLater(
      orders.saveDraft(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        draft: draft.add(cola),
        staff: shop.anna,
      ),
      throwsA(isA<OrderLockedException>()),
    );
    await expectLater(
      orders.saveDraft(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        draft: const Cart.empty(),
        staff: shop.anna,
      ),
      throwsA(isA<OrderLockedException>()),
    );
    // Derselbe Entwurf: kein Fehler, nichts ändert sich.
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: draft,
      staff: shop.anna,
    );
    final now = (await orders.find(tisch5Id))!;
    expect(now.draft.lines.single.quantity, 1);
    expect(now.state, OrderState.open);
    expect(now.isLocked, isTrue);
  });
}
