// Stufe 4b-1, Schlussprüfung (I1, Festlegung P26): ein alter Zweifel. Die
// Kassa löscht beim Tagesabschluss alte Aufträge (Spec 5.6). Sagt sie auf
// die Nachfrage "unbekannt" und ist das "Bestellen" älter als sechs Stunden,
// behauptet das Handgerät nicht mehr, der Tisch sei nicht bestellt: "Neu"
// wird frei, und der Satz bittet, an der Kassa nachzusehen. Jünger als sechs
// Stunden und jede ausdrückliche Antwort der Kassa bleiben wie bisher.
// Gegen eine echte Kassa mit Zentrale (Leitungen im Speicher); die App des
// Handgeräts startet im Zweifel neu, mit späterer Uhr.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';
import '../../support/remote_harness.dart';

const _placed5 = 'Tisch 5: bestellt.';
const _notPlaced5 =
    'Tisch 5 ist noch nicht bestellt. Bitte noch einmal auf Bestellen '
    'tippen.';
const _check5 = 'Bitte an der Kassa nachsehen, ob Tisch 5 bestellt ist.';

Finder _key(String k) => find.byKey(Key(k));

ProviderContainer _c(WidgetTester t) => handheldContainer(t);

Map<String, HandheldDraft> _drafts(WidgetTester t) =>
    _c(t).read(handheldDraftsProvider).drafts.value;

LinkPhase _phase(WidgetTester t) => _c(t).read(clientStateProvider).phase;

Future<void> _ticks(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await handheldTick(t);
  }
}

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

/// Die Runden an Tisch 5 an der Kassa.
Future<int> _roundsAt5(WidgetTester t, RegisterUnderTest r) async {
  final open = await handheldRun(t, r.orders.openForHandhelds());
  final o = open
      .where((o) => o.kind == OrderKind.table && o.number == 5)
      .firstOrNull;
  return o?.rounds.length ?? 0;
}

/// Die Leitung reißt ab, und die Kassa ist nicht erreichbar.
void _drop(RegisterUnderTest r) {
  r.reachable = false;
  final (hand, reg) = r.links.last;
  reg.onSend = (_) => null;
  hand.cut();
}

/// Ein Handgerät als App, das neu starten kann (dieselbe Datenbank, dieselbe
/// Uhr [clock]).
class _App {
  _App(this.t, this.register, this.overrides);

  final WidgetTester t;
  final RegisterUnderTest register;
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
    return _App(t, register, overrides);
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

  /// Die App endet (der Zweifel bleibt in ihrer Datenbank).
  Future<void> end() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 10));
  }
}

/// Teigtaschen an Tisch 5, "Bestellen"; [lost]: der Auftrag kommt nie an
/// der Kassa an, sonst ist er ausgeführt und nur die Antwort fehlt. Danach
/// ist Tisch 5 in Zweifel, ohne Verbindung.
Future<void> _orderIntoDoubt(
  WidgetTester t,
  RegisterUnderTest register, {
  required bool lost,
}) async {
  await t.tap(_key('hh-table-5'));
  await t.pumpAndSettle();
  await _tapItem(t, 'snacks', 'teigtaschen');
  if (lost) {
    register.links.last.$1.dropNext(1);
  } else {
    register.runner.afterRun = (_, _) async => _drop(register);
  }
  await t.tap(_key('hh-place'));
  await t.pump();
  await _until(
    t,
    () => _drafts(t)['table:5']?.inDoubt == true,
    what: 'Tisch 5 in Zweifel',
  );
  if (lost) _drop(register);
  await _until(
    t,
    () => _drafts(t)['table:5']?.inDoubt == true &&
        _phase(t) != LinkPhase.online,
    what: 'in Zweifel ohne Verbindung',
  );
}

/// Nach dem Neustart: "Neu" an Tisch 5 ist frei und unverändert (eine
/// Portion Teigtaschen).
void _expectFreeAndUnchanged(WidgetTester t) {
  final d = _drafts(t)['table:5']!;
  expect(d.inDoubt, isFalse);
  expect(d.cart.lines.single.item.id, 'teigtaschen');
  expect(d.cart.lines.single.quantity, 1);
}

void main() {
  testWidgets(
    'Zweifel, sieben Stunden alt, die Kassa kennt den Auftrag nicht: "Neu" '
    'ist frei und unverändert, "Bitte an der Kassa nachsehen, ob Tisch 5 '
    'bestellt ist." genau einmal, nicht "… noch nicht bestellt."',
    (t) async {
      final register = await startRegister(t);
      final clock = FixedClock(DateTime(2026, 11, 17, 18));
      final app = await _App.open(t, register, clock);
      await app.start();
      await app.login();
      final runs = register.runner.runs.length;
      await _orderIntoDoubt(t, register, lost: true);
      expect(register.runner.runs.length, runs);

      await app.end();
      clock.value = clock.value.add(const Duration(hours: 7));
      register.reachable = true;
      await app.start();
      await app.login();
      await handheldUntil(t, find.text(_check5), steps: 300);
      expect(find.text(_check5), findsOneWidget);
      expect(find.text(_notPlaced5), findsNothing);
      expect(find.text(_placed5), findsNothing);
      _expectFreeAndUnchanged(t);
      // Nichts geht von selbst.
      await _ticks(t, 40);
      expect(register.runner.runs.length, runs);
      expect(await _roundsAt5(t, register), 0);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Zweifel, fünf Stunden alt, die Kassa kennt den Auftrag nicht: "Tisch 5 '
    'ist noch nicht bestellt. …" wie bisher',
    (t) async {
      final register = await startRegister(t);
      final clock = FixedClock(DateTime(2026, 11, 17, 18));
      final app = await _App.open(t, register, clock);
      await app.start();
      await app.login();
      final runs = register.runner.runs.length;
      await _orderIntoDoubt(t, register, lost: true);

      await app.end();
      clock.value = clock.value.add(const Duration(hours: 5));
      register.reachable = true;
      await app.start();
      await app.login();
      await handheldUntil(t, find.text(_notPlaced5), steps: 300);
      expect(find.text(_notPlaced5), findsOneWidget);
      expect(find.text(_check5), findsNothing);
      _expectFreeAndUnchanged(t);
      await _ticks(t, 40);
      expect(register.runner.runs.length, runs);
      expect(await _roundsAt5(t, register), 0);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Zweifel, sieben Stunden alt, die Kassa kennt den Auftrag und er war ok: '
    '"Tisch 5: bestellt." wie bisher',
    (t) async {
      final register = await startRegister(t);
      final clock = FixedClock(DateTime(2026, 11, 17, 18));
      final app = await _App.open(t, register, clock);
      await app.start();
      await app.login();
      final runs = register.runner.runs.length;
      await _orderIntoDoubt(t, register, lost: false);
      expect(register.runner.runs.length, runs + 1);

      await app.end();
      clock.value = clock.value.add(const Duration(hours: 7));
      register.reachable = true;
      await app.start();
      await app.login();
      await handheldUntil(t, find.text(_placed5), steps: 300);
      expect(find.text(_placed5), findsOneWidget);
      expect(find.text(_check5), findsNothing);
      expect(find.text(_notPlaced5), findsNothing);
      expect(_drafts(t).containsKey('table:5'), isFalse);
      expect(register.runner.runs.length, runs + 1);
      expect(await _roundsAt5(t, register), 1);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'über die echte Kassa: die Runde ist an der Kassa, die Antwort fehlt; '
    'der Tag der Runde und die zwei Tage danach werden abgeschlossen, der '
    'Auftrag ist gelöscht; das Handgerät mit dem alten Zweifel zeigt "Bitte '
    'an der Kassa nachsehen, …", und an der Kassa steht die Runde genau '
    'einmal',
    (t) async {
      final register = await startRegister(t);
      final clock = FixedClock(DateTime(2026, 11, 17, 18));
      final app = await _App.open(t, register, clock);
      await app.start();
      await app.login();
      final runs = register.runner.runs.length;
      await _orderIntoDoubt(t, register, lost: false);
      expect(register.runner.runs.length, runs + 1);
      final command = register.runner.runs.last;
      await app.end();

      // Die Kassa schließt drei Tage ab (der Tag der Runde, dann zwei
      // weitere); beim dritten Abschluss ist der Auftrag weg (Spec 5.6).
      final days = register.container.read(dayRepositoryProvider);
      Future<Set<String>> commands() async => {
        for (final r in await handheldRun(
          t,
          register.db.select(register.db.handheldCommandRows).get(),
        ))
          r.id,
      };
      expect(await commands(), contains(command));
      for (final day in [17, 18, 19]) {
        register.clock.value = DateTime(2026, 11, day, 10);
        await handheldRun(t, days.openOrCreateDay());
        register.clock.value = DateTime(2026, 11, day, 23);
        await handheldRun(
          t,
          days.close(
            countedCents: 0,
            leftInDrawerCents: 0,
            staff: register.chef,
          ),
        );
      }
      expect(await commands(), isNot(contains(command)));

      // Das Handgerät kommt drei Tage später wieder.
      register.clock.value = DateTime(2026, 11, 20, 17);
      clock.value = DateTime(2026, 11, 20, 17);
      register.reachable = true;
      await app.start();
      await app.login();
      await handheldUntil(t, find.text(_check5), steps: 300);
      expect(find.text(_check5), findsOneWidget);
      expect(find.text(_notPlaced5), findsNothing);
      expect(find.text(_placed5), findsNothing);
      _expectFreeAndUnchanged(t);
      await _ticks(t, 40);
      expect(register.runner.runs.length, runs + 1);
      expect(await _roundsAt5(t, register), 1);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );
}
