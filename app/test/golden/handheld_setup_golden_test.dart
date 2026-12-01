import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/secure_link.dart' show pairingValid;
import 'package:material_ui/material_ui.dart';

import '../support/remote_harness.dart';

// Bildvergleich des ersten Starts als Handgerät (Stufe 4b-1, Task 10):
// erster Bildschirm hochkant, Scannen hell und dunkel, "Verbunden mit …"
// auf Arabisch, "Der Code gilt nicht mehr" mit Schrift 1,3. Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_setup_golden_test.dart`.

const _phone = Size(360, 640);

Future<void> _toScan(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('setup-handheld')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('setup-handheld')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('erster Bildschirm hochkant 360 x 640 (hell)', (t) async {
    final register = await startRegister(t);
    await startHandheldApp(
      t,
      register,
      camera: FakeCamera(),
      ids: MemoryIdentityStore(),
      size: _phone,
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_start_hochkant.png'),
    );
    await endHandheldApp(t, register);
  });

  for (final (name, brightness) in [
    ('hell', Brightness.light),
    ('dunkel', Brightness.dark),
  ]) {
    testWidgets('Scannen ($name)', (t) async {
      final register = await startRegister(t);
      await startHandheldApp(
        t,
        register,
        camera: FakeCamera(),
        ids: MemoryIdentityStore(),
        size: _phone,
        brightness: brightness,
      );
      await t.pumpAndSettle();
      await _toScan(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(KassaApp),
        matchesGoldenFile('goldens/handgeraet_scannen_$name.png'),
      );
      await endHandheldApp(t, register);
    });
  }

  testWidgets('"Verbunden mit …" auf Arabisch (hell)', (t) async {
    final register = await startRegister(t);
    final hub = register.ensureHub();
    await newPairing(t, hub);
    final code = await newPairing(t, hub);
    final camera = FakeCamera();
    await startHandheldApp(
      t,
      register,
      camera: camera,
      ids: MemoryIdentityStore(),
      size: _phone,
      prepare: (c) async {
        final settings = c.read(settingsRepositoryProvider);
        await settings.save(
          (await settings.current()).copyWith(language: AppLanguage.ar),
        );
      },
    );
    await t.pumpAndSettle();
    await _toScan(t);
    camera.read(code.encode());
    await handheldUntil(t, find.byKey(const Key('handheld-paired')));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_verbunden_arabisch.png'),
    );
    await t.pump(const Duration(seconds: 3));
    await endHandheldApp(t, register);
  });

  testWidgets('"Der Code gilt nicht mehr", Schrift 1,3 (hell)', (t) async {
    final register = await startRegister(t);
    final code = await newPairing(t, register.ensureHub());
    register.clock.value = register.clock.value.add(
      pairingValid + const Duration(seconds: 1),
    );
    final camera = FakeCamera();
    await startHandheldApp(
      t,
      register,
      camera: camera,
      ids: MemoryIdentityStore(),
      size: _phone,
      textScale: 1.3,
    );
    await t.pumpAndSettle();
    await _toScan(t);
    camera.read(code.encode());
    await handheldUntil(t, find.byKey(const Key('scan-again')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_code_abgelaufen_gross.png'),
    );
    await endHandheldApp(t, register);
  });
}
