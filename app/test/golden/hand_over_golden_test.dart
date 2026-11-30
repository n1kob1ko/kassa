import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

// Bildvergleich von "Tisch übergeben" (Stufe 4a, Task 4): das Blatt mit den
// Personen und die Zeile unter "Mehr". Neu erzeugen mit
// `flutter test --update-goldens test/golden/hand_over_golden_test.dart`.

/// Tisch 5 gehört dem Chef; dazu Anna und vier weitere Personen (eine
/// davon Chefin). Öffnet
/// Tisch 5 und tippt "Mehr"; mit [sheet] auch "Tisch übergeben".
Future<void> _scene(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
  bool sheet = true,
}) async {
  await pumpKassa(
    t,
    overrides: await memoryOverrides(
      clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
    ),
    size: size,
    brightness: brightness,
    textScale: textScale,
    pin: '4711',
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
    ),
  );
  final staff = containerOf(t).read(staffRepositoryProvider);
  for (final (name, pin) in [
    ('Berta', '2001'),
    ('Dora', '2002'),
    ('Emil', '2003'),
    ('Fritz', '2004'),
  ]) {
    // Dora ist die zweite Chefin: so steht auch "Chef" im Bild.
    await staff.create(
      name: name,
      pin: pin,
      role: name == 'Dora' ? StaffRole.chef : StaffRole.staff,
    );
  }
  final chef = await staffOf(t, '4711');
  await ordersOf(t).placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r1',
    lines: const Cart.empty().add(cola).add(teigtaschen),
    staff: chef,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
  await _tap(t, 'table-tile-5');
  await _tap(t, 'order-more');
  if (sheet) await _tap(t, 'order-more-hand-over');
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
  testWidgets('Blatt "Tisch übergeben", hell', (t) async {
    await _scene(t);
    await _expectImage(t, 'uebergeben_blatt_hell');
  });

  testWidgets('Blatt "Tisch übergeben", dunkel', (t) async {
    await _scene(t, brightness: Brightness.dark);
    await _expectImage(t, 'uebergeben_blatt_dunkel');
  });

  testWidgets('Blatt "Tisch übergeben", 1024 x 600, Schrift 1,3', (t) async {
    await _scene(t, size: const Size(1024, 600), textScale: 1.3);
    await _expectImage(t, 'uebergeben_blatt_klein');
  });

  testWidgets('Blatt "Tisch übergeben", arabisch', (t) async {
    await _scene(t, language: AppLanguage.ar);
    await _expectImage(t, 'uebergeben_blatt_arabisch');
  });

  testWidgets('"Mehr" mit der Zeile "Tisch übergeben", hell', (t) async {
    await _scene(t, sheet: false);
    await _expectImage(t, 'mehr_uebergeben_hell');
  });
}
