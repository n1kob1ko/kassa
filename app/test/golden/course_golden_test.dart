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
import '../support/stations.dart';

// Bilder von "2. Gang abrufen" in der Bestellung und von "2. Gang wartet" an
// der Kachel. Neu erzeugen mit
// `flutter test --update-goldens test/golden/course_golden_test.dart`.
// (Der Schalter "Gänge" in den Einstellungen hat sein Bild schon:
// `gaenge_einstellungen_hell`.)

/// Das Restaurant am Abend mit 12 Tischen und Gängen an; Tisch 9 ruhig.
Future<void> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  final clock = FixedClock(DateTime(2026, 11, 17, 18, 42));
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
      coursesEnabled: true,
    ),
  );
}

/// Tisch 5: Cola sofort, Huhn Bowl im 2. Gang (wartet), der Rundenzettel ist
/// gedruckt; in "Neu" liegen Teigtaschen.
Future<void> _order(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  await _pump(t, size: size, brightness: brightness, language: language);
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  await placeWithCourses(orders, staff: anna);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(tisch5GaengeId)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  await orders.saveDraft(
    orderId: tisch5GaengeId,
    kind: OrderKind.table,
    number: 5,
    draft: const Cart.empty().add(teigtaschen),
    staff: anna,
  );
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('table-tile-5')));
  await t.pumpAndSettle();
}

/// Die Übersicht: Tisch 5 trägt alle fünf Zeichen (Kartenzahlung offen,
/// Küchenbon fehlt, 2. Gang wartet, Nicht bestellt, Zwischenrechnung), Tisch
/// 9 wartet auf das Dessert mit 0 €, Tisch 3 ist ruhig.
Future<void> _tables(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
}) async {
  await _pump(t, size: size, brightness: brightness);
  final orders = ordersOf(t);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  final anna = await staffOf(t);
  await tableOrder(orders, number: 3, staff: anna);
  for (final s in await slips.forOrder('bestellung-tisch-3')) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  // Tisch 9: alles bezahlt, der 2. Gang wartet noch.
  final nine = (await orders.placeRound(
    orderId: 'bestellung-tisch-9-gaenge',
    kind: OrderKind.table,
    number: 9,
    roundId: 'tisch-9-gaenge-runde-1',
    lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  )).order;
  for (final s in await slips.forOrder(nine.id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-tisch-9',
        cart: billOf(nine),
        givenCents: billOf(nine).totalCents,
        staff: anna,
      );
  await t.pumpAndSettle();
  // Tisch 5 mit allen fünf Zeichen.
  final five = await placeWithCourses(orders, staff: anna);
  for (final s in await slips.forOrder(five.id)) {
    await slips.setState(s.id, KitchenSlipState.failed);
  }
  await orders.recordInterim(five.id, staff: anna);
  await orders.saveDraft(
    orderId: five.id,
    kind: OrderKind.table,
    number: 5,
    draft: const Cart.empty().add(cola),
    staff: anna,
  );
  await orders.lockForPayment(
    cart: billOf(five, {'cola': 1}),
    paymentId: 'zahlung-5',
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

void main() {
  testWidgets('Bestellung mit "2. Gang abrufen" (hell)', (t) async {
    await _order(t);
    expect(find.byKey(const Key('call-course')), findsOneWidget);
    await _look(t, 'bestellung_gaenge_hell');
  });

  testWidgets('Bestellung mit "2. Gang abrufen" (dunkel)', (t) async {
    await _order(t, brightness: Brightness.dark);
    await _look(t, 'bestellung_gaenge_dunkel');
  });

  testWidgets('Bestellung mit "2. Gang abrufen", 1024 x 600 (hell)', (t) async {
    await _order(t, size: const Size(1024, 600));
    await _look(t, 'bestellung_gaenge_klein_hell');
  });

  testWidgets('Bestellung mit "2. Gang abrufen", Arabisch, 1024 x 600 '
      '(dunkel)', (t) async {
    await _order(
      t,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
      language: AppLanguage.ar,
    );
    await _look(t, 'bestellung_gaenge_arabisch_klein_dunkel');
  });

  testWidgets('Tische mit "2. Gang wartet" (hell)', (t) async {
    await _tables(t);
    expect(
      find.byKey(const Key('tile-waiting-$tisch5GaengeId')),
      findsOneWidget,
    );
    await _look(t, 'tische_gang_wartet_hell');
  });

  testWidgets('Tische mit "2. Gang wartet", 1024 x 600 (dunkel)', (t) async {
    await _tables(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _look(t, 'tische_gang_wartet_klein_dunkel');
  });
}
