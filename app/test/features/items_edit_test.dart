import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:material_ui/material_ui.dart';

import '../support/items_pump.dart';
import '../support/kassa_pump.dart';

/// 1.22.0: im Bereich Artikel anlegen, umbenennen, Steuersatz, Kategorie,
/// entfernen und zurückholen, Kategorie mit "Bon geht an".
void main() {
  Future<void> tap(WidgetTester t, String key) async {
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  Future<void> typeName(WidgetTester t, String name) async {
    await t.enterText(find.byKey(const Key('catalog-name-field')), name);
    await t.pumpAndSettle();
  }

  bool enabled(WidgetTester t, String key) {
    final button = t.widget(find.byKey(Key(key)));
    return (button as dynamic).onPressed != null;
  }

  testWidgets('Neuer Artikel: Name, 10 %, Preis 3,50 → in der Liste, gewählt, '
      'im Verkauf', (t) async {
    await pumpItems(t, category: 'getraenke');
    await tap(t, 'new-item');
    expect(find.byKey(const Key('new-item-name')), findsOneWidget);
    expect(enabled(t, 'save-name'), isFalse, reason: 'ohne Namen kein Weiter');
    await typeName(t, '  Mango Lassi ');
    expect(enabled(t, 'save-name'), isTrue);
    await tap(t, 'save-name');

    // Schritt 2: Getränke haben meist 20 %, also ist 20 % vorgewählt.
    expect(find.byKey(const Key('new-item-price')), findsOneWidget);
    expect(find.text('Mango Lassi'), findsWidgets);
    expect(enabled(t, 'save-price'), isFalse, reason: 'noch nichts getippt');
    await tap(t, 'tax-10');
    for (final k in ['3', ',', '5', '0']) {
      await tap(t, 'key-${k == ',' ? 'comma' : k}');
    }
    await tap(t, 'save-price');

    final c = await catalogNow(t);
    final item = c.items.singleWhere((i) => i.name == 'Mango Lassi');
    expect(item.priceCents, 350);
    expect(item.taxRate, TaxRate.reduced1);
    expect(item.categoryId, 'getraenke');
    expect(item.inSale, isTrue);
    expect(find.byKey(Key('row-${item.id}')), findsOneWidget);
    // Gewählt: rechts steht wieder die Detailspalte mit "Artikel entfernen".
    expect(find.byKey(const Key('remove-item')), findsOneWidget);
    expect(find.byKey(const Key('detail-price')), findsOneWidget);
  });

  testWidgets('Neuer Artikel: zwei schnelle Tipps auf Anlegen legen ihn '
      'einmal an', (t) async {
    await pumpItems(t, category: 'getraenke');
    await tap(t, 'new-item');
    await typeName(t, 'Ayran');
    await tap(t, 'save-name');
    await tap(t, 'key-3');
    await t.tap(find.byKey(const Key('save-price')));
    await t.tap(find.byKey(const Key('save-price')), warnIfMissed: false);
    await t.pumpAndSettle();
    final c = await catalogNow(t);
    expect(c.items.where((i) => i.name == 'Ayran'), hasLength(1));
  });

  testWidgets('Kategorie mit langem Namen aus der Datei: "Bon geht an" lässt '
      'sich trotzdem speichern', (t) async {
    await pumpItems(t, category: 'getraenke');
    final long = 'Getränke ${'x' * 70}';
    await t.runAsync(
      () => containerOf(t)
          .read(databaseProvider)
          .customUpdate(
            "UPDATE categories SET name = ? WHERE id = 'getraenke'",
            variables: [Variable.withString(long)],
          ),
    );
    await t.pumpAndSettle();
    await tap(t, 'edit-category');
    expect(enabled(t, 'save-category'), isTrue);
  });

  testWidgets('Neuer Artikel: Abbrechen im zweiten Schritt geht zurück zum '
      'Namen, Abbrechen dort legt nichts an', (t) async {
    await pumpItems(t);
    final before = (await catalogNow(t)).items.length;
    await tap(t, 'new-item');
    await typeName(t, 'Eis');
    await tap(t, 'save-name');
    await tap(t, 'cancel-price');
    expect(find.byKey(const Key('new-item-name')), findsOneWidget);
    expect(find.text('Eis'), findsWidgets, reason: 'der Name bleibt');
    await tap(t, 'cancel-name');
    expect((await catalogNow(t)).items, hasLength(before));
  });

  testWidgets('Name ändern über den Namen oben', (t) async {
    await pumpItems(t);
    await openItem(t, 'cola');
    await tap(t, 'edit-name');
    expect(find.byKey(const Key('rename-item')), findsOneWidget);
    await typeName(t, 'Cola Zero');
    await tap(t, 'save-name');
    expect((await catalogNow(t)).item('cola').name, 'Cola Zero');
    expect(find.byKey(const Key('rename-item')), findsNothing);
  });

  testWidgets(
    'Steuersatz über die Tasten, 19 % nur bei einem Artikel mit 19 %',
    (t) async {
      await pumpItems(t);
      await openItem(t, 'cola');
      expect(find.byKey(const Key('tax-19')), findsNothing);
      await tap(t, 'tax-13');
      expect((await catalogNow(t)).item('cola').taxRate, TaxRate.reduced2);
    },
  );

  testWidgets('Kategorie wechseln: Artikel steht danach in der neuen '
      'Kategorie und bleibt gewählt', (t) async {
    await pumpItems(t);
    await openItem(t, 'cola');
    await tap(t, 'item-category');
    expect(find.byKey(const Key('category-picker')), findsOneWidget);
    await tap(t, 'move-to-snacks');
    expect((await catalogNow(t)).item('cola').categoryId, 'snacks');
    expect(find.byKey(const Key('row-cola')), findsOneWidget);
  });

  testWidgets('Entfernen mit Rückgängig; danach Entfernte Artikel und '
      'Zurückholen', (t) async {
    await pumpItems(t);
    await openItem(t, 'cola');
    await tap(t, 'remove-item');
    expect((await catalogNow(t)).items.any((i) => i.id == 'cola'), isFalse);
    expect(find.byKey(const Key('row-cola')), findsNothing);
    expect(find.text('Cola 0,33 l entfernt'), findsOneWidget);
    await tap(t, 'undo');
    expect((await catalogNow(t)).items.any((i) => i.id == 'cola'), isTrue);

    await openItem(t, 'cola');
    await tap(t, 'remove-item');
    await t.pump(const Duration(seconds: 8));
    await t.pumpAndSettle();
    expect(find.text('Entfernter Artikel (1)'), findsOneWidget);
    await tap(t, 'archived-toggle');
    await tap(t, 'restore-cola');
    expect((await catalogNow(t)).items.any((i) => i.id == 'cola'), isTrue);
    expect(find.byKey(const Key('archived-items')), findsNothing);
  });

  testWidgets('Neue Kategorie mit Schank: in der Leiste gewählt, Bon geht an '
      'die Schank', (t) async {
    await pumpItems(t);
    final settings = containerOf(t).read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(
        stations: const [Station(key: 'schank')],
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('new-category')),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tap(t, 'new-category');
    expect(find.byKey(const Key('category-sheet')), findsOneWidget);
    expect(enabled(t, 'save-category'), isFalse);
    await typeName(t, 'Kaffee');
    await tap(t, 'category-target-schank');
    await tap(t, 'save-category');

    final c = await catalogNow(t);
    final k = c.categories.singleWhere((x) => x.name == 'Kaffee');
    expect(c.categories.last.id, k.id);
    final s = await settings.current();
    expect(s.categoryStations[k.id], 'schank');
    expect(find.byKey(Key('cat-${k.id}')), findsOneWidget);
    // Die neue Kategorie ist gewählt und leer.
    expect(find.byKey(const Key('row-cola')), findsNothing);
  });

  testWidgets('Kategorie bearbeiten: Kein Zettel, umbenennen; Entfernen '
      'gesperrt, solange Artikel darin stehen', (t) async {
    await pumpItems(t, category: 'getraenke');
    await tap(t, 'edit-category');
    expect(find.byKey(const Key('remove-category-blocked')), findsOneWidget);
    await typeName(t, 'Drinks');
    await tap(t, 'category-target-none');
    await tap(t, 'remove-category');
    expect(
      find.byKey(const Key('category-sheet')),
      findsOneWidget,
      reason: 'gesperrt: das Blatt bleibt offen',
    );
    await tap(t, 'save-category');
    final c = await catalogNow(t);
    expect(c.categories.singleWhere((x) => x.id == 'getraenke').name, 'Drinks');
    final s = await containerOf(t).read(settingsRepositoryProvider).current();
    expect(s.kitchenSkipCategories, contains('getraenke'));
  });

  testWidgets('leere Kategorie entfernen mit Rückgängig', (t) async {
    await pumpItems(t);
    final repo = containerOf(t).read(catalogRepositoryProvider);
    final k = await repo.createCategory('Leer');
    await t.pumpAndSettle();
    await selectCategory(t, k);
    await tap(t, 'edit-category');
    await tap(t, 'remove-category');
    expect((await catalogNow(t)).categories.any((x) => x.id == k), isFalse);
    await tap(t, 'undo');
    expect((await catalogNow(t)).categories.any((x) => x.id == k), isTrue);
  });
}
