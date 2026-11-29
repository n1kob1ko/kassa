import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/business_info.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/interim_layout.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/print_document.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

// Bildvergleich von "Mehr" in der Bestellung (Restaurant): das Blatt "Mehr",
// "Tisch wechseln" und der Ausdruck der Zwischenrechnung. Neu erzeugen mit
// `flutter test --update-goldens test/golden/order_more_golden_test.dart`.

/// Tisch 5 am Abend (Runde 1 um 18:42, Runde 2 um 19:05), dazu Tisch 2 und
/// Tisch 7 besetzt; Bondrucker eingerichtet. Mit [draft] liegt eine Cola
/// unter "Neu". Mit [tables] Tischen; mit [allTaken] sind alle anderen
/// besetzt. Öffnet Tisch 5 und tippt "Mehr".
Future<void> _more(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
  bool draft = false,
  int tables = 12,
  bool allTaken = false,
}) async {
  final clock = FixedClock(DateTime(2026, 11, 17, 18, 42));
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(clock: clock),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
    size: size,
    brightness: brightness,
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: tables,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
      printerKind: PrinterKind.network,
      printerAddress: '192.168.0.50',
    ),
  );
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r1',
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  clock.value = DateTime(2026, 11, 17, 19, 5);
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r2',
    lines: const Cart.empty().add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  for (var n = 1; n <= tables; n++) {
    if (n == 5) continue;
    if (allTaken || n == 2 || n == 7) {
      await tableOrder(orders, number: n, staff: anna);
    }
  }
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(tisch5Id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  if (draft) {
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty().add(cola),
      staff: anna,
    );
  }
  clock.value = DateTime(2026, 11, 17, 19, 20);
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('table-tile-5')));
  await t.pumpAndSettle();
  await _tap(t, 'order-more');
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _expectImage(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

const _paperFont = 15.0;

/// Nur für dieses Bild (wie in `stufe_1b_golden_test.dart`): die Zeilen
/// eines Druckauftrags als Text mit gleich breiten Zeichen auf weißem
/// Papier, so breit wie [columns] Zeichen. Fett, doppelte Höhe und doppelte
/// Breite wie am Drucker, der Schnitt als gestrichelte Linie. Kein Teil der
/// App.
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
                    PrintQr() => const SizedBox.shrink(),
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

/// Die Zwischenrechnung von Tisch 5 (offen 24,70 €) mit [columns] Zeichen,
/// als Papier verglichen mit `goldens/[file].png`.
Future<void> _expectInterimPaper(
  WidgetTester t,
  int columns,
  String file,
) async {
  final order = (await t.runAsync(() async {
    final shop = await TestShop.open();
    try {
      return await tisch5(OrderRepository(shop.db, shop.clock, shop.days));
    } finally {
      await shop.close();
    }
  }))!;
  final ops = layoutInterimBill(
    order,
    business: const BusinessInfo(
      name: 'Beispiel-Gasthaus',
      addressLines: ['Hauptstraße 1', '1010 Wien'],
      vatId: 'ATU12345678',
    ),
    columns: columns,
    printedAt: DateTime(2026, 11, 17, 19, 30),
  );
  await pumpApp(
    t,
    Align(
      alignment: Alignment.topCenter,
      child: RepaintBoundary(
        key: const Key('paper'),
        child: _Paper(ops, columns),
      ),
    ),
    size: const Size(900, 1400),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
  await expectLater(
    find.byKey(const Key('paper')),
    matchesGoldenFile('goldens/$file.png'),
  );
}

void main() {
  testWidgets('Mehr (hell)', (t) async {
    await _more(t);
    expect(find.byKey(const Key('order-more-sheet')), findsOneWidget);
    await _expectImage(t, 'mehr_bestellung_hell');
  });

  testWidgets('Mehr mit Zeilen in "Neu": gesperrt (hell)', (t) async {
    await _more(t, draft: true);
    expect(find.text('Zuerst bestellen.'), findsNWidgets(2));
    await _expectImage(t, 'mehr_bestellung_gesperrt_hell');
  });

  testWidgets('Mehr: Druckfehler der Zwischenrechnung (hell)', (t) async {
    await _more(t);
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
    await _tap(t, 'order-more-interim');
    expect(find.byKey(const Key('interim-print-state')), findsOneWidget);
    await _expectImage(t, 'mehr_bestellung_druckfehler_hell');
  });

  testWidgets('Tisch wechseln (hell)', (t) async {
    await _more(t);
    await _tap(t, 'order-more-move');
    expect(find.byKey(const Key('move-table-sheet')), findsOneWidget);
    await _expectImage(t, 'tisch_wechseln_hell');
  });

  testWidgets('Tisch wechseln 1024 x 600 (dunkel)', (t) async {
    await _more(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _tap(t, 'order-more-move');
    await _expectImage(t, 'tisch_wechseln_klein_dunkel');
  });

  testWidgets('Tisch wechseln: kein Tisch frei (hell)', (t) async {
    await _more(t, tables: 6, allTaken: true);
    await _tap(t, 'order-more-move');
    expect(find.text('Kein Tisch ist frei.'), findsOneWidget);
    await _expectImage(t, 'tisch_wechseln_kein_tisch_hell');
  });

  testWidgets('Mehr Arabisch (hell)', (t) async {
    await _more(t, language: AppLanguage.ar);
    await _expectImage(t, 'mehr_bestellung_arabisch_hell');
  });

  testWidgets('Tisch wechseln Arabisch 1024 x 600 (dunkel)', (t) async {
    await _more(
      t,
      language: AppLanguage.ar,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
    );
    await _tap(t, 'order-more-move');
    await _expectImage(t, 'tisch_wechseln_arabisch_klein_dunkel');
  });

  testWidgets('Ausdruck der Zwischenrechnung, 48 Spalten', (t) async {
    await _expectInterimPaper(t, 48, 'zwischenrechnung_48');
  });

  testWidgets('Ausdruck der Zwischenrechnung, 32 Spalten', (t) async {
    await _expectInterimPaper(t, 32, 'zwischenrechnung_32');
  });
}
