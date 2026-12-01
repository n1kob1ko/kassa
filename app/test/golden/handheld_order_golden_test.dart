import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart';

// Bildvergleich der Bestellung am Handgerät (Stufe 4b-1, Task 13), hochkant
// 360 x 640: Karte hell, dunkel, arabisch und mit Schrift 1,3; die Extras
// über den ganzen Bildschirm; das Blatt "Neu" mit Gängen; "Wird gesendet …";
// "Die Speisekarte hat sich geändert.". Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_order_golden_test.dart`.

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

/// Tisch 5 gehört Anna (an der Kassa bestellt: zwei Cola).
Future<void> _table5(WidgetTester t, RegisterUnderTest r) async {
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-5',
      lines: const Cart.empty().add(demo.cola).add(demo.cola),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
  // Ausverkauft wie an der Kassa.
  await handheldRun(
    t,
    r.container.read(soldOutRepositoryProvider).mark('edamame', staff: r.chef),
  );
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

/// Öffnet Tisch 5 und legt zweimal Teigtaschen und einmal Pommes in "Neu".
Future<void> _openWithNew(WidgetTester t) async {
  await t.tap(_key('hh-table-5'));
  await t.pumpAndSettle();
  await t.tap(_key('hh-cat-snacks'));
  await t.pump();
  for (final id in ['teigtaschen', 'teigtaschen', 'pommes']) {
    await t.ensureVisible(_key('hh-item-$id'));
    await t.pumpAndSettle();
    await t.tap(_key('hh-item-$id'));
    await t.pump();
  }
  // Die Karte wieder von oben.
  await t.drag(_key('hh-menu-grid'), const Offset(0, 1000));
  await _settle(t);
  expect(
    handheldContainer(t)
        .read(handheldDraftsProvider)
        .drafts
        .value['table:5']!
        .cart
        .lines
        .length,
    2,
  );
}

Future<void> _match(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/handgeraet_bestellung_$name.png'),
  );
}

void main() {
  for (final (name, brightness, scale, arabic) in [
    ('karte_hell', Brightness.light, 1.0, false),
    ('karte_dunkel', Brightness.dark, 1.0, false),
    ('karte_arabisch', Brightness.light, 1.0, true),
    ('karte_gross', Brightness.light, 1.3, false),
  ]) {
    testWidgets('Karte ($name)', (t) async {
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
      await _openWithNew(t);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }

  testWidgets('Extras über den ganzen Bildschirm', (t) async {
    final register = await startRegister(t);
    await _table5(t, register);
    await startLoggedInHandheld(t, register, size: _phone);
    await t.tap(_key('hh-table-5'));
    await t.pumpAndSettle();
    await t.tap(_key('hh-item-huhn-bowl'));
    await _settle(t);
    expect(_key('hh-modifier'), findsOneWidget);
    await _match(t, 'extras');
    await endHandheldApp(t, register);
  });

  testWidgets('Blatt "Neu" mit Gängen', (t) async {
    final register = await startRegister(t);
    await _table5(t, register);
    await startLoggedInHandheld(t, register, size: _phone);
    await t.tap(_key('hh-table-5'));
    await t.pumpAndSettle();
    await t.tap(_key('hh-cat-snacks'));
    await t.pump();
    await t.tap(_key('hh-item-teigtaschen'));
    await t.pump();
    await t.tap(_key('hh-new-open'));
    await t.pumpAndSettle();
    await t.tap(_key('hh-next-course'));
    await t.pump();
    await t.tap(_key('hh-new-close'));
    await t.pumpAndSettle();
    await t.tap(_key('hh-item-pommes'));
    await t.pump();
    await t.tap(_key('hh-new-open'));
    await _settle(t);
    expect(_key('hh-course-2'), findsOneWidget);
    await _match(t, 'neu_gaenge');
    await endHandheldApp(t, register);
  });

  testWidgets('"Wird gesendet …"', (t) async {
    final register = await startRegister(t);
    await _table5(t, register);
    await startLoggedInHandheld(t, register, size: _phone);
    await _openWithNew(t);
    // Die Kassa hält den Auftrag an, bis das Bild steht.
    final hold = Completer<void>();
    register.runner.beforeRun = () => hold.future;
    await t.tap(_key('hh-place'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Wird gesendet …'), findsOneWidget);
    await _match(t, 'wird_gesendet');
    hold.complete();
    await handheldUntil(t, _key('handheld-tables'));
    await t.pump(const Duration(seconds: 3));
    await endHandheldApp(t, register);
  });

  testWidgets('"Die Speisekarte hat sich geändert."', (t) async {
    final register = await startRegister(t);
    await _table5(t, register);
    await startLoggedInHandheld(t, register, size: _phone);
    await _openWithNew(t);
    register.runner.beforeRun = () => register.container
        .read(catalogRepositoryProvider)
        .updateItem('teigtaschen', priceCents: 690);
    await t.tap(_key('hh-place'));
    await t.pump();
    await handheldUntil(t, _key('hh-order-message'));
    // Der neue Preis ist da.
    await handheldUntil(t, find.text(formatEuro(2 * 690 + 390)));
    await _settle(t);
    expect(
      handheldContainer(t).read(mirrorProvider)!.catalog
          .item('teigtaschen')
          .priceCents,
      690,
    );
    await _match(t, 'speisekarte_geaendert');
    await endHandheldApp(t, register);
  });
}
