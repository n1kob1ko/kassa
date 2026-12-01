// "Bestellt" am Handgerät (Stufe 4b-1, Task 14, Spec 5.3, 5.5): die
// bestellten Zeilen nach Gängen, "Gang abrufen", "Stornieren" und
// sendOnce, gegen eine echte Kassa mit Zentrale (Leitungen im Speicher).
// Jede Regel prüft die Kassa; das Handgerät zeigt nur ihre Antwort.

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart';

Finder _key(String k) => find.byKey(Key(k));

final _pommes = demo.catalog.item('pommes');

/// Tisch 5 gehört Anna: Runde 1 (Gang 1) mit zwei Cola und Teigtaschen,
/// Runde 2 (Gang 2) mit zwei Pommes. Zusammen 5 Stück.
Future<void> _twoRounds(WidgetTester t, RegisterUnderTest r) async {
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-1',
      lines: const Cart.empty()
          .add(demo.cola)
          .add(demo.cola)
          .add(demo.teigtaschen),
      staff: r.anna,
    ),
  );
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-2',
      lines: const Cart.empty().nextCourse(1).add(_pommes).add(_pommes),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
}

Future<Order> _order(WidgetTester t, RegisterUnderTest r) async =>
    (await handheldRun<Order?>(t, r.orders.find('tisch-5')))!;

/// Öffnet Tisch 5 und den Reiter "Bestellt".
Future<void> _openOrdered(WidgetTester t) async {
  await t.tap(_key('hh-table-5'));
  await t.pumpAndSettle();
  await t.tap(_key('hh-tab-ordered'));
  await t.pumpAndSettle();
  expect(_key('hh-ordered'), findsOneWidget);
}

/// Wartet, bis keine Taste mehr "Wird gesendet …" zeigt.
Future<void> _untilSent(WidgetTester t) async {
  await t.pump();
  for (var i = 0; i < 400; i++) {
    if (find.text('Wird gesendet …').evaluate().isEmpty) break;
    await handheldTick(t);
  }
  expect(find.text('Wird gesendet …'), findsNothing);
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

/// Die Zeile mit dem Artikel [itemId] an der Kassa.
OrderLine _line(Order o, String itemId) =>
    o.lines.firstWhere((l) => l.snapshot.itemId == itemId);

void main() {
  testWidgets(
    'zwei Runden mit Gang 1 und 2: "Bestellt (5)" zeigt sie nach Gängen; '
    '"Gang 2 abrufen" ruft ab, an der Kassa steht der Eintrag mit Anna und '
    'ein Zettel',
    (t) async {
      final register = await startRegister(t);
      await _twoRounds(t, register);
      await startLoggedInHandheld(t, register);
      await t.tap(_key('hh-table-5'));
      await t.pumpAndSettle();
      expect(find.text('Bestellt (5)'), findsOneWidget);
      await t.tap(_key('hh-tab-ordered'));
      await t.pumpAndSettle();

      final order = await _order(t, register);
      final cola = _line(order, 'cola');
      final pommes = _line(order, 'pommes');
      // Nach Gängen: "1. Gang" vor der Cola, "2. Gang" vor den Pommes, die
      // als wartend markiert sind.
      expect(_key('hh-ordered-course-1'), findsOneWidget);
      expect(_key('hh-ordered-course-2'), findsOneWidget);
      double top(String k) => t.getRect(_key(k)).top;
      expect(top('hh-ordered-course-1'), lessThan(top('ordered-line-${cola.id}')));
      expect(
        top('ordered-line-${cola.id}'),
        lessThan(top('hh-ordered-course-2')),
      );
      expect(
        top('hh-ordered-course-2'),
        lessThan(top('ordered-line-${pommes.id}')),
      );
      expect(_key('line-waiting-${pommes.id}'), findsOneWidget);
      // Jede Zeile mit Offenem ist eine Tippfläche von mindestens 56 dp.
      expect(
        t.getRect(_key('ordered-line-${cola.id}')).height,
        greaterThanOrEqualTo(56),
      );

      expect(find.text('2. Gang abrufen'), findsOneWidget);
      expect(
        t.getRect(_key('hh-call-course')).height,
        greaterThanOrEqualTo(56),
      );
      final tickets = register.printer.calls.length;
      final runs = register.runner.runs.length;
      await t.tap(_key('hh-call-course'));
      // Ein zweiter Tipp während des Sendens tut nichts.
      await t.pump();
      expect(find.text('Wird gesendet …'), findsOneWidget);
      await t.tap(_key('hh-call-course'), warnIfMissed: false);
      await _untilSent(t);
      expect(register.runner.runs.length, runs + 1);

      final after = await _order(t, register);
      expect(after.courseCalled, 2);
      final events = await handheldRun(t, register.orders.events('tisch-5'));
      final called = events.where(
        (e) => e.kind == OrderEventKind.courseCalled,
      );
      expect(called, hasLength(1));
      expect(called.single.staffName, 'Anna');
      await handheldRun(t, register.untilPrinted());
      expect(register.printer.calls.length, tickets + 1);
      // Am Handgerät: nichts wartet mehr.
      await handheldUntil(t, find.text('2. Gang abgerufen'));
      expect(_key('hh-call-course'), findsNothing);
      expect(_key('line-waiting-${pommes.id}'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Stornieren von 1 aus 3 mit Grund: an der Kassa storniert, Zettel '
    '"Storno", die Zeile zeigt 2 offen',
    (t) async {
      final register = await startRegister(t);
      await handheldRun(
        t,
        register.placeAtRegister(
          orderId: 'tisch-5',
          kind: OrderKind.table,
          number: 5,
          roundId: 'runde-1',
          lines: const Cart.empty()
              .add(demo.teigtaschen)
              .add(demo.teigtaschen)
              .add(demo.teigtaschen),
          staff: register.anna,
        ),
      );
      await handheldRun(t, register.untilPrinted());
      await startLoggedInHandheld(t, register);
      await _openOrdered(t);
      final line = _line(await _order(t, register), 'teigtaschen');

      await t.tap(_key('ordered-line-${line.id}'));
      await t.pumpAndSettle();
      expect(_key('hh-cancel-sheet'), findsOneWidget);
      expect(find.text('3 offen'), findsOneWidget);
      expect(t.widget<Text>(_key('hh-cancel-quantity')).data, '1');
      // Minus geht nicht unter 1, Plus nicht über offen.
      await t.tap(_key('hh-cancel-minus'));
      await t.pump();
      expect(t.widget<Text>(_key('hh-cancel-quantity')).data, '1');
      for (var i = 0; i < 4; i++) {
        await t.tap(_key('hh-cancel-plus'));
        await t.pump();
      }
      expect(t.widget<Text>(_key('hh-cancel-quantity')).data, '3');
      await t.tap(_key('hh-cancel-minus'));
      await t.pump();
      await t.tap(_key('hh-cancel-minus'));
      await t.pump();
      expect(t.widget<Text>(_key('hh-cancel-quantity')).data, '1');
      for (final k in [
        'hh-cancel-minus',
        'hh-cancel-plus',
        'hh-cancel-reason-wrongEntry',
        'hh-cancel-confirm',
        'hh-cancel-close',
      ]) {
        expect(t.getRect(_key(k)).height, greaterThanOrEqualTo(56), reason: k);
      }
      // Ohne Grund geht "Stornieren" nicht.
      final runs = register.runner.runs.length;
      await t.tap(_key('hh-cancel-confirm'), warnIfMissed: false);
      await t.pump();
      expect(register.runner.runs.length, runs);

      await t.ensureVisible(_key('hh-cancel-reason-guestDeclined'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-cancel-reason-guestDeclined'));
      await t.pump();
      final tickets = register.printer.calls.length;
      await t.ensureVisible(_key('hh-cancel-confirm'));
      await t.tap(_key('hh-cancel-confirm'));
      await t.pump();
      await t.tap(_key('hh-cancel-confirm'), warnIfMissed: false);
      await _untilSent(t);
      expect(register.runner.runs.length, runs + 1);

      final after = _line(await _order(t, register), 'teigtaschen');
      expect(after.cancelledQuantity, 1);
      expect(after.openQuantity, 2);
      final order = await _order(t, register);
      expect(order.cancelReasons[line.id], [CancelReason.guestDeclined]);
      await handheldRun(t, register.untilPrinted());
      expect(register.printer.calls.length, tickets + 1);
      final slips = await handheldRun(
        t,
        register.db.select(register.db.kitchenSlipRows).get(),
      );
      expect(slips.where((s) => s.kind == 'cancel'), hasLength(1));

      // Das Blatt ist zu; die Zeile zeigt 2 und darunter das Stornierte.
      expect(_key('hh-cancel-sheet'), findsNothing);
      await handheldUntil(
        t,
        find.descendant(
          of: _key('ordered-line-${line.id}'),
          matching: find.text('Gast will es nicht mehr'),
        ),
      );
      expect(
        find.descendant(
          of: _key('ordered-line-${line.id}'),
          matching: find.text('2×'),
        ),
        findsOneWidget,
      );
      expect(find.text('Bestellt (2)'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('"Stornieren nur Chef": Anna kann nicht tippen und sieht den '
      'Satz; der Chef kann', (t) async {
    final register = await startRegister(t);
    await handheldRun(t, () async {
      await register.settings.save(
        (await register.settings.current()).copyWith(
          orderCancelChefOnly: true,
        ),
      );
    }());
    await _twoRounds(t, register);
    await startLoggedInHandheld(t, register);
    await _openOrdered(t);
    final cola = _line(await _order(t, register), 'cola');
    expect(find.text('Nur der Chef storniert Bestelltes.'), findsOneWidget);
    await t.tap(_key('ordered-line-${cola.id}'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(_key('hh-cancel-sheet'), findsNothing);
    await endHandheldApp(t, register);

    // Der Chef an einem anderen Gerät.
    final again = await startRegister(t);
    await handheldRun(t, () async {
      await again.settings.save(
        (await again.settings.current()).copyWith(orderCancelChefOnly: true),
      );
    }());
    await _twoRounds(t, again);
    await startLoggedInHandheld(t, again, pin: chefPin);
    await _openOrdered(t);
    final line = _line(await _order(t, again), 'cola');
    expect(find.text('Nur der Chef storniert Bestelltes.'), findsNothing);
    await t.tap(_key('ordered-line-${line.id}'));
    await t.pumpAndSettle();
    expect(_key('hh-cancel-sheet'), findsOneWidget);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, again);
  });

  testWidgets(
    'die Zeile wird an der Kassa storniert, während das Blatt offen ist: '
    '"Stornieren" zeigt "Der Tisch hat sich geändert.", nichts wird doppelt '
    'storniert',
    (t) async {
      final register = await startRegister(t);
      await _twoRounds(t, register);
      await startLoggedInHandheld(t, register);
      await _openOrdered(t);
      final cola = _line(await _order(t, register), 'cola');
      await t.tap(_key('ordered-line-${cola.id}'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-cancel-plus'));
      await t.pump();
      await t.ensureVisible(_key('hh-cancel-reason-wrongEntry'));
      await t.tap(_key('hh-cancel-reason-wrongEntry'));
      await t.pump();
      // Genau während des Auftrags storniert die Kassa beide Cola.
      register.runner.beforeRun = () async {
        await register.orders.cancel(
          'tisch-5',
          lineId: cola.id,
          quantity: 2,
          reason: CancelReason.complaint,
          staff: register.chef,
          kitchenOn: true,
        );
      };
      await t.ensureVisible(_key('hh-cancel-confirm'));
      await t.tap(_key('hh-cancel-confirm'));
      await _untilSent(t);
      expect(find.text('Der Tisch hat sich geändert.'), findsOneWidget);
      final after = _line(await _order(t, register), 'cola');
      expect(after.cancelledQuantity, 2);
      final events = await handheldRun(t, register.orders.events('tisch-5'));
      expect(
        events.where((e) => e.kind == OrderEventKind.lineCancelled),
        hasLength(1),
      );
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'sendOnce ohne Antwort fragt einmal nach: bekannt gibt die Antwort; '
    'unbekannt und Verbindung da: der Satz "Keine Antwort …"; es wird nie '
    'zweimal gesendet',
    (t) async {
      final register = await startRegister(t);
      await _twoRounds(t, register);
      await startLoggedInHandheld(t, register);
      await _openOrdered(t);

      // Der Auftrag kommt an, die Antwort geht verloren: die Nachfrage
      // bringt sie.
      var runs = register.runner.runs.length;
      register.links.last.$2.dropNext(1);
      await t.tap(_key('hh-call-course'));
      await _untilSent(t);
      expect(register.runner.runs.length, runs + 1);
      expect((await _order(t, register)).courseCalled, 2);
      expect(find.textContaining('Keine Antwort'), findsNothing);
      expect(find.text('2. Gang abgerufen'), findsOneWidget);

      // Ein neuer Gang wartet; der Auftrag geht verloren: die Kassa kennt
      // ihn nicht.
      await handheldRun(
        t,
        register.placeAtRegister(
          orderId: 'tisch-5',
          kind: OrderKind.table,
          number: 5,
          roundId: 'runde-3',
          lines: const Cart.empty().nextCourse(2).add(_pommes),
          staff: register.anna,
        ),
      );
      await handheldUntil(t, find.text('3. Gang abrufen'));
      await t.pumpAndSettle();
      runs = register.runner.runs.length;
      register.links.last.$1.dropNext(1);
      await t.tap(_key('hh-call-course'));
      await _untilSent(t);
      expect(
        find.text('Keine Antwort von der Kassa. Der Stand zeigt, was gilt.'),
        findsOneWidget,
      );
      expect(
        handheldContainer(t).read(clientStateProvider).phase,
        LinkPhase.online,
      );
      // Nie von selbst noch einmal.
      for (var i = 0; i < 200; i++) {
        await handheldTick(t);
      }
      expect(register.runner.runs.length, runs);
      expect((await _order(t, register)).courseCalled, 2);
      expect(find.text('3. Gang abrufen'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('Kartenzahlung offen: alle Tasten gesperrt, der Satz steht; '
      'nach der Zahlung an der Kassa schließt die Bestellung, das Handgerät '
      'geht zu den Tischen', (t) async {
    final register = await startRegister(t);
    await _twoRounds(t, register);
    await startLoggedInHandheld(t, register);
    await _openOrdered(t);
    final cola = _line(await _order(t, register), 'cola');
    await handheldRun(
      t,
      (register.db.update(register.db.orderRows)
            ..where((o) => o.id.equals('tisch-5')))
          .write(
            const OrderRowsCompanion(lockedByPaymentId: Value('zahlung-1')),
          ),
    );
    await handheldUntil(t, _key('hh-locked'));
    await t.pumpAndSettle();
    expect(find.text('Kartenzahlung offen.'), findsOneWidget);
    final runs = register.runner.runs.length;
    await t.tap(_key('hh-call-course'), warnIfMissed: false);
    await t.tap(_key('ordered-line-${cola.id}'), warnIfMissed: false);
    await t.tap(_key('hh-more'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(_key('hh-cancel-sheet'), findsNothing);
    expect(_key('hh-more-sheet'), findsNothing);
    for (var i = 0; i < 20; i++) {
      await handheldTick(t);
    }
    expect(register.runner.runs.length, runs);

    // Die Kassa schließt die Bestellung (bezahlt).
    await handheldRun(
      t,
      (register.db.update(register.db.orderRows)
            ..where((o) => o.id.equals('tisch-5')))
          .write(
            OrderRowsCompanion(
              lockedByPaymentId: const Value(null),
              state: Value(OrderState.closed.wire),
              closedAt: Value(DateTime(2026, 11, 17, 19)),
            ),
          ),
    );
    await handheldUntil(t, _key('handheld-tables'));
    await t.pumpAndSettle();
    expect(_key('handheld-order'), findsNothing);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });
}
