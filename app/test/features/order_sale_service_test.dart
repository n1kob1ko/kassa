import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/card_payment_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/orders.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late FakePrinter printer;
  late FakeKitchenService kitchen;
  late FakeCardTerminal terminal;
  late ProviderContainer container;
  late SaleService service;
  late OrderRepository orders;
  late CardPaymentRepository cards;

  setUp(() async {
    shop = await TestShop.open();
    printer = FakePrinter();
    kitchen = FakeKitchenService();
    terminal = FakeCardTerminal();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        receiptPrinterProvider.overrideWithValue(printer),
        kitchenServiceProvider.overrideWithValue(kitchen),
        cardTerminalProvider.overrideWithValue(terminal),
      ],
    );
    final settings = container.read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.168.0.50',
        cashDrawerEnabled: true,
        kitchenMode: KitchenMode.receiptPrinter,
      ),
    );
    service = container.read(saleServiceProvider);
    orders = container.read(orderRepositoryProvider);
    cards = container.read(cardPaymentRepositoryProvider);
  });
  tearDown(() async {
    container.dispose();
    await shop.close();
  });

  Future<Order> order() async => (await orders.find(tisch5Id))!;

  /// Legt [cart] (den Sofort-Bon aus den Beispielen) auf die Kassa und
  /// wartet, bis der Entwurf geschrieben ist.
  Future<void> putOnRegister() async {
    final register = container.read(cartProvider.notifier);
    for (final l in cart.lines) {
      for (var i = 0; i < l.quantity; i++) {
        register.add(l.item, options: l.options);
      }
    }
    for (var i = 0; i < 100; i++) {
      if (await container.read(settingsRepositoryProvider).readDraft() !=
          null) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Der Entwurf kam nicht an');
  }

  /// Der Sofort-Bon: was auf der Kassa liegt und was im Entwurf steht.
  Future<(String, String?)> register() async => (
    jsonEncode(container.read(cartProvider).toJson()),
    await container.read(settingsRepositoryProvider).readDraft(),
  );

  Future<CardSaleOutcome> payCard(String id, Cart bill) =>
      service.payByCard(paymentId: id, cart: bill, staff: shop.anna);

  test('payByCard für Tisch 5, Terminal bestätigt: Bon mit Karte, Küche '
      'druckt nichts, Sofort-Bon unberührt', () async {
    final o = await tisch5(orders);
    await putOnRegister();
    final before = await register();

    final outcome = await payCard('p1', billOf(o, {'cola': 1}));
    final sale = (outcome as CardSaleDone).sale;
    expect((await sale.print).ok, isTrue);
    expect(await sale.kitchen, isNull);
    expect(kitchen.calls, isEmpty);
    expect(printer.log, ['print:p1']);
    expect(terminal.payments.single.amountCents, 315);
    expect(
      (sale.receipt.orderId, sale.receipt.orderName, sale.receipt.totalCents),
      (tisch5Id, 'Tisch 5', 315),
    );
    expect(sale.receipt.cardPayment, isNotNull);
    final now = await order();
    expect(lineOfItem(now, 'cola').paidQuantity, 1);
    expect(now.lockedByPaymentId, isNull);
    expect(await cards.pending(), isEmpty);
    expect(await register(), before);
  });

  test('Terminal wirft nach dem Aufruf: unklar, Sofort-Bon unberührt, '
      'Bestellung gesperrt', () async {
    final o = await tisch5(orders);
    await putOnRegister();
    final before = await register();
    terminal.next = () => throw Exception('Verbindung weg');

    final outcome = await payCard('p1', billOf(o, {'cola': 1}));
    expect(outcome, isA<CardSaleUnclear>());
    final p = (await cards.pending()).single;
    expect((p.id, p.orderId, p.unknown), ('p1', tisch5Id, true));
    expect((await order()).lockedByPaymentId, 'p1');
    expect(await shop.count('receipts'), 0);
    expect(await register(), before);

    // Eine zweite Kartenzahlung derselben Bestellung startet nicht.
    terminal.next = const CardPaid(txCode: 'TX2');
    final second = await payCard('p2', billOf(o, {'teigtaschen': 1}));
    expect((second as CardSaleFailed).problem, CardSaleProblem.notStarted);
    expect(terminal.payments.map((c) => c.paymentId), ['p1']);
  });

  test('begin für ein Stück, das inzwischen bar bezahlt ist: wirft, keine '
      'Sperre, kein Eintrag in pending, Terminal nicht gerufen', () async {
    final o = await tisch5(orders);
    // Die Zahl-Ansicht hatte eine Cola; inzwischen sind beide bar bezahlt.
    final stale = billOf(o, {'cola': 1});
    await service.completeCash(
      saleId: 'b1',
      cart: billOf(o, {'cola': 2}),
      givenCents: 1000,
      staff: shop.anna,
    );
    final outcome = await payCard('p1', stale);
    // Seit Task 13: eigener Grund, die Zahl-Ansicht sagt dann "Diese
    // Bestellung hat sich geändert. Bitte neu wählen."
    expect((outcome as CardSaleFailed).problem, CardSaleProblem.orderChanged);
    expect(terminal.payments, isEmpty);
    expect(await cards.pending(), isEmpty);
    expect((await order()).lockedByPaymentId, isNull);
    expect(await shop.count('receipts'), 1);
    expect(container.read(activeCardPaymentProvider), isNull);
  });

  test('confirmUnclear: Bon entsteht, Stück bezahlt; Speisekarte inzwischen '
      'geändert: der Bon trägt die Bestellung', () async {
    final o = await tisch5(orders);
    await putOnRegister();
    final before = await register();
    terminal.next = const CardUnknown();
    await payCard('p1', billOf(o, {'cola': 2}));
    final p = (await cards.pending()).single;

    await shop.catalogRepo.updateItem('cola', priceCents: 990);
    await shop.db.customStatement("DELETE FROM items WHERE id = 'cola'");
    final catalog = (await container
        .read(catalogRepositoryProvider)
        .current())!;

    final sale = await service.confirmUnclear(p, catalog: catalog);
    expect(sale.receipt.totalCents, 630);
    expect(sale.receipt.lines.map((l) => (l.itemId, l.unitPriceCents)), [
      ('cola', 290),
    ]);
    expect(sale.receipt.orderId, tisch5Id);
    expect(await sale.kitchen, isNull);
    expect(kitchen.calls, isEmpty);
    final now = await order();
    expect(lineOfItem(now, 'cola').paidQuantity, 2);
    expect(now.lockedByPaymentId, isNull);
    expect(now.state, OrderState.open);
    expect(await cards.pending(), isEmpty);
    expect(await register(), before);
  });

  test('confirmUnclear, die Sperre fehlt und die Stück sind nicht mehr offen '
      '(Fehler im Bestand): der Fehler für einen Bon, der sich nicht '
      'zusammenstellen lässt; die offene Zahlung bleibt', () async {
    final o = await tisch5(orders);
    terminal.next = const CardUnknown();
    await payCard('p1', billOf(o, {'cola': 2}));
    final p = (await cards.pending()).single;
    await orders.unlockByPayment('p1');
    await shop.receipts.finalizeCashSale(
      saleId: 'b1',
      cart: billOf(o, {'cola': 2}),
      givenCents: 1000,
      staff: shop.anna,
    );
    final catalog = (await container
        .read(catalogRepositoryProvider)
        .current())!;
    await expectLater(
      service.confirmUnclear(p, catalog: catalog),
      throwsA(isA<UnreadableCardPaymentException>()),
    );
    expect((await cards.pending()).single.id, 'p1');
    expect(await shop.count('receipts'), 1);
    expect(lineOfItem(await order(), 'cola').paidQuantity, 2);
  });

  test(
    'discardUnclear: Bestellung frei, nichts liegt auf dem Sofort-Bon',
    () async {
      final o = await tisch5(orders);
      terminal.next = const CardUnknown();
      await payCard('p1', billOf(o, {'cola': 1}));
      final p = (await cards.pending()).single;
      final empty = await register();

      await service.discardUnclear(p);
      expect(await cards.pending(), isEmpty);
      final now = await order();
      expect(now.lockedByPaymentId, isNull);
      expect(lineOfItem(now, 'cola').paidQuantity, 0);
      expect(container.read(cartProvider).isEmpty, isTrue);
      expect(await register(), empty);
      // Frei wie vorher: nachbonieren geht.
      await orders.placeRound(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        roundId: 'tisch-5-runde-3',
        lines: const Cart.empty().add(cola),
        staff: orderStaff,
        kitchenOn: false,
        kitchenSkipCategories: const {},
      );
    },
  );

  test('discardUnclear mit einem Sofort-Bon auf der Kassa: er bleibt, wie er '
      'ist', () async {
    final o = await tisch5(orders);
    terminal.next = const CardUnknown();
    await payCard('p1', billOf(o, {'cola': 1}));
    await putOnRegister();
    final before = await register();
    await service.discardUnclear((await cards.pending()).single);
    expect(await register(), before);
    expect((await order()).lockedByPaymentId, isNull);
  });

  test('voidReceipt eines Bons aus einer Bestellung: kein Küchen-Zettel '
      'STORNO; eines Bons ohne Bestellung: wie in 1.12.0', () async {
    final o = await tisch5(orders);
    final fromOrder = await service.completeCash(
      saleId: 'b1',
      cart: billOf(o, {'cola': 1}),
      givenCents: 1000,
      staff: shop.anna,
    );
    await fromOrder.print;
    final v = await service.voidReceipt('b1', staff: shop.chef);
    expect((await v.print).ok, isTrue);
    expect(await v.kitchen, isNull);
    expect(v.receipt.orderId, tisch5Id);
    expect(kitchen.calls, isEmpty);
    expect(lineOfItem(await order(), 'cola').paidQuantity, 0);

    final plain = await service.completeCash(
      saleId: 's1',
      cart: cart,
      givenCents: 2000,
      staff: shop.anna,
    );
    expect((await plain.kitchen)!.ok, isTrue);
    final pv = await service.voidReceipt('s1', staff: shop.chef);
    expect((await pv.kitchen)!.ok, isTrue);
    expect(kitchen.calls, [
      'for:${plain.receipt.number}',
      'for:${pv.receipt.number}',
    ]);
  });

  test('completeCash für eine Bestellung: Lade und Bon wie heute, kein '
      'Küchenbon', () async {
    final o = await tisch5(orders);
    await putOnRegister();
    final before = await register();
    final r = await service.completeCash(
      saleId: 'b1',
      cart: billOf(o),
      givenCents: 5000,
      staff: shop.anna,
    );
    expect((await r.print).ok, isTrue);
    expect(await r.kitchen, isNull);
    expect(printer.log, ['print+drawer:b1']);
    expect(kitchen.calls, isEmpty);
    expect(r.receipt.cashPayment!.changeCents, 5000 - 2470);
    expect((await order()).state, OrderState.closed);
    expect(await register(), before);
  });
}
