import 'dart:math' show Random;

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

// Bilder der Karte "Handgeräte", wenn die Kassa im WLAN nicht lauschen kann
// (Stufe 4b-2a, Task 2, Spec 5.8 Punkt 4): die rote Zeile mit "Noch einmal
// versuchen" über einem Gerät. Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_listen_failure_golden_test.dart`.

class _Screen implements ScreenOn {
  @override
  Future<void> set(bool on) async {}
}

class _Failed extends HubListenError {
  @override
  bool build() => true;

  @override
  void retry() {}
}

final _one = [
  HubPresence(
    handheldId: 'b' * 32,
    number: 1,
    connected: false,
    lastSeenAt: DateTime(2026, 11, 17, 19, 42),
  ),
];

Future<void> _open(WidgetTester t, {required AppLanguage language}) async {
  await pumpSettings(
    t,
    extra: [
      hubListeningProvider.overrideWith((ref) async => null),
      hubListenErrorProvider.overrideWith(_Failed.new),
      screenOnProvider.overrideWithValue(_Screen()),
      handheldKeysProvider.overrideWithValue(MemoryHandheldKeys()),
      ownAddressesProvider.overrideWithValue(() async => const ['192.0.2.30']),
      hubRandomProvider.overrideWithValue(Random(11)),
      remoteAppVersionProvider.overrideWithValue('1.17.0'),
      handheldPresenceProvider.overrideWithValue(_one),
    ],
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

void main() {
  for (final (name, language) in [
    ('hell', AppLanguage.de),
    ('arabisch', AppLanguage.ar),
  ]) {
    testWidgets('Karte Handgeräte: die Kassa kann nicht lauschen ($name)', (
      t,
    ) async {
      await _open(t, language: language);
      expect(find.byKey(const Key('handheld-listen-error')), findsOneWidget);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(KassaApp),
        matchesGoldenFile('goldens/einstellungen_handgeraete_lauschen_$name.png'),
      );
      await t.pumpWidget(const SizedBox());
      for (var i = 0; i < 3; i++) {
        await handheldTick(t);
      }
    });
  }
}
