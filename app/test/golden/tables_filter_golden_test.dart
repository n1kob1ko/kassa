import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/domain/staff.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/rooms.dart';

// Bilder der Tischübersicht mit dem Filter "Meine" (Stufe 4a, Task 6).
// Neu erzeugen mit
// `flutter test --update-goldens test/golden/tables_filter_golden_test.dart`.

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
    lines: const Cart.empty().add(cola).add(teigtaschen),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
}

/// Anna (angemeldet) hat Tisch 3 und die Theke 2, der Chef Tisch 5, 6 und die
/// Theke 1; der Filter steht auf "Meine".
Future<void> _fill(WidgetTester t) async {
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  await _order(t, anna, number: 3);
  await _order(t, chef, number: 5);
  await _order(t, chef, number: 6);
  await _order(t, anna, number: 2, kind: OrderKind.counter);
  await _order(t, chef, number: 1, kind: OrderKind.counter);
  await t.tap(find.byKey(const Key('tables-filter-mine')));
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('Übersicht mit "Meine" (hell)', (t) async {
    await pumpRestaurant(t);
    await _fill(t);
    await _look(t, 'tische_meine_hell');
  });

  testWidgets('Übersicht mit "Meine" (1024 x 600, große Schrift, Räume)', (
    t,
  ) async {
    await pumpRestaurant(
      t,
      size: const Size(1024, 600),
      textScale: 1.3,
    );
    await setRooms(t, [
      Room(key: roomKeys[0], first: 1, count: 12),
      for (var i = 1; i < 6; i++)
        Room(key: roomKeys[i], first: 11 + i * 2, count: 2),
    ]);
    await _fill(t);
    await _look(t, 'tische_meine_klein');
  });

  testWidgets('Plan mit "Meine" (hell)', (t) async {
    await pumpRestaurant(t);
    await setRooms(t, beispielRooms());
    await _fill(t);
    await _look(t, 'tischplan_meine_hell');
  });

  testWidgets('Übersicht mit "Meine" (Arabisch)', (t) async {
    await pumpRestaurant(t);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    await _fill(t);
    await _look(t, 'tische_meine_arabisch');
  });
}
