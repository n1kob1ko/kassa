// Die Karte "Handgeräte" in den Einstellungen der Kassa (Stufe 4b-1, Task
// 11, Spec 5.2): nur "Restaurant", nur Chef; das Blatt mit dem QR-Code,
// Verbinden, Anmelden, Trennen, "Entfernen" mit "Rückgängig". Die Kassa ist
// die App mit ihren echten Providern; das Handgerät ist ein echter
// HandheldClient an einer Leitung im Speicher zur Zentrale der App. Im
// Netz lauscht hier nichts (hubListeningProvider ist ersetzt).

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/screen_on.dart';
import 'package:kassa/features/settings/handheld_section.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';
import 'package:kassa/rksv/card/card_providers.dart';
import 'package:kassa/rksv/card/pin_guard.dart';
import 'package:kassa/ui/qr_view.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_card_reader.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';
import '../support/remote_harness.dart' show handheldRun, handheldTick;
import '../support/settings_pump.dart';

Finder _key(String k) => find.byKey(Key(k));

class _Screen implements ScreenOn {
  final calls = <bool>[];

  @override
  Future<void> set(bool on) async => calls.add(on);
}

class _Finder implements RegisterFinder {
  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async => '192.0.2.30';
}

/// Die Adressen der Kassa im WLAN (änderbar im Test).
class _Net {
  List<String> addresses = const ['192.0.2.30'];
}

/// Startet die App als Kassa um 19:42, meldet den Chef an, stellt auf
/// "Restaurant" und öffnet die Einstellungen bei der Karte "Handgeräte".
Future<_Net> _openCard(WidgetTester t) async {
  final net = _Net();
  await pumpKassa(
    t,
    pin: '4711',
    overrides: [
      ...await memoryOverrides(clock: FixedClock(DateTime(2026, 11, 17, 19, 42))),
      readerTransportProvider.overrideWithValue(FakeCardReader()),
      pinGuardProvider.overrideWithValue(MemoryPinGuard()),
      shareSheetProvider.overrideWithValue(FakeShareSheet()),
      handheldKeysProvider.overrideWithValue(MemoryHandheldKeys()),
      ownAddressesProvider.overrideWithValue(() async => net.addresses),
      // Im Widget-Test öffnet die Kassa keinen Anschluss: das Handgerät
      // kommt über eine Leitung im Speicher.
      hubListeningProvider.overrideWith((ref) async => null),
      screenOnProvider.overrideWithValue(_Screen()),
    ],
  );
  await setSettings(
    t,
    (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
  );
  await openSettings(t);
  await t.ensureVisible(_key('handheld-card'));
  await t.pumpAndSettle();
  return net;
}

/// Läuft in Schritten (Uhr des Tests und echte Zeit), bis [check] gilt.
Future<void> _until(
  WidgetTester t,
  bool Function() check, {
  required String what,
  int steps = 300,
}) async {
  for (var i = 0; i < steps; i++) {
    if (check()) return;
    await handheldTick(t);
  }
  fail('Wartet vergeblich: $what');
}

Future<void> _tapPair(WidgetTester t) async {
  await t.ensureVisible(_key('handheld-pair'));
  await t.pumpAndSettle();
  await t.tap(_key('handheld-pair'));
  await handheldTick(t);
  await _until(
    t,
    () =>
        _key('handheld-pair-qr').evaluate().isNotEmpty ||
        _key('handheld-pair-no-wifi').evaluate().isNotEmpty,
    what: 'Blatt mit Code',
  );
}

PairingCode _shownCode(WidgetTester t) =>
    PairingCode.tryParse(t.widget<QrView>(_key('handheld-pair-qr')).data)!;

Color? _dot(WidgetTester t, int n) =>
    (t.widget<AnimatedContainer>(_key('handheld-dot-$n')).decoration
            as BoxDecoration)
        .color;

String _status(WidgetTester t, int n) =>
    t.widget<Text>(_key('handheld-status-$n')).textSpan!.toPlainText();

/// Ein Handgerät mit dem Code [code]: echter Client, Leitung im Speicher zur
/// Zentrale der App (solange sie eine braucht).
Future<HandheldClient> _startHandheld(
  WidgetTester t,
  PairingCode code,
) async {
  final c = containerOf(t);
  final ids = MemoryIdentityStore();
  await ids.write(
    DeviceIdentity(deviceId: code.deviceId, key: code.key, installId: 'cd' * 16),
  );
  final client = HandheldClient(
    dial: (_) async {
      if (!c.read(handheldsWantedProvider)) {
        throw const SocketException('Die Kassa lauscht nicht.');
      }
      // Ohne eigene Ereignisse je Nachricht: "removed" kommt wie über einen
      // Socket noch vor dem Schließen an.
      final (hand, reg) = MemoryFrameChannel.pair();
      unawaited(c.read(handheldHubProvider).attach(reg));
      return hand;
    },
    identities: ids,
    finder: _Finder(),
    appVersion: c.read(remoteAppVersionProvider),
    onAddress: (_) async {},
    ping: const Duration(milliseconds: 100),
    silence: const Duration(milliseconds: 1500),
    answer: const Duration(seconds: 2),
    retry: const Duration(milliseconds: 100),
    searchEvery: const Duration(milliseconds: 300),
  );
  client.start(lastAddress: '192.0.2.30');
  return client;
}

/// Koppelt ein Handgerät über das Blatt; endet mit grünem Punkt.
Future<HandheldClient> _pairOne(WidgetTester t) async {
  await _tapPair(t);
  final code = _shownCode(t);
  final client = await _startHandheld(t, code);
  await _until(
    t,
    () =>
        _key('handheld-pair-sheet').evaluate().isEmpty &&
        _key('handheld-dot-${code.number}').evaluate().isNotEmpty &&
        _dot(t, code.number) == KassaColors.light.green,
    what: 'Handgerät ${code.number} verbunden',
  );
  return client;
}

Future<void> _end(WidgetTester t, [HandheldClient? client]) async {
  if (client != null) await handheldRun(t, client.stop());
  await t.pumpWidget(const SizedBox());
  for (var i = 0; i < 5; i++) {
    await handheldTick(t);
  }
}

void main() {
  testWidgets(
    'bei "Imbiss" und für Anna (kein Chef) gibt es handheld-card nicht; bei '
    '"Restaurant" für den Chef steht sie unter "Mitarbeiter"',
    (t) async {
      await pumpSettings(
        t,
        extra: [
          hubListeningProvider.overrideWith((ref) async => null),
          screenOnProvider.overrideWithValue(_Screen()),
        ],
      );
      await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
      expect(_key('handheld-card'), findsNothing);
      expect(_key('staff-card'), findsNothing);

      await setSettings(
        t,
        (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
      );
      expect(_key('handheld-card'), findsOneWidget);
      final staff = t.getRect(_key('staff-card'));
      final card = t.getRect(_key('handheld-card'));
      expect(card.left, staff.left);
      expect(card.width, staff.width);
      expect(card.top, staff.bottom + KassaTokens.spaceXxl);
      expect(find.text('Handgeräte'), findsOneWidget);
      expect(
        find.text(
          'Kellner bestellen am Tisch mit einem Telefon. Die Kassa muss an '
          'sein.',
        ),
        findsOneWidget,
      );
      expect(find.text('Handgerät verbinden'), findsOneWidget);
      expect(
        t.getSize(_key('handheld-pair')).height,
        greaterThanOrEqualTo(KassaTokens.smallActionHeight),
      );
      // Ohne Handgerät: keine Zeile, keine Zentrale.
      expect(find.textContaining('Handgerät 1'), findsNothing);
      expect(containerOf(t).read(handheldHubProvider.exists), isFalse);
      expect(t.takeException(), isNull);
      await _end(t);
    },
  );

  testWidgets('für Anna (kein Chef) zeigt HandheldSection nichts, für den '
      'Chef die Karte', (t) async {
    await pumpApp(
      t,
      const SingleChildScrollView(child: HandheldSection()),
      overrides: await memoryOverrides(),
    );
    final container = ProviderScope.containerOf(
      t.element(find.byType(HandheldSection)),
    );
    final repo = container.read(settingsRepositoryProvider);
    final current = await t.runAsync(repo.current);
    await t.runAsync(
      () => repo.save(current!.copyWith(registerKind: RegisterKind.restaurant)),
    );
    await t.runAsync(
      () => container.read(sessionProvider.notifier).login('1234'),
    );
    await t.pumpAndSettle();
    expect(container.read(sessionProvider)?.isChef, isFalse);
    expect(_key('handheld-card'), findsNothing);
    await t.runAsync(
      () => container.read(sessionProvider.notifier).login('4711'),
    );
    for (var i = 0; i < 5; i++) {
      await handheldTick(t);
    }
    await t.pumpAndSettle();
    expect(_key('handheld-card'), findsOneWidget);
    await _end(t);
  });

  testWidgets(
    '"Handgerät verbinden" zeigt einen QR-Code, dessen Text '
    'PairingCode.tryParse liest; ein Handgerät verbindet sich damit: das '
    'Blatt schließt, die Zeile "Handgerät 1" steht mit grünem Punkt',
    (t) async {
      await _openCard(t);
      await _tapPair(t);
      expect(_key('handheld-pair-sheet'), findsOneWidget);
      expect(
        find.text(
          'Am Handgerät die Kassa öffnen, „Als Handgerät verbinden“ tippen '
          'und diesen Code scannen.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Der Code gilt fünf Minuten und für ein Gerät.'),
        findsOneWidget,
      );
      expect(find.text('Schließen'), findsOneWidget);
      final qr = t.getSize(_key('handheld-pair-qr'));
      expect(qr.width, greaterThanOrEqualTo(240));
      expect(qr.height, qr.width);
      final code = _shownCode(t);
      expect(code.number, 1);
      expect(code.addresses, ['192.0.2.30']);
      expect(code.port, handheldPort);
      // Noch keine Zeile, solange niemand verbunden ist.
      expect(_key('handheld-row-1'), findsNothing);

      final client = await _startHandheld(t, code);
      await _until(
        t,
        () => _key('handheld-pair-sheet').evaluate().isEmpty,
        what: 'Blatt zu',
      );
      expect(find.text('Handgerät 1 ist verbunden.'), findsOneWidget);
      await _until(
        t,
        () =>
            _key('handheld-dot-1').evaluate().isNotEmpty &&
            _dot(t, 1) == KassaColors.light.green,
        what: 'grüner Punkt',
      );
      expect(find.text('Handgerät 1'), findsOneWidget);
      expect(_status(t, 1), 'verbunden');
      expect(find.text('Entfernen'), findsOneWidget);
      expect(
        t.getSize(_key('handheld-remove-1')).height,
        greaterThanOrEqualTo(KassaTokens.minTap),
      );
      expect(t.takeException(), isNull);
      await _end(t, client);
    },
  );

  testWidgets(
    'ohne WLAN (keine eigene Adresse): kein Code, der Satz; nach fünf '
    'Minuten: "Der Code ist abgelaufen." und "Neuer Code"; "Schließen" vor '
    'dem Verbinden lässt keine Zeile in der Liste',
    (t) async {
      final net = await _openCard(t);
      net.addresses = const [];
      await _tapPair(t);
      expect(find.text('Die Kassa ist in keinem WLAN.'), findsOneWidget);
      expect(find.byType(QrView), findsNothing);
      // Ohne WLAN entsteht keine Zentrale und kein Code.
      expect(containerOf(t).read(handheldHubProvider.exists), isFalse);
      await t.tap(_key('handheld-pair-close'));
      await t.pumpAndSettle();
      expect(_key('handheld-pair-sheet'), findsNothing);

      net.addresses = const ['192.0.2.30'];
      await _tapPair(t);
      expect(find.byType(QrView), findsOneWidget);
      await t.pump(const Duration(minutes: 4, seconds: 59));
      expect(find.byType(QrView), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      await handheldTick(t);
      expect(find.text('Der Code ist abgelaufen.'), findsOneWidget);
      expect(find.byType(QrView), findsNothing);
      expect(find.text('Neuer Code'), findsOneWidget);

      await t.tap(_key('handheld-pair-new'));
      await handheldTick(t);
      await _until(
        t,
        () => _key('handheld-pair-qr').evaluate().isNotEmpty,
        what: 'neuer Code',
      );
      await t.tap(_key('handheld-pair-close'));
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(_key('handheld-pair-sheet'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('handheld-row-'),
        ),
        findsNothing,
      );
      // Kein Code gilt mehr.
      final live = await handheldRun(
        t,
        containerOf(t).read(handheldRepositoryProvider).watchLiveCount().first,
      );
      expect(live, 0);
      expect(t.takeException(), isNull);
      await _end(t);
    },
  );

  testWidgets(
    'Anna meldet sich am Handgerät an: ihr Name steht in der Zeile; die '
    'Verbindung reißt: grauer Punkt mit der Uhrzeit der Kassa',
    (t) async {
      await _openCard(t);
      final client = await _pairOne(t);
      expect(_status(t, 1), 'verbunden');
      final login = await handheldRun(t, client.login('1234'));
      expect(login, isA<LoginOk>());
      await _until(
        t,
        () => _status(t, 1) == 'verbunden · Anna',
        what: 'Anna in der Zeile',
      );

      await handheldRun(t, client.stop());
      await _until(
        t,
        () => _dot(t, 1) != KassaColors.light.green,
        what: 'grauer Punkt',
      );
      expect(_dot(t, 1), KassaColors.light.line);
      expect(_status(t, 1), 'zuletzt gesehen um 19:42');
      expect(find.textContaining('Anna'), findsNothing);
      expect(t.takeException(), isNull);
      await _end(t);
    },
  );

  testWidgets(
    '"Entfernen": die Zeile ist weg, das Gerät ist getrennt; "Rückgängig" '
    'bringt sie zurück, das Gerät verbindet sich wieder; ohne "Rückgängig" '
    'bleibt es ausgesperrt',
    (t) async {
      await _openCard(t);
      final client = await _pairOne(t);

      await t.tap(_key('handheld-remove-1'));
      await _until(
        t,
        () => _key('handheld-row-1').evaluate().isEmpty,
        what: 'Zeile weg',
      );
      await _until(
        t,
        () => client.state.value.phase == LinkPhase.removed,
        what: 'Gerät ausgesperrt',
      );
      expect(find.text('Handgerät 1 entfernt.'), findsOneWidget);
      expect(find.text('Rückgängig'), findsOneWidget);

      await t.tap(_key('undo'));
      await _until(
        t,
        () =>
            _key('handheld-dot-1').evaluate().isNotEmpty &&
            _dot(t, 1) == KassaColors.light.green &&
            client.state.value.phase == LinkPhase.online,
        what: 'wieder verbunden',
      );

      // Noch einmal entfernen, ohne "Rückgängig".
      await t.ensureVisible(_key('handheld-remove-1'));
      await t.tap(_key('handheld-remove-1'));
      // Der Hinweis steht ab diesem Bild.
      await t.pump();
      await _until(
        t,
        () => client.state.value.phase == LinkPhase.removed,
        what: 'wieder ausgesperrt',
      );
      await t.pump(const Duration(seconds: 8));
      for (var i = 0; i < 60; i++) {
        await handheldTick(t);
      }
      expect(find.text('Handgerät 1 entfernt.'), findsNothing);
      expect(_key('handheld-row-1'), findsNothing);
      expect(client.state.value.phase, isNot(LinkPhase.online));
      expect(t.takeException(), isNull);
      await _end(t, client);
    },
  );
}
