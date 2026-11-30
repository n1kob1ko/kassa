// Stufe 4b-1, Task 8: Zufall über das Ganze (Spec 7). Drei Handgeräte und
// die Kassa schicken Aufträge nach festem Samen; dazwischen reißen
// Leitungen ab, gehen Antworten und Aufträge verloren, und Kellner tippen
// zweimal. Am Ende gilt: keine Runde doppelt, keine bestätigte fehlt, kein
// Platz in Zweifel, jede Kopie gleich dem Stand der Kassa, replayOrder wirft
// nie.
//
// Wiederholbar: Wer in welchem Schub handelt, zieht ein eigener Zufall;
// jede handelnde Seite (jedes Handgerät, die Kassa) hat ihren eigenen
// `Random(_seed + nummer)` und zieht alle Entscheidungen eines Schritts vor
// dem ersten `await`. Schritt N einer Seite bekommt so bei jedem Lauf
// dieselben Entscheidungen; was sie bewirken, hängt vom Stand ab, den die
// Zeit mitbestimmt. Bei einem Fehler nennt die Meldung den Samen, den
// Schritt und die Entscheidungen der letzten Schritte.

import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/orders.dart' show billOf;
import '../support/remote_harness.dart';

const _seed = 80417;
const _commands = 1000;

/// Die Entscheidungen eines Schritts an einem Handgerät.
class _HandPlan {
  _HandPlan(Random r)
    : pick = r.nextInt(1 << 30),
      kind = r.nextInt(10),
      fault = r.nextInt(12),
      wait = r.nextInt(4),
      table = 1 + r.nextInt(10),
      counter = r.nextInt(8) == 0,
      twice = r.nextInt(6) == 0,
      lines = [for (var n = r.nextInt(3) + 1; n > 0; n--) r.nextInt(5)];

  final int pick, kind, fault, wait, table;
  final bool counter, twice;
  final List<int> lines;

  @override
  String toString() =>
      'pick $pick, Art $kind, Störung $fault/$wait, '
      '${counter ? 'Theke' : 'Tisch $table'}${twice ? ', zweimal' : ''}, '
      'Zeilen $lines';
}

/// Die Entscheidungen eines Schritts an der Kassa.
class _RegisterPlan {
  _RegisterPlan(Random r)
    : pick = r.nextInt(1 << 30),
      kind = r.nextInt(4),
      table = 1 + r.nextInt(10);

  final int pick, kind, table;

  @override
  String toString() => 'pick $pick, Art $kind, Tisch $table';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Zufall (Samen fest): 1000 Aufträge von drei Handgeräten und der '
      'Kassa, mit abgerissenen Verbindungen, verlorenen Antworten, verlorenen '
      'Aufträgen und wiederholten Tipps. Keine Runde doppelt, keine '
      'bestätigte fehlt, kein Platz bleibt inDoubt, jede Kopie ist gleich dem '
      'Stand der Kassa, replayOrder wirft nie', () async {
    final watch = Stopwatch()..start();
    // Wer handelt: Random(_seed); Handgerät n: Random(_seed + 1 + n);
    // Kassa: Random(_seed + 4).
    final schedule = Random(_seed);
    final handRandom = [for (var n = 0; n < 3; n++) Random(_seed + 1 + n)];
    final registerRandom = Random(_seed + 4);
    var step = -1;
    final decisions = <String>[];
    String where() =>
        'Samen $_seed, Schritt $step; letzte Entscheidungen:\n'
        '${decisions.skip(max(0, decisions.length - 12)).join('\n')}';

    final r = await RegisterUnderTest.start();
    addTearDown(r.stop);
    final hands = [
      await HandheldUnderTest.pair(r, pin: annaPin),
      await HandheldUnderTest.pair(r, pin: benPin),
      await HandheldUnderTest.pair(r, pin: chefPin),
    ];
    for (final h in hands) {
      addTearDown(h.close);
    }
    final kassaRounds = <String>{};
    final faults = <String, int>{};
    final outcomes = <String, int>{};
    void count(Map<String, int> m, String k) => m[k] = (m[k] ?? 0) + 1;

    Cart lines(Cart c, Catalog k, List<int> plan) {
      var cart = c;
      for (final which in plan) {
        switch (which) {
          case 0:
            cart = cart.add(
              k.item('huhn-bowl'),
              options: [
                for (final t in k.templates)
                  for (final g in t.groups)
                    for (final o in g.options)
                      if (o.id == demo.normal.id || o.id == demo.reis.id) o,
              ],
            );
          case 1:
            cart = cart.add(k.item('teigtaschen'));
          case 2:
            cart = cart.add(k.item('leitungswasser'));
          default:
            cart = cart.add(k.item('cola'));
        }
      }
      return cart;
    }

    /// Eine Störung vor oder während des Auftrags; gibt zurück, was nach dem
    /// Senden noch geschieht.
    void Function()? fault(HandheldUnderTest h, _HandPlan p) {
      switch (p.fault) {
        case 0:
          count(faults, 'Leitung vorher ab');
          h.cutWire();
        case 1:
          count(faults, 'Antwort verloren');
          h.dropAnswers(1);
        case 2:
          count(faults, 'Auftrag verloren');
          h.dropCommands(1);
        case 3:
          count(faults, 'Leitung währenddessen ab');
          final wait = p.wait;
          return () => unawaited(
            Future<void>.delayed(
              Duration(milliseconds: wait),
            ).then((_) => h.cutWire()),
          );
      }
      return null;
    }

    Future<void> handheldStep(int i, int n) async {
      final h = hands[n];
      // Alle Entscheidungen vor dem ersten await.
      final p = _HandPlan(handRandom[n]);
      decisions.add('Schritt $i, Handgerät ${n + 1}: $p');
      // Wie der Kellner: nach einer Störung wartet er, bis das Gerät wieder
      // verbunden ist.
      await h.untilOnline();
      final m = h.mirror;
      final open = m?.orders ?? const <Order>[];
      final pick = p.pick;
      final kind = p.kind;
      final after = fault(h, p);
      if (kind < 6 || open.isEmpty) {
        // Bestellen an einem Tisch oder an der Theke; manchmal zweimal
        // getippt.
        final table = p.table;
        final counter = p.counter;
        final place = counter ? 'counter:new' : 'table:$table';
        final target = counter
            ? const RemotePlace.counterNew()
            : RemotePlace.table(table);
        final d = h.drafts.drafts.value[place];
        if (m != null && (d == null || d.cart.isEmpty)) {
          await h.add(place, (c) => lines(c, m.catalog, p.lines));
        }
        after?.call();
        final twice = p.twice;
        if (twice) count(faults, 'zweimal getippt');
        final results = await Future.wait([
          h.drafts.place(place, target),
          if (twice) h.drafts.place(place, target),
        ]);
        for (final out in results) {
          count(outcomes, switch (out) {
            Placed() => 'bestellt',
            Refused(:final refusal) => 'abgelehnt ${refusal.name}',
            NoAnswer() => 'keine Antwort',
            Blocked() => 'gesperrt',
          });
        }
        return;
      }
      final o = open[pick % open.length];
      final RemoteCommand command;
      switch (kind) {
        case 6:
          final lines = o.openLines;
          if (lines.isEmpty) {
            command = CallCourse(orderId: o.id);
          } else {
            final l = lines[pick % lines.length];
            command = CancelLine(
              orderId: o.id,
              lineId: l.id,
              quantity: 1,
              reason: CancelReason.wrongEntry,
            );
          }
        case 7:
          command = CallCourse(orderId: o.id);
        case 8:
          command = MoveTable(orderId: o.id, table: 1 + pick % 12);
        default:
          command = HandOverOrder(
            orderId: o.id,
            toStaffId: [r.anna, r.ben, r.chef][pick % 3].id,
          );
      }
      after?.call();
      final a = await h.send(command);
      count(
        outcomes,
        a == null ? 'keine Antwort' : (a.ok ? 'ok' : 'abgelehnt ${a.refusal!.name}'),
      );
    }

    Future<void> registerStep(int i) async {
      // Alle Entscheidungen vor dem ersten await.
      final p = _RegisterPlan(registerRandom);
      decisions.add('Schritt $i, Kassa: $p');
      final open = await r.orders.watchOpen().first;
      final pick = p.pick;
      final kind = p.kind;
      if (kind < 2 || open.isEmpty) {
        final table = p.table;
        final existing = open
            .where((o) => o.kind == OrderKind.table && o.number == table)
            .firstOrNull;
        final id = 'kassa-runde-$i';
        try {
          await r.placeAtRegister(
            orderId: existing?.id ?? 'kassa-bestellung-$i',
            kind: OrderKind.table,
            number: table,
            roundId: id,
            lines: const Cart.empty().add(demo.cola).add(demo.teigtaschen),
          );
          kassaRounds.add(id);
          count(outcomes, 'Kassa bestellt');
        } on Object catch (e) {
          count(outcomes, 'Kassa ${e.runtimeType}');
        }
        return;
      }
      final o = (await r.orders.find(open[pick % open.length].id))!;
      if (kind == 2 && o.openLines.isNotEmpty) {
        try {
          await r.sales.completeCash(
            saleId: 'kassa-bon-$i',
            cart: billOf(o),
            givenCents: 100000,
            staff: r.chef,
          );
          count(outcomes, 'Kassa kassiert');
        } on Object catch (e) {
          count(outcomes, 'Kassa ${e.runtimeType}');
        }
        return;
      }
      try {
        final called = await r.orders.callCourse(
          o.id,
          staff: r.chef,
          kitchenOn: true,
        );
        final slip = called.slip;
        if (slip != null) {
          unawaited(r.kitchen.printEvent(slip.orderId, slip.eventSeq));
        }
        count(outcomes, 'Kassa Gang');
      } on Object catch (e) {
        count(outcomes, 'Kassa ${e.runtimeType}');
      }
    }

    try {
      for (step = 0; step < _commands;) {
        // Ein bis drei Geräte zugleich.
        final batch = <Future<void>>[];
        final who = <int>{};
        for (var n = 1 + schedule.nextInt(3); n > 0 && step < _commands; n--) {
          final actor = schedule.nextInt(4);
          if (!who.add(actor)) continue;
          final i = step++;
          batch.add(actor == 3 ? registerStep(i) : handheldStep(i, actor));
        }
        await Future.wait(batch);
      }
      step = _commands;

      // Alles kommt zur Ruhe.
      for (final h in hands) {
        await h.untilOnline(limit: const Duration(seconds: 20));
        await h.untilNoDoubt(limit: const Duration(seconds: 20));
      }
      await r.untilPrinted(limit: const Duration(seconds: 20));
      await untilSameState(r, hands, limit: const Duration(seconds: 20));
    } on Object catch (e) {
      fail('${where()}: $e');
    }

    // Jede Prüfung nennt bei einem Fehler Samen, Schritt und die letzten
    // Entscheidungen.
    try {
      // Es kam wirklich vieles vor. Die vier Störungen folgen allein aus
      // den gezogenen Entscheidungen: genau diese Zahlen.
      expect(
        {
          for (final f in [
            'Leitung vorher ab',
            'Antwort verloren',
            'Auftrag verloren',
            'Leitung währenddessen ab',
          ])
            f: faults[f],
        },
        {
          'Leitung vorher ab': 72,
          'Antwort verloren': 65,
          'Auftrag verloren': 58,
          'Leitung währenddessen ab': 50,
        },
      );
      // Was vom Stand abhängt, hat mindestens Faktor 3 Luft zu fünf Läufen
      // (zweimal getippt 63, bestellt 285 bis 288, keine Antwort 309 bis
      // 312).
      expect(faults['zweimal getippt'] ?? 0, greaterThanOrEqualTo(20));
      expect(outcomes['bestellt'] ?? 0, greaterThanOrEqualTo(90));
      expect(outcomes['keine Antwort'] ?? 0, greaterThanOrEqualTo(100));

      final rows = await r.db.select(r.db.orderLineRows).get();
      final rounds = <String, Set<(String, int)>>{};
      for (final row in rows) {
        (rounds[row.roundId] ??= {}).add((row.orderId, row.round));
      }
      // Jede Runde an genau einer Stelle.
      for (final e in rounds.entries) {
        expect(e.value, hasLength(1), reason: '${where()}: Runde ${e.key}');
      }
      final roundIds = rounds.keys.toSet();
      for (final h in hands) {
        // Je "Neu" (seine Zeilen am Handgerät): höchstens eine Runde an der
        // Kassa; eine, wenn "Neu" weg ist, keine, wenn es noch liegt.
        final byDraft = <String, List<String>>{};
        for (final (id, c) in h.client.sent) {
          if (c is! PlaceRound) continue;
          (byDraft[c.lines.map((l) => l.lineId).join(',')] ??= []).add(id);
        }
        final left = {
          for (final d in h.drafts.drafts.value.values)
            d.cart.lines.map((l) => l.lineId).join(','),
        };
        for (final e in byDraft.entries) {
          final there = e.value.where(roundIds.contains).toList();
          expect(
            there.length,
            left.contains(e.key) ? 0 : 1,
            reason: 'Handgerät ${h.number}, "Neu" ${e.key}: $there',
          );
        }
        // Jede bestätigte Runde ist da, jede abgelehnte nicht.
        for (final (id, c) in h.client.sent) {
          if (c is! PlaceRound) continue;
          final a = h.client.answers[id];
          if (a == null) continue;
          expect(roundIds.contains(id), a.ok, reason: 'Auftrag $id: $a');
        }
        expect(
          h.drafts.drafts.value.values.where((d) => d.inDoubt),
          isEmpty,
          reason: 'Handgerät ${h.number}',
        );
      }
      final sent = {
        for (final h in hands)
          for (final (id, _) in h.client.sent) id,
      };
      for (final id in roundIds) {
        expect(
          sent.contains(id) || kassaRounds.contains(id),
          isTrue,
          reason: 'Runde $id kommt von niemandem',
        );
      }
      expect(kassaRounds.difference(roundIds), isEmpty);
      for (final o in await r.db.select(r.db.orderRows).get()) {
        final events = await r.orders.events(o.id);
        expect(() => replayOrder(events), returnsNormally, reason: o.id);
        expect(
          [for (final e in events) e.seq],
          [for (var i = 1; i <= events.length; i++) i],
          reason: o.id,
        );
      }
    } on TestFailure catch (e) {
      fail('${where()}\n${e.message}');
    }
    // ignore: avoid_print
    print(
      'Zufall: $_commands Aufträge in ${watch.elapsed.inSeconds} s; '
      'Störungen $faults; Ausgänge $outcomes',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
