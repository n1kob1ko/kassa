import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

// Bildvergleich von "Zahlen" in der Bestellung: die Wahl "Alles" oder
// "Getrennt" und das Aufteilen (Restaurant). Neu erzeugen mit
// `flutter test --update-goldens test/golden/order_split_golden_test.dart`.

/// Tisch 5: Runde 1 um 18:42 (2 × Cola, Huhn Bowl XXL mit Nudeln), Runde 2
/// um 19:05 (2 × Teigtaschen), Küchenbons gedruckt. Öffnet die Bestellung
/// und tippt "Zahlen".
Future<Order> _choice(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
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
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
    ),
  );
  final orders = ordersOf(t);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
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
  final placed = await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r2',
    lines: const Cart.empty().add(teigtaschen).add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  for (final s in await slips.forOrder(tisch5Id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  clock.value = DateTime(2026, 11, 17, 19, 40);
  await t.pumpAndSettle();
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  return placed.order;
}

/// Wie [_choice], dann "Getrennt"; danach je Artikel in [take] ein Tipp
/// links.
Future<void> _split(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
  List<String> take = const ['cola', 'teigtaschen'],
}) async {
  final order = await _choice(
    t,
    size: size,
    brightness: brightness,
    language: language,
  );
  await _tap(t, 'pay-split');
  for (final itemId in take) {
    await _tap(t, 'split-table-${lineOfItem(order, itemId).id}');
  }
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

void main() {
  testWidgets('Zahlen: Wahl "Alles" oder "Getrennt" (hell)', (t) async {
    await _choice(t);
    expect(find.byKey(const Key('pay-choice')), findsOneWidget);
    await _expectImage(t, 'zahlen_wahl_hell');
  });

  testWidgets('Getrennt: Stück auf beiden Seiten (hell)', (t) async {
    await _split(t);
    await _expectImage(t, 'getrennt_hell');
  });

  testWidgets('Getrennt 1024 x 600 (dunkel)', (t) async {
    await _split(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _expectImage(t, 'getrennt_klein_dunkel');
  });

  testWidgets('Getrennt Arabisch (hell)', (t) async {
    await _split(t, language: AppLanguage.ar);
    await _expectImage(t, 'getrennt_arabisch_hell');
  });

  testWidgets('Getrennt: leere Rechnung, "Weiter" gesperrt (hell)', (t) async {
    await _split(t, take: const []);
    await _expectImage(t, 'getrennt_leer_hell');
  });
}
