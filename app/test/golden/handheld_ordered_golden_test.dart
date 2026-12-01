import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart';

// Bildvergleich von "Bestellt" am Handgerät (Stufe 4b-1, Task 14), hochkant
// 360 x 640: "Bestellt" mit zwei Gängen hell, dunkel, arabisch und mit
// Schrift 1,3; das Blatt "Stornieren"; das Blatt "Mehr"; "Tisch wechseln".
// Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_ordered_golden_test.dart`.

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

final _pommes = demo.catalog.item('pommes');

/// Tisch 5 gehört Anna: Runde 1 (Gang 1) mit zwei Cola und Teigtaschen,
/// Runde 2 (Gang 2) mit zwei Pommes.
Future<void> _twoRounds(WidgetTester t, RegisterUnderTest r) async {
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-1',
      lines: const Cart.empty()
          .add(demo.cola)
          .add(demo.cola)
          .add(demo.teigtaschen),
      staff: r.anna,
    ),
  );
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-2',
      lines: const Cart.empty().nextCourse(1).add(_pommes).add(_pommes),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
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

Future<void> _openOrdered(WidgetTester t) async {
  await t.tap(_key('hh-table-5'));
  await t.pumpAndSettle();
  await t.tap(_key('hh-tab-ordered'));
  await _settle(t);
  expect(_key('hh-ordered'), findsOneWidget);
}

Future<void> _match(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/handgeraet_bestellt_$name.png'),
  );
}

void main() {
  for (final (name, brightness, scale, arabic) in [
    ('gaenge_hell', Brightness.light, 1.0, false),
    ('gaenge_dunkel', Brightness.dark, 1.0, false),
    ('gaenge_arabisch', Brightness.light, 1.0, true),
    ('gaenge_gross', Brightness.light, 1.3, false),
  ]) {
    testWidgets('Bestellt mit zwei Gängen ($name)', (t) async {
      final register = await startRegister(t);
      await _twoRounds(t, register);
      await startLoggedInHandheld(
        t,
        register,
        size: _phone,
        brightness: brightness,
        textScale: scale,
        prepare: arabic ? _arabic : null,
      );
      await _openOrdered(t);
      expect(_key('hh-ordered-course-2'), findsOneWidget);
      expect(_key('hh-call-course'), findsOneWidget);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }

  for (final (name, scale) in [('stornieren', 1.0), ('stornieren_gross', 1.3)]) {
    testWidgets('Blatt "Stornieren" ($name)', (t) async {
      final register = await startRegister(t);
      await _twoRounds(t, register);
      await startLoggedInHandheld(t, register, size: _phone, textScale: scale);
      await _openOrdered(t);
      final order = (await handheldRun<Order?>(
        t,
        register.orders.find('tisch-5'),
      ))!;
      final teig = order.lines.firstWhere(
        (l) => l.snapshot.itemId == 'teigtaschen',
      );
      await t.tap(_key('ordered-line-${teig.id}'));
      await _settle(t);
      expect(_key('hh-cancel-sheet'), findsOneWidget);
      await t.ensureVisible(_key('hh-cancel-reason-guestDeclined'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-cancel-reason-guestDeclined'));
      await _settle(t);
      // Wieder von oben: die Zeile und die Menge.
      await t.ensureVisible(_key('hh-cancel-quantity'));
      await _settle(t);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }

  for (final (name, scale) in [('mehr', 1.0), ('mehr_gross', 1.3)]) {
    testWidgets('Blatt "Mehr" ($name)', (t) async {
      final register = await startRegister(t);
      await _twoRounds(t, register);
      await startLoggedInHandheld(t, register, size: _phone, textScale: scale);
      await _openOrdered(t);
      await t.tap(_key('hh-more'));
      await _settle(t);
      expect(_key('hh-more-sheet'), findsOneWidget);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }

  for (final (name, scale) in [
    ('tisch_wechseln', 1.0),
    ('tisch_wechseln_gross', 1.3),
  ]) {
    testWidgets('"Tisch wechseln" ($name)', (t) async {
      final register = await startRegister(t);
      await _twoRounds(t, register);
      await startLoggedInHandheld(t, register, size: _phone, textScale: scale);
      await _openOrdered(t);
      await t.tap(_key('hh-more'));
      await _settle(t);
      await t.tap(_key('hh-more-move'));
      await _settle(t);
      expect(_key('hh-move-7'), findsOneWidget);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }
}
