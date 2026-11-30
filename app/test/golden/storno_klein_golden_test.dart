import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

// Bildvergleich des Blatts "Stornieren" auf 1024 x 600 mit dem Grund "Ist
// aus" und dem Schalter "Für heute sperren" (Stufe 3a, Task 11, Punkt 1).
// Neu erzeugen mit
// `flutter test --update-goldens test/golden/storno_klein_golden_test.dart`.

Future<void> _sheet(WidgetTester t, AppLanguage language) async {
  await pumpKassa(
    t,
    size: const Size(1024, 600),
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
  final order = await tisch5(ordersOf(t), staff: await staffOf(t));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('table-tile-5')));
  await t.pumpAndSettle();
  final bowl = find.byKey(
    Key('ordered-line-${lineOfItem(order, 'huhn-bowl').id}'),
  );
  await t.ensureVisible(bowl);
  await t.pumpAndSettle();
  await t.tap(bowl);
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('cancel-reason-soldOut')));
  await t.pumpAndSettle();
}

void main() {
  for (final (name, file, language) in [
    ('hell', 'storno_klein_ist_aus_hell', AppLanguage.de),
    ('Arabisch', 'storno_klein_ist_aus_arabisch_hell', AppLanguage.ar),
  ]) {
    testWidgets('Stornieren 1024 x 600, "Ist aus" mit Schalter ($name)', (
      t,
    ) async {
      await _sheet(t, language);
      expect(find.byKey(const Key('cancel-sold-out-toggle')), findsOneWidget);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(KassaApp),
        matchesGoldenFile('goldens/$file.png'),
      );
    });
  }
}
