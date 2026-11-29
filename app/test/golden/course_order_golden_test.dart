import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/settings_pump.dart';

// Bilder der Gänge: die Bestellung mit Trennlinien in "Neu" und der Marke
// "wartet" in "Bestellt", und der Schalter in den Einstellungen. Neu erzeugen
// mit `flutter test --update-goldens test/golden/course_order_golden_test.dart`.

/// Tisch 5: Runde 1 mit Cola und Teigtaschen sofort und der Huhn Bowl im
/// 2. Gang (wartet); in "Neu" Cola, "Nächster Gang", Teigtaschen und eine
/// offene letzte Trennlinie (3. Gang).
Future<void> _table5(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
  double textScale = 1.0,
}) async {
  final clock = FixedClock(DateTime(2026, 11, 17, 18, 42));
  await pumpKassa(
    t,
    overrides: await memoryOverrides(clock: clock),
    size: size,
    brightness: brightness,
    textScale: textScale,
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
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r1',
    lines: const Cart.empty()
        .add(cola)
        .add(teigtaschen)
        .nextCourse(1)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: anna,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await orders.saveDraft(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    draft: const Cart.empty()
        .add(cola)
        .nextCourse(1)
        .add(teigtaschen)
        .nextCourse(1),
    staff: anna,
  );
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('table-tile-5')));
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  expect(find.byKey(const Key('order-header')), findsOneWidget);
  expect(find.byKey(const Key('next-course')), findsOneWidget);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('Gänge in der Bestellung (hell)', (t) async {
    await _table5(t);
    await _look(t, 'gaenge_bestellung_hell');
  });

  testWidgets('Gänge in der Bestellung (dunkel)', (t) async {
    await _table5(t, brightness: Brightness.dark);
    await _look(t, 'gaenge_bestellung_dunkel');
  });

  testWidgets('Gänge in der Bestellung, 1024 x 600 (hell)', (t) async {
    await _table5(t, size: const Size(1024, 600));
    await _look(t, 'gaenge_bestellung_klein_hell');
  });

  testWidgets('Gänge in der Bestellung, große Schrift (hell)', (t) async {
    await _table5(t, textScale: 1.5);
    await _look(t, 'gaenge_bestellung_gross_hell');
  });

  testWidgets('Gänge in der Bestellung, Arabisch (hell)', (t) async {
    await _table5(t, language: AppLanguage.ar);
    await _look(t, 'gaenge_bestellung_arabisch');
  });

  testWidgets('Einstellungen: Schalter "Gänge" mit Sperre (hell)', (t) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => s.copyWith(
        registerKind: RegisterKind.restaurant,
        coursesEnabled: true,
      ),
    );
    final orders = ordersOf(t);
    final anna = await staffOf(t);
    await orders.placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
      staff: anna,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('courses-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('courses-toggle')));
    await t.pumpAndSettle();
    await Scrollable.ensureVisible(
      t.element(find.byKey(const Key('courses-blocked'))),
      alignment: 0.6,
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/gaenge_einstellungen_hell.png'),
    );
  });
}
