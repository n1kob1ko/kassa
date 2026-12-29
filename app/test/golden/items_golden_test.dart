import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/data/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';

// Bildvergleich des Bereichs Artikel gegen den freigegebenen Entwurf. Neu
// erzeugen mit `flutter test --update-goldens test/golden/items_golden_test.dart`.

/// Bowls: der zweite Artikel ist außer Verkauf, Favoriten und Marken stehen.
Future<void> _bowls(
  WidgetTester t, {
  Brightness brightness = Brightness.light,
}) async {
  await pumpItems(t, brightness: brightness);
  final repo = containerOf(t).read(catalogRepositoryProvider);
  await repo.updateItem('huhn-bowl', favorite: true);
  await repo.updateItem('tofu-bowl', favorite: true, inSale: false);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Artikel, Bowls mit gewähltem ersten Artikel (hell)', (t) async {
    await _bowls(t);
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_liste_hell.png'),
    );
  });

  testWidgets('Artikel, Preis ändern (hell)', (t) async {
    await _bowls(t);
    await t.tap(find.byKey(const Key('edit-price')));
    await t.pumpAndSettle();
    await tapKeys(t, '1 2 , 5');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_preis_aendern_hell.png'),
    );
  });

  testWidgets('Artikel, Getränke mit Pfand (dunkel)', (t) async {
    await _bowls(t, brightness: Brightness.dark);
    await selectCategory(t, 'getraenke');
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_liste_dunkel.png'),
    );
  });

  // 1.22.0: Artikel selbst anlegen, Kategorie mit "Bon geht an", entfernte
  // Artikel zurückholen.
  Future<void> tapKey(WidgetTester t, String key) async {
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  testWidgets('Artikel, neuer Artikel: Name (hell)', (t) async {
    await _bowls(t);
    await tapKey(t, 'new-item');
    await t.enterText(
      find.byKey(const Key('catalog-name-field')),
      'Mango Lassi',
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_neu_name_hell.png'),
    );
  });

  testWidgets('Artikel, neuer Artikel: Steuersatz und Preis (dunkel)', (
    t,
  ) async {
    await _bowls(t, brightness: Brightness.dark);
    await tapKey(t, 'new-item');
    await t.enterText(
      find.byKey(const Key('catalog-name-field')),
      'Mango Lassi',
    );
    await t.pumpAndSettle();
    await tapKey(t, 'save-name');
    await tapKey(t, 'tax-10');
    await tapKeys(t, '3 , 5 0');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_neu_preis_dunkel.png'),
    );
  });

  testWidgets('Artikel, Kategorie bearbeiten mit "Bon geht an" (hell)', (
    t,
  ) async {
    await _bowls(t);
    await tapKey(t, 'edit-category');
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_kategorie_hell.png'),
    );
  });

  testWidgets('Artikel, entfernte Artikel aufgeklappt (hell)', (t) async {
    await _bowls(t);
    final repo = containerOf(t).read(catalogRepositoryProvider);
    await repo.updateItem('rind-bowl', archived: true);
    await t.pumpAndSettle();
    await tapKey(t, 'archived-toggle');
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_entfernt_hell.png'),
    );
  });
}
