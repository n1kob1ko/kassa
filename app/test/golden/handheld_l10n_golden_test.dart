import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart';

// Bildvergleich des Handgeräts in den Sprachen außer Deutsch (Stufe 4b-1,
// Task 16), hochkant 360 x 640: Tische, Karte und Bestellt je auf
// Englisch, Chinesisch, Türkisch und Arabisch, hell; Arabisch auch dunkel.
// Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_l10n_golden_test.dart`.

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

final _pommes = demo.catalog.item('pommes');

/// Tisch 5 gehört Anna: Runde 1 (Gang 1) mit zwei Cola und Teigtaschen,
/// Runde 2 (Gang 2) mit zwei Pommes. Tisch 2 gehört dem Chef.
Future<void> _evening(WidgetTester t, RegisterUnderTest r) async {
  Future<void> round(String id, int n, String roundId, Cart lines, Staff s) =>
      handheldRun(
        t,
        r.placeAtRegister(
          orderId: id,
          kind: OrderKind.table,
          number: n,
          roundId: roundId,
          lines: lines,
          staff: s,
        ),
      );
  await round(
    'tisch-5',
    5,
    'runde-1',
    const Cart.empty().add(demo.cola).add(demo.cola).add(demo.teigtaschen),
    r.anna,
  );
  await round(
    'tisch-5',
    5,
    'runde-2',
    const Cart.empty().nextCourse(1).add(_pommes).add(_pommes),
    r.anna,
  );
  await round(
    'tisch-2',
    2,
    'runde-3',
    const Cart.empty().add(demo.teigtaschen),
    r.chef,
  );
  await handheldRun(t, r.untilPrinted());
}

Future<void> Function(ProviderContainer c) _language(AppLanguage lang) =>
    (c) async {
      final settings = c.read(settingsRepositoryProvider);
      await settings.save((await settings.current()).copyWith(language: lang));
    };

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
    matchesGoldenFile('goldens/handgeraet_sprache_$name.png'),
  );
}

void main() {
  for (final (lang, brightness) in [
    (AppLanguage.en, Brightness.light),
    (AppLanguage.zh, Brightness.light),
    (AppLanguage.tr, Brightness.light),
    (AppLanguage.ar, Brightness.light),
    (AppLanguage.ar, Brightness.dark),
  ]) {
    final suffix =
        '${lang.name}${brightness == Brightness.dark ? '_dunkel' : ''}';
    testWidgets('Tische, Karte, Bestellt ($suffix)', (t) async {
      final register = await startRegister(t);
      await _evening(t, register);
      await startLoggedInHandheld(
        t,
        register,
        size: _phone,
        brightness: brightness,
        prepare: _language(lang),
      );
      await _settle(t);
      await _match(t, 'tische_$suffix');

      await t.tap(_key('hh-table-5'));
      await _settle(t);
      await t.tap(_key('hh-cat-snacks'));
      await _settle(t);
      await t.tap(_key('hh-item-teigtaschen'));
      await _settle(t);
      expect(_key('hh-tab-menu'), findsOneWidget);
      await _match(t, 'karte_$suffix');

      await t.tap(_key('hh-tab-ordered'));
      await _settle(t);
      expect(_key('hh-ordered-course-2'), findsOneWidget);
      await _match(t, 'bestellt_$suffix');
      await endHandheldApp(t, register);
    });
  }
}
