import 'package:drift/native.dart' show SqliteException;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/discount.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/receipt.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/rksv_rig.dart';
import '../support/sales.dart';

/// Stand der Datenbank und Stand aus dem Protokoll, in derselben Form.
Future<(List<Object>, List<Object>)> statesOf(
  OrderRepository orders,
  String orderId,
) async {
  final o = (await orders.find(orderId))!;
  final r = replayOrder(await orders.events(orderId));
  final byId = {for (final l in r.lines) l.lineId: l};
  return (
    <Object>[
      o.kind,
      o.number,
      o.state,
      for (final l in o.lines)
        (l.id, l.orderedQuantity, l.cancelledQuantity, l.paidQuantity),
    ],
    <Object>[
      r.kind,
      r.number,
      r.state,
      for (final l in o.lines)
        if (byId[l.id] case final x?)
          (x.lineId, x.ordered, x.cancelled, x.paid)
        else
          'fehlt ${l.id}',
    ],
  );
}

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late SettingsRepository settings;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    settings = SettingsRepository(shop.db);
  });
  tearDown(() => shop.close());

  Future<List<OrderEventKind>> kinds(String orderId) async => [
    for (final e in await orders.events(orderId)) e.kind,
  ];

  Future<Order> order(String id) async => (await orders.find(id))!;

  Future<Receipt> cash(String saleId, Cart cart) =>
      shop.receipts.finalizeCashSale(
        saleId: saleId,
        cart: cart,
        givenCents: cart.pricing.dueCents,
        staff: shop.anna,
      );

  Future<List<Map<String, Object?>>> rows(String sql) async => [
    for (final r in await shop.db.customSelect(sql).get()) r.data,
  ];

  Future<void> expectReplay(String orderId) async {
    final (db, replay) = await statesOf(orders, orderId);
    expect(replay, db);
  }

  test('Alles bar: ein Bon über 24,70 mit orderName "Tisch 5", alle Stück '
      'bezahlt, Bestellung zu Ende, Einträge paid und closed', () async {
    final o = await tisch5(orders);
    final r = await cash('b1', billOf(o));
    expect(r.totalCents, 2470);
    expect(r.orderId, tisch5Id);
    expect(r.orderName, 'Tisch 5');
    final stored = await shop.receipts.byId('b1');
    expect((stored.orderId, stored.orderName), (tisch5Id, 'Tisch 5'));
    expect(stored.lines.map((l) => (l.itemId, l.quantity)), [
      ('cola', 2),
      ('huhn-bowl', 1),
      ('teigtaschen', 1),
    ]);

    final after = await order(tisch5Id);
    expect(after.state, OrderState.closed);
    expect(after.closedAt, shop.clock.now());
    expect(after.openCents, 0);
    for (final l in after.lines) {
      expect(l.paidQuantity, l.orderedQuantity);
    }
    expect(await kinds(tisch5Id), [
      OrderEventKind.opened,
      OrderEventKind.round,
      OrderEventKind.round,
      OrderEventKind.paid,
      OrderEventKind.closed,
    ]);
    final paid = (await orders.events(tisch5Id))
        .firstWhere((e) => e.kind == OrderEventKind.paid);
    expect(paid.details['receiptId'], 'b1');
    expect(paid.details['receiptNumber'], r.number);
    expect(paid.details['totalCents'], 2470);
    expect(paid.details['units'], [
      for (final l in o.lines) {'lineId': l.id, 'quantity': l.orderedQuantity},
    ]);
    expect(paid.businessDayId, await shop.dayId());
    expect(
      await rows(
        'SELECT receipt_id, order_line_id, quantity, order_id '
        'FROM order_payments ORDER BY quantity DESC, order_line_id',
      ),
      [
        {
          'receipt_id': 'b1',
          'order_line_id': lineOfItem(o, 'cola').id,
          'quantity': 2,
          'order_id': tisch5Id,
        },
        for (final id in [
          lineOfItem(o, 'huhn-bowl').id,
          lineOfItem(o, 'teigtaschen').id,
        ]..sort())
          {
            'receipt_id': 'b1',
            'order_line_id': id,
            'quantity': 1,
            'order_id': tisch5Id,
          },
      ],
    );
    // Jeder Eintrag steht in "noch zu senden".
    expect(
      (await rows(
        "SELECT ref FROM outbox WHERE kind = 'order_event' ORDER BY ref",
      )).map((r) => r['ref']),
      [for (var s = 1; s <= 5; s++) '$tisch5Id/$s'],
    );
    await expectReplay(tisch5Id);
  });

  test('Entwurf liest sich leer (Artikel gelöscht), dann alles bar: die '
      'Bestellung ist zu Ende, genau ein closed mit Kassentag', () async {
    final o = await tisch5(orders);
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: Cart.empty().add(catalog.item('mochi')),
      staff: shop.anna,
    );
    await shop.db.customStatement("DELETE FROM items WHERE id = 'mochi'");
    expect((await order(tisch5Id)).draft.isEmpty, isTrue);

    await cash('b1', billOf(o));
    final after = await order(tisch5Id);
    expect(after.state, OrderState.closed);
    expect(after.draft.isEmpty, isTrue);
    expect(await kinds(tisch5Id), [
      OrderEventKind.opened,
      OrderEventKind.round,
      OrderEventKind.round,
      OrderEventKind.paid,
      OrderEventKind.closed,
    ]);
    expect(
      (await orders.events(tisch5Id)).last.businessDayId,
      await shop.dayId(),
    );
    await expectReplay(tisch5Id);
    expect(await orders.openCount(), 0);
  });

  test('Getrennt: Bon 1 (1 Cola, Bowl), Bon 2 (1 Cola, Teigtaschen): nach '
      'Bon 1 offen 9,65, nach Bon 2 zu Ende', () async {
    final o = await tisch5(orders);
    final r1 = await cash('b1', billOf(o, {'cola': 1, 'huhn-bowl': 1}));
    expect(r1.totalCents, 1505);
    var now = await order(tisch5Id);
    expect(now.state, OrderState.open);
    expect(now.openCents, 965);
    expect(lineOfItem(now, 'cola').paidQuantity, 1);
    expect(lineOfItem(now, 'huhn-bowl').paidQuantity, 1);
    expect(lineOfItem(now, 'teigtaschen').paidQuantity, 0);
    expect((await kinds(tisch5Id)).last, OrderEventKind.paid);
    await expectReplay(tisch5Id);

    final r2 = await cash('b2', billOf(now, {'cola': 1, 'teigtaschen': 1}));
    expect(r2.totalCents, 965);
    expect(r2.orderName, 'Tisch 5');
    now = await order(tisch5Id);
    expect(now.state, OrderState.closed);
    expect(now.openCents, 0);
    expect((await kinds(tisch5Id)).sublist(3), [
      OrderEventKind.paid,
      OrderEventKind.paid,
      OrderEventKind.closed,
    ]);
    await expectReplay(tisch5Id);
  });

  test('der Entwurf des Sofort-Bons bleibt nach dem Zahlen einer Bestellung '
      'liegen (bar, Karte, Gutschein, Summe 0)', () async {
    final voucher = await sellVoucher(shop, 2000);
    await settings.writeDraft('{"sofort":1}');
    final o = await tisch5(orders);

    await cash('bar', billOf(o, {'cola': 1}));
    expect(await settings.readDraft(), '{"sofort":1}');

    await shop.receipts.finalizeCardSale(
      saleId: 'karte',
      cart: billOf(await order(tisch5Id), {'cola': 1}),
      staff: shop.anna,
      provider: 'sumup',
      txCode: 'TX-karte',
      tipCents: 50,
    );
    expect(await settings.readDraft(), '{"sofort":1}');

    await shop.receipts.finalizeVoucherSale(
      saleId: 'gutschein',
      cart: billOf(await order(tisch5Id), {
        'teigtaschen': 1,
      }).applyVoucher(applied(voucher)),
      staff: shop.anna,
    );
    expect(await settings.readDraft(), '{"sofort":1}');

    await orders.placeRound(
      orderId: 'wasser',
      kind: OrderKind.table,
      number: 2,
      roundId: 'wasser-1',
      lines: const Cart.empty().add(leitungswasser),
      staff: orderStaff,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    final zero = await cash('null', billOf(await order('wasser')));
    expect(zero.totalCents, 0);
    expect(await settings.readDraft(), '{"sofort":1}');
    expect((await order('wasser')).state, OrderState.closed);

    // Gegenprobe: ein Bon von "Sofort kassieren" nimmt den Entwurf mit.
    await shop.sell('sofort');
    expect(await settings.readDraft(), isNull);
  });

  test('zweimal finalizeCashSale mit derselben saleId: ein Bon, einmal '
      'bezahlt', () async {
    final o = await tisch5(orders);
    final bill = billOf(o, {'cola': 1});
    final first = await cash('b1', bill);
    final eventsBefore = (await orders.events(tisch5Id)).length;
    final second = await cash('b1', bill);
    expect(second.id, first.id);
    expect(second.number, first.number);
    expect(await shop.count('receipts'), 1);
    expect(lineOfItem(await order(tisch5Id), 'cola').paidQuantity, 1);
    expect((await orders.events(tisch5Id)).length, eventsBefore);
    expect(await shop.count('order_payments'), 1);
    await expectReplay(tisch5Id);
  });

  test(
    'zwei Bons über dasselbe letzte Stück: der zweite wirft '
    'OrderPaymentConflictException, kein Bon, keine Nummer verbraucht',
    () async {
      final o = await tisch5(orders);
      await settings.writeDraft('{"sofort":1}');
      final a = billOf(o, {'teigtaschen': 1});
      final b = billOf(o, {'teigtaschen': 1, 'cola': 1});
      final first = await cash('a', a);
      final eventsBefore = await kinds(tisch5Id);
      final outboxBefore = await shop.count('outbox');

      await expectLater(
        cash('b', b),
        throwsA(isA<OrderPaymentConflictException>()),
      );
      expect(await shop.receipts.find('b'), isNull);
      expect(await shop.count('receipts'), 1);
      expect(await shop.count('receipt_lines'), 1);
      expect(await shop.count('payments'), 1);
      expect(await shop.count('order_payments'), 1);
      expect(await shop.count('outbox'), outboxBefore);
      expect(await kinds(tisch5Id), eventsBefore);
      expect(lineOfItem(await order(tisch5Id), 'cola').paidQuantity, 0);
      expect(await settings.readDraft(), '{"sofort":1}');

      // Die Nummer ist nicht verbraucht.
      final next = await cash('c', billOf(await order(tisch5Id), {'cola': 1}));
      expect(next.number, first.number + 1);

      // Zu Ende: jeder Bon für die Bestellung wirft.
      final rest = billOf(await order(tisch5Id));
      await cash('d', rest);
      expect((await order(tisch5Id)).state, OrderState.closed);
      await expectLater(
        cash('e', rest),
        throwsA(isA<OrderPaymentConflictException>()),
      );
      expect(await shop.receipts.find('e'), isNull);
      await expectReplay(tisch5Id);
    },
  );

  test(
    'eine andere Zahlung sperrt die Bestellung: OrderPaymentConflictException; '
    'die eigene Sperre geht mit dem Bon weg',
    () async {
      final o = await tisch5(orders);
      await shop.db.customStatement(
        "UPDATE orders SET locked_by_payment_id = 'karte-1' WHERE id = ?",
        [tisch5Id],
      );
      await expectLater(
        cash('bar', billOf(o, {'cola': 1})),
        throwsA(isA<OrderPaymentConflictException>()),
      );
      expect(await shop.receipts.find('bar'), isNull);

      await cash('karte-1', billOf(o, {'cola': 1}));
      final now = await order(tisch5Id);
      expect(now.lockedByPaymentId, isNull);
      expect(lineOfItem(now, 'cola').paidQuantity, 1);
    },
  );

  test('Preis geändert und Artikel gelöscht vor dem Zahlen: der Bon trägt '
      'Namen, Preis, Optionen und Gruppennamen der Bestellung', () async {
    await tisch5(orders);
    await shop.catalogRepo.updateItem('cola', priceCents: 990);
    await shop.catalogRepo.updateItem('huhn-bowl', priceCents: 1);
    await shop.db.customStatement(
      "UPDATE items SET name = 'Anders' WHERE id = 'teigtaschen'",
    );
    await shop.db.customStatement(
      "UPDATE modifier_groups SET name = 'Neu' WHERE name = 'Größe'",
    );
    await shop.db.customStatement(
      'UPDATE modifier_options SET surcharge_cents = 999 WHERE id = ?',
      [xxl.id],
    );
    await shop.db.customStatement("DELETE FROM items WHERE id = 'huhn-bowl'");

    final r = await cash('b1', billOf(await order(tisch5Id)));
    expect(r.totalCents, 2470);
    expect(r.lines.map((l) => (l.itemId, l.name, l.unitPriceCents)), [
      ('cola', 'Cola 0,33 l', 290),
      ('huhn-bowl', 'Huhn Bowl', 1190),
      ('teigtaschen', 'Teigtaschen', 650),
    ]);
    expect(r.lines.first.unitDepositCents, 25);
    expect(r.lines[2].info, '5 Stück');
    expect(
      r.lines[1].options.map(
        (o) => (o.groupName, o.optionName, o.surchargeCents),
      ),
      [
        ('Größe', 'XXL', xxl.surchargeCents),
        ('Basis', 'Nudeln', nudeln.surchargeCents),
      ],
    );
    // Gespeichert genauso.
    final stored = await shop.receipts.byId('b1');
    expect(stored.lines[1].options.map((o) => o.groupName), ['Größe', 'Basis']);
    expect(stored.lines[1].unitPriceCents, 1190);
  });

  test('Rabatt 10 % auf den Bon und ein Gutschein: Bon wie in 1b, Stück '
      'bezahlt', () async {
    final voucher = await sellVoucher(shop, 500);
    final o = await tisch5(orders);
    const discount = Discount.percent(10, DiscountReason.regular);
    final bill = billOf(o)
        .setReceiptDiscount(discount)
        .applyVoucher(applied(voucher));
    final plain = const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln])
        .add(teigtaschen)
        .setReceiptDiscount(discount)
        .applyVoucher(applied(voucher));
    final p = plain.pricing;

    final r = await cash('b1', bill);
    expect(r.totalCents, p.totalCents);
    expect(r.goodsCents, p.goodsCents);
    expect(r.depositCents, p.depositCents);
    expect(r.discountCents, p.discountCents);
    expect(r.discount?.percent, 10);
    expect(r.discount?.amountCents, p.receiptDiscountCents);
    expect(r.payments.map((x) => (x.kind, x.amountCents)), [
      (PaymentKind.voucher, 500),
      (PaymentKind.cash, p.dueCents),
    ]);
    expect(
      [for (final l in r.lines) l.discountCents],
      [for (final l in p.lines) l.discountCents],
    );
    expect(
      [for (final l in r.lines) l.grossByRate],
      [
        for (final l in p.lines)
          {
            for (final e in l.grossByRate.entries)
              if (e.value != 0) e.key: e.value,
          },
      ],
    );
    expect((await shop.vouchers.byId(voucher.id))!.balanceCents, 0);

    final after = await order(tisch5Id);
    expect(after.state, OrderState.closed);
    for (final l in after.lines) {
      expect(l.paidQuantity, l.orderedQuantity);
    }
    await expectReplay(tisch5Id);
  });

  test('Storno von Bon 1 bei offener Bestellung: seine Stück sind wieder '
      'offen, Eintrag payment_voided, Storno-Bon trägt "Tisch 5"', () async {
    final o = await tisch5(orders);
    await cash('b1', billOf(o, {'cola': 1, 'huhn-bowl': 1}));
    final v = await shop.receipts.voidReceipt('b1', staff: shop.chef);
    expect(v.kind, ReceiptKind.voided);
    expect((v.orderId, v.orderName), (tisch5Id, 'Tisch 5'));
    final storedVoid = await shop.receipts.byId(v.id);
    expect((storedVoid.orderId, storedVoid.orderName), (tisch5Id, 'Tisch 5'));

    final now = await order(tisch5Id);
    expect(now.state, OrderState.open);
    expect(now.openCents, 2470);
    for (final l in now.lines) {
      expect(l.paidQuantity, 0);
    }
    final events = await orders.events(tisch5Id);
    expect(events.last.kind, OrderEventKind.paymentVoided);
    expect(events.last.staffName, 'Chef');
    expect(events.last.details, {
      'receiptId': 'b1',
      'voidReceiptId': v.id,
      'units': [
        {'lineId': lineOfItem(o, 'cola').id, 'quantity': 1},
        {'lineId': lineOfItem(o, 'huhn-bowl').id, 'quantity': 1},
      ],
    });
    expect(events.map((e) => e.kind), isNot(contains(OrderEventKind.reopened)));
    expect(
      await rows(
        'SELECT order_line_id, quantity FROM order_payments '
        "WHERE receipt_id = '${v.id}' ORDER BY order_line_id",
      ),
      [
        for (final id in [
          lineOfItem(o, 'cola').id,
          lineOfItem(o, 'huhn-bowl').id,
        ]..sort())
          {'order_line_id': id, 'quantity': -1},
      ],
    );
    await expectReplay(tisch5Id);

    // Neu bezahlt, ohne Konflikt.
    await cash('b2', billOf(now));
    expect((await order(tisch5Id)).state, OrderState.closed);
    await expectReplay(tisch5Id);
  });

  test('Storno nach dem Ende, Tisch frei: wieder offen an Tisch 5, Eintrag '
      'reopened', () async {
    final o = await tisch5(orders);
    await cash('b1', billOf(o));
    expect((await order(tisch5Id)).state, OrderState.closed);
    final slipsBefore = await shop.count('kitchen_slips');

    await shop.receipts.voidReceipt('b1', staff: shop.chef);
    final now = await order(tisch5Id);
    expect(now.state, OrderState.open);
    expect(now.closedAt, isNull);
    expect((now.kind, now.number), (OrderKind.table, 5));
    expect(now.openCents, 2470);
    final events = await orders.events(tisch5Id);
    expect(events.sublist(events.length - 2).map((e) => e.kind), [
      OrderEventKind.paymentVoided,
      OrderEventKind.reopened,
    ]);
    expect(events.last.details, {
      'kind': 'table',
      'number': 5,
      'name': 'Tisch 5',
    });
    expect(await shop.count('kitchen_slips'), slipsBefore);
    await expectReplay(tisch5Id);
  });

  test('Storno nach dem Ende, Tisch 5 neu besetzt: wieder offen als Theke, die '
      'neue Bestellung an Tisch 5 unberührt', () async {
    final o = await tisch5(orders);
    await cash('b1', billOf(o));
    await orders.placeRound(
      orderId: 'neu',
      kind: OrderKind.table,
      number: 5,
      roundId: 'neu-1',
      lines: const Cart.empty().add(cola),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    final neuBefore = await kinds('neu');
    final slipsBefore = await shop.count('kitchen_slips');
    final expectedNumber = await orders.nextCounterNumber();

    await shop.receipts.voidReceipt('b1', staff: shop.chef);
    final now = await order(tisch5Id);
    expect(now.state, OrderState.open);
    expect((now.kind, now.number), (OrderKind.counter, expectedNumber));
    expect(now.openCents, 2470);
    expect((await orders.events(tisch5Id)).last.details, {
      'kind': 'counter',
      'number': expectedNumber,
      'name': 'Theke $expectedNumber',
    });

    final neu = await order('neu');
    expect(
      (neu.kind, neu.number, neu.state),
      (OrderKind.table, 5, OrderState.open),
    );
    expect(neu.lines.single.paidQuantity, 0);
    expect(await kinds('neu'), neuBefore);
    expect(await shop.count('kitchen_slips'), slipsBefore);
    await expectReplay(tisch5Id);
    await expectReplay('neu');
  });

  Future<Order> counter(String id, int number) async =>
      (await orders.placeRound(
        orderId: id,
        kind: OrderKind.counter,
        number: number,
        roundId: '$id-1',
        lines: const Cart.empty().add(teigtaschen),
        staff: orderStaff,
        kitchenOn: false,
        kitchenSkipCategories: const {},
      )).order;

  test('Storno eines Bons einer Theke, deren Nummer inzwischen vergeben ist: '
      'nächste freie Nummer', () async {
    final th = await counter('theke', 1);
    await cash('b1', billOf(th));
    expect((await order('theke')).state, OrderState.closed);
    await counter('andere', 1);

    await shop.receipts.voidReceipt('b1', staff: shop.chef);
    final now = await order('theke');
    expect(
      (now.kind, now.number, now.state),
      (OrderKind.counter, 2, OrderState.open),
    );
    expect((await orders.events('theke')).last.details, {
      'kind': 'counter',
      'number': 2,
      'name': 'Theke 2',
    });
    expect((await order('andere')).number, 1);
    await expectReplay('theke');
  });

  test('Storno eines Bons einer Theke, deren Nummer frei ist: sie behält ihre '
      'Nummer', () async {
    final th = await counter('theke', 3);
    await cash('b1', billOf(th));
    expect((await order('theke')).state, OrderState.closed);
    await shop.receipts.voidReceipt('b1', staff: shop.chef);
    final now = await order('theke');
    expect(
      (now.kind, now.number, now.state),
      (OrderKind.counter, 3, OrderState.open),
    );
    expect((await orders.events('theke')).last.details, {
      'kind': 'counter',
      'number': 3,
      'name': 'Theke 3',
    });
    await expectReplay('theke');
  });

  test(
    'Storno-Bon eines Bons ohne Bestellung bleibt ohne Bestellung',
    () async {
      await shop.sell('s1');
      final v = await shop.receipts.voidReceipt('s1', staff: shop.chef);
      expect((v.orderId, v.orderName), (null, null));
      expect(await shop.count('order_payments'), 0);
      expect(await shop.count('order_events'), 0);
      final stored = await shop.receipts.byId('s1');
      expect((stored.orderId, stored.orderName), (null, null));
    },
  );

  group('Fehler mitten im Schreiben', () {
    late RksvRig rig;
    late OrderRepository rigOrders;

    setUp(() async {
      rig = await RksvRig.open();
      rigOrders = OrderRepository(
        rig.db,
        rig.clock,
        DayRepository(rig.db, rig.clock),
      );
      await rig.startLive();
    });
    tearDown(() => rig.db.close());

    Future<List<Object?>> snapshot() async => [
      await rig.count('receipts'),
      await rig.count('receipt_lines'),
      await rig.count('payments'),
      await rig.count('rksv_entries'),
      await rig.count('order_payments'),
      await rig.count('order_events'),
      await rig.count('outbox'),
      (await rig.stateRow()).counterCents,
      [
        for (final l in (await rigOrders.find(tisch5Id))!.lines)
          (l.paidQuantity, l.cancelledQuantity),
      ],
      (await rigOrders.find(tisch5Id))!.state,
    ];

    Future<Receipt> pay(String saleId, Cart cart) =>
        rig.receipts.finalizeCashSale(
          saleId: saleId,
          cart: cart,
          givenCents: cart.pricing.dueCents,
          staff: rig.anna,
        );

    test('Fehler mitten im Schreiben (Signatur wirft): kein Bon, kein Vermerk, '
        'kein Eintrag', () async {
      final o = await tisch5(rigOrders);
      await rig.sell('s0', cart);
      final before = await snapshot();
      await rig.db.customStatement(
        'CREATE TEMP TRIGGER fail_entry BEFORE INSERT ON rksv_entries BEGIN '
        "SELECT RAISE(ABORT, 'Signatur wirft'); END",
      );
      await expectLater(pay('b1', billOf(o)), throwsA(isA<SqliteException>()));
      expect(await rig.receipts.find('b1'), isNull);
      expect(await snapshot(), before);

      await rig.db.customStatement('DROP TRIGGER fail_entry');
      final r = await pay('b1', billOf(o));
      expect(r.number, (await rig.receipts.byId('s0')).number + 1);
      expect((await rigOrders.find(tisch5Id))!.state, OrderState.closed);
      final (db, replay) = await statesOf(rigOrders, tisch5Id);
      expect(replay, db);
    });

    test(
      'Konflikt bei laufender Signatur: die Einheit signiert gar nicht, kein '
      'Bon, keine Nummer verbraucht; dieselbe saleId gibt den Bon zurück',
      () async {
        final o = await tisch5(rigOrders);
        final first = await pay('a', billOf(o, {'teigtaschen': 1}));
        final before = await snapshot();
        final signsBefore = rig.fake.signCalls;

        await expectLater(
          pay('b', billOf(o, {'teigtaschen': 1, 'cola': 1})),
          throwsA(isA<OrderPaymentConflictException>()),
        );
        expect(rig.fake.signCalls, signsBefore);
        expect(await rig.receipts.find('b'), isNull);
        expect(await snapshot(), before);

        // Dieselbe saleId: der gespeicherte Bon, obwohl die Stück nicht mehr
        // offen sind; nichts wird signiert.
        final again = await pay('a', billOf(o, {'teigtaschen': 1}));
        expect((again.id, again.number), (first.id, first.number));
        expect(rig.fake.signCalls, signsBefore);
        expect(await snapshot(), before);

        final next = await pay(
          'c',
          billOf((await rigOrders.find(tisch5Id))!, {'cola': 1}),
        );
        expect(next.number, first.number + 1);
        expect(rig.fake.signCalls, signsBefore + 1);
      },
    );

    test('Fehler beim Vermerk an der Bestellung und beim Zurücknehmen: kein '
        'Bon, kein Storno-Bon, die Kette steht wie vorher', () async {
      final o = await tisch5(rigOrders);
      final before = await snapshot();
      await rig.db.customStatement(
        'CREATE TEMP TRIGGER fail_paid BEFORE INSERT ON order_events '
        "WHEN NEW.kind = 'paid' BEGIN "
        "SELECT RAISE(ABORT, 'Absturz beim Vermerk'); END",
      );
      await expectLater(pay('b1', billOf(o)), throwsA(isA<SqliteException>()));
      expect(await rig.receipts.find('b1'), isNull);
      expect(await snapshot(), before);
      await rig.db.customStatement('DROP TRIGGER fail_paid');

      await pay('b1', billOf(o));
      final paid = await snapshot();
      await rig.db.customStatement(
        'CREATE TEMP TRIGGER fail_back BEFORE INSERT ON order_payments '
        'WHEN NEW.quantity < 0 BEGIN '
        "SELECT RAISE(ABORT, 'Absturz beim Zurücknehmen'); END",
      );
      await expectLater(
        rig.receipts.voidReceipt('b1', staff: rig.chef),
        throwsA(isA<SqliteException>()),
      );
      expect((await rig.receipts.byId('b1')).isVoided, isFalse);
      expect(await snapshot(), paid);
    });
  });
}
