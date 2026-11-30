// Die Kassa hält Schritt (Stufe 4b-1, Task 3, Spec 5.4): Eine Bestellung ist
// an der Kassa offen, und ein zweiter Schreiber ändert sie. Hier ist er ein
// direkter Aufruf von OrderRepository, so wie ihn der CommandRunner für ein
// Handgerät macht.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart' show TableTakenException;
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show queryRows;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

/// Restaurant mit 12 Tischen, Küchenbon am Bondrucker; Getränke gehen nicht
/// in die Küche. Anna ist angemeldet.
Future<FakeKitchenService> _pump(WidgetTester t) async {
  final kitchen = FakeKitchenService();
  await pumpRestaurant(
    t,
    extra: [kitchenServiceProvider.overrideWithValue(kitchen)],
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
    ),
  );
  return kitchen;
}

Finder _key(String key) => find.byKey(Key(key));

Finder _tile(int n) => _key('table-tile-$n');

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _openTable(WidgetTester t, int n) async {
  await t.tap(_tile(n));
  await t.pumpAndSettle();
}

Future<int> _count(WidgetTester t, String table) async =>
    (await queryRows(t, 'SELECT COUNT(*) AS c FROM $table')).single['c'] as int;

/// Die Bestellung, an deren Entwurf der Bon gerade steht.
OrderDraftTarget _target(WidgetTester t) =>
    containerOf(t).read(cartTargetProvider) as OrderDraftTarget;

/// Eine Runde von außen (wie ein Handgerät): Huhn Bowl XXL mit Nudeln.
Future<({Order order, int round, KitchenSlip? slip})> _remoteRound(
  WidgetTester t, {
  required String orderId,
  required int number,
  required Staff staff,
  String roundId = 'hand-r1',
}) => ordersOf(t).placeRemoteRound(
  orderId: orderId,
  kind: OrderKind.table,
  number: number,
  roundId: roundId,
  lines: const Cart.empty().add(huhnBowl, options: [xxl, nudeln]),
  staff: staff,
  kitchenOn: true,
  kitchenSkipCategories: {cola.categoryId},
);

/// Tisch 5 mit einer Runde (2 × Cola, Huhn Bowl), von Anna an der Kassa.
Future<Order> _round1(WidgetTester t) async {
  final placed = await ordersOf(t).placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r1',
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: await staffOf(t),
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(tisch5Id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  await t.pumpAndSettle();
  return placed.order;
}

/// Storniert von außen jede offene Zeile, eine nach der anderen (so wie der
/// CommandRunner einen Auftrag "Stornieren" je Zeile ausführt).
Future<void> _cancelAllFromOutside(WidgetTester t, String orderId) async {
  final orders = ordersOf(t);
  final chef = await staffOf(t, '4711');
  for (final l in (await orders.find(orderId))!.openLines) {
    await orders.cancel(
      orderId,
      lineId: l.id,
      quantity: l.openQuantity,
      reason: CancelReason.guestDeclined,
      staff: chef,
      kitchenOn: false,
    );
  }
}

/// Ein echter [CommandRunner] auf der Datenbank der laufenden Kassa (Drucke
/// gehen ins Leere), wie ihn die Kassa für ein Handgerät hat.
CommandRunner _runner(WidgetTester t) {
  final c = containerOf(t);
  return CommandRunner(
    db: c.read(databaseProvider),
    orders: c.read(orderRepositoryProvider),
    settings: c.read(settingsRepositoryProvider),
    catalog: c.read(catalogRepositoryProvider),
    soldOut: c.read(soldOutRepositoryProvider),
    staff: c.read(staffRepositoryProvider),
    slips: c.read(kitchenSlipRepositoryProvider),
    handhelds: c.read(handheldRepositoryProvider),
    clock: c.read(clockProvider),
    menuStamp: (_) => 'karte-1',
    printKitchen: (_, _) {},
    printSlip: (_) {},
    printInterim: (_, _, _) {},
  );
}

/// Wählt die Kategorie der Teigtaschen, ohne sie zu tippen.
Future<void> _showTeigtaschen(WidgetTester t) async {
  await t.tap(_key('cat-${teigtaschen.categoryId}'));
  await t.pumpAndSettle();
}

/// Die offenen Bestellungen an Tisch [n].
Future<List<Map<String, Object?>>> _openAt(WidgetTester t, int n) => queryRows(
  t,
  "SELECT id, owner_name FROM orders WHERE kind = 'table' AND number = $n "
  "AND state = 'open'",
);

void main() {
  testWidgets('Tisch 5 ist an der Kassa offen, zwei Zeilen unter "Neu": eine '
      'Runde von außen (placeRemoteRound) steht nach einem Pump unter '
      '"Bestellt"; "Neu" hat weiter zwei Zeilen, am Bildschirm und in der '
      'Datenbank; "Bestellen" an der Kassa macht daraus die nächste Runde', (
    t,
  ) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    final orderId = _target(t).orderId;
    expect((await ordersOf(t).find(orderId))!.draft.lines, hasLength(2));

    await _remoteRound(
      t,
      orderId: orderId,
      number: 5,
      staff: await staffOf(t, '4711'),
    );
    await t.pump();
    await t.pumpAndSettle();

    expect(_in(_key('ordered-lines'), 'Huhn Bowl'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Cola 0,33 l'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    expect(cartOf(t).lines, hasLength(2));
    final stored = (await ordersOf(t).find(orderId))!;
    expect(stored.draft.lines, hasLength(2));
    expect(stored.rounds, hasLength(1));

    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    final order = (await ordersOf(t).find(orderId))!;
    expect(order.rounds.map((r) => r.number), [1, 2]);
    expect(
      [for (final l in order.rounds.last.lines) l.snapshot.name],
      ['Cola 0,33 l', 'Teigtaschen'],
    );
    expect(order.draft.isEmpty, isTrue);
    expect(await _count(t, 'orders'), 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('freier Tisch 5 ist an der Kassa offen, noch nichts unter "Neu": '
      'von außen entsteht die Bestellung an Tisch 5. Der erste Artikel an der '
      'Kassa liegt unter "Neu" dieser Bestellung (eine Bestellung am Tisch, '
      'nicht zwei)', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    expect(textOf(t, const Key('order-header')), 'Tisch 5');

    await _remoteRound(
      t,
      orderId: 'hand-tisch-5',
      number: 5,
      staff: await staffOf(t, '4711'),
    );
    await t.pump();
    await t.pumpAndSettle();

    expect(_key('order-header'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 5');
    expect(_in(_key('ordered-lines'), 'Huhn Bowl'), findsOneWidget);
    expect(_target(t).orderId, 'hand-tisch-5');

    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    final order = (await ordersOf(t).find('hand-tisch-5'))!;
    expect([for (final l in order.draft.lines) l.item.id], ['teigtaschen']);
    expect(await _count(t, 'orders'), 1);

    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    final placed = (await ordersOf(t).find('hand-tisch-5'))!;
    expect(placed.rounds.map((r) => r.number), [1, 2]);
    expect(await _count(t, 'orders'), 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('dasselbe mit "Nur wer zuständig ist" und Anna an der Kassa, '
      'Chef von außen: Die Kassa geht zur Übersicht mit "Tisch 5 gehört '
      'Chef.", nichts ist geschrieben', (t) async {
    await _pump(t);
    await setSettings(t, (s) => s.copyWith(tableAccess: TableAccess.own));
    await _openTable(t, 5);
    expect(_key('order-header'), findsOneWidget);

    await _remoteRound(
      t,
      orderId: 'hand-tisch-5',
      number: 5,
      staff: await staffOf(t, '4711'),
    );
    final before = [
      for (final table in ['orders', 'order_lines', 'order_events'])
        await _count(t, table),
    ];
    await t.pump();
    await t.pumpAndSettle();

    expect(_key('tables-screen'), findsOneWidget);
    expect(find.text('Tisch 5 gehört Chef.'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect([
      for (final table in ['orders', 'order_lines', 'order_events'])
        await _count(t, table),
    ], before);
    final order = (await ordersOf(t).find('hand-tisch-5'))!;
    expect(order.draft.isEmpty, isTrue);
    expect(order.ownerName, 'Chef');
    expect(t.takeException(), isNull);
  });

  testWidgets('die offene Bestellung wird von außen an Tisch 7 verschoben: '
      'Kopf und Ziel von "Zurück" zeigen Tisch 7, "Bestellen" speichert an '
      'Tisch 7', (t) async {
    await _pump(t);
    await _round1(t);
    await _openTable(t, 5);
    expect(textOf(t, const Key('order-header')), 'Tisch 5');

    await ordersOf(t).moveToTable(
      tisch5Id,
      7,
      staff: await staffOf(t, '4711'),
      kitchenOn: false,
    );
    await t.pump();
    await t.pumpAndSettle();

    expect(textOf(t, const Key('order-header')), 'Tisch 7');
    // Der Bon schreibt an die Bestellung an Tisch 7.
    final target = _target(t);
    expect(target.orderId, tisch5Id);
    expect((target.kind, target.number), (OrderKind.table, 7));

    // "Zahlen", "Alles", dann "Zurück": die Zahl-Ansicht und der Weg zurück
    // tragen Tisch 7.
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    expect(textOf(t, const Key('order-pay-header')), 'Tisch 7');
    await _tap(t, 'order-pay-back');
    expect(textOf(t, const Key('order-header')), 'Tisch 7');
    expect(_target(t).number, 7);

    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    final order = (await ordersOf(t).find(tisch5Id))!;
    expect((order.kind, order.number), (OrderKind.table, 7));
    expect(order.rounds.map((r) => r.number), [1, 2]);
    expect(await _count(t, 'orders'), 1);
    expect(_in(_tile(7), '24,70 €'), findsOneWidget);
    expect(_in(_tile(5), '24,70 €'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('von außen wird alles Offene storniert, "Neu" ist leer: Die '
      'Kassa verlässt die Bestellung wie nach dem letzten Gang; mit Zeilen '
      'unter "Neu" bleibt sie offen', (t) async {
    await _pump(t);
    await _round1(t);
    await _openTable(t, 5);
    expect(_key('order-header'), findsOneWidget);

    await _cancelAllFromOutside(t, tisch5Id);
    await t.pump();
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.closed);

    // Tisch 6 mit Teigtaschen unter "Neu": sie bleibt offen.
    await tableOrder(ordersOf(t), number: 6, staff: await staffOf(t));
    await t.pumpAndSettle();
    await _openTable(t, 6);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _cancelAllFromOutside(t, 'bestellung-tisch-6');
    await t.pump();
    await t.pumpAndSettle();
    expect(_key('order-header'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 6');
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    final six = (await ordersOf(t).find('bestellung-tisch-6'))!;
    expect(six.state, OrderState.open);
    expect(six.hasOpen, isFalse);
    expect([for (final l in six.draft.lines) l.item.id], ['teigtaschen']);
    expect(t.takeException(), isNull);
  });

  testWidgets('das Blatt "Stornieren" ist offen, die Zeile wird von außen '
      'storniert: "Stornieren" zeigt den vorhandenen Hinweis und storniert '
      'nicht doppelt', (t) async {
    await _pump(t);
    final order = await _round1(t);
    await _openTable(t, 5);
    final bowl = lineOfItem(order, 'huhn-bowl');
    await _tap(t, 'ordered-line-${bowl.id}');
    expect(_key('cancel-sheet'), findsOneWidget);
    await _tap(t, 'cancel-reason-${CancelReason.wrongEntry.name}');

    // Von außen, bevor die Kassa ein neues Bild zeigt.
    await ordersOf(t).cancel(
      tisch5Id,
      lineId: bowl.id,
      quantity: 1,
      reason: CancelReason.guestDeclined,
      staff: await staffOf(t, '4711'),
      kitchenOn: false,
    );
    await t.tap(_key('cancel-confirm'));
    await t.pumpAndSettle();

    expect(_key('cancel-failed'), findsOneWidget);
    final now = (await ordersOf(t).find(tisch5Id))!;
    expect(lineOfItem(now, 'huhn-bowl').cancelledQuantity, 1);
    expect(
      [
        for (final e in await ordersOf(t).events(tisch5Id))
          if (e.kind == OrderEventKind.lineCancelled) e,
      ],
      hasLength(1),
    );
    // Die Bestellung bleibt offen am Bildschirm (die Colas sind offen).
    expect(_key('order-header'), findsOneWidget);
    expect(_key('cancel-sheet'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('von außen übergeben an eine andere Person, während die '
      'Bestellung offen ist: Die Kassa bleibt in der Bestellung', (t) async {
    await _pump(t);
    await _round1(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();

    final chef = await staffOf(t, '4711');
    await ordersOf(t).handOver(tisch5Id, to: chef, by: chef);
    await t.pump();
    await t.pumpAndSettle();

    expect(_key('order-header'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    expect(_target(t).orderId, tisch5Id);
    expect((await ordersOf(t).find(tisch5Id))!.ownerName, 'Chef');
    expect(t.takeException(), isNull);
  });

  testWidgets('ein Küchenbon von außen scheitert: Kachel und Zeile '
      '"Küchenbon fehlt" stehen an der Kassa, "Drucken" druckt ihn', (t) async {
    final kitchen = await _pump(t);
    await _round1(t);
    await _openTable(t, 5);
    expect(_key('kitchen-missing'), findsNothing);

    kitchen.next = const PrintOutcome.failed(PrintProblem.unreachable);
    final placed = await _remoteRound(
      t,
      orderId: tisch5Id,
      number: 5,
      staff: await staffOf(t, '4711'),
    );
    // Die Kassa druckt den Küchenbon des Handgeräts im Hintergrund.
    final slip = placed.slip!;
    await containerOf(
      t,
    ).read(orderKitchenProvider).printEvent(slip.orderId, slip.eventSeq);
    await t.pump();
    await t.pumpAndSettle();

    expect(_key('kitchen-missing'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsOneWidget);

    await _openTable(t, 5);
    expect(_key('kitchen-missing'), findsOneWidget);
    kitchen.next = const PrintOutcome.ok();
    await _tap(t, 'kitchen-missing-print');
    expect(_key('kitchen-missing'), findsNothing);
    final slips = await containerOf(
      t,
    ).read(kitchenSlipRepositoryProvider).forOrder(tisch5Id);
    expect([for (final s in slips) s.state], everyElement(isNot(KitchenSlipState.failed)));
    expect(t.takeException(), isNull);
  });

  testWidgets('Nachbesserung: freier Tisch 5 offen, von außen entsteht die '
      'Bestellung, ein Tipp auf einen Artikel kommt vor dem nächsten Bild: '
      'eine Bestellung an Tisch 5, die Zeile einmal unter "Neu"', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await _showTeigtaschen(t);

    await _remoteRound(
      t,
      orderId: 'hand-tisch-5',
      number: 5,
      staff: await staffOf(t, '4711'),
    );
    await t.tap(_key('item-teigtaschen'));
    await t.pump();
    await t.pumpAndSettle();

    expect(await _openAt(t, 5), [
      {'id': 'hand-tisch-5', 'owner_name': 'Chef'},
    ]);
    expect(await _count(t, 'orders'), 1);
    expect(_key('order-header'), findsOneWidget);
    expect(_target(t).orderId, 'hand-tisch-5');
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    expect([for (final l in cartOf(t).lines) l.item.id], ['teigtaschen']);
    final order = (await ordersOf(t).find('hand-tisch-5'))!;
    expect([for (final l in order.draft.lines) l.item.id], ['teigtaschen']);
    expect(order.draft.lines.single.quantity, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('Nachbesserung: der Tipp kommt zuerst und ist gespeichert (eine '
      'Bestellung nur mit Entwurf an Tisch 5), dann bestellt ein Handgerät '
      'an Tisch 5: Der Runner legt die Runde in diese Bestellung; eine '
      'Bestellung, die Zeile einmal unter "Neu"', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    final mine = _target(t).orderId;
    expect(await _openAt(t, 5), hasLength(1));
    // Eine zweite Bestellung an Tisch 5 lässt die Datenbank nicht zu.
    await expectLater(
      _remoteRound(
        t,
        orderId: 'hand-tisch-5',
        number: 5,
        staff: await staffOf(t, '4711'),
      ),
      throwsA(isA<TableTakenException>()),
    );

    final answer = await _runner(t).run(
      'hand-1',
      PlaceRound(
        place: const RemotePlace.table(5),
        lines: [
          RemoteLine(
            lineId: 'l1',
            itemId: 'huhn-bowl',
            quantity: 1,
            optionIds: [xxl.id, nudeln.id],
          ),
        ],
        menuStamp: 'karte-1',
      ),
      handheldId: 'h1',
      staff: await staffOf(t, '4711'),
    );
    expect(answer.ok, isTrue, reason: '${answer.refusal}');
    expect(answer.data['orderId'], mine);
    await t.pump();
    await t.pumpAndSettle();

    final open = await _openAt(t, 5);
    expect(open, hasLength(1));
    expect(open.single['id'], mine);
    expect(await _count(t, 'orders'), 1);
    final order = (await ordersOf(t).find(mine))!;
    expect(order.rounds, hasLength(1));
    expect(order.rounds.single.lines.single.snapshot.name, 'Huhn Bowl');
    expect([for (final l in order.draft.lines) l.item.id], ['teigtaschen']);
    expect(order.draft.lines.single.quantity, 1);
    expect(_target(t).orderId, mine);
    expect(_in(_key('ordered-lines'), 'Huhn Bowl'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Nachbesserung: "Nur wer zuständig ist", Anna an der Kassa, Chef '
      'von außen, Annas Tipp kommt vor dem nächsten Bild: Übersicht mit '
      '"Tisch 5 gehört Chef.", eine Bestellung an Tisch 5, sie gehört dem '
      'Chef und hat nichts von Anna unter "Neu"', (t) async {
    await _pump(t);
    await setSettings(t, (s) => s.copyWith(tableAccess: TableAccess.own));
    await _openTable(t, 5);
    await _showTeigtaschen(t);

    await _remoteRound(
      t,
      orderId: 'hand-tisch-5',
      number: 5,
      staff: await staffOf(t, '4711'),
    );
    await t.tap(_key('item-teigtaschen'));
    await t.pump();
    await t.pumpAndSettle();

    expect(_key('tables-screen'), findsOneWidget);
    expect(find.text('Tisch 5 gehört Chef.'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(await _openAt(t, 5), [
      {'id': 'hand-tisch-5', 'owner_name': 'Chef'},
    ]);
    expect(await _count(t, 'orders'), 1);
    final order = (await ordersOf(t).find('hand-tisch-5'))!;
    expect(order.draft.isEmpty, isTrue);
    expect(t.takeException(), isNull);
  });
}
