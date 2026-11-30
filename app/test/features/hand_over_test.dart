// Stufe 4a, Task 4: "Tisch übergeben" an der Kassa (Spec 5.1 und 5.2): die
// Zeile unter "Mehr", das Blatt mit den Personen, "Rückgängig" und der Name
// der zuständigen Person auf der Kachel. Dazu der Satz im Protokoll.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/bons/order_log.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/orders/hand_over.dart';
import 'package:kassa/features/orders/hand_over_sheet.dart';
import 'package:kassa/features/orders/order_more_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

/// Restaurant mit zwölf Tischen; [pin] meldet an (Vorgabe der Chef).
Future<void> _pump(
  WidgetTester t, {
  String pin = '4711',
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpKassa(
    t,
    overrides: await memoryOverrides(
      clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
    ),
    size: size,
    textScale: textScale,
    brightness: brightness,
    pin: pin,
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
    ),
  );
}

/// Eine Bestellung von [staff] an [kind] [number] (Cola und Teigtaschen).
Future<Order> _order(
  WidgetTester t,
  Staff staff, {
  int number = 5,
  OrderKind kind = OrderKind.table,
}) async {
  final placed = await ordersOf(t).placeRound(
  orderId: 'bestellung-${kind.name}-$number',
  kind: kind,
  number: number,
  roundId: 'runde-${kind.name}-$number',
  lines: const Cart.empty().add(cola).add(teigtaschen),
  staff: staff,
  kitchenOn: false,
  kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
  return placed.order;
}

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Öffnet die Bestellung an der Kachel [tile] und tippt "Mehr".
Future<void> _more(WidgetTester t, String tile) async {
  await _tap(t, tile);
  await _tap(t, 'order-more');
}

int _handedCount(List<OrderEvent> events) =>
    events.where((e) => e.kind == OrderEventKind.handedOver).length;

void main() {
  testWidgets('"Mehr" zeigt "Tisch übergeben" unter "Tisch wechseln"; mit nur '
      'einer Person nicht', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    await _order(t, chef);
    await _more(t, 'table-tile-5');
    expect(_key('order-more-hand-over'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('order-more-hand-over'),
        matching: find.text('Tisch übergeben'),
      ),
      findsOneWidget,
    );
    expect(
      t.getTopLeft(_key('order-more-hand-over')).dy,
      greaterThan(t.getBottomLeft(_key('order-more-move')).dy),
    );
    expect(
      t.getSize(_key('order-more-hand-over')).height,
      greaterThanOrEqualTo(56),
    );

    // Anna bleibt als einzige Person: niemand, an wen man übergeben könnte.
    final db = containerOf(t).read(databaseProvider);
    await (db.delete(db.staffRows)..where((r) => r.name.equals('Anna'))).go();
    await _tap(t, 'order-more-back');
    await _tap(t, 'order-more');
    expect(_key('order-more-move'), findsOneWidget);
    expect(_key('order-more-hand-over'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Tipp auf Anna: Tisch 5 gehört Anna, die Übersicht steht, die '
      'Meldung nennt Tisch und Namen', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef);
    await _more(t, 'table-tile-5');
    await _tap(t, 'order-more-hand-over');
    expect(_key('hand-over-sheet'), findsOneWidget);
    // Ohne die zuständige Person (den Chef selbst); Anna steht da.
    expect(_key('hand-over-to-${chef.id}'), findsNothing);
    expect(_key('hand-over-to-${anna.id}'), findsOneWidget);

    await _tap(t, 'hand-over-to-${anna.id}');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('hand-over-sheet'), findsNothing);
    expect(find.text('Tisch 5 gehört jetzt Anna.'), findsOneWidget);
    expect(_key('hand-over-toast'), findsOneWidget);
    expect(_key('undo'), findsOneWidget);
    final order = (await ordersOf(t).find('bestellung-table-5'))!;
    expect(order.ownerId, anna.id);
    expect(order.ownerName, 'Anna');
    expect(t.takeException(), isNull);
  });

  testWidgets('"Zurück" im Blatt führt zu "Mehr", ohne etwas zu ändern', (
    t,
  ) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    await _order(t, chef);
    await _more(t, 'table-tile-5');
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-back');
    expect(_key('order-more-sheet'), findsOneWidget);
    expect(_key('hand-over-sheet'), findsNothing);
    final order = (await ordersOf(t).find('bestellung-table-5'))!;
    expect(order.ownerId, chef.id);
  });

  testWidgets('"Rückgängig": der Tisch gehört wieder dem Chef, im Protokoll '
      'stehen zwei Einträge', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef);
    await _more(t, 'table-tile-5');
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-to-${anna.id}');
    await _tap(t, 'undo');
    final order = (await ordersOf(t).find('bestellung-table-5'))!;
    expect(order.ownerId, chef.id);
    expect(order.ownerName, 'Chef');
    expect(_handedCount(await ordersOf(t).events(order.id)), 2);
    expect(_key('hand-over-toast'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('"Rückgängig", nachdem der Tisch weitergegeben wurde: er bleibt, '
      'wie er ist', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef);
    await _more(t, 'table-tile-5');
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-to-${anna.id}');
    // Inzwischen hat Anna den Tisch an sich weitergegeben.
    final ben = await containerOf(
      t,
    ).read(staffRepositoryProvider).create(
      name: 'Ben',
      pin: '3333',
      role: StaffRole.staff,
    );
    await ordersOf(t).handOver('bestellung-table-5', to: ben, by: anna);
    await _tap(t, 'undo');
    final order = (await ordersOf(t).find('bestellung-table-5'))!;
    expect(order.ownerId, ben.id);
    expect(_handedCount(await ordersOf(t).events(order.id)), 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('etwas in "Neu": nach dem Übergeben liegt es als Entwurf an der '
      'Bestellung', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef);
    await _tap(t, 'table-tile-5');
    await t.tap(_key('cat-${cola.categoryId}'));
    await t.pumpAndSettle();
    await t.tap(_key('item-${cola.id}'));
    await t.pumpAndSettle();
    await _tap(t, 'order-more');
    // "Neu" ist nicht leer: die Zeile geht trotzdem.
    expect(_key('order-more-hand-over'), findsOneWidget);
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-to-${anna.id}');
    final order = (await ordersOf(t).find('bestellung-table-5'))!;
    expect(order.ownerId, anna.id);
    expect(order.draft.isEmpty, isFalse);
    expect(order.draft.lines.single.item.id, cola.id);
    expect(t.takeException(), isNull);
  });

  testWidgets('gesperrte Bestellung: die Zeile ist abgeblendet mit '
      '"Kartenzahlung offen."', (t) async {
    final overrides = await memoryOverrides();
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    final chef = (await container
        .read(staffRepositoryProvider)
        .findByPin('4711'))!;
    final orders = container.read(orderRepositoryProvider);
    final placed = await orders.placeRound(
      orderId: 'gesperrt',
      kind: OrderKind.table,
      number: 3,
      roundId: 'r1',
      lines: const Cart.empty().add(cola),
      staff: chef,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await orders.lockForPayment(cart: billOf(placed.order), paymentId: 'z-1');
    final locked = (await orders.find('gesperrt'))!;
    expect(locked.isLocked, isTrue);

    await pumpApp(
      t,
      OrderMoreSheet(
        order: locked,
        interim: null,
        onInterim: () {},
        onMove: () {},
        onHandOver: () {},
        onBack: () {},
      ),
      overrides: [
        ...overrides,
        sessionProvider.overrideWith(() => _Session(chef)),
      ],
    );
    await t.pumpAndSettle();
    expect(_key('order-more-hand-over'), findsOneWidget);
    expect(find.text('Kartenzahlung offen.'), findsOneWidget);
    final button = t.widget<Opacity>(
      find
          .descendant(
            of: _key('order-more-hand-over'),
            matching: find.byType(Opacity),
          )
          .first,
    );
    expect(button.opacity, lessThan(1));
  });

  testWidgets('Theke: die Zeile heißt "Bestellung übergeben"', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef, number: 2, kind: OrderKind.counter);
    await _more(t, 'counter-tile-2');
    expect(
      find.descendant(
        of: _key('order-more-hand-over'),
        matching: find.text('Bestellung übergeben'),
      ),
      findsOneWidget,
    );
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-to-${anna.id}');
    expect(find.text('Theke 2 gehört jetzt Anna.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('die Kachel zeigt nach dem Übergeben den neuen Namen', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef);
    await t.pumpAndSettle();
    expect(
      find.descendant(of: _key('table-tile-5'), matching: find.text('Chef')),
      findsOneWidget,
    );
    await _more(t, 'table-tile-5');
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-to-${anna.id}');
    expect(
      find.descendant(of: _key('table-tile-5'), matching: find.text('Anna')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _key('table-tile-5'), matching: find.text('Chef')),
      findsNothing,
    );
  });

  testWidgets('zwölf Personen: die Liste rollt, jede Taste ist mindestens '
      '56 dp hoch', (t) async {
    await _pump(t, size: const Size(1024, 600), textScale: 1.3);
    final chef = await staffOf(t, '4711');
    await _order(t, chef);
    final staff = containerOf(t).read(staffRepositoryProvider);
    final ids = <String>[];
    for (var i = 0; i < 10; i++) {
      final s = await staff.create(
        name: 'Person ${String.fromCharCode(65 + i)}',
        pin: '${2000 + i}',
        role: StaffRole.staff,
      );
      ids.add(s.id);
    }
    await _more(t, 'table-tile-5');
    await _tap(t, 'order-more-hand-over');
    // Die Liste baut nur, was zu sehen ist: mehrere Tasten, nicht alle elf.
    final tiles = find.byWidgetPredicate(
      (w) {
        final key = w.key;
        return key is ValueKey<String> && key.value.startsWith('hand-over-to-');
      },
    );
    expect(tiles, findsAtLeastNWidgets(5));
    expect(tiles.evaluate().length, lessThan(11));
    for (final e in tiles.evaluate()) {
      final box = e.renderObject! as RenderBox;
      expect(box.size.height, greaterThanOrEqualTo(56));
    }
    final scrollable = find.descendant(
      of: _key('hand-over-sheet'),
      matching: find.byType(Scrollable),
    );
    expect(t.state<ScrollableState>(scrollable.first).position.maxScrollExtent,
        greaterThan(0));
    // Die letzte Taste ist erreichbar.
    final last = _key('hand-over-to-${ids.last}');
    await t.scrollUntilVisible(last, 100, scrollable: scrollable.first);
    await t.pumpAndSettle();
    await t.tap(last);
    await t.pumpAndSettle();
    final order = (await ordersOf(t).find('bestellung-table-5'))!;
    expect(order.ownerId, ids.last);
    expect(t.takeException(), isNull);
  });

  testWidgets('Chefs tragen "Chef" hinter dem Namen, nach Namen geordnet', (
    t,
  ) async {
    await _pump(t, pin: '1234');
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _order(t, anna);
    await _more(t, 'table-tile-5');
    await _tap(t, 'order-more-hand-over');
    expect(_key('hand-over-to-${chef.id}'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('hand-over-to-${chef.id}'),
        matching: find.text('Chef'),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('HandOverList ordnet nach Name und lässt eine Person aus', (
    t,
  ) async {
    Staff p(String id, String name, [StaffRole r = StaffRole.staff]) =>
        Staff(id: id, name: name, role: r);
    final picked = <String>[];
    await pumpApp(
      t,
      HandOverList(
        persons: [p('c', 'Clara'), p('a', 'anna'), p('b', 'Ben'), p('x', 'X')],
        leaveOut: 'x',
        onChoose: (s) => picked.add(s.id),
      ),
    );
    await t.pumpAndSettle();
    expect(_key('hand-over-to-x'), findsNothing);
    final order = [
      for (final id in ['a', 'b', 'c']) t.getTopLeft(_key('hand-over-to-$id')).dy,
    ];
    expect(order, [...order]..sort());
    await t.tap(_key('hand-over-to-b'));
    expect(picked, ['b']);
  });

  testWidgets('scheitert die Übergabe (gesperrt): das Blatt zeigt den Hinweis, '
      'die Bestellung bleibt', (t) async {
    final overrides = await memoryOverrides();
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    final staff = container.read(staffRepositoryProvider);
    final chef = (await staff.findByPin('4711'))!;
    final anna = (await staff.findByPin('1234'))!;
    final orders = container.read(orderRepositoryProvider);
    final placed = await orders.placeRound(
      orderId: 'o1',
      kind: OrderKind.table,
      number: 3,
      roundId: 'r1',
      lines: const Cart.empty().add(cola),
      staff: chef,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await orders.lockForPayment(cart: billOf(placed.order), paymentId: 'z-1');
    final done = await handOverOrder(
      orders: orders,
      cart: container.read(cartProvider.notifier),
      orderId: 'o1',
      to: anna,
      by: chef,
    );
    expect(done, isNull);
    expect((await orders.find('o1'))!.ownerId, chef.id);

    await pumpApp(
      t,
      HandOverSheet(
        title: 'Tisch übergeben',
        persons: [chef, anna],
        leaveOut: chef.id,
        onChoose: (_) {},
        onBack: () {},
        failed: true,
      ),
      overrides: overrides,
    );
    await t.pumpAndSettle();
    expect(_key('hand-over-failed'), findsOneWidget);
    expect(
      find.text('Das ging nicht. Bitte noch einmal ansehen.'),
      findsOneWidget,
    );
    expect(_key('hand-over-to-${anna.id}'), findsOneWidget);
  });

  group('Protokoll', () {
    OrderLogEntry entry(Map<String, dynamic> details) => OrderLogEntry(
      seq: 3,
      at: DateTime(2026, 11, 17, 18, 50),
      staffName: 'Chef',
      kind: OrderEventKind.handedOver,
      details: details,
    );

    Future<String?> sentence(
      WidgetTester t,
      Map<String, dynamic> details,
    ) async {
      String? result;
      await pumpApp(
        t,
        Builder(
          builder: (context) {
            result = orderLogSentence(context, entry(details), const {});
            return const SizedBox.shrink();
          },
        ),
        overrides: await memoryOverrides(),
      );
      return result;
    }

    testWidgets('"Übergeben von Chef an Anna"', (t) async {
      expect(
        await sentence(t, {
          'fromId': 'a',
          'fromName': 'Chef',
          'toId': 'b',
          'toName': 'Anna',
        }),
        'Übergeben von Chef an Anna',
      );
    });

    testWidgets('ohne Namen: keine Zeile aus Raten', (t) async {
      expect(await sentence(t, {'fromName': 'Chef'}), isNull);
      expect(await sentence(t, {'toName': 'Anna'}), isNull);
      expect(await sentence(t, {'fromName': 1, 'toName': 'Anna'}), isNull);
    });
  });
}

class _Session extends SessionController {
  _Session(this._staff);

  final Staff _staff;

  @override
  Staff? build() => _staff;
}
