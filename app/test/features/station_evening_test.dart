// Stufe 3a, Task 16 (Spec 7 "Stationen", "Gänge", "Ausverkauft"): ein ganzer
// Abend im Restaurant mit Küche und Bar und mit Gängen, über die echten
// Bildschirme. Jeder Schritt ist ein Tipp auf eine Taste; nur das Prüfen liest
// die Datenbank. Küche und Bar haben je einen eigenen Drucker; ein
// Ersatz-Zeichner schreibt jeden Zettel mit.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/course_states.dart';
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/station_rig.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _tapFinder(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Die erste Zeile mit einem Schlüssel, der mit [prefix] beginnt und [text]
/// enthält.
Finder _row(String prefix, String text) => find
    .ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith(prefix);
      }),
    )
    .first;

/// Huhn Bowl XXL mit Nudeln über das Zusammenstellen.
Future<void> _bowl(WidgetTester t) async {
  await tapItem(t, 'huhn-bowl');
  await t.pumpAndSettle();
  await t.tap(_key('opt-${xxl.id}'));
  await t.pump();
  await t.tap(_key('opt-${nudeln.id}'));
  await t.pump();
  await _tap(t, 'add-to-cart');
}

/// Tippt die Artikel an; `'-'` ist die Taste "Nächster Gang", `'huhn-bowl'` die
/// Bowl XXL mit Nudeln.
Future<void> _add(WidgetTester t, List<String> steps) async {
  for (final s in steps) {
    if (s == '-') {
      await _tap(t, 'next-course');
    } else if (s == 'huhn-bowl') {
      await _bowl(t);
    } else {
      await tapItem(t, s);
      await t.pumpAndSettle();
    }
  }
}

/// Öffnet [table], tippt [steps] und "Bestellen": zurück in der Übersicht.
Future<void> _order(WidgetTester t, int table, List<String> steps) async {
  await _tap(t, 'table-tile-$table');
  await _add(t, steps);
  await _tap(t, 'place-order');
  expect(_key('tables-screen'), findsOneWidget, reason: 'nach Bestellen');
}

/// Wie viele Zettel ([KitchenTicket]) der Art [kind] bisher gezeichnet sind.
int _count(StationRig rig, KitchenTicketKind kind) =>
    rig.rendered.where((k) => k.kind == kind).length;

/// Die Bestellung mit der Nummer [number] (Tisch), wie die Datenbank sie hält.
Future<Order> _orderAt(WidgetTester t, int number) async {
  final id = (await queryRows(
    t,
    "SELECT id FROM orders WHERE number = $number AND kind = 'table'",
  )).single['id']! as String;
  return (await ordersOf(t).find(id))!;
}

/// Der Name des Zettels einer Station in den Zetteln.
const _title = {'kitchen': 'KÜCHE', 'bar': 'BAR'};

/// Legt in "Getrennt" je Name in [names] ein Stück nach rechts und tippt
/// "Weiter".
Future<void> _splitTake(WidgetTester t, List<String> names) async {
  expect(_key('split-screen'), findsOneWidget);
  for (final n in names) {
    await _tapFinder(t, _row('split-table-', n));
  }
  await _tap(t, 'split-continue');
}

/// Zahlen bar, alles Offene, "Fertig" (zurück in der Übersicht).
Future<void> _payAllCash(WidgetTester t) async {
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  await _tap(t, 'order-done');
}

/// Der Tisch [n] ist frei: seine Kachel zeigt weder einen Betrag noch ein
/// Zeichen.
void _expectFree(int n) {
  expect(_key('table-tile-$n'), findsOneWidget);
  expect(
    find.descendant(
      of: _key('table-tile-$n'),
      matching: find.textContaining('€'),
    ),
    findsNothing,
    reason: 'Tisch $n ist frei',
  );
  expect(_in(_key('table-tile-$n'), '2. Gang wartet'), findsNothing);
}

/// Was der Abend (nach Abzug der Stornos) kostet, aus den Preisen der
/// Speisekarte und der Liste von Hand, nicht aus den Zeilen der Kassa.
int _expectedTotal() {
  int price(String id) =>
      catalog.item(id).priceCents + catalog.item(id).depositCents;
  final bowl = catalog.item('huhn-bowl').priceCents + xxl.surchargeCents;
  return 4 * price('cola') +
      bowl +
      1 * price('teigtaschen') +
      2 * price('mochi') +
      2 * price('pommes') +
      2 * price('limonade');
}

void main() {
  testWidgets('ein Abend mit Bar und Küche und Gängen: drei Tische, '
      'Nachbonieren, Storno, Abruf, getrennt zahlen, Tischwechsel, ein '
      'ausverkaufter Artikel, Tagesabschluss. Am Ende: jede Zeile mit Station '
      'steht auf genau einem Rundenzettel ihrer Station und auf keinem einer '
      'anderen; jede Zeile aus Gang 2 oder 3 auf genau einem Zettel ABRUF; '
      'Summen des Tages wie ohne Stationen; nichts mehr gesperrt; replayOrder '
      'jeder Bestellung gleich der Datenbank', (t) async {
    final rig = StationRig();
    await pumpRestaurant(t, extra: rig.overrides);
    await setSettings(t, (s) => rig.settings(s).copyWith(coursesEnabled: true));

    // Tisch 5, Runde 1: Cola ×2, Bowl sofort; Teigtaschen und Mochi im 2. Gang.
    await _order(t, 5, ['cola', 'cola', 'huhn-bowl', '-', 'teigtaschen', 'mochi']);
    expect(
      [for (final k in rig.rendered) (k.title, k.kind)],
      [
        ('KÜCHE', KitchenTicketKind.order),
        ('BAR', KitchenTicketKind.order),
      ],
    );
    final kitchenRound = rig.rendered.first;
    expect([for (final l in kitchenRound.lines) l.name], [
      'Huhn Bowl',
      'Teigtaschen',
      'Mochi',
    ]);
    expect(kitchenRound.lines[0].heading, isNull);
    expect(kitchenRound.lines[1].heading, '2. GANG: WARTEN');
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);

    // Tisch 3 (Cola, Teigtaschen; Mochi im 2. Gang) und Tisch 8 (alles sofort).
    await _order(t, 3, ['cola', 'teigtaschen', '-', 'mochi']);
    await _order(t, 8, ['limonade', 'pommes']);
    expect(_in(_key('table-tile-5'), '2. Gang wartet'), findsOneWidget);
    expect(_in(_key('table-tile-3'), '2. Gang wartet'), findsOneWidget);
    expect(_in(_key('table-tile-8'), '2. Gang wartet'), findsNothing);

    // Nachbonieren an Tisch 5: Cola sofort, Pommes und Limonade im 2. Gang.
    await _order(t, 5, ['cola', '-', 'pommes', 'limonade']);
    expect(_in(_key('table-tile-5'), '2. Gang wartet'), findsOneWidget);

    // Storno: die Teigtaschen im 2. Gang von Tisch 5, "Ist aus" sperrt sie.
    await _tap(t, 'table-tile-5');
    final voidedBefore = _count(rig, KitchenTicketKind.voided);
    await _tapFinder(t, _row('ordered-line-', 'Teigtaschen'));
    expect(_key('cancel-sheet'), findsOneWidget);
    await _tap(t, 'cancel-reason-soldOut');
    expect(_key('cancel-sold-out-toggle'), findsOneWidget);
    await _tap(t, 'cancel-confirm');
    expect(_key('cancel-sheet'), findsNothing);
    expect((await _orderAt(t, 5)).state, OrderState.open);
    // Der Storno einer wartenden Zeile geht an ihre Station: sie steht dort
    // schon auf Papier.
    expect(_count(rig, KitchenTicketKind.voided), voidedBefore + 1);
    expect(rig.rendered.last.title, 'KÜCHE');
    expect(rig.rendered.last.banner, 'STORNO');
    await _tap(t, 'back-to-tables');

    // Zweiter Artikel mit langem Tipp gesperrt. An Tisch 8 lässt sich keiner
    // der beiden mehr bonieren.
    await t.tap(_key('table-tile-8'));
    await t.pumpAndSettle();
    await t.tap(_key('cat-snacks'));
    await t.pumpAndSettle();
    await t.longPress(_key('item-edamame'));
    await t.pumpAndSettle();
    await _tap(t, 'sold-out-mark');
    expect(_key('sold-out-label-edamame'), findsOneWidget);
    expect(_key('sold-out-label-teigtaschen'), findsOneWidget);
    await t.tap(_key('item-edamame'));
    await t.pumpAndSettle();
    await t.tap(_key('item-teigtaschen'));
    await t.pumpAndSettle();
    expect(_key('place-order'), findsNothing, reason: 'nichts liegt in "Neu"');
    await _tap(t, 'back-to-tables');

    // Abruf an Tisch 5: Mochi und Pommes in der Küche, Limonade an der Bar;
    // die stornierten Teigtaschen stehen nicht darauf.
    final calls = _count(rig, KitchenTicketKind.call);
    await _tap(t, 'table-tile-5');
    expect(_in(_key('call-course'), '2. Gang abrufen'), findsOneWidget);
    await _tap(t, 'call-course');
    expect(_key('call-course'), findsNothing);
    expect(_count(rig, KitchenTicketKind.call), calls + 2);
    final abruf = [
      for (final k in rig.rendered.where((k) => k.kind == KitchenTicketKind.call))
        k,
    ];
    expect({for (final k in abruf) k.title}, {'KÜCHE', 'BAR'});
    expect([for (final k in abruf) k.banner], everyElement('ABRUF'));
    final kitchenCall = abruf.firstWhere((k) => k.title == 'KÜCHE');
    expect([for (final l in kitchenCall.lines) l.name]..sort(), [
      'Mochi',
      'Pommes',
    ]);
    expect(
      [for (final l in abruf.firstWhere((k) => k.title == 'BAR').lines) l.name],
      [catalog.item('limonade').name],
    );
    await _tap(t, 'back-to-tables');

    // Tisch 3 zahlt vor dem Dessert: alles bezahlt, der Tisch bleibt besetzt,
    // die Kachel zeigt 0 € und "2. Gang wartet".
    await _tap(t, 'table-tile-3');
    await _payAllCash(t);
    final tisch3 = await _orderAt(t, 3);
    expect(tisch3.state, OrderState.open, reason: 'Dessert wartet noch');
    expect(tisch3.hasOpen, isFalse);
    expect(tisch3.hasWaiting, isTrue);
    expect(_in(_key('table-tile-3'), '2. Gang wartet'), findsOneWidget);
    expect(_in(_key('table-tile-3'), '0,00 €'), findsOneWidget);
    // Ein Tipp öffnet die Bestellung (er beendet sie nicht), der Abruf lässt
    // sie zu Ende gehen.
    await _tap(t, 'table-tile-3');
    expect(_key('order-panel'), findsOneWidget);
    await _tap(t, 'call-course');
    expect((await ordersOf(t).find(tisch3.id))!.state, OrderState.closed);
    expect(_key('tables-screen'), findsOneWidget);
    _expectFree(3);

    // Tischwechsel: Tisch 8 wird Tisch 9, an beiden Stationen ein Zettel.
    final moved = _count(rig, KitchenTicketKind.moved);
    await _tap(t, 'table-tile-8');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    await _tap(t, 'move-table-9');
    expect(_count(rig, KitchenTicketKind.moved), moved + 2);
    expect(
      {
        for (final k in rig.rendered.where(
          (k) => k.kind == KitchenTicketKind.moved,
        ))
          k.title,
      },
      {'KÜCHE', 'BAR'},
    );
    await _tap(t, 'back-to-tables');

    // Tisch 5 getrennt: erst Cola und Bowl, dann der Rest, beide bar.
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _splitTake(t, ['Cola 0,33 l', 'Huhn Bowl']);
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsOneWidget);
    await _tap(t, 'split-take-all');
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'order-done');
    expect(_key('tables-screen'), findsOneWidget);
    _expectFree(5);

    // Tisch 9 zahlt alles.
    await _tap(t, 'table-tile-9');
    await _payAllCash(t);
    _expectFree(9);

    // --- Prüfen: die Zettel -------------------------------------------------
    final orders = ordersOf(t);
    final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
    final all = [
      for (final r in await queryRows(t, 'SELECT id FROM orders ORDER BY rowid'))
        (await orders.find(r['id']! as String))!,
    ];
    expect(all.map((o) => o.number).toSet(), {3, 5, 9});
    final rounds = <String, Map<String, int>>{};
    final calledWanted = <String, Map<String, int>>{};
    for (final o in all) {
      expect(o.state, OrderState.closed, reason: o.id);
      expect(o.hasWaiting, isFalse, reason: o.id);
      for (final l in o.lines) {
        if (l.station == '') continue;
        final key = [l.snapshot.name, for (final x in l.snapshot.options) x.name]
            .join(' / ');
        final perStation = rounds.putIfAbsent(_title[l.station]!, () => {});
        perStation[key] = (perStation[key] ?? 0) + l.orderedQuantity;
        final left = l.orderedQuantity - l.cancelledQuantity;
        if (l.course >= 2 && left > 0) {
          final called = calledWanted.putIfAbsent(_title[l.station]!, () => {});
          called[key] = (called[key] ?? 0) + left;
        }
      }
    }
    expect(
      printedPerStation(rig.rendered, kind: KitchenTicketKind.order),
      rounds,
      reason: 'jede Zeile auf genau einem Rundenzettel ihrer Station',
    );
    expect(
      printedPerStation(
        rig.rendered,
        kind: KitchenTicketKind.call,
        banner: 'ABRUF',
      ),
      calledWanted,
      reason: 'jede Zeile aus Gang 2 oder 3 auf genau einem Zettel ABRUF',
    );
    expect(rounds.keys.toSet(), {'KÜCHE', 'BAR'});
    expect(calledWanted.keys.toSet(), {'KÜCHE', 'BAR'});
    expect(_count(rig, KitchenTicketKind.copy), 0);
    for (final o in all) {
      final perEvent = await slipsPerEventAndStation(slips, o.id);
      expect(perEvent.values, everyElement(1), reason: o.id);
      for (final s in await slips.forOrder(o.id)) {
        expect(s.state, KitchenSlipState.printed, reason: '${o.id} ${s.id}');
      }
      final (db, replay) = await courseStatesOf(orders, o.id);
      expect(replay, db, reason: 'replayOrder ${o.id}');
    }
    expect(t.takeException(), isNull);

    // --- Der Tagesabschluss -------------------------------------------------
    await containerOf(t).read(sessionProvider.notifier).login('4711');
    await t.pumpAndSettle();
    await _tap(t, 'tab-Abschluss');
    expect(_key('close-open-orders'), findsNothing);
    final total = [
      for (final r in await queryRows(
        t,
        "SELECT total_cents FROM receipts WHERE kind = 'sale'",
      ))
        r['total_cents']! as int,
    ].fold(0, (a, b) => a + b);
    expect(total, _expectedTotal(), reason: 'Summen wie ohne Stationen');
    expect(textOf(t, const Key('income-total')), formatEuro(total));
    await tapKeys(t, '0');
    await _tap(t, 'set-float');
    final expected = textOf(t, const Key('expected-cash'));
    final digits = expected.replaceAll(RegExp(r'[^0-9,]'), '');
    await tapKeys(t, digits.split('').join(' '));
    await _tap(t, 'count-next');
    expect(
      textOf(t, const Key('close-sold-out-hint')),
      '2 Artikel sind heute ausverkauft und morgen wieder da.',
    );
    expect(await queryRows(t, 'SELECT item_id FROM sold_out_items ORDER BY 1'), [
      {'item_id': 'edamame'},
      {'item_id': 'teigtaschen'},
    ]);
    await tapKeys(t, '0');
    await _tap(t, 'close-day');
    expect(find.text('Der Tag ist abgeschlossen.'), findsOneWidget);

    // --- Prüfen: nichts mehr gesperrt ---------------------------------------
    expect(await queryRows(t, 'SELECT item_id FROM sold_out_items'), isEmpty);
    expect(
      await queryRows(
        t,
        'SELECT id FROM orders WHERE locked_by_payment_id IS NOT NULL',
      ),
      isEmpty,
    );
    expect(await queryRows(t, 'SELECT id FROM pending_card_payments'), isEmpty);
    for (final o in all) {
      final (db, replay) = await courseStatesOf(orders, o.id);
      expect(replay, db, reason: 'replayOrder ${o.id} nach dem Abschluss');
    }
    expect(t.takeException(), isNull);
  });
}
