import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/rooms.dart';

// Bilder der Übersicht "Tische" mit Räumen und von "Tisch wechseln" nach
// Räumen. Neu erzeugen mit
// `flutter test --update-goldens test/golden/tables_rooms_golden_test.dart`.

/// Lokal (1 bis 12) und Gastgarten (20 bis 27): im Lokal sind Tisch 3 und
/// Tisch 5 besetzt, dazu Tisch 15 (gehört zu keinem Raum) und Theke 1; im
/// Gastgarten Tisch 21 und 22.
Future<void> _evening(
  WidgetTester t, {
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
  );
  await setSettings(
    t,
    (s) => s.copyWith(rooms: beispielRoomsOhnePlan(), language: language),
  );
  final orders = ordersOf(t);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  final anna = await staffOf(t);
  await tableOrder(orders, number: 3, staff: anna);
  await tisch5(orders, staff: anna);
  await tableOrder(orders, number: 15, staff: anna);
  await tableOrder(orders, number: 21, staff: anna);
  await tableOrder(orders, number: 22, staff: anna);
  for (final id in [
    'bestellung-tisch-3',
    tisch5Id,
    'bestellung-tisch-15',
    'bestellung-tisch-21',
    'bestellung-tisch-22',
  ]) {
    for (final s in await slips.forOrder(id)) {
      await slips.setState(s.id, KitchenSlipState.printed);
    }
  }
  await orders.saveDraft(
    orderId: 'theke-1',
    kind: OrderKind.counter,
    number: 1,
    draft: const Cart.empty().add(cola),
    staff: anna,
  );
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

Future<void> _openMove(WidgetTester t) async {
  for (final k in ['table-tile-5', 'order-more', 'order-more-move']) {
    await t.tap(find.byKey(Key(k)));
    await t.pumpAndSettle();
  }
  expect(find.byKey(const Key('move-table-sheet')), findsOneWidget);
}

void main() {
  testWidgets('Tische mit Räumen (hell)', (t) async {
    await _evening(t);
    await _look(t, 'tische_raeume_hell');
  });

  testWidgets('Tische mit Räumen (dunkel)', (t) async {
    await _evening(t, brightness: Brightness.dark);
    await t.tap(find.byKey(const Key('room-tab-gastgarten')));
    await t.pumpAndSettle();
    await _look(t, 'tische_raeume_dunkel');
  });

  testWidgets('Tische mit Räumen (1024 x 600, große Schrift)', (t) async {
    await _evening(t, size: const Size(1024, 600), textScale: 1.3);
    await _look(t, 'tische_raeume_klein');
  });

  testWidgets('Tische mit Räumen (Arabisch)', (t) async {
    await _evening(t, language: AppLanguage.ar);
    await _look(t, 'tische_raeume_arabisch');
  });

  testWidgets('Tisch wechseln nach Räumen (hell)', (t) async {
    await _evening(t);
    await _openMove(t);
    await _look(t, 'tisch_wechseln_raeume_hell');
  });

  testWidgets('Tisch wechseln nach Räumen (1024 x 600, große Schrift)', (
    t,
  ) async {
    await _evening(t, size: const Size(1024, 600), textScale: 1.3);
    await _openMove(t);
    await _look(t, 'tisch_wechseln_raeume_klein');
  });
}
