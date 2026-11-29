// "Nächster Gang" in der Bestellung am Tisch (Spec 5.2, Bonieren und Zeigen):
// die Taste, die Trennlinien in "Neu" und die Marken in "Bestellt".

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show queryRows;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/stations.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Rollt die Spalte der Bestellung, bis [key] zu sehen ist, und tippt es.
Future<void> _tapInList(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await _tap(t, key);
}

Future<void> _openTable(WidgetTester t, int n) async {
  await t.tap(_key('table-tile-$n'));
  await t.pumpAndSettle();
}

/// Restaurant mit 12 Tischen; [courses] schaltet "Gänge" an.
Future<void> _pump(
  WidgetTester t, {
  bool courses = true,
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpRestaurant(
    t,
    size: size,
    brightness: brightness,
    textScale: textScale,
    extra: [kitchenServiceProvider.overrideWithValue(FakeKitchenService())],
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      coursesEnabled: courses,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
}

/// Huhn Bowl XXL mit Nudeln über das Zusammenstellen.
Future<void> _bowl(WidgetTester t) async {
  await tapItem(t, 'huhn-bowl');
  await t.pumpAndSettle();
  await t.tap(_key('opt-${xxl.id}'));
  await t.pump();
  await t.tap(_key('opt-${nudeln.id}'));
  await t.pump();
  await _tap(t, 'add-to-cart');
}

/// Ob "Nächster Gang" gerade Tipps annimmt.
bool _nextOn(WidgetTester t) =>
    t.widget<PrimaryButton>(_key('next-course')).onPressed != null;

/// Eine Bestellung an Tisch 5 mit einer Cola, ohne Gänge.
Future<Order> _roundOfCola(WidgetTester t) async {
  final orders = ordersOf(t);
  final staff = await staffOf(t);
  final placed = await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'runde-1',
    lines: const Cart.empty().add(cola),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
  return placed.order;
}

/// Tisch 5 mit Cola (sofort) und Huhn Bowl im 2. Gang, schon bestellt.
Future<void> _placeWithCourses(WidgetTester t) async {
  final orders = ordersOf(t);
  final staff = await staffOf(t);
  // Ohne Küchenbon: ein Zettel, der noch fehlt, ließe die Übersicht blinken.
  await orders.placeRound(
    orderId: tisch5GaengeId,
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-gaenge-runde-1',
    lines: const Cart.empty()
        .add(cola)
        .nextCourse(1)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
}

Future<List<Map<String, Object?>>> _lines(WidgetTester t) => queryRows(
  t,
  'SELECT l.round, l.course, l.item_id AS item FROM order_lines l '
  'ORDER BY l.round, l.course, l.item_id',
);

void main() {
  testWidgets('Gänge aus: keine Taste "Nächster Gang"', (t) async {
    await _pump(t, courses: false);
    await _roundOfCola(t);
    await _openTable(t, 5);
    expect(find.byKey(const Key('ordered-lines')), findsOneWidget);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_key('next-course'), findsNothing);
    expect(find.text('Nächster Gang'), findsNothing);
    expect(find.byKey(const Key('place-order')), findsOneWidget);
  });

  testWidgets('Cola, Teigtaschen, "Nächster Gang", Bowl, "Bestellen": Bowl hat '
      'Gang 2 und die Marke "wartet · 2. Gang"', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_key('next-course'), findsOneWidget);
    expect(find.text('Nächster Gang'), findsOneWidget);
    expect(_nextOn(t), isTrue);
    await _tapInList(t, 'next-course');
    // Die Trennlinie steht sofort da, auch ohne Zeile danach.
    expect(_key('course-divider-2'), findsOneWidget);
    expect(find.text('2. Gang'), findsOneWidget);
    await _bowl(t);
    expect(_key('course-divider-2'), findsOneWidget);
    expect(cartOf(t).lines.map((l) => (l.item.id, l.course)), [
      ('cola', 0),
      ('teigtaschen', 0),
      ('huhn-bowl', 2),
    ]);

    await _tap(t, 'place-order');
    expect(await _lines(t), [
      {'round': 1, 'course': 1, 'item': 'cola'},
      {'round': 1, 'course': 1, 'item': 'teigtaschen'},
      {'round': 1, 'course': 2, 'item': 'huhn-bowl'},
    ]);
    await _openTable(t, 5);
    final order = (await ordersOf(t).forBons()).single;
    final bowl = lineOfItem(order, 'huhn-bowl');
    final waiting = _key('line-waiting-${bowl.id}');
    expect(waiting, findsOneWidget);
    expect(
      find.descendant(of: waiting, matching: find.text('wartet · 2. Gang')),
      findsOneWidget,
    );
    // Die Zeilen im 1. Gang zeigen nichts.
    for (final item in ['cola', 'teigtaschen']) {
      final id = lineOfItem(order, item).id;
      expect(_key('line-waiting-$id'), findsNothing);
      expect(_key('line-course-$id'), findsNothing);
    }
    expect(_key('line-course-${bowl.id}'), findsNothing);
  });

  testWidgets('"Nächster Gang" zweimal hintereinander: die zweite ist '
      'gesperrt', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapInList(t, 'next-course');
    expect(_key('course-divider-2'), findsOneWidget);
    expect(_nextOn(t), isFalse);
    await t.tap(_key('next-course'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(_key('course-divider-2'), findsOneWidget);
    expect(_key('course-divider-3'), findsNothing);
    expect(cartOf(t).course, 2);
    // Mit einer Zeile im 2. Gang geht sie wieder.
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_nextOn(t), isTrue);
    await _tapInList(t, 'next-course');
    expect(_key('course-divider-3'), findsOneWidget);
  });

  testWidgets('am Anfang von "Neu" geht "Nächster Gang": nur die Bowl für den '
      '2. Gang nachbonieren', (t) async {
    await _pump(t);
    await _roundOfCola(t);
    await _openTable(t, 5);
    expect(cartOf(t).isEmpty, isTrue);
    expect(_key('next-course'), findsOneWidget);
    expect(_nextOn(t), isTrue);
    await _tapInList(t, 'next-course');
    expect(_key('course-divider-2'), findsOneWidget);
    await _bowl(t);
    await _tap(t, 'place-order');
    expect(await _lines(t), [
      {'round': 1, 'course': 1, 'item': 'cola'},
      {'round': 2, 'course': 2, 'item': 'huhn-bowl'},
    ]);
    final order = (await ordersOf(t).forBons()).single;
    expect(order.courseCalled, 1);
    expect(order.isWaiting(lineOfItem(order, 'huhn-bowl')), isTrue);
  });

  testWidgets('Cola vor und nach der Trennlinie: zwei Zeilen', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapInList(t, 'next-course');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    final c = cartOf(t);
    expect(c.lines.map((l) => (l.item.id, l.quantity, l.course)), [
      ('cola', 1, 0),
      ('cola', 1, 2),
    ]);
    // Die Trennlinie steht zwischen den beiden Zeilen.
    final divider = t.getTopLeft(_key('course-divider-2')).dy;
    expect(
      t.getTopLeft(_key('line-${c.lines.first.lineId}')).dy,
      lessThan(divider),
    );
    expect(
      t.getTopLeft(_key('line-${c.lines.last.lineId}')).dy,
      greaterThan(divider),
    );
  });

  testWidgets('letzte Zeile nach der Trennlinie mit Minus weg: Trennlinie '
      'weg', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapInList(t, 'next-course');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_key('course-divider-2'), findsOneWidget);
    final last = cartOf(t).lines.last.lineId;
    await t.ensureVisible(_key('qty-minus-$last'));
    await _tap(t, 'qty-minus-$last');
    expect(cartOf(t).lines.map((l) => l.item.id), ['cola']);
    expect(_key('course-divider-2'), findsNothing);
    expect(cartOf(t).course, 0);
    expect(_nextOn(t), isTrue);
  });

  testWidgets('offene Trennlinie: ein Tipp auf ihr "x" nimmt sie zurück, ohne '
      'Rückfrage', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapInList(t, 'next-course');
    // Nur die letzte, offene Trennlinie hat das "x".
    expect(_key('course-divider-remove-2'), findsOneWidget);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    // Mit einer Zeile danach bleibt die Trennlinie, das "x" ist weg.
    expect(_key('course-divider-remove-2'), findsNothing);
    await _tapInList(t, 'next-course');
    expect(_key('course-divider-remove-3'), findsOneWidget);
    await _tap(t, 'course-divider-remove-3');
    expect(_key('course-divider-3'), findsNothing);
    expect(_key('course-divider-2'), findsOneWidget);
    expect(cartOf(t).course, 2);
    expect(cartOf(t).lines, hasLength(2));
    expect(_nextOn(t), isTrue);
  });

  testWidgets('Trennlinie ohne Zeile, zu "Tische" und zurück, Neustart: '
      'Trennlinie steht noch da', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapInList(t, 'next-course');
    expect(_key('course-divider-2'), findsOneWidget);

    await _tap(t, 'back-to-tables');
    await _openTable(t, 5);
    expect(_key('course-divider-2'), findsOneWidget);
    expect(cartOf(t).course, 2);
    expect(cartOf(t).lines, hasLength(1));

    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await pumpKassa(t, sameDatabase: true);
    await _openTable(t, 5);
    expect(_key('course-divider-2'), findsOneWidget);
    expect(cartOf(t).course, 2);
    expect(_nextOn(t), isFalse);
  });

  testWidgets('nur "Nächster Gang", sonst nichts, zu "Tische": keine '
      'Bestellung, zurück ohne Trennlinie', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await _tapInList(t, 'next-course');
    expect(_key('course-divider-2'), findsOneWidget);
    await _tap(t, 'back-to-tables');
    expect(await queryRows(t, 'SELECT id FROM orders'), isEmpty);
    await _openTable(t, 5);
    expect(_key('course-divider-2'), findsNothing);
    expect(cartOf(t).course, 0);
    expect(_nextOn(t), isTrue);
  });

  testWidgets('abgerufen ist 2: die Trennlinie heißt "3. Gang"', (t) async {
    await _pump(t);
    await _placeWithCourses(t);
    final orders = ordersOf(t);
    final staff = await staffOf(t);
    await orders.callCourse(tisch5GaengeId, staff: staff, kitchenOn: false);
    await t.pumpAndSettle();
    await _openTable(t, 5);
    // Der 2. Gang ist abgerufen: seine Zeile wartet nicht mehr und zeigt nur
    // den Gang.
    final order = (await ordersOf(t).find(tisch5GaengeId))!;
    expect(order.courseCalled, 2);
    final bowl = lineOfItem(order, 'huhn-bowl');
    expect(_key('line-waiting-${bowl.id}'), findsNothing);
    expect(
      find.descendant(
        of: _key('line-course-${bowl.id}'),
        matching: find.text('2. Gang'),
      ),
      findsOneWidget,
    );
    expect(_key('line-course-${lineOfItem(order, 'cola').id}'), findsNothing);

    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapInList(t, 'next-course');
    expect(_key('course-divider-3'), findsOneWidget);
    expect(find.text('3. Gang'), findsOneWidget);
    expect(_key('course-divider-2'), findsNothing);
  });

  testWidgets('nach dem 9. Gang ist die Taste weg', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    for (var g = 2; g <= maxCourse; g++) {
      await tapItem(t, 'cola');
      await t.pumpAndSettle();
      await _tapInList(t, 'next-course');
      expect(_key('course-divider-$g'), findsOneWidget);
    }
    expect(cartOf(t).course, 9);
    expect(_key('next-course'), findsNothing);
    // Das "x" der letzten Trennlinie bringt die Taste zurück.
    await _tapInList(t, 'course-divider-remove-9');
    expect(_key('next-course'), findsOneWidget);
    expect(_nextOn(t), isTrue);
  });

  testWidgets('"Sofort kassieren" und Zahl-Ansicht: keine Taste', (t) async {
    await _pump(t);
    await _tap(t, 'instant-sale');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    expect(_key('next-course'), findsNothing);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    // Der Aufruf im falschen Ziel tut nichts.
    containerOf(t).read(cartProvider.notifier).nextCourse();
    expect(cartOf(t).course, 0);
    await t.pumpAndSettle();
    await _tap(t, 'back-to-tables');

    await _placeWithCourses(t);
    await _openTable(t, 5);
    expect(_key('next-course'), findsOneWidget);
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    expect(_key('order-pay-header'), findsOneWidget);
    expect(_key('next-course'), findsNothing);
    expect(containerOf(t).read(cartTargetProvider), isA<OrderPaymentTarget>());
    containerOf(t).read(cartProvider.notifier).nextCourse();
    expect(cartOf(t).course, 0);
  });

  testWidgets('Tippflächen mindestens 48 dp, Arabisch und 1024 x 600 ohne '
      'Überlauf, kein Textfeld', (t) async {
    for (final (size, scale, language, brightness) in [
      (const Size(1024, 600), 1.0, AppLanguage.de, Brightness.light),
      (const Size(1024, 600), 1.6, AppLanguage.ar, Brightness.light),
      (const Size(1024, 600), 1.0, AppLanguage.ar, Brightness.dark),
      (const Size(1280, 800), 1.6, AppLanguage.de, Brightness.dark),
    ]) {
      await _pump(
        t,
        size: size,
        textScale: scale,
        language: language,
        brightness: brightness,
      );
      await _placeWithCourses(t);
      await _openTable(t, 5);
      await tapItem(t, 'cola');
      await t.pumpAndSettle();
      await _tapInList(t, 'next-course');
      expect(
        t.getSize(_key('next-course')).height,
        greaterThanOrEqualTo(48),
        reason: '$size $scale $language',
      );
      final x = t.getSize(_key('course-divider-remove-2'));
      expect(x.width, greaterThanOrEqualTo(48));
      expect(x.height, greaterThanOrEqualTo(48));
      // Auch die Marken in "Bestellt" stehen da, ohne Überlauf.
      await t.ensureVisible(find.byType(Scrollable).first);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$size $scale $language');
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(EditableText), findsNothing);
      // Die Trennlinie hat Text, nicht nur Farbe.
      expect(
        find.descendant(
          of: _key('course-divider-2'),
          matching: find.byType(Text),
        ),
        findsOneWidget,
      );
    }
  });
}
