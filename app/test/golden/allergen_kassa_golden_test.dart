import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/allergen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';

// Bilder der Allergene in der Kassa: das Blatt nach einem langen Tipp und
// "Allergenliste drucken" unter "Artikel". Neu erzeugen mit
// `flutter test --update-goldens test/golden/allergen_kassa_golden_test.dart`.

/// Die Kassa, Allergene erfasst ([recorded], Artikel -> Buchstaben), langer
/// Tipp auf [id].
Future<void> _sheet(
  WidgetTester t,
  String id,
  Map<String, Set<String>> recorded, {
  Brightness brightness = Brightness.light,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage? language,
}) async {
  await pumpKassa(
    t,
    size: size,
    brightness: brightness,
    textScale: textScale,
  );
  final repo = containerOf(t).read(catalogRepositoryProvider);
  for (final e in recorded.entries) {
    await repo.setItemAllergens(e.key, e.value);
  }
  if (language != null) {
    await setSettings(t, (s) => s.copyWith(language: language));
  }
  await t.tap(find.byKey(Key('cat-${catalog.item(id).categoryId}')));
  await t.pump();
  await t.longPress(find.byKey(Key('item-$id')));
  await t.pumpAndSettle();
  expect(find.byKey(const Key('sold-out-sheet')), findsOneWidget);
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  const huhn = {
    'huhn-bowl': {'A', 'F', 'N'},
  };

  testWidgets('Blatt mit Allergenen A, F, N (hell)', (t) async {
    await _sheet(t, 'huhn-bowl', huhn);
    await _look(t, 'ausverkauft_blatt_allergene_hell');
  });

  testWidgets('Blatt mit Allergenen A, F, N (dunkel)', (t) async {
    await _sheet(t, 'huhn-bowl', huhn, brightness: Brightness.dark);
    await _look(t, 'ausverkauft_blatt_allergene_dunkel');
  });

  testWidgets('Blatt mit allen 14 Allergenen, 1024 x 600, Schrift 1,3', (
    t,
  ) async {
    await _sheet(
      t,
      'huhn-bowl',
      {'huhn-bowl': {...allergenLetters}},
      size: const Size(1024, 600),
      textScale: 1.3,
    );
    await _look(t, 'ausverkauft_blatt_allergene_klein');
  });

  testWidgets('Blatt mit Allergenen (Arabisch)', (t) async {
    await _sheet(t, 'huhn-bowl', huhn, language: AppLanguage.ar);
    await _look(t, 'ausverkauft_blatt_allergene_arabisch');
  });

  testWidgets('Blatt, bei diesem Artikel nicht erfasst (hell)', (t) async {
    await _sheet(t, 'teigtaschen', huhn);
    await _look(t, 'ausverkauft_blatt_allergene_nicht_erfasst_hell');
  });

  testWidgets('Blatt, keine Allergene (hell)', (t) async {
    await _sheet(t, 'cola', {'cola': <String>{}});
    await _look(t, 'ausverkauft_blatt_allergene_keine_hell');
  });

  testWidgets('Artikel mit "Allergenliste drucken" (hell)', (t) async {
    await pumpItems(t, category: 'getraenke');
    await containerOf(
      t,
    ).read(catalogRepositoryProvider).setItemAllergens('cola', {'G'});
    await t.pumpAndSettle();
    expect(find.byKey(const Key('allergen-print')), findsOneWidget);
    await _look(t, 'artikel_allergenliste_drucken_hell');
  });

  testWidgets('Artikel mit "Allergenliste drucken", Papier leer, 1024 x 600 '
      'mit Schrift 1,3', (t) async {
    await pumpItems(
      t,
      category: 'getraenke',
      size: const Size(1024, 600),
      textScale: 1.3,
    );
    await containerOf(
      t,
    ).read(catalogRepositoryProvider).setItemAllergens('cola', {'G'});
    await t.pumpAndSettle();
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
    await t.tap(find.byKey(const Key('allergen-print')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('allergen-print-failed')), findsOneWidget);
    await _look(t, 'artikel_allergenliste_drucken_klein');
  });
}
