import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/card_payment_repository.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late CardPaymentRepository cards;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    cards = CardPaymentRepository(shop.db, shop.clock);
  });
  tearDown(() => shop.close());

  Future<Order> order() async => (await orders.find(tisch5Id))!;

  Future<void> begin(String id, Cart bill) => cards.begin(
    paymentId: id,
    cart: bill,
    staff: shop.anna,
    orderId: bill.order?.orderId,
  );

  /// Was eine Zahlung an der Datenbank hinterlässt (ohne den Bon selbst).
  Future<List<Object?>> snapshot() async => [
    await shop.count('pending_card_payments'),
    await shop.count('receipts'),
    await shop.count('order_events'),
    await shop.count('order_payments'),
    (await order()).lockedByPaymentId,
    [
      for (final l in (await order()).lines)
        (l.paidQuantity, l.cancelledQuantity),
    ],
  ];

  test('begin mit orderId sperrt; placeRound, cancel, moveToTable, eine '
      'zweite Zahlung werfen', () async {
    final o = await tisch5(orders);
    final events = await shop.count('order_events');
    await begin('p1', billOf(o, {'cola': 1}));

    expect((await order()).lockedByPaymentId, 'p1');
    expect((await order()).isLocked, isTrue);
    expect((await cards.pending()).single.orderId, tisch5Id);
    // Sperren ist kein Vorgang der Bestellung.
    expect(await shop.count('order_events'), events);

    final before = await snapshot();
    await expectLater(
      orders.placeRound(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        roundId: 'tisch-5-runde-3',
        lines: const Cart.empty().add(cola),
        staff: orderStaff,
        kitchenOn: true,
        kitchenSkipCategories: const {},
      ),
      throwsA(isA<OrderLockedException>()),
    );
    await expectLater(
      orders.cancel(
        tisch5Id,
        lineId: lineOfItem(o, 'teigtaschen').id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: orderStaff,
        kitchenOn: true,
      ),
      throwsA(isA<OrderLockedException>()),
    );
    await expectLater(
      orders.moveToTable(tisch5Id, 7, staff: orderStaff, kitchenOn: true),
      throwsA(isA<OrderLockedException>()),
    );
    // Eine zweite Kartenzahlung für andere Stück derselben Bestellung.
    await expectLater(
      begin('p2', billOf(o, {'teigtaschen': 1})),
      throwsA(isA<OrderLockedException>()),
    );
    // Und bar.
    await expectLater(
      shop.receipts.finalizeCashSale(
        saleId: 'b1',
        cart: billOf(o, {'teigtaschen': 1}),
        givenCents: 5000,
        staff: shop.anna,
      ),
      throwsA(isA<OrderPaymentConflictException>()),
    );
    expect(await snapshot(), before);
    expect((await cards.pending()).map((p) => p.id), ['p1']);
  });

  test('discard gibt frei; finalizeCardSale schreibt den Bon, vermerkt die '
      'Stück, gibt frei', () async {
    final o = await tisch5(orders);
    await begin('p1', billOf(o, {'cola': 1}));
    await cards.discard('p1');
    expect((await order()).lockedByPaymentId, isNull);
    expect(await cards.pending(), isEmpty);
    expect(lineOfItem(await order(), 'cola').paidQuantity, 0);

    // Nach der Freigabe geht eine neue Zahlung.
    final bill = billOf(o, {'cola': 1});
    await begin('p2', bill);
    expect((await order()).lockedByPaymentId, 'p2');
    final r = await shop.receipts.finalizeCardSale(
      saleId: 'p2',
      cart: bill,
      staff: shop.anna,
      provider: 'sumup',
      txCode: 'TX1',
    );
    expect((r.orderId, r.orderName, r.totalCents), (tisch5Id, 'Tisch 5', 315));
    final now = await order();
    expect(now.state, OrderState.open);
    expect(now.lockedByPaymentId, isNull);
    expect(lineOfItem(now, 'cola').paidQuantity, 1);
    expect(await cards.pending(), isEmpty);
    // Danach ist die Bestellung wieder änderbar.
    await orders.cancel(
      tisch5Id,
      lineId: lineOfItem(o, 'teigtaschen').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: orderStaff,
      kitchenOn: false,
    );
  });

  test('unlockByPayment ohne passende Sperre ändert nichts', () async {
    final o = await tisch5(orders);
    await begin('p1', billOf(o, {'cola': 1}));
    await orders.unlockByPayment('andere');
    expect((await order()).lockedByPaymentId, 'p1');
    await orders.unlockByPayment('p1');
    expect((await order()).lockedByPaymentId, isNull);
  });

  test(
    'begin auf eine gesperrte Bestellung wirft und schreibt nichts',
    () async {
      final o = await tisch5(orders);
      await begin('p1', billOf(o, {'cola': 1}));
      final before = await snapshot();
      final pendingBefore = await cards.pending();
      await expectLater(
        begin('p2', billOf(o, {'cola': 1})),
        throwsA(isA<OrderLockedException>()),
      );
      // Dieselbe Id noch einmal: die Zeile wird nicht überschrieben.
      await expectLater(
        begin('p1', billOf(o, {'cola': 1})),
        throwsA(isA<OrderLockedException>()),
      );
      expect(await snapshot(), before);
      expect(
        [for (final p in await cards.pending()) (p.id, p.cartJson)],
        [for (final p in pendingBefore) (p.id, p.cartJson)],
      );
    },
  );

  test('begin auf eine Bestellung, die zu Ende ist: OrderClosedException, '
      'nichts geschrieben', () async {
    final o = await tisch5(orders);
    final bill = billOf(o);
    await shop.receipts.finalizeCashSale(
      saleId: 'b1',
      cart: bill,
      givenCents: bill.pricing.dueCents,
      staff: shop.anna,
    );
    expect((await order()).state, OrderState.closed);
    final before = await snapshot();
    await expectLater(
      begin('p1', billOf(o, {'cola': 1})),
      throwsA(isA<OrderClosedException>()),
    );
    expect(await snapshot(), before);
  });

  test('begin für ein Stück, das inzwischen bar bezahlt ist: wirft, keine '
      'Sperre, kein Eintrag in pending', () async {
    final o = await tisch5(orders);
    // Beide Cola bar, die Zahl-Ansicht der Karte hatte noch eine Cola.
    await shop.receipts.finalizeCashSale(
      saleId: 'b1',
      cart: billOf(o, {'cola': 2}),
      givenCents: 1000,
      staff: shop.anna,
    );
    final before = await snapshot();
    await expectLater(
      begin('p1', billOf(o, {'cola': 1})),
      throwsA(isA<OrderPaymentConflictException>()),
    );
    expect(await snapshot(), before);
    expect((await order()).lockedByPaymentId, isNull);
    expect(await cards.pending(), isEmpty);
  });

  test(
    'begin: orderId und Bestellung des Bons müssen zusammenpassen',
    () async {
      final o = await tisch5(orders);
      await expectLater(
        cards.begin(
          paymentId: 'p1',
          cart: billOf(o, {'cola': 1}),
          staff: shop.anna,
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        cards.begin(
          paymentId: 'p1',
          cart: cart,
          staff: shop.anna,
          orderId: tisch5Id,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await cards.pending(), isEmpty);
      expect((await order()).lockedByPaymentId, isNull);
    },
  );

  test('Neustart (neue Datenbank-Verbindung) mit offener Zahlung: Bestellung '
      'weiter gesperrt, pending() trägt orderId', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final dir = await Directory.systemTemp.createTemp('kassa_order_card');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/kassa.sqlite');
    final clock = FixedClock(DateTime(2026, 11, 17, 11));

    final first = KassaDatabase(NativeDatabase(file));
    await CatalogRepository(first).importCatalog(catalog);
    final firstOrders = OrderRepository(
      first,
      clock,
      DayRepository(first, clock),
    );
    final o = await tisch5(firstOrders);
    await CardPaymentRepository(first, clock).begin(
      paymentId: 'p1',
      cart: billOf(o, {'cola': 1}),
      staff: orderStaff,
      orderId: tisch5Id,
    );
    await CardPaymentRepository(first, clock).markUnknown('p1');
    await first.close();

    final second = KassaDatabase(NativeDatabase(file));
    addTearDown(second.close);
    final secondOrders = OrderRepository(
      second,
      clock,
      DayRepository(second, clock),
    );
    final p = (await CardPaymentRepository(second, clock).pending()).single;
    expect((p.id, p.orderId, p.unknown), ('p1', tisch5Id, true));
    final after = (await secondOrders.find(tisch5Id))!;
    expect(after.lockedByPaymentId, 'p1');
    await expectLater(
      secondOrders.placeRound(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        roundId: 'tisch-5-runde-3',
        lines: const Cart.empty().add(cola),
        staff: orderStaff,
        kitchenOn: true,
        kitchenSkipCategories: const {},
      ),
      throwsA(isA<OrderLockedException>()),
    );
    await expectLater(
      secondOrders.moveToTable(tisch5Id, 7, staff: orderStaff, kitchenOn: true),
      throwsA(isA<OrderLockedException>()),
    );
  });

  test('begin ohne Bestellung: wie in 1.12.0, orderId leer', () async {
    await cards.begin(paymentId: 'p1', cart: cart, staff: shop.anna);
    final p = (await cards.pending()).single;
    expect((p.id, p.orderId), ('p1', null));
    await cards.discard('p1');
    expect(await cards.pending(), isEmpty);
  });
}
