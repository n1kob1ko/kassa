// Stufe 4b-2a, Task 16 (Stelle S): "Mit Beispieldaten starten" am ersten
// Bildschirm ist am Telefon hochkant mindestens 56 dp hoch und breit (wie
// jede Taste am Handgerät). Am Tablet bleibt sie wie in 1.17.0 (48 dp).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('360 x 640 hochkant, Schrift $scale: setup-demo ist '
        'mindestens 56 dp hoch und breit', (t) async {
      await pumpApp(
        t,
        const KassaApp(),
        overrides: await memoryOverrides(seeded: false),
        size: const Size(360, 640),
        textScale: scale,
      );
      await t.pumpAndSettle();
      final demo = find.byKey(const Key('setup-demo'));
      await t.ensureVisible(demo);
      await t.pumpAndSettle();
      final r = t.getRect(demo);
      expect(r.height, greaterThanOrEqualTo(KassaTokens.handheldMinTap));
      expect(r.width, greaterThanOrEqualTo(KassaTokens.handheldMinTap));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('1280 x 800 (Tablet): setup-demo bleibt 48 dp hoch', (t) async {
    await pumpApp(
      t,
      const KassaApp(),
      overrides: await memoryOverrides(seeded: false),
    );
    await t.pumpAndSettle();
    final r = t.getRect(find.byKey(const Key('setup-demo')));
    expect(r.height, KassaTokens.minTap);
    expect(t.takeException(), isNull);
  });
}
