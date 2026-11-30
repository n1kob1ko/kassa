import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:material_ui/material_ui.dart';

import '../support/orders.dart';
import '../support/rooms.dart';

// Bilder vom Anordnen des Tischplans. Neu erzeugen mit `flutter test
// --update-goldens test/golden/floor_plan_arrange_golden_test.dart`.

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Der Chef ordnet das Lokal (Tisch 1 bis 4 im Plan, 5 bis 12 darunter) an,
/// Tisch 2 ist besetzt; Tisch 3 (quer) ist gewählt.
Future<void> _selected(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpChefRooms(
    t,
    size: size,
    brightness: brightness,
    textScale: textScale,
    language: language,
  );
  await tableOrder(ordersOf(t), number: 2);
  await t.pumpAndSettle();
  await _tap(t, 'plan-arrange');
  await _tap(t, 'plan-table-3');
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  expect(find.byKey(const Key('plan-arrange-view')), findsOneWidget);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('Anordnen im Gastgarten ohne Plan (hell)', (t) async {
    await pumpChefRooms(t);
    await _tap(t, 'room-tab-gastgarten');
    await _tap(t, 'plan-arrange');
    await _look(t, 'tischplan_anordnen_leer_hell');
  });

  testWidgets('Anordnen, Tisch 3 gewählt (hell)', (t) async {
    await _selected(t);
    await _look(t, 'tischplan_anordnen_gewaehlt_hell');
  });

  testWidgets('Anordnen, Tisch 3 gewählt (dunkel)', (t) async {
    await _selected(t, brightness: Brightness.dark);
    await _look(t, 'tischplan_anordnen_gewaehlt_dunkel');
  });

  testWidgets('Anordnen, Tisch 3 gewählt (1024 x 600, große Schrift)', (
    t,
  ) async {
    await _selected(t, size: const Size(1024, 600), textScale: 1.3);
    await _look(t, 'tischplan_anordnen_gewaehlt_klein');
  });

  testWidgets('Anordnen, Tisch 3 gewählt (Arabisch)', (t) async {
    await _selected(t, language: AppLanguage.ar);
    await _look(t, 'tischplan_anordnen_gewaehlt_arabisch');
  });
}
