import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/edition.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/stock.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart';
import '../support/pump.dart';

// Bildvergleich des Lagers (1.23.0, nur Imbisskasse). Neu erzeugen mit
// `flutter test --update-goldens test/golden/stock_golden_test.dart`.

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Lager mit fünf Waren: zwei auf der Einkaufsliste, eine leer.
Future<Map<String, String>> _stock(
  WidgetTester t, {
  Brightness brightness = Brightness.light,
}) async {
  await pumpKassa(
    t,
    brightness: brightness,
    overrides: [
      ...await memoryOverrides(),
      editionProvider.overrideWithValue(AppEdition.imbiss),
    ],
  );
  await containerOf(t).read(sessionProvider.notifier).login('4711');
  final repo = containerOf(t).read(stockRepositoryProvider);
  final ids = <String, String>{};
  Future<void> add(
    String name,
    StockUnit unit,
    int milli, {
    int? min,
    int? pack,
  }) async {
    final id = await repo.createItem(name: name, unit: unit);
    ids[name] = id;
    await repo.setLimits(id, minMilli: min, targetMilli: null, packMilli: pack);
    if (milli > 0) await repo.book(id, StockMoveKind.delivery, milli);
  }

  await add('Cola 0,33 l', StockUnit.piece, 7000, min: 12000, pack: 24000);
  await add('Fladenbrot', StockUnit.piece, 0, min: 20000, pack: 10000);
  await add('Hühnerfleisch', StockUnit.kg, 8450, min: 3000);
  await add('Reis', StockUnit.kg, 12500, min: 5000, pack: 10000);
  await add('Teriyaki-Sauce', StockUnit.liter, 1750, min: 500);
  await repo.setRecipe(
    RecipeOwner.item,
    'huhn-bowl',
    ids['Hühnerfleisch']!,
    120,
  );
  await repo.setRecipe(RecipeOwner.item, 'huhn-bowl', ids['Reis']!, 180);
  await repo.setRecipe(RecipeOwner.item, 'cola', ids['Cola 0,33 l']!, 1000);
  await t.pumpAndSettle();
  await _tap(t, 'tab-Lager');
  return ids;
}

void main() {
  testWidgets('Lager, Bestand mit gewählter Ware (hell)', (t) async {
    final ids = await _stock(t);
    await _tap(t, 'stock-row-${ids['Hühnerfleisch']}');
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/lager_bestand_hell.png'),
    );
  });

  testWidgets('Lager, Lieferung eingeben (hell)', (t) async {
    final ids = await _stock(t);
    await _tap(t, 'stock-row-${ids['Fladenbrot']}');
    await _tap(t, 'stock-delivery');
    await tapKeys(t, '4 0');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/lager_lieferung_hell.png'),
    );
  });

  testWidgets('Lager, Nachkaufen (dunkel)', (t) async {
    await _stock(t, brightness: Brightness.dark);
    await _tap(t, 'stock-view-shopping');
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/lager_nachkaufen_dunkel.png'),
    );
  });

  testWidgets('Lager, Rezept der Huhn Bowl (hell)', (t) async {
    await _stock(t);
    await _tap(t, 'stock-view-recipes');
    await _tap(t, 'recipe-owner-huhn-bowl');
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/lager_rezept_hell.png'),
    );
  });
}
