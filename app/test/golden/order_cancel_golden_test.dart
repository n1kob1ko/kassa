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

// Bildvergleich des Blatts "Stornieren" in der Bestellung (Restaurant). Neu
// erzeugen mit
// `flutter test --update-goldens test/golden/order_cancel_golden_test.dart`.

/// Tisch 5: Runde 1 um 18:42 (2 × Cola, Huhn Bowl XXL mit Nudeln), Runde 2
/// um 19:05 (2 × Teigtaschen); Teigtaschen unter "Neu". Öffnet die
/// Bestellung und tippt die Zeile Huhn Bowl. Mit [chefOnly] darf nur der
/// Chef stornieren (angemeldet ist Anna).
Future<void> _sheet(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
  bool chefOnly = false,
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
      orderCancelChefOnly: chefOnly,
    ),
  );
  final orders = ordersOf(t);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  final anna = await staffOf(t);
  final first = await orders.placeRound(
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
    lines: const Cart.empty().add(teigtaschen).add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  for (final s in await slips.forOrder(tisch5Id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  await orders.saveDraft(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    draft: const Cart.empty().add(teigtaschen),
    staff: anna,
  );
  clock.value = DateTime(2026, 11, 17, 19, 20);
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('table-tile-5')));
  await t.pumpAndSettle();
  final bowl = find.byKey(
    Key('ordered-line-${lineOfItem(first.order, 'huhn-bowl').id}'),
  );
  await t.ensureVisible(bowl);
  await t.pumpAndSettle();
  await t.tap(bowl);
  await t.pumpAndSettle();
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
  testWidgets('Stornieren, Grund gewählt (hell)', (t) async {
    await _sheet(t);
    await _tap(t, 'cancel-reason-complaint');
    expect(find.byKey(const Key('cancel-sheet')), findsOneWidget);
    await _expectImage(t, 'storno_hell');
  });

  testWidgets('Stornieren 1024 x 600 (dunkel)', (t) async {
    await _sheet(t, size: const Size(1024, 600), brightness: Brightness.dark);
    expect(find.byKey(const Key('cancel-sheet')), findsOneWidget);
    await _expectImage(t, 'storno_klein_dunkel');
  });

  testWidgets('Stornieren: "Nur Chef" (hell)', (t) async {
    await _sheet(t, chefOnly: true);
    expect(find.byKey(const Key('cancel-chef-only')), findsOneWidget);
    await _expectImage(t, 'storno_nur_chef_hell');
  });

  testWidgets('Stornieren: Rückfrage "Alles Offene" (hell)', (t) async {
    await _sheet(t);
    await _tap(t, 'cancel-all-open');
    expect(find.byKey(const Key('cancel-all-confirm')), findsOneWidget);
    await _expectImage(t, 'storno_alles_offene_hell');
  });

  testWidgets('Stornieren Arabisch, Grund gewählt (hell)', (t) async {
    await _sheet(t, language: AppLanguage.ar);
    await _tap(t, 'cancel-reason-guestDeclined');
    await _expectImage(t, 'storno_arabisch_hell');
  });

  testWidgets('Stornieren Arabisch, Rückfrage "Alles Offene" 1024 x 600 '
      '(dunkel)', (t) async {
    await _sheet(
      t,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
      language: AppLanguage.ar,
    );
    await _tap(t, 'cancel-all-open');
    await _expectImage(t, 'storno_alles_offene_arabisch_klein_dunkel');
  });
}
