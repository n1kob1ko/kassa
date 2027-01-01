// Stufe 4a, Task 3: eine Bestellung übergeben, alle Bestellungen einer Person
// übergeben und "Rückgängig" (Spec 5.2). Nur die Daten; die Bildschirme
// kommen in Task 4.

import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/staff.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

const _seed = 4116;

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

  /// Die Spalten der Bestellung [orderId], die eine Übergabe berührt oder
  /// nicht berühren darf.
  Future<Map<String, Object?>> rowOf(String orderId) async =>
      (await shop.db
              .customSelect(
                'SELECT owner_id, owner_name, opened_by_id, opened_by_name, '
                'state, locked_by_payment_id, draft_json, next_seq '
                'FROM orders WHERE id = ?',
                variables: [Variable.withString(orderId)],
              )
              .getSingle())
          .data;

  Future<List<OrderEvent>> handedEvents(String orderId) async => [
    for (final e in await orders.events(orderId))
      if (e.kind == OrderEventKind.handedOver) e,
  ];

  Future<int> outboxCount() async =>
      (await shop.db.select(shop.db.outboxRows).get()).length;

  Future<void> lock(String orderId, String paymentId) async {
    final order = (await orders.find(orderId))!;
    await orders.lockForPayment(cart: billOf(order), paymentId: paymentId);
  }

  test('handOver: owner wechselt, opened_by bleibt, ein Eintrag handed_over '
      'mit von, an und wer getippt hat', () async {
    await tableOrder(orders, number: 3, staff: shop.anna);
    final before = await orders.events('bestellung-tisch-3');

    final order = await orders.handOver(
      'bestellung-tisch-3',
      to: ben,
      by: shop.chef,
    );

    expect((order.ownerId, order.ownerName), (ben.id, 'Ben'));
    expect((order.openedById, order.openedByName), (shop.anna.id, 'Anna'));
    final row = await rowOf('bestellung-tisch-3');
    expect(
      (
        row['owner_id'],
        row['owner_name'],
        row['opened_by_id'],
        row['opened_by_name'],
      ),
      (ben.id, 'Ben', shop.anna.id, 'Anna'),
    );
    final events = await orders.events('bestellung-tisch-3');
    expect(events, hasLength(before.length + 1));
    final e = events.last;
    expect(e.kind, OrderEventKind.handedOver);
    expect(e.seq, before.length + 1);
    expect((e.staffId, e.staffName), (shop.chef.id, 'Chef'));
    // Die Reihenfolge der Schlüssel wie in order_handed_over.json.
    expect(
      jsonEncode(e.details),
      jsonEncode({
        'fromId': shop.anna.id,
        'fromName': 'Anna',
        'toId': ben.id,
        'toName': 'Ben',
      }),
    );
    final summary = (await orders.watchOpen().first).single;
    expect((summary.ownerId, summary.ownerName), (ben.id, 'Ben'));
    expect(summary.openedByName, 'Anna');
    // Kein Küchenbon.
    expect(
      await (shop.db.select(
        shop.db.kitchenSlipRows,
      )..where((t) => t.eventSeq.equals(e.seq))).get(),
      isEmpty,
    );
  });

  test('handOver an die zuständige Person schreibt nichts', () async {
    await tableOrder(orders, number: 3, staff: shop.anna);
    final row = await rowOf('bestellung-tisch-3');
    final events = await orders.events('bestellung-tisch-3');
    final queued = await outboxCount();

    final order = await orders.handOver(
      'bestellung-tisch-3',
      to: shop.anna,
      by: shop.chef,
    );

    expect((order.ownerId, order.ownerName), (shop.anna.id, 'Anna'));
    expect(await rowOf('bestellung-tisch-3'), row);
    expect(await orders.events('bestellung-tisch-3'), hasLength(events.length));
    expect(await outboxCount(), queued);
  });

  test('Bestellung nur mit Entwurf (keine Einträge): owner wechselt, kein '
      'Eintrag, der Entwurf bleibt', () async {
    final draft = const Cart.empty().add(cola).add(teigtaschen);
    await orders.saveDraft(
      orderId: 'theke-1',
      kind: OrderKind.counter,
      number: 1,
      draft: draft,
      staff: shop.anna,
    );
    final before = await rowOf('theke-1');
    final queued = await outboxCount();

    final order = await orders.handOver('theke-1', to: ben, by: shop.anna);

    expect((order.ownerId, order.ownerName), (ben.id, 'Ben'));
    final after = await rowOf('theke-1');
    expect(after['draft_json'], before['draft_json']);
    expect(after['next_seq'], 1);
    expect(await orders.events('theke-1'), isEmpty);
    expect(await outboxCount(), queued);
    expect(order.draft.lines, hasLength(draft.lines.length));
  });

  test('gesperrt wirft OrderLockedException, geschlossen '
      'OrderClosedException; nichts ändert sich', () async {
    await tableOrder(orders, number: 3, staff: shop.anna);
    await lock('bestellung-tisch-3', 'karte-1');
    final locked = await rowOf('bestellung-tisch-3');
    final lockedEvents = await orders.events('bestellung-tisch-3');
    await expectLater(
      orders.handOver('bestellung-tisch-3', to: ben, by: shop.chef),
      throwsA(isA<OrderLockedException>()),
    );
    expect(await rowOf('bestellung-tisch-3'), locked);
    expect(
      await orders.events('bestellung-tisch-3'),
      hasLength(lockedEvents.length),
    );

    final o4 = await tableOrder(orders, number: 4, staff: shop.anna);
    await shop.receipts.finalizeCashSale(
      saleId: 'bon-tisch-4',
      cart: billOf(o4),
      givenCents: 10000,
      staff: shop.anna,
    );
    final closed = await rowOf('bestellung-tisch-4');
    expect(closed['state'], OrderState.closed.wire);
    final closedEvents = await orders.events('bestellung-tisch-4');
    final queued = await outboxCount();
    await expectLater(
      orders.handOver('bestellung-tisch-4', to: ben, by: shop.chef),
      throwsA(isA<OrderClosedException>()),
    );
    expect(await rowOf('bestellung-tisch-4'), closed);
    expect(
      await orders.events('bestellung-tisch-4'),
      hasLength(closedEvents.length),
    );
    expect(await outboxCount(), queued);
  });

  test('handOverAll: drei offene, eine gesperrt: zwei übergeben, '
      'skippedLocked 1; fremde Bestellungen unberührt', () async {
    await tableOrder(orders, number: 1, staff: shop.anna);
    await tableOrder(orders, number: 2, staff: shop.anna);
    await tableOrder(orders, number: 3, staff: shop.anna);
    await lock('bestellung-tisch-2', 'karte-2');
    await tableOrder(orders, number: 7, staff: shop.chef);
    // Eine bezahlte Bestellung von Anna bleibt zu Ende und bei Anna.
    final o8 = await tableOrder(orders, number: 8, staff: shop.anna);
    await shop.receipts.finalizeCashSale(
      saleId: 'bon-tisch-8',
      cart: billOf(o8),
      givenCents: 10000,
      staff: shop.anna,
    );
    final t2 = await rowOf('bestellung-tisch-2');
    final t7 = await rowOf('bestellung-tisch-7');
    final t8 = await rowOf('bestellung-tisch-8');

    final result = await orders.handOverAll(
      fromId: shop.anna.id,
      to: ben,
      by: shop.anna,
    );

    expect(result.handed, ['bestellung-tisch-1', 'bestellung-tisch-3']);
    expect(result.skippedLocked, 1);
    for (final id in result.handed) {
      final row = await rowOf(id);
      expect((row['owner_id'], row['owner_name']), (ben.id, 'Ben'));
      final e = (await handedEvents(id)).single;
      expect(
        (e.staffId, e.details['fromId'], e.details['toId']),
        (shop.anna.id, shop.anna.id, ben.id),
      );
    }
    expect(await rowOf('bestellung-tisch-2'), t2);
    expect(await rowOf('bestellung-tisch-7'), t7);
    expect(await rowOf('bestellung-tisch-8'), t8);
    expect(await handedEvents('bestellung-tisch-2'), isEmpty);
    expect(await handedEvents('bestellung-tisch-7'), isEmpty);
    expect(await handedEvents('bestellung-tisch-8'), isEmpty);
  });

  test('handBack: zurück an die vorige Person; eine inzwischen bezahlte, eine '
      'weitergegebene und eine gesperrte bleiben, nichts wirft', () async {
    for (final n in [1, 2, 3, 4]) {
      await tableOrder(orders, number: n, staff: shop.anna);
    }
    final handed = await orders.handOverAll(
      fromId: shop.anna.id,
      to: ben,
      by: shop.anna,
    );
    expect(handed.handed, hasLength(4));
    // Tisch 2 ist inzwischen bezahlt, Tisch 3 an den Chef weitergegeben,
    // Tisch 4 hängt an einer Kartenzahlung.
    await shop.receipts.finalizeCashSale(
      saleId: 'bon-tisch-2',
      cart: billOf((await orders.find('bestellung-tisch-2'))!),
      givenCents: 10000,
      staff: ben,
    );
    await orders.handOver('bestellung-tisch-3', to: shop.chef, by: ben);
    await lock('bestellung-tisch-4', 'karte-4');
    final rows = {
      for (final n in [2, 3, 4]) n: await rowOf('bestellung-tisch-$n'),
    };
    final events = {
      for (final n in [2, 3, 4])
        n: (await orders.events('bestellung-tisch-$n')).length,
    };

    final back = await orders.handBack(
      [...handed.handed, 'gibt-es-nicht'],
      ownerId: ben.id,
      backId: shop.anna.id,
      backName: 'Anna',
      by: ben,
    );

    expect(back, 1);
    final t1 = await rowOf('bestellung-tisch-1');
    expect((t1['owner_id'], t1['owner_name']), (shop.anna.id, 'Anna'));
    final e = (await handedEvents('bestellung-tisch-1')).last;
    expect((e.staffId, e.staffName), (ben.id, 'Ben'));
    expect(
      jsonEncode(e.details),
      jsonEncode({
        'fromId': ben.id,
        'fromName': 'Ben',
        'toId': shop.anna.id,
        'toName': 'Anna',
      }),
    );
    expect(await handedEvents('bestellung-tisch-1'), hasLength(2));
    for (final n in [2, 3, 4]) {
      expect(await rowOf('bestellung-tisch-$n'), rows[n], reason: 'Tisch $n');
      expect(
        await orders.events('bestellung-tisch-$n'),
        hasLength(events[n]!),
        reason: 'Tisch $n',
      );
    }
  });

  test('die zuständige Person gibt es nicht mehr: handOver und handOverAll '
      'gehen, von wem steht aus der Bestellung im Eintrag', () async {
    for (final n in [1, 2, 3]) {
      await tableOrder(orders, number: n, staff: shop.anna);
    }
    // Die Verwaltung löscht Anna; der Abgleich nimmt ihre Zeile weg.
    await (shop.db.delete(
      shop.db.staffRows,
    )..where((t) => t.id.equals(shop.anna.id))).go();
    expect([
      for (final s in await shop.staffRepo.all()) s.id,
    ], isNot(contains(shop.anna.id)));
    // Die Bestellungen behalten ihren Namen.
    for (final s in await orders.watchOpen().first) {
      expect((s.ownerId, s.ownerName), (shop.anna.id, 'Anna'));
    }

    final one = await orders.handOver('bestellung-tisch-1', to: ben, by: ben);
    expect((one.ownerId, one.ownerName), (ben.id, 'Ben'));
    final all = await orders.handOverAll(
      fromId: shop.anna.id,
      to: shop.chef,
      by: shop.chef,
    );
    expect(all.handed, ['bestellung-tisch-2', 'bestellung-tisch-3']);
    expect(all.skippedLocked, 0);

    final expected = {
      1: (ben, 'Ben'),
      2: (shop.chef, 'Chef'),
      3: (shop.chef, 'Chef'),
    };
    for (final MapEntry(key: n, value: (to, name)) in expected.entries) {
      final id = 'bestellung-tisch-$n';
      final row = await rowOf(id);
      expect(
        (
          row['owner_id'],
          row['owner_name'],
          row['opened_by_id'],
          row['opened_by_name'],
        ),
        (to.id, name, shop.anna.id, 'Anna'),
        reason: 'Tisch $n',
      );
      final e = (await handedEvents(id)).single;
      expect((e.staffId, e.staffName), (to.id, name), reason: 'Tisch $n');
      expect(
        jsonEncode(e.details),
        jsonEncode({
          'fromId': shop.anna.id,
          'fromName': 'Anna',
          'toId': to.id,
          'toName': name,
        }),
        reason: 'Tisch $n',
      );
    }
  });

  test('handBack an eine Person, die es nicht mehr gibt: Id und Name stehen '
      'trotzdem an der Bestellung', () async {
    await tableOrder(orders, number: 6, staff: shop.anna);
    await orders.handOver('bestellung-tisch-6', to: ben, by: shop.chef);

    final back = await orders.handBack(
      ['bestellung-tisch-6'],
      ownerId: ben.id,
      backId: 'staff-geloescht',
      backName: 'Berta',
      by: shop.chef,
    );

    expect(back, 1);
    final order = (await orders.find('bestellung-tisch-6'))!;
    expect((order.ownerId, order.ownerName), ('staff-geloescht', 'Berta'));
    final e = (await handedEvents('bestellung-tisch-6')).last;
    expect(
      (e.details['toId'], e.details['toName']),
      ('staff-geloescht', 'Berta'),
    );
    expect((e.staffId, e.staffName), (shop.chef.id, 'Chef'));
  });

  test('Zufall (Samen fest, 300 Schritte): öffnen, bestellen, übergeben, '
      'zurück, kassieren: jede offene Bestellung hat genau eine zuständige '
      'Person, replayOrder wirft nie', () async {
    final rnd = Random(_seed);
    final people = [shop.anna, shop.chef, ben];
    // Wer zuständig ist, wie der Test es erwartet: Kennung → (Id, Name).
    final owner = <String, (String, String)>{};
    final open = <String>{};
    final all = <String>[];
    var nextId = 0;
    var round = 0;
    var sale = 0;
    var backs = 0;
    // Die letzte Übergabe aller Bestellungen einer Person, für "Rückgängig".
    ({List<String> ids, String ownerId, String backId, String backName})? last;
    var step = 0;
    var what = 'Anfang';

    Staff anyone() => people[rnd.nextInt(people.length)];
    String pick() => open.elementAt(rnd.nextInt(open.length));

    Future<void> check() async {
      final why = 'Samen $_seed, Schritt $step ($what)';
      final rows = await shop.db
          .customSelect(
            "SELECT id, owner_id, owner_name FROM orders WHERE state = 'open'",
          )
          .get();
      expect(
        {for (final r in rows) r.read<String>('id')},
        open,
        reason: '$why: offene Bestellungen',
      );
      for (final r in rows) {
        final id = r.read<String>('id');
        final ownerId = r.read<String?>('owner_id');
        final ownerName = r.read<String?>('owner_name');
        expect(ownerId, isNotNull, reason: '$why: $id ohne owner_id');
        expect(ownerId, isNotEmpty, reason: '$why: $id');
        expect(ownerName, isNotEmpty, reason: '$why: $id');
        expect((ownerId!, ownerName!), owner[id], reason: '$why: $id');
      }
      for (final s in await orders.watchOpen().first) {
        expect((s.ownerId, s.ownerName), owner[s.id], reason: why);
      }
      for (final id in all) {
        final events = await orders.events(id);
        if (events.isEmpty) continue;
        expect(() => replayOrder(events), returnsNormally, reason: why);
        // Die letzte Übergabe im Protokoll nennt die zuständige Person.
        final handed = [
          for (final e in events)
            if (e.kind == OrderEventKind.handedOver) e,
        ];
        if (handed.isNotEmpty) {
          expect(
            (handed.last.details['toId'], handed.last.details['toName']),
            owner[id],
            reason: '$why: $id',
          );
        }
      }
    }

    for (step = 1; step <= 300; step++) {
      final by = anyone();
      final dice = rnd.nextInt(6);
      if (open.isEmpty || dice == 0) {
        final id = 'o-${nextId++}';
        what = 'öffnen $id';
        if (rnd.nextBool()) {
          await orders.saveDraft(
            orderId: id,
            kind: OrderKind.counter,
            number: 100 + nextId,
            draft: const Cart.empty().add(cola),
            staff: by,
          );
        } else {
          await orders.placeRound(
            orderId: id,
            kind: OrderKind.counter,
            number: 100 + nextId,
            roundId: 'r-${round++}',
            lines: const Cart.empty().add(cola).add(teigtaschen),
            staff: by,
            kitchenOn: false,
            kitchenSkipCategories: const {},
          );
        }
        open.add(id);
        all.add(id);
        owner[id] = (by.id, by.name);
      } else if (dice == 1) {
        final id = pick();
        final order = (await orders.find(id))!;
        what = 'bestellen $id';
        await orders.placeRound(
          orderId: id,
          kind: order.kind,
          number: order.number,
          roundId: 'r-${round++}',
          lines: const Cart.empty().add(cola),
          staff: by,
          kitchenOn: false,
          kitchenSkipCategories: const {},
        );
      } else if (dice == 2) {
        final id = pick();
        final to = anyone();
        what = 'übergeben $id an ${to.name}';
        final before = owner[id]!;
        await orders.handOver(id, to: to, by: by);
        owner[id] = (to.id, to.name);
        last = (
          ids: [id],
          ownerId: to.id,
          backId: before.$1,
          backName: before.$2,
        );
      } else if (dice == 3) {
        final from = anyone();
        final to = anyone();
        what = 'alle von ${from.name} an ${to.name}';
        final result = await orders.handOverAll(
          fromId: from.id,
          to: to,
          by: by,
        );
        final expected = [
          for (final id in open)
            if (owner[id]!.$1 == from.id && from.id != to.id) id,
        ];
        expect(result.handed.toSet(), expected.toSet(), reason: what);
        expect(result.skippedLocked, 0, reason: what);
        for (final id in result.handed) {
          owner[id] = (to.id, to.name);
        }
        last = (
          ids: result.handed,
          ownerId: to.id,
          backId: from.id,
          backName: from.name,
        );
      } else if (dice == 4) {
        final undo = last;
        if (undo == null) continue;
        what = 'zurück ${undo.ids.length}';
        // Eine Übergabe an die zuständige Person war keine: nichts zurück.
        final expected = [
          for (final id in undo.ids)
            if (open.contains(id) &&
                owner[id]!.$1 == undo.ownerId &&
                undo.ownerId != undo.backId)
              id,
        ];
        final back = await orders.handBack(
          undo.ids,
          ownerId: undo.ownerId,
          backId: undo.backId,
          backName: undo.backName,
          by: by,
        );
        expect(back, expected.length, reason: what);
        backs += back;
        for (final id in expected) {
          owner[id] = (undo.backId, undo.backName);
        }
        last = null;
      } else {
        final id = pick();
        final order = (await orders.find(id))!;
        what = 'kassieren $id';
        if (order.openLines.isEmpty) continue;
        await shop.receipts.finalizeCashSale(
          saleId: 'bon-${sale++}',
          cart: billOf(order),
          givenCents: 100000,
          staff: by,
        );
        // Ein Entwurf an der Bestellung hält sie offen.
        final paid = (await orders.find(id))!;
        if (paid.state != OrderState.open) open.remove(id);
      }
      await check();
    }
    // Der Zufall hat jede Art von Schritt erreicht.
    expect(sale, greaterThan(0));
    expect(backs, greaterThan(0));
    expect([
      for (final id in all)
        for (final e in await orders.events(id))
          if (e.kind == OrderEventKind.handedOver) e,
    ], isNotEmpty);
  });
}
