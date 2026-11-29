import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

// Bildvergleich der Übersicht "Tische" und von "Sofort kassieren" im
// Restaurant. Neu erzeugen mit
// `flutter test --update-goldens test/golden/tables_golden_test.dart`.

/// Ein Abend im Restaurant: Tisch 2 nur boniert (nicht bestellt), Tisch 5
/// mit Zwischenrechnung und einem Küchenbon, der fehlt, Tisch 7 mit offener
/// Kartenzahlung, Tisch 9 ruhig, eine Bestellung an der Theke und zwei
/// Zeilen im Sofort-Bon.
Future<void> _evening(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  final clock = FixedClock(DateTime(2026, 11, 17, 18, 12));
  await pumpKassa(
    t,
    overrides: await memoryOverrides(clock: clock),
    size: size,
    brightness: brightness,
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
    ),
  );
  final orders = ordersOf(t);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  Future<void> printedAll(String orderId) async {
    for (final s in await slips.forOrder(orderId)) {
      await slips.setState(s.id, KitchenSlipState.printed);
    }
  }

  await tableOrder(orders, number: 9, staff: chef);
  await printedAll('bestellung-tisch-9');
  clock.value = DateTime(2026, 11, 17, 18, 42);
  await tisch5(orders, staff: anna);
  await printedAll(tisch5Id);
  final last = (await slips.forOrder(tisch5Id)).last;
  await slips.setState(last.id, KitchenSlipState.failed);
  await orders.recordInterim(tisch5Id, staff: anna);
  clock.value = DateTime(2026, 11, 17, 19, 5);
  final seven = await tableOrder(orders, number: 7, staff: chef);
  await printedAll(seven.id);
  await orders.lockForPayment(cart: billOf(seven), paymentId: 'z-7');
  clock.value = DateTime(2026, 11, 17, 19, 20);
  await orders.saveDraft(
    orderId: 'tisch-2',
    kind: OrderKind.table,
    number: 2,
    draft: const Cart.empty().add(cola).add(teigtaschen),
    staff: anna,
  );
  await orders.saveDraft(
    orderId: 'theke-1',
    kind: OrderKind.counter,
    number: 1,
    draft: const Cart.empty().add(cola),
    staff: anna,
  );
  await t.pumpAndSettle();
  // Zwei Zeilen im Sofort-Bon.
  await t.tap(find.byKey(const Key('instant-sale')));
  await t.pumpAndSettle();
  await tapItem(t, 'cola');
  await tapItem(t, 'teigtaschen');
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('back-to-tables')));
  await t.pumpAndSettle();
}

/// Dazu: Tisch 3 hatte Teigtaschen, der Gast ist gegangen ("Alles Offene
/// stornieren"), und der Zettel "STORNO" ist gescheitert. Die Bestellung ist
/// zu Ende; der Hinweis steht oben in der Übersicht.
Future<void> _withClosedMissing(WidgetTester t) async {
  final orders = ordersOf(t);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  final anna = await staffOf(t);
  await orders.placeRound(
    orderId: 'tisch-3',
    kind: OrderKind.table,
    number: 3,
    roundId: 'tisch-3-runde-1',
    lines: const Cart.empty().add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  for (final s in await slips.forOrder('tisch-3')) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  final done = await orders.cancelAllOpen(
    'tisch-3',
    reason: CancelReason.notPaid,
    staff: anna,
    kitchenOn: true,
  );
  await slips.setState(done.slip!.id, KitchenSlipState.failed);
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
  testWidgets('Tische (hell)', (t) async {
    await _evening(t);
    await _expectImage(t, 'tische_hell');
  });

  testWidgets('Tische (dunkel)', (t) async {
    await _evening(t, brightness: Brightness.dark);
    await _expectImage(t, 'tische_dunkel');
  });

  testWidgets('Tische 1024 x 600 (hell)', (t) async {
    await _evening(t, size: const Size(1024, 600));
    await _expectImage(t, 'tische_klein_hell');
  });

  testWidgets('Tische 1024 x 600 (dunkel)', (t) async {
    await _evening(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _expectImage(t, 'tische_klein_dunkel');
  });

  testWidgets('Tische Arabisch (hell)', (t) async {
    await _evening(t, language: AppLanguage.ar);
    await _expectImage(t, 'tische_arabisch_hell');
  });

  testWidgets('Tische Arabisch 1024 x 600 (dunkel)', (t) async {
    await _evening(
      t,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
      language: AppLanguage.ar,
    );
    await _expectImage(t, 'tische_arabisch_klein_dunkel');
  });

  testWidgets('Tische mit Küchenbon einer beendeten Bestellung (hell)', (
    t,
  ) async {
    await _evening(t);
    await _withClosedMissing(t);
    await _expectImage(t, 'tische_kuechenbon_hell');
  });

  testWidgets('Tische mit Küchenbon einer beendeten Bestellung (dunkel)', (
    t,
  ) async {
    await _evening(t, brightness: Brightness.dark);
    await _withClosedMissing(t);
    await _expectImage(t, 'tische_kuechenbon_dunkel');
  });

  testWidgets('Tische mit Küchenbon einer beendeten Bestellung 1024 x 600 '
      '(hell)', (t) async {
    await _evening(t, size: const Size(1024, 600));
    await _withClosedMissing(t);
    await _expectImage(t, 'tische_kuechenbon_klein_hell');
  });

  testWidgets('Tische mit Küchenbon einer beendeten Bestellung 1024 x 600 '
      '(dunkel)', (t) async {
    await _evening(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _withClosedMissing(t);
    await _expectImage(t, 'tische_kuechenbon_klein_dunkel');
  });

  testWidgets('Sofort kassieren mit Taste "Tische" (hell)', (t) async {
    await _evening(t);
    await t.tap(find.byKey(const Key('instant-sale')));
    await t.pumpAndSettle();
    await _expectImage(t, 'tische_sofort_hell');
  });

  testWidgets('Sofort kassieren Arabisch 1024 x 600 (dunkel)', (t) async {
    await _evening(
      t,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
      language: AppLanguage.ar,
    );
    await t.tap(find.byKey(const Key('instant-sale')));
    await t.pumpAndSettle();
    await _expectImage(t, 'tische_sofort_arabisch_klein_dunkel');
  });
}
