import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/items_pump.dart';
import '../support/kassa_pump.dart';

// Bilder der Allergene unter "Artikel". Neu erzeugen mit
// `flutter test --update-goldens test/golden/item_allergens_golden_test.dart`.

/// Der Chef im Bereich Artikel, Getränke, Cola gewählt. Mit [recorded] sind
/// die Allergene der Cola schon erfasst.
Future<void> _cola(
  WidgetTester t, {
  Set<String>? recorded,
  Brightness brightness = Brightness.light,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage? language,
}) async {
  await pumpItems(
    t,
    category: 'getraenke',
    brightness: brightness,
    size: size,
    textScale: textScale,
  );
  if (recorded != null) {
    await containerOf(
      t,
    ).read(catalogRepositoryProvider).setItemAllergens('cola', recorded);
  }
  if (language != null) {
    await setSettings(t, (s) => s.copyWith(language: language));
  }
  await t.tap(find.byKey(const Key('row-cola')));
  await t.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester t, {List<String> on = const []}) async {
  await t.ensureVisible(find.byKey(const Key('detail-allergens')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('detail-allergens')));
  await t.pumpAndSettle();
  for (final l in on) {
    await t.ensureVisible(find.byKey(Key('allergen-toggle-$l')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('allergen-toggle-$l')));
    await t.pumpAndSettle();
  }
  if (on.isNotEmpty) {
    await t.ensureVisible(find.byKey(const Key('allergen-toggle-A')));
    await t.pumpAndSettle();
  }
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('Allergene, Blatt, erfasst A und G (hell)', (t) async {
    await _cola(t, recorded: {'A', 'G'});
    await _openSheet(t, on: ['N']);
    await _look(t, 'artikel_allergene_blatt_hell');
  });

  testWidgets('Allergene, Blatt, nichts erfasst, drei an (dunkel)', (t) async {
    await _cola(t, brightness: Brightness.dark);
    await _openSheet(t, on: ['C', 'D', 'O']);
    await _look(t, 'artikel_allergene_blatt_dunkel');
  });

  testWidgets('Allergene, Blatt, 1024 x 600 mit Schrift 1,3', (t) async {
    await _cola(
      t,
      recorded: {'A', 'G'},
      size: const Size(1024, 600),
      textScale: 1.3,
    );
    await _openSheet(t);
    await _look(t, 'artikel_allergene_blatt_klein');
  });

  testWidgets('Allergene, Blatt (Arabisch)', (t) async {
    await _cola(t, recorded: {'A', 'F', 'N'}, language: AppLanguage.ar);
    await _openSheet(t);
    await _look(t, 'artikel_allergene_blatt_arabisch');
  });

  testWidgets('Allergene, Blatt (Chinesisch)', (t) async {
    await _cola(t, recorded: {'B', 'H'}, language: AppLanguage.zh);
    await _openSheet(t);
    await _look(t, 'artikel_allergene_blatt_chinesisch');
  });

  testWidgets('Allergene, Detail und Liste mit Buchstaben (hell)', (t) async {
    await _cola(t, recorded: {'A', 'F', 'N'});
    await t.ensureVisible(find.byKey(const Key('detail-allergens')));
    await t.pumpAndSettle();
    await _look(t, 'artikel_allergene_detail_hell');
  });
}
