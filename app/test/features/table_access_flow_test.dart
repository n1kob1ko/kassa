// Stufe 4a, Task 5: "Nur wer zuständig ist" (Spec 5.3). Mitarbeiter öffnen
// nur ihre eigenen Tische und Bestellungen an der Theke; der Chef jede.
// Gibt es die zuständige Person nicht mehr, öffnet jede Person. Mit "Alle"
// ist alles wie in 1.15.0.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode;
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show setUpPrinter;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/rooms.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant mit zwölf Tischen, angemeldet ist Anna; [access] ist die Wahl
/// "Wer darf einen besetzten Tisch öffnen?".
Future<void> _pump(
  WidgetTester t, {
  TableAccess access = TableAccess.own,
  List<Override> extra = const [],
}) async {
  await pumpRestaurant(t, extra: extra);
  await setSettings(t, (s) => s.copyWith(tableAccess: access));
}

/// Eine Bestellung von [staff] an [kind] [number] mit [lines] (Vorgabe Cola).
Future<Order> _order(
  WidgetTester t,
  Staff staff, {
  required int number,
  OrderKind kind = OrderKind.table,
  Cart? lines,
  bool kitchenOn = false,
}) async {
  final placed = await ordersOf(t).placeRound(
    orderId: 'bestellung-${kind.name}-$number',
    kind: kind,
    number: number,
    roundId: 'runde-${kind.name}-$number',
    lines: lines ?? const Cart.empty().add(cola),
    staff: staff,
    kitchenOn: kitchenOn,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
  return placed.order;
}

Future<void> _login(WidgetTester t, String pin) async {
  expect(await containerOf(t).read(sessionProvider.notifier).login(pin), isTrue);
  await t.pumpAndSettle();
}

/// Die Übersicht steht da, keine Bestellung ist offen, der Bon ist der
/// Sofort-Bon.
void _noOrderOpen(WidgetTester t) {
  expect(_key('tables-screen'), findsOneWidget);
  expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
}

/// Die Bestellung [orderId] steht offen am Bildschirm.
void _opened(WidgetTester t, String orderId) {
  expect(_key('tables-screen'), findsNothing);
  expect(find.byKey(ValueKey('order-$orderId')), findsOneWidget);
  final target = containerOf(t).read(cartTargetProvider);
  expect(target, isA<OrderDraftTarget>());
  expect((target as OrderDraftTarget).orderId, orderId);
}

/// Der Hinweis "… gehört …" steht mit genau [text] da.
void _notYours(WidgetTester t, String text) {
  expect(_key('tables-not-yours'), findsOneWidget);
  expect(
    find.descendant(of: _key('tables-not-yours'), matching: find.text(text)),
    findsOneWidget,
  );
}

void main() {
  testWidgets('own: Anna tippt auf den Tisch des Chefs: Hinweis "Tisch 5 '
      'gehört Chef.", keine Bestellung offen', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    await _order(t, chef, number: 5);
    await _order(t, chef, number: 1, kind: OrderKind.counter);
    expect(_key('tables-not-yours'), findsNothing);

    await _tap(t, 'table-tile-5');
    _noOrderOpen(t);
    _notYours(t, 'Tisch 5 gehört Chef.');
    // Die Kachel sieht aus wie immer und nennt im Vorlesetext den Chef.
    expect(
      t.getSemantics(_key('table-tile-5')).label,
      contains('Chef'),
    );

    // Nach einer kurzen Weile geht der Hinweis von selbst.
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(_key('tables-not-yours'), findsNothing);

    // Theke 1 gehört auch dem Chef.
    await _tap(t, 'counter-tile-1');
    _noOrderOpen(t);
    _notYours(t, 'Theke 1 gehört Chef.');
    expect(t.takeException(), isNull);
  });

  testWidgets('own: Chef öffnet Annas Tisch', (t) async {
    await _pump(t);
    final anna = await staffOf(t);
    final order = await _order(t, anna, number: 5);
    await _login(t, '4711');
    await _tap(t, 'table-tile-5');
    _opened(t, order.id);
    expect(_key('tables-not-yours'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('own: freier Tisch öffnet für Anna und gehört ihr', (t) async {
    await _pump(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, chef, number: 5);
    await _tap(t, 'table-tile-3');
    expect(_key('tables-screen'), findsNothing);
    expect(_key('tables-not-yours'), findsNothing);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');
    _noOrderOpen(t);
    final open = await ordersOf(t).watchOpen().first;
    final tisch3 = open.singleWhere(
      (o) => o.kind == OrderKind.table && o.number == 3,
    );
    expect(tisch3.ownerId, anna.id);
    expect(tisch3.ownerName, 'Anna');
    // Ihren eigenen Tisch öffnet sie wieder.
    await _tap(t, 'table-tile-3');
    _opened(t, tisch3.id);
    expect(t.takeException(), isNull);
  });

  testWidgets('own: im Plan und bei einer Bestellung an der Theke gilt '
      'dasselbe', (t) async {
    await _pump(t);
    await setRooms(t, beispielRooms());
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef, number: 1);
    await _order(t, chef, number: 7);
    await _order(t, chef, number: 1, kind: OrderKind.counter);
    final own = await _order(t, anna, number: 2);
    expect(_key('floor-plan'), findsOneWidget);

    for (final (key, text) in [
      ('plan-table-1', 'Tisch 1 gehört Chef.'),
      ('plan-rest-7', 'Tisch 7 gehört Chef.'),
      ('counter-tile-1', 'Theke 1 gehört Chef.'),
    ]) {
      await _tap(t, key);
      _noOrderOpen(t);
      _notYours(t, text);
      // Im Plan nennt der Vorlesetext den Chef.
      expect(t.getSemantics(_key(key)).label, contains('Chef'), reason: key);
    }

    // Annas eigener Tisch im Plan öffnet.
    await _tap(t, 'plan-table-2');
    _opened(t, own.id);
    await _tap(t, 'back-to-tables');
    _noOrderOpen(t);

    // Der Chef öffnet Theke 1 im Plan.
    await _login(t, '4711');
    await _tap(t, 'counter-tile-1');
    expect(_key('tables-screen'), findsNothing);
    expect(_key('tables-not-yours'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('own: "Küchenbon fehlt" zeigt auch fremde Bestellungen; '
      '"Drucken" geht, keine Bestellung öffnet sich', (t) async {
    final kitchen = FakeKitchenService();
    await _pump(t, extra: [kitchenServiceProvider.overrideWithValue(kitchen)]);
    await setUpPrinter(t);
    await setSettings(
      t,
      (s) => s.copyWith(
        kitchenMode: KitchenMode.receiptPrinter,
        rooms: beispielRoomsOhnePlan(),
      ),
    );
    final chef = await staffOf(t, '4711');
    // Tisch 20 steht im Gastgarten: im Lokal steht der Hinweis oben.
    final order = await _order(
      t,
      chef,
      number: 20,
      lines: const Cart.empty().add(teigtaschen),
      kitchenOn: true,
    );
    final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
    for (final s in await slips.forOrder(order.id)) {
      await slips.setState(s.id, KitchenSlipState.failed);
    }
    await t.pumpAndSettle();
    expect(_key('kitchen-missing-print'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('kitchen-missing'),
        matching: find.textContaining('Tisch 20'),
      ),
      findsOneWidget,
    );
    final before = kitchen.calls.length;

    await _tap(t, 'kitchen-missing-print');
    expect(kitchen.calls.length, before + 1);
    _noOrderOpen(t);
    expect(_key('tables-not-yours'), findsNothing);
    expect(
      [for (final s in await slips.forOrder(order.id)) s.state],
      [KitchenSlipState.printed],
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('own: "Tisch wechseln" bietet nur freie Tische an (kein Weg in '
      'einen fremden Tisch)', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef, number: 5);
    final own = await _order(t, anna, number: 3);
    await _tap(t, 'table-tile-3');
    _opened(t, own.id);
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsOneWidget);
    expect(_key('move-table-5'), findsNothing);
    expect(_key('move-table-3'), findsNothing);
    expect(_key('move-table-4'), findsOneWidget);
    await _tap(t, 'move-table-4');
    final moved = (await ordersOf(t).find(own.id))!;
    expect(moved.number, 4);
    expect(moved.ownerId, anna.id);
    expect(t.takeException(), isNull);
  });

  testWidgets('own: die zuständige Person gibt es nicht mehr: Anna öffnet '
      'den Tisch', (t) async {
    await _pump(t);
    // Berta (Mitarbeiterin) hat Tisch 5 offen; Anna darf ihn nicht öffnen.
    final berta = await containerOf(t)
        .read(staffRepositoryProvider)
        .create(name: 'Berta', pin: '2001', role: StaffRole.staff);
    final order = await _order(t, berta, number: 5);
    await _tap(t, 'table-tile-5');
    _noOrderOpen(t);
    _notYours(t, 'Tisch 5 gehört Berta.');

    // Die Verwaltung löscht Berta: jetzt öffnet Anna den Tisch und darf ihn
    // übergeben.
    final db = containerOf(t).read(databaseProvider);
    await (db.delete(db.staffRows)..where((r) => r.name.equals('Berta'))).go();
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    _opened(t, order.id);
    await _tap(t, 'order-more');
    expect(_key('order-more-hand-over'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('own: der Weg zurück in eine Bestellung prüft die Regel noch '
      'einmal: inzwischen gehört sie dem Chef, zurück zur Übersicht mit '
      'Hinweis', (t) async {
    await _pump(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    final order = await _order(t, anna, number: 5);
    await _tap(t, 'table-tile-5');
    _opened(t, order.id);
    // Ein Stück: "Zahlen" führt gleich zur Zahl-Ansicht.
    await _tap(t, 'pay-order');
    expect(_key('order-pay-back'), findsOneWidget);
    // Inzwischen geht der Tisch an den Chef (ein anderer Weg als die
    // Übersicht).
    await ordersOf(t).handOver(order.id, to: chef, by: chef);
    await t.pumpAndSettle();
    await _tap(t, 'order-pay-back');
    _noOrderOpen(t);
    _notYours(t, 'Tisch 5 gehört Chef.');
    expect(t.takeException(), isNull);
  });

  testWidgets('all: alles wie in 1.15.0', (t) async {
    await _pump(t, access: TableAccess.all);
    await setRooms(t, beispielRooms());
    final chef = await staffOf(t, '4711');
    final t1 = await _order(t, chef, number: 1);
    final t7 = await _order(t, chef, number: 7);
    final theke = await _order(t, chef, number: 1, kind: OrderKind.counter);
    for (final (key, order) in [
      ('plan-table-1', t1),
      ('plan-rest-7', t7),
      ('counter-tile-1', theke),
    ]) {
      await _tap(t, key);
      _opened(t, order.id);
      expect(_key('tables-not-yours'), findsNothing);
      await _tap(t, 'back-to-tables');
      _noOrderOpen(t);
    }
    // Ohne Plan: die Kachel.
    await setRooms(t, const []);
    await _tap(t, 'table-tile-1');
    _opened(t, t1.id);
    expect(_key('tables-not-yours'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
