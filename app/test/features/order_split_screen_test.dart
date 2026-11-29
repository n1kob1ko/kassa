// "Zahlen" in der Bestellung (Task 12, Spec 5.6 erster Teil): zuerst die
// Wahl "Alles" oder "Getrennt"; "Getrennt" teilt die offenen Stück auf zwei
// Spalten auf. Am Ende hält die Kassa den fertigen Bon für die Zahl-Ansicht
// (Task 13).

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/restaurant_kassa.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant mit Tisch 5 aus [tisch5] (offen 24,70 €, 4 Stück).
Future<Order> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpRestaurant(
    t,
    size: size,
    textScale: textScale,
    extra: [kitchenServiceProvider.overrideWithValue(FakeKitchenService())],
  );
  await setSettings(t, (s) => s.copyWith(language: language));
  final order = await tisch5(ordersOf(t), staff: await staffOf(t));
  await t.pumpAndSettle();
  return order;
}

Future<void> _openTable(WidgetTester t, int n) async {
  await t.tap(_key('table-tile-$n'));
  await t.pumpAndSettle();
}

/// Tisch 5 öffnen, "Zahlen", "Getrennt".
Future<void> _toSplit(WidgetTester t) async {
  await _openTable(t, 5);
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-split');
  expect(_key('split-screen'), findsOneWidget);
}

String _id(Order order, String itemId) => lineOfItem(order, itemId).id;

/// Der Bon, den die Kassa für die Zahl-Ansicht hält; null ohne.
Cart? _held(WidgetTester t) =>
    RestaurantKassa.payCartOf(t.state(find.byType(RestaurantKassa)));

/// Je Bestellzeile die Menge auf dem Bon, in der Reihenfolge des Bons.
List<(String, int)> _units(Cart cart) => [
  for (final l in cart.lines) (l.lineId, l.quantity),
];

/// Kein Fehler, kein Text ragt aus seinem Rahmen, keiner ist abgeschnitten
/// (Auslassungspunkte dürfen kürzen).
void _expectClean(WidgetTester t, String where) {
  final error = t.takeException();
  expect(error, isNull, reason: '$where: $error');
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.size.isEmpty) continue;
    final text = box.text.toPlainText();
    final parent = box.parent;
    if (parent is RenderBox && parent.hasSize) {
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final outer = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        Offset.zero & parent.size,
      );
      expect(
        outer.inflate(0.5).contains(rect.topLeft) &&
            outer.inflate(0.5).contains(rect.bottomRight),
        isTrue,
        reason: '$where: "$text" ragt aus seinem Rahmen',
      );
    }
    if (box.overflow == TextOverflow.ellipsis) continue;
    expect(
      box.didExceedMaxLines ||
          box.getMinIntrinsicHeight(box.size.width) > box.size.height + 0.5,
      isFalse,
      reason: '$where: "$text" ist abgeschnitten',
    );
  }
}

/// Jede Zeile beider Spalten ist mindestens 48 dp hoch.
void _expectRowsTall(WidgetTester t, String where) {
  final rows = find.byWidgetPredicate((w) {
    final k = w.key;
    return k is ValueKey<String> &&
        (k.value.startsWith('split-table-') ||
            k.value.startsWith('split-bill-')) &&
        !k.value.endsWith('-total');
  });
  expect(rows, findsWidgets, reason: where);
  for (final e in rows.evaluate()) {
    final box = e.renderObject! as RenderBox;
    expect(
      box.size.height,
      greaterThanOrEqualTo(48),
      reason: '$where: ${e.widget.key}',
    );
  }
}

void main() {
  testWidgets('"Zahlen" bei Tisch 5: Wahl mit "Alles" und "Getrennt"; ein '
      'einziges offenes Stück: gleich zur Zahl-Ansicht', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await _tap(t, 'pay-order');
    expect(_key('pay-choice'), findsOneWidget);
    expect(_in(_key('pay-all'), 'Alles'), findsOneWidget);
    expect(_in(_key('pay-all'), '24,70 €'), findsOneWidget);
    expect(_in(_key('pay-split'), 'Getrennt'), findsOneWidget);
    // Das Blatt steht in der rechten Spalte: die Bestellung ist weg, die
    // Kassa bleibt.
    expect(_key('order-panel'), findsNothing);
    expect(_key('item-area-dim'), findsOneWidget);
    expect(_held(t), isNull);

    // "Zurück" im Blatt: wieder die Bestellung.
    await _tap(t, 'pay-choice-back');
    expect(_key('pay-choice'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    await _tap(t, 'back-to-tables');

    // Ein einziges offenes Stück: keine Wahl.
    final single = await ordersOf(t).placeRound(
      orderId: 'bestellung-tisch-7',
      kind: OrderKind.table,
      number: 7,
      roundId: 'tisch-7-runde-1',
      lines: const Cart.empty().add(cola),
      staff: await staffOf(t),
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await t.pumpAndSettle();
    await _openTable(t, 7);
    await _tap(t, 'pay-order');
    expect(_key('pay-choice'), findsNothing);
    expect(_key('split-screen'), findsNothing);
    final cart = _held(t)!;
    expect(cart.order!.orderId, 'bestellung-tisch-7');
    expect(cart.order!.name, 'Tisch 7');
    expect(_units(cart), [(_id(single.order, 'cola'), 1)]);
    expect(cart.totalCents, 315);
  });

  testWidgets('"Alles": der Bon trägt alle offenen Stück, 24,70', (t) async {
    final order = await _pump(t);
    await _openTable(t, 5);
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    expect(_key('pay-choice'), findsNothing);
    final cart = _held(t)!;
    expect(cart.order!.orderId, tisch5Id);
    expect(cart.order!.name, 'Tisch 5');
    expect(_units(cart), [
      (_id(order, 'cola'), 2),
      (_id(order, 'huhn-bowl'), 1),
      (_id(order, 'teigtaschen'), 1),
    ]);
    expect(cart.totalCents, 2470);
    expect(cart.depositCents, 50);
    // An der Bestellung ändert sich nichts.
    final stored = (await ordersOf(t).find(tisch5Id))!;
    expect(stored.openCents, 2470);
    expect(stored.isLocked, isFalse);
  });

  testWidgets('Getrennt: Tipp auf Cola links: rechts 1 Cola 3,15, links 1 '
      'Cola; Summen 21,55 und 3,15', (t) async {
    final order = await _pump(t);
    await _toSplit(t);
    final cola = _id(order, 'cola');
    expect(_in(_key('split-screen'), 'Am Tisch'), findsOneWidget);
    expect(_in(_key('split-screen'), 'Diese Rechnung'), findsOneWidget);
    expect(textOf(t, const Key('split-table-total')), '24,70 €');
    expect(textOf(t, const Key('split-bill-total')), '0,00 €');
    expect(_key('split-bill-$cola'), findsNothing);
    // Optionen stehen unter dem Namen.
    final bowl = _key('split-table-${_id(order, 'huhn-bowl')}');
    expect(_in(bowl, 'XXL, Nudeln'), findsOneWidget);
    expect(_in(bowl, '11,90 €'), findsOneWidget);

    await _tap(t, 'split-table-$cola');

    final right = _key('split-bill-$cola');
    expect(_in(right, '1×'), findsOneWidget);
    expect(_in(right, 'Cola 0,33 l'), findsOneWidget);
    // Die Zeile zeigt den Preis ohne Pfand wie am Bon; das Pfand steht
    // unter der Summe.
    expect(_in(right, '2,90 €'), findsOneWidget);
    expect(_in(_key('split-table-$cola'), '1×'), findsOneWidget);
    expect(textOf(t, const Key('split-table-total')), '21,55 €');
    expect(textOf(t, const Key('split-bill-total')), '3,15 €');
    expect(_in(_key('split-bill'), 'davon Pfand 0,25 €'), findsOneWidget);
    expect(_in(_key('split-table'), 'davon Pfand 0,25 €'), findsOneWidget);
  });

  testWidgets('Tipp rechts legt zurück; "Alles" legt alles nach rechts', (
    t,
  ) async {
    final order = await _pump(t);
    await _toSplit(t);
    final cola = _id(order, 'cola');
    await _tap(t, 'split-table-$cola');
    await _tap(t, 'split-table-$cola');
    // Links ist keine Cola mehr.
    expect(_key('split-table-$cola'), findsNothing);
    expect(_in(_key('split-bill-$cola'), '2×'), findsOneWidget);

    await _tap(t, 'split-bill-$cola');
    expect(_in(_key('split-bill-$cola'), '1×'), findsOneWidget);
    expect(_in(_key('split-table-$cola'), '1×'), findsOneWidget);
    expect(textOf(t, const Key('split-bill-total')), '3,15 €');

    await _tap(t, 'split-take-all');
    for (final l in order.openLines) {
      expect(_key('split-table-${l.id}'), findsNothing);
      expect(_key('split-bill-${l.id}'), findsOneWidget);
    }
    expect(textOf(t, const Key('split-table-total')), '0,00 €');
    expect(textOf(t, const Key('split-bill-total')), '24,70 €');
    expect(
      _in(_key('split-table'), 'Alles liegt auf dieser Rechnung.'),
      findsOneWidget,
    );
    // Die Zeilen bleiben in der Reihenfolge der Bestellung.
    final ys = [
      for (final l in order.openLines)
        t.getRect(_key('split-bill-${l.id}')).top,
    ];
    expect(ys, [...ys]..sort());
  });

  testWidgets('"Weiter" gesperrt bei leerer Rechnung; mit Auswahl: '
      'onContinue bekommt einen Cart mit genau diesen Stück', (t) async {
    final order = await _pump(t);
    await _toSplit(t);
    expect(
      _in(
        _key('split-bill'),
        'Ein Tipp auf ein Stück am Tisch legt es hierher.',
      ),
      findsOneWidget,
    );
    await _tap(t, 'split-continue');
    expect(_key('split-screen'), findsOneWidget);
    expect(_held(t), isNull);

    // Teigtaschen (Runde 2) zuerst getippt, dann die Bowl (Runde 1): der
    // Bon folgt der Bestellung.
    await _tap(t, 'split-table-${_id(order, 'teigtaschen')}');
    await _tap(t, 'split-table-${_id(order, 'huhn-bowl')}');
    await _tap(t, 'split-continue');
    expect(_key('split-screen'), findsNothing);
    final cart = _held(t)!;
    expect(cart.order!.orderId, tisch5Id);
    expect(_units(cart), [
      (_id(order, 'huhn-bowl'), 1),
      (_id(order, 'teigtaschen'), 1),
    ]);
    expect(cart.totalCents, 1840);
    // Seit Task 13 folgt die Zahl-Ansicht mit dem Namen der Bestellung;
    // die Bestellung selbst steht nicht mehr da.
    expect(_key('order-pay-header'), findsOneWidget);
    expect(_key('order-panel'), findsNothing);
  });

  testWidgets('"Zurück": Bestellung unverändert, nichts im Protokoll', (
    t,
  ) async {
    final order = await _pump(t);
    final events = (await ordersOf(t).events(tisch5Id)).length;
    await _toSplit(t);
    await _tap(t, 'split-table-${_id(order, 'cola')}');
    await _tap(t, 'split-take-all');
    await _tap(t, 'split-back');

    expect(_key('split-screen'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-total')), '24,70 €');
    expect(_held(t), isNull);
    final stored = (await ordersOf(t).find(tisch5Id))!;
    expect(
      [for (final l in stored.lines) (l.id, l.openQuantity, l.paidQuantity)],
      [for (final l in order.lines) (l.id, l.openQuantity, l.paidQuantity)],
    );
    expect(stored.isLocked, isFalse);
    expect((await ordersOf(t).events(tisch5Id)).length, events);

    // Noch einmal "Getrennt": die Auswahl von vorher ist weg.
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    expect(textOf(t, const Key('split-bill-total')), '0,00 €');

    // "Zurück" des Tablets: vom Aufteilen und von der Wahl zur Bestellung.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_key('split-screen'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    await _tap(t, 'pay-order');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_key('pay-choice'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    expect((await ordersOf(t).events(tisch5Id)).length, events);
  });

  testWidgets('schon bezahlte und stornierte Stück stehen nicht zur Wahl', (
    t,
  ) async {
    var order = await _pump(t);
    await containerOf(t)
        .read(saleServiceProvider)
        .completeCash(
          saleId: 'bezahlt-1',
          cart: billOf(order, {'teigtaschen': 1}),
          givenCents: 10000,
          staff: await staffOf(t),
        );
    order = await cancelOne(ordersOf(t), order, 'cola');
    await t.pumpAndSettle();
    await _toSplit(t);

    expect(_key('split-table-${_id(order, 'teigtaschen')}'), findsNothing);
    expect(
      _in(_key('split-table-${_id(order, 'cola')}'), '1×'),
      findsOneWidget,
    );
    expect(_key('split-table-${_id(order, 'huhn-bowl')}'), findsOneWidget);
    expect(textOf(t, const Key('split-table-total')), '15,05 €');
    await _tap(t, 'split-take-all');
    await _tap(t, 'split-continue');
    expect(_units(_held(t)!), [
      (_id(order, 'cola'), 1),
      (_id(order, 'huhn-bowl'), 1),
    ]);
  });

  testWidgets('ein Tipp wirkt sofort; die Zeile bewegt sich kurz; bei '
      '"Bewegung reduzieren" ohne Bewegung', (t) async {
    final order = await _pump(t);
    await _toSplit(t);
    final cola = _id(order, 'cola');
    double shift() => t
        .widget<Transform>(_key('split-slide-bill-$cola'))
        .transform
        .getTranslation()
        .x;

    await t.tap(_key('split-table-$cola'));
    await t.pump();
    expect(textOf(t, const Key('split-bill-total')), '3,15 €');
    await t.pump(const Duration(milliseconds: 16));
    expect(shift(), isNot(0));
    await t.pump(const Duration(milliseconds: 200));
    expect(shift(), 0);

    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpAndSettle();
    await t.tap(_key('split-table-$cola'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(textOf(t, const Key('split-bill-total')), '6,30 €');
    expect(shift(), 0);
  });

  for (final language in AppLanguage.values) {
    testWidgets('${language.name}, große Schrift, 1024 x 600: kein '
        'Überlauf, jede Zeile mindestens 48 dp', (t) async {
      final order = await _pump(
        t,
        size: const Size(1024, 600),
        textScale: 1.3,
        language: language,
      );
      await _openTable(t, 5);
      await _tap(t, 'pay-order');
      _expectClean(t, '${language.name}: Wahl');
      for (final k in ['pay-all', 'pay-split', 'pay-choice-back']) {
        expect(t.getRect(_key(k)).height, greaterThanOrEqualTo(48));
        expect(t.getRect(_key(k)).bottom, lessThanOrEqualTo(600));
      }
      await _tap(t, 'pay-split');
      _expectClean(t, '${language.name}: Aufteilen');
      await _tap(t, 'split-table-${_id(order, 'cola')}');
      _expectClean(t, '${language.name}: beide Seiten');
      _expectRowsTall(t, language.name);
      for (final k in ['split-take-all', 'split-continue', 'split-back']) {
        expect(t.getRect(_key(k)).height, greaterThanOrEqualTo(48));
        expect(t.getRect(_key(k)).bottom, lessThanOrEqualTo(600));
      }
      await _tap(t, 'split-take-all');
      _expectClean(t, '${language.name}: alles rechts');
    });
  }
}
