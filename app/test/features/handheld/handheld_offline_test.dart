// Das Handgerät ohne Verbindung (Stufe 4b-1, Task 15, Spec 5.2, 5.3, 5.5):
// der rote Balken, das gesperrte "Bestellen", "im Zweifel", "Kassa nicht
// gefunden", an der Kassa entfernt, eine andere Version und ein Neustart der
// Kassa. Gegen eine echte Kassa mit Zentrale (Leitungen im Speicher). Die
// Kernregel: Der Kellner wird nie darüber getäuscht, ob eine Runde in der
// Küche ist; ein Auftrag wird höchstens einmal ausgeführt, und das
// Handgerät schickt nie etwas von selbst noch einmal.

import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/connection_bar.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/features/handheld/handheld_home.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/pump.dart';
import '../../support/remote_harness.dart';

const _offline = 'Keine Verbindung zur Kassa';
const _waiting = 'Noch nicht in der Küche. Warte auf die Kassa …';
const _doubt =
    'Ob die Bestellung angekommen ist, zeigt sich, sobald die Kassa '
    'antwortet.';
const _placed5 = 'Tisch 5: bestellt.';
const _notPlaced5 =
    'Tisch 5 ist noch nicht bestellt. Bitte noch einmal auf Bestellen '
    'tippen.';
const _notFound = 'Kassa nicht gefunden. Ist die Kassa an und im selben WLAN?';
const _removed = 'Dieses Handgerät ist an der Kassa nicht mehr angemeldet.';
const _signInAgain = 'Bitte neu anmelden.';

Finder _key(String k) => find.byKey(Key(k));

Finder _in(String key, String text) =>
    find.descendant(of: _key(key), matching: find.text(text));

ProviderContainer _c(WidgetTester t) => handheldContainer(t);

Map<String, HandheldDraft> _drafts(WidgetTester t) =>
    _c(t).read(handheldDraftsProvider).drafts.value;

LinkPhase _phase(WidgetTester t) => _c(t).read(clientStateProvider).phase;

bool _enabled(WidgetTester t, String key) =>
    t.widget<PrimaryButton>(_key(key)).onPressed != null;

int _newAt(WidgetTester t, String place) =>
    _drafts(t)[place]?.cart.lines.fold<int>(0, (s, l) => s + l.quantity) ?? 0;

Future<void> _ticks(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await handheldTick(t);
  }
}

/// Lässt die Uhren laufen, bis [check] gilt (höchstens [steps] mal 50 ms).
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

Future<void> _open(WidgetTester t, int n) async {
  await t.tap(_key('hh-table-$n'));
  await t.pumpAndSettle();
  expect(_key('handheld-order'), findsOneWidget);
}

Future<void> _back(WidgetTester t) async {
  await t.tap(_key('handheld-order-back'));
  await t.pumpAndSettle();
  expect(_key('handheld-tables'), findsOneWidget);
}

Future<void> _tapItem(WidgetTester t, String cat, String id) async {
  await t.tap(_key('hh-cat-$cat'));
  await t.pump();
  await t.ensureVisible(_key('hh-item-$id'));
  await t.pump();
  await t.tap(_key('hh-item-$id'), warnIfMissed: false);
  await t.pump();
}

/// An der Kassa bestellt: Tisch 5 gehört Anna (eine Cola).
Future<void> _table5AtRegister(WidgetTester t, RegisterUnderTest r) async {
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-5',
      lines: const Cart.empty().add(demo.cola),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
}

/// Die Runden an Tisch 5 an der Kassa.
Future<int> _roundsAt5(WidgetTester t, RegisterUnderTest r) async {
  final open = await handheldRun(t, r.orders.openForHandhelds());
  final o = open
      .where((o) => o.kind == OrderKind.table && o.number == 5)
      .firstOrNull;
  return o?.rounds.length ?? 0;
}

/// Die Kassa wird still: von ihr kommt nichts mehr an, und keine neue
/// Verbindung nimmt an (das Handgerät merkt es erst an der Stille).
void _silence(RegisterUnderTest r) {
  r.reachable = false;
  final (_, reg) = r.links.last;
  reg.onSend = (_) => null;
}

/// Die Leitung reißt ab, und die Kassa ist nicht erreichbar.
void _drop(RegisterUnderTest r) {
  r.reachable = false;
  final (hand, reg) = r.links.last;
  reg.onSend = (_) => null;
  hand.cut();
}

/// Der rote Balken mit dem Satz.
Finder get _bar => _in('hh-offline-bar', _offline);

/// Ob der Stand abgeblendet ist (alle Stellen, die ihn zeigen).
bool _dimmed(WidgetTester t) {
  final dims = t.widgetList<StaleDim>(find.byType(StaleDim)).toList();
  return dims.isNotEmpty && dims.every((d) => d.dimmed);
}

/// Macht das Gerät zum Handgerät von YICHI (mit [number]).
Future<void> Function(ProviderContainer c) _becomeHandheld(int number) =>
    (c) => c
        .read(settingsRepositoryProvider)
        .becomeHandheld(
          registerName: 'YICHI',
          registerAddress: harnessAddress,
          number: number,
        );

void main() {
  testWidgets(
    'Verbindung reißt in der Bestellung: nach 5 s und einer weiteren Sekunde '
    'steht der Balken, der Stand ist abgeblendet mit "Stand von 19:42" (Uhr '
    'der Kassa); ein Artikel lässt sich in "Neu" legen; hh-place ist '
    'gesperrt mit dem Satz',
    (t) async {
      final register = await startRegister(t);
      // Die Uhr der Kassa (die des Handgeräts zeigt 11:00).
      register.clock.value = DateTime(2026, 11, 17, 19, 42);
      await _table5AtRegister(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t, 5);
      expect(_key('hh-offline-bar'), findsNothing);
      expect(_key('hh-stale-at'), findsNothing);
      expect(_dimmed(t), isFalse);
      final runs = register.runner.runs.length;

      _silence(register);
      // Fünf Sekunden Stille, bis der Client die Verbindung aufgibt.
      var ticks = 0;
      while (_phase(t) == LinkPhase.online && ticks < 200) {
        await handheldTick(t);
        ticks++;
        expect(_key('hh-offline-bar'), findsNothing);
      }
      expect(_phase(t), isNot(LinkPhase.online));
      // Die Stille zählt ab der letzten Nachricht der Kassa (höchstens 5 s).
      expect(ticks * 50, inInclusiveRange(3000, 5050));
      // Noch fast eine Sekunde ohne Balken.
      for (var i = 0; i < 16; i++) {
        await handheldTick(t);
        expect(_key('hh-offline-bar'), findsNothing);
      }
      await handheldUntil(t, _key('hh-offline-bar'), steps: 8);
      await t.pumpAndSettle();
      expect(_bar, findsOneWidget);
      expect(t.widget<Text>(_key('hh-stale-at')).data, 'Stand von 19:42');
      expect(_dimmed(t), isTrue);
      // Angemeldet: nie "Kassa nicht gefunden".
      expect(_key('hh-not-found'), findsNothing);

      // Ein Artikel geht in "Neu".
      await _tapItem(t, 'snacks', 'teigtaschen');
      await _ticks(t, 2);
      expect(_newAt(t, 'table:5'), 1);
      expect(_in('hh-place', _waiting), findsOneWidget);
      expect(_enabled(t, 'hh-place'), isFalse);
      await t.tap(_key('hh-place'), warnIfMissed: false);
      await _ticks(t, 4);
      expect(register.runner.runs.length, runs);
      expect(_drafts(t)['table:5']!.inDoubt, isFalse);

      // Mehr, Stornieren und Gang abrufen starten nichts.
      expect(t.widget<Pressable>(_key('hh-more')).onTap, isNull);
      await t.tap(_key('hh-tab-ordered'));
      await t.pumpAndSettle();
      final line = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('ordered-line-'),
      );
      expect(line, findsWidgets);
      await t.tap(line.first, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(_key('hh-cancel-sheet'), findsNothing);
      expect(register.runner.runs.length, runs);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'die Verbindung kommt wieder: der Balken ist weg, hh-place ist frei, und '
    'die Kassa hat keine neue Runde, bis getippt wird',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      _silence(register);
      await handheldUntil(t, _key('hh-offline-bar'), steps: 300);
      expect(_in('hh-place', _waiting), findsOneWidget);

      register.reachable = true;
      await _until(
        t,
        () => _key('hh-offline-bar').evaluate().isEmpty,
        what: 'der Balken geht weg',
      );
      expect(_phase(t), LinkPhase.online);
      expect(_dimmed(t), isFalse);
      expect(_in('hh-place', 'Bestellen'), findsOneWidget);
      expect(_enabled(t, 'hh-place'), isTrue);
      // Nichts geht von selbst.
      await _ticks(t, 120);
      expect(register.runner.runs.length, runs);
      expect(await _roundsAt5(t, register), 0);
      expect(_newAt(t, 'table:5'), 1);

      await t.tap(_key('hh-place'));
      await handheldUntil(t, find.text(_placed5));
      expect(register.runner.runs.length, runs + 1);
      expect(await _roundsAt5(t, register), 1);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 3));
      await endHandheldApp(t, register);
    },
  );

  testWidgets('ein kurzer Abriss unter einer Sekunde zeigt keinen Balken', (
    t,
  ) async {
    final register = await startRegister(t);
    await startLoggedInHandheld(t, register);
    await _open(t, 5);
    final dials = register.dials;
    register.links.last.$1.cut();
    for (var i = 0; i < 60; i++) {
      await handheldTick(t);
      expect(_key('hh-offline-bar'), findsNothing);
      expect(_dimmed(t), isFalse);
    }
    expect(register.dials, greaterThan(dials));
    expect(_phase(t), LinkPhase.online);
    expect(_key('handheld-order'), findsOneWidget);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });

  testWidgets(
    '"Bestellen", die Antwort geht verloren: der Satz zum Zweifel, "Neu" '
    'nimmt keinen Tipp, Tisch 6 geht weiter; die Verbindung kommt wieder: '
    '"Tisch 5: bestellt.", an der Kassa eine Runde',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      // Die Kassa führt den Auftrag aus; dann reißt die Leitung, bevor die
      // Antwort hinausgeht.
      register.runner.afterRun = (_, _) async => _drop(register);
      await t.tap(_key('hh-place'));
      await _until(
        t,
        () => _drafts(t)['table:5']?.inDoubt == true &&
            find.text('Wird gesendet …').evaluate().isEmpty,
        what: 'in Zweifel',
      );
      await handheldUntil(t, _key('hh-offline-bar'));
      await t.pumpAndSettle();
      expect(register.runner.runs.length, runs + 1);
      expect(_in('hh-order-message', _doubt), findsOneWidget);
      // Nie "noch nicht in der Küche": vielleicht ist sie es schon.
      expect(find.text(_waiting), findsNothing);
      expect(_enabled(t, 'hh-place'), isFalse);
      await t.tap(_key('hh-place'), warnIfMissed: false);
      await _tapItem(t, 'snacks', 'pommes');
      await _ticks(t, 4);
      expect(_newAt(t, 'table:5'), 1);
      expect(_drafts(t)['table:5']!.inDoubt, isTrue);

      // Tisch 6 geht weiter.
      await _back(t);
      await _open(t, 6);
      await _tapItem(t, 'snacks', 'pommes');
      await _ticks(t, 2);
      expect(_newAt(t, 'table:6'), 1);

      // Die Verbindung kommt wieder: die Kassa sagt, die Runde ist da.
      register.reachable = true;
      await handheldUntil(t, find.text(_placed5), steps: 300);
      expect(find.text(_placed5), findsOneWidget);
      expect(_drafts(t).containsKey('table:5'), isFalse);
      expect(_newAt(t, 'table:6'), 1);
      expect(register.runner.runs.length, runs + 1);
      expect(await _roundsAt5(t, register), 1);
      // Und nichts geht danach noch von selbst.
      await _ticks(t, 60);
      expect(register.runner.runs.length, runs + 1);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Bestellen", der Auftrag geht verloren: nach dem Klären "Tisch 5 ist '
    'noch nicht bestellt. …", "Neu" ist unverändert, der Tipp bestellt einmal',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      // Der Auftrag kommt nie an der Kassa an.
      register.links.last.$1.dropNext(1);
      await t.tap(_key('hh-place'));
      await t.pump();
      await handheldUntil(t, find.text(_notPlaced5), steps: 300);
      expect(register.runner.runs.length, runs);
      expect(await _roundsAt5(t, register), 0);
      final d = _drafts(t)['table:5']!;
      expect(d.inDoubt, isFalse);
      expect(d.cart.lines.single.item.id, 'teigtaschen');
      expect(d.cart.lines.single.quantity, 2);
      expect(_key('handheld-order'), findsOneWidget);
      expect(_enabled(t, 'hh-place'), isTrue);
      // Nichts geht von selbst.
      await _ticks(t, 60);
      expect(register.runner.runs.length, runs);

      await t.tap(_key('hh-place'));
      await handheldUntil(t, _key('hh-placed'));
      expect(find.text(_placed5), findsOneWidget);
      await _ticks(t, 10);
      expect(register.runner.runs.length, runs + 1);
      expect(await _roundsAt5(t, register), 1);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'die App wird im Zweifel neu gestartet: nach PIN und Verbinden klärt es '
    'sich wie oben',
    (t) async {
      final register = await startRegister(t);
      final paired = await pairedIdentity(t, register);
      final overrides = [
        ...await memoryOverrides(seeded: false),
        ...handheldAppOverrides(
          register: register,
          camera: FakeCamera(),
          identities: paired.ids,
        ),
      ];
      final prep = ProviderContainer(overrides: overrides);
      await _becomeHandheld(paired.number)(prep);
      prep.dispose();
      Future<void> app() async {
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

      await app();
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      register.runner.afterRun = (_, _) async => _drop(register);
      await t.tap(_key('hh-place'));
      await _until(
        t,
        () => _drafts(t)['table:5']?.inDoubt == true &&
            _phase(t) != LinkPhase.online,
        what: 'in Zweifel ohne Verbindung',
      );
      expect(register.runner.runs.length, runs + 1);

      // Die App endet und startet neu; die Kassa ist wieder da.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 10));
      register.reachable = true;
      await app();
      // Vor der Anmeldung steht der Satz noch nicht.
      expect(find.text(_placed5), findsNothing);
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      await handheldUntil(t, find.text(_placed5));
      expect(find.text(_placed5), findsOneWidget);
      expect(_drafts(t).containsKey('table:5'), isFalse);
      expect(register.runner.runs.length, runs + 1);
      expect(await _roundsAt5(t, register), 1);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Start ohne Kassa: nach höchstens zehn Sekunden hh-not-found; "Noch '
    'einmal suchen" sucht; die Kassa ist jetzt da: PIN',
    (t) async {
      final register = await startRegister(t);
      final paired = await pairedIdentity(t, register);
      register.reachable = false;
      await startHandheldApp(
        t,
        register,
        camera: FakeCamera(),
        ids: paired.ids,
        prepare: _becomeHandheld(paired.number),
      );
      await handheldUntil(t, find.byType(HandheldHome));
      // 9,5 Sekunden: noch "Verbinde …" mit Name und Nummer.
      for (var i = 0; i < 190; i++) {
        await handheldTick(t);
        expect(_key('hh-not-found'), findsNothing);
      }
      expect(_key('handheld-connecting'), findsOneWidget);
      await handheldUntil(t, _key('hh-not-found'), steps: 12);
      await t.pumpAndSettle();
      expect(_in('hh-not-found', _notFound), findsOneWidget);
      expect(_in('hh-search-again', 'Noch einmal suchen'), findsOneWidget);
      expect(_in('hh-rescan', 'Neu scannen'), findsOneWidget);
      expect(_key('handheld-pin'), findsNothing);

      // "Noch einmal suchen" sucht sofort (noch ohne Kassa).
      final dials = register.dials;
      await t.tap(_key('hh-search-again'));
      await t.pump();
      await handheldUntil(t, _key('hh-not-found'), steps: 20);
      expect(register.dials, greaterThan(dials));

      // Die Kassa ist da.
      register.reachable = true;
      await t.tap(_key('hh-search-again'));
      await handheldUntil(t, _key('handheld-pin'), steps: 20);
      await _until(t, () => _phase(t) == LinkPhase.online);
      expect(_key('hh-not-found'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'angemeldet und die Kassa ist lange weg: nie hh-not-found, der Balken '
    'bleibt; die Kassa kommt an neuer Adresse wieder: online ohne PIN',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      register.reachable = false;
      register.links.last.$1.cut();
      for (var i = 0; i < 600; i++) {
        await handheldTick(t);
        expect(_key('hh-not-found'), findsNothing);
        expect(_key('handheld-pin'), findsNothing);
        if (i > 40) expect(_bar, findsOneWidget);
      }
      expect(_key('handheld-tables'), findsOneWidget);

      // Der Router gab der Kassa eine neue Adresse.
      register.address = '192.0.2.31';
      register.reachable = true;
      await _until(
        t,
        () => _phase(t) == LinkPhase.online,
        steps: 300,
        what: 'wieder online',
      );
      await t.pumpAndSettle();
      expect(_key('hh-offline-bar'), findsNothing);
      expect(_key('handheld-tables'), findsOneWidget);
      expect(_key('handheld-pin'), findsNothing);
      expect(_c(t).read(clientStateProvider).staff?.name, 'Anna');
      final link = await handheldRun(
        t,
        _c(t).read(settingsRepositoryProvider).handheldLink(),
      );
      expect(link?.address, '192.0.2.31');
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'an der Kassa entfernt: "… nicht mehr angemeldet."; "Neu scannen" mit '
    'einem neuen Code: verbunden, "Neu" an Tisch 5 ist noch da',
    (t) async {
      final register = await startRegister(t);
      final camera = FakeCamera();
      await startLoggedInHandheld(t, register, camera: camera);
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      await _back(t);
      final old = await handheldRun(
        t,
        _c(t).read(identityStoreProvider).read(),
      );
      await handheldRun(t, register.hub.remove(old!.deviceId));
      await handheldUntil(t, find.text(_removed));
      await t.pumpAndSettle();
      expect(_key('hh-removed'), findsOneWidget);
      expect(_in('hh-retry', 'Noch einmal versuchen'), findsOneWidget);
      expect(_in('hh-rescan', 'Neu scannen'), findsOneWidget);
      expect(_key('handheld-tables'), findsNothing);

      // "Noch einmal versuchen": das Gerät bleibt ausgesperrt.
      await t.tap(_key('hh-retry'));
      await _ticks(t, 20);
      await t.pumpAndSettle();
      expect(find.text(_removed), findsOneWidget);

      final code = await newPairing(t, register.hub);
      await t.tap(_key('hh-rescan'));
      await t.pumpAndSettle();
      await handheldUntil(t, _key('fake-camera'));
      camera.read(code.encode());
      await handheldUntil(t, _key('handheld-paired'));
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      await handheldUntil(t, _key('handheld-pin'), steps: 100);
      await _until(t, () => _phase(t) == LinkPhase.online);
      final now = await handheldRun(
        t,
        _c(t).read(identityStoreProvider).read(),
      );
      expect(now!.deviceId, code.deviceId);
      expect(now.deviceId, isNot(old.deviceId));
      expect(_newAt(t, 'table:5'), 1);
      await t.pumpAndSettle();
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      expect(_in('hh-new-5', '1'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('andere Version: nur der Satz mit der Version der Kassa', (
    t,
  ) async {
    final register = await startRegister(t);
    final paired = await pairedIdentity(t, register);
    await startHandheldApp(
      t,
      register,
      camera: FakeCamera(),
      ids: paired.ids,
      version: () => '1.16.0',
      prepare: _becomeHandheld(paired.number),
    );
    const sentence = 'Dieses Handgerät braucht Version $harnessApp.';
    await handheldUntil(t, find.text(sentence));
    await t.pumpAndSettle();
    expect(_in('hh-version', sentence), findsOneWidget);
    expect(_in('hh-retry', 'Noch einmal versuchen'), findsOneWidget);
    expect(_key('hh-rescan'), findsNothing);
    expect(_key('handheld-pin'), findsNothing);
    expect(_key('handheld-connecting'), findsNothing);
    expect(_key('link-status'), findsNothing);
    expect(_key('hh-not-found'), findsNothing);

    final dials = register.dials;
    await t.tap(_key('hh-retry'));
    await _ticks(t, 20);
    await t.pumpAndSettle();
    expect(register.dials, greaterThan(dials));
    expect(find.text(sentence), findsOneWidget);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });

  testWidgets(
    'bei Schrift 1,3 läuft nichts über: der Balken, "Noch nicht in der '
    'Küche …" und der Satz zum Zweifel',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register, textScale: 1.3);
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      register.runner.afterRun = (_, _) async => _drop(register);
      await t.tap(_key('hh-place'));
      await handheldUntil(t, _key('hh-offline-bar'));
      await t.pumpAndSettle();
      expect(_in('hh-order-message', _doubt), findsOneWidget);
      expect(t.takeException(), isNull);
      await _back(t);
      await _open(t, 6);
      await _tapItem(t, 'snacks', 'teigtaschen');
      await t.pumpAndSettle();
      expect(_in('hh-place', _waiting), findsOneWidget);
      // Der Satz steht ganz da (zwei Zeilen, nicht abgeschnitten).
      final label = t.renderObject<RenderParagraph>(
        find.descendant(of: _key('hh-place'), matching: find.text(_waiting)),
      );
      expect(label.didExceedMaxLines, isFalse);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('die Kassa startet neu: PIN mit "Bitte neu anmelden."; "Neu" '
      'bleibt', (t) async {
    final dir = (await t.runAsync(
      () => Directory.systemTemp.createTemp('kassa-handgeraet-neustart-'),
    ))!;
    final register = (await t.runAsync(
      () => RegisterUnderTest.start(file: File('${dir.path}/kassa.sqlite')),
    ))!;
    await startLoggedInHandheld(t, register);
    await _open(t, 5);
    await _tapItem(t, 'snacks', 'teigtaschen');
    await _back(t);
    expect(find.text(_signInAgain), findsNothing);

    await handheldRun(t, register.stop());
    await handheldRun(t, register.restart());
    await handheldUntil(t, _key('handheld-pin'), steps: 300);
    await _until(t, () => _phase(t) == LinkPhase.online);
    await t.pumpAndSettle();
    expect(find.text(_signInAgain), findsOneWidget);
    expect(_newAt(t, 'table:5'), 1);

    await enterHandheldPin(t, annaPin);
    await handheldUntil(t, _key('handheld-tables'));
    expect(find.text(_signInAgain), findsNothing);
    expect(_in('hh-new-5', '1'), findsOneWidget);

    // Wer sich selbst abmeldet, sieht den Satz nicht.
    await t.tap(_key('hh-logout'));
    await handheldUntil(t, _key('handheld-pin'));
    await t.pumpAndSettle();
    expect(find.text(_signInAgain), findsNothing);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
    await t.runAsync(() => dir.delete(recursive: true));
  });

  testWidgets(
    '"Neu" lässt sich beim Start einmal nicht laden: der Fehler wird '
    'gemeldet, beim Verbinden wird neu geladen, und der Platz im Zweifel '
    'klärt sich über ask',
    (t) async {
      final register = await startRegister(t);
      final paired = await pairedIdentity(t, register);
      final overrides = [
        ...await memoryOverrides(seeded: false),
        ...handheldAppOverrides(
          register: register,
          camera: FakeCamera(),
          identities: paired.ids,
        ),
      ];
      final prep = ProviderContainer(overrides: overrides);
      await _becomeHandheld(paired.number)(prep);
      prep.dispose();
      Future<void> app(List<Override> extra) async {
        await pumpApp(
          t,
          const KassaApp(),
          overrides: [...overrides, ...extra],
          size: const Size(360, 640),
        );
        await t.pump();
        await handheldUntil(t, _key('handheld-pin'));
        await _until(t, () => _phase(t) == LinkPhase.online);
        await t.pumpAndSettle();
      }

      await app(const []);
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      register.runner.afterRun = (_, _) async => _drop(register);
      await t.tap(_key('hh-place'));
      await _until(
        t,
        () => _drafts(t)['table:5']?.inDoubt == true &&
            _phase(t) != LinkPhase.online,
        what: 'in Zweifel ohne Verbindung',
      );
      expect(register.runner.runs.length, runs + 1);

      // Die App startet neu; das erste Lesen von "Neu" scheitert.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 10));
      register.reachable = true;
      _FailingOnceDrafts.failures = 1;
      await app([
        handheldDraftRepositoryProvider.overrideWith(
          (ref) => _FailingOnceDrafts(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
          ),
        ),
      ]);
      expect(_FailingOnceDrafts.failures, 0);
      // Gemeldet, nicht still verschluckt.
      expect(t.takeException(), isA<StateError>());
      // Beim Verbinden neu geladen und über ask geklärt.
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      await handheldUntil(t, find.text(_placed5));
      expect(_drafts(t).containsKey('table:5'), isFalse);
      final stored = await handheldRun(
        t,
        HandheldDraftRepository(
          _c(t).read(databaseProvider),
          _c(t).read(clockProvider),
        ).find('table:5'),
      );
      expect(stored, isNull);
      expect(register.runner.runs.length, runs + 1);
      expect(await _roundsAt5(t, register), 1);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'mit Verbindung: "Zwischenrechnung für Tisch 5 wurde nicht gedruckt." '
    'bleibt stehen, wenn danach Tisch 5 bestellt wird (wie vor Task 15)',
    (t) async {
      const interim = 'Zwischenrechnung für Tisch 5 wurde nicht gedruckt.';
      final register = await startRegister(t);
      await _table5AtRegister(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      _c(t)
          .read(handheldNoticesProvider)
          .add((kind: 'interimFailed', orderId: 'tisch-5'));
      await t.pump();
      expect(find.text(interim), findsOneWidget);
      await t.tap(_key('hh-place'));
      await handheldUntil(t, _key('handheld-tables'));
      // Ein Hinweis, der geht, blendet aus: eine Sekunde abwarten.
      await _ticks(t, 20);
      expect(await _roundsAt5(t, register), 2);
      expect(_in('hh-toast', interim), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"… ist noch nicht bestellt." verschwindet beim neuen Tipp auf Bestellen',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t, 5);
      await _tapItem(t, 'snacks', 'teigtaschen');
      register.links.last.$1.dropNext(1);
      await t.tap(_key('hh-place'));
      await t.pump();
      await handheldUntil(t, find.text(_notPlaced5), steps: 300);
      await t.tap(_key('hh-place'));
      await handheldUntil(t, _key('hh-placed'));
      await _ticks(t, 20);
      expect(find.text(_placed5), findsOneWidget);
      expect(find.text(_notPlaced5), findsNothing);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );
}

/// "Neu" am Handgerät, dessen Lesen beim Start [failures] mal scheitert.
class _FailingOnceDrafts extends HandheldDraftRepository {
  _FailingOnceDrafts(super.db, super.clock);

  static int failures = 0;

  @override
  Future<List<StoredDraft>> all() async {
    if (failures > 0) {
      failures--;
      throw StateError('Platte nicht lesbar');
    }
    return super.all();
  }
}
