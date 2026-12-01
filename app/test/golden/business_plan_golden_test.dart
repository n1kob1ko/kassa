import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/business_plan.dart';
import '../support/demo_fixtures.dart' show cola;
import '../support/kassa_pump.dart' show containerOf, setSettings;
import '../support/orders.dart';
import '../support/settings_pump.dart';

// Bilder der Karte "Art der Kassa" mit dem Angebot des Betriebs (1.19.0).
// Neu erzeugen mit
// `flutter test --update-goldens test/golden/business_plan_golden_test.dart`.

Future<void> _top(WidgetTester t) async {
  await Scrollable.ensureVisible(
    t.element(find.byKey(const Key('register-kind-section'))),
    alignment: 0.05,
  );
  await t.pumpAndSettle();
}

Future<void> _openTable(WidgetTester t, int number) async {
  final orders = containerOf(t).read(orderRepositoryProvider);
  await t.runAsync(() async {
    await orders.placeRound(
      orderId: 'bestellung-tisch-$number',
      kind: OrderKind.table,
      number: number,
      roundId: 'tisch-$number-runde-1',
      lines: const Cart.empty().add(cola),
      staff: orderStaff,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
  });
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
  for (final (name, brightness) in [
    ('hell', Brightness.light),
    ('dunkel', Brightness.dark),
  ]) {
    testWidgets('Angebot Imbiss: Restaurant gesperrt ($name)', (t) async {
      await pumpSettings(t, brightness: brightness);
      await setPlan(t, 'imbiss');
      await _top(t);
      await _look(t, 'einstellungen_angebot_imbiss_$name');
    });
  }

  testWidgets('Angebot Imbiss, noch 2 Bestellungen offen (hell)', (t) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant),
    );
    await _openTable(t, 3);
    await _openTable(t, 8);
    await setPlan(t, 'imbiss');
    await _top(t);
    await _look(t, 'einstellungen_angebot_imbiss_offen_hell');
  });

  testWidgets('Angebot Restaurant (hell)', (t) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant),
    );
    await setPlan(t, 'restaurant');
    await _top(t);
    await _look(t, 'einstellungen_angebot_restaurant_hell');
  });

  testWidgets('Angebot Imbiss (Arabisch)', (t) async {
    await pumpSettings(t);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    await setPlan(t, 'imbiss');
    await _top(t);
    await _look(t, 'einstellungen_angebot_imbiss_arabisch');
  });
}
