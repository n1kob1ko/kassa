import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart' show tapItem;
import '../support/station_scene.dart';

// Bilder der neuen Bildschirme der Stufe 3a in Englisch, Chinesisch, Türkisch
// und Arabisch (hell): die Karte "Küche" mit Bar, die Bestellung mit Gängen,
// die Kachel mit "wartet", das Blatt "Ausverkauft" und der Imbiss mit offener
// Bestellung. Neu erzeugen mit
// `flutter test --update-goldens test/golden/stufe_3a_l10n_golden_test.dart`.

const _languages = [
  AppLanguage.en,
  AppLanguage.zh,
  AppLanguage.tr,
  AppLanguage.ar,
];

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_k(key));
  await t.pumpAndSettle();
  await t.tap(_k(key));
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name, AppLanguage language) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/stufe_3a_${name}_${language.name}_hell.png'),
  );
}

void main() {
  for (final language in _languages) {
    testWidgets('Einstellungen, Karte "Küche" mit Bar (${language.name})', (
      t,
    ) async {
      await pumpStationScene(t, language: language);
      await _tap(t, 'settings');
      await Scrollable.ensureVisible(
        t.element(_k('station-block-bar')),
        alignment: 0.05,
      );
      await t.pumpAndSettle();
      await _look(t, 'kueche_bar', language);
    });

    testWidgets('Übersicht, Kachel mit "wartet" (${language.name})', (t) async {
      await pumpStationScene(t, language: language);
      await _look(t, 'kachel_wartet', language);
    });

    testWidgets('Bestellung mit Gängen (${language.name})', (t) async {
      await pumpStationScene(t, language: language);
      await _tap(t, 'table-tile-5');
      await tapItem(t, 'mochi');
      await t.pumpAndSettle();
      await _tap(t, 'next-course');
      await tapItem(t, 'teigtaschen');
      await t.pumpAndSettle();
      await _look(t, 'bestellung_gaenge', language);
    });

    testWidgets('Blatt "Ausverkauft" (${language.name})', (t) async {
      await pumpStationScene(t, language: language);
      await _tap(t, 'table-tile-5');
      await t.tap(_k('cat-snacks'));
      await t.pumpAndSettle();
      await t.longPress(_k('item-edamame'));
      await t.pumpAndSettle();
      expect(_k('sold-out-mark'), findsOneWidget);
      await _look(t, 'blatt_ausverkauft', language);
    });

    testWidgets('Imbiss mit offener Bestellung (${language.name})', (t) async {
      await pumpStationScene(t, language: language, imbiss: true);
      expect(_k('open-orders-notice'), findsOneWidget);
      await _look(t, 'imbiss_offen', language);
    });
  }
}
