import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

// Bildvergleich zu "Ausverkauft" (Stufe 3a, Task 10). Neu erzeugen mit
// `flutter test --update-goldens test/golden/sold_out_golden_test.dart`.

Future<void> _mark(WidgetTester t, List<String> ids) async {
  final staff = containerOf(t).read(sessionProvider)!;
  final repo = containerOf(t).read(soldOutRepositoryProvider);
  for (final id in ids) {
    await repo.mark(id, staff: staff);
  }
  await t.pumpAndSettle();
}

/// Die Kassa mit zwei Zeilen am Bon; in den Bowls sind Huhn Bowl und Rind
/// Bowl ausverkauft.
Future<void> _kassa(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpKassa(t, size: size, brightness: brightness);
  if (language != AppLanguage.de) {
    await setSettings(t, (s) => s.copyWith(language: language));
  }
  await tapItem(t, 'cola');
  await tapItem(t, 'teigtaschen');
  await t.tap(find.byKey(const Key('cat-bowls')));
  await t.pumpAndSettle();
  await _mark(t, ['huhn-bowl', 'rind-bowl']);
}

Future<void> _expectImage(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  for (final (name, file, brightness, language) in [
    ('hell', 'kassa_ausverkauft_hell', Brightness.light, AppLanguage.de),
    ('dunkel', 'kassa_ausverkauft_dunkel', Brightness.dark, AppLanguage.de),
    (
      'arabisch',
      'kassa_ausverkauft_arabisch',
      Brightness.light,
      AppLanguage.ar,
    ),
  ]) {
    testWidgets('Kassa mit zwei gesperrten Bowls ($name)', (t) async {
      await _kassa(t, brightness: brightness, language: language);
      await _expectImage(t, file);
    });
  }

  testWidgets('Blatt "Heute ausverkauft" (hell)', (t) async {
    await pumpKassa(t);
    await t.longPress(find.byKey(const Key('item-huhn-bowl')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sold-out-sheet')), findsOneWidget);
    await _expectImage(t, 'ausverkauft_blatt_hell');
  });

  testWidgets('Blatt "Wieder da" 960 x 600 (dunkel)', (t) async {
    await pumpKassa(t, size: const Size(960, 600), brightness: Brightness.dark);
    await _mark(t, ['huhn-bowl']);
    await t.longPress(find.byKey(const Key('item-huhn-bowl')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sold-out-clear')), findsOneWidget);
    await _expectImage(t, 'ausverkauft_blatt_wieder_da_klein_dunkel');
  });

  testWidgets('Stornieren mit "Ist aus": Schalter "Für heute sperren" (hell)', (
    t,
  ) async {
    await pumpRestaurant(t);
    final order = await tisch5(ordersOf(t));
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    await _tap(t, 'ordered-line-${lineOfItem(order, 'huhn-bowl').id}');
    await _tap(t, 'cancel-reason-soldOut');
    expect(find.byKey(const Key('cancel-sold-out-toggle')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('cancel-sold-out-toggle')));
    await t.pumpAndSettle();
    await _expectImage(t, 'storno_ist_aus_sperren_hell');
  });

  testWidgets('Abschluss mit zwei ausverkauften Artikeln (hell)', (t) async {
    await pumpCloseReady(t);
    await _mark(t, ['cola', 'pommes']);
    await tapKeys(t, '1 6 8 , 2 0');
    await _tap(t, 'count-next');
    expect(find.byKey(const Key('close-sold-out-hint')), findsOneWidget);
    await _expectImage(t, 'abschluss_ausverkauft_hell');
  });
}
