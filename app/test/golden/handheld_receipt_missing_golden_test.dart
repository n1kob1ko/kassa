import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:material_ui/material_ui.dart';

import '../features/orders/handheld_receipt_missing_test.dart'
    show openRegister, seedReceipt;
import '../support/kassa_pump.dart';

// Bilder der Übersicht "Tische" an der Kassa mit der Zeile "Bon … vom
// Handgerät ist nicht gedruckt." und "Drucken" (Stufe 4b-2a, Fixwelle, Spec
// 5.3). Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_receipt_missing_golden_test.dart`.

void main() {
  for (final (name, brightness, language) in [
    ('hell', Brightness.light, AppLanguage.de),
    ('dunkel', Brightness.dark, AppLanguage.de),
    ('arabisch', Brightness.light, AppLanguage.ar),
  ]) {
    testWidgets('Tische: Bon vom Handgerät nicht gedruckt ($name)', (t) async {
      await openRegister(t, brightness: brightness);
      await setSettings(t, (s) => s.copyWith(language: language));
      await seedReceipt(t, 5);
      await seedReceipt(t, 7);
      expect(
        find.byKey(const Key('handheld-receipt-missing')),
        findsNWidgets(2),
      );
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(KassaApp),
        matchesGoldenFile('goldens/tische_bon_handgeraet_fehlt_$name.png'),
      );
    });
  }
}
