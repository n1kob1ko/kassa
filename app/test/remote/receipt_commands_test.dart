// Stufe 4b-2a, Task 6: die Aufträge zum Beleg eines Bons vom Handgerät
// (Spec 5.3 "Beleg", "Ohne Bondrucker", 5.1 "Bezahlt"): "Bon drucken" und
// "Code gezeigt" nur für einen Bon, den dieses Handgerät kassiert hat;
// "Hat der Server den Bon?" liest nur.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app_sync_providers.dart' show hasServerProvider;
import 'package:kassa/core/app_language.dart' show ReceiptMode;
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';

import '../support/fake_devices.dart';
import '../support/orders.dart';
import 'runner_rig.dart';

/// Alles Offene von [order] bar, passend.
PayCash _payAll(Order order, String receiptId) => PayCash(
  orderId: order.id,
  units: [
    for (final l in order.openLines)
      PayUnit(lineId: l.id, quantity: l.openQuantity),
  ],
  givenCents: order.openCents,
  expectDueCents: order.openCents,
  receiptId: receiptId,
);

void main() {
  late RunnerRig rig;

  setUp(() async {
    rig = await RunnerRig.open();
    await rig.configure(
      (s) => s.copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.0.2.50',
      ),
    );
  });
  tearDown(() => rig.close());

  Future<RemoteAnswer> run(
    String id,
    RemoteCommand c, {
    String handheld = 'h1',
  }) => rig.receiptRunner.run(id, c, handheldId: handheld, staff: rig.ben);

  /// Tisch [table] bar kassiert vom Handgerät [handheld], Bon [receiptId].
  Future<void> paid(
    int table,
    String receiptId, {
    String handheld = 'h1',
  }) async {
    final o = await tableOrder(rig.orders, number: table, staff: rig.ben);
    final a = await run(
      'zahlung-$receiptId',
      _payAll(o, receiptId),
      handheld: handheld,
    );
    expect(a.ok, isTrue, reason: '$a');
  }

  test('printReceipt für den eigenen Bon: ok, printRemote einmal; für den '
      'Bon eines anderen Handgeräts oder der Kassa: notAllowed', () async {
    await paid(1, 'bon-h1');
    await paid(2, 'bon-h2', handheld: 'h2');
    // Ein Bon der Kassa selbst.
    final own = await tableOrder(rig.orders, number: 3, staff: rig.ben);
    await rig.payReceipts.finalizeCashSale(
      saleId: 'bon-kassa',
      cart: billOf(own),
      givenCents: own.openCents,
      staff: rig.anna,
    );
    final commands = await rig.count('handheld_commands');

    expect(
      await run('druck-1', const PrintReceipt(receiptId: 'bon-h1')),
      const RemoteAnswer.ok(),
    );
    expect([for (final r in rig.remotePrints) r.id], ['bon-h1']);
    expect(rig.remotePrints.single.number, 1);
    // Derselbe Auftrag noch einmal: dieselbe Antwort, kein zweiter Druck.
    expect(
      await run('druck-1', const PrintReceipt(receiptId: 'bon-h1')),
      const RemoteAnswer.ok(),
    );
    expect(rig.remotePrints, hasLength(1));
    expect(await rig.count('handheld_commands'), commands + 1);

    for (final id in ['bon-h2', 'bon-kassa', 'gibt-es-nicht']) {
      expect(
        await run('druck-$id', PrintReceipt(receiptId: id)),
        const RemoteAnswer.refused(Refusal.notAllowed),
        reason: id,
      );
    }
    // Das andere Handgerät darf seinen eigenen Bon drucken, nicht den von h1.
    expect(
      await run(
        'druck-h2-a',
        const PrintReceipt(receiptId: 'bon-h1'),
        handheld: 'h2',
      ),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(
      await run(
        'druck-h2-b',
        const PrintReceipt(receiptId: 'bon-h2'),
        handheld: 'h2',
      ),
      const RemoteAnswer.ok(),
    );
    expect([for (final r in rig.remotePrints) r.id], ['bon-h1', 'bon-h2']);
    expect(rig.remoteShownIds, isEmpty);
  });

  test('payCash mit der receiptId eines Bons von Handgerät A, von Handgerät B '
      'geschickt (gleiche Bestellung, gleiche Summe): changed; B kann den Bon '
      'danach nicht drucken', () async {
    final o = await tableOrder(rig.orders, number: 1, staff: rig.ben);
    final c = _payAll(o, 'bon-a');
    final a = await run('zahlung-a', c);
    expect(a.ok, isTrue);
    final commands = await rig.count('handheld_commands');

    expect(
      await run('zahlung-b', c, handheld: 'h2'),
      const RemoteAnswer.refused(Refusal.changed),
    );
    // Gemerkt ist nur die Absage.
    expect(
      await rig.receiptRunner.known('zahlung-b'),
      const RemoteAnswer.refused(Refusal.changed),
    );
    expect(await rig.count('handheld_commands'), commands + 1);
    expect(await rig.count('receipts'), 1);
    expect([for (final r in rig.remoteSales) r.id], ['bon-a']);

    expect(
      await run(
        'druck-b',
        const PrintReceipt(receiptId: 'bon-a'),
        handheld: 'h2',
      ),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(
      await run(
        'code-b',
        const ReceiptShown(receiptId: 'bon-a'),
        handheld: 'h2',
      ),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(rig.remotePrints, isEmpty);
    expect(rig.remoteShownIds, isEmpty);

    // Handgerät A selbst bekommt unter neuer Nummer weiter seinen Bon.
    expect(await run('zahlung-a-2', c), a);
    expect(rig.remoteSales, hasLength(1));
  });

  test('payCash mit der receiptId eines Bons, den die Kassa selbst kassiert '
      'hat: changed', () async {
    final o = await tableOrder(rig.orders, number: 1, staff: rig.ben);
    final c = _payAll(o, 'bon-kassa');
    await rig.payReceipts.finalizeCashSale(
      saleId: 'bon-kassa',
      cart: billOf(o),
      givenCents: o.openCents,
      staff: rig.anna,
    );
    final commands = await rig.count('handheld_commands');

    expect(
      await run('zahlung-1', c),
      const RemoteAnswer.refused(Refusal.changed),
    );
    expect(await rig.count('handheld_commands'), commands + 1);
    expect(await rig.count('receipts'), 1);
    expect(rig.remoteSales, isEmpty);
    expect(
      await run('druck-1', const PrintReceipt(receiptId: 'bon-kassa')),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
  });

  test('printReceipt ohne Bondrucker: noPrinter, nichts gerufen', () async {
    await paid(1, 'bon-h1');
    await rig.configure((s) => s.copyWith(printerKind: PrinterKind.none));
    expect(
      await run('druck-1', const PrintReceipt(receiptId: 'bon-h1')),
      const RemoteAnswer.refused(Refusal.noPrinter),
    );
    expect(rig.remotePrints, isEmpty);
    // Ein fremder Bon bleibt notAllowed, auch ohne Drucker.
    expect(
      await run(
        'druck-2',
        const PrintReceipt(receiptId: 'bon-h1'),
        handheld: 'h2',
      ),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
  });

  test('printReceipt und receiptShown nur an diesem oder dem vorigen '
      'Geschäftstag', () async {
    final start = rig.shop.clock.value;
    await paid(1, 'bon-tag-1');
    rig.shop.clock.value = start.add(const Duration(hours: 1));
    await rig.shop.days.close(
      countedCents: 0,
      leftInDrawerCents: 0,
      staff: rig.chef,
    );
    rig.shop.clock.value = start.add(const Duration(hours: 2));
    await paid(2, 'bon-tag-2');
    rig.shop.clock.value = start.add(const Duration(hours: 3));
    await rig.shop.days.close(
      countedCents: 0,
      leftInDrawerCents: 0,
      staff: rig.chef,
    );
    rig.shop.clock.value = start.add(const Duration(hours: 4));
    await paid(3, 'bon-tag-3');
    // Die Antwort zum Bon von Tag 1 steht noch (der Tagesabschluss löscht
    // erst, was vor dem vorigen Tag liegt), aber Tag 1 ist vorgestern.
    expect(await rig.handhelds.answerOf('zahlung-bon-tag-1'), isNotNull);

    expect(
      await run('druck-1', const PrintReceipt(receiptId: 'bon-tag-1')),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(
      await run('code-1', const ReceiptShown(receiptId: 'bon-tag-1')),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(
      await run('druck-2', const PrintReceipt(receiptId: 'bon-tag-2')),
      const RemoteAnswer.ok(),
    );
    expect(
      await run('druck-3', const PrintReceipt(receiptId: 'bon-tag-3')),
      const RemoteAnswer.ok(),
    );
    expect([for (final r in rig.remotePrints) r.id], [
      'bon-tag-2',
      'bon-tag-3',
    ]);
    expect(rig.remoteShownIds, isEmpty);
  });

  test('receiptShown für den eigenen Bon: remoteShown gerufen; für einen '
      'fremden: notAllowed', () async {
    await paid(1, 'bon-h1');
    await paid(2, 'bon-h2', handheld: 'h2');
    final commands = await rig.count('handheld_commands');

    expect(
      await run('code-1', const ReceiptShown(receiptId: 'bon-h1')),
      const RemoteAnswer.ok(),
    );
    expect(rig.remoteShownIds, ['bon-h1']);
    expect(await rig.count('handheld_commands'), commands + 1);
    // Derselbe Auftrag noch einmal: gemerkte Antwort, nicht noch einmal.
    expect(
      await run('code-1', const ReceiptShown(receiptId: 'bon-h1')),
      const RemoteAnswer.ok(),
    );
    expect(rig.remoteShownIds, ['bon-h1']);

    for (final id in ['bon-h2', 'gibt-es-nicht']) {
      expect(
        await run('code-$id', ReceiptShown(receiptId: id)),
        const RemoteAnswer.refused(Refusal.notAllowed),
        reason: id,
      );
    }
    expect(rig.remoteShownIds, ['bon-h1']);
    expect(rig.remotePrints, isEmpty);
  });

  test('receiptReady: false, solange der Server den Bon nicht hat, dann '
      'true; ohne Bondrucker sofort true; nichts wird gemerkt', () async {
    await paid(1, 'bon-h1');
    final commands = await rig.count('handheld_commands');
    const ask = ReceiptReady(receiptId: 'bon-h1');

    expect(await run('frage-1', ask), const RemoteAnswer.ok({'ready': false}));
    expect(await rig.count('handheld_commands'), commands);
    expect(await rig.receiptRunner.known('frage-1'), isNull);

    // Zweimal dieselbe Nummer wird zweimal ausgeführt: der zweite Aufruf
    // sieht den neuen Stand.
    rig.sentReceipts.add('bon-h1');
    expect(await run('frage-1', ask), const RemoteAnswer.ok({'ready': true}));
    expect(await rig.count('handheld_commands'), commands);
    expect(await rig.receiptRunner.known('frage-1'), isNull);

    // Ohne Bondrucker steht der Code an der Kassa sofort da: hier auch.
    rig.sentReceipts.clear();
    await rig.configure((s) => s.copyWith(printerKind: PrinterKind.none));
    expect(await run('frage-2', ask), const RemoteAnswer.ok({'ready': true}));
    expect(await rig.count('handheld_commands'), commands);
    expect(rig.remotePrints, isEmpty);
    expect(rig.remoteShownIds, isEmpty);
  });

  test('ohne die neuen Teile (payRunner): die Aufträge zum Beleg bleiben '
      'notAllowed', () async {
    final o = await tableOrder(rig.orders, number: 1, staff: rig.ben);
    final a = await rig.payRunner.run(
      'zahlung-1',
      _payAll(o, 'bon-h1'),
      handheldId: 'h1',
      staff: rig.ben,
    );
    expect(a.ok, isTrue);
    for (final c in const <RemoteCommand>[
      PrintReceipt(receiptId: 'bon-h1'),
      ReceiptShown(receiptId: 'bon-h1'),
      ReceiptReady(receiptId: 'bon-h1'),
    ]) {
      expect(
        await rig.payRunner.run(
          'auftrag-${c.kind}',
          c,
          handheldId: 'h1',
          staff: rig.ben,
        ),
        const RemoteAnswer.refused(Refusal.notAllowed),
        reason: c.kind,
      );
    }
  });

  group('der Runner der Kassa (commandRunnerProvider)', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(rig.shop.db),
          clockProvider.overrideWithValue(rig.shop.clock),
          receiptRepositoryProvider.overrideWithValue(rig.shop.receipts),
          receiptPrinterProvider.overrideWithValue(FakePrinter()),
          hasServerProvider.overrideWithValue(true),
        ],
      );
      container.listen(commandRunnerProvider, (_, _) {});
    });
    tearDown(() => container.dispose());

    test('payCash: die Antwort trägt mode, printing, printer aus dem Plan', () async {
      final runner = container.read(commandRunnerProvider);
      final cases = <(ReceiptMode, PrinterKind, bool, Map<String, Object>)>[
        // Nicht gekoppelt: wie "Immer drucken".
        (
          ReceiptMode.digitalOnRequest,
          PrinterKind.network,
          false,
          {'mode': 'alwaysPrint', 'printing': true, 'printer': true},
        ),
        (
          ReceiptMode.alwaysPrint,
          PrinterKind.none,
          false,
          {'mode': 'alwaysPrint', 'printing': false, 'printer': false},
        ),
        (
          ReceiptMode.alwaysPrint,
          PrinterKind.network,
          true,
          {'mode': 'alwaysPrint', 'printing': true, 'printer': true},
        ),
        (
          ReceiptMode.printAndDigital,
          PrinterKind.network,
          true,
          {'mode': 'printAndDigital', 'printing': true, 'printer': true},
        ),
        (
          ReceiptMode.digitalOnRequest,
          PrinterKind.network,
          true,
          {'mode': 'digitalOnRequest', 'printing': false, 'printer': true},
        ),
        (
          ReceiptMode.digitalOnRequest,
          PrinterKind.none,
          true,
          {'mode': 'digitalOnRequest', 'printing': false, 'printer': false},
        ),
      ];
      var table = 0;
      for (final (mode, kind, paired, expected) in cases) {
        table++;
        if (paired) {
          await container
              .read(syncStateRepositoryProvider)
              .saveRegister(
                registerId: 'kassa-1',
                registerName: 'Kassa 1',
                businessId: 'betrieb-1',
              );
        }
        await rig.configure(
          (s) => s.copyWith(
            receiptMode: mode,
            printerKind: kind,
            printerAddress: '192.0.2.50',
          ),
        );
        final o = await tableOrder(rig.orders, number: table, staff: rig.ben);
        final a = await runner.run(
          'zahlung-$table',
          _payAll(o, 'bon-$table'),
          handheldId: 'h1',
          staff: rig.ben,
        );
        final reason = '$mode $kind gekoppelt: $paired';
        expect(a.ok, isTrue, reason: reason);
        expect(
          {for (final k in expected.keys) k: a.data[k]},
          expected,
          reason: reason,
        );
        expect(a.data['receiptId'], 'bon-$table');
        // Gemerkt wird dieselbe Antwort.
        expect(await runner.known('zahlung-$table'), a, reason: reason);
      }
      final receipts = await rig.count('receipts');
      expect(receipts, cases.length);
      expect(
        (await rig.shop.receipts.find('bon-1'))!.kind,
        ReceiptKind.sale,
      );
    });
  });
}
