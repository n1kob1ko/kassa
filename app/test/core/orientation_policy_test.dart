// Hoch- und Querformat nach der Rolle des Geräts (Stufe 4b-1, Spec 3):
// Ein Handgerät läuft hochkant, eine Kassa weiter quer.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/orientation_policy.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/device_role.dart';

import '../support/pump.dart';

const _portrait = [DeviceOrientation.portraitUp];
const _landscape = [
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];

/// Zeichnet jeden Aufruf von `SystemChrome.setPreferredOrientations` auf.
List<List<String>> _recordOrientations(WidgetTester t) {
  final calls = <List<String>>[];
  final messenger = t.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemChrome.setPreferredOrientations') {
      calls.add((call.arguments as List).cast<String>());
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

const _portraitWire = ['DeviceOrientation.portraitUp'];

void main() {
  test('orientationsFor: Handgerät hochkant, auch am Tablet; Kassa quer, '
      'auch am Telefon; nicht eingerichtet am Telefon (kurze Seite 360) '
      'hochkant, am Tablet (kurze Seite 600) quer', () {
    for (final setUp in [true, false]) {
      for (final side in [360.0, 600.0, 800.0]) {
        expect(
          orientationsFor(
            role: DeviceRole.handheld,
            setUp: setUp,
            shortestSideDp: side,
          ),
          _portrait,
          reason: 'Handgerät, eingerichtet $setUp, $side dp',
        );
      }
    }
    for (final side in [360.0, 599.0, 600.0, 800.0]) {
      expect(
        orientationsFor(
          role: DeviceRole.register,
          setUp: true,
          shortestSideDp: side,
        ),
        _landscape,
        reason: 'Kassa, $side dp',
      );
    }
    expect(
      orientationsFor(
        role: DeviceRole.register,
        setUp: false,
        shortestSideDp: 360,
      ),
      _portrait,
    );
    expect(
      orientationsFor(
        role: DeviceRole.register,
        setUp: false,
        shortestSideDp: 599.9,
      ),
      _portrait,
    );
    expect(
      orientationsFor(
        role: DeviceRole.register,
        setUp: false,
        shortestSideDp: 600,
      ),
      _landscape,
    );
    expect(kassaStartOrientations, _landscape);
  });

  testWidgets('die App setzt beim Wechsel der Rolle auf Handgerät hochkant '
      '(SystemChrome-Aufruf aufgezeichnet); eine Kassa setzt nie hochkant', (
    t,
  ) async {
    final calls = _recordOrientations(t);
    // Eine eingerichtete Kassa auf einem Telefon: quer wie beim Start, also
    // kein Aufruf.
    await pumpApp(
      t,
      const KassaApp(),
      size: const Size(400, 800),
      overrides: await memoryOverrides(),
    );
    await t.pumpAndSettle();
    expect(calls, isEmpty);

    final container = ProviderScope.containerOf(
      t.element(find.byType(KassaApp)),
    );
    await container
        .read(settingsRepositoryProvider)
        .becomeHandheld(
          registerName: 'Kassa',
          registerAddress: '192.0.2.10',
          number: 1,
        );
    await t.pumpAndSettle();
    expect(calls, [_portraitWire]);
    expect(t.takeException(), isNull);

    // Die Größe ändert sich: hochkant bleibt, kein neuer Aufruf.
    t.view.physicalSize = const Size(800, 400);
    await t.pumpAndSettle();
    expect(calls, [_portraitWire]);
  });

  testWidgets('eine eingerichtete Kassa am Tablet setzt nichts', (
    t,
  ) async {
    final calls = _recordOrientations(t);
    await pumpApp(t, const KassaApp(), overrides: await memoryOverrides());
    await t.pumpAndSettle();
    expect(calls, isEmpty);
  });

  testWidgets('noch nicht eingerichtet am Tablet: nichts; am Telefon: '
      'hochkant', (t) async {
    final calls = _recordOrientations(t);
    await pumpApp(
      t,
      const KassaApp(),
      overrides: await memoryOverrides(seeded: false),
    );
    await t.pumpAndSettle();
    expect(calls, isEmpty);
    t.view.physicalSize = const Size(360, 640);
    await t.pumpAndSettle();
    expect(calls, [_portraitWire]);
    // Zurück auf die Größe eines Tablets: wieder quer.
    t.view.physicalSize = const Size(1280, 800);
    await t.pumpAndSettle();
    expect(calls, [
      _portraitWire,
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    ]);
  });

  testWidgets('ein Fehler beim Setzen der Lage (kein Android) wirft nicht', (
    t,
  ) async {
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        throw PlatformException(code: 'nope');
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpApp(
      t,
      const KassaApp(),
      size: const Size(360, 640),
      overrides: await memoryOverrides(seeded: false),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
