import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../features/handheld/handheld_cash_rig.dart';
import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart' show handheldRun, handheldTick;

// Bildvergleich "im Zweifel" am Handgerät (Stufe 4b-2a, Task 12, Spec 5.2),
// hochkant 360 x 640: die Tische mit der Zeile zu einer Zahlung im Zweifel
// hell und arabisch; die Zeile "bezahlt" (Tisch 7, frei) dunkel; die
// Bestellung an Tisch 5,
// gesperrt im Zweifel. Die Zahlung steht vorab in der Tabelle des
// Handgeräts; die Nachfrage bleibt ohne Antwort, damit sie im Zweifel
// bleibt. Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_pay_doubt_golden_test.dart`.

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

Future<void> _match(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/handgeraet_$name.png'),
  );
}

/// Tisch 5 und Tisch 6 (Anna, je zwei Gemüse Bowl mit Reis, 18,40 €); am
/// Handgerät eine Zahlung für Tisch [table] ([state]); Anna ist angemeldet,
/// die Tische stehen. Eine gebuchte Zahlung steht an einem Tisch ohne
/// Bestellung (die Kassa hat ihn ganz kassiert, er ist frei).
Future<CashRegister> _tables(
  WidgetTester t, {
  int table = 5,
  HandheldPaymentState state = HandheldPaymentState.sent,
  Brightness brightness = Brightness.light,
  AppLanguage? language,
}) async {
  final register = await startCashRegister(t);
  for (final n in [5, 6]) {
    await handheldRun(
      t,
      register.placeAtRegister(
        orderId: 'tisch-$n',
        number: n,
        lines: const Cart.empty()
            .add(
              demo.catalog.item('gemuese-bowl'),
              options: [demo.normal, demo.reis],
              lineId: 'bowl',
            )
            .setQuantity('bowl', 2),
      ),
    );
  }
  final app = await CashHandheldApp.pair(t, register, language: language);
  app.muted = true;
  await app.seed(
    HandheldPaymentRecord(
      receiptId: 'bon-$table',
      commandId: 'auftrag-$table',
      orderId: 'tisch-$table',
      orderKind: OrderKind.table,
      orderNumber: table,
      units: const [(lineId: 'bowl', quantity: 2)],
      dueCents: 1840,
      givenCents: 2000,
      staffId: register.anna.id,
      sentAt: DateTime(2026, 12, 1, 16, 50),
      state: HandheldPaymentState.sent,
    ),
    state: state,
    answer: state == HandheldPaymentState.paid
        ? const {
            'number': 1042,
            'totalCents': 1840,
            'givenCents': 2000,
            'changeCents': 160,
            'mode': 'alwaysPrint',
            'printing': true,
            'printer': true,
            'orderOpen': false,
          }
        : null,
  );
  await app.start(size: _phone, brightness: brightness);
  await app.login();
  await _settle(t);
  expect(_key('hh-pay-line-bon-$table'), findsOneWidget);
  return register;
}

void main() {
  testWidgets('Tische mit der Zeile zum Zweifel (zweifel_tische_hell)', (
    t,
  ) async {
    final register = await _tables(t);
    await _match(t, 'zweifel_tische_hell');
    await endCashApp(t, register);
  });

  testWidgets('Tische mit der Zeile zum Zweifel (zweifel_tische_arabisch)', (
    t,
  ) async {
    final register = await _tables(t, language: AppLanguage.ar);
    await _match(t, 'zweifel_tische_arabisch');
    await endCashApp(t, register);
  });

  testWidgets('Zeile "bezahlt" (zweifel_bezahlt_dunkel)', (t) async {
    final register = await _tables(
      t,
      table: 7,
      state: HandheldPaymentState.paid,
      brightness: Brightness.dark,
    );
    await _match(t, 'zweifel_bezahlt_dunkel');
    await endCashApp(t, register);
  });

  testWidgets('Bestellung gesperrt im Zweifel (zweifel_bestellung)', (
    t,
  ) async {
    final register = await _tables(t);
    await t.tap(_key('hh-table-5'));
    await _settle(t);
    expect(_key('hh-pay'), findsOneWidget);
    expect(_key('hh-order-message'), findsOneWidget);
    await _match(t, 'zweifel_bestellung');
    await endCashApp(t, register);
  });
}
