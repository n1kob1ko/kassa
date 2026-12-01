import 'dart:math' show Random;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/devices/screen_on.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/hub.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart';
import '../support/remote_harness.dart' show handheldTick;
import '../support/settings_pump.dart';

// Bilder der Karte "Handgeräte" in den Einstellungen und des Blatts mit dem
// QR-Code (Stufe 4b-1, Task 11). Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_settings_golden_test.dart`.

class _Screen implements ScreenOn {
  @override
  Future<void> set(bool on) async {}
}

/// Zwei Handgeräte: 1 verbunden mit Anna, 2 grau (zuletzt um 19:42).
final _two = [
  HubPresence(
    handheldId: 'a' * 32,
    number: 1,
    connected: true,
    lastSeenAt: DateTime(2026, 11, 17, 20, 5),
    staffName: 'Anna',
  ),
  HubPresence(
    handheldId: 'b' * 32,
    number: 2,
    connected: false,
    lastSeenAt: DateTime(2026, 11, 17, 19, 42),
  ),
];

/// Was die Bilder von Netz, Zufall und Version unabhängig macht.
List<Override> _overrides({List<HubPresence>? devices}) => [
  hubListeningProvider.overrideWith((ref) async => null),
  screenOnProvider.overrideWithValue(_Screen()),
  handheldKeysProvider.overrideWithValue(MemoryHandheldKeys()),
  ownAddressesProvider.overrideWithValue(() async => const ['192.0.2.30']),
  hubRandomProvider.overrideWithValue(Random(11)),
  remoteAppVersionProvider.overrideWithValue('1.17.0'),
  if (devices != null) handheldPresenceProvider.overrideWithValue(devices),
];

Future<void> _open(
  WidgetTester t, {
  Brightness brightness = Brightness.light,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
  List<HubPresence>? devices,
}) async {
  await pumpSettings(
    t,
    brightness: brightness,
    size: size,
    textScale: textScale,
    extra: _overrides(devices: devices),
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
    ),
  );
  await Scrollable.ensureVisible(
    t.element(find.byKey(const Key('handheld-card'))),
    alignment: 0.05,
  );
  await t.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester t) async {
  await t.tap(find.byKey(const Key('handheld-pair')));
  for (var i = 0; i < 100; i++) {
    if (find.byKey(const Key('handheld-pair-qr')).evaluate().isNotEmpty) break;
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

/// Schließt alles, damit kein Zeitgeber übrig bleibt.
Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  for (var i = 0; i < 3; i++) {
    await handheldTick(t);
  }
}

void main() {
  testWidgets('Karte Handgeräte ohne Gerät (hell)', (t) async {
    await _open(t);
    await _look(t, 'einstellungen_handgeraete_leer_hell');
    await _end(t);
  });

  for (final (name, brightness) in [
    ('hell', Brightness.light),
    ('dunkel', Brightness.dark),
  ]) {
    testWidgets('Karte Handgeräte mit zwei Geräten ($name)', (t) async {
      await _open(t, brightness: brightness, devices: _two);
      await _look(t, 'einstellungen_handgeraete_zwei_$name');
      await _end(t);
    });
  }

  testWidgets('Karte Handgeräte mit zwei Geräten (Arabisch)', (t) async {
    await _open(t, language: AppLanguage.ar, devices: _two);
    await _look(t, 'einstellungen_handgeraete_zwei_arabisch');
    await _end(t);
  });

  testWidgets('Karte Handgeräte mit zwei Geräten (1024 x 600, große Schrift)', (
    t,
  ) async {
    await _open(
      t,
      size: const Size(1024, 600),
      textScale: 1.3,
      devices: _two,
    );
    await _look(t, 'einstellungen_handgeraete_zwei_klein');
    await _end(t);
  });

  for (final (name, brightness) in [
    ('hell', Brightness.light),
    ('dunkel', Brightness.dark),
  ]) {
    testWidgets('Blatt mit dem QR-Code ($name)', (t) async {
      await _open(t, brightness: brightness);
      await _openSheet(t);
      expect(find.byKey(const Key('handheld-pair-qr')), findsOneWidget);
      await _look(t, 'handgeraet_verbinden_code_$name');
      await _end(t);
    });
  }

  testWidgets('Blatt: der Code ist abgelaufen (große Schrift)', (t) async {
    await _open(t, size: const Size(1024, 600), textScale: 1.3);
    await _openSheet(t);
    await t.pump(const Duration(minutes: 5));
    await handheldTick(t);
    await t.pumpAndSettle();
    expect(find.text('Der Code ist abgelaufen.'), findsOneWidget);
    await _look(t, 'handgeraet_verbinden_abgelaufen_gross');
    await _end(t);
  });
}
