// Stufe 4b-2a, Task 9: Kassieren mit drei Programmen (Spec 8): eine Kassa
// mit der Verdrahtung der App (Bons über SaleService, Beleg, Meine
// Abrechnung) und zwei Handgeräte (echter HandheldClient, HandheldDrafts,
// HandheldPayments, jedes mit eigener Datenbank), über Leitungen im
// Speicher (test/remote/handheld_rig.dart). Die Tests warten echt, mit
// kurzen Fristen.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/handheld_payment_repository.dart'
    show HandheldPaymentState;
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/orders.dart' show billOf;
import 'handheld_rig.dart';

typedef _Units = List<({OrderLine line, int quantity})>;

/// [quantity] Stück der Zeile mit [itemId] von [order].
({OrderLine line, int quantity}) _unit(
  Order order,
  String itemId, [
  int quantity = 1,
]) => (
  line: order.lines.firstWhere((l) => l.snapshot.itemId == itemId),
  quantity: quantity,
);

/// Bestellt an Tisch [table] und gibt die Bestellung zurück, wie das
/// Handgerät sie im Stand sieht.
Future<Order> _orderAt(
  PayHandheld h,
  int table,
  Cart Function(Cart c, Catalog k) build,
) async {
  final out = await h.order('table:$table', RemotePlace.table(table), build);
  expect(out, isA<Placed>(), reason: 'Tisch $table: $out');
  return h.untilOrder((out as Placed).orderId);
}

/// Die Zahlung ist gebucht; gibt sie zurück.
HandheldPayment _paid(PayOutcome out) {
  expect(
    out,
    isA<PayDone>(),
    reason: out is PayRefused ? '${out.refusal} ${out.data}' : '$out',
  );
  return (out as PayDone).payment;
}

/// Die Abrechnung vom Handgerät ("Meine Abrechnung") als Liste der Zahlen.
List<Object?> _wireSettlement(RemoteAnswer a) => [
  for (final k in [
    'staffName',
    'receiptCount',
    'cashCents',
    'cardCents',
    'voucherCents',
    'cardTipCents',
    'voidCount',
    'voidedCents',
    'openCount',
    'openCents',
  ])
    a.data[k],
];

Future<List<Object?>> _registerSettlement(PayRegister r, Staff s) async {
  final x = await r.settlements.of(s.id, name: s.name);
  return [
    x.staffName,
    x.receiptCount,
    x.cashCents,
    x.cardCents,
    x.voucherCents,
    x.cardTipCents,
    x.voidCount,
    x.voidedCents,
    x.openCount,
    x.openCents,
  ];
}

/// Drei Programme: die Kassa, Anna und Ben.
Future<(PayRegister, PayHandheld, PayHandheld)> _evening() async {
  final r = await PayRegister.start();
  addTearDown(r.stop);
  final anna = await PayHandheld.pair(r, pin: payAnnaPin);
  addTearDown(anna.close);
  final ben = await PayHandheld.pair(r, pin: payBenPin);
  addTearDown(ben.close);
  return (r, anna, ben);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ein Abend: Anna bestellt an Tisch 5 und kassiert getrennt in zwei '
      'Bons, der Chef kassiert Tisch 6 an der Kassa mit Karte, Ben kassiert '
      'Theke 2; am Ende: alle drei zeigen denselben Stand, die Tische sind '
      'frei, Bons lückenlos, "Meine Abrechnung" je Person stimmt mit dem '
      'Abschluss', () async {
    final (r, anna, ben) = await _evening();

    // Anna: Tisch 5 mit zwei Cola und Teigtaschen.
    final t5 = await _orderAt(
      anna,
      5,
      (c, k) =>
          c.add(k.item('cola')).add(k.item('cola')).add(k.item('teigtaschen')),
    );

    // Der Chef: Tisch 6 an der Kassa; Theke 1 an der Kassa, bar.
    final t6 = await r.placeAtRegister(
      orderId: 'kassa-tisch-6',
      kind: OrderKind.table,
      number: 6,
      roundId: 'kassa-6-1',
      lines: const Cart.empty().add(demo.cola).add(demo.teigtaschen),
    );
    final theke1 = await r.placeAtRegister(
      orderId: 'kassa-theke-1',
      kind: OrderKind.counter,
      number: await r.orders.nextCounterNumber(),
      roundId: 'kassa-theke-1-1',
      lines: const Cart.empty().add(demo.teigtaschen),
    );
    expect(theke1.number, 1);
    final cash1 = await r.sales.completeCash(
      saleId: 'kassa-theke-1-bon',
      cart: billOf(theke1),
      givenCents: 1000,
      staff: r.chef,
    );
    expect((await cash1.print).ok, isTrue);

    // Ben: Theke 2 am Handgerät.
    final placed = await ben.order(
      'counter:new',
      const RemotePlace.counterNew(),
      (c, k) => c.add(k.item('cola')).add(k.item('teigtaschen')),
    );
    expect(placed, isA<Placed>(), reason: '$placed');
    expect((placed as Placed).number, 2);
    final theke2 = await ben.untilOrder(placed.orderId);

    // Anna kassiert Tisch 5 getrennt: erst eine Cola, dann den Rest.
    final first = _paid(
      await anna.pay(t5, units: [_unit(t5, 'cola')], givenCents: 500),
    );
    expect(first.dueCents, 315);
    expect(first.changeCents, 185);
    expect(first.orderOpen, isTrue);
    final t5rest = await anna.untilOrder(
      t5.id,
      check: (o) => o.openCents == 965,
    );
    final second = _paid(await anna.pay(t5rest, givenCents: 1000));
    expect(second.dueCents, 315 + 650);
    expect(second.changeCents, 1000 - 965);
    expect(second.orderOpen, isFalse);

    // Der Chef kassiert Tisch 6 mit Karte.
    final card = await r.sales.payByCard(
      paymentId: 'karte-tisch-6',
      cart: billOf((await r.orders.find(t6.id))!),
      staff: r.chef,
    );
    expect(card, isA<CardSaleDone>());

    // Ben kassiert Theke 2.
    final thekePaid = _paid(await ben.pay(theke2, givenCents: 2000));
    expect(thekePaid.dueCents, 965);
    expect(thekePaid.changeCents, 1035);
    expect(thekePaid.orderOpen, isFalse);

    // Alle drei zeigen denselben Stand; kein Tisch ist offen.
    await r.untilKitchenPrinted();
    await untilPaySameState(r, [anna, ben]);
    expect(anna.mirror!.orders, isEmpty);
    expect(ben.mirror!.orders, isEmpty);
    for (final o in await r.db.select(r.db.orderRows).get()) {
      expect(o.state, OrderState.closed.wire, reason: o.id);
    }

    // Bons lückenlos, je einer je Zahlung, mit der Person, die kassiert hat.
    final rows = await r.receiptRows();
    expect([for (final b in rows) b.number], [1, 2, 3, 4, 5]);
    expect([for (final b in rows) (b.staffName, b.totalCents)], [
      ('Chef', 650),
      ('Anna', 315),
      ('Anna', 965),
      ('Chef', 965),
      ('Ben', 965),
    ]);
    expect([first.number, second.number, thekePaid.number], [2, 3, 5]);
    expect(
      [for (final b in rows) b.id].sublist(1, 3),
      [first.receiptId, second.receiptId],
    );
    expect(rows.last.id, thekePaid.receiptId);
    for (final p in [first, second, thekePaid]) {
      expect(anna.client.paySends(p.receiptId) + ben.client.paySends(p.receiptId), 1);
    }

    // Jeder Bon vom Handgerät druckt einmal an der Kassa, die Lade bleibt
    // dabei zu; sie ging nur für den Barverkauf des Chefs auf.
    final remote = [first.receiptId, second.receiptId, thekePaid.receiptId];
    await until(
      () => remote.every(r.receiptPrinter.printed.contains),
      what: 'Bons vom Handgerät gedruckt',
    );
    for (final id in remote) {
      expect(r.receiptPrinter.log.where((e) => e == 'print:$id'), hasLength(1));
      expect(r.receiptPrinter.log, isNot(contains('print+drawer:$id')));
    }
    final drawer = [
      for (final e in r.receiptPrinter.log)
        if (e == 'drawer' || e.startsWith('print+drawer:')) e,
    ];
    expect(drawer, ['print+drawer:${rows.first.id}']);

    // "Meine Abrechnung": am Handgerät wie an der Kassa, und zusammen wie der
    // Abschluss.
    final annaMine = await anna.send(const GetSettlement());
    final benMine = await ben.send(const GetSettlement());
    expect(annaMine?.ok, isTrue, reason: '$annaMine');
    expect(benMine?.ok, isTrue, reason: '$benMine');
    expect(_wireSettlement(annaMine!), await _registerSettlement(r, r.anna));
    expect(_wireSettlement(benMine!), await _registerSettlement(r, r.ben));
    expect(_wireSettlement(annaMine), ['Anna', 2, 1280, 0, 0, 0, 0, 0, 0, 0]);
    expect(_wireSettlement(benMine), ['Ben', 1, 965, 0, 0, 0, 0, 0, 0, 0]);
    expect(await _registerSettlement(r, r.chef), [
      'Chef',
      2,
      650,
      965,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
    final people = await r.settlements.today();
    final day = (await r.days.summary())!;
    expect(people.fold(0, (s, p) => s + p.cashCents), day.cashRevenueCents);
    expect(people.fold(0, (s, p) => s + p.cardCents), day.cardRevenueCents);
    expect(people.fold(0, (s, p) => s + p.receiptCount), day.receiptCount);
    expect(day.receiptCount, 5);
    expect((day.firstNumber, day.lastNumber), (1, 5));

    // Der Chef schließt ab: Das Soll der Lade ist das Bargeld aller drei.
    final closed = await r.days.close(
      countedCents: day.expectedCashCents,
      leftInDrawerCents: 0,
      staff: r.chef,
    );
    final report = (await r.days.lastClosedSummary())!;
    expect(report.day.id, closed.id);
    expect(report.cashRevenueCents, 650 + 1280 + 965);
    expect(report.cardRevenueCents, 965);
    expect(
      report.expectedCashCents - report.openingFloatCents,
      report.cashRevenueCents,
    );
    expect(closed.differenceCents, 0);

    // Fertig: Die Einträge am Handgerät gehen weg.
    for (final p in [first, second]) {
      await anna.payments.acknowledge(p.receiptId);
    }
    await ben.payments.acknowledge(thekePaid.receiptId);
    expect(anna.payments.open.value, isEmpty);
    expect(ben.payments.open.value, isEmpty);
    expect(await anna.store.all(), isEmpty);
    expect(r.runnerRebuilds, 0);
  });

  test('Anna und die Kassa kassieren Tisch 5 im selben Augenblick: ein Bon, '
      'der andere bekommt "geändert"', () async {
    final (r, anna, _) = await _evening();
    Future<Order> table(int n) => _orderAt(
      anna,
      n,
      (c, k) => c.add(k.item('cola')).add(k.item('teigtaschen')),
    );
    Future<SaleResult> atRegister(Order o, String saleId) async =>
        r.sales.completeCash(
          saleId: saleId,
          cart: billOf((await r.orders.find(o.id))!),
          givenCents: 2000,
          staff: r.chef,
        );
    Future<int> receiptsOf(Order o) async => (await r.receiptRows())
        .where((b) => b.orderId == o.id)
        .length;
    final changedOrClosed = anyOf(Refusal.changed, Refusal.closed);

    // (1) Annas Auftrag ist unterwegs, da schließt die Kassa ab: Die Kassa
    // bucht, Anna bekommt die Absage, nichts bleibt im Zweifel.
    final t5 = await table(5);
    final gate = r.runner.holdNextPay();
    final paying = anna.pay(t5, extraCents: 100);
    await gate.reached;
    await atRegister(t5, 'kassa-tisch-5');
    gate.release();
    final out = await paying;
    expect(out, isA<PayRefused>(), reason: '$out');
    expect((out as PayRefused).refusal, changedOrClosed);
    expect(await receiptsOf(t5), 1);
    expect(anna.payments.open.value, isEmpty);
    expect(anna.payments.inDoubt(t5.id), isFalse);

    // (2) Die Kassa hat Tisch 7 in der Zahl-Ansicht offen (ihr Bon steht
    // schon), da bucht Anna: Die Kassa bekommt "geändert", nichts ist
    // geschrieben.
    final t7 = await table(7);
    final registerCart = billOf((await r.orders.find(t7.id))!);
    _paid(await anna.pay(t7, extraCents: 100));
    final before = (await r.receiptRows()).length;
    await expectLater(
      r.sales.completeCash(
        saleId: 'kassa-tisch-7',
        cart: registerCart,
        givenCents: 2000,
        staff: r.chef,
      ),
      throwsA(
        anyOf(
          isA<OrderPaymentConflictException>(),
          isA<OrderClosedException>(),
        ),
      ),
    );
    expect((await r.receiptRows()).length, before);
    expect(await receiptsOf(t7), 1);

    // (3) Wirklich gleichzeitig, an fünf Tischen; die Kassa tippt um 0 bis
    // 40 ms später: je Tisch genau ein Bon; wer verliert, bekommt eine
    // Absage oder "geändert" an der Kassa.
    for (final (n, late) in [(8, 0), (9, 5), (10, 10), (11, 20), (12, 40)]) {
      final o = await table(n);
      // Die Zahl-Ansicht der Kassa steht schon.
      final cart = billOf((await r.orders.find(o.id))!);
      final both = await Future.wait<Object?>([
        anna.pay(o, extraCents: 100),
        Future<void>.delayed(Duration(milliseconds: late))
            .then(
              (_) => r.sales.completeCash(
                saleId: 'kassa-tisch-$n',
                cart: cart,
                givenCents: 2000,
                staff: r.chef,
              ),
            )
            .then<Object?>((v) => v, onError: (Object e) => e),
      ]);
      final handheld = both[0]! as PayOutcome;
      final register = both[1];
      final registerWon = register is SaleResult;
      expect(
        registerWon,
        handheld is! PayDone,
        reason: 'Tisch $n: $handheld, $register',
      );
      if (registerWon) {
        expect(handheld, isA<PayRefused>(), reason: 'Tisch $n: $handheld');
        expect((handheld as PayRefused).refusal, changedOrClosed);
      } else {
        expect(
          register,
          anyOf(
            isA<OrderPaymentConflictException>(),
            isA<OrderClosedException>(),
          ),
        );
      }
      expect(await receiptsOf(o), 1, reason: 'Tisch $n');
      final row = (await r.orders.find(o.id))!;
      expect(row.state, OrderState.closed);
      expect(row.lines.every((l) => l.paidQuantity == l.orderedQuantity), isTrue);
    }

    // Kein Bon ohne Zahlung, keine Nummer fehlt, nichts im Zweifel.
    final rows = await r.receiptRows();
    expect(
      [for (final b in rows) b.number],
      [for (var i = 1; i <= rows.length; i++) i],
    );
    expect(rows, hasLength(7));
    await anna.untilNoDoubt();
    for (final p in anna.payments.open.value) {
      expect(p.state, HandheldPaymentState.paid);
      expect(rows.map((b) => b.id), contains(p.receiptId));
    }
    for (final p in anna.client.pays) {
      expect(anna.client.paySends(p.receiptId), 1);
    }
    await untilPaySameState(r, [anna]);
  });

  test('Anna und Ben kassieren je die Hälfte von Tisch 7 gleichzeitig '
      '(verschiedene Stück): zwei Bons, Tisch frei', () async {
    final (r, anna, ben) = await _evening();
    final t7 = await _orderAt(
      anna,
      7,
      (c, k) => c
          .add(k.item('cola'))
          .add(k.item('cola'))
          .add(k.item('teigtaschen'))
          .add(k.item('teigtaschen'))
          .add(k.item('leitungswasser')),
    );
    final seen = await ben.untilOrder(t7.id);
    final colaLine = t7.lines.firstWhere((l) => l.snapshot.itemId == 'cola');
    expect(colaLine.orderedQuantity, 2, reason: 'eine Zeile mit zwei Cola');

    // Anna: eine Cola und eine Teigtasche; Ben: dieselben Zeilen, die anderen
    // Stück, dazu das Wasser.
    final _Units annaUnits = [_unit(t7, 'cola'), _unit(t7, 'teigtaschen')];
    final _Units benUnits = [
      _unit(seen, 'cola'),
      _unit(seen, 'teigtaschen'),
      _unit(seen, 'leitungswasser'),
    ];
    // Echte Überlappung: Annas Auftrag hängt in der Kassa (vor der
    // Warteschlange), Bens Auftrag kommt an und wird zuerst gebucht; dann
    // läuft Annas weiter, an derselben Bestellung mit dem neuen Stand.
    final gate = r.runner.holdNextPay();
    final annaPaying = anna.pay(t7, units: annaUnits, extraCents: 35);
    await gate.reached;
    final benPaying = ben.pay(seen, units: benUnits, extraCents: 35);
    await until(
      () =>
          ben.client.pays.isNotEmpty &&
          r.runner.runs.contains(
            ben.client.sends.lastWhere((x) => x.$2 is PayCash).$1,
          ),
      what: 'Bens Auftrag ist an der Kassa',
    );
    final annaBon = anna.client.pays.single.receiptId;
    expect(
      (await r.receiptRows()).map((x) => x.id),
      isNot(contains(annaBon)),
      reason: 'Annas Auftrag hängt noch, als Bens ankommt',
    );
    gate.release();
    final outs = await Future.wait([annaPaying, benPaying]);
    final a = _paid(outs[0]), b = _paid(outs[1]);
    expect(a.dueCents, 965);
    expect(b.dueCents, 965);
    expect((b.number, b.orderOpen), (1, true), reason: 'Ben zuerst');
    expect((a.number, a.orderOpen), (2, false), reason: 'Anna danach');

    final rows = await r.receiptRows();
    expect(rows, hasLength(2));
    expect([for (final x in rows) x.number], [1, 2]);
    expect({for (final x in rows) x.id}, {a.receiptId, b.receiptId});
    expect({for (final x in rows) x.staffName}, {'Anna', 'Ben'});
    final order = (await r.orders.find(t7.id))!;
    expect(order.state, OrderState.closed);
    for (final l in order.lines) {
      expect(l.paidQuantity, l.orderedQuantity, reason: l.snapshot.itemId);
    }
    await untilPaySameState(r, [anna, ben]);
    expect(anna.tableOrder(7), isNull);
    expect(ben.tableOrder(7), isNull);
    expect(anna.client.paySends(a.receiptId), 1);
    expect(ben.client.paySends(b.receiptId), 1);
  });
}
