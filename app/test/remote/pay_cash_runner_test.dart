// Stufe 4b-2a, Task 5: die Kassa kassiert bar für ein Handgerät (Spec 5.3
// Schritte 1 bis 3, 5.4). Ein Auftrag, ein Bon, höchstens einmal; die Summe
// rechnet nur die Kassa; Bon und gemerkte Antwort entstehen in einem Schritt.

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/fake_signature_unit.dart';
import '../support/orders.dart';
import 'runner_rig.dart';

/// Alles Offene von [order] als Einträge eines Auftrags.
List<PayUnit> _allOpen(Order order) => [
  for (final l in order.openLines)
    PayUnit(lineId: l.id, quantity: l.openQuantity),
];

PayCash _pay(
  Order order, {
  List<PayUnit>? units,
  required int given,
  int? expect,
  String receiptId = 'bon-1',
}) {
  final u = units ?? _allOpen(order);
  return PayCash(
    orderId: order.id,
    units: u,
    givenCents: given,
    expectDueCents: expect ?? _dueOf(order, u),
    receiptId: receiptId,
  );
}

/// Was die Stück [units] von [order] kosten.
int _dueOf(Order order, List<PayUnit> units) {
  final byId = {for (final l in order.lines) l.id: l};
  return units.fold(
    0,
    (s, u) => s + (byId[u.lineId]?.unitTotalCents ?? 0) * u.quantity,
  );
}

void main() {
  late RunnerRig rig;

  setUp(() async => rig = await RunnerRig.open());
  tearDown(() => rig.close());

  Future<RemoteAnswer> pay(
    String id,
    RemoteCommand c, {
    Staff? staff,
    String handheld = 'h1',
  }) => rig.payRunner.run(id, c, handheldId: handheld, staff: staff ?? rig.ben);

  Future<Order> order(String id) async => (await rig.orders.find(id))!;

  Future<List<Receipt>> receipts() async => [
    for (final r
        in await rig.shop.db.customSelect('SELECT id FROM receipts ORDER BY '
            'number').get())
      await rig.shop.receipts.byId(r.read<String>('id')),
  ];

  /// Die Bestellung an Tisch 7 mit einer Zeile: 3 x Cola.
  Future<Order> threeCola() async {
    final placed = await rig.orders.placeRound(
      orderId: 'tisch-7',
      kind: OrderKind.table,
      number: 7,
      roundId: 'tisch-7-runde-1',
      lines: const Cart.empty().add(cola).add(cola).add(cola),
      staff: rig.ben,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    expect(placed.order.lines.single.orderedQuantity, 3);
    return placed.order;
  }

  Map<String, dynamic> answerOf(Receipt r, {required bool orderOpen}) => {
    'receiptId': r.id,
    'number': r.number,
    'totalCents': r.totalCents,
    'givenCents': r.cashPayment!.givenCents,
    'changeCents': r.cashPayment!.changeCents,
    'publicToken': r.publicToken,
    'orderOpen': orderOpen,
  };

  test('Tisch 5 mit drei Zeilen, alles bar, gegeben 50,00: ein Bon mit '
      'Nummer, Zahlung bar, Gegeben, Rückgeld; die Bestellung ist zu Ende; '
      'die Antwort trägt receiptId, number, totalCents, givenCents, '
      'changeCents, orderOpen false', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    expect(o.lines, hasLength(3));
    expect(o.openCents, 2470);

    final a = await pay('auftrag-1', _pay(o, given: 5000));

    final list = await receipts();
    expect(list, hasLength(1));
    final r = list.single;
    expect(r.id, 'bon-1');
    expect(r.number, 1);
    expect(r.kind, ReceiptKind.sale);
    expect((r.orderId, r.orderName), (tisch5Id, 'Tisch 5'));
    expect(r.totalCents, 2470);
    expect(r.payments, hasLength(1));
    final p = r.payments.single;
    expect(
      (p.kind, p.amountCents, p.givenCents, p.changeCents),
      (PaymentKind.cash, 2470, 5000, 2530),
    );
    expect(r.publicToken, isNotNull);
    expect(a.ok, isTrue);
    expect(a.data, answerOf(r, orderOpen: false));
    expect(a.data['changeCents'], 2530);

    final after = await order(tisch5Id);
    expect(after.state, OrderState.closed);
    for (final l in after.lines) {
      expect(l.paidQuantity, l.orderedQuantity);
    }
    expect([for (final s in rig.remoteSales) s.id], ['bon-1']);
    expect(await rig.count('handheld_commands'), 1);
    expect(rig.kitchen, isEmpty, reason: 'Beim Kassieren kein Küchenbon');
  });

  test('ein receiptPlan, der OrderClosedException wirft (nach dem Bon): '
      'failed, kein Bon, keine gespeicherte Antwort; derselbe Auftrag danach '
      'gelingt', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    final counts = await rig.orderCounts();
    var fail = true;
    rig.plan = (r) async {
      if (fail) throw const OrderClosedException();
      return const {};
    };
    final c = _pay(o, given: 5000);

    expect(
      await pay('auftrag-1', c),
      const RemoteAnswer.refused(Refusal.failed),
    );
    expect(await rig.count('receipts'), 0);
    expect(await rig.count('payments'), 0);
    expect(await rig.count('handheld_commands'), 0);
    expect(await rig.payRunner.known('auftrag-1'), isNull);
    expect(await rig.orderCounts(), counts);
    expect(rig.remoteSales, isEmpty);

    fail = false;
    final a = await pay('auftrag-1', c);
    expect(a.ok, isTrue);
    expect(a.data['number'], 1);
    expect(rig.remoteSales, hasLength(1));
  });

  test('die Angaben von receiptPlan kommen in die Antwort (die Beträge des '
      'Bons bleiben); wirft es, ist die Antwort failed und nichts '
      'geschrieben', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    var fail = true;
    rig.plan = (r) async {
      if (fail) throw StateError('kaputt');
      // Ein Betrag aus den Angaben zum Beleg überschreibt den des Bons nicht.
      return {
        'mode': 'print',
        'printing': true,
        'printer': 'network',
        'totalCents': 1,
      };
    };

    final failed = await pay('auftrag-1', _pay(o, given: 2470));
    expect(failed, const RemoteAnswer.refused(Refusal.failed));
    expect(await rig.count('receipts'), 0);
    expect(await rig.count('handheld_commands'), 0);
    expect(rig.remoteSales, isEmpty);

    fail = false;
    final a = await pay('auftrag-1', _pay(o, given: 2470));
    final r = (await receipts()).single;
    expect(a.data, {
      ...answerOf(r, orderOpen: false),
      'mode': 'print',
      'printing': true,
      'printer': 'network',
    });
    expect(r.number, 1);
  });

  test('getrennt: zwei von drei Stück einer Zeile; danach ist ein Stück '
      'offen, orderOpen true; ein zweiter Auftrag zahlt den Rest, die '
      'Bestellung ist zu Ende; zwei Bons, lückenlose Nummern', () async {
    final o = await threeCola();
    final line = o.lines.single;

    final a = await pay(
      'auftrag-1',
      _pay(
        o,
        units: [PayUnit(lineId: line.id, quantity: 2)],
        given: 1000,
        receiptId: 'bon-1',
      ),
    );
    expect(a.ok, isTrue);
    expect(a.data['orderOpen'], isTrue);
    expect(a.data['totalCents'], 2 * line.unitTotalCents);
    expect(a.data['changeCents'], 1000 - 2 * line.unitTotalCents);
    final mid = await order('tisch-7');
    expect(mid.state, OrderState.open);
    expect(mid.lines.single.openQuantity, 1);

    final b = await pay('auftrag-2', _pay(mid, given: 315, receiptId: 'bon-2'));
    expect(b.ok, isTrue);
    expect(b.data['orderOpen'], isFalse);
    expect(b.data['totalCents'], line.unitTotalCents);
    expect((await order('tisch-7')).state, OrderState.closed);

    final list = await receipts();
    expect([for (final r in list) r.number], [1, 2]);
    expect([for (final r in list) r.id], ['bon-1', 'bon-2']);
    expect([for (final r in list) r.lines.single.quantity], [2, 1]);
    expect([for (final s in rig.remoteSales) s.id], ['bon-1', 'bon-2']);
  });

  test('Theke 3 bar: wie am Tisch, der Bon trägt den Namen "Theke 3"', () async {
    final placed = await rig.orders.placeRound(
      orderId: 'theke-3',
      kind: OrderKind.counter,
      number: 3,
      roundId: 'theke-3-runde-1',
      lines: const Cart.empty().add(teigtaschen).add(cola),
      staff: rig.ben,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    final a = await pay('auftrag-1', _pay(placed.order, given: 2000));
    expect(a.ok, isTrue);
    final r = (await receipts()).single;
    expect((r.orderId, r.orderName), ('theke-3', 'Theke 3'));
    expect(a.data, answerOf(r, orderOpen: false));
    expect((await order('theke-3')).state, OrderState.closed);
  });

  test('die Person des Bons ist die Person des Auftrags, nicht die an der '
      'Kassa angemeldete', () async {
    // An der Kassa ist Anna angemeldet (sie hat bestellt); kassiert wird am
    // Handgerät von Ben.
    final o = await tisch5(rig.orders, staff: rig.anna);
    final a = await pay('auftrag-1', _pay(o, given: 2470), staff: rig.ben);
    expect(a.ok, isTrue);
    final r = (await receipts()).single;
    expect((r.staffId, r.staffName), (rig.ben.id, 'Ben'));
    final paid = (await rig.orders.events(tisch5Id)).firstWhere(
      (e) => e.kind == OrderEventKind.paid,
    );
    expect((paid.staffId, paid.staffName), (rig.ben.id, 'Ben'));
  });

  test('derselbe Auftrag zweimal: dieselbe Antwort, ein Bon, '
      'outputRemoteSale einmal gerufen', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    final c = _pay(o, given: 5000);
    final first = await pay('auftrag-1', c);
    final again = await pay('auftrag-1', c);
    expect(again, first);
    expect(first.ok, isTrue);
    expect(await rig.count('receipts'), 1);
    expect(rig.remoteSales, hasLength(1));
    expect(await rig.count('handheld_commands'), 1);
  });

  test('neue Auftragsnummer mit derselben receiptId: kein zweiter Bon, die '
      'Antwort nennt denselben Bon, outputRemoteSale nicht noch einmal', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    final c = _pay(o, given: 5000);
    final first = await pay('auftrag-1', c);
    final second = await pay('auftrag-2', c);
    expect(second, first);
    expect(await rig.count('receipts'), 1);
    expect(rig.remoteSales, hasLength(1));
    expect(await rig.count('handheld_commands'), 2);
  });

  test('dieselbe receiptId für eine andere Bestellung oder eine andere '
      'Summe: changed, kein zweiter Bon', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    final other = await tableOrder(rig.orders, number: 3, staff: rig.ben);
    expect((await pay('auftrag-1', _pay(o, given: 5000))).ok, isTrue);
    final counts = await rig.orderCounts();

    expect(
      await pay('auftrag-2', _pay(other, given: 5000)),
      const RemoteAnswer.refused(Refusal.changed),
    );
    expect(
      await pay('auftrag-3', _pay(o, given: 5000, expect: 2471)),
      const RemoteAnswer.refused(Refusal.changed),
    );
    expect(await rig.count('receipts'), 1);
    expect(await rig.orderCounts(), counts);
    expect(rig.remoteSales, hasLength(1));
  });

  group('Absagen, je ohne Bon und ohne Änderung an der Bestellung', () {
    late Order o;
    late List<int> counts;

    Future<void> expectNothing() async {
      expect(await rig.count('receipts'), 0);
      expect(await rig.count('payments'), 0);
      expect(await rig.count('order_payments'), 0);
      expect(await rig.orderCounts(), counts);
      expect(rig.remoteSales, isEmpty);
    }

    setUp(() async {
      o = await tisch5(rig.orders, staff: rig.anna);
      counts = await rig.orderCounts();
    });

    test('notYours mit ownerName', () async {
      await rig.configure((s) => s.copyWith(tableAccess: TableAccess.own));
      expect(
        await pay('a', _pay(o, given: 5000)),
        const RemoteAnswer.refused(Refusal.notYours, {'ownerName': 'Anna'}),
      );
      await expectNothing();
    });

    test('locked', () async {
      await rig.orders.lockForPayment(cart: billOf(o), paymentId: 'karte');
      counts = await rig.orderCounts();
      expect(
        await pay('a', _pay(o, given: 5000)),
        const RemoteAnswer.refused(Refusal.locked),
      );
      await expectNothing();
    });

    test('closed: unbekannte Bestellung und Bestellung zu Ende', () async {
      expect(
        await pay(
          'a',
          PayCash(
            orderId: 'gibt-es-nicht',
            units: [PayUnit(lineId: o.lines.first.id, quantity: 1)],
            givenCents: 5000,
            expectDueCents: 290,
            receiptId: 'bon-x',
          ),
        ),
        const RemoteAnswer.refused(Refusal.closed),
      );
      await expectNothing();
      for (final l in o.lines) {
        await rig.orders.cancel(
          o.id,
          lineId: l.id,
          quantity: l.openQuantity,
          reason: CancelReason.wrongEntry,
          staff: rig.chef,
          kitchenOn: false,
        );
      }
      expect((await order(o.id)).state, OrderState.closed);
      counts = await rig.orderCounts();
      expect(
        await pay('b', _pay(o, given: 5000)),
        const RemoteAnswer.refused(Refusal.closed),
      );
      await expectNothing();
    });

    test('changed: ein Stück ist nicht mehr offen', () async {
      final bowl = lineOfItem(o, 'huhn-bowl');
      final c = _pay(o, given: 5000);
      await rig.orders.cancel(
        o.id,
        lineId: bowl.id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: rig.chef,
        kitchenOn: false,
      );
      counts = await rig.orderCounts();
      expect(await pay('a', c), const RemoteAnswer.refused(Refusal.changed));
      await expectNothing();
    });

    test('changed mit dueCents: die Summe ist anders', () async {
      expect(
        await pay('a', _pay(o, given: 5000, expect: 2400)),
        const RemoteAnswer.refused(Refusal.changed, {'dueCents': 2470}),
      );
      await expectNothing();
    });

    test('tooLittle', () async {
      expect(
        await pay('a', _pay(o, given: 2469)),
        const RemoteAnswer.refused(Refusal.tooLittle),
      );
      await expectNothing();
    });

    test('payAtRegister: Summe 0', () async {
      final placed = await rig.orders.placeRound(
        orderId: 'tisch-9',
        kind: OrderKind.table,
        number: 9,
        roundId: 'tisch-9-runde-1',
        lines: const Cart.empty().add(leitungswasser),
        staff: rig.ben,
        kitchenOn: false,
        kitchenSkipCategories: const {},
      );
      counts = await rig.orderCounts();
      expect(
        await pay(
          'a',
          _pay(
            placed.order,
            given: 0,
            // Das Handgerät nennt eine Summe über 0 (sonst ist der Auftrag
            // unlesbar); die Kassa rechnet 0.
            expect: 1,
          ),
        ),
        const RemoteAnswer.refused(Refusal.payAtRegister),
      );
      await expectNothing();
    });

    test('counting', () async {
      rig.counting = true;
      expect(
        await pay('a', _pay(o, given: 5000)),
        const RemoteAnswer.refused(Refusal.counting),
      );
      await expectNothing();
    });

    test('notAllowed ohne receipts', () async {
      expect(
        await rig.runner.run(
          'a',
          _pay(o, given: 5000),
          handheldId: 'h1',
          staff: rig.ben,
        ),
        const RemoteAnswer.refused(Refusal.notAllowed),
      );
      await expectNothing();
    });
  });

  test('unbekannte lineId, lineId einer anderen Bestellung, Menge über '
      'offen: changed', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    final other = await tableOrder(rig.orders, number: 3, staff: rig.ben);
    final counts = await rig.orderCounts();
    final cola = lineOfItem(o, 'cola');
    expect(cola.openQuantity, 2);

    for (final units in [
      [const PayUnit(lineId: 'gibt-es-nicht', quantity: 1)],
      [PayUnit(lineId: other.lines.first.id, quantity: 1)],
      [PayUnit(lineId: cola.id, quantity: 3)],
    ]) {
      expect(
        await pay(
          'a-${units.first.lineId}-${units.first.quantity}',
          PayCash(
            orderId: o.id,
            units: units,
            givenCents: 5000,
            expectDueCents: 870,
            receiptId: 'bon-x',
          ),
        ),
        const RemoteAnswer.refused(Refusal.changed),
        reason: '$units',
      );
    }
    expect(await rig.count('receipts'), 0);
    expect(await rig.orderCounts(), counts);
  });

  group('mit Signatur', () {
    setUp(() async => rig.startSignature());

    Future<List<int>> money() async => [
      for (final t in [
        'receipts',
        'receipt_lines',
        'payments',
        'order_payments',
        'rksv_entries',
        'handheld_commands',
      ])
        await rig.count(t),
    ];

    Future<int> counter() async => (await rig.shop.db
            .customSelect('SELECT counter_cents FROM rksv_state')
            .getSingle())
        .read<int>('counter_cents');

    test('finalizeCashSale wirft mitten im Schreiben: Antwort failed, nichts '
        'gespeichert, kein Bon, keine Belegnummer verbraucht; derselbe '
        'Auftrag danach gelingt', () async {
      final o = await tisch5(rig.orders, staff: rig.ben);
      final counts = await rig.orderCounts();
      final before = await money();
      // Die Zahlung des Bons lässt sich nicht schreiben: Bon und Zeilen
      // stehen schon in der Transaktion.
      await rig.shop.db.customStatement(
        'CREATE TEMP TRIGGER kaputt BEFORE INSERT ON payments '
        "BEGIN SELECT RAISE(ABORT, 'Platte voll'); END",
      );
      final c = _pay(o, given: 5000);

      expect(
        await pay('auftrag-1', c),
        const RemoteAnswer.refused(Refusal.failed),
      );
      expect(await money(), before);
      expect(await rig.orderCounts(), counts);
      expect(await counter(), 0);
      expect(rig.remoteSales, isEmpty);

      await rig.shop.db.customStatement('DROP TRIGGER kaputt');
      final a = await pay('auftrag-1', c);
      expect(a.ok, isTrue);
      expect(a.data['number'], 1);
      expect(await rig.count('rksv_entries'), 1);
      expect(await counter(), 2470);
      expect(await rig.payReceipts.journal!.chainIsSound(1), isTrue);
      expect(rig.remoteSales, hasLength(1));
    });

    test('ein Fehler nach dem Schreiben des Bons in run (die Antwort lässt '
        'sich nicht speichern): Bon, Belegnummer, Eintrag im Journal und '
        'Antwort rollen zurück; derselbe Auftrag danach gelingt', () async {
      final o = await tisch5(rig.orders, staff: rig.ben);
      final counts = await rig.orderCounts();
      final before = await money();
      rig.handhelds.failNext = true;
      final c = _pay(o, given: 5000);

      expect(
        await pay('auftrag-1', c),
        const RemoteAnswer.refused(Refusal.failed),
      );
      expect(await money(), before);
      expect(await rig.orderCounts(), counts);
      expect(await counter(), 0);
      expect((await order(tisch5Id)).state, OrderState.open);
      expect(rig.remoteSales, isEmpty);

      final a = await pay('auftrag-1', c);
      expect(a.ok, isTrue);
      expect(a.data['number'], 1);
      final entries = await rig.shop.db
          .customSelect('SELECT position, receipt_id FROM rksv_entries')
          .get();
      expect(
        [for (final e in entries) (e.read<int>('position'), e.read<String>(
          'receipt_id',
        ))],
        [(1, 'bon-1')],
      );
      expect(await rig.payReceipts.journal!.chainIsSound(1), isTrue);
      expect((await order(tisch5Id)).state, OrderState.closed);
    });

    test('die Signatur ist ausgefallen: der Bon entsteht mit dem Vermerk wie '
        'an der Kassa, die Antwort ist ok', () async {
      final o = await tisch5(rig.orders, staff: rig.ben);
      rig.fake.mode = FakeMode.error;

      final a = await pay('auftrag-1', _pay(o, given: 5000));

      expect(a.ok, isTrue);
      final r = await rig.payReceipts.byId('bon-1');
      expect(r.rksv!.damaged, isTrue);
      final state = await rig.shop.db
          .customSelect('SELECT outage_since, outage_reason FROM rksv_state')
          .getSingle();
      expect(state.read<String?>('outage_reason'), 'Die Attrappe signiert '
          'nicht.');
      expect(await counter(), 2470);
      expect((await order(tisch5Id)).state, OrderState.closed);
    });
  });

  test('kein Geschäftstag offen: die Zahlung öffnet den Tag wie an der '
      'Kassa', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    final closed = await rig.shop.days.close(
      countedCents: 5000,
      leftInDrawerCents: 2000,
      staff: rig.chef,
    );
    expect(await rig.shop.days.openDay(), isNull);

    final a = await pay('auftrag-1', _pay(o, given: 2470));

    expect(a.ok, isTrue);
    final day = (await rig.shop.days.openDay())!;
    expect(day.id, isNot(closed.id));
    expect(day.openingFloatCents, 2000);
    expect(day.openedAt, rig.shop.clock.now());
    final r = (await receipts()).single;
    expect(r.businessDayId, day.id);
  });

  test('zwei Aufträge für dieselben Stück hintereinander (zwei Handgeräte): '
      'der erste bucht, der zweite bekommt changed', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    final cola = lineOfItem(o, 'cola');
    final units = [PayUnit(lineId: cola.id, quantity: 2)];

    final results = await Future.wait([
      pay(
        'h1-1',
        _pay(o, units: units, given: 1000, receiptId: 'bon-h1'),
        handheld: 'h1',
      ),
      pay(
        'h2-1',
        _pay(o, units: units, given: 1000, receiptId: 'bon-h2'),
        handheld: 'h2',
        staff: rig.anna,
      ),
    ]);

    expect(results.first.ok, isTrue);
    expect(results.last, const RemoteAnswer.refused(Refusal.changed));
    expect([for (final r in await receipts()) r.id], ['bon-h1']);
    expect(lineOfItem(await order(tisch5Id), 'cola').paidQuantity, 2);
  });

  test('zwei Handgeräte zahlen beide alles: der erste bucht, die Bestellung '
      'ist zu Ende, der zweite bekommt closed', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    expect(
      (await pay('h1-1', _pay(o, given: 5000, receiptId: 'bon-h1'))).ok,
      isTrue,
    );
    expect(
      await pay(
        'h2-1',
        _pay(o, given: 5000, receiptId: 'bon-h2'),
        handheld: 'h2',
      ),
      const RemoteAnswer.refused(Refusal.closed),
    );
    expect(await rig.count('receipts'), 1);
  });

  group('die Kassa kassiert selbst', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(rig.shop.db),
          clockProvider.overrideWithValue(rig.shop.clock),
          receiptRepositoryProvider.overrideWithValue(rig.shop.receipts),
          receiptPrinterProvider.overrideWithValue(FakePrinter()),
        ],
      );
    });
    tearDown(() => container.dispose());

    test('die Kassa kassiert die Stück selbst (SaleService.completeCash), '
        'danach kommt der Auftrag: changed', () async {
      final o = await tisch5(rig.orders, staff: rig.ben);
      final cola = lineOfItem(o, 'cola');
      final c = _pay(
        o,
        units: [PayUnit(lineId: cola.id, quantity: 2)],
        given: 1000,
      );

      await container
          .read(saleServiceProvider)
          .completeCash(
            saleId: 'kassa-1',
            cart: billOf(o, {'cola': 2}),
            givenCents: 1000,
            staff: rig.anna,
          );
      final counts = await rig.orderCounts();

      expect(await pay('a', c), const RemoteAnswer.refused(Refusal.changed));
      expect([for (final r in await receipts()) r.id], ['kassa-1']);
      expect(await rig.orderCounts(), counts);
      expect(rig.remoteSales, isEmpty);
    });

    test('Kassa und Handgerät im selben Augenblick für dieselben Stück: '
        'genau ein Bon; der andere bekommt changed oder an der Kassa '
        '"Die Bestellung hat sich geändert"', () async {
      final o = await tisch5(rig.orders, staff: rig.ben);
      final cola = lineOfItem(o, 'cola');

      final remote = pay(
        'a',
        _pay(o, units: [PayUnit(lineId: cola.id, quantity: 2)], given: 1000),
      );
      Object? registerError;
      final register = container
          .read(saleServiceProvider)
          .completeCash(
            saleId: 'kassa-1',
            cart: billOf(o, {'cola': 2}),
            givenCents: 1000,
            staff: rig.anna,
          )
          .then<Object?>((r) => r, onError: (Object e) => registerError = e);
      final answer = await remote;
      await register;

      final ids = [for (final r in await receipts()) r.id];
      expect(ids, hasLength(1));
      if (ids.single == 'bon-1') {
        expect(answer.ok, isTrue);
        expect(registerError, isA<OrderPaymentConflictException>());
      } else {
        expect(answer, const RemoteAnswer.refused(Refusal.changed));
        expect(registerError, isNull);
      }
      expect(lineOfItem(await order(tisch5Id), 'cola').paidQuantity, 2);
    });
  });

  test('lesender Auftrag: nichts in handheld_commands, zweimal dieselbe '
      'Nummer wird zweimal ausgeführt', () async {
    final o = await tisch5(rig.orders, staff: rig.ben);
    // ReceiptReady liest nur; ausgeführt wird es erst in Aufgabe 6 (bis
    // dahin notAllowed).
    const read = ReceiptReady(receiptId: 'bon-1');
    expect(read.readOnly, isTrue);

    expect(
      await pay('auftrag-1', read),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(await rig.count('handheld_commands'), 0);
    expect(await rig.payRunner.known('auftrag-1'), isNull);

    // Unter derselben Nummer läuft danach ein Auftrag, der schreibt: Die
    // lesende Antwort stand nirgends.
    final paid = await pay('auftrag-1', _pay(o, given: 5000));
    expect(paid.ok, isTrue);
    expect(await rig.count('handheld_commands'), 1);

    // Und der lesende Auftrag sucht nicht nach der gespeicherten Antwort: er
    // läuft noch einmal.
    expect(
      await pay('auftrag-1', read),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(await rig.count('handheld_commands'), 1);
    final stored = await rig.shop.db
        .customSelect(
          'SELECT answer_json FROM handheld_commands WHERE id = ?',
          variables: [Variable.withString('auftrag-1')],
        )
        .get();
    expect(stored, hasLength(1));
    expect(await rig.payRunner.known('auftrag-1'), paid);
  });
}
