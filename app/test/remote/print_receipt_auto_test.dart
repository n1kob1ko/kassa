// Stufe 4b-2a, Fixwelle (Spec 11.3 Punkt 17): Verlangt das Handgerät den
// Druck von selbst (der Code kam nicht), trägt `PrintReceipt` das Feld
// `auto`, und die Kassa nimmt dafür einen eigenen Weg (sie druckt dann
// keinen zweiten Zettel, wenn für den Bon schon ein Beleg festgehalten ist).
// "Bon drucken" getippt bleibt, wie es war.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';

import '../support/orders.dart';
import 'runner_rig.dart';

void main() {
  test('PrintReceipt: auto nur im JSON, wenn gesetzt; liest sich zurück', () {
    const plain = PrintReceipt(receiptId: 'bon-1');
    const auto = PrintReceipt(receiptId: 'bon-1', auto: true);
    expect(plain.auto, isFalse);
    expect(plain.toJson(), {'kind': 'printReceipt', 'receiptId': 'bon-1'});
    expect(auto.toJson(), {
      'kind': 'printReceipt',
      'receiptId': 'bon-1',
      'auto': true,
    });
    final back = RemoteCommand.fromJson(auto.toJson());
    expect(back, isA<PrintReceipt>());
    expect((back as PrintReceipt).auto, isTrue);
    expect(
      (RemoteCommand.fromJson(plain.toJson()) as PrintReceipt).auto,
      isFalse,
    );
    expect(
      () => RemoteCommand.fromJson({
        'kind': 'printReceipt',
        'receiptId': 'bon-1',
        'auto': 'ja',
      }),
      throwsFormatException,
    );
  });

  test('der Runner: auto geht an printRemoteAuto, getippt an printRemote',
      () async {
    final rig = await RunnerRig.open();
    addTearDown(rig.close);
    await rig.configure(
      (s) => s.copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.0.2.50',
      ),
    );
    final typed = <String>[];
    final auto = <String>[];
    final runner = CommandRunner(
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
      printKitchen: (_, _) {},
      printSlip: (_) {},
      printInterim: (_, _, _) {},
      receipts: rig.payReceipts,
      outputRemoteSale: (_) {},
      printRemote: (Receipt r) => typed.add(r.id),
      printRemoteAuto: (Receipt r) => auto.add(r.id),
    );
    final o = await tableOrder(rig.orders, number: 1, staff: rig.ben);
    final paid = await runner.run(
      'zahlung-1',
      PayCash(
        orderId: o.id,
        units: [
          for (final l in o.openLines)
            PayUnit(lineId: l.id, quantity: l.openQuantity),
        ],
        givenCents: o.openCents,
        expectDueCents: o.openCents,
        receiptId: 'bon-1',
      ),
      handheldId: 'h1',
      staff: rig.ben,
    );
    expect(paid.ok, isTrue, reason: '$paid');

    expect(
      await runner.run(
        'druck-auto',
        const PrintReceipt(receiptId: 'bon-1', auto: true),
        handheldId: 'h1',
        staff: rig.ben,
      ),
      const RemoteAnswer.ok(),
    );
    expect(auto, ['bon-1']);
    expect(typed, isEmpty);
    expect(
      await runner.run(
        'druck-getippt',
        const PrintReceipt(receiptId: 'bon-1'),
        handheldId: 'h1',
        staff: rig.ben,
      ),
      const RemoteAnswer.ok(),
    );
    expect(typed, ['bon-1']);
    expect(auto, ['bon-1']);
    // Ein fremder Bon bleibt notAllowed, auch mit auto.
    expect(
      await runner.run(
        'druck-fremd',
        const PrintReceipt(receiptId: 'bon-1', auto: true),
        handheldId: 'h2',
        staff: rig.ben,
      ),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(auto, ['bon-1']);
  });

  test('ohne printRemoteAuto geht auch auto an printRemote', () async {
    final rig = await RunnerRig.open();
    addTearDown(rig.close);
    await rig.configure(
      (s) => s.copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.0.2.50',
      ),
    );
    final o = await tableOrder(rig.orders, number: 1, staff: rig.ben);
    final paid = await rig.receiptRunner.run(
      'zahlung-1',
      PayCash(
        orderId: o.id,
        units: [
          for (final l in o.openLines)
            PayUnit(lineId: l.id, quantity: l.openQuantity),
        ],
        givenCents: o.openCents,
        expectDueCents: o.openCents,
        receiptId: 'bon-1',
      ),
      handheldId: 'h1',
      staff: rig.ben,
    );
    expect(paid.ok, isTrue);
    expect(
      await rig.receiptRunner.run(
        'druck-auto',
        const PrintReceipt(receiptId: 'bon-1', auto: true),
        handheldId: 'h1',
        staff: rig.ben,
      ),
      const RemoteAnswer.ok(),
    );
    expect([for (final r in rig.remotePrints) r.id], ['bon-1']);
  });
}
