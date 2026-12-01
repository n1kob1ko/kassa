// Stufe 4b-2a, Task 2 (Spec 5.8 Punkte 4 bis 6): kleine Punkte aus 4b-1.
// - Die Karte "Handgeräte" zeigt, wenn die Kassa im WLAN nicht lauschen
//   kann, eine Zeile mit "Noch einmal versuchen".
// - Eine offene Frage, deren Alter unter 0 liegt (die Uhr des Handgeräts
//   wurde zurückgestellt), gilt als alt (Regel mit den sechs Stunden).
// - Wer "Neu scannen" ohne Scan mit "Zurück" verlässt, bleibt angemeldet.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/screen_on.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/kassa_pump.dart';
import '../../support/pump.dart';
import '../../support/remote_harness.dart';
import '../../support/settings_pump.dart';

Finder _key(String k) => find.byKey(Key(k));

ProviderContainer _c(WidgetTester t) => handheldContainer(t);

LinkPhase _phase(WidgetTester t) => _c(t).read(clientStateProvider).phase;

Map<String, HandheldDraft> _drafts(WidgetTester t) =>
    _c(t).read(handheldDraftsProvider).drafts.value;

const _listenError =
    'Die Kassa kann im WLAN nicht lauschen. Handgeräte verbinden sich gerade '
    'nicht.';
const _check5 = 'Bitte an der Kassa nachsehen, ob Tisch 5 bestellt ist.';
const _notPlaced5 =
    'Tisch 5 ist noch nicht bestellt. Bitte noch einmal auf Bestellen '
    'tippen.';

// --- Karte "Handgeräte" ---

class _Screen implements ScreenOn {
  @override
  Future<void> set(bool on) async {}
}

/// Der Fehler beim Lauschen im Test: fest [failed]; zählt "retry".
class _ListenError extends HubListenError {
  _ListenError(this.failed);

  final bool failed;
  int retries = 0;

  @override
  bool build() => failed;

  @override
  void retry() => retries++;
}

Future<_ListenError> _openCard(WidgetTester t, {required bool failed}) async {
  final error = _ListenError(failed);
  await pumpSettings(
    t,
    extra: [
      hubListeningProvider.overrideWith((ref) async => null),
      hubListenErrorProvider.overrideWith(() => error),
      screenOnProvider.overrideWithValue(_Screen()),
      handheldKeysProvider.overrideWithValue(MemoryHandheldKeys()),
      ownAddressesProvider.overrideWithValue(() async => const ['192.0.2.30']),
    ],
  );
  await setSettings(
    t,
    (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
  );
  await t.ensureVisible(_key('handheld-card'));
  await t.pumpAndSettle();
  return error;
}

Future<void> _endCard(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  for (var i = 0; i < 3; i++) {
    await handheldTick(t);
  }
}

// --- Offene Frage mit zurückgestellter Uhr (wie handheld_old_doubt_test) ---

Future<void> _until(
  WidgetTester t,
  bool Function() check, {
  int steps = 200,
  String what = 'kam nicht',
}) async {
  for (var i = 0; i < steps && !check(); i++) {
    await handheldTick(t);
  }
  expect(check(), isTrue, reason: what);
  await t.pump();
}

Future<void> _tapItem(WidgetTester t, String cat, String id) async {
  await t.tap(_key('hh-cat-$cat'));
  await t.pump();
  await t.ensureVisible(_key('hh-item-$id'));
  await t.pump();
  await t.tap(_key('hh-item-$id'), warnIfMissed: false);
  await t.pump();
}

Future<int> _roundsAt5(WidgetTester t, RegisterUnderTest r) async {
  final open = await handheldRun(t, r.orders.openForHandhelds());
  final o = open
      .where((o) => o.kind == OrderKind.table && o.number == 5)
      .firstOrNull;
  return o?.rounds.length ?? 0;
}

void _drop(RegisterUnderTest r) {
  r.reachable = false;
  final (hand, reg) = r.links.last;
  reg.onSend = (_) => null;
  hand.cut();
}

/// Ein Handgerät als App, das neu starten kann (dieselbe Datenbank, dieselbe
/// Uhr).
class _App {
  _App(this.t, this.overrides);

  final WidgetTester t;
  final List<Override> overrides;

  static Future<_App> open(
    WidgetTester t,
    RegisterUnderTest register,
    FixedClock clock,
  ) async {
    final paired = await pairedIdentity(t, register);
    final overrides = [
      ...await memoryOverrides(seeded: false, clock: clock),
      ...handheldAppOverrides(
        register: register,
        camera: FakeCamera(),
        identities: paired.ids,
      ),
    ];
    final prep = ProviderContainer(overrides: overrides);
    await prep
        .read(settingsRepositoryProvider)
        .becomeHandheld(
          registerName: 'YICHI',
          registerAddress: harnessAddress,
          number: paired.number,
        );
    prep.dispose();
    return _App(t, overrides);
  }

  Future<void> start() async {
    await pumpApp(
      t,
      const KassaApp(),
      overrides: overrides,
      size: const Size(360, 640),
    );
    await t.pump();
    await handheldUntil(t, _key('handheld-pin'));
    await _until(t, () => _phase(t) == LinkPhase.online);
    await t.pumpAndSettle();
  }

  Future<void> login() async {
    await enterHandheldPin(t, annaPin);
    await handheldUntil(t, _key('handheld-tables'));
  }

  Future<void> end() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  group('Karte "Handgeräte": die Kassa kann nicht lauschen', () {
    testWidgets(
      'Karte "Handgeräte": Zeile handheld-listen-error mit dem Satz und der '
      'Taste; ein Tipp ruft retry; ohne Fehler keine Zeile',
      (t) async {
        final error = await _openCard(t, failed: true);
        final row = _key('handheld-listen-error');
        expect(row, findsOneWidget);
        expect(
          find.descendant(of: _key('handheld-card'), matching: row),
          findsOneWidget,
        );
        expect(
          find.descendant(of: row, matching: find.text(_listenError)),
          findsOneWidget,
        );
        final retry = _key('handheld-listen-retry');
        expect(
          find.descendant(
            of: retry,
            matching: find.text('Noch einmal versuchen'),
          ),
          findsOneWidget,
        );
        // Tippfläche wie "Entfernen" in derselben Karte.
        expect(
          t.getSize(retry).height,
          greaterThanOrEqualTo(KassaTokens.smallActionHeight),
        );
        expect(t.widget<Pressable>(retry).onTap, isNotNull);

        await t.ensureVisible(retry);
        await t.pumpAndSettle();
        await t.tap(retry);
        await t.pump();
        expect(error.retries, 1);
        expect(t.takeException(), isNull);
        await _endCard(t);
      },
    );

    testWidgets('ohne Fehler: keine Zeile, keine Taste', (t) async {
      await _openCard(t, failed: false);
      expect(_key('handheld-card'), findsOneWidget);
      expect(_key('handheld-listen-error'), findsNothing);
      expect(_key('handheld-listen-retry'), findsNothing);
      expect(find.text(_listenError), findsNothing);
      await _endCard(t);
    });
  });

  testWidgets(
    'offene Frage, die Uhr des Handgeräts ist seither zwei Stunden '
    'zurückgestellt, die Kassa sagt "unbekannt": Satz "Bitte an der Kassa '
    'nachsehen …", "Neu" ist frei, Artikel bleiben',
    (t) async {
      final register = await startRegister(t);
      final clock = FixedClock(DateTime(2026, 11, 17, 18));
      final app = await _App.open(t, register, clock);
      await app.start();
      await app.login();
      final runs = register.runner.runs.length;

      // Teigtaschen an Tisch 5, "Bestellen"; der Auftrag kommt nie an.
      await t.tap(_key('hh-table-5'));
      await t.pumpAndSettle();
      await _tapItem(t, 'snacks', 'teigtaschen');
      register.links.last.$1.dropNext(1);
      await t.tap(_key('hh-place'));
      await t.pump();
      await _until(
        t,
        () => _drafts(t)['table:5']?.inDoubt == true,
        what: 'Tisch 5 in Zweifel',
      );
      _drop(register);
      await _until(
        t,
        () =>
            _drafts(t)['table:5']?.inDoubt == true &&
            _phase(t) != LinkPhase.online,
        what: 'in Zweifel ohne Verbindung',
      );
      expect(register.runner.runs.length, runs);

      await app.end();
      clock.value = clock.value.subtract(const Duration(hours: 2));
      register.reachable = true;
      await app.start();
      await app.login();
      await handheldUntil(t, find.text(_check5), steps: 300);
      expect(find.text(_check5), findsOneWidget);
      expect(find.text(_notPlaced5), findsNothing);
      final d = _drafts(t)['table:5']!;
      expect(d.inDoubt, isFalse);
      expect(d.cart.lines.single.item.id, 'teigtaschen');
      expect(d.cart.lines.single.quantity, 1);
      for (var i = 0; i < 40; i++) {
        await handheldTick(t);
      }
      expect(register.runner.runs.length, runs);
      expect(await _roundsAt5(t, register), 0);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Neu scannen" geöffnet und mit "Zurück" (Taste) ohne Scan verlassen: '
    'kein neuer Client, keine neuen Entwürfe, Phase und Anmeldung des '
    'Clients wie vorher; zurückgeholt: dieselbe Verbindung kommt wieder, '
    'die PIN wie in 1.17.0',
    (t) async {
      final register = await startRegister(t);
      final camera = FakeCamera();
      await startLoggedInHandheld(t, register, camera: camera);
      final id = await handheldRun(
        t,
        _c(t).read(identityStoreProvider).read(),
      );
      await handheldRun(t, register.hub.remove(id!.deviceId));
      await handheldUntil(t, _key('hh-removed'));
      await t.pumpAndSettle();
      final client = _c(t).read(handheldClientProvider);
      final drafts = _c(t).read(handheldDraftsProvider);
      final before = _c(t).read(clientStateProvider);
      expect(before.staff?.name, 'Anna');

      await t.tap(_key('hh-rescan'));
      await t.pumpAndSettle();
      await handheldUntil(t, _key('fake-camera'));
      await t.tap(_key('handheld-scan-back'));
      await t.pumpAndSettle();

      expect(_key('hh-removed'), findsOneWidget);
      expect(identical(_c(t).read(handheldClientProvider), client), isTrue);
      expect(identical(_c(t).read(handheldDraftsProvider), drafts), isTrue);
      final after = _c(t).read(clientStateProvider);
      expect(after.phase, before.phase);
      expect(after.staff?.name, 'Anna');

      // Zurückgeholt: derselbe Client verbindet sich wieder; die Kassa hat
      // die Anmeldung beim Entfernen gelöscht, also die PIN.
      await handheldRun(t, register.hub.restore(id.deviceId));
      await _until(
        t,
        () => _phase(t) == LinkPhase.online,
        steps: 600,
        what: 'wieder online',
      );
      await handheldUntil(t, _key('handheld-pin'));
      expect(identical(_c(t).read(handheldClientProvider), client), isTrue);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'auf "Kassa nicht gefunden": "Neu scannen" mit System-Zurück ohne Scan '
    'verlassen: kein neuer Client, keine neue Suche von vorn; die Kassa ist '
    'da: derselbe Client zeigt die PIN',
    (t) async {
      final register = await startRegister(t);
      final paired = await pairedIdentity(t, register);
      register.reachable = false;
      await startHandheldApp(
        t,
        register,
        camera: FakeCamera(),
        ids: paired.ids,
        prepare: (c) => c
            .read(settingsRepositoryProvider)
            .becomeHandheld(
              registerName: 'YICHI',
              registerAddress: harnessAddress,
              number: paired.number,
            ),
      );
      await handheldUntil(t, _key('hh-not-found'), steps: 400);
      await t.pumpAndSettle();
      final client = _c(t).read(handheldClientProvider);
      final drafts = _c(t).read(handheldDraftsProvider);

      await t.tap(_key('hh-rescan'));
      await t.pumpAndSettle();
      await handheldUntil(t, _key('fake-camera'));
      final dials = register.dials;
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(_key('fake-camera'), findsNothing);
      expect(_key('hh-not-found'), findsOneWidget);
      expect(identical(_c(t).read(handheldClientProvider), client), isTrue);
      expect(identical(_c(t).read(handheldDraftsProvider), drafts), isTrue);
      // Ein neuer Client hätte sofort neu gewählt.
      expect(register.dials, dials);
      expect(_c(t).read(clientStateProvider).phase, LinkPhase.notFound);

      register.reachable = true;
      await t.tap(_key('hh-search-again'));
      await handheldUntil(t, _key('handheld-pin'), steps: 40);
      expect(identical(_c(t).read(handheldClientProvider), client), isTrue);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );
}
