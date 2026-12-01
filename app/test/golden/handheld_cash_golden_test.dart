import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/cart.dart';
import 'package:material_ui/material_ui.dart';

import '../features/handheld/handheld_cash_rig.dart';
import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart' show handheldRun, handheldTick,
    handheldUntil;

// Bildvergleich "Bar" und "Bezahlt" am Handgerät (Stufe 4b-2a, Task 11),
// hochkant 360 x 640: "Bar" mit "20" gewählt hell, dunkel, arabisch und mit
// Schrift 1,3; "Bezahlt" mit Druck an der Kassa; "Bezahlt" mit Code hell
// und dunkel; "Bezahlt", solange es auf den Code wartet. Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_cash_golden_test.dart`.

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

/// Tisch 5 (Anna) mit zwei Gemüse Bowl mit Reis, 18,40 €; das Handgerät
/// steht auf "Bar" mit "20".
Future<CashRegister> _toCash(
  WidgetTester t, {
  Brightness brightness = Brightness.light,
  double scale = 1.0,
  AppLanguage? language,
  ReceiptMode mode = ReceiptMode.alwaysPrint,
}) async {
  final register = await startCashRegister(t, mode: mode);
  register.runner.fixedToken = cashFixedToken;
  await handheldRun(
    t,
    register.placeAtRegister(
      orderId: 'tisch-5',
      number: 5,
      lines: const Cart.empty()
          .add(
            demo.catalog.item('gemuese-bowl'),
            options: [demo.normal, demo.reis],
            lineId: 'bowl',
          )
          .setQuantity('bowl', 2),
    ),
  );
  await startCashHandheld(
    t,
    register,
    size: _phone,
    brightness: brightness,
    textScale: scale,
    language: language,
  );
  await t.tap(_key('hh-table-5'));
  await _settle(t);
  await t.tap(_key('hh-pay'));
  await _settle(t);
  await t.tap(_key('hh-pay-all'));
  await _settle(t);
  await t.tap(_key('hh-cash-suggest-2000'));
  await _settle(t);
  expect(_key('hh-cash'), findsOneWidget);
  return register;
}

/// "Abschließen", bis "Bezahlt" steht.
Future<void> _pay(WidgetTester t) async {
  await t.tap(_key('hh-cash-done'));
  await handheldUntil(t, _key('hh-paid'));
  for (var i = 0; i < 4; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

void main() {
  for (final (name, brightness, scale, language) in [
    ('bar_hell', Brightness.light, 1.0, null),
    ('bar_dunkel', Brightness.dark, 1.0, null),
    ('bar_arabisch', Brightness.light, 1.0, AppLanguage.ar),
    ('bar_gross', Brightness.light, 1.3, null),
  ]) {
    testWidgets('"Bar" mit 20 € gegeben ($name)', (t) async {
      final register = await _toCash(
        t,
        brightness: brightness,
        scale: scale,
        language: language,
      );
      await _match(t, name);
      await endCashApp(t, register);
    });
  }

  testWidgets('"Bezahlt" mit Druck an der Kassa (bezahlt_druck)', (t) async {
    final register = await _toCash(t);
    await _pay(t);
    expect(_key('hh-paid-printing'), findsOneWidget);
    await _match(t, 'bezahlt_druck');
    await endCashApp(t, register);
  });

  for (final (name, brightness) in [
    ('bezahlt_code_hell', Brightness.light),
    ('bezahlt_code_dunkel', Brightness.dark),
  ]) {
    testWidgets('"Bezahlt" mit Code ($name)', (t) async {
      final register = await _toCash(
        t,
        brightness: brightness,
        mode: ReceiptMode.digitalOnRequest,
      );
      await _pay(t);
      final bon = (await handheldRun(t, register.sales())).single;
      await handheldRun(t, register.serverHas(bon.id));
      await handheldUntil(t, _key('hh-paid-qr'));
      await t.pumpAndSettle();
      await _match(t, name);
      await endCashApp(t, register);
    });
  }

  testWidgets('"Bezahlt" wartet auf den Code (bezahlt_wartet)', (t) async {
    final register = await _toCash(t, mode: ReceiptMode.digitalOnRequest);
    await _pay(t);
    expect(_key('hh-paid-qr-wait'), findsOneWidget);
    await _match(t, 'bezahlt_wartet');
    await endCashApp(t, register);
  });
}
