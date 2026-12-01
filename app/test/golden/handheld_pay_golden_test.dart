import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart';

// Bildvergleich "Zahlen" am Handgerät (Stufe 4b-2a, Task 10), hochkant
// 360 x 640: der Balken mit "Offen" und "Zahlen" hell und dunkel; die Wahl
// "Alles" oder "Getrennt" hell und arabisch; "Getrennt" mit "2 von 3" hell,
// dunkel, arabisch und mit Schrift 1,3. Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_pay_golden_test.dart`.

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

/// Teigtaschen zu 33,40 € (der Preis steht eingefroren an der Zeile).
final _teuer = Item(
  id: demo.teigtaschen.id,
  name: demo.teigtaschen.name,
  priceCents: 3340,
  categoryId: demo.teigtaschen.categoryId,
  taxRate: demo.teigtaschen.taxRate,
  info: demo.teigtaschen.info,
  position: demo.teigtaschen.position,
);

/// Tisch 5 gehört Anna: drei Gemüse Bowl mit Reis, Teigtaschen zu 33,40 €
/// und eine Cola mit Pfand; offen 64,15 €.
Future<Order> _table5(WidgetTester t, RegisterUnderTest r) async {
  final order = await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-5',
      lines: const Cart.empty()
          .add(
            demo.catalog.item('gemuese-bowl'),
            options: [demo.normal, demo.reis],
            lineId: 'bowl',
          )
          .setQuantity('bowl', 3)
          .add(_teuer)
          .add(demo.cola),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
  return order;
}

Future<void> _arabic(ProviderContainer c) async {
  final settings = c.read(settingsRepositoryProvider);
  await settings.save(
    (await settings.current()).copyWith(language: AppLanguage.ar),
  );
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

Future<void> _open(WidgetTester t) async {
  await t.tap(_key('hh-table-5'));
  await _settle(t);
  expect(_key('hh-pay'), findsOneWidget);
}

Future<void> _match(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/handgeraet_zahlen_$name.png'),
  );
}

Future<RegisterUnderTest> _start(
  WidgetTester t, {
  Brightness brightness = Brightness.light,
  double scale = 1.0,
  bool arabic = false,
}) async {
  final register = await startRegister(t);
  await _table5(t, register);
  await startLoggedInHandheld(
    t,
    register,
    size: _phone,
    brightness: brightness,
    textScale: scale,
    prepare: arabic ? _arabic : null,
  );
  return register;
}

void main() {
  for (final (name, brightness) in [
    ('balken_hell', Brightness.light),
    ('balken_dunkel', Brightness.dark),
  ]) {
    testWidgets('Balken "Zahlen" ($name)', (t) async {
      final register = await _start(t, brightness: brightness);
      await _open(t);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }

  for (final (name, arabic) in [
    ('wahl_hell', false),
    ('wahl_arabisch', true),
  ]) {
    testWidgets('Wahl "Alles" oder "Getrennt" ($name)', (t) async {
      final register = await _start(t, arabic: arabic);
      await _open(t);
      await t.tap(_key('hh-pay'));
      await _settle(t);
      expect(_key('hh-pay-choice'), findsOneWidget);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }

  for (final (name, brightness, scale, arabic) in [
    ('getrennt_hell', Brightness.light, 1.0, false),
    ('getrennt_dunkel', Brightness.dark, 1.0, false),
    ('getrennt_arabisch', Brightness.light, 1.0, true),
    ('getrennt_gross', Brightness.light, 1.3, false),
  ]) {
    testWidgets('"Getrennt" mit "2 von 3" ($name)', (t) async {
      final register = await _start(
        t,
        brightness: brightness,
        scale: scale,
        arabic: arabic,
      );
      final order = (await handheldRun(
        t,
        register.orders.find('tisch-5'),
      ))!;
      final bowl = order.lines
          .firstWhere((l) => l.snapshot.itemId == 'gemuese-bowl')
          .id;
      await _open(t);
      await t.tap(_key('hh-pay'));
      await _settle(t);
      await t.tap(_key('hh-pay-split'));
      await _settle(t);
      await t.tap(_key('hh-split-line-$bowl'));
      await t.pump();
      await t.tap(_key('hh-split-line-$bowl'));
      await _settle(t);
      expect(_key('hh-split-less-$bowl'), findsOneWidget);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }
}
