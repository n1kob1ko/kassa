// Stufe 4b-2a, Task 7: "Meine Abrechnung" für das Handgerät (Spec 5.3). Die
// Kassa rechnet sie für die angemeldete Person mit SettlementRepository wie
// im Blatt der Kassa; "Drucken" druckt denselben Ausdruck. Eine fremde
// Abrechnung kann ein Handgerät nicht verlangen. Während die Lade gezählt
// wird, gehen Abrechnung und Druck weiter: gesperrt ist nur payCash.

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/settlement_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/staff_settlement.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart' show setUpPrinter;
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import 'runner_rig.dart';

/// Die Zahlen, die die Antwort auf `settlement` für [s] trägt.
Map<String, dynamic> _numbers(StaffSettlement s, {required bool tip}) => {
  'staffName': s.staffName,
  'receiptCount': s.receiptCount,
  'cashCents': s.cashCents,
  'cardCents': s.cardCents,
  'voucherCents': s.voucherCents,
  'cardTipCents': s.cardTipCents,
  'voidCount': s.voidCount,
  'voidedCents': s.voidedCents,
  'openCount': s.openCount,
  'openCents': s.openCents,
  'tipPayoutCash': tip,
};

/// Wie [RunnerRig.payRunner], dazu mit [settlements] und [printSettlement].
CommandRunner _runner(
  RunnerRig rig, {
  SettlementRepository? settlements,
  void Function(Staff staff)? printSettlement,
}) => CommandRunner(
  db: rig.shop.db,
  orders: rig.orders,
  settings: rig.settings,
  catalog: rig.shop.catalogRepo,
  soldOut: rig.soldOut,
  staff: rig.shop.staffRepo,
  slips: rig.slips,
  handhelds: rig.handhelds,
  clock: rig.shop.clock,
  menuStamp: (_) => rig.stamp,
  printKitchen: (orderId, seq) => rig.kitchen.add((orderId, seq)),
  printSlip: rig.slipPrints.add,
  printInterim: (orderId, staff, handheldId) =>
      rig.interims.add((orderId, staff.id, handheldId)),
  receipts: rig.payReceipts,
  countingDrawer: () => rig.counting,
  outputRemoteSale: rig.remoteSales.add,
  settlements: settlements,
  printSettlement: printSettlement,
);

/// Ein Barverkauf an der Kassa selbst: eine Cola für [staff].
Future<void> _sellCola(RunnerRig rig, String id, Staff staff) async {
  final cart = const Cart.empty().add(cola);
  await rig.shop.receipts.finalizeCashSale(
    saleId: id,
    cart: cart,
    givenCents: cart.totalCents,
    staff: staff,
  );
}

/// Alles Offene von [order], bar mit [given], als Bon [receiptId].
PayCash _payAll(Order order, {required int given, required String receiptId}) =>
    PayCash(
      orderId: order.id,
      units: [
        for (final l in order.openLines)
          PayUnit(lineId: l.id, quantity: l.openQuantity),
      ],
      givenCents: given,
      expectDueCents: order.openCents,
      receiptId: receiptId,
    );

void main() {
  group('Runner', () {
    late RunnerRig rig;
    late SettlementRepository settlements;

    setUp(() async {
      rig = await RunnerRig.open();
      settlements = SettlementRepository(rig.shop.db);
    });
    tearDown(() => rig.close());

    Future<int> storedOf(String kind) async => (await rig.shop.db
            .customSelect(
              'SELECT COUNT(*) AS c FROM handheld_commands WHERE kind = ?',
              variables: [Variable(kind)],
            )
            .getSingle())
        .read<int>('c');

    test('settlement: die Zahlen sind die von SettlementRepository.of für die '
        'Person des Auftrags, auch nach einer Zahlung vom Handgerät (Bar '
        'steigt um die Summe, nicht um Gegeben)', () async {
      final runner = _runner(rig, settlements: settlements);
      final anna = rig.anna;
      await _sellCola(rig, 'kassa-1', anna);
      final order = await tableOrder(rig.orders, number: 3, staff: anna);
      expect(order.openCents, greaterThan(0));

      final first = await runner.run(
        'abrechnung-1',
        const GetSettlement(),
        handheldId: 'h1',
        staff: anna,
      );
      expect(first.ok, isTrue, reason: '$first');
      final before = await settlements.of(anna.id, name: anna.name);
      expect(first.data, _numbers(before, tip: false));
      expect(before.receiptCount, 1);
      expect(before.openCount, 1);
      expect(before.openCents, order.openCents);

      // Das Handgerät kassiert den Tisch bar, mit mehr als der Summe.
      const given = 5000;
      expect(given, greaterThan(order.openCents));
      final paid = await runner.run(
        'zahlung-1',
        _payAll(order, given: given, receiptId: 'hh-bon-1'),
        handheldId: 'h1',
        staff: anna,
      );
      expect(paid.ok, isTrue, reason: '$paid');

      // Dieselbe Nummer noch einmal: lesend, also neu gerechnet.
      final second = await runner.run(
        'abrechnung-1',
        const GetSettlement(),
        handheldId: 'h1',
        staff: anna,
      );
      expect(second.ok, isTrue, reason: '$second');
      final after = await settlements.of(anna.id, name: anna.name);
      expect(second.data, _numbers(after, tip: false));
      expect(second.data['cashCents'], before.cashCents + order.openCents);
      expect(second.data['receiptCount'], 2);
      expect(second.data['openCount'], 0);
      expect(second.data['openCents'], 0);
      // Weder gespeichert noch gesucht.
      expect(await storedOf('settlement'), 0);
      expect(await rig.handhelds.answerOf('abrechnung-1'), isNull);

      // "Trinkgeld über Karte wird bar ausbezahlt" kommt aus den
      // Einstellungen.
      await rig.configure((s) => s.copyWith(tipPayoutCash: true));
      final third = await runner.run(
        'abrechnung-2',
        const GetSettlement(),
        handheldId: 'h1',
        staff: anna,
      );
      expect(third.data, _numbers(after, tip: true));
    });

    test('settlement nennt nie die Zahlen einer anderen Person: der Auftrag '
        'hat kein Feld dafür, und die Antwort gilt für staff', () async {
      final runner = _runner(rig, settlements: settlements);
      expect(const GetSettlement().toJson(), {'kind': 'settlement'});
      // Ein Feld für eine andere Person fällt beim Lesen weg.
      final parsed = RemoteCommand.fromJson({
        'kind': 'settlement',
        'staffId': rig.ben.id,
        'staffName': rig.ben.name,
      });
      expect(parsed, const GetSettlement());
      expect(parsed.toJson(), {'kind': 'settlement'});

      await _sellCola(rig, 'kassa-ben', rig.ben);
      final forAnna = await runner.run(
        'abrechnung-anna',
        parsed,
        handheldId: 'h1',
        staff: rig.anna,
      );
      expect(forAnna.ok, isTrue, reason: '$forAnna');
      expect(forAnna.data['staffName'], rig.anna.name);
      expect(forAnna.data['receiptCount'], 0);
      expect(forAnna.data['cashCents'], 0);
      expect(
        forAnna.data,
        _numbers(
          await settlements.of(rig.anna.id, name: rig.anna.name),
          tip: false,
        ),
      );

      final forBen = await runner.run(
        'abrechnung-ben',
        const GetSettlement(),
        handheldId: 'h2',
        staff: rig.ben,
      );
      expect(forBen.data['staffName'], rig.ben.name);
      expect(forBen.data['receiptCount'], 1);
      expect(forBen.data['cashCents'], const Cart.empty().add(cola).totalCents);
    });

    test('printSettlement: einmal je Auftrag, nach der Transaktion, für die '
        'Person des Auftrags; ohne Drucker noPrinter; ohne Verdrahtung '
        'notAllowed', () async {
      final printed = <Staff>[];
      final runner = _runner(
        rig,
        settlements: settlements,
        printSettlement: printed.add,
      );
      Future<RemoteAnswer> print(String id) => runner.run(
        id,
        const PrintSettlement(),
        handheldId: 'h1',
        staff: rig.anna,
      );

      expect((await rig.settings.current()).printerKind, PrinterKind.none);
      final none = await print('druck-0');
      expect(none.refusal, Refusal.noPrinter);
      expect(printed, isEmpty);

      await rig.configure(
        (s) => s.copyWith(
          printerKind: PrinterKind.network,
          printerAddress: '192.0.2.50',
        ),
      );
      final ok = await print('druck-1');
      expect(ok.ok, isTrue, reason: '$ok');
      expect([for (final s in printed) s.id], [rig.anna.id]);
      // Derselbe Auftrag noch einmal: dieselbe Antwort, kein zweiter Druck.
      final again = await print('druck-1');
      expect(again.toJson(), ok.toJson());
      expect(printed, hasLength(1));
      expect(await storedOf('printSettlement'), 2);

      // Ohne Verdrahtung führt die Kassa beide Aufträge nicht aus.
      final bare = _runner(rig);
      expect(
        (await bare.run(
          'abrechnung-x',
          const GetSettlement(),
          handheldId: 'h1',
          staff: rig.anna,
        )).refusal,
        Refusal.notAllowed,
      );
      expect(
        (await bare.run(
          'druck-x',
          const PrintSettlement(),
          handheldId: 'h1',
          staff: rig.anna,
        )).refusal,
        Refusal.notAllowed,
      );
    });

    test('während die Lade gezählt wird: payCash bekommt counting und bucht '
        'nichts; Abrechnung, ihr Druck, Bestellen und Zwischenrechnung gehen '
        'weiter', () async {
      final printed = <Staff>[];
      final runner = _runner(
        rig,
        settlements: settlements,
        printSettlement: printed.add,
      );
      await rig.configure(
        (s) => s.copyWith(
          printerKind: PrinterKind.network,
          printerAddress: '192.0.2.50',
        ),
      );
      final order = await tableOrder(rig.orders, number: 4, staff: rig.anna);
      rig.counting = true;
      final receiptsBefore = await rig.count('receipts');

      final pay = await runner.run(
        'zahlung-z',
        _payAll(order, given: order.openCents, receiptId: 'hh-bon-z'),
        handheldId: 'h1',
        staff: rig.anna,
      );
      expect(pay.refusal, Refusal.counting);
      expect(await rig.count('receipts'), receiptsBefore);
      expect((await rig.orders.find(order.id))!.openCents, order.openCents);

      final s = await runner.run(
        'abrechnung-z',
        const GetSettlement(),
        handheldId: 'h1',
        staff: rig.anna,
      );
      expect(s.ok, isTrue, reason: '$s');
      final p = await runner.run(
        'druck-z',
        const PrintSettlement(),
        handheldId: 'h1',
        staff: rig.anna,
      );
      expect(p.ok, isTrue, reason: '$p');
      expect(printed, hasLength(1));
      final interim = await runner.run(
        'zwischen-z',
        PrintInterim(orderId: order.id),
        handheldId: 'h1',
        staff: rig.anna,
      );
      expect(interim.ok, isTrue, reason: '$interim');
      final round = await runner.run(
        'runde-z',
        PlaceRound(
          place: const TablePlace(4),
          lines: const [RemoteLine(lineId: 'z-1', itemId: 'cola', quantity: 1)],
          menuStamp: rig.stamp,
        ),
        handheldId: 'h1',
        staff: rig.anna,
      );
      expect(round.ok, isTrue, reason: '$round');
    });
  });

  testWidgets('printSettlement: derselbe Ausdruck (Bytes) wie "Drucken" an '
      'der Kassa für diese Person; ohne Drucker noPrinter', (t) async {
    await pumpRestaurant(t);
    await setUpPrinter(t);
    final anna = await staffOf(t);
    final c = containerOf(t);
    final cart = const Cart.empty().add(cola);
    await c
        .read(receiptRepositoryProvider)
        .finalizeCashSale(
          saleId: 'a1',
          cart: cart,
          givenCents: cart.totalCents,
          staff: anna,
        );
    await tableOrder(ordersOf(t), number: 4, staff: anna);
    await t.pumpAndSettle();

    // "Drucken" im Blatt "Meine Abrechnung" an der Kassa.
    await t.tap(find.byKey(const Key('tab-Bons')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('bons-my-settlement')));
    await t.tap(find.byKey(const Key('bons-my-settlement')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settlement-print')));
    await t.pumpAndSettle();
    final p = printerOf(t);
    expect(p.rasters, hasLength(1));

    // Derselbe Ausdruck über den Auftrag des Handgeräts.
    c.listen(commandRunnerProvider, (_, _) {});
    final runner = c.read(commandRunnerProvider);
    final answer = await runner.run(
      'druck-1',
      const PrintSettlement(),
      handheldId: 'h1',
      staff: anna,
    );
    expect(answer.ok, isTrue, reason: '$answer');
    await t.pumpAndSettle();
    expect(p.rasters, hasLength(2));
    expect(p.rasters[1], p.rasters[0]);
    expect(p.printed, isEmpty);
    expect(p.drawerOpened, 0);

    // Ohne Drucker: noPrinter, kein Druck.
    await setSettings(t, (s) => s.copyWith(printerKind: PrinterKind.none));
    final none = await runner.run(
      'druck-2',
      const PrintSettlement(),
      handheldId: 'h1',
      staff: anna,
    );
    expect(none.refusal, Refusal.noPrinter);
    await t.pumpAndSettle();
    expect(p.rasters, hasLength(2));
    expect(t.takeException(), isNull);
  });
}
