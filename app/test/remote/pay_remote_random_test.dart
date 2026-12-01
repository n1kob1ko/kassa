// Stufe 4b-2a, Task 9: Zufall mit Kassieren (Spec 8, nach dem Muster von
// remote_random_test.dart). Drei Handgeräte und die Kassa bestellen,
// kassieren alles oder getrennt und stornieren an denselben Tischen;
// dazwischen reißen Leitungen ab, gehen Antworten und Aufträge verloren,
// tippen Kellner zweimal, kommt ein Auftrag noch einmal an, startet die App
// am Handgerät neu, und an der Kassa wird die Lade gezählt. Am Ende kassiert
// die Kassa, was noch offen ist. Dann gilt: kein Stück zweimal bezahlt,
// keines fehlt; jede Zahlung im Zweifel hat sich zu genau einem Ergebnis
// geklärt; die Summe der Bons ist bestellt minus storniert; die Nummern der
// Bons sind lückenlos; die Kopien sind gleich dem Stand der Kassa.
//
// Wiederholbar wie dort: Wer in welchem Schub handelt, zieht
// `Random(_seed)`; jede handelnde Seite hat ihren eigenen Zufall und zieht
// alle Entscheidungen eines Schritts vor dem ersten `await`. Bei einem
// Fehler nennt die Meldung den Samen, den Schritt und die Entscheidungen der
// letzten Schritte.

import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/handheld_payment_repository.dart'
    show HandheldPaymentState;
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart'
    show orderKitchenProvider;
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart' show drawerCountingProvider;

import '../support/demo_fixtures.dart' as demo;
import '../support/orders.dart' show billOf;
import 'handheld_rig.dart';

const _seed = 41207;
const _commands = 1000;

/// Die Frist für eine Antwort im Zufall (kürzer als im Abend).
const _answer = Duration(milliseconds: 700);

typedef _Units = List<({OrderLine line, int quantity})>;

/// Stück von [order] nach [split]: je offener Zeile `split[i] % (offen + 1)`
/// Stück (mindestens eines insgesamt, sonst das erste Stück).
_Units _take(Order order, List<int> split) {
  final open = order.openLines;
  final units = <({OrderLine line, int quantity})>[];
  for (final (i, l) in open.indexed) {
    final q = split[i % split.length] % (l.openQuantity + 1);
    if (q > 0) units.add((line: l, quantity: q));
  }
  if (units.isEmpty && open.isNotEmpty) {
    units.add((line: open.first, quantity: 1));
  }
  return units;
}

/// Die Entscheidungen eines Schritts an einem Handgerät.
class _HandPlan {
  _HandPlan(Random r)
    : pick = r.nextInt(1 << 30),
      kind = r.nextInt(12),
      fault = r.nextInt(14),
      wait = r.nextInt(4),
      table = 1 + r.nextInt(10),
      counter = r.nextInt(8) == 0,
      twice = r.nextInt(6) == 0,
      extra = r.nextInt(6) * 100,
      lines = [for (var n = r.nextInt(3) + 1; n > 0; n--) r.nextInt(5)],
      split = [for (var n = 0; n < 6; n++) r.nextInt(4)];

  final int pick, kind, fault, wait, table, extra;
  final bool counter, twice;
  final List<int> lines, split;

  @override
  String toString() =>
      'pick $pick, Art $kind, Störung $fault/$wait, '
      '${counter ? 'Theke' : 'Tisch $table'}${twice ? ', zweimal' : ''}, '
      'Zeilen $lines, getrennt $split, extra $extra';
}

/// Die Entscheidungen eines Schritts an der Kassa.
class _RegisterPlan {
  _RegisterPlan(Random r)
    : pick = r.nextInt(1 << 30),
      kind = r.nextInt(8),
      table = 1 + r.nextInt(10),
      wait = r.nextInt(30),
      split = [for (var n = 0; n < 6; n++) r.nextInt(4)];

  final int pick, kind, table, wait;
  final List<int> split;

  @override
  String toString() =>
      'pick $pick, Art $kind, Tisch $table, warten $wait, getrennt $split';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Zufall mit Kassieren: kein Stück zweimal bezahlt, keines fehlt; jede '
      'Zahlung im Zweifel klärt sich zu genau einem Ergebnis; Summe der Bons '
      '= bestellt minus storniert; die Kopien sind gleich dem Stand der '
      'Kassa', () async {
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

    final r = await PayRegister.start();
    addTearDown(r.stop);
    final hands = [
      await PayHandheld.pair(r, pin: payAnnaPin, answer: _answer),
      await PayHandheld.pair(r, pin: payBenPin, answer: _answer),
      await PayHandheld.pair(r, pin: payChefPin, answer: _answer),
    ];
    for (final h in hands) {
      addTearDown(h.close);
    }
    // Die Bons, die die Kassa selbst schrieb (Kennung des Verkaufs).
    final kassaSales = <String>{};
    // Wiederholte Aufträge: Kennung des Bons -> Antworten darauf.
    final replays = <String, List<RemoteAnswer?>>{};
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
    /// Bei einer Zahlung ([pay]) zielen "Antwort verloren" und "Auftrag
    /// verloren" genau auf das `payCash`; was wirklich traf, hält
    /// [PayHandheld.payHits] fest.
    void Function()? fault(PayHandheld h, _HandPlan p, {required bool pay}) {
      switch (p.fault) {
        case 0:
          count(faults, 'Leitung vorher ab');
          h.cutWire();
        case 1:
          count(faults, 'Antwort verloren');
          if (pay) {
            h.dropNextPayAnswer();
          } else {
            h.dropAnswers(1);
          }
        case 2:
          count(faults, 'Auftrag verloren');
          if (pay) {
            h.dropNextPayCommand();
          } else {
            h.dropCommands(1);
          }
        case 3:
          count(faults, 'Leitung währenddessen ab');
          final wait = p.wait;
          return () => unawaited(
            Future<void>.delayed(
              Duration(milliseconds: wait),
            ).then((_) => h.cutWire()),
          );
        case 8:
          // Die App am Handgerät wird beendet und startet neu, während die
          // Zahlung unterwegs sein kann.
          count(faults, 'App währenddessen neu gestartet');
          final wait = p.wait * 3;
          return () => unawaited(
            Future<void>.delayed(
              Duration(milliseconds: wait),
            ).then((_) => h.restartPayments()),
          );
      }
      return null;
    }

    String name(PayOutcome out) => switch (out) {
      PayDone() => 'bezahlt',
      PayRefused(:final refusal) => 'Zahlung abgelehnt ${refusal.name}',
      PayNoAnswer() => 'Zahlung ohne Antwort',
      PayBlocked() => 'Zahlung gesperrt',
    };

    Future<void> handheldStep(int i, int n) async {
      final h = hands[n];
      // Alle Entscheidungen vor dem ersten await.
      final p = _HandPlan(handRandom[n]);
      decisions.add('Schritt $i, Handgerät ${n + 1}: $p');
      // Wie der Kellner: nach einer Störung wartet er, bis das Gerät wieder
      // verbunden ist.
      await h.untilOnline(limit: const Duration(seconds: 20));
      final m = h.mirror;
      final open = m?.orders ?? const <Order>[];
      final kind = p.kind;
      if (kind == 11) {
        // Die App startet neu: Die Zahlungen kommen aus der Datenbank.
        count(faults, 'App neu gestartet');
        await h.restartPayments();
        return;
      }
      final after = fault(
        h,
        p,
        pay: !(kind < 5 || open.isEmpty) && kind != 10,
      );
      if (kind < 5 || open.isEmpty) {
        final place = p.counter ? 'counter:new' : 'table:${p.table}';
        final target = p.counter
            ? const RemotePlace.counterNew()
            : RemotePlace.table(p.table);
        final d = h.drafts.drafts.value[place];
        if (m != null && (d == null || d.cart.isEmpty)) {
          await h.drafts.update(place, (c) => lines(c, m.catalog, p.lines));
        }
        after?.call();
        if (p.twice) count(faults, 'zweimal getippt');
        final results = await Future.wait([
          h.drafts.place(place, target),
          if (p.twice) h.drafts.place(place, target),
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
      final o = open[p.pick % open.length];
      if (kind == 10) {
        final ls = o.openLines;
        if (ls.isEmpty) return;
        final l = ls[p.pick % ls.length];
        after?.call();
        final a = await h.send(
          CancelLine(
            orderId: o.id,
            lineId: l.id,
            quantity: 1,
            reason: CancelReason.wrongEntry,
          ),
        );
        count(
          outcomes,
          a == null
              ? 'Storno ohne Antwort'
              : (a.ok ? 'storniert' : 'Storno abgelehnt ${a.refusal!.name}'),
        );
        return;
      }
      // Kassieren: alles (5 bis 7) oder getrennt (8, 9). Wie am Bildschirm:
      // Bei 0,00 € (nur Leitungswasser) wird nicht abgeschlossen.
      final units = kind < 8 ? null : _take(o, p.split);
      final shown = shownDueCents(
        o,
        units ??
            [for (final l in o.openLines) (line: l, quantity: l.openQuantity)],
      );
      if (shown <= 0) {
        count(outcomes, 'Summe 0');
        return;
      }
      after?.call();
      if (p.twice) count(faults, 'zweimal getippt');
      final sentBefore = h.client.sends.length;
      final results = await Future.wait([
        h.pay(o, units: units, extraCents: p.extra),
        if (p.twice) h.pay(o, units: units, extraCents: p.extra),
      ]);
      for (final out in results) {
        count(outcomes, name(out));
      }
      // Derselbe Auftrag kommt noch einmal an der Kassa an: dieselbe Nummer,
      // derselbe Inhalt. Nur einer, den die Kassa beantwortet hat (gebucht
      // oder abgelehnt): Einen Auftrag, der nie ankam, schickt kein
      // Handgerät noch einmal, und eine alte Leitung führt nichts mehr aus.
      final answered = results.any(
        (o) =>
            o is PayDone ||
            (o is PayRefused &&
                o.refusal != Refusal.failed &&
                o.refusal != Refusal.notAllowed),
      );
      if (answered && p.fault >= 4 && p.fault < 8) {
        final mine = [
          for (final s in h.client.sends.skip(sentBefore))
            if (s.$2 is PayCash) s,
        ];
        if (mine.length == 1) {
          count(faults, 'Auftrag wiederholt');
          final (id, command) = mine.single;
          final a = await h.client.send(id, command);
          (replays[(command as PayCash).receiptId] ??= []).add(a);
        }
      }
    }

    Future<void> registerStep(int i) async {
      // Alle Entscheidungen vor dem ersten await.
      final p = _RegisterPlan(registerRandom);
      decisions.add('Schritt $i, Kassa: $p');
      final open = await r.orders.watchOpen().first;
      final kind = p.kind;
      if (kind < 2 || open.isEmpty) {
        final existing = open
            .where((o) => o.kind == OrderKind.table && o.number == p.table)
            .firstOrNull;
        try {
          await r.placeAtRegister(
            orderId: existing?.id ?? 'kassa-bestellung-$i',
            kind: OrderKind.table,
            number: p.table,
            roundId: 'kassa-runde-$i',
            lines: const Cart.empty().add(demo.cola).add(demo.teigtaschen),
          );
          count(outcomes, 'Kassa bestellt');
        } on Object catch (e) {
          count(outcomes, 'Kassa ${e.runtimeType}');
        }
        return;
      }
      if (kind == 7) {
        // Die Lade wird gezählt: kurz kassiert kein Handgerät.
        final counting = r.container.read(drawerCountingProvider.notifier);
        counting.opened();
        await Future<void>.delayed(Duration(milliseconds: p.wait));
        counting.closed();
        count(outcomes, 'Kassa zählt');
        return;
      }
      final o = (await r.orders.find(open[p.pick % open.length].id))!;
      if (o.openLines.isEmpty) return;
      final saleId = 'kassa-bon-$i';
      try {
        switch (kind) {
          case 2 || 3:
            final sale = await r.sales.completeCash(
              saleId: saleId,
              cart: billOf(o),
              givenCents: 100000,
              staff: r.chef,
            );
            kassaSales.add(sale.receipt.id);
            count(outcomes, 'Kassa kassiert');
          case 4:
            final units = _take(o, p.split);
            final cart = Cart.forOrder(
              CartOrderRef(orderId: o.id, name: o.nameDe),
              units,
            );
            if (cart.pricing.dueCents <= 0) return;
            final sale = await r.sales.completeCash(
              saleId: saleId,
              cart: cart,
              givenCents: 100000,
              staff: r.chef,
            );
            kassaSales.add(sale.receipt.id);
            count(outcomes, 'Kassa kassiert getrennt');
          case 5:
            final out = await r.sales.payByCard(
              paymentId: saleId,
              cart: billOf(o),
              staff: r.chef,
            );
            if (out is CardSaleDone) {
              kassaSales.add(out.sale.receipt.id);
              count(outcomes, 'Kassa Karte');
            } else {
              count(outcomes, 'Kassa Karte ${out.runtimeType}');
            }
          default:
            final l = o.openLines[p.pick % o.openLines.length];
            final c = await r.orders.cancel(
              o.id,
              lineId: l.id,
              quantity: 1,
              reason: CancelReason.wrongEntry,
              staff: r.chef,
              kitchenOn: true,
            );
            final slip = c.slip;
            if (slip != null) {
              unawaited(
                r.container
                    .read(orderKitchenProvider)
                    .printEvent(slip.orderId, slip.eventSeq),
              );
            }
            count(outcomes, 'Kassa storniert');
        }
      } on Object catch (e) {
        count(outcomes, 'Kassa ${e.runtimeType}');
      }
    }

    try {
      for (step = 0; step < _commands;) {
        // Ein bis drei Seiten zugleich.
        final batch = <Future<void>>[];
        final who = <int>{};
        for (var n = 1 + schedule.nextInt(3); n > 0 && step < _commands; n--) {
          final actor = schedule.nextInt(4);
          if (!who.add(actor)) continue;
          final i = step++;
          batch.add(
            actor == 3
                ? registerStep(i)
                // Was auf eine Zahlung zielte und nicht traf, gilt nicht für
                // den nächsten Schritt.
                : handheldStep(
                    i,
                    actor,
                  ).whenComplete(hands[actor].disarmPayFaults),
          );
        }
        await Future.wait(batch);
      }
      step = _commands;

      // Alles kommt zur Ruhe.
      for (final h in hands) {
        await h.untilOnline(limit: const Duration(seconds: 20));
        await h.untilNoDoubt(limit: const Duration(seconds: 20));
      }
      await r.untilKitchenPrinted(limit: const Duration(seconds: 20));
      await untilPaySameState(r, hands, limit: const Duration(seconds: 20));
    } on Object catch (e) {
      fail('${where()}: $e');
    }

    try {
      final rows = await r.receiptRows();
      final byId = {for (final b in rows) b.id: b};

      // Jede Zahlung, die ein Handgerät sendete: genau einmal von selbst
      // gesendet; geklärt zu genau einem Ergebnis, und das stimmt mit den
      // Bons der Kassa.
      final handheldPaid = <String>{};
      var clearedPaid = 0, clearedNotPaid = 0;
      for (final h in hands) {
        final records = {for (final x in await h.store.all()) x.receiptId: x};
        final sentIds = {for (final pay in h.client.pays) pay.receiptId};
        for (final id in sentIds) {
          expect(
            h.client.paySends(id),
            1 + (replays[id]?.length ?? 0),
            reason: 'Handgerät ${h.number}: Zahlung $id von selbst gesendet',
          );
          final rec = records[id];
          final bon = byId[id];
          if (rec == null) {
            // Abgelehnt: kein Eintrag, kein Bon.
            expect(bon, isNull, reason: 'abgelehnt, aber Bon $id');
            continue;
          }
          expect(
            rec.state,
            anyOf(HandheldPaymentState.paid, HandheldPaymentState.notPaid),
            reason: 'Zahlung $id',
          );
          if (rec.state == HandheldPaymentState.notPaid) {
            expect(bon, isNull, reason: 'nicht bezahlt, aber Bon $id');
            continue;
          }
          expect(bon, isNotNull, reason: 'bezahlt, aber kein Bon $id');
          handheldPaid.add(id);
          final a = rec.answer!;
          expect(a['number'], bon!.number, reason: id);
          expect(a['totalCents'], bon.totalCents, reason: id);
          expect(rec.dueCents, bon.totalCents, reason: id);
          expect(bon.staffId, rec.staffId, reason: id);
          final pay = await (r.db.select(
            r.db.paymentRows,
          )..where((t) => t.receiptId.equals(id))).getSingle();
          expect(pay.kind, 'cash', reason: id);
          expect(a['changeCents'], pay.changeCents, reason: id);
          expect(a['givenCents'], pay.givenCents, reason: id);
        }
        // Jede Klärung im Zweifel: genau ein Ergebnis je Zahlung.
        for (final e in h.outcomes.entries) {
          final finals = {
            for (final x in e.value)
              if (x.state != HandheldPaymentState.sent) x.state,
          };
          expect(finals.length, lessThanOrEqualTo(1), reason: e.key);
          if (e.value.first.state == HandheldPaymentState.sent) {
            // Im Zweifel: genau ein Ergebnis, und es ist das festgehaltene.
            expect(finals, {records[e.key]?.state}, reason: e.key);
            if (finals.contains(HandheldPaymentState.paid)) clearedPaid++;
            if (finals.contains(HandheldPaymentState.notPaid)) {
              clearedNotPaid++;
            }
          }
        }
        expect(
          h.payments.open.value.where(
            (x) => x.state == HandheldPaymentState.sent,
          ),
          isEmpty,
        );
      }
      // Was eine Störung an einer Zahlung wirklich traf, und wie sie sich
      // klärte: verlorener Auftrag oder keine Leitung beim Senden -> die
      // Kassa sah ihn nie, nicht bezahlt, kein Bon; verlorene Antwort -> die
      // Kassa führte ihn aus; war ihre Antwort ok: bezahlt mit Bon, sonst
      // nicht bezahlt ohne Bon.
      final hits = <String, int>{};
      final ran = r.runner.runs.toSet();
      for (final h in hands) {
        final records = {for (final x in await h.store.all()) x.receiptId: x};
        final commandOf = {
          for (final (id, c) in h.client.sends)
            if (c is PayCash) c.receiptId: id,
        };
        for (final e in h.payHits.entries) {
          final id = e.key;
          final rec = records[id];
          final reason = 'Handgerät ${h.number}, ${e.value.name}, Zahlung $id';
          switch (e.value) {
            case PayHit.commandLost || PayHit.wireDown:
              count(hits, e.value.name);
              expect(ran, isNot(contains(commandOf[id])), reason: reason);
              expect(rec?.state, HandheldPaymentState.notPaid, reason: reason);
              expect(byId[id], isNull, reason: reason);
            case PayHit.answerLost:
              final ok = h.lostAnswerOk[id]!;
              count(hits, ok ? 'answerLost ok' : 'answerLost abgelehnt');
              expect(ran, contains(commandOf[id]), reason: reason);
              expect(
                rec?.state,
                ok ? HandheldPaymentState.paid : HandheldPaymentState.notPaid,
                reason: reason,
              );
              expect(byId.containsKey(id), ok, reason: reason);
          }
        }
      }
      // ignore: avoid_print
      print('Getroffen $hits; wiederholt ${replays.length}');
      // Untergrenzen bei etwa der Hälfte des Gemessenen (fünf Läufe:
      // commandLost 25 bis 30, wireDown 21 bis 26, answerLost ok 8 bis 12,
      // abgelehnt 7 bis 14, wiederholt 59 bis 64; was trifft, hängt von der
      // Zeit ab, nicht nur vom Samen).
      expect(hits['commandLost'] ?? 0, greaterThanOrEqualTo(12));
      expect(hits['wireDown'] ?? 0, greaterThanOrEqualTo(10));
      expect(hits['answerLost ok'] ?? 0, greaterThanOrEqualTo(4));
      expect(
        (hits['answerLost ok'] ?? 0) + (hits['answerLost abgelehnt'] ?? 0),
        greaterThanOrEqualTo(8),
      );
      expect(replays.length, greaterThanOrEqualTo(30));

      // Wiederholte Aufträge: dieselbe Antwort, kein zweiter Bon.
      for (final e in replays.entries) {
        for (final a in e.value) {
          if (a == null) continue;
          expect(a.ok, byId.containsKey(e.key), reason: 'wiederholt ${e.key}');
          if (a.ok) expect(a.data['number'], byId[e.key]!.number);
        }
      }
      // Kein Bon kommt von niemandem.
      expect(
        {for (final b in rows) b.id},
        {...handheldPaid, ...byId.keys.where(kassaSales.contains)},
      );

      // Es kam wirklich vieles vor (die Störungen folgen allein aus den
      // gezogenen Entscheidungen).
      // ignore: avoid_print
      print('Störungen $faults; Ausgänge $outcomes; '
          'geklärt bezahlt $clearedPaid, nicht bezahlt $clearedNotPaid');

      // Die Kassa kassiert, was noch offen ist.
      final left = await r.orders.watchOpen().first;
      for (final (k, o) in left.indexed) {
        final fresh = (await r.orders.find(o.id))!;
        if (fresh.openLines.isEmpty) continue;
        final cart = billOf(fresh);
        await r.sales.completeCash(
          saleId: 'kassa-schluss-$k',
          cart: cart,
          givenCents: 100000,
          staff: r.chef,
        );
      }
      await untilPaySameState(r, hands, limit: const Duration(seconds: 20));
      for (final h in hands) {
        expect(h.mirror!.orders, isEmpty, reason: 'Handgerät ${h.number}');
      }

      // Kein Stück zweimal bezahlt, keines fehlt: je Bestellung und Artikel
      // sind die Stück auf den Bons die bezahlten Stück, und bezahlt plus
      // storniert ist bestellt.
      final all = await r.receiptRows();
      expect(
        [for (final b in all) b.number],
        [for (var i = 1; i <= all.length; i++) i],
        reason: 'Nummern lückenlos',
      );
      final receiptLines = await r.db.select(r.db.receiptLineRows).get();
      final orderOf = {for (final b in all) b.id: b.orderId};
      final onReceipts = <(String?, String), int>{};
      for (final l in receiptLines) {
        final key = (orderOf[l.receiptId], l.itemId);
        onReceipts[key] = (onReceipts[key] ?? 0) + l.quantity;
      }
      final paidUnits = <(String?, String), int>{};
      var orderedMinusCancelled = 0;
      for (final row in await r.db.select(r.db.orderRows).get()) {
        final o = (await r.orders.find(row.id))!;
        expect(o.state, OrderState.closed, reason: o.id);
        for (final l in o.lines) {
          expect(l.openQuantity, 0, reason: '${o.id} ${l.id}');
          expect(
            l.paidQuantity + l.cancelledQuantity,
            l.orderedQuantity,
            reason: '${o.id} ${l.id}',
          );
          final key = (o.id, l.snapshot.itemId);
          paidUnits[key] = (paidUnits[key] ?? 0) + l.paidQuantity;
          orderedMinusCancelled +=
              (l.orderedQuantity - l.cancelledQuantity) * l.unitTotalCents;
        }
        final events = await r.orders.events(o.id);
        expect(() => replayOrder(events), returnsNormally, reason: o.id);
        expect(
          [for (final e in events) e.seq],
          [for (var i = 1; i <= events.length; i++) i],
          reason: o.id,
        );
      }
      paidUnits.removeWhere((_, v) => v == 0);
      onReceipts.removeWhere((_, v) => v == 0);
      expect(onReceipts, paidUnits);
      expect(
        all.fold(0, (s, b) => s + b.totalCents),
        orderedMinusCancelled,
        reason: 'Summe der Bons = bestellt minus storniert',
      );
      expect(r.runnerRebuilds, 0);

      // Jeder Bon druckt genau einmal ("Kundenbon" immer drucken), auch nach
      // wiederholten Aufträgen; bei einem Bon vom Handgerät bleibt die Lade
      // zu.
      final ids = [for (final b in all) b.id];
      await until(
        () => ids.every(r.receiptPrinter.printed.contains),
        limit: const Duration(seconds: 20),
        what: 'alle Bons gedruckt',
      );
      final printed = <String, int>{};
      for (final id in r.receiptPrinter.printed) {
        printed[id] = (printed[id] ?? 0) + 1;
      }
      expect(printed.keys.toSet(), ids.toSet());
      expect(printed.values.toSet(), {1}, reason: 'jeder Bon einmal');
      for (final id in handheldPaid) {
        expect(r.receiptPrinter.log, contains('print:$id'));
      }

      // Die Störungen folgen allein aus den gezogenen Entscheidungen: genau
      // diese Zahlen.
      expect(
        {
          for (final f in [
            'Leitung vorher ab',
            'Antwort verloren',
            'Auftrag verloren',
            'Leitung währenddessen ab',
            'App neu gestartet',
            'App währenddessen neu gestartet',
          ])
            f: faults[f],
        },
        {
          'Leitung vorher ab': 57,
          'Antwort verloren': 45,
          'Auftrag verloren': 68,
          'Leitung währenddessen ab': 50,
          'App neu gestartet': 67,
          'App währenddessen neu gestartet': 43,
        },
      );
      // Was vom Stand abhängt, mit Luft (siehe Bericht der Aufgabe).
      expect(outcomes['bezahlt'] ?? 0, greaterThanOrEqualTo(40));
      expect(outcomes['Zahlung ohne Antwort'] ?? 0, greaterThanOrEqualTo(30));
      expect(outcomes['Zahlung gesperrt'] ?? 0, greaterThanOrEqualTo(10));
      expect(faults['zweimal getippt'] ?? 0, greaterThanOrEqualTo(30));
      // Kein Auftrag endet mit einem Fehler der Kassa.
      expect(outcomes['Zahlung abgelehnt failed'], isNull);
      expect(clearedPaid, greaterThanOrEqualTo(3));
      expect(clearedNotPaid, greaterThanOrEqualTo(3));
      expect(
        outcomes.keys.where((k) => k.startsWith('Zahlung abgelehnt')),
        isNotEmpty,
      );
    } on TestFailure catch (e) {
      fail('${where()}\n${e.message}');
    }
    // ignore: avoid_print
    print(
      'Zufall mit Kassieren: $_commands Aufträge in '
      '${watch.elapsed.inSeconds} s',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
