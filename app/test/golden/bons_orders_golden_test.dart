import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/business_info.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/print_document.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/receipt_layout.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bons_pump.dart';
import '../support/cash_pump.dart' show setUpPrinter;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

// Bildvergleich des Bereichs Bons mit Bestellungen (Task 16): der Name der
// Bestellung in Liste und Detail, die Rückfrage beim Storno, der Reiter
// "Bestellungen" mit dem Protokoll und der gedruckte Bon mit "Tisch 5". Neu
// erzeugen mit
// `flutter test --update-goldens test/golden/bons_orders_golden_test.dart`.

late FixedClock _clock;

/// Restaurant mit Bondrucker und Küche am Bondrucker, Anna angemeldet.
Future<void> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  _clock = FixedClock(DateTime(2026, 11, 17, 18, 42));
  await pumpKassa(
    t,
    size: size,
    brightness: brightness,
    overrides: [
      ...await memoryOverrides(clock: _clock),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
}

Future<Receipt> _pay(
  WidgetTester t,
  Order order, [
  Map<String, int>? units,
]) async {
  final bill = billOf(order, units);
  final r = await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-${_clock.now().millisecondsSinceEpoch}',
        cart: bill,
        givenCents: bill.totalCents,
        staff: await staffOf(t),
      );
  await t.pumpAndSettle();
  return r;
}

/// Ein Abend: Theke 1 um 18:20 bezahlt, ein Bon aus "Sofort kassieren" um
/// 18:30, Tisch 5 um 18:42 mit zwei Runden, um 19:10 sind die Colas
/// bezahlt.
Future<void> _evening(WidgetTester t) async {
  final staff = await staffOf(t);
  _clock.value = DateTime(2026, 11, 17, 18, 20);
  final counter = (await ordersOf(t).placeRound(
    orderId: 'theke-1',
    kind: OrderKind.counter,
    number: 1,
    roundId: 'theke-1-runde-1',
    lines: const Cart.empty().add(teigtaschen).add(cola),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  )).order;
  await _pay(t, counter);
  _clock.value = DateTime(2026, 11, 17, 18, 30);
  await sellCash(t, cart: const Cart.empty().add(catalog.item('pommes')));
  _clock.value = DateTime(2026, 11, 17, 18, 42);
  final order = await tisch5(ordersOf(t), staff: staff);
  _clock.value = DateTime(2026, 11, 17, 19, 10);
  await _pay(t, order, {'cola': 2});
  await t.pumpAndSettle();
}

/// Tisch 5 mit jeder Art von Eintrag: zwei Runden, ein Abruf des 2. Gangs,
/// ein Storno mit Grund, Zwischenrechnung, Tischwechsel auf 8, alles bezahlt
/// (zu Ende), der Bon storniert und die Bestellung wieder geöffnet.
Future<void> _everyKind(WidgetTester t) async {
  final staff = await staffOf(t);
  final orders = ordersOf(t);
  // Wie `tisch5`, nur liegen die Teigtaschen der 2. Runde im 2. Gang; ihn
  // ruft die Kellnerin um 18:50 ab.
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-1',
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: staff,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  var order = (await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-2',
    lines: const Cart.empty().nextCourse(1).add(teigtaschen),
    staff: staff,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  )).order;
  _clock.value = DateTime(2026, 11, 17, 18, 50);
  order = (await orders.callCourse(
    tisch5Id,
    staff: staff,
    kitchenOn: false,
  )).order;
  _clock.value = DateTime(2026, 11, 17, 18, 55);
  order = (await orders.cancel(
    tisch5Id,
    lineId: lineOfItem(order, 'cola').id,
    quantity: 1,
    reason: CancelReason.soldOut,
    staff: staff,
    kitchenOn: false,
  )).order;
  _clock.value = DateTime(2026, 11, 17, 19, 20);
  order = await orders.recordInterim(tisch5Id, staff: staff);
  _clock.value = DateTime(2026, 11, 17, 19, 25);
  order = (await orders.moveToTable(
    tisch5Id,
    8,
    staff: staff,
    kitchenOn: false,
  )).order;
  final chef = (await containerOf(t)
      .read(staffRepositoryProvider)
      .findByPin('4711'))!;
  _clock.value = DateTime(2026, 11, 17, 19, 30);
  order = await orders.handOver(tisch5Id, to: chef, by: staff);
  _clock.value = DateTime(2026, 11, 17, 19, 40);
  final bon = await _pay(t, order);
  _clock.value = DateTime(2026, 11, 17, 19, 45);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .voidReceipt(bon.id, staff: chef);
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _openBons(WidgetTester t) => _tap(t, 'tab-Bons');

Future<void> _expectImage(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

const _paperFont = 15.0;

/// Nur für dieses Bild (wie in `order_more_golden_test.dart`): die Zeilen
/// eines Druckauftrags als Text mit gleich breiten Zeichen auf weißem
/// Papier, so breit wie [columns] Zeichen. Fett, doppelte Höhe und doppelte
/// Breite wie am Drucker, der QR-Code als Platzhalter, der Schnitt als
/// gestrichelte Linie. Kein Teil der App.
class _Paper extends StatelessWidget {
  const _Paper(this.ops, this.columns);

  final List<PrintOp> ops;
  final int columns;

  static const _ink = Color(0xFF000000);

  TextStyle _style(bool bold) => TextStyle(
    fontFamily: KassaTokens.monoFontFamily,
    fontSize: _paperFont,
    height: 1.3,
    fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
    color: _ink,
  );

  Size _measure(String text, TextStyle style) {
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final size = p.size;
    p.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final cell = _measure('0', _style(false));
    final width = cell.width * columns;
    Widget line(PrintText o) {
      final style = _style(o.bold);
      final natural = _measure(o.text, style);
      final (sx, sy) = switch (o.size) {
        PrintSize.normal => (1.0, 1.0),
        PrintSize.doubleHeight => (1.0, 2.0),
        PrintSize.doubleBoth => (2.0, 2.0),
      };
      return Align(
        alignment: switch (o.align) {
          PrintAlign.left => Alignment.centerLeft,
          PrintAlign.center => Alignment.center,
          PrintAlign.right => Alignment.centerRight,
        },
        child: SizedBox(
          width: natural.width * sx,
          height: natural.height * sy,
          child: FittedBox(
            fit: BoxFit.fill,
            child: Text(o.text, style: style, maxLines: 1, softWrap: false),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color(0xFFE6E6E6),
        padding: const EdgeInsets.all(24),
        child: Container(
          color: const Color(0xFFFFFFFF),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final o in ops)
                  switch (o) {
                    PrintText() => line(o),
                    PrintFeed() => SizedBox(height: cell.height * o.lines),
                    PrintQr() => Center(
                      child: Container(
                        width: 120,
                        height: 120,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        color: const Color(0xFFBDBDBD),
                      ),
                    ),
                    PrintCut() => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '- ' * (columns ~/ 2),
                        maxLines: 1,
                        style: _style(false)
                            .copyWith(color: const Color(0xFF8A8A8A)),
                      ),
                    ),
                    PrintDrawerKick() => const SizedBox.shrink(),
                  },
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('Bons mit Reitern, Name der Bestellung in der Liste (hell)', (
    t,
  ) async {
    await _pump(t);
    await _evening(t);
    await _openBons(t);
    await _expectImage(t, 'bons_bestellung_liste_hell');
  });

  testWidgets('Detail eines Bons aus einer Bestellung (hell)', (t) async {
    await _pump(t);
    await _evening(t);
    await _openBons(t);
    await openReceipt(t, 3);
    // Zwei Bons aus Bestellungen in der Liste, einer im Detail.
    expect(find.byKey(const Key('receipt-order-name')), findsNWidgets(3));
    await _expectImage(t, 'bons_bestellung_detail_hell');
  });

  testWidgets('Rückfrage vor dem Storno eines Bons aus einer Bestellung '
      '(hell)', (t) async {
    await _pump(t);
    await _evening(t);
    await _openBons(t);
    await openReceipt(t, 3);
    await _tap(t, 'void-receipt');
    expect(find.byKey(const Key('void-reopens-hint')), findsOneWidget);
    await _expectImage(t, 'bons_bestellung_storno_frage_hell');
  });

  testWidgets('Reiter "Bestellungen" mit Protokoll (hell)', (t) async {
    await _pump(t);
    await _evening(t);
    await _openBons(t);
    await _tap(t, 'bons-tab-orders');
    await _tap(t, 'order-row-$tisch5Id');
    await _expectImage(t, 'bons_bestellungen_hell');
  });

  testWidgets('Reiter "Bestellungen", klein (dunkel, 1024 x 600)', (t) async {
    await _pump(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _evening(t);
    await _openBons(t);
    await _tap(t, 'bons-tab-orders');
    await _tap(t, 'order-row-$tisch5Id');
    await _expectImage(t, 'bons_bestellungen_klein_dunkel');
  });

  for (final language in [AppLanguage.de, AppLanguage.ar]) {
    final arabic = language == AppLanguage.ar ? '_arabisch' : '';
    testWidgets('Protokoll mit jeder Art von Eintrag (${language.name}, '
        'hell)', (t) async {
      await _pump(t, language: language);
      await _everyKind(t);
      await _openBons(t);
      await _tap(t, 'bons-tab-orders');
      await _tap(t, 'order-row-$tisch5Id');
      final kinds = {
        for (final e in await ordersOf(t).events(tisch5Id)) e.kind,
      };
      expect(kinds, OrderEventKind.values.toSet());
      await _expectImage(t, 'bons_bestellung_protokoll${arabic}_hell');
    });
  }

  testWidgets('Papier: Bon mit "Tisch 5", 48 Zeichen', (t) async {
    final ops = (await t.runAsync(() async {
      final shop = await TestShop.open();
      try {
        final order = await tisch5(
          OrderRepository(shop.db, shop.clock, shop.days),
        );
        final r = await shop.receipts.finalizeCashSale(
          saleId: 'tisch-5',
          cart: billOf(order, {'cola': 2}),
          givenCents: 1000,
          staff: shop.anna,
        );
        return layoutReceipt(
          r,
          const BusinessInfo(
            name: 'Beispiel-Gasthaus',
            addressLines: ['Hauptstraße 1', '1010 Wien'],
            vatId: 'ATU12345678',
            receiptFooter: 'Danke und bis bald!',
          ),
        );
      } finally {
        await shop.close();
      }
    }))!;
    await pumpApp(
      t,
      Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(key: const Key('paper'), child: _Paper(ops, 48)),
      ),
      size: const Size(900, 1400),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byKey(const Key('paper')),
      matchesGoldenFile('goldens/bon_tisch_5_48.png'),
    );
  });
}
