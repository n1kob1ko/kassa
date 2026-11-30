import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/data/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/items_pump.dart';
import '../support/kassa_pump.dart';

// Bild der Rückfrage "Wieder auf nicht erfasst" im Blatt der Allergene. Neu
// erzeugen mit
// `flutter test --update-goldens test/golden/allergen_reset_confirm_golden_test.dart`.

void main() {
  testWidgets('Allergene, Blatt mit der Rückfrage vor dem Löschen (hell)', (
    t,
  ) async {
    await pumpItems(t, category: 'getraenke');
    await containerOf(
      t,
    ).read(catalogRepositoryProvider).setItemAllergens('cola', {'A', 'G'});
    await t.tap(find.byKey(const Key('row-cola')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('detail-allergens')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('detail-allergens')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('allergen-reset')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('allergen-reset-question')), findsOneWidget);
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/artikel_allergene_frage_hell.png'),
    );
  });
}
