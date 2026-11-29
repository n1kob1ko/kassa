// Gänge in der Datenbank (Stufe 3a, Task 3): bestellen, abrufen, warten,
// zu Ende gehen.

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/receipt_repository.dart';
import 'package:kassa/data/staff_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/station.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';
import '../support/stations.dart';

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

  const both = {kitchenStation, 'bar'};
  final kitchenAndBar = StationRouting(
    printing: both,
    categoryStations: {cola.categoryId: 'bar'},
  );

  Future<({Order order, int course, KitchenSlip? slip})> call(
    String orderId, {
    Set<String> printing = const {kitchenStation},
  }) => orders.callCourse(orderId, staff: shop.anna, printing: printing);

  Future<({Order order, int round, KitchenSlip? slip})> place(
    String orderId,
    String roundId,
    Cart lines, {
    StationRouting? routing,
    int number = 5,
  }) => orders.placeRound(
    orderId: orderId,
    kind: OrderKind.table,
    number: number,
    roundId: roundId,
    lines: lines,
    staff: shop.anna,
    kitchenOn: true,
    kitchenSkipCategories: const {},
    routing: routing,
  );

  Future<Order> cancel(Order o, String itemId, int quantity) async =>
      (await orders.cancel(
        o.id,
        lineId: lineOfItem(o, itemId).id,
        quantity: quantity,
        reason: CancelReason.wrongEntry,
        staff: shop.anna,
        kitchenOn: false,
      )).order;

  Future<void> pay(Order o, [Map<String, int>? units]) =>
      shop.receipts.finalizeCashSale(
        saleId: 'bon-${o.id}-${units?.keys.join('-') ?? 'alles'}',
        cart: billOf(o, units),
        givenCents: 10000,
        staff: shop.anna,
      );

  /// Das Protokoll, noch einmal abgespielt, ergibt den Stand der Datenbank.
  Future<void> expectReplayMatches(String orderId) async {
    final order = (await orders.find(orderId))!;
    final replayed = replayOrder(await orders.events(orderId));
    expect(replayed.courseCalled, order.courseCalled);
    expect(replayed.state, order.state);
    expect(replayed.hasWaiting, order.hasWaiting);
    expect(
      {
        for (final l in replayed.lines)
          l.lineId: (l.station, l.course, l.ordered, l.cancelled, l.paid),
      },
      {
        for (final l in order.lines)
          l.id: (
            l.station,
            l.course,
            l.orderedQuantity,
            l.cancelledQuantity,
            l.paidQuantity,
          ),
      },
    );
  }

  test('Tisch 5 mit Gängen: Bowl hat Gang 2, Bestellung abgerufen 1, Eintrag '
      'round nennt course 2 nur bei der Bowl', () async {
    final o = await placeWithCourses(orders);
    expect(lineOfItem(o, 'cola').course, 1);
    expect(lineOfItem(o, 'huhn-bowl').course, 2);
    expect(o.courseCalled, 1);
    expect(o.hasWaiting, isTrue);
    expect(o.waitingCourses, [2]);
    final d = (await orders.events(tisch5GaengeId))[1].details;
    final lines = d['lines'] as List;
    expect((lines[0] as Map).containsKey('course'), isFalse);
    expect((lines[1] as Map)['course'], 2);
    expect(d.containsKey('courseCalled'), isFalse);
    await expectReplayMatches(tisch5GaengeId);
  });

  test('callCourse: Eintrag course_called {course 2, lines [Bowl 1]}, '
      'abgerufen 2, Zettel course für kitchen, keiner für bar', () async {
    var o = await placeWithCourses(orders, routing: kitchenAndBar);
    final bowl = lineOfItem(o, 'huhn-bowl');
    final r = await call(tisch5GaengeId, printing: both);
    expect(r.course, 2);
    expect(r.order.courseCalled, 2);
    expect(r.order.hasWaiting, isFalse);
    expect(r.order.state, OrderState.open);
    final e = (await orders.events(tisch5GaengeId)).last;
    expect(e.kind, OrderEventKind.courseCalled);
    expect(e.details, {
      'course': 2,
      'lines': [
        {'lineId': bowl.id, 'quantity': 1},
      ],
    });
    expect(e.staffName, 'Anna');
    expect(r.slip!.kind, KitchenSlipKind.course);
    expect(r.slip!.station, kitchenStation);
    expect(r.slip!.eventSeq, e.seq);
    final all = await slips.forEvent(tisch5GaengeId, e.seq);
    expect([for (final s in all) s.station], [kitchenStation]);
    o = (await orders.find(tisch5GaengeId))!;
    await expectReplayMatches(tisch5GaengeId);
  });

  test(
    'callCourse mit Zeilen für zwei Stationen: je Station ein Zettel',
    () async {
      await place(
        't5',
        'r1',
        const Cart.empty()
            .add(teigtaschen)
            .nextCourse(1)
            .add(cola)
            .add(huhnBowl, options: [xxl, nudeln]),
        routing: kitchenAndBar,
      );
      final r = await call('t5', printing: both);
      final all = await slips.forEvent('t5', r.slip!.eventSeq);
      expect([for (final s in all) s.station], [kitchenStation, 'bar']);

      // Druckt die Bar nicht, entsteht kein Zettel für sie; der Abruf steht.
      await place(
        't6',
        'r1',
        const Cart.empty().add(teigtaschen).nextCourse(1).add(cola),
        routing: kitchenAndBar,
        number: 6,
      );
      final quiet = await call('t6', printing: const {kitchenStation});
      expect(quiet.slip, isNull);
      expect(quiet.order.courseCalled, 2);
    },
  );

  test('callCourse, wenn nichts wartet: wirft, kein Eintrag', () async {
    await tisch5(orders);
    final before = await shop.count('order_events');
    await expectLater(call(tisch5Id), throwsStateError);
    expect(await shop.count('order_events'), before);
    expect((await orders.find(tisch5Id))!.courseCalled, 1);
  });

  test('callCourse nach Storno eines von zwei Stück: quantity 1; ganz '
      'stornierte Zeile fehlt im Eintrag', () async {
    var o = await place(
      't5',
      'r1',
      const Cart.empty()
          .add(cola)
          .nextCourse(1)
          .add(teigtaschen)
          .add(teigtaschen)
          .add(huhnBowl, options: [xxl, nudeln]),
    ).then((r) => r.order);
    o = await cancel(o, 'teigtaschen', 1);
    o = await cancel(o, 'huhn-bowl', 1);
    expect(o.waitingCourses, [2]);
    final teig = lineOfItem(o, 'teigtaschen');
    await call('t5');
    final e = (await orders.events('t5')).last;
    expect(e.details['lines'], [
      {'lineId': teig.id, 'quantity': 1},
    ]);
    await expectReplayMatches('t5');
  });

  test('Gänge 2 und 3 warten: zwei Abrufe der Reihe nach, 2 dann 3', () async {
    final o = await place(
      't5',
      'r1',
      const Cart.empty()
          .add(cola)
          .nextCourse(1)
          .add(teigtaschen)
          .nextCourse(1)
          .add(huhnBowl, options: [xxl, nudeln]),
    ).then((r) => r.order);
    expect(o.waitingCourses, [2, 3]);
    expect((await call('t5')).course, 2);
    expect((await orders.find('t5'))!.waitingCourses, [3]);
    expect((await call('t5')).course, 3);
    expect((await orders.find('t5'))!.courseCalled, 3);
    await expectLater(call('t5'), throwsStateError);
    await expectReplayMatches('t5');
  });

  test('alles bezahlt, Gang 2 wartet: Bestellung bleibt offen, openCents 0, '
      'waitingCourse 2; nach callCourse zu Ende', () async {
    final o = await placeWithCourses(orders);
    await pay(o);
    var now = (await orders.find(tisch5GaengeId))!;
    expect(now.state, OrderState.open);
    expect(now.openCents, 0);
    expect(now.hasOpen, isFalse);
    final summary = (await orders.watchOpen().first).single;
    expect(summary.openCents, 0);
    expect(summary.waitingCourse, 2);
    await expectReplayMatches(tisch5GaengeId);

    final r = await call(tisch5GaengeId);
    expect(r.order.state, OrderState.closed);
    expect(await orders.watchOpen().first, isEmpty);
    expect(
      (await orders.events(tisch5GaengeId))
          .map((e) => e.kind)
          .toList()
          .sublist((await orders.events(tisch5GaengeId)).length - 2),
      [OrderEventKind.courseCalled, OrderEventKind.closed],
    );
    now = (await orders.find(tisch5GaengeId))!;
    expect(now.closedAt, isNotNull);
    await expectReplayMatches(tisch5GaengeId);
  });

  test('alles bezahlt, die wartende Zeile wird ganz storniert: Bestellung '
      'geht zu Ende', () async {
    final o = await placeWithCourses(orders);
    await pay(o, {'cola': 1});
    var now = (await orders.find(tisch5GaengeId))!;
    expect(now.state, OrderState.open);
    now = await cancel(now, 'huhn-bowl', 1);
    expect(now.state, OrderState.closed);
    await expectReplayMatches(tisch5GaengeId);
  });

  test('alles Offene stornieren schließt nicht, solange bezahlt Wartendes '
      'bleibt', () async {
    // Cola (sofort) offen, Bowl im 2. Gang bezahlt und wartend.
    final o = await placeWithCourses(orders);
    await pay(o, {'huhn-bowl': 1});
    final r = await orders.cancelAllOpen(
      tisch5GaengeId,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: false,
    );
    expect(r.order.state, OrderState.open);
    expect(r.order.hasWaiting, isTrue);
    expect((await call(tisch5GaengeId)).order.state, OrderState.closed);
  });

  test('Nachbonieren ohne Trennlinie bei abgerufen 2: Zeile hat Gang 2 und '
      'wartet nicht', () async {
    await placeWithCourses(orders);
    await call(tisch5GaengeId);
    final r = await place(
      tisch5GaengeId,
      'nachbestellt',
      const Cart.empty().add(teigtaschen),
    );
    expect(lineOfItem(r.order, 'teigtaschen').course, 2);
    expect(r.order.hasWaiting, isFalse);
    final d = (await orders.events(tisch5GaengeId)).last.details;
    expect(d['courseCalled'], 2);
    expect(((d['lines'] as List).single as Map)['course'], 2);
    await expectReplayMatches(tisch5GaengeId);
  });

  test('Zeile in "Neu" für Gang 2, dann Abruf 2, dann Bestellen: Gang 2, '
      'wartet nicht', () async {
    await placeWithCourses(orders);
    final draft = const Cart.empty().nextCourse(1).add(teigtaschen);
    expect(draft.lines.single.course, 2);
    await orders.saveDraft(
      orderId: tisch5GaengeId,
      kind: OrderKind.table,
      number: 5,
      draft: draft,
      staff: shop.anna,
    );
    final called = await call(tisch5GaengeId);
    // Der Entwurf hält die Bestellung offen.
    expect(called.order.state, OrderState.open);
    final r = await place(tisch5GaengeId, 'r2', draft);
    expect(lineOfItem(r.order, 'teigtaschen').course, 2);
    expect(r.order.hasWaiting, isFalse);
    await expectReplayMatches(tisch5GaengeId);
  });

  test('callCourse bei gesperrter Bestellung wirft', () async {
    final o = await placeWithCourses(orders);
    await orders.lockForPayment(
      cart: billOf(o, {'cola': 1}),
      paymentId: 'karte-1',
    );
    final before = await shop.count('order_events');
    await expectLater(
      call(tisch5GaengeId),
      throwsA(isA<OrderLockedException>()),
    );
    expect(await shop.count('order_events'), before);
    expect((await orders.find(tisch5GaengeId))!.courseCalled, 1);
  });

  test('Storno einer wartenden Zeile: Zettel an ihre Station', () async {
    final o = await place(
      't5',
      'r1',
      const Cart.empty().add(teigtaschen).nextCourse(1).add(cola),
      routing: kitchenAndBar,
    ).then((r) => r.order);
    expect(lineOfItem(o, 'cola').course, 2);
    final c = await orders.cancel(
      't5',
      lineId: lineOfItem(o, 'cola').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
      printing: both,
    );
    expect(c.slip!.station, 'bar');
    expect(c.order.hasWaiting, isFalse);
  });

  test(
    'alles bezahlt, Gang 2 wartet: Datenbank neu geöffnet, Bestellung '
    'weiter offen; DayRepository.close zählt sie als offen mit 0 Cent',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final dir = Directory.systemTemp.createTempSync('kassa_gang_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/kassa.sqlite');
      final clock = FixedClock(DateTime(2026, 11, 17, 18, 42));

      var db = KassaDatabase(NativeDatabase(file));
      await CatalogRepository(db).importCatalog(catalog);
      final chef = await StaffRepository(db)
          .create(name: 'Chef', pin: '2222', role: StaffRole.chef);
      var days = DayRepository(db, clock);
      var repo = OrderRepository(db, clock, days);
      final placed = await repo.placeRound(
        orderId: 't5',
        kind: OrderKind.table,
        number: 5,
        roundId: 'r1',
        lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
        staff: chef,
        kitchenOn: true,
        kitchenSkipCategories: const {},
      );
      await ReceiptRepository(db, clock, days).finalizeCashSale(
        saleId: 'bon-1',
        cart: billOf(placed.order),
        givenCents: 10000,
        staff: chef,
      );
      await db.close();

      db = KassaDatabase(NativeDatabase(file));
      days = DayRepository(db, clock);
      repo = OrderRepository(db, clock, days);
      final again = (await repo.find('t5'))!;
      expect(again.state, OrderState.open);
      expect(again.openCents, 0);
      expect(again.waitingCourses, [2]);
      expect(again.courseCalled, 1);

      final dayId = (await days.openDay())!.id;
      await days.close(countedCents: 0, leftInDrawerCents: 0, staff: chef);
      final row = await (db.select(
        db.businessDayRows,
      )..where((t) => t.id.equals(dayId))).getSingle();
      expect((row.openOrderCount, row.openOrderCents), (1, 0));
      await db.close();
    },
  );

  test(
    'waitingOrderCount zählt nur offene Bestellungen mit wartender Zeile',
    () async {
      expect(await orders.waitingOrderCount(), 0);
      await tisch5(orders);
      expect(await orders.waitingOrderCount(), 0);
      await place(
        't6',
        'r1',
        const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
        number: 6,
      );
      await place(
        't7',
        'r1',
        const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
        number: 7,
      );
      expect(await orders.waitingOrderCount(), 2);
      await call('t6');
      expect(await orders.waitingOrderCount(), 1);
      final t7 = (await orders.find('t7'))!;
      await cancel(t7, 'teigtaschen', 1);
      expect(await orders.waitingOrderCount(), 0);
    },
  );

  test('nach jedem Schritt: replayOrder(events) ergibt Station, Gang, '
      'abgerufen und Mengen der Datenbank', () async {
    var o = await place(
      't5',
      'r1',
      const Cart.empty()
          .add(cola)
          .add(cola)
          .nextCourse(1)
          .add(teigtaschen)
          .nextCourse(1)
          .add(huhnBowl, options: [xxl, nudeln]),
      routing: kitchenAndBar,
    ).then((r) => r.order);
    await expectReplayMatches('t5');
    o = await cancel(o, 'cola', 1);
    await expectReplayMatches('t5');
    await pay(o, {'cola': 1});
    await expectReplayMatches('t5');
    await call('t5', printing: both);
    await expectReplayMatches('t5');
    await place('t5', 'r2', const Cart.empty().add(teigtaschen));
    await expectReplayMatches('t5');
    await call('t5', printing: both);
    await expectReplayMatches('t5');
    expect((await orders.find('t5'))!.courseCalled, 3);
  });
}
