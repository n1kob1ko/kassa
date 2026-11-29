import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

// Bildvergleich der Zahl-Ansicht einer Bestellung, von "Verkauf fertig" mit
// "Nächste Rechnung" und "Fertig" und vom Blatt zur unklaren Kartenzahlung
// mit dem Namen der Bestellung (Restaurant, Task 13). Neu erzeugen mit
// `flutter test --update-goldens test/golden/order_pay_golden_test.dart`.

/// Restaurant mit Tisch 5 aus [tisch5] (offen 24,70 €), Drucker
/// eingerichtet, Küche am Bondrucker.
Future<Order> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 19, 40)),
      ),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
    size: size,
    brightness: brightness,
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
  final order = await tisch5(ordersOf(t), staff: await staffOf(t));
  await t.pumpAndSettle();
  return order;
}

/// Tisch 5 öffnen, "Zahlen", "Alles": die Zahl-Ansicht.
Future<void> _payAll(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  expect(find.byKey(const Key('order-pay-header')), findsOneWidget);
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
  testWidgets('Zahl-Ansicht (hell)', (t) async {
    await _pump(t);
    await _payAll(t);
    await _expectImage(t, 'zahl_ansicht_hell');
  });

  testWidgets('Zahl-Ansicht 1024 x 600 (dunkel)', (t) async {
    await _pump(t, size: const Size(1024, 600), brightness: Brightness.dark);
    await _payAll(t);
    await _expectImage(t, 'zahl_ansicht_klein_dunkel');
  });

  testWidgets('Zahl-Ansicht Arabisch (hell)', (t) async {
    await _pump(t, language: AppLanguage.ar);
    await _payAll(t);
    await _expectImage(t, 'zahl_ansicht_arabisch_hell');
  });

  testWidgets('Verkauf fertig mit "Nächste Rechnung" (hell)', (t) async {
    final order = await _pump(t);
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _tap(t, 'split-table-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(find.byKey(const Key('next-bill')), findsOneWidget);
    await _expectImage(t, 'zahl_ansicht_naechste_rechnung_hell');
  });

  testWidgets('Verkauf fertig mit "Fertig" (hell)', (t) async {
    await _pump(t);
    await _payAll(t);
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(find.byKey(const Key('order-done')), findsOneWidget);
    await _expectImage(t, 'zahl_ansicht_fertig_hell');
  });

  testWidgets('Karte unklar: Blatt nennt "Tisch 5"; "Nein" gewählt: Tisch 5 '
      'bleibt offen (hell)', (t) async {
    await _pump(t);
    terminalOf(t).next = const CardUnknown();
    await _payAll(t);
    await _tap(t, 'pay-card');
    expect(find.byKey(const Key('unclear-card')), findsOneWidget);
    await _tap(t, 'unclear-not-paid');
    expect(find.byKey(const Key('unclear-effect')), findsOneWidget);
    await _expectImage(t, 'zahl_ansicht_karte_unklar_hell');
  });
}
