import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';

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

  Future<List<Map<String, Object?>>> rows(String sql) async => [
    for (final r in await shop.db.customSelect(sql).get()) r.data,
  ];

  Future<({Order order, int round, KitchenSlip? slip})> round(
    String orderId,
    String roundId,
    Cart lines, {
    OrderKind kind = OrderKind.table,
    int number = 5,
    bool kitchenOn = true,
    Set<String> skip = const {},
  }) => orders.placeRound(
    orderId: orderId,
    kind: kind,
    number: number,
    roundId: roundId,
    lines: lines,
    staff: shop.anna,
    kitchenOn: kitchenOn,
    kitchenSkipCategories: skip,
  );

  OrderLine lineOf(Order o, String itemId) =>
      o.lines.firstWhere((l) => l.snapshot.itemId == itemId);

  test(
    'saveDraft legt an, schreibt, und löscht eine Bestellung ohne Zeilen bei '
    'leerem Entwurf; kein Eintrag im Protokoll',
    () async {
      final draft = const Cart.empty().add(cola);
      await orders.saveDraft(
        orderId: 'o1',
        kind: OrderKind.table,
        number: 3,
        draft: draft,
        staff: shop.anna,
      );
      var o = (await orders.find('o1'))!;
      expect(o.state, OrderState.open);
      expect(o.kind, OrderKind.table);
      expect(o.number, 3);
      expect(o.openedByName, 'Anna');
      expect(o.openedAt, shop.clock.now());
      expect(o.lines, isEmpty);
      expect(o.draft.lines.single.item.id, 'cola');
      expect(o.draft.lines.single.quantity, 1);

      await orders.saveDraft(
        orderId: 'o1',
        kind: OrderKind.table,
        number: 3,
        draft: draft.add(cola),
        staff: shop.anna,
      );
      o = (await orders.find('o1'))!;
      expect(o.draft.lines.single.quantity, 2);
      expect(await orders.events('o1'), isEmpty);
      expect(await shop.count('order_events'), 0);

      await orders.saveDraft(
        orderId: 'o1',
        kind: OrderKind.table,
        number: 3,
        draft: const Cart.empty(),
        staff: shop.anna,
      );
      expect(await orders.find('o1'), isNull);
      expect(await shop.count('orders'), 0);

      // Ein leerer Entwurf legt nichts an.
      await orders.saveDraft(
        orderId: 'o2',
        kind: OrderKind.counter,
        number: 1,
        draft: const Cart.empty(),
        staff: shop.anna,
      );
      expect(await shop.count('orders'), 0);

      // Mit Zeilen bleibt die Bestellung, nur der Entwurf geht weg.
      await tisch5(orders);
      await orders.saveDraft(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        draft: const Cart.empty().add(cola),
        staff: shop.anna,
      );
      expect((await orders.find(tisch5Id))!.draft.lines, hasLength(1));
      await orders.saveDraft(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        draft: const Cart.empty(),
        staff: shop.anna,
      );
      o = (await orders.find(tisch5Id))!;
      expect(o.draft.isEmpty, isTrue);
      expect(o.lines, hasLength(3));
      expect(await shop.count('order_events'), 3);
    },
  );

  test(
    'saveDraft auf einen besetzten Tisch wirft TableTakenException',
    () async {
      await tisch5(orders);
      await expectLater(
        orders.saveDraft(
          orderId: 'andere',
          kind: OrderKind.table,
          number: 5,
          draft: const Cart.empty().add(cola),
          staff: shop.anna,
        ),
        throwsA(
          isA<TableTakenException>().having((e) => e.number, 'number', 5),
        ),
      );
      expect(await shop.count('orders'), 1);
      // An der Theke 5 darf es trotzdem geben.
      await orders.saveDraft(
        orderId: 'theke',
        kind: OrderKind.counter,
        number: 5,
        draft: const Cart.empty().add(cola),
        staff: shop.anna,
      );
      expect(await shop.count('orders'), 2);
    },
  );

  test('placeRound: Zeilen mit Schnappschuss, Einträge opened und round, '
      'Kassentag geöffnet, Entwurf leer, Zettel pending', () async {
    expect(await shop.count('business_days'), 0);
    final lines = const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]);
    await orders.saveDraft(
      orderId: 't5',
      kind: OrderKind.table,
      number: 5,
      draft: lines,
      staff: shop.anna,
    );
    final r = await round('t5', 'r1', lines);
    expect(r.round, 1);
    expect(r.order.draft.isEmpty, isTrue);
    expect(r.order.lines, hasLength(2));
    final colaLine = lineOf(r.order, 'cola');
    expect(colaLine.orderedQuantity, 2);
    expect(colaLine.snapshot.name, 'Cola 0,33 l');
    expect(colaLine.snapshot.categoryId, 'getraenke');
    expect(colaLine.unitPriceCents, 290);
    expect(colaLine.unitDepositCents, 25);
    expect(colaLine.forKitchen, isTrue);
    expect(colaLine.round, 1);
    expect(colaLine.roundId, 'r1');
    expect(colaLine.staffName, 'Anna');
    final bowl = lineOf(r.order, 'huhn-bowl');
    expect(bowl.unitPriceCents, 1190);
    expect(
      [for (final o in bowl.snapshot.options) o.groupName],
      ['Größe', 'Basis'],
    );
    expect([for (final o in bowl.snapshot.options) o.name], ['XXL', 'Nudeln']);
    expect(r.order.openCents, 1820);

    expect(await shop.count('business_days'), 1);
    final dayId = await shop.dayId();
    final events = await orders.events('t5');
    expect(
      [for (final e in events) e.kind],
      [OrderEventKind.opened, OrderEventKind.round],
    );
    expect([for (final e in events) e.seq], [1, 2]);
    expect(events.every((e) => e.businessDayId == dayId), isTrue);
    expect(events.every((e) => e.staffName == 'Anna'), isTrue);
    expect(events[0].details, {
      'kind': 'table',
      'number': 5,
      'name': 'Tisch 5',
    });
    final d = events[1].details;
    expect(d['round'], 1);
    expect(d['roundId'], 'r1');
    expect(d['lines'], [
      {
        'lineId': colaLine.id,
        'itemId': 'cola',
        'name': 'Cola 0,33 l',
        'quantity': 2,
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
    ]);

    expect(r.slip, isNotNull);
    expect(r.slip!.kind, KitchenSlipKind.round);
    expect(r.slip!.state, KitchenSlipState.pending);
    expect(r.slip!.eventSeq, 2);
    expect(r.slip!.orderId, 't5');

    final second = await round('t5', 'r2', const Cart.empty().add(teigtaschen));
    expect(second.round, 2);
    expect(second.order.rounds, hasLength(2));
    expect(second.order.openCents, 2470);
    expect(
      [for (final e in await orders.events('t5')) e.kind],
      [OrderEventKind.opened, OrderEventKind.round, OrderEventKind.round],
    );
  });

  test(
    'placeRound zweimal mit derselben roundId: eine Runde, ein Zettel',
    () async {
      final lines = const Cart.empty().add(teigtaschen);
      final first = await round('t5', 'r1', lines);
      final again = await round('t5', 'r1', lines);
      expect(again.round, 1);
      expect(again.slip, isNull);
      expect(again.order.lines, hasLength(1));
      expect(first.slip, isNotNull);
      expect(await shop.count('order_lines'), 1);
      expect(await shop.count('kitchen_slips'), 1);
      expect(await shop.count('order_events'), 2);
    },
  );

  test(
    'placeRound mit leerem Bon, Pfand zurück oder Gutschein wirft',
    () async {
      await expectLater(
        round('t5', 'r1', const Cart.empty()),
        throwsA(isA<NothingToOrderException>()),
      );
      await expectLater(
        round(
          't5',
          'r2',
          const Cart.empty().setDepositReturn(depositCents: 25, quantity: 1),
        ),
        throwsArgumentError,
      );
      await expectLater(
        round('t5', 'r3', const Cart.empty().addVoucherSale(valueCents: 1000)),
        throwsArgumentError,
      );
      expect(await shop.count('orders'), 0);
      expect(await shop.count('order_events'), 0);
    },
  );

  test(
    'placeRound nur mit Cola bei Getränke ohne Küche: Runde gespeichert, kein '
    'Zettel; Küche aus: kein Zettel',
    () async {
      final r = await round(
        't2',
        'r1',
        const Cart.empty().add(cola),
        number: 2,
        skip: {'getraenke'},
      );
      expect(r.slip, isNull);
      expect(r.order.lines.single.forKitchen, isFalse);
      expect(r.order.lines.single.orderedQuantity, 1);
      final off = await round(
        't2',
        'r2',
        const Cart.empty().add(teigtaschen),
        number: 2,
        kitchenOn: false,
      );
      expect(off.slip, isNull);
      expect(lineOf(off.order, 'teigtaschen').forKitchen, isFalse);
      // Ein freier Betrag geht nie an die Küche.
      final open = await round(
        't2',
        'r3',
        const Cart.empty().addOpenAmount(
          amountCents: 500,
          rate: TaxRate.normal,
        ),
        number: 2,
      );
      expect(open.slip, isNull);
      expect(open.order.lines, hasLength(3));
      expect(await shop.count('kitchen_slips'), 0);
    },
  );

  test(
    'Preis der Cola nach der Runde geändert: die Zeile behält 2,90 und 0,25',
    () async {
      await tisch5(orders);
      await shop.db.customStatement(
        "UPDATE items SET price_cents = 350, deposit_cents = 30 WHERE id = 'cola'",
      );
      final o = (await orders.find(tisch5Id))!;
      final colaLine = lineOf(o, 'cola');
      expect(colaLine.unitPriceCents, 290);
      expect(colaLine.unitDepositCents, 25);
      expect(colaLine.snapshot.priceCents, 290);
      expect(colaLine.snapshot.depositCents, 25);
      expect(o.openCents, 2470);
    },
  );

  test('cancel 1 von 2 Cola mit soldOut: offen 21,55, Eintrag mit Grund und '
      '3,15, Zettel cancel', () async {
    final before = await tisch5(orders);
    final colaLine = lineOf(before, 'cola');
    final r = await orders.cancel(
      tisch5Id,
      lineId: colaLine.id,
      quantity: 1,
      reason: CancelReason.soldOut,
      staff: shop.anna,
      kitchenOn: true,
    );
    expect(r.order.openCents, 2155);
    expect(lineOf(r.order, 'cola').cancelledQuantity, 1);
    expect(lineOf(r.order, 'cola').openQuantity, 1);
    expect(r.order.state, OrderState.open);
    final last = (await orders.events(tisch5Id)).last;
    expect(last.kind, OrderEventKind.lineCancelled);
    expect(last.seq, 4);
    expect(last.details, {
      'lineId': colaLine.id,
      'name': 'Cola 0,33 l',
      'quantity': 1,
      'reason': 'sold_out',
      'cents': 315,
    });
    expect(r.slip!.kind, KitchenSlipKind.cancel);
    expect(r.slip!.state, KitchenSlipState.pending);
    expect(r.slip!.eventSeq, 4);
  });

  test('cancel über die offene Menge wirft; cancel einer Zeile ohne Küche legt '
      'keinen Zettel an', () async {
    final o = await tisch5(orders);
    final colaLine = lineOf(o, 'cola');
    for (final q in [0, 3]) {
      await expectLater(
        orders.cancel(
          tisch5Id,
          lineId: colaLine.id,
          quantity: q,
          reason: CancelReason.wrongEntry,
          staff: shop.anna,
          kitchenOn: true,
        ),
        throwsA(isA<QuantityNotOpenException>()),
      );
    }
    await orders.cancel(
      tisch5Id,
      lineId: colaLine.id,
      quantity: 2,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
    );
    await expectLater(
      orders.cancel(
        tisch5Id,
        lineId: colaLine.id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: shop.anna,
        kitchenOn: true,
      ),
      throwsA(isA<QuantityNotOpenException>()),
    );
    await expectLater(
      orders.cancel(
        tisch5Id,
        lineId: 'gibt-es-nicht',
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: shop.anna,
        kitchenOn: true,
      ),
      throwsA(isA<QuantityNotOpenException>()),
    );

    final t2 = await round(
      't2',
      'r1',
      const Cart.empty().add(cola),
      number: 2,
      skip: {'getraenke'},
    );
    final slipsBefore = await shop.count('kitchen_slips');
    final r = await orders.cancel(
      't2',
      lineId: t2.order.lines.single.id,
      quantity: 1,
      reason: CancelReason.guestDeclined,
      staff: shop.anna,
      kitchenOn: true,
    );
    expect(r.slip, isNull);
    expect(await shop.count('kitchen_slips'), slipsBefore);
    // Nichts mehr offen und kein Entwurf: die Bestellung ist zu Ende.
    expect(r.order.state, OrderState.closed);
    expect((await orders.events('t2')).last.kind, OrderEventKind.closed);
  });

  test('cancel bei offenem Entwurf lässt die Bestellung offen', () async {
    final t2 = await round('t2', 'r1', const Cart.empty().add(cola), number: 2);
    await orders.saveDraft(
      orderId: 't2',
      kind: OrderKind.table,
      number: 2,
      draft: const Cart.empty().add(teigtaschen),
      staff: shop.anna,
    );
    final r = await orders.cancel(
      't2',
      lineId: t2.order.lines.single.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: false,
    );
    expect(r.slip, isNull);
    expect(r.order.state, OrderState.open);
    expect(r.order.draft.lines.single.item.id, 'teigtaschen');
  });

  /// Die Bestellung [id] ist zu Ende: genau ein Eintrag `closed` mit dem
  /// Kassentag, und das Protokoll ergibt denselben Stand wie die Datenbank.
  Future<void> expectClosedOnce(String id) async {
    final o = (await orders.find(id))!;
    expect(o.state, OrderState.closed);
    expect(o.closedAt, shop.clock.now());
    expect(o.draft.isEmpty, isTrue);
    final events = await orders.events(id);
    final closed = [
      for (final e in events)
        if (e.kind == OrderEventKind.closed) e,
    ];
    expect(closed, hasLength(1));
    expect(closed.single.businessDayId, await shop.dayId());
    expect(events.last.kind, OrderEventKind.closed);
    final replayed = replayOrder(events);
    expect(replayed.state, o.state);
    expect(
      {
        for (final l in replayed.lines)
          l.lineId: (l.ordered, l.cancelled, l.paid),
      },
      {
        for (final l in o.lines)
          l.id: (l.orderedQuantity, l.cancelledQuantity, l.paidQuantity),
      },
    );
    expect(await orders.openCount(), 0);
  }

  test('Storno der letzten offenen Stück bei Zeilen unter "Neu", dann "Neu" '
      'geleert: die Bestellung ist zu Ende, genau ein closed', () async {
    final t2 = await round('t2', 'r1', const Cart.empty().add(cola), number: 2);
    Future<void> draft(Cart c) => orders.saveDraft(
      orderId: 't2',
      kind: OrderKind.table,
      number: 2,
      draft: c,
      staff: shop.anna,
    );
    await draft(const Cart.empty().add(teigtaschen));
    await orders.cancel(
      't2',
      lineId: t2.order.lines.single.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: false,
    );
    expect((await orders.find('t2'))!.state, OrderState.open);

    await draft(const Cart.empty());
    await expectClosedOnce('t2');
    // Noch einmal leer speichern (zweiter Schreibvorgang): nichts Neues.
    await draft(const Cart.empty());
    await expectClosedOnce('t2');
    // Der Tisch ist frei.
    final next = await round(
      't2-neu',
      'r2',
      const Cart.empty().add(cola),
      number: 2,
    );
    expect(next.order.state, OrderState.open);
  });

  test('leerer Entwurf an einer Bestellung mit offenen Stück: bleibt offen, '
      'kein closed', () async {
    await tisch5(orders);
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty(),
      staff: shop.anna,
    );
    final o = (await orders.find(tisch5Id))!;
    expect(o.state, OrderState.open);
    expect([
      for (final e in await orders.events(tisch5Id)) e.kind,
    ], isNot(contains(OrderEventKind.closed)));
  });

  test('Entwurf liest sich leer (Artikel gelöscht), dann letztes Stück '
      'storniert: die Bestellung ist zu Ende', () async {
    final t2 = await round('t2', 'r1', const Cart.empty().add(cola), number: 2);
    await orders.saveDraft(
      orderId: 't2',
      kind: OrderKind.table,
      number: 2,
      draft: const Cart.empty().add(teigtaschen),
      staff: shop.anna,
    );
    await shop.db.customStatement("DELETE FROM items WHERE id = 'teigtaschen'");
    expect((await orders.find('t2'))!.draft.isEmpty, isTrue);

    final r = await orders.cancel(
      't2',
      lineId: t2.order.lines.single.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: false,
    );
    expect(r.order.state, OrderState.closed);
    await expectClosedOnce('t2');
  });

  test('cancelAllOpen mit notPaid: jede Zeile ein Eintrag, Bestellung zu Ende, '
      'Tisch frei', () async {
    await tisch5(orders);
    final r = await orders.cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: shop.anna,
      kitchenOn: true,
    );
    expect(r.order.state, OrderState.closed);
    expect(r.order.closedAt, shop.clock.now());
    expect(r.order.openCents, 0);
    expect(r.order.hasOpen, isFalse);
    final events = await orders.events(tisch5Id);
    expect(
      [for (final e in events.skip(3)) e.kind],
      [
        OrderEventKind.lineCancelled,
        OrderEventKind.lineCancelled,
        OrderEventKind.lineCancelled,
        OrderEventKind.closed,
      ],
    );
    expect(events.last.details, isEmpty);
    expect(
      [for (final e in events.skip(3).take(3)) e.details['reason']],
      ['not_paid', 'not_paid', 'not_paid'],
    );
    expect(
      [for (final e in events.skip(3).take(3)) e.details['quantity']],
      [2, 1, 1],
    );
    expect(r.slip!.kind, KitchenSlipKind.cancel);
    expect(r.slip!.eventSeq, 4);
    expect(
      await rows("SELECT * FROM kitchen_slips WHERE kind = 'cancel'"),
      hasLength(1),
    );
    expect(await orders.openCount(), 0);
    expect(await orders.watchOpen().first, isEmpty);
    // Der Tisch ist frei.
    await orders.saveDraft(
      orderId: 'neu',
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty().add(cola),
      staff: shop.anna,
    );
    expect(await orders.openCount(), 1);
  });

  test('moveToTable: Tisch 5 wird Tisch 8, Eintrag moved, Zettel move; auf '
      'einen besetzten Tisch wirft', () async {
    await tisch5(orders);
    final r = await orders.moveToTable(
      tisch5Id,
      8,
      staff: shop.anna,
      kitchenOn: true,
    );
    expect(r.order.kind, OrderKind.table);
    expect(r.order.number, 8);
    expect(r.order.nameDe, 'Tisch 8');
    final last = (await orders.events(tisch5Id)).last;
    expect(last.kind, OrderEventKind.moved);
    expect(last.details, {
      'fromKind': 'table',
      'fromNumber': 5,
      'toKind': 'table',
      'toNumber': 8,
      'fromName': 'Tisch 5',
      'toName': 'Tisch 8',
    });
    expect(r.slip!.kind, KitchenSlipKind.move);
    expect(r.slip!.eventSeq, last.seq);

    await round('t3', 'r1', const Cart.empty().add(cola), number: 3);
    await expectLater(
      orders.moveToTable(tisch5Id, 3, staff: shop.anna, kitchenOn: true),
      throwsA(isA<TableTakenException>().having((e) => e.number, 'n', 3)),
    );
    expect((await orders.find(tisch5Id))!.number, 8);

    // Von der Theke an einen Tisch; Küche aus: kein Zettel.
    await round(
      'theke',
      'r1',
      const Cart.empty().add(teigtaschen),
      kind: OrderKind.counter,
      number: 1,
    );
    final fromCounter = await orders.moveToTable(
      'theke',
      5,
      staff: shop.anna,
      kitchenOn: false,
    );
    expect(fromCounter.slip, isNull);
    expect(fromCounter.order.kind, OrderKind.table);
    expect(fromCounter.order.number, 5);
    expect((await orders.events('theke')).last.details, {
      'fromKind': 'counter',
      'fromNumber': 1,
      'toKind': 'table',
      'toNumber': 5,
      'fromName': 'Theke 1',
      'toName': 'Tisch 5',
    });

    // Nichts für die Küche bestellt: kein Zettel, auch mit Küche an.
    await round(
      't4',
      'r1',
      const Cart.empty().add(cola),
      number: 4,
      skip: {'getraenke'},
    );
    final noKitchen = await orders.moveToTable(
      't4',
      9,
      staff: shop.anna,
      kitchenOn: true,
    );
    expect(noKitchen.slip, isNull);
  });

  test(
    'recordInterim setzt interimCurrent, die nächste Runde nimmt es weg',
    () async {
      await tisch5(orders);
      final o = await orders.recordInterim(tisch5Id, staff: shop.anna);
      expect(o.interimCurrent, isTrue);
      final last = (await orders.events(tisch5Id)).last;
      expect(last.kind, OrderEventKind.interimPrinted);
      expect(last.details, {'totalCents': 2470});
      final next = await round(tisch5Id, 'r3', const Cart.empty().add(cola));
      expect(next.order.interimCurrent, isFalse);

      await orders.recordInterim(tisch5Id, staff: shop.anna);
      final cancelled = await orders.cancel(
        tisch5Id,
        lineId: lineOf(next.order, 'teigtaschen').id,
        quantity: 1,
        reason: CancelReason.complaint,
        staff: shop.anna,
        kitchenOn: true,
      );
      expect(cancelled.order.interimCurrent, isFalse);
    },
  );

  test('gesperrt: placeRound, cancel, moveToTable und recordInterim werfen '
      'OrderLockedException', () async {
    final o = await tisch5(orders);
    await shop.db.customStatement(
      "UPDATE orders SET locked_by_payment_id = 'karte-1' WHERE id = '$tisch5Id'",
    );
    final calls = <Future<Object?> Function()>[
      () => round(tisch5Id, 'r3', const Cart.empty().add(cola)),
      () => orders.cancel(
        tisch5Id,
        lineId: o.lines.first.id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: shop.anna,
        kitchenOn: true,
      ),
      () => orders.cancelAllOpen(
        tisch5Id,
        reason: CancelReason.notPaid,
        staff: shop.anna,
        kitchenOn: true,
      ),
      () => orders.moveToTable(tisch5Id, 8, staff: shop.anna, kitchenOn: true),
      () => orders.recordInterim(tisch5Id, staff: shop.anna),
    ];
    for (final call in calls) {
      await expectLater(call(), throwsA(isA<OrderLockedException>()));
    }
    expect(await shop.count('order_events'), 3);
    expect((await orders.find(tisch5Id))!.isLocked, isTrue);

    // Beendet: jede Änderung wirft OrderClosedException.
    await shop.db.customStatement(
      "UPDATE orders SET locked_by_payment_id = NULL WHERE id = '$tisch5Id'",
    );
    await orders.cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: shop.anna,
      kitchenOn: true,
    );
    for (final call in calls) {
      await expectLater(call(), throwsA(isA<OrderClosedException>()));
    }
  });

  test(
    'Theke: 1, 2, 3 am selben Kassentag; nach dem Abschluss wieder 1; offene '
    'Theke 1 von gestern: die nächste ist 2',
    () async {
      for (final expected in [1, 2, 3]) {
        final n = await orders.nextCounterNumber();
        expect(n, expected);
        await round(
          'theke-$n',
          'r1',
          const Cart.empty().add(teigtaschen),
          kind: OrderKind.counter,
          number: n,
        );
        await orders.cancelAllOpen(
          'theke-$n',
          reason: CancelReason.notPaid,
          staff: shop.anna,
          kitchenOn: false,
        );
        shop.clock.value = shop.clock.value.add(const Duration(minutes: 1));
      }
      expect(await orders.nextCounterNumber(), 4);

      await shop.days.close(
        countedCents: 0,
        leftInDrawerCents: 0,
        staff: shop.chef,
      );
      shop.clock.value = shop.clock.value.add(const Duration(hours: 20));
      expect(await orders.nextCounterNumber(), 1);
      await round(
        'gestern',
        'r1',
        const Cart.empty().add(teigtaschen),
        kind: OrderKind.counter,
        number: 1,
      );
      shop.clock.value = shop.clock.value.add(const Duration(hours: 1));
      await shop.days.close(
        countedCents: 0,
        leftInDrawerCents: 0,
        staff: shop.chef,
      );
      shop.clock.value = shop.clock.value.add(const Duration(hours: 20));
      expect(await orders.nextCounterNumber(), 2);
      await round(
        'heute',
        'r1',
        const Cart.empty().add(teigtaschen),
        kind: OrderKind.counter,
        number: 2,
      );
      expect(await orders.nextCounterNumber(), 3);
    },
  );

  test('Theke 1 mit Runde wechselt an Tisch 3: die nächste Bestellung an der '
      'Theke ist 2, nicht 1', () async {
    expect(await orders.nextCounterNumber(), 1);
    await round(
      'theke-1',
      'r1',
      const Cart.empty().add(teigtaschen),
      kind: OrderKind.counter,
      number: 1,
    );
    await orders.moveToTable('theke-1', 3, staff: shop.anna, kitchenOn: false);
    expect(await orders.nextCounterNumber(), 2);
    // Auch nachdem die Bestellung zu Ende ist.
    await orders.cancelAllOpen(
      'theke-1',
      reason: CancelReason.notPaid,
      staff: shop.anna,
      kitchenOn: false,
    );
    expect(await orders.nextCounterNumber(), 2);
    // Am nächsten Kassentag zählt das alte Protokoll nicht mehr.
    shop.clock.value = shop.clock.value.add(const Duration(hours: 1));
    await shop.days.close(
      countedCents: 0,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );
    shop.clock.value = shop.clock.value.add(const Duration(hours: 20));
    expect(await orders.nextCounterNumber(), 1);
  });

  test('Theke 1 nur mit Entwurf wechselt an Tisch 3: die nächste ist wieder '
      '1', () async {
    await orders.saveDraft(
      orderId: 'theke-1',
      kind: OrderKind.counter,
      number: 1,
      draft: const Cart.empty().add(cola),
      staff: shop.anna,
    );
    expect(await orders.nextCounterNumber(), 2);
    await orders.moveToTable('theke-1', 3, staff: shop.anna, kitchenOn: false);
    expect(await orders.nextCounterNumber(), 1);
  });

  test('watchOpen: Tische vor Theke, mit Summe, hasDraft, kitchenMissing, '
      'interimCurrent', () async {
    await orders.saveDraft(
      orderId: 'theke',
      kind: OrderKind.counter,
      number: 1,
      draft: const Cart.empty().add(cola),
      staff: shop.chef,
    );
    final t5 = await tisch5(orders);
    await orders.recordInterim(tisch5Id, staff: shop.anna);
    await round(
      't2',
      'r1',
      const Cart.empty().add(cola),
      number: 2,
      skip: {'getraenke'},
    );
    var list = await orders.watchOpen().first;
    expect(
      [for (final s in list) (s.kind, s.number)],
      [(OrderKind.table, 2), (OrderKind.table, 5), (OrderKind.counter, 1)],
    );
    final (t2s, t5s, theke) = (list[0], list[1], list[2]);
    expect(t2s.openCents, 315);
    expect(t2s.kitchenMissing, isFalse);
    expect(t2s.hasDraft, isFalse);
    expect(t2s.interimCurrent, isFalse);
    expect(t5s.id, tisch5Id);
    expect(t5s.openCents, 2470);
    expect(t5s.kitchenMissing, isTrue);
    expect(t5s.interimCurrent, isTrue);
    expect(t5s.hasDraft, isFalse);
    expect(t5s.locked, isFalse);
    expect(t5s.openedByName, 'Kellner');
    expect(t5s.openedAt, t5.openedAt);
    expect(theke.openCents, 0);
    expect(theke.hasDraft, isTrue);
    expect(theke.openedByName, 'Chef');
    expect(await orders.highestOpenTable(), 5);

    for (final s in await slips.watchMissing(tisch5Id).first) {
      await slips.setState(s.id, KitchenSlipState.printed);
    }
    await shop.db.customStatement(
      "UPDATE orders SET locked_by_payment_id = 'karte' WHERE id = '$tisch5Id'",
    );
    list = await orders.watchOpen().first;
    expect(list[1].kitchenMissing, isFalse);
    expect(list[1].locked, isTrue);

    // Der Strom meldet eine neue Runde.
    final next = orders.watchOpen().skip(1).first;
    await round('t1', 'r1', const Cart.empty().add(teigtaschen), number: 1);
    expect([for (final s in await next) s.number].first, 1);
  });

  test('watch und find liefern die Bestellung, null ohne', () async {
    expect(await orders.find('nichts'), isNull);
    final first = orders.watch(tisch5Id).first;
    expect(await first, isNull);
    await tisch5(orders);
    final o = await orders.watch(tisch5Id).first;
    expect(o!.openCents, 2470);
    expect(o.rounds, hasLength(2));
  });

  test('jeder Eintrag steht einmal in der Liste "noch zu senden" '
      '(order_event, orderId/seq)', () async {
    final o = await tisch5(orders);
    await orders.recordInterim(tisch5Id, staff: shop.anna);
    await orders.cancel(
      tisch5Id,
      lineId: o.lines.first.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
    );
    await orders.moveToTable(tisch5Id, 7, staff: shop.anna, kitchenOn: true);
    await orders.cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: shop.anna,
      kitchenOn: true,
    );
    final events = await orders.events(tisch5Id);
    final outbox = await rows(
      "SELECT ref, rev FROM outbox WHERE kind = 'order_event' ORDER BY id",
    );
    expect(
      [for (final r in outbox) r['ref']],
      [for (final e in events) '$tisch5Id/${e.seq}'],
    );
    expect(outbox.every((r) => r['rev'] == 0), isTrue);
    expect(
      [for (final e in events) e.seq],
      [for (var i = 1; i <= events.length; i++) i],
    );
  });

  test('zufällige Folgen aus Runde, Storno, Tischwechsel: replayOrder(events) '
      'ergibt den Stand der Datenbank', () async {
    final random = Random(20261129);
    final menu = <Cart Function(Cart)>[
      (c) => c.add(cola),
      (c) => c.add(teigtaschen),
      (c) => c.add(leitungswasser),
      (c) => c.add(huhnBowl, options: [xxl, nudeln]),
      (c) => c.add(huhnBowl, options: [normal, reis, teriyaki]),
    ];
    final reasons = CancelReason.values;
    for (var run = 0; run < 200; run++) {
      final id = 'zufall-$run';
      var kind = random.nextBool() ? OrderKind.table : OrderKind.counter;
      var number = 1 + random.nextInt(20);
      var rounds = 0;
      final steps = 1 + random.nextInt(8);
      for (var s = 0; s < steps; s++) {
        final current = await orders.find(id);
        if (current != null && current.state == OrderState.closed) break;
        final action = s == 0 ? 0 : random.nextInt(5);
        final kitchenOn = random.nextBool();
        if (action <= 1) {
          var lines = const Cart.empty();
          for (var k = 0; k < 1 + random.nextInt(3); k++) {
            lines = menu[random.nextInt(menu.length)](lines);
          }
          await orders.placeRound(
            orderId: id,
            kind: kind,
            number: number,
            roundId: '$id-r${rounds++}',
            lines: lines,
            staff: shop.anna,
            kitchenOn: kitchenOn,
            kitchenSkipCategories: random.nextBool() ? {'getraenke'} : {},
          );
        } else if (action == 2) {
          final open = current!.openLines;
          if (open.isEmpty) continue;
          final line = open[random.nextInt(open.length)];
          await orders.cancel(
            id,
            lineId: line.id,
            quantity: 1 + random.nextInt(line.openQuantity),
            reason: reasons[random.nextInt(reasons.length)],
            staff: shop.anna,
            kitchenOn: kitchenOn,
          );
        } else if (action == 3) {
          var to = 1 + random.nextInt(20);
          if (kind == OrderKind.table && to == number) to = to % 20 + 1;
          await orders.moveToTable(
            id,
            to,
            staff: shop.anna,
            kitchenOn: kitchenOn,
          );
          kind = OrderKind.table;
          number = to;
        } else {
          await orders.recordInterim(id, staff: shop.anna);
        }
      }
      // Am Ende alles Offene weg, damit die Tische für die nächste Folge frei
      // sind.
      final last = (await orders.find(id))!;
      if (last.state == OrderState.open) {
        await orders.cancelAllOpen(
          id,
          reason: CancelReason.notPaid,
          staff: shop.anna,
          kitchenOn: random.nextBool(),
        );
      }
      final db = (await orders.find(id))!;
      final replayed = replayOrder(await orders.events(id));
      expect(replayed.kind, db.kind, reason: id);
      expect(replayed.number, db.number, reason: id);
      expect(replayed.state, db.state, reason: id);
      expect(replayed.state, OrderState.closed, reason: id);
      expect(
        {
          for (final l in replayed.lines)
            l.lineId: (l.ordered, l.cancelled, l.paid),
        },
        {
          for (final l in db.lines)
            l.id: (l.orderedQuantity, l.cancelledQuantity, l.paidQuantity),
        },
        reason: id,
      );
    }
    expect(await orders.openCount(), 0);
  });

  test('cancelledOn und openTotals rechnen Stück und Summe', () async {
    expect(await orders.openTotals(), (count: 0, cents: 0));
    expect(await orders.highestOpenTable(), 0);
    final t5 = await tisch5(orders);
    await round('t2', 'r1', const Cart.empty().add(teigtaschen), number: 2);
    expect(await orders.openTotals(), (count: 2, cents: 3120));
    expect(await orders.openCount(), 2);
    await orders.cancel(
      tisch5Id,
      lineId: lineOf(t5, 'cola').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
    );
    await orders.cancel(
      tisch5Id,
      lineId: lineOf(t5, 'huhn-bowl').id,
      quantity: 1,
      reason: CancelReason.complaint,
      staff: shop.anna,
      kitchenOn: true,
    );
    final dayId = await shop.dayId();
    expect(await orders.cancelledOn(dayId), (units: 2, cents: 1505));
    expect(await orders.openTotals(), (count: 2, cents: 1615));
    final opened = (await shop.days.openDay())!.openedAt;
    expect(
      await orders.cancelledBetween(
        opened,
        opened.add(const Duration(days: 1)),
      ),
      (units: 2, cents: 1505),
    );
    expect(
      await orders.cancelledBetween(
        opened.subtract(const Duration(days: 1)),
        opened,
      ),
      (units: 0, cents: 0),
    );

    // Ein Storno nach dem Abschluss zählt zum neuen Tag.
    await shop.days.close(
      countedCents: 0,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );
    shop.clock.value = shop.clock.value.add(const Duration(days: 1));
    await orders.cancel(
      tisch5Id,
      lineId: lineOf(t5, 'cola').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
    );
    final newDay = await shop.dayId();
    expect(newDay, isNot(dayId));
    expect(await orders.cancelledOn(newDay), (units: 1, cents: 315));
    expect(await orders.cancelledOn(dayId), (units: 2, cents: 1505));
    expect(
      await orders.cancelledBetween(
        opened,
        opened.add(const Duration(days: 3)),
      ),
      (units: 3, cents: 1820),
    );
  });

  test('forBons: alle offenen und die mit Eintrag am offenen Tag, neueste '
      'zuerst', () async {
    await round('alt', 'r1', const Cart.empty().add(cola), number: 1);
    await orders.cancelAllOpen(
      'alt',
      reason: CancelReason.notPaid,
      staff: shop.anna,
      kitchenOn: false,
    );
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 5));
    await round('offen-gestern', 'r1', const Cart.empty().add(cola), number: 2);
    await shop.days.close(
      countedCents: 0,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );
    shop.clock.value = shop.clock.value.add(const Duration(days: 1));
    await round('heute-zu', 'r1', const Cart.empty().add(cola), number: 3);
    await orders.cancelAllOpen(
      'heute-zu',
      reason: CancelReason.notPaid,
      staff: shop.anna,
      kitchenOn: false,
    );
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 5));
    await round('heute-offen', 'r1', const Cart.empty().add(cola), number: 4);
    // Nur ein Entwurf: offen, ohne Eintrag.
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 5));
    await orders.saveDraft(
      orderId: 'entwurf',
      kind: OrderKind.counter,
      number: 1,
      draft: const Cart.empty().add(cola),
      staff: shop.anna,
    );
    expect(
      [for (final o in await orders.forBons()) o.id],
      ['entwurf', 'heute-offen', 'heute-zu', 'offen-gestern'],
    );
  });

  test('cancelAllOpen schreibt all: true in jeden Eintrag, cancel nicht; der '
      'Stand bleibt gleich replayOrder(events)', () async {
    final o = await tisch5(orders);
    await orders.cancel(
      tisch5Id,
      lineId: lineOfItem(o, teigtaschen.id).id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
    );
    final after = await orders.cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: shop.anna,
      kitchenOn: true,
    );
    final events = await orders.events(tisch5Id);
    final cancels = [
      for (final e in events)
        if (e.kind == OrderEventKind.lineCancelled) e,
    ];
    expect(cancels, hasLength(3));
    expect(cancels.first.details.containsKey('all'), isFalse);
    expect([for (final e in cancels.skip(1)) e.details['all']], [true, true]);
    final replayed = replayOrder(events);
    expect(replayed.state, after.order.state);
    expect(
      {for (final l in replayed.lines) l.lineId: l.cancelled},
      {for (final l in after.order.lines) l.id: l.cancelledQuantity},
    );
  });
}
