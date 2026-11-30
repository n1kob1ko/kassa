import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/sales.dart' show cartCard;

// Bilder des Blatts "Abrechnung" mit der Taste "Drucken" (Stufe 4a, Task 10),
// mit eingerichtetem Bondrucker. Neu erzeugen mit
// `flutter test --update-goldens test/golden/settlement_print_golden_test.dart`.

Finder _key(String key) => find.byKey(Key(key));

Future<void> _cash(WidgetTester t, String id, Staff staff) async {
  final cart = const Cart.empty().add(cola);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: id,
        cart: cart,
        givenCents: cart.totalCents,
        staff: staff,
      );
}

/// Anna (angemeldet): zwei Bons bar, einer Karte mit Trinkgeld, ein Storno,
/// zwei offene Tische; der Drucker ist eingerichtet, das Blatt ist offen.
Future<void> _open(WidgetTester t, {required bool tipOwed}) async {
  await setUpPrinter(t);
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  await _cash(t, 'a1', anna);
  await _cash(t, 'a2', anna);
  await _cash(t, 'a3', anna);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .voidReceipt('a3', staff: chef);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCardSale(
        saleId: 'a4',
        cart: cartCard,
        staff: anna,
        provider: 'sumup',
        txCode: 'TX-a4',
        cardScheme: 'VISA',
        cardLast4: '4242',
        tipCents: tipOwed ? 820 : 320,
      );
  for (final n in [3, 4]) {
    await ordersOf(t).placeRound(
      orderId: 'bestellung-table-$n',
      kind: OrderKind.table,
      number: n,
      roundId: 'runde-$n',
      lines: const Cart.empty().add(cola).add(teigtaschen),
      staff: anna,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
  }
  await setSettings(t, (s) => s.copyWith(tipPayoutCash: tipOwed));
  await t.pumpAndSettle();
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
  testWidgets('Blatt "Abrechnung" mit "Drucken" (hell)', (t) async {
    await pumpRestaurant(t);
    await _open(t, tipOwed: false);
    expect(_key('settlement-voided'), findsOneWidget);
    expect(_key('settlement-open'), findsOneWidget);
    expect(t.getSize(_key('settlement-print')).height, greaterThanOrEqualTo(56));
    await _look(t, 'abrechnung_blatt_drucken_hell');
  });

  testWidgets('Blatt "Abrechnung" mit "Drucken" (1024 x 600, Schrift 1,3, '
      'Trinkgeld offen)', (t) async {
    await pumpRestaurant(t, size: const Size(1024, 600), textScale: 1.3);
    await _open(t, tipOwed: true);
    expect(_key('settlement-tip-owed'), findsOneWidget);
    expect(_key('settlement-voided'), findsOneWidget);
    expect(_key('settlement-open'), findsOneWidget);
    final screen = Offset.zero & const Size(1024, 600);
    final due = t.getRect(_key('settlement-cash-due-amount'));
    final owed = t.getRect(_key('settlement-tip-owed'));
    final button = t.getRect(_key('settlement-print'));
    for (final r in [due, owed, button]) {
      expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), true);
    }
    expect(due.overlaps(button), isFalse);
    expect(owed.overlaps(button), isFalse);
    expect(button.height, greaterThanOrEqualTo(56));
    await _look(t, 'abrechnung_blatt_drucken_klein');
  });
}
