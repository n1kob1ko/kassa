// Die Bestellung im Restaurant mit weiteren Stationen (Stufe 3a, Task 6):
// Bestellen, Storno und Tischwechsel drucken je Station, "Küchenbon fehlt"
// nennt die Station.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart' show printerOf;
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

/// Restaurant mit 12 Tischen, Küche und Bar am eigenen Drucker.
Future<StationRig> _pump(
  WidgetTester t, {
  KitchenMode mode = KitchenMode.kitchenPrinter,
}) async {
  final rig = StationRig(mode: mode);
  await pumpRestaurant(t, extra: rig.overrides);
  await setSettings(t, rig.settings);
  return rig;
}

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

/// Setzt jeden Zettel der Bestellung auf gedruckt.
Future<void> _allPrinted(WidgetTester t, [String orderId = tisch5Id]) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(orderId)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  await t.pumpAndSettle();
}

/// Tisch 5: Runde 1 mit 2 × Cola (Bar) und Huhn Bowl (Küche), Runde 2 mit
/// Teigtaschen (Küche). Die Zettel sind gedruckt; was die Drucker bis jetzt
/// bekamen, zählt nicht.
Future<Order> _tisch5(WidgetTester t, StationRig rig) async {
  final order = await tisch5(ordersOf(t), staff: await staffOf(t));
  await _allPrinted(t);
  rig.rendered.clear();
  return order;
}

void main() {
  testWidgets('Restaurant mit Bar: "Bestellen" druckt an beiden Druckern', (
    t,
  ) async {
    final rig = await _pump(t);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await _bowl(t);
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));
    expect(rig.titles.toSet(), {'KÜCHE', 'BAR'});
    expect(rig.linesOf('KÜCHE'), ['Huhn Bowl']);
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);
    final slips = await containerOf(t)
        .read(kitchenSlipRepositoryProvider)
        .forOrder((await ordersOf(t).forBons()).single.id);
    expect(slips, hasLength(2));
    expect({for (final s in slips) s.state}, {KitchenSlipState.printed});
    expect(_in(_key('table-tile-5'), 'Küchenbon fehlt'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Drucker der Bar aus: Kachel und Bestellung zeigen "Küchenbon '
      'fehlt: Bar"; "Drucken" druckt nur diesen Zettel', (t) async {
    final rig = await _pump(t);
    rig.bar.next = const PrintOutcome.failed(PrintProblem.paperOut);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await _bowl(t);
    await _tap(t, 'place-order');

    // Die Küche kam, die Bar nicht: nur der Zettel der Bar fehlt.
    expect(_in(_key('table-tile-5'), 'Küchenbon fehlt: Bar'), findsOneWidget);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    expect(
      _in(_key('kitchen-missing'), 'Küchenbon fehlt: Bar'),
      findsOneWidget,
    );
    // Der Satz darunter schickt nicht in die Küche, sondern an die Station.
    expect(
      _in(
        _key('kitchen-missing'),
        'Ein Küchenbon für Tisch 5 ist nicht gedruckt. '
        'Bitte an der Station Bar nachsehen.',
      ),
      findsOneWidget,
    );
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));

    rig.bar.next = const PrintOutcome.ok();
    await _tap(t, 'kitchen-missing-print');
    expect(rig.bar.rasters, hasLength(2));
    expect(rig.kitchen.rasters, hasLength(1), reason: 'die Küche druckt nicht');
    expect(_key('kitchen-missing'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Storno der Cola: Zettel STORNO nur an der Bar; alles Offene: '
      'je Station einer', (t) async {
    final rig = await _pump(t);
    final order = await _tisch5(t, rig);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'ordered-line-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'cancel-reason-soldOut');
    await _tap(t, 'cancel-confirm');
    expect(rig.titles, ['BAR']);
    expect(rig.rendered.single.kind, KitchenTicketKind.voided);
    expect(rig.rendered.single.banner, 'STORNO');
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);
    expect(rig.bar.rasters, hasLength(1));
    expect(rig.kitchen.rasters, isEmpty);

    rig.rendered.clear();
    await _tap(t, 'ordered-line-${lineOfItem(order, 'huhn-bowl').id}');
    await _tap(t, 'cancel-all-open');
    await _tap(t, 'cancel-all-confirm');
    expect(rig.titles.toSet(), {'KÜCHE', 'BAR'});
    expect(rig.titles, hasLength(2), reason: 'je Station einer');
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);
    expect(rig.linesOf('KÜCHE')..sort(), ['Huhn Bowl', 'Teigtaschen']);
    expect(rig.bar.rasters, hasLength(2));
    expect(rig.kitchen.rasters, hasLength(1));
    expect(t.takeException(), isNull);
  });

  testWidgets('Tischwechsel: Zettel an beiden Stationen', (t) async {
    final rig = await _pump(t);
    await _tisch5(t, rig);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    await _tap(t, 'move-table-8');
    expect(rig.titles.toSet(), {'KÜCHE', 'BAR'});
    expect(rig.titles, hasLength(2));
    for (final ticket in rig.rendered) {
      expect(ticket.kind, KitchenTicketKind.moved);
      expect(ticket.note, 'Tisch 5 ist jetzt Tisch 8');
    }
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));
    expect(t.takeException(), isNull);
  });

  testWidgets('"Küchenbon noch einmal" steht auch bei Küche aus da, wenn die '
      'Runde eine Zeile der Bar hat', (t) async {
    final rig = await _pump(t, mode: KitchenMode.off);
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty()
          .add(cola)
          .add(cola)
          .add(huhnBowl, options: [xxl, nudeln]),
      staff: await staffOf(t),
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await _allPrinted(t);
    rig.rendered.clear();
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'ordered-round-1');
    expect(_key('round-reprint'), findsOneWidget);
    await _tap(t, 'round-reprint');
    // Nur die Bar druckt die Kopie: die Küche steht auf "Aus".
    expect(rig.titles, ['BAR']);
    expect(rig.rendered.single.kind, KitchenTicketKind.copy);
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);
    expect(rig.bar.rasters, hasLength(1));
    expect(rig.kitchen.rasters, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('Bestellung mit Cola und Bowl bestellt und bezahlt: Zahlen '
      'druckt den Bon und keinen weiteren Zettel an Bar oder Küche', (t) async {
    final rig = await _pump(t);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await _bowl(t);
    await _tap(t, 'place-order');
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));
    final slipsBefore = (await ordersOf(t).forBons()).single.id;

    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(printerOf(t).printed, hasLength(1), reason: 'der Bon');
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));
    expect(printerOf(t).rasters, isEmpty);
    expect(rig.titles, hasLength(2));
    final slips = await containerOf(t)
        .read(kitchenSlipRepositoryProvider)
        .forOrder(slipsBefore);
    expect(slips, hasLength(2), reason: 'keine neuen Zettel');
    expect(t.takeException(), isNull);
  });

  testWidgets('Küche aus, Bar da: eine Runde nur mit Zeilen der Küche (von '
      'vorher) hat kein "Küchenbon noch einmal", die mit der Bar schon', (
    t,
  ) async {
    final rig = await _pump(t);
    final anna = await staffOf(t);
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(huhnBowl, options: [xxl, nudeln]),
      staff: anna,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r2',
      lines: const Cart.empty().add(cola),
      staff: anna,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    await _allPrinted(t);
    rig.rendered.clear();
    // Jetzt steht die Küche auf "Aus".
    await setSettings(t, StationRig(mode: KitchenMode.off).settings);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'ordered-round-1');
    expect(
      _key('round-reprint'),
      findsNothing,
      reason: 'nur Küche, die aus ist',
    );
    await _tap(t, 'ordered-round-2');
    expect(_key('round-reprint'), findsOneWidget);
    await _tap(t, 'round-reprint');
    expect(rig.titles, ['BAR']);
    expect(t.takeException(), isNull);
  });
}
