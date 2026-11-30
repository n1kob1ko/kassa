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

// Bilder des Tischplans in der Übersicht "Tische". Neu erzeugen mit
// `flutter test --update-goldens test/golden/floor_plan_golden_test.dart`.

/// Lokal (1 bis 12, Plan für 1 bis 4) und Gastgarten (20 bis 27): im Lokal
/// sind Tisch 3 (im Plan) und Tisch 5 (darunter) besetzt, dazu Tisch 15
/// (gehört zu keinem Raum) und Theke 1.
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
    (s) => s.copyWith(rooms: beispielRooms(), language: language),
  );
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  await tableOrder(orders, number: 3, staff: anna);
  await tisch5(orders, staff: anna);
  await tableOrder(orders, number: 15, staff: anna);
  for (final id in ['bestellung-tisch-3', tisch5Id, 'bestellung-tisch-15']) {
    await _slips(t, id, KitchenSlipState.printed);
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

Future<void> _slips(WidgetTester t, String id, KitchenSlipState state) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(id)) {
    await slips.setState(s.id, state);
  }
}

/// Alle vier Zeichen im Plan: Tisch 1 mit offener Kartenzahlung, Tisch 2
/// mit fehlendem Küchenbon und wartendem Gang, Tisch 3 noch nicht bestellt,
/// Tisch 4 mit 1.234,50 €.
Future<void> _busy(WidgetTester t) async {
  await pumpRestaurant(t);
  await setRooms(t, beispielRooms());
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  final one = await tableOrder(orders, number: 1, staff: anna);
  await _slips(t, one.id, KitchenSlipState.printed);
  await orders.lockForPayment(cart: billOf(one), paymentId: 'z-1');
  final two = await orders.placeRound(
    orderId: 'bestellung-tisch-2',
    kind: OrderKind.table,
    number: 2,
    roundId: 'tisch-2-runde-1',
    lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  await _slips(t, two.order.id, KitchenSlipState.failed);
  await orders.saveDraft(
    orderId: 'tisch-3',
    kind: OrderKind.table,
    number: 3,
    draft: const Cart.empty().add(cola),
    staff: anna,
  );
  final four = await orders.placeRound(
    orderId: 'bestellung-tisch-4',
    kind: OrderKind.table,
    number: 4,
    roundId: 'tisch-4-runde-1',
    lines: Cart.empty().add(
      cola.copyWith(priceCents: 123450, depositCents: 0),
    ),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  await _slips(t, four.order.id, KitchenSlipState.printed);
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  expect(find.byKey(const Key('floor-plan')), findsOneWidget);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('Tischplan (hell)', (t) async {
    await _evening(t);
    await _look(t, 'tischplan_hell');
  });

  testWidgets('Tischplan (dunkel)', (t) async {
    await _evening(t, brightness: Brightness.dark);
    await _look(t, 'tischplan_dunkel');
  });

  testWidgets('Tischplan (1024 x 600, große Schrift)', (t) async {
    await _evening(t, size: const Size(1024, 600), textScale: 1.3);
    await _look(t, 'tischplan_klein');
  });

  testWidgets('Tischplan (Arabisch)', (t) async {
    await _evening(t, language: AppLanguage.ar);
    await _look(t, 'tischplan_arabisch');
  });

  testWidgets('Tischplan mit allen Zeichen (hell)', (t) async {
    await _busy(t);
    await _look(t, 'tischplan_besetzt_hell');
  });
}
