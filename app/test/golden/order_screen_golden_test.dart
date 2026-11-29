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

// Bildvergleich der Bestellung am Bildschirm (Restaurant). Neu erzeugen mit
// `flutter test --update-goldens test/golden/order_screen_golden_test.dart`.

/// Tisch 5 am Abend: Runde 1 um 18:42 (2 × Cola, Huhn Bowl XXL mit Nudeln),
/// Runde 2 um 19:05 (Teigtaschen, eine Cola, die falsch boniert und
/// storniert ist). Mit [draft] liegen Teigtaschen und eine Cola unter "Neu",
/// mit [kitchenMissing] ist der Zettel der zweiten Runde nicht gedruckt.
Future<void> _table5(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
  bool draft = true,
  bool kitchenMissing = false,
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
  final chef = await staffOf(t, '4711');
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
  final second = await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r2',
    lines: const Cart.empty().add(teigtaschen).add(teigtaschen).add(cola),
    staff: chef,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  final cola2 = second.order.rounds.last.lines.firstWhere(
    (l) => l.snapshot.itemId == 'cola',
  );
  await orders.cancel(
    tisch5Id,
    lineId: cola2.id,
    quantity: 1,
    reason: CancelReason.wrongEntry,
    staff: chef,
    kitchenOn: false,
  );
  final all = await slips.forOrder(tisch5Id);
  for (final s in all) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  if (kitchenMissing) {
    await slips.setState(all.last.id, KitchenSlipState.failed);
  }
  if (draft) {
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty().add(teigtaschen).add(cola),
      staff: anna,
    );
  }
  clock.value = DateTime(2026, 11, 17, 19, 20);
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('table-tile-5')));
  await t.pumpAndSettle();
}

Future<void> _expectImage(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  expect(find.byKey(const Key('order-header')), findsOneWidget);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('Bestellung mit "Neu" (hell)', (t) async {
    await _table5(t);
    await _expectImage(t, 'bestellung_hell');
  });

  testWidgets('Bestellung mit "Neu" (dunkel)', (t) async {
    await _table5(t, brightness: Brightness.dark);
    await _expectImage(t, 'bestellung_dunkel');
  });

  testWidgets('Bestellung 1024 x 600 (hell)', (t) async {
    await _table5(t, size: const Size(1024, 600));
    await _expectImage(t, 'bestellung_klein_hell');
  });

  testWidgets('Bestellung 1024 x 600 (dunkel)', (t) async {
    await _table5(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _expectImage(t, 'bestellung_klein_dunkel');
  });

  testWidgets('Bestellung Arabisch (hell)', (t) async {
    await _table5(t, language: AppLanguage.ar);
    await _expectImage(t, 'bestellung_arabisch_hell');
  });

  testWidgets('Bestellung Arabisch 1024 x 600 (dunkel)', (t) async {
    await _table5(
      t,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
      language: AppLanguage.ar,
    );
    await _expectImage(t, 'bestellung_arabisch_klein_dunkel');
  });

  testWidgets('Bestellung ohne "Neu": "Zahlen", Küchenbon fehlt (hell)', (
    t,
  ) async {
    await _table5(t, draft: false, kitchenMissing: true);
    await _expectImage(t, 'bestellung_zahlen_kuechenbon_hell');
  });

  testWidgets('Bestellung ohne "Neu", Küchenbon fehlt, "Küchenbon noch '
      'einmal", Arabisch 1024 x 600 (dunkel)', (t) async {
    await _table5(
      t,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
      language: AppLanguage.ar,
      draft: false,
      kitchenMissing: true,
    );
    await t.tap(find.byKey(const Key('ordered-round-1')));
    await t.pumpAndSettle();
    await _expectImage(t, 'bestellung_zahlen_kuechenbon_arabisch_klein_dunkel');
  });
}
