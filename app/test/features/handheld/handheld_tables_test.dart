// Die Tische am Handgerät (Stufe 4b-1, Task 12, Spec 5.3): alles aus dem
// Stand der Kassa (echte Zentrale über Leitungen im Speicher). Kacheln,
// Räume, "Alle" / "Meine", "Nur wer zuständig ist", "Küchenbon fehlt" mit
// Brummen, Theke, Abmelden und der Punkt für "Neu".

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/handheld/handheld_home.dart';
import 'package:kassa/features/handheld/handheld_order_screen.dart';
import 'package:kassa/features/handheld/handheld_tables_screen.dart';
import 'package:kassa/features/orders/tables_filter.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart';

Finder _key(String k) => find.byKey(Key(k));

Finder _in(String key, String text) =>
    find.descendant(of: _key(key), matching: find.text(text));

/// Eine Runde an der Kassa an Tisch [table] (oder der Theke) für [who].
Future<Order> _round(
  WidgetTester t,
  RegisterUnderTest r,
  int table, {
  required Cart lines,
  String? who,
  OrderKind kind = OrderKind.table,
  String? orderId,
  int round = 1,
}) => handheldRun(
  t,
  r.placeAtRegister(
    orderId: orderId ?? 'tisch-$table',
    kind: kind,
    number: table,
    roundId: 'runde-$table-$round',
    lines: lines,
    staff: switch (who) {
      'Anna' => r.anna,
      'Ben' => r.ben,
      _ => r.chef,
    },
  ),
);

Future<void> _settings(
  WidgetTester t,
  RegisterUnderTest r,
  Future<void> Function() change,
) => handheldRun(t, change());

/// Sperrt die Bestellung [orderId] an der Kassa wie eine laufende
/// Kartenzahlung.
Future<void> _lock(WidgetTester t, RegisterUnderTest r, String orderId) =>
    handheldRun(
      t,
      (r.db.update(r.db.orderRows)..where((o) => o.id.equals(orderId))).write(
        const OrderRowsCompanion(lockedByPaymentId: Value('zahlung-1')),
      ),
    );

HandheldTarget _opened(WidgetTester t) =>
    t.widget<HandheldOrderScreen>(_key('handheld-order')).target;

Future<void> _back(WidgetTester t) async {
  await t.tap(_key('handheld-order-back'));
  await t.pumpAndSettle();
  expect(_key('handheld-tables'), findsOneWidget);
}

double _top(WidgetTester t, String key) => t.getRect(_key(key)).top;

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets(
      'zwölf Tische: ${scale == 1.0 ? 'drei' : 'zwei'} je Reihe bei Schrift '
      '$scale; besetzter Tisch zeigt Person und Summe; die drei Zeichen '
      'stehen an den richtigen Kacheln',
      (t) async {
        final register = await startRegister(t);
        // Tisch 2: Anna, gleich gesperrt (Kartenzahlung). Tisch 3: der Chef
        // mit einem wartenden 2. Gang. Tisch 4: der Küchenbon scheitert.
        final t2 = await _round(
          t,
          register,
          2,
          who: 'Anna',
          lines: const Cart.empty().add(demo.cola).add(demo.cola),
        );
        await _round(
          t,
          register,
          3,
          lines: const Cart.empty()
              .add(demo.cola)
              .nextCourse(1)
              .add(demo.teigtaschen),
        );
        await handheldRun(t, register.untilPrinted());
        register.printer.next = const PrintOutcome.failed(
          PrintProblem.timeout,
        );
        // Teigtaschen gehen an die Küche (Cola an die Bar).
        await _round(
          t,
          register,
          4,
          lines: const Cart.empty().add(demo.teigtaschen),
        );
        await handheldRun(t, register.untilPrinted());
        register.printer.next = const PrintOutcome.ok();
        await _lock(t, register, t2.id);

        await startLoggedInHandheld(t, register, textScale: scale);
        await handheldUntil(t, _in('hh-table-4', 'Küchenbon fehlt'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        for (var n = 1; n <= 12; n++) {
          expect(_key('hh-table-$n'), findsOneWidget, reason: 'Tisch $n');
        }
        expect(_key('hh-table-13'), findsNothing);

        // Drei (oder zwei) je Reihe.
        if (scale == 1.0) {
          expect(_top(t, 'hh-table-2'), _top(t, 'hh-table-1'));
          expect(_top(t, 'hh-table-3'), _top(t, 'hh-table-1'));
          expect(_top(t, 'hh-table-4'), greaterThan(_top(t, 'hh-table-1')));
        } else {
          expect(_top(t, 'hh-table-2'), _top(t, 'hh-table-1'));
          expect(_top(t, 'hh-table-3'), greaterThan(_top(t, 'hh-table-1')));
          expect(_top(t, 'hh-table-4'), _top(t, 'hh-table-3'));
        }
        // Jede Kachel ist mindestens 56 dp hoch und liegt im Bild.
        for (final n in [1, 2, 3]) {
          final r = t.getRect(_key('hh-table-$n'));
          expect(r.height, greaterThanOrEqualTo(56));
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(360));
        }

        // Besetzt: Person und offene Summe; frei: nur die Nummer.
        expect(_in('hh-table-2', 'Anna'), findsOneWidget);
        expect(_in('hh-table-2', formatEuro(t2.openCents)), findsOneWidget);
        expect(_in('hh-table-3', 'Chef'), findsOneWidget);
        expect(_in('hh-table-1', '1'), findsOneWidget);
        expect(_in('hh-table-1', 'Anna'), findsNothing);

        // Die Zeichen an den richtigen Kacheln.
        expect(_in('hh-table-2', 'Kartenzahlung offen'), findsOneWidget);
        expect(_in('hh-table-3', '2. Gang wartet'), findsOneWidget);
        expect(_in('hh-table-4', 'Küchenbon fehlt'), findsOneWidget);
        for (final (n, marks) in [
          (2, ['2. Gang wartet', 'Küchenbon fehlt']),
          (3, ['Kartenzahlung offen', 'Küchenbon fehlt']),
          (4, ['Kartenzahlung offen', '2. Gang wartet']),
        ]) {
          for (final m in marks) {
            expect(_in('hh-table-$n', m), findsNothing, reason: '$n: $m');
          }
        }

        // Gesperrt (Kartenzahlung offen): ein Tipp öffnet nichts.
        await t.tap(_key('hh-table-2'));
        await t.pumpAndSettle();
        expect(_key('handheld-order'), findsNothing);

        // Kein "Sofort kassieren", kein Plan.
        expect(find.text('Sofort kassieren'), findsNothing);
        expect(_key('instant-sale'), findsNothing);
        expect(t.takeException(), isNull);
        await endHandheldApp(t, register);
      },
    );
  }

  testWidgets(
    'zwei Räume: die Tasten wechseln die Tische; ohne Räume gibt es die Zeile '
    'nicht',
    (t) async {
      final register = await startRegister(t);
      await t.runAsync(
        () async => register.settings.save(
          (await register.settings.current()).copyWith(
            rooms: const [
              Room(key: 'lokal', first: 1, count: 6),
              Room(key: 'gastgarten', first: 7, count: 6),
            ],
          ),
        ),
      );
      await startLoggedInHandheld(t, register);
      await t.pumpAndSettle();
      expect(_key('room-tabs'), findsOneWidget);
      expect(_key('room-tab-lokal'), findsOneWidget);
      expect(_key('room-tab-gastgarten'), findsOneWidget);
      expect(t.getRect(_key('room-tab-lokal')).height, greaterThanOrEqualTo(56));
      expect(_key('hh-table-1'), findsOneWidget);
      expect(_key('hh-table-6'), findsOneWidget);
      expect(_key('hh-table-7'), findsNothing);

      await t.tap(_key('room-tab-gastgarten'));
      await t.pumpAndSettle();
      expect(_key('hh-table-1'), findsNothing);
      expect(_key('hh-table-7'), findsOneWidget);
      expect(_key('hh-table-12'), findsOneWidget);
      await t.tap(_key('room-tab-lokal'));
      await t.pumpAndSettle();
      expect(_key('hh-table-1'), findsOneWidget);
      expect(_key('hh-table-7'), findsNothing);

      // Die Kassa nimmt die Räume weg: keine Zeile, alle zwölf Tische.
      await _settings(t, register, () async {
        await register.settings.save(
          (await register.settings.current()).copyWith(rooms: const []),
        );
      });
      await handheldUntil(t, _key('hh-table-7'));
      await t.pumpAndSettle();
      expect(_key('room-tabs'), findsNothing);
      for (var n = 1; n <= 12; n++) {
        expect(_key('hh-table-$n'), findsOneWidget, reason: 'Tisch $n');
      }
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Alle" und "Meine" erscheinen erst mit offenen Bestellungen von zwei '
    'Personen; "Meine" blendet fremde ab',
    (t) async {
      final register = await startRegister(t);
      await _round(
        t,
        register,
        1,
        who: 'Anna',
        lines: const Cart.empty().add(demo.cola),
      );
      await startLoggedInHandheld(t, register);
      await t.pumpAndSettle();
      expect(_key('tables-filter'), findsNothing);

      // Ben bestellt an Tisch 2 (an der Kassa): jetzt gibt es den Filter.
      await _round(
        t,
        register,
        2,
        who: 'Ben',
        lines: const Cart.empty().add(demo.cola),
      );
      await handheldUntil(t, _key('tables-filter'));
      await t.pumpAndSettle();
      expect(find.text('Alle'), findsOneWidget);
      expect(find.text('Meine'), findsOneWidget);
      expect(
        t.getRect(_key('tables-filter-mine')).height,
        greaterThanOrEqualTo(56),
      );
      FilterDim dimOf(int n) => t.widget<FilterDim>(
        find.ancestor(of: _key('hh-table-$n'), matching: find.byType(FilterDim)),
      );
      expect(dimOf(2).dimmed, isFalse);

      await t.tap(_key('tables-filter-mine'));
      await t.pumpAndSettle();
      expect(dimOf(1).dimmed, isFalse);
      expect(dimOf(2).dimmed, isTrue);
      await t.tap(_key('tables-filter-all'));
      await t.pumpAndSettle();
      expect(dimOf(2).dimmed, isFalse);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Nur wer zuständig ist": Tipp auf Annas Tisch als Ben zeigt "Tisch 5 '
    'gehört Anna." und öffnet nicht; der Chef öffnet',
    (t) async {
      final register = await startRegister(t);
      await t.runAsync(
        () async => register.settings.save(
          (await register.settings.current()).copyWith(
            tableAccess: TableAccess.own,
          ),
        ),
      );
      final t5 = await _round(
        t,
        register,
        5,
        who: 'Anna',
        lines: const Cart.empty().add(demo.cola),
      );
      await startLoggedInHandheld(t, register, pin: benPin);
      await t.pumpAndSettle();
      await t.tap(_key('hh-table-5'));
      await t.pump();
      expect(_key('hh-not-yours'), findsOneWidget);
      expect(find.text('Tisch 5 gehört Anna.'), findsOneWidget);
      await t.pumpAndSettle();
      expect(_key('handheld-order'), findsNothing);
      // Ein freier Tisch öffnet auch für Ben.
      await t.tap(_key('hh-table-6'));
      await t.pumpAndSettle();
      expect(_opened(t).place, 'table:6');
      await _back(t);

      // Der Chef darf.
      await t.tap(_key('hh-logout'));
      await handheldUntil(t, _key('handheld-pin'));
      await t.pumpAndSettle();
      await enterHandheldPin(t, chefPin);
      await handheldUntil(t, _key('handheld-tables'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-table-5'));
      await t.pumpAndSettle();
      expect(find.text('Tisch 5 gehört Anna.'), findsNothing);
      final target = _opened(t);
      expect(target.place, 'table:5');
      expect(target.remote, const RemotePlace.table(5));
      expect(target.orderId, t5.id);
      expect(target.kind, OrderKind.table);
      expect(target.number, 5);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('eine Runde an der Kassa: die Kachel zeigt nach einem Pump die '
      'neue Summe', (t) async {
    final register = await startRegister(t);
    await startLoggedInHandheld(t, register);
    await t.pumpAndSettle();
    expect(_in('hh-table-6', 'Anna'), findsNothing);

    final first = await _round(
      t,
      register,
      6,
      who: 'Anna',
      lines: const Cart.empty().add(demo.cola),
    );
    await handheldUntil(t, _in('hh-table-6', formatEuro(first.openCents)));
    expect(_in('hh-table-6', 'Anna'), findsOneWidget);

    final second = await _round(
      t,
      register,
      6,
      who: 'Anna',
      round: 2,
      lines: const Cart.empty().add(demo.teigtaschen),
    );
    expect(second.openCents, greaterThan(first.openCents));
    await handheldUntil(t, _in('hh-table-6', formatEuro(second.openCents)));
    expect(_in('hh-table-6', formatEuro(first.openCents)), findsNothing);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });

  testWidgets(
    'ein Küchenbon scheitert: die Zeile steht, es brummt genau einmal, '
    '"Drucken" schickt PrintSlip; druckt er, verschwindet die Zeile',
    (t) async {
      var buzz = 0;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate' &&
              call.arguments == null) {
            buzz++;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await t.pumpAndSettle();
      expect(_key('hh-slip-missing'), findsNothing);
      expect(buzz, 0);

      register.printer.next = const PrintOutcome.failed(PrintProblem.timeout);
      // Teigtaschen gehen an die Küche.
      await _round(
        t,
        register,
        5,
        lines: const Cart.empty().add(demo.teigtaschen),
      );
      await handheldUntil(t, _key('hh-slip-missing'));
      expect(find.text('Küchenbon fehlt: Tisch\u00A05'), findsOneWidget);
      expect(_in('hh-table-5', 'Küchenbon fehlt'), findsOneWidget);
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(buzz, 1);
      final print = find.descendant(
        of: _key('hh-slip-missing'),
        matching: _key('hh-slip-print'),
      );
      expect(print, findsOneWidget);
      expect(
        find.descendant(of: print, matching: find.text('Drucken')),
        findsOneWidget,
      );
      expect(t.getRect(print).height, greaterThanOrEqualTo(56));

      // "Drucken": ein Auftrag PrintSlip; die Kassa druckt, die Zeile geht.
      register.printer.next = const PrintOutcome.ok();
      final before = register.printer.calls.length;
      await t.tap(print);
      for (var i = 0; i < 200; i++) {
        if (_key('hh-slip-missing').evaluate().isEmpty) break;
        await handheldTick(t);
      }
      expect(_key('hh-slip-missing'), findsNothing);
      expect(_in('hh-table-5', 'Küchenbon fehlt'), findsNothing);
      expect(register.runner.runs, hasLength(1));
      final kind = await handheldRun(
        t,
        register.db
            .customSelect('SELECT kind FROM handheld_commands')
            .map((r) => r.read<String>('kind'))
            .get(),
      );
      expect(kind, [const PrintSlip(slipId: 'x').kind]);
      expect(register.printer.calls.length, before + 1);
      expect(buzz, 1);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"+ Bestellung an der Theke" öffnet mit place counter:new; eine offene '
    'Bestellung der Theke steht als Kachel',
    (t) async {
      final register = await startRegister(t);
      final counter = await _round(
        t,
        register,
        1,
        kind: OrderKind.counter,
        orderId: 'theke-1',
        lines: const Cart.empty().add(demo.cola),
      );
      await startLoggedInHandheld(t, register);
      await t.pumpAndSettle();

      final button = _key('hh-counter-new');
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: button,
          matching: find.text('Bestellung an der Theke'),
        ),
        findsOneWidget,
      );
      expect(t.getRect(button).height, greaterThanOrEqualTo(56));
      await t.tap(button);
      await t.pumpAndSettle();
      final fresh = _opened(t);
      expect(fresh.place, 'counter:new');
      expect(fresh.remote, const RemotePlace.counterNew());
      expect(fresh.orderId, isNull);
      expect(fresh.kind, OrderKind.counter);
      expect(fresh.number, isNull);
      await _back(t);

      final tile = _key('hh-counter-1');
      await t.ensureVisible(tile);
      await t.pumpAndSettle();
      expect(_in('hh-counter-1', 'Theke 1'), findsOneWidget);
      expect(_in('hh-counter-1', formatEuro(counter.openCents)), findsOneWidget);
      // Die Theke steht unter den Tischen.
      expect(
        t.getRect(tile).top,
        greaterThan(t.getRect(_key('hh-table-12')).top),
      );
      await t.tap(tile);
      await t.pumpAndSettle();
      final open = _opened(t);
      expect(open.place, 'order:${counter.id}');
      expect(open.remote, RemotePlace.order(counter.id));
      expect(open.orderId, counter.id);
      expect(open.kind, OrderKind.counter);
      expect(open.number, 1);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Abmelden" geht zur PIN; "Neu" an Tisch 5 bleibt und zeigt nach neuer '
    'Anmeldung den Punkt mit 2',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await t.pumpAndSettle();
      expect(_key('hh-new-5'), findsNothing);
      final c = handheldContainer(t);
      final cola = c.read(mirrorProvider)!.catalog.item('cola');
      await handheldRun(
        t,
        c.read(handheldDraftsProvider).update(
          'table:5',
          (cart) => cart.add(cola).add(cola),
        ),
      );
      await t.pumpAndSettle();
      expect(_in('hh-new-5', '2'), findsOneWidget);
      expect(
        find.descendant(of: _key('hh-table-5'), matching: _key('hh-new-5')),
        findsOneWidget,
      );
      expect(_key('hh-new-4'), findsNothing);

      await t.tap(_key('hh-logout'));
      await handheldUntil(t, _key('handheld-pin'));
      await t.pumpAndSettle();
      expect(find.byType(HandheldHome), findsOneWidget);
      expect(_key('handheld-tables'), findsNothing);
      expect(c.read(clientStateProvider).staff, isNull);

      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      await t.pumpAndSettle();
      expect(_in('hh-new-5', '2'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'ein Tisch ist offen und ein Küchenbon scheitert: es brummt genau '
    'einmal; zurück bei den Tischen kein zweites Brummen, die Zeile steht; '
    'derselbe Bon über weitere Stände: still; druckt er und fehlt später ein '
    'anderer: wieder genau einmal',
    (t) async {
      final buzz = _countBuzz(t);
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await t.pumpAndSettle();
      await t.tap(_key('hh-table-1'));
      await t.pumpAndSettle();
      expect(_key('handheld-order'), findsOneWidget);
      expect(_key('handheld-tables'), findsNothing);

      // (a) An der Kassa scheitert der Küchenbon für Tisch 5.
      register.printer.next = const PrintOutcome.failed(PrintProblem.timeout);
      await _round(
        t,
        register,
        5,
        lines: const Cart.empty().add(demo.teigtaschen),
      );
      for (var i = 0; i < 200; i++) {
        if (buzz() > 0) break;
        await handheldTick(t);
      }
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(buzz(), 1);
      expect(_key('handheld-order'), findsOneWidget);
      await _back(t);
      await handheldUntil(t, _key('hh-slip-missing'));
      expect(find.text('Küchenbon fehlt: Tisch 5'), findsOneWidget);
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(buzz(), 1);

      // (b) Weitere Stände, derselbe Bon fehlt weiter: kein Brummen.
      register.printer.next = const PrintOutcome.ok();
      await _round(
        t,
        register,
        6,
        lines: const Cart.empty().add(demo.teigtaschen),
      );
      await handheldUntil(t, _in('hh-table-6', 'Chef'));
      await t.tap(_key('hh-table-2'));
      await t.pumpAndSettle();
      await _round(
        t,
        register,
        7,
        lines: const Cart.empty().add(demo.teigtaschen),
      );
      for (var i = 0; i < 20; i++) {
        await handheldTick(t);
      }
      await _back(t);
      await handheldUntil(t, _in('hh-table-7', 'Chef'));
      expect(_key('hh-slip-missing'), findsOneWidget);
      expect(buzz(), 1);

      // (c) Der Bon druckt; später fehlt ein anderer: wieder einmal.
      await t.tap(
        find.descendant(
          of: _key('hh-slip-missing'),
          matching: _key('hh-slip-print'),
        ),
      );
      for (var i = 0; i < 200; i++) {
        if (_key('hh-slip-missing').evaluate().isEmpty) break;
        await handheldTick(t);
      }
      expect(_key('hh-slip-missing'), findsNothing);
      expect(buzz(), 1);
      await t.tap(_key('hh-table-1'));
      await t.pumpAndSettle();
      register.printer.next = const PrintOutcome.failed(PrintProblem.timeout);
      await _round(
        t,
        register,
        8,
        lines: const Cart.empty().add(demo.teigtaschen),
      );
      for (var i = 0; i < 200; i++) {
        if (buzz() > 1) break;
        await handheldTick(t);
      }
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(buzz(), 2);
      await _back(t);
      await handheldUntil(t, _key('hh-slip-missing'));
      expect(find.text('Küchenbon fehlt: Tisch 8'), findsOneWidget);
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(buzz(), 2);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'abgemeldet brummt nichts; ein Bon, der beim Anmelden schon fehlt, '
    'brummt nicht (die Zeile steht); ein danach neu fehlender einmal',
    (t) async {
      final buzz = _countBuzz(t);
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await t.pumpAndSettle();
      await t.tap(_key('hh-logout'));
      await handheldUntil(t, _key('handheld-pin'));
      await t.pumpAndSettle();

      register.printer.next = const PrintOutcome.failed(PrintProblem.timeout);
      await _round(
        t,
        register,
        5,
        lines: const Cart.empty().add(demo.teigtaschen),
      );
      for (var i = 0; i < 30; i++) {
        await handheldTick(t);
      }
      expect(buzz(), 0);

      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('hh-slip-missing'));
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(find.text('Küchenbon fehlt: Tisch 5'), findsOneWidget);
      expect(buzz(), 0);

      await _round(
        t,
        register,
        6,
        lines: const Cart.empty().add(demo.teigtaschen),
      );
      await handheldUntil(t, find.text('Küchenbon fehlt: Tisch 6'));
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      expect(buzz(), 1);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );
}

/// Zählt das kurze Brummen (`HapticFeedback.vibrate`) bis zum Ende des
/// Tests.
int Function() _countBuzz(WidgetTester t) {
  var buzz = 0;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate' && call.arguments == null) {
        buzz++;
      }
      return null;
    },
  );
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return () => buzz;
}
