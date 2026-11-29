// Stufe 2, Task 20 (Spec 7 "Signatur"): Bons aus einer Bestellung im
// Prüfwerkzeug des Finanzministeriums. Läuft nur, wenn KASSA_RKSV_TOOL auf
// den Ordner des Werkzeugs zeigt (tool/rksv/pruefen.sh); auf GitHub ist es
// nicht da.
//
// Die Bons entstehen über dieselben Wege wie in der App: Runden und Storno
// vor der Rechnung über das OrderRepository, Zahlen über den SaleService mit
// dem Ziel der Bestellung (Cart.forOrder), Storno des Bons über das
// ReceiptRepository. Signiert wird mit der Kette des RksvRig.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/rksv/dep_export.dart';
import 'package:kassa/rksv/rksv_providers.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/orders.dart';
import '../support/pruefwerkzeug.dart';
import '../support/rksv_rig.dart';
import '../support/sales.dart' show applied;

void main() {
  final tool = pruefwerkzeugDir();

  test(
    'Tisch 5 mit zwei Runden, Storno vor der Rechnung, getrennt auf drei Bons '
    '(bar, Karte mit Trinkgeld, Gutschein aus "Sofort kassieren"), ein Bon '
    'storniert und neu bezahlt: besteht das Prüfwerkzeug des '
    'Finanzministeriums',
    () async {
      final rig = await RksvRig.open();
      addTearDown(rig.close);
      final temp = await Directory.systemTemp.createTemp('kassa-rksv-');
      addTearDown(() => temp.delete(recursive: true));
      final terminal = FakeCardTerminal()
        ..next = const CardPaid(txCode: 'TX-tisch-5');
      final app = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(rig.db),
          clockProvider.overrideWithValue(rig.clock),
          rksvJournalProvider.overrideWithValue(rig.journal),
          receiptRepositoryProvider.overrideWithValue(rig.receipts),
          receiptPrinterProvider.overrideWithValue(FakePrinter()),
          kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
          cardTerminalProvider.overrideWithValue(terminal),
        ],
      );
      addTearDown(app.dispose);
      final OrderRepository orders = app.read(orderRepositoryProvider);
      final SaleService sales = app.read(saleServiceProvider);
      Future<Order> stored() async => (await orders.find(tisch5Id))!;

      // Feste Zeiten in der Vergangenheit: Das Prüfwerkzeug vergleicht jeden
      // Bon mit der echten Uhr, ein Bon nach "jetzt" scheitert immer (R11).
      // Eine eigene Kette mit eigener Kassen-ID (die Probe zieht sie neu).
      // Startbeleg am 18.11.2025 19:05:09.
      rig.clock.value = DateTime(2025, 11, 18, 19, 5, 9);
      await rig.service.enableProbe(staff: rig.chef);
      var minute = 0;
      void tick() =>
          rig.clock.value = DateTime(2025, 11, 18, 19, 6 + minute++, 9);

      // Gutschein über 10,00 unter "Sofort kassieren", bar.
      tick();
      final voucherSale = await sales.completeCash(
        saleId: 'gutschein-verkauf',
        cart: const Cart.empty().addVoucherSale(valueCents: 1000),
        givenCents: 1000,
        staff: rig.anna,
      );
      expect(voucherSale.receipt.orderId, isNull);
      final voucher = (await rig.vouchers.soldOn('gutschein-verkauf')).single;

      // Tisch 5, Runde 1: 2 × Cola, Huhn Bowl XXL mit Nudeln.
      tick();
      await orders.placeRound(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        roundId: 'tisch-5-runde-1',
        lines: const Cart.empty()
            .add(cola)
            .add(cola)
            .add(huhnBowl, options: [xxl, nudeln]),
        staff: rig.anna,
        kitchenOn: true,
        kitchenSkipCategories: const {},
      );
      // Runde 2: 2 × Teigtaschen.
      tick();
      await orders.placeRound(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        roundId: 'tisch-5-runde-2',
        lines: const Cart.empty().add(teigtaschen).add(teigtaschen),
        staff: rig.anna,
        kitchenOn: true,
        kitchenSkipCategories: const {},
      );
      // Storno vor der Rechnung: 1 Teigtaschen.
      tick();
      await cancelOne(orders, await stored(), teigtaschen.id, staff: rig.anna);

      // Getrennt, Rechnung A: 1 Cola und 1 Teigtaschen, bar passend.
      tick();
      final billA = billOf(await stored(), {cola.id: 1, teigtaschen.id: 1});
      final a = await sales.completeCash(
        saleId: 'tisch-5-a',
        cart: billA,
        givenCents: billA.totalCents,
        staff: rig.anna,
      );
      // Rechnung B: die Huhn Bowl mit Karte, 1,50 Trinkgeld.
      tick();
      final card = await sales.payByCard(
        paymentId: 'tisch-5-b',
        cart: billOf(await stored(), {huhnBowl.id: 1}),
        staff: rig.anna,
        tipCents: 150,
      );
      expect(card, isA<CardSaleDone>());
      // Rechnung C: der Rest (1 Cola) mit dem Gutschein.
      tick();
      final c = await sales.completeVoucher(
        saleId: 'tisch-5-c',
        cart: billOf(await stored()).applyVoucher(applied(voucher)),
        staff: rig.anna,
      );
      expect((await stored()).state, OrderState.closed);

      // Storno des Bons A: seine Zeilen stehen wieder offen.
      tick();
      await app
          .read(receiptRepositoryProvider)
          .voidReceipt(a.receipt.id, staff: rig.chef);
      expect((await stored()).state, OrderState.open);
      // Neu bezahlt: der Rest bar.
      tick();
      final restBill = billOf(await stored());
      final rest = await sales.completeCash(
        saleId: 'tisch-5-neu',
        cart: restBill,
        givenCents: restBill.totalCents,
        staff: rig.anna,
      );
      expect((await stored()).state, OrderState.closed);

      // Summe, Trinkgeld, Zahlungen und Bestellung der Bons.
      Future<List<Object?>> money(String id) async {
        final r = await rig.receipts.byId(id);
        return [
          r.totalCents,
          r.tipCents,
          r.orderId,
          for (final p in r.payments)
            '${p.kind.name} ${p.amountCents}/${p.tipCents}',
        ];
      }

      expect(await money(voucherSale.receipt.id), [
        1000,
        0,
        null,
        'cash 1000/0',
      ]);
      // Cola 2,90 und 0,25 Pfand, Teigtaschen 6,50, Huhn Bowl XXL mit
      // Nudeln 11,90.
      expect(await money(a.receipt.id), [965, 0, tisch5Id, 'cash 965/0']);
      expect(await money((card as CardSaleDone).sale.receipt.id), [
        1190,
        150,
        tisch5Id,
        'card 1190/150',
      ]);
      expect(await money(c.receipt.id), [315, 0, tisch5Id, 'voucher 315/0']);
      expect(await money(rest.receipt.id), [965, 0, tisch5Id, 'cash 965/0']);

      expect(await rig.entryKinds(), [
        'start',
        'sale',
        'sale',
        'sale',
        'sale',
        'voided',
        'sale',
      ]);
      await rig.verifyChain(1);
      final entries = await rig.entries(1);

      expect(
        await rig.service.exportProtocol(ExportRange.all, now: rig.clock.now()),
        ExportOutcome.saved,
      );
      final dep = File('${temp.path}/dep-export.json')
        ..writeAsStringSync(rig.saver.lastText);
      final crypto = File('${temp.path}/cryptographicMaterialContainer.json')
        ..writeAsStringSync(await cryptographicMaterialContainer(rig, 1));
      final problems = await checkWithPruefwerkzeug(
        tool!,
        dep: dep,
        crypto: crypto,
        entryCount: entries.length,
        workDir: temp,
      );
      expect(problems, isEmpty, reason: problems.join('\n\n'));
    },
    skip: tool == null
        ? 'Prüfwerkzeug nicht da: KASSA_RKSV_TOOL zeigt auf keinen Ordner.'
        : null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
