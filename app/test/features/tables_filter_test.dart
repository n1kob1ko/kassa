// Stufe 4a, Task 6: der Filter "Alle" / "Meine" über den Tischen (Spec 5.1).
// Er steht nur da, wenn offene Bestellungen von zwei Personen da sind. Bei
// "Meine" sind fremde besetzte Tische und fremde Bestellungen an der Theke
// abgeblendet; öffnen lassen sie sich wie sonst.

import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/orders/tables_filter.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/rooms.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _order(
  WidgetTester t,
  Staff staff, {
  required int number,
  OrderKind kind = OrderKind.table,
}) async {
  await ordersOf(t).placeRound(
    orderId: 'bestellung-${kind.name}-$number',
    kind: kind,
    number: number,
    roundId: 'runde-${kind.name}-$number',
    lines: const Cart.empty().add(cola),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
}

/// Die Deckkraft, mit der [key] im Bild steht (1, wenn nichts abblendet).
double _opacityOf(WidgetTester t, String key) {
  var opacity = 1.0;
  for (final o in t.widgetList<Opacity>(
    find.ancestor(of: _key(key), matching: find.byType(Opacity)),
  )) {
    opacity *= o.opacity;
  }
  // Im Plan sitzt das Abblenden innen (die Kachel trägt den Schlüssel).
  final inside = find.descendant(of: _key(key), matching: find.byType(Opacity));
  if (inside.evaluate().isNotEmpty) {
    opacity *= t.widget<Opacity>(inside.first).opacity;
  }
  return opacity;
}

bool _selected(WidgetTester t, String key) =>
    t.getSemantics(_key(key)).flagsCollection.isSelected == Tristate.isTrue;

Future<void> _login(WidgetTester t, String pin) async {
  expect(await containerOf(t).read(sessionProvider.notifier).login(pin), isTrue);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('nur Tische einer Person offen: keine Tasten; zwei Personen: '
      'Tasten da, "Alle" gewählt', (t) async {
    final semantics = t.ensureSemantics();
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    expect(_key('tables-filter'), findsNothing);

    await _order(t, anna, number: 3);
    await _order(t, anna, number: 4);
    expect(_key('tables-filter'), findsNothing);
    expect(_key('tables-filter-all'), findsNothing);

    await _order(t, chef, number: 5);
    expect(_key('tables-filter'), findsOneWidget);
    expect(find.text('Alle'), findsOneWidget);
    expect(find.text('Meine'), findsOneWidget);
    for (final k in ['tables-filter-all', 'tables-filter-mine']) {
      expect(t.getSize(_key(k)).height, greaterThanOrEqualTo(56), reason: k);
    }
    expect(_selected(t, 'tables-filter-all'), isTrue);
    expect(_selected(t, 'tables-filter-mine'), isFalse);
    for (final n in [3, 4, 5]) {
      expect(_opacityOf(t, 'table-tile-$n'), 1.0, reason: 'Tisch $n');
    }
    semantics.dispose();
  });

  testWidgets('"Meine": fremde Tische abgeblendet, eigene und freie nicht; '
      'ein Tipp auf einen fremden öffnet (bei "Alle" darf jeder)', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, anna, number: 3);
    await _order(t, chef, number: 5);
    await _order(t, chef, number: 1, kind: OrderKind.counter);
    await _order(t, anna, number: 2, kind: OrderKind.counter);

    await _tap(t, 'tables-filter-mine');
    expect(_opacityOf(t, 'table-tile-5'), 0.4);
    expect(_opacityOf(t, 'counter-tile-1'), 0.4);
    expect(_opacityOf(t, 'table-tile-3'), 1.0);
    expect(_opacityOf(t, 'counter-tile-2'), 1.0);
    expect(_opacityOf(t, 'table-tile-7'), 1.0, reason: 'frei');

    await _tap(t, 'tables-filter-all');
    expect(_opacityOf(t, 'table-tile-5'), 1.0);
    expect(_opacityOf(t, 'counter-tile-1'), 1.0);

    // Die Tippfläche bleibt: der Tisch des Chefs öffnet, auch abgeblendet.
    await _tap(t, 'tables-filter-mine');
    await _tap(t, 'table-tile-5');
    expect(_key('tables-screen'), findsNothing);
    expect(
      containerOf(t).read(cartTargetProvider),
      isA<OrderDraftTarget>().having(
        (x) => x.orderId,
        'orderId',
        'bestellung-table-5',
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('anderer meldet sich an: wieder "Alle"', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, anna, number: 3);
    await _order(t, chef, number: 5);
    await _tap(t, 'tables-filter-mine');
    expect(_opacityOf(t, 'table-tile-5'), 0.4);

    containerOf(t).read(sessionProvider.notifier).logout();
    await t.pumpAndSettle();
    await _login(t, '4711');
    expect(_key('tables-filter'), findsOneWidget);
    expect(containerOf(t).read(tablesFilterProvider), TablesFilter.all);
    expect(_opacityOf(t, 'table-tile-5'), 1.0);
    expect(_opacityOf(t, 'table-tile-3'), 1.0);
  });

  testWidgets('dieselbe Person meldet sich nach dem Abmelden wieder an: '
      '"Meine" bleibt; der Chef danach: "Alle"', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, anna, number: 3);
    await _order(t, chef, number: 5);
    await _tap(t, 'tables-filter-mine');

    containerOf(t).read(sessionProvider.notifier).logout();
    await t.pumpAndSettle();
    await _login(t, '1234');
    expect(containerOf(t).read(tablesFilterProvider), TablesFilter.mine);
    expect(_selected(t, 'tables-filter-mine'), isTrue);
    expect(_opacityOf(t, 'table-tile-5'), 0.4);

    containerOf(t).read(sessionProvider.notifier).logout();
    await t.pumpAndSettle();
    await _login(t, '4711');
    expect(containerOf(t).read(tablesFilterProvider), TablesFilter.all);
    expect(_opacityOf(t, 'table-tile-3'), 1.0);
    expect(t.takeException(), isNull);
  });

  testWidgets('die Zahl an der Raumtaste zählt bei "Meine" nur die eigenen', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await pumpRestaurant(t);
    await setRooms(t, beispielRoomsOhnePlan());
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, anna, number: 3);
    await _order(t, chef, number: 5);
    await _order(t, chef, number: 6);

    String busy() => t.getSemantics(_key('room-tab-lokal')).label;
    expect(busy(), contains('3 Tische besetzt'));
    await _tap(t, 'tables-filter-mine');
    expect(busy(), contains('1 Tisch besetzt'));
    expect(_key('tables-filter'), findsOneWidget);
    expect(_opacityOf(t, 'table-tile-5'), 0.4);
    await _tap(t, 'tables-filter-all');
    expect(busy(), contains('3 Tische besetzt'));
    semantics.dispose();
  });

  testWidgets('im Plan: fremde Tische und fremde Theken abgeblendet', (
    t,
  ) async {
    await pumpRestaurant(t);
    await setRooms(t, beispielRooms());
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, anna, number: 1);
    await _order(t, chef, number: 2);
    await _order(t, chef, number: 7);
    await _order(t, chef, number: 1, kind: OrderKind.counter);

    await _tap(t, 'tables-filter-mine');
    expect(_opacityOf(t, 'plan-table-1'), 1.0);
    expect(_opacityOf(t, 'plan-table-2'), 0.4);
    expect(_opacityOf(t, 'plan-table-3'), 1.0, reason: 'frei');
    expect(_opacityOf(t, 'plan-rest-7'), 0.4);
    expect(_opacityOf(t, 'counter-tile-1'), 0.4);
    // Der Vorlesesatz bleibt, wie er ist, und die Fläche tippt.
    await _tap(t, 'plan-table-2');
    expect(_key('tables-screen'), findsNothing);
  });

  testWidgets('die zweite Person verschwindet: Tasten weg, nichts abgeblendet', (
    t,
  ) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, anna, number: 3);
    await _order(t, chef, number: 5);
    await _tap(t, 'tables-filter-mine');
    expect(_opacityOf(t, 'table-tile-5'), 0.4);

    await ordersOf(t).handOver('bestellung-table-5', to: anna, by: anna);
    await t.pumpAndSettle();
    expect(_key('tables-filter'), findsNothing);
    expect(_opacityOf(t, 'table-tile-5'), 1.0);
    expect(_opacityOf(t, 'table-tile-3'), 1.0);
  });

  testWidgets('1024 x 600, Schrift 1,3, sechs Räume, Arabisch: die Tasten sind '
      'ganz im Bild', (t) async {
    await pumpChefRooms(
      t,
      size: const Size(1024, 600),
      textScale: 1.3,
      language: AppLanguage.ar,
      rooms: [
        Room(key: roomKeys[0], first: 1, count: 12),
        for (var i = 1; i < 6; i++)
          Room(key: roomKeys[i], first: 11 + i * 2, count: 2),
      ],
    );
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef, number: 1);
    await _order(t, anna, number: 2);
    expect(_key('room-tab-${roomKeys[5]}'), findsOneWidget);
    final screen = t.getRect(_key('tables-screen'));
    for (final k in ['tables-filter-all', 'tables-filter-mine']) {
      final r = t.getRect(_key(k));
      expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), isTrue,
          reason: '$k $r in $screen');
    }
    expect(t.takeException(), isNull);
  });
}
