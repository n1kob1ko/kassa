import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart' show setSettings;
import '../support/rooms.dart';
import '../support/settings_pump.dart';

// Bilder der Karte "Räume" in den Einstellungen. Neu erzeugen mit
// `flutter test --update-goldens test/golden/room_settings_golden_test.dart`.

RegisterSettings _restaurant(RegisterSettings s) =>
    s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12);

RegisterSettings _two(RegisterSettings s) =>
    _restaurant(s).copyWith(rooms: beispielRooms());

Future<void> _scrollTo(WidgetTester t, String key) async {
  await Scrollable.ensureVisible(
    t.element(find.byKey(Key(key))),
    alignment: 0.05,
  );
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('Einstellungen, Räume ohne Raum (hell)', (t) async {
    await pumpSettings(t);
    await setSettings(t, _restaurant);
    await _scrollTo(t, 'tables-section');
    await _look(t, 'einstellungen_raeume_leer_hell');
  });

  for (final (name, brightness) in [
    ('hell', Brightness.light),
    ('dunkel', Brightness.dark),
  ]) {
    testWidgets('Einstellungen, zwei Räume ($name)', (t) async {
      await pumpSettings(t, brightness: brightness);
      await setSettings(t, _two);
      await _scrollTo(t, 'tables-section');
      await _look(t, 'einstellungen_raeume_zwei_$name');
    });
  }

  testWidgets('Einstellungen, zwei Räume (1024 x 600, große Schrift)', (
    t,
  ) async {
    await pumpSettings(t, size: const Size(1024, 600), textScale: 1.3);
    await setSettings(t, _two);
    await _scrollTo(t, 'room-section');
    await _look(t, 'einstellungen_raeume_zwei_klein');
  });

  testWidgets('Einstellungen, zwei Räume (Arabisch)', (t) async {
    await pumpSettings(t);
    await setSettings(t, (s) => _two(s).copyWith(language: AppLanguage.ar));
    await _scrollTo(t, 'tables-section');
    await _look(t, 'einstellungen_raeume_zwei_arabisch');
  });

  testWidgets('Einstellungen, Raum entfernen, Rückfrage (hell)', (t) async {
    await pumpSettings(t);
    await setSettings(t, _two);
    await t.ensureVisible(find.byKey(const Key('room-remove-gastgarten')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('room-remove-gastgarten')));
    await t.pumpAndSettle();
    await _look(t, 'einstellungen_raeume_entfernen_hell');
  });

  testWidgets('Einstellungen, Blatt mit den Namen der Räume (hell)', (t) async {
    await pumpSettings(t);
    await setSettings(t, _two);
    await t.ensureVisible(find.byKey(const Key('room-add')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('room-add')));
    await t.pumpAndSettle();
    await _look(t, 'einstellungen_raeume_name_blatt_hell');
  });
}
