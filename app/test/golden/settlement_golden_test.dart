import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/sales.dart' show cartCard;

// Bilder des Blatts "Abrechnung", von "Meine Abrechnung" in "Bons" und der
// Karte "Mitarbeiter heute" im Abschluss (Stufe 4a, Task 9). Neu erzeugen mit
// `flutter test --update-goldens test/golden/settlement_golden_test.dart`.

Finder _key(String key) => find.byKey(Key(key));

Future<void> _cash(WidgetTester t, String id, Staff staff, Cart cart) async {
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: id,
        cart: cart,
        givenCents: cart.totalCents,
        staff: staff,
      );
}

Future<void> _card(
  WidgetTester t,
  String id,
  Staff staff, {
  int tipCents = 0,
}) async {
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCardSale(
        saleId: id,
        cart: cartCard,
        staff: staff,
        provider: 'sumup',
        txCode: 'TX-$id',
        cardScheme: 'VISA',
        cardLast4: '4242',
        tipCents: tipCents,
      );
}

Future<void> _table(WidgetTester t, Staff staff, int number) async {
  await ordersOf(t).placeRound(
    orderId: 'bestellung-table-$number',
    kind: OrderKind.table,
    number: number,
    roundId: 'runde-$number',
    lines: const Cart.empty().add(cola).add(teigtaschen),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
}

/// Anna (angemeldet): vier Bons bar, einer Karte mit Trinkgeld, ein Storno,
/// zwei offene Tische. Der Chef hat einen Bon.
Future<void> _fill(WidgetTester t, {bool tipPayout = false}) async {
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  final one = const Cart.empty().add(cola);
  final two = const Cart.empty().add(cola).add(teigtaschen);
  await _cash(t, 'a1', anna, one);
  await _cash(t, 'a2', anna, two);
  await _cash(t, 'a3', anna, two);
  await _cash(t, 'a4', anna, one);
  await _card(t, 'a5', anna, tipCents: 320);
  await _cash(t, 'a6', anna, one);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .voidReceipt('a6', staff: chef);
  await _cash(t, 'c1', chef, one);
  await _table(t, anna, 3);
  await _table(t, anna, 4);
  if (tipPayout) {
    await setSettings(t, (s) => s.copyWith(tipPayoutCash: true));
  }
  await t.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester t) async {
  await t.tap(_key('tab-Bons'));
  await t.pumpAndSettle();
  await t.tap(_key('bons-my-settlement'));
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
  testWidgets('Blatt "Abrechnung" (hell)', (t) async {
    await pumpRestaurant(t);
    await _fill(t);
    await _openSheet(t);
    await _look(t, 'abrechnung_blatt_hell');
  });

  testWidgets('Blatt "Abrechnung" (dunkel)', (t) async {
    await pumpRestaurant(t, brightness: Brightness.dark);
    await _fill(t);
    await _openSheet(t);
    await _look(t, 'abrechnung_blatt_dunkel');
  });

  testWidgets('Blatt "Abrechnung" (1024 x 600, große Schrift)', (t) async {
    await pumpRestaurant(t, size: const Size(1024, 600), textScale: 1.3);
    await _fill(t);
    await _openSheet(t);
    await _look(t, 'abrechnung_blatt_klein');
  });

  testWidgets('Blatt "Abrechnung" (Arabisch)', (t) async {
    await pumpRestaurant(t);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    await _fill(t);
    await _openSheet(t);
    await _look(t, 'abrechnung_blatt_arabisch');
  });

  testWidgets('Blatt "Abrechnung" mit Trinkgeld, das noch offen ist', (
    t,
  ) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    await _card(t, 'a1', anna, tipCents: 820);
    await _cash(t, 'a2', anna, const Cart.empty().add(cola));
    await setSettings(t, (s) => s.copyWith(tipPayoutCash: true));
    await _openSheet(t);
    await _look(t, 'abrechnung_blatt_trinkgeld_offen_hell');
  });

  testWidgets('Abschluss mit der Karte "Mitarbeiter heute"', (t) async {
    await pumpRestaurant(t);
    await _fill(t);
    await containerOf(t).read(sessionProvider.notifier).login('4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await t.pumpAndSettle();
    await openClose(t);
    expect(_key('close-staff-card'), findsOneWidget);
    // Die Karte steht unter Einnahmen und Geldlade: ins Bild rollen.
    await t.ensureVisible(_key('close-staff-card'));
    await t.pumpAndSettle();
    await _look(t, 'abschluss_mitarbeiter_heute_hell');
  });

  testWidgets('"Bons" mit "Meine Abrechnung"', (t) async {
    await pumpRestaurant(t);
    await _fill(t);
    await t.tap(_key('tab-Bons'));
    await t.pumpAndSettle();
    await _look(t, 'bons_meine_abrechnung_hell');
  });
}
