// Stufe 3a, Task 16 (Spec 7 "Gänge"): zufällige Folgen aus Bonieren mit
// Trennlinien, Bestellen, Abrufen, Stornieren, Zahlen, Tischwechsel und Storno
// eines Bons, mit Bar und Küche. Der Startwert ist fest; jede der 300 Folgen
// hat ihren eigenen Zufall (`Startwert + Nummer der Folge`). Schlägt eine
// Prüfung fehl, nennt die Meldung Startwert, Folge und Schritt. Eine Folge
// allein läuft mit `--dart-define=FOLGE=17`.

import 'dart:math';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode;
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/station.dart';

import '../support/course_states.dart';
import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';
import '../support/stations.dart';

const _seed = 20261130;
const _runs = 300;
const _only = int.fromEnvironment('FOLGE', defaultValue: -1);

/// Wie viele Schritte jede Art in allen Folgen zusammen hatte.
class _Seen {
  final counts = <String, int>{};

  void add(String what) => counts[what] = (counts[what] ?? 0) + 1;
}

void main() {
  test('zufällige Folgen aus Bonieren mit Trennlinien, Bestellen, Abrufen, '
      'Stornieren, Zahlen, Tischwechsel, Storno eines Bons: nie ist eine '
      'Bestellung zu Ende, solange etwas wartet; jede wartende Zeile lässt '
      'sich abrufen; abgerufen sinkt nie; bezahlt = Zahlungen gültiger Bons, '
      'Summe der Bons = bezahlte Stück mal Preis; '
      'replayOrder gleich der Datenbank; je Eintrag und Station höchstens '
      'ein Zettel', () async {
    final shop = await TestShop.open();
    addTearDown(shop.close);
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    final slips = KitchenSlipRepository(shop.db, shop.clock);
    final settings = SettingsRepository(shop.db);
    await settings.save(
      withBar(
        await settings.current(),
      ).copyWith(coursesEnabled: true, kitchenMode: KitchenMode.receiptPrinter),
    );
    final seen = _Seen();

    for (var run = 0; run < _runs; run++) {
      if (_only >= 0 && run != _only) continue;
      final rnd = Random(_seed + run);
      var step = 0;
      var what = 'Anfang';
      String where() =>
          'Startwert $_seed, Folge $run (Zufall ${_seed + run}), '
          'Schritt $step ($what)';

      final orderId = 'folge-$run';
      final table = 1 + rnd.nextInt(6);
      final valid = <String, Order>{}; // gültige Bons dieser Folge
      var calledBefore = 1;
      final fixed = <String, (String, int)>{}; // Zeile → (Station, Gang)

      /// Eine zufällige Runde: Artikel, dazwischen Trennlinien.
      Cart randomRound(int called) {
        var c = const Cart.empty();
        final n = 1 + rnd.nextInt(4);
        for (var i = 0; i < n; i++) {
          if (rnd.nextInt(3) == 0) c = c.nextCourse(called);
          c = switch (rnd.nextInt(5)) {
            0 => c.add(cola),
            1 => c.add(teigtaschen),
            2 => c.add(
              huhnBowl,
              options: [rnd.nextBool() ? xxl : normal, nudeln],
            ),
            3 => c.add(catalog.item('mochi')),
            _ => c.add(leitungswasser),
          };
          if (rnd.nextInt(4) == 0) c = c.add(catalog.item('pommes'));
        }
        return c;
      }

      /// Alles, was jederzeit gilt.
      Future<Order> check() async {
        final o = (await orders.find(orderId))!;
        final why = where();
        // Nie zu Ende, solange etwas wartet.
        if (o.hasWaiting) {
          expect(
            o.state,
            OrderState.open,
            reason: '$why: wartet, aber zu Ende',
          );
        }
        if (o.state == OrderState.closed) {
          expect(o.hasOpen, isFalse, reason: why);
          expect(o.hasWaiting, isFalse, reason: why);
        }
        // Der abgerufene Gang sinkt nie.
        expect(
          o.courseCalled,
          greaterThanOrEqualTo(calledBefore),
          reason: '$why: abgerufener Gang gesunken',
        );
        calledBefore = o.courseCalled;
        // Bezahlt je Zeile: genau die Zahlungen der gültigen Bons; und das
        // Geld der gültigen Bons ist bezahlte Stück mal Stückpreis.
        final pays = await shop.db
            .customSelect(
              'SELECT receipt_id, order_line_id, quantity FROM order_payments '
              'WHERE order_id = ?',
              variables: [Variable.withString(orderId)],
            )
            .get();
        final paidBy = <String, int>{};
        for (final p in pays) {
          if (!valid.containsKey(p.read<String>('receipt_id'))) continue;
          final id = p.read<String>('order_line_id');
          paidBy[id] = (paidBy[id] ?? 0) + p.read<int>('quantity');
        }
        var paidCents = 0;
        for (final l in o.lines) {
          expect(
            l.paidQuantity,
            paidBy[l.id] ?? 0,
            reason: '$why: bezahlt != Zahlungen der gültigen Bons',
          );
          paidCents += l.paidQuantity * l.unitTotalCents;
        }
        var receiptCents = 0;
        for (final id in valid.keys) {
          final r = await shop.db
              .customSelect(
                'SELECT total_cents, kind FROM receipts WHERE id = ?',
                variables: [Variable.withString(id)],
              )
              .getSingle();
          expect(r.read<String>('kind'), 'sale', reason: why);
          receiptCents += r.read<int>('total_cents');
        }
        expect(
          receiptCents,
          paidCents,
          reason: '$why: Summe der gültigen Bons != bezahlte Stück mal Preis',
        );
        for (final l in o.lines) {
          expect(l.openQuantity, greaterThanOrEqualTo(0), reason: why);
          expect(l.course, inInclusiveRange(1, maxCourse), reason: why);
          // Station und Gang einer bestellten Zeile ändern sich nie.
          final first = fixed.putIfAbsent(l.id, () => (l.station, l.course));
          expect(
            (l.station, l.course),
            first,
            reason: '$why: Station oder Gang geändert',
          );
        }
        // Das Protokoll allein ergibt den Stand.
        final (db, replay) = await courseStatesOf(orders, orderId);
        expect(replay, db, reason: '$why: replayOrder != Datenbank');
        // Je Eintrag und Station höchstens ein Zettel.
        final perEvent = await slipsPerEventAndStation(slips, orderId);
        expect(perEvent.values, everyElement(1), reason: why);
        return o;
      }

      Future<void> place({bool first = false}) async {
        what = first ? 'Bestellen (erste Runde)' : 'Bestellen';
        final before = first ? null : await orders.find(orderId);
        final called = before?.courseCalled ?? 1;
        final kitchenOn = rnd.nextBool();
        final skip = rnd.nextInt(4) == 0 ? {'snacks'} : const <String>{};
        final lines = randomRound(called);
        final placed = await orders.placeRound(
          orderId: orderId,
          kind: OrderKind.table,
          number: before?.number ?? table,
          roundId: '$orderId-s$step',
          lines: lines,
          staff: orderStaff,
          kitchenOn: kitchenOn,
          kitchenSkipCategories: skip,
        );
        // Die Zeilen dieser Runde: Station nach Kategorie, Gang nie unter
        // dem abgerufenen.
        final fresh = placed.order.lines.where((l) => l.round == placed.round);
        for (final l in fresh) {
          final cat = l.snapshot.categoryId;
          final want = cat == 'getraenke'
              ? 'bar'
              : (kitchenOn && !skip.contains(cat) ? 'kitchen' : '');
          expect(l.station, want, reason: '${where()}: Station von $cat');
          expect(l.course, greaterThanOrEqualTo(called), reason: where());
        }
        // Je Station mit Zeilen genau ein Zettel dieser Runde.
        final events = await orders.events(orderId);
        final roundEvent = events.lastWhere(
          (e) => e.kind == OrderEventKind.round,
        );
        expect(
          {
            for (final s in await slips.forEvent(orderId, roundEvent.seq))
              s.station,
          },
          {
            for (final l in fresh)
              if (l.station != '') l.station,
          },
          reason: where(),
        );
      }

      Future<void> call() async {
        what = 'Abrufen';
        final before = (await orders.find(orderId))!;
        final kitchenOn = rnd.nextBool();
        if (!before.hasWaiting) {
          what = 'Abrufen ohne Wartendes';
          await expectLater(
            orders.callCourse(orderId, staff: orderStaff, kitchenOn: kitchenOn),
            throwsStateError,
            reason: where(),
          );
          return;
        }
        final course = before.nextWaitingCourse!;
        final r = await orders.callCourse(
          orderId,
          staff: orderStaff,
          kitchenOn: kitchenOn,
        );
        expect(r.course, course, reason: where());
        expect(r.order.courseCalled, course, reason: where());
        expect(
          r.order.waitingCourses.where((c) => c <= course),
          isEmpty,
          reason: '${where()}: Gang $course wartet noch',
        );
        // Je Station mit Zeilen in diesem Gang ein Zettel (druckt sie).
        final seq = (await orders.events(orderId))
            .lastWhere((e) => e.kind == OrderEventKind.courseCalled)
            .seq;
        expect(
          {for (final s in await slips.forEvent(orderId, seq)) s.station},
          {
            for (final l in before.lines)
              if (l.course == course &&
                  l.orderedQuantity - l.cancelledQuantity > 0 &&
                  l.station != '' &&
                  (l.station != kitchenStation || kitchenOn))
                l.station,
          },
          reason: where(),
        );
      }

      Future<void> cancel() async {
        what = 'Stornieren';
        final o = (await orders.find(orderId))!;
        final open = o.openLines;
        final l = open[rnd.nextInt(open.length)];
        await orders.cancel(
          orderId,
          lineId: l.id,
          quantity: 1 + rnd.nextInt(l.openQuantity),
          reason: CancelReason.values[rnd.nextInt(CancelReason.values.length)],
          staff: orderStaff,
          kitchenOn: rnd.nextBool(),
        );
      }

      Future<void> cancelAll() async {
        what = 'Alles Offene stornieren';
        await orders.cancelAllOpen(
          orderId,
          reason: CancelReason.notPaid,
          staff: orderStaff,
          kitchenOn: rnd.nextBool(),
        );
      }

      Future<void> pay({bool all = false}) async {
        what = all ? 'Zahlen (alles)' : 'Zahlen';
        final o = (await orders.find(orderId))!;
        final picked = <({OrderLine line, int quantity})>[];
        for (final l in o.openLines) {
          final q = all ? l.openQuantity : rnd.nextInt(l.openQuantity + 1);
          if (q > 0) picked.add((line: l, quantity: q));
        }
        if (picked.isEmpty) {
          final l = o.openLines.first;
          picked.add((line: l, quantity: l.openQuantity));
        }
        final cart = Cart.forOrder(
          CartOrderRef(orderId: o.id, name: o.nameDe),
          picked,
        );
        final r = await shop.receipts.finalizeCashSale(
          saleId: '$orderId-b$step',
          cart: cart,
          givenCents: cart.pricing.dueCents + rnd.nextInt(3) * 500,
          staff: shop.anna,
        );
        expect(r.orderId, orderId, reason: where());
        valid[r.id] = o;
      }

      Future<void> move() async {
        what = 'Tischwechsel';
        final o = (await orders.find(orderId))!;
        var to = 1 + rnd.nextInt(8);
        if (to == o.number) to = to % 8 + 1;
        final r = await orders.moveToTable(
          orderId,
          to,
          staff: orderStaff,
          kitchenOn: rnd.nextBool(),
        );
        expect(r.order.number, to, reason: where());
      }

      Future<void> voidOne() async {
        what = 'Storno eines Bons';
        final ids = valid.keys.toList();
        final id = ids[rnd.nextInt(ids.length)];
        valid.remove(id);
        final v = await shop.receipts.voidReceipt(id, staff: shop.chef);
        expect(v.orderId, orderId, reason: where());
        expect(
          (await orders.find(orderId))!.state,
          OrderState.open,
          reason: where(),
        );
      }

      // Die Folge: die erste Runde, dann zufällige Schritte.
      await place(first: true);
      seen.add('Bestellen (erste Runde)');
      await check();
      final steps = 3 + rnd.nextInt(12);
      for (var i = 0; i < steps; i++) {
        step++;
        var o = (await orders.find(orderId))!;
        if (o.state == OrderState.closed) {
          if (valid.isEmpty) break;
          await voidOne();
        } else {
          final roll = rnd.nextInt(100);
          if (roll < 18) {
            await place();
          } else if (roll < 36) {
            await call();
          } else if (roll < 50 && o.hasOpen) {
            await cancel();
          } else if (roll < 54 && o.hasOpen) {
            await cancelAll();
          } else if (roll < 74 && o.hasOpen) {
            await pay();
          } else if (roll < 84) {
            await move();
          } else if (roll < 92 && valid.isNotEmpty) {
            await voidOne();
          } else {
            await place();
          }
        }
        seen.add(what);
        await check();
      }

      // Zum Schluss: jede wartende Zeile lässt sich abrufen, danach geht die
      // Bestellung zu Ende (alles bezahlt oder storniert).
      step++;
      what = 'Ende: alles abrufen';
      var o = (await orders.find(orderId))!;
      var guard = 0;
      while (o.state == OrderState.open && o.hasWaiting) {
        expect(guard++, lessThan(maxCourse), reason: where());
        final course = o.nextWaitingCourse!;
        final r = await orders.callCourse(
          orderId,
          staff: orderStaff,
          kitchenOn: true,
        );
        expect(r.course, course, reason: where());
        o = r.order;
        await check();
      }
      seen.add('Ende: alles abrufen');
      o = await check();
      if (o.state == OrderState.open) {
        step++;
        expect(o.hasWaiting, isFalse, reason: where());
        if (o.hasOpen) {
          if (rnd.nextBool()) {
            what = 'Ende: alles bezahlen';
            await pay(all: true);
          } else {
            what = 'Ende: alles stornieren';
            await cancelAll();
          }
        }
        o = await check();
      }
      expect(
        o.state,
        OrderState.closed,
        reason: '${where()}: Bestellung nicht zu Ende',
      );
      expect(o.hasOpen, isFalse, reason: where());
      expect(o.hasWaiting, isFalse, reason: where());
    }

    if (_only < 0) {
      // Jede Art Schritt kam oft genug vor.
      for (final what in [
        'Bestellen',
        'Abrufen',
        'Abrufen ohne Wartendes',
        'Stornieren',
        'Alles Offene stornieren',
        'Zahlen',
        'Tischwechsel',
        'Storno eines Bons',
      ]) {
        expect(
          seen.counts[what] ?? 0,
          greaterThan(50),
          reason: 'zu selten: $what (${seen.counts})',
        );
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
