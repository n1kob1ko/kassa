// Lager (1.23.0): der Reiter nur in der Imbisskasse, Ware anlegen, Lieferung,
// Mindestbestand und Nachkaufen, Rezepte mit "Zählt sich selbst" und Zutat,
// Einkaufsliste drucken.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/edition.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/stock.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _pumpStock(
  WidgetTester t, {
  AppEdition edition = AppEdition.imbiss,
  bool open = true,
}) async {
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(),
      editionProvider.overrideWithValue(edition),
    ],
  );
  await containerOf(t).read(sessionProvider.notifier).login('4711');
  await t.pumpAndSettle();
  if (open) {
    await t.tap(_key('tab-Lager'));
    await t.pumpAndSettle();
  }
}

Future<List<StockLevel>> _levels(WidgetTester t) =>
    containerOf(t).read(stockRepositoryProvider).levels();

Future<String> _create(WidgetTester t, String name, StockUnit unit) async {
  await t.tap(_key('stock-new'));
  await t.pumpAndSettle();
  await t.enterText(_key('catalog-name-field'), name);
  await t.pump();
  await t.tap(_key('save-name'));
  await t.pumpAndSettle();
  await t.tap(_key('stock-unit-${unit.name}'));
  await t.pumpAndSettle();
  return (await _levels(t)).firstWhere((l) => l.item.name == name).item.id;
}

Future<void> _enter(WidgetTester t, String open, String keys) async {
  await t.tap(_key(open));
  await t.pumpAndSettle();
  await tapKeys(t, keys);
  await t.tap(_key('save-quantity'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Reiter Lager nur in der Imbisskasse', (t) async {
    await _pumpStock(t, edition: AppEdition.gastro, open: false);
    expect(_key('tab-Lager'), findsNothing);
    await _pumpStock(t, edition: AppEdition.all, open: false);
    expect(_key('tab-Lager'), findsNothing);
    await _pumpStock(t, open: false);
    expect(_key('tab-Lager'), findsOneWidget);
  });

  testWidgets('leer: Hinweis; Ware anlegen, Lieferung 24, Mindestbestand 6, '
      '20 weggeworfen: Nachkaufen mit Zahl am Reiter, Geliefert bucht auf', (
    t,
  ) async {
    await _pumpStock(t);
    expect(_key('stock-empty'), findsOneWidget);
    expect(t.getSize(_key('stock-new')).height, greaterThanOrEqualTo(48));

    final id = await _create(t, 'Dose Cola', StockUnit.piece);
    expect(_key('stock-row-$id'), findsOneWidget);
    expect(_key('stock-detail'), findsOneWidget);

    await _enter(t, 'stock-delivery', '2 4');
    expect(_key('stock-booked-toast'), findsOneWidget);
    expect(t.widget<Text>(_key('stock-detail-amount')).data, '24 Stk.');

    await _enter(t, 'stock-limit-min', '6');
    await _enter(t, 'stock-limit-pack', '2 4');
    expect(_key('tab-Lager-badge'), findsNothing);

    await _enter(t, 'stock-waste', '2 0');
    expect((await _levels(t)).single.milli, 4000);
    expect(_key('tab-Lager-badge'), findsOneWidget);

    await t.tap(_key('stock-view-shopping'));
    await t.pumpAndSettle();
    expect(_key('shopping-row-$id'), findsOneWidget);
    // Ziel 2 × 6 = 12, es fehlen 8, auf ganze Kisten zu 24 aufgerundet.
    expect(find.textContaining('1 × 24 Stk.'), findsOneWidget);
    await t.tap(_key('shopping-delivered-$id'));
    await t.pumpAndSettle();
    expect((await _levels(t)).single.milli, 28000);
    expect(_key('shopping-empty'), findsOneWidget);
    expect(_key('tab-Lager-badge'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Rezepte: Cola zählt sich selbst, Huhn Bowl bekommt 120 g '
      'Huhn', (t) async {
    await _pumpStock(t);
    final huhn = await _create(t, 'Huhn', StockUnit.kg);

    await t.tap(_key('stock-view-recipes'));
    await t.pumpAndSettle();
    await t.tap(_key('cat-getraenke'));
    await t.pumpAndSettle();
    await t.tap(_key('recipe-owner-cola'));
    await t.pumpAndSettle();
    await t.tap(_key('count-self'));
    await t.pumpAndSettle();
    final cola = (await _levels(t))
        .firstWhere((l) => l.item.name.startsWith('Cola'))
        .item;
    expect(cola.unit, StockUnit.piece);
    expect(_key('ingredient-${cola.id}'), findsOneWidget);

    await t.tap(_key('cat-bowls'));
    await t.pumpAndSettle();
    await t.tap(_key('recipe-owner-huhn-bowl'));
    await t.pumpAndSettle();
    await t.tap(_key('recipe-add'));
    await t.pumpAndSettle();
    await t.tap(_key('recipe-pick-$huhn'));
    await t.pumpAndSettle();
    await tapKeys(t, '1 2 0');
    await t.tap(_key('save-quantity'));
    await t.pumpAndSettle();
    expect(_key('ingredient-$huhn'), findsOneWidget);

    final rows = await queryRows(
      t,
      'SELECT owner_id, stock_item_id, amount_milli FROM stock_recipes',
    );
    expect(
      {
        for (final r in rows)
          (r['owner_id'], r['stock_item_id']): r['amount_milli'],
      },
      {('cola', cola.id): 1000, ('huhn-bowl', huhn): 120},
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Einkaufsliste drucken: ein Auftrag mit Titel und Ware', (
    t,
  ) async {
    await _pumpStock(t);
    await _create(t, 'Fladenbrot', StockUnit.piece);
    await _enter(t, 'stock-limit-min', '1 0');
    await t.tap(_key('stock-view-shopping'));
    await t.pumpAndSettle();
    await t.tap(_key('shopping-print'));
    await t.pumpAndSettle();
    final p = printerOf(t);
    expect(p.log, ['raster']);
    final text = latin1.decode(p.rasters.single, allowInvalid: true);
    expect(text, contains('Einkaufsliste'));
    expect(text, contains('Fladenbrot'));
    expect(_key('shopping-printed-toast'), findsOneWidget);
    expect(_key('shopping-print-failed'), findsNothing);
  });
}
