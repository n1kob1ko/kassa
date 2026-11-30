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

// Bildvergleich des Imbiss mit offener Bestellung: der Hinweis über dem Bon
// und die Übersicht der offenen Bestellungen. Neu erzeugen mit
// `flutter test --update-goldens test/golden/imbiss_open_orders_golden_test.dart`.

/// Imbiss mit einem Bon aus zwei Zeilen und [orders] offenen Bestellungen
/// (Tisch 5 mit Zwischenrechnung; mit zwei dazu Theke 1).
Future<void> _imbiss(
  WidgetTester t, {
  int orders = 1,
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpKassa(
    t,
    overrides: await memoryOverrides(
      clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
    ),
    size: size,
    brightness: brightness,
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.imbiss,
      tableCount: 12,
      language: language,
    ),
  );
  final anna = await staffOf(t);
  await tisch5(ordersOf(t), staff: anna);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(tisch5Id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  await ordersOf(t).recordInterim(tisch5Id, staff: anna);
  if (orders > 1) {
    await ordersOf(t).placeRound(
      orderId: 'theke-1',
      kind: OrderKind.counter,
      number: 1,
      roundId: 'theke-1-runde-1',
      lines: const Cart.empty().add(cola),
      staff: anna,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
  }
  await t.pumpAndSettle();
  await tapItem(t, 'cola');
  await tapItem(t, 'teigtaschen');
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
  testWidgets('Imbiss mit offener Bestellung (hell)', (t) async {
    await _imbiss(t);
    expect(find.byKey(const Key('open-orders-notice')), findsOneWidget);
    await _expectImage(t, 'imbiss_bestellung_offen_hell');
  });

  testWidgets('Imbiss mit offenen Bestellungen Arabisch 1024 x 600 (dunkel)', (
    t,
  ) async {
    await _imbiss(
      t,
      orders: 2,
      size: const Size(1024, 600),
      brightness: Brightness.dark,
      language: AppLanguage.ar,
    );
    expect(find.byKey(const Key('open-orders-notice')), findsOneWidget);
    await _expectImage(t, 'imbiss_bestellung_offen_arabisch_klein_dunkel');
  });

  testWidgets('Imbiss: Übersicht der offenen Bestellungen (hell)', (t) async {
    await _imbiss(t, orders: 2);
    await t.tap(find.byKey(const Key('open-orders-open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('open-orders-screen')), findsOneWidget);
    await _expectImage(t, 'imbiss_offene_bestellungen_hell');
  });
}
