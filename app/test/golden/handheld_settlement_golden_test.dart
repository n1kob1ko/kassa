import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/staff.dart';
import 'package:material_ui/material_ui.dart';

import '../features/handheld/handheld_cash_rig.dart';
import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart' show handheldRun, handheldTick,
    handheldUntil;
import '../support/sales.dart' show cartCard;

// Bildvergleich "Meine Abrechnung" am Handgerät (Stufe 4b-2a, Task 13),
// hochkant 360 x 640: hell, dunkel, arabisch und mit Schrift 1,3 (dort mit
// mehr Trinkgeld als Bar und nach "Drucken"); dazu der Kopf der Tische mit
// dem Namen als Taste (`hh-me`). Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_settlement_golden_test.dart`.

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

final _cola = const Cart.empty().add(demo.cola);

Future<void> _cash(WidgetTester t, CashRegister r, String id, Staff s) =>
    handheldRun(
      t,
      r.container
          .read(receiptRepositoryProvider)
          .finalizeCashSale(
            saleId: id,
            cart: _cola,
            givenCents: _cola.totalCents,
            staff: s,
          ),
    );

Future<void> _card(
  WidgetTester t,
  CashRegister r,
  String id,
  Staff s,
  int tipCents,
) => handheldRun(
  t,
  r.container
      .read(receiptRepositoryProvider)
      .finalizeCardSale(
        saleId: id,
        cart: cartCard,
        staff: s,
        provider: 'sumup',
        txCode: 'TX-$id',
        cardScheme: 'VISA',
        cardLast4: '4242',
        tipCents: tipCents,
      ),
);

/// Anna: zwei Cola bar, eine Karte mit [tipCents] Trinkgeld, eine Cola
/// storniert, Tisch 5 offen; das Handgerät steht bei den Tischen.
Future<CashRegister> _start(
  WidgetTester t, {
  Brightness brightness = Brightness.light,
  double scale = 1.0,
  AppLanguage? language,
  int tipCents = 320,
  bool tipPayout = false,
}) async {
  final register = await startCashRegister(t);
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
  await _cash(t, register, 'a1', register.anna);
  await _cash(t, register, 'a2', register.anna);
  await _card(t, register, 'a3', register.anna, tipCents);
  await _cash(t, register, 'a4', register.anna);
  await handheldRun(
    t,
    register.container
        .read(receiptRepositoryProvider)
        .voidReceipt('a4', staff: register.chef),
  );
  if (tipPayout) {
    final settings = register.container.read(settingsRepositoryProvider);
    await handheldRun(
      t,
      settings.current().then(
        (s) => settings.save(s.copyWith(tipPayoutCash: true)),
      ),
    );
  }
  await startCashHandheld(
    t,
    register,
    size: _phone,
    brightness: brightness,
    textScale: scale,
    language: language,
  );
  await _settle(t);
  return register;
}

/// "hh-me", bis die Zahlen stehen.
Future<void> _open(WidgetTester t) async {
  await t.tap(_key('hh-me'));
  await handheldUntil(t, _key('hh-settlement-cash'));
  await _settle(t);
}

void main() {
  for (final (name, brightness, language) in [
    ('abrechnung_hell', Brightness.light, null),
    ('abrechnung_dunkel', Brightness.dark, null),
    ('abrechnung_arabisch', Brightness.light, AppLanguage.ar),
  ]) {
    testWidgets('"Meine Abrechnung" ($name)', (t) async {
      final register = await _start(
        t,
        brightness: brightness,
        language: language,
      );
      await _open(t);
      await _match(t, name);
      await endCashApp(t, register);
    });
  }

  testWidgets(
    '"Meine Abrechnung" mit Schrift 1,3, Trinkgeld über Bar und nach '
    '"Drucken" (abrechnung_gross)',
    (t) async {
      final register = await _start(
        t,
        scale: 1.3,
        tipCents: 2000,
        tipPayout: true,
      );
      await _open(t);
      await t.tap(_key('hh-settlement-print'));
      await handheldUntil(t, _key('hh-settlement-printing'));
      await _settle(t);
      expect(_key('hh-settlement-tip-owed'), findsOneWidget);
      await _match(t, 'abrechnung_gross');
      await endCashApp(t, register);
    },
  );

  testWidgets('"Meine Abrechnung" lädt (abrechnung_laedt)', (t) async {
    final register = await _start(t);
    // Die Kassa hält die Antwort an: der Platzhalter steht.
    final hold = Completer<void>();
    register.runner.afterRun = (_, _) => hold.future;
    await t.tap(_key('hh-me'));
    await _settle(t);
    expect(_key('hh-settlement-loading'), findsOneWidget);
    await _match(t, 'abrechnung_laedt');
    hold.complete();
    await handheldUntil(t, _key('hh-settlement-cash'));
    await endCashApp(t, register);
  });

  testWidgets('Kopf der Tische mit dem Namen als Taste (tische_kopf)', (
    t,
  ) async {
    final register = await _start(t);
    expect(_key('hh-me'), findsOneWidget);
    await _match(t, 'tische_kopf');
    await endCashApp(t, register);
  });
}
