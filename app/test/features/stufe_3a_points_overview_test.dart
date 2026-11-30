// Stufe 3a, Task 12: die Punkte 6, 7, 12 und 16 aus Spec 5.5. Der Hinweis
// "Küchenbon fehlt" in der Übersicht (eine Zeile je Zettel, nie doppelt),
// der Imbiss mit offener Bestellung und der Satz "Tisch 2 ist erledigt.".

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kassa_screen.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/l10n/generated/l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show queryRows, setUpPrinter;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';
import '../support/station_rig.dart';
import '../support/stations.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant mit 12 Tischen oder (mit [restaurant] falsch) Imbiss, Drucker
/// eingerichtet, Küchenbon am Bondrucker, Uhr 17.11.2026 18:42.
Future<FakeKitchenService> _pump(
  WidgetTester t, {
  bool restaurant = true,
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  List<Override> extra = const [],
}) async {
  final kitchen = FakeKitchenService();
  final overrides = [kitchenServiceProvider.overrideWithValue(kitchen), ...extra];
  if (restaurant) {
    await pumpRestaurant(t, size: size, brightness: brightness, extra: overrides);
  } else {
    await pumpKassa(
      t,
      size: size,
      brightness: brightness,
      overrides: [
        ...await memoryOverrides(
          clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
        ),
        ...overrides,
      ],
    );
  }
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      kitchenMode: KitchenMode.receiptPrinter,
      registerKind: restaurant ? RegisterKind.restaurant : RegisterKind.imbiss,
    ),
  );
  return kitchen;
}

/// Bezahlt bar von [order] je Artikel in [units] so viele Stück (ohne: alles
/// Offene).
Future<Receipt> _pay(
  WidgetTester t,
  Order order, [
  Map<String, int>? units,
]) async {
  final bill = billOf(order, units);
  final r = await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-${order.id}-${bill.totalCents}-${units?.keys.join()}',
        cart: bill,
        givenCents: bill.totalCents,
        staff: await staffOf(t),
      );
  await t.pumpAndSettle();
  return r;
}

Future<void> _failAllSlips(WidgetTester t, String orderId) async {
  final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await repo.forOrder(orderId)) {
    await repo.setState(s.id, KitchenSlipState.failed);
  }
  await t.pumpAndSettle();
}

/// Tisch [number] (Cola und Teigtaschen), ganz bezahlt: zu Ende. Alle Zettel
/// sind gescheitert.
Future<void> _endedWithMissingSlips(WidgetTester t, int number) async {
  final order = await tableOrder(ordersOf(t), number: number);
  await _failAllSlips(t, order.id);
  await _pay(t, order);
  expect((await ordersOf(t).find(order.id))!.state, OrderState.closed);
}

/// Tisch 5 (Cola, Teigtaschen) mit gedruckten Zetteln, Cola bezahlt und der
/// Bon storniert: die Zeilen stehen wieder offen.
Future<Order> _reopenedTable5(WidgetTester t) async {
  final staff = await staffOf(t);
  final order = await tableOrder(ordersOf(t), number: 5, staff: staff);
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(order.id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  final bon = await _pay(t, order, {'cola': 1});
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .voidReceipt(bon.id, staff: staff);
  await t.pumpAndSettle();
  final again = (await ordersOf(t).find(order.id))!;
  expect(again.state, OrderState.open);
  expect(again.hasOpen, isTrue);
  return again;
}

/// Eine Bestellungsverwaltung, deren Abfragen ein Test aufhält.
class _GatedOrders extends OrderRepository {
  _GatedOrders(super.db, super.clock, super.days);

  /// Solange gesetzt, wartet [find] darauf.
  Completer<void>? findGate;

  /// Solange gesetzt, kommt das Ergebnis von [callCourse] erst danach (die
  /// Datenbank hat da schon geschrieben und gemeldet).
  Completer<void>? callGate;

  @override
  Future<Order?> find(String orderId) async {
    final gate = findGate;
    if (gate != null) await gate.future;
    return super.find(orderId);
  }

  @override
  Future<({Order order, int course, KitchenSlip? slip})> callCourse(
    String orderId, {
    required Staff staff,
    required bool kitchenOn,
  }) async {
    final result = await super.callCourse(
      orderId,
      staff: staff,
      kitchenOn: kitchenOn,
    );
    final gate = callGate;
    if (gate != null) await gate.future;
    return result;
  }
}

Override _gated(void Function(_GatedOrders) take) =>
    orderRepositoryProvider.overrideWith((ref) {
      final orders = _GatedOrders(
        ref.watch(databaseProvider),
        ref.watch(clockProvider),
        ref.watch(dayRepositoryProvider),
      );
      take(orders);
      return orders;
    });

void _expectNoOverflow(WidgetTester t) {
  expect(t.takeException(), isNull);
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.overflow == TextOverflow.ellipsis) continue;
    expect(
      box.didExceedMaxLines,
      isFalse,
      reason: '"${box.text.toPlainText()}" ist abgeschnitten',
    );
  }
}

void main() {
  testWidgets('6: 1024 x 600, ein fehlender Zettel: alle zwölf Tische ohne '
      'Rollen sichtbar; "Drucken" und "Ausblenden" mindestens 48 dp', (t) async {
    await _pump(t, size: const Size(1024, 600));
    await _endedWithMissingSlips(t, 3);
    expect(_key('kitchen-missing'), findsOneWidget);
    for (var n = 1; n <= 12; n++) {
      final rect = t.getRect(_key('table-tile-$n'));
      expect(rect.bottom, lessThanOrEqualTo(600), reason: 'Tisch $n unten');
      expect(_key('table-tile-$n').hitTestable(), findsOneWidget);
    }
    for (final k in ['kitchen-missing-print', 'kitchen-missing-hide']) {
      final size = t.getSize(_key(k));
      expect(size.height, greaterThanOrEqualTo(48), reason: '$k Höhe');
      expect(size.width, greaterThanOrEqualTo(48), reason: '$k Breite');
    }
    _expectNoOverflow(t);
  });

  testWidgets('6: zwei fehlende Zettel an zwei Stationen: zwei Zeilen mit '
      '"Bar" und "Küche"', (t) async {
    final rig = StationRig(mode: KitchenMode.receiptPrinter);
    await pumpRestaurant(t, extra: rig.overrides);
    await setSettings(t, rig.settings);
    await _endedWithMissingSlips(t, 5);
    expect(_key('kitchen-missing'), findsNWidgets(2));
    final bar = find.ancestor(
      of: find.textContaining('Station Bar'),
      matching: _key('kitchen-missing'),
    );
    final kitchen = find.ancestor(
      of: find.textContaining('Station Küche'),
      matching: _key('kitchen-missing'),
    );
    expect(bar, findsOneWidget);
    expect(kitchen, findsOneWidget);
    for (final row in [bar, kitchen]) {
      expect(_in(row, 'Drucken'), findsOneWidget);
      expect(_in(row, 'Ausblenden'), findsOneWidget);
      expect(find.descendant(of: row, matching: find.textContaining('Tisch 5')),
          findsOneWidget);
    }
    // "Drucken" druckt genau den Zettel dieser Zeile.
    final before = rig.rendered.length;
    await t.tap(
      find.descendant(of: bar, matching: _key('kitchen-missing-print')),
    );
    await t.pumpAndSettle();
    expect(rig.rendered.length, before + 1);
    expect(rig.rendered.last.title, 'BAR');
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(find.textContaining('Station Küche'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('7: während watchOpen lädt, steht der Hinweis genau einmal im '
      'Baum', (t) async {
    final open = StreamController<List<OrderSummary>>();
    addTearDown(open.close);
    await _pump(
      t,
      extra: [openOrdersProvider.overrideWith((ref) => open.stream)],
    );
    final order = await tableOrder(ordersOf(t), number: 5);
    await _failAllSlips(t, order.id);
    int count() =>
        _key('kitchen-missing').evaluate().length +
        _in(_key('table-tile-5'), 'Küchenbon fehlt').evaluate().length;

    // Die offenen Bestellungen laden noch: Tisch 5 kann noch offen sein, der
    // Hinweis oben steht nicht für ihn da.
    await t.pump();
    expect(_key('kitchen-missing'), findsNothing);
    expect(count(), lessThanOrEqualTo(1));

    open.add(await ordersOf(t).watchOpen().first);
    await t.pumpAndSettle();
    expect(_key('kitchen-missing'), findsNothing);
    expect(_in(_key('table-tile-5'), 'Küchenbon fehlt'), findsOneWidget);
    expect(count(), 1);
  });

  testWidgets('12: Imbiss, Bon aus Bestellung storniert: Hinweis "1 '
      'Bestellung ist offen"; "Öffnen" zeigt nur diese Kachel, keinen freien '
      'Tisch, kein "Neue Bestellung Theke"', (t) async {
    await _pump(t, restaurant: false);
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(_key('open-orders-notice'), findsNothing);
    await _reopenedTable5(t);
    expect(_key('open-orders-notice'), findsOneWidget);
    expect(
      _in(_key('open-orders-notice'), '1 Bestellung ist offen'),
      findsOneWidget,
    );
    expect(_in(_key('open-orders-open'), 'Öffnen'), findsOneWidget);
    expect(t.getSize(_key('open-orders-open')).height, greaterThanOrEqualTo(48));
    // Der Hinweis steht über dem Bon.
    expect(
      t.getRect(_key('open-orders-notice')).bottom,
      lessThanOrEqualTo(t.getRect(_key('cart-total')).top),
    );

    await _tap(t, 'open-orders-open');
    expect(_key('open-orders-screen'), findsOneWidget);
    expect(_key('table-tile-5'), findsOneWidget);
    expect(_in(_key('table-tile-5'), 'Tisch 5'), findsOneWidget);
    for (var n = 1; n <= 12; n++) {
      if (n != 5) expect(_key('table-tile-$n'), findsNothing, reason: '$n');
    }
    expect(_key('new-counter-order'), findsNothing);
    expect(_key('instant-sale'), findsNothing);
    expect(t.getSize(_key('open-orders-back')).height, greaterThanOrEqualTo(48));
    expect(_in(_key('open-orders-back'), 'Zurück zur Kassa'), findsOneWidget);

    await _tap(t, 'open-orders-back');
    expect(_key('open-orders-screen'), findsNothing);
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(_key('open-orders-notice'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('12: in der Bestellung nachbonieren, stornieren, zahlen; '
      'danach zurück beim Bon des Imbiss, Hinweis weg', (t) async {
    await _pump(t, restaurant: false);
    final order = await _reopenedTable5(t);
    await _tap(t, 'open-orders-open');
    await _tap(t, 'table-tile-5');
    expect(_key('order-header'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 5');

    // Nachbonieren: eine Cola mehr.
    await tapItem(t, 'cola');
    await _tap(t, 'place-order');
    final placed = (await ordersOf(t).find(order.id))!;
    int colas(Order o) => o.lines
        .where((l) => l.snapshot.itemId == 'cola')
        .fold(0, (sum, l) => sum + l.openQuantity);
    expect(colas(placed), 2);
    expect(_key('order-header'), findsNothing);
    expect(_key('open-orders-screen'), findsOneWidget);

    // Stornieren: die erste Cola.
    await _tap(t, 'table-tile-5');
    await t.tap(_key('ordered-line-${lineOfItem(placed, 'cola').id}'));
    await t.pumpAndSettle();
    expect(_key('cancel-sheet'), findsOneWidget);
    await _tap(t, 'cancel-reason-soldOut');
    await _tap(t, 'cancel-confirm');
    expect(colas((await ordersOf(t).find(order.id))!), 1);

    // Zahlen: alles Offene.
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'order-done');

    expect((await ordersOf(t).find(order.id))!.state, OrderState.closed);
    expect(_key('open-orders-screen'), findsNothing);
    expect(_key('open-orders-notice'), findsNothing);
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(_key('cart-total'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('12: Imbiss ohne offene Bestellung: kein Hinweis', (t) async {
    await _pump(t, restaurant: false);
    expect(_key('open-orders-notice'), findsNothing);
    expect(_key('open-orders-open'), findsNothing);
    // Eine ganz bezahlte Bestellung ist nicht offen.
    final order = await tableOrder(ordersOf(t), number: 4);
    await _pay(t, order);
    expect(_key('open-orders-notice'), findsNothing);
  });

  testWidgets('12: Imbiss, wieder geöffnete Bestellung mit wartendem Gang: '
      '"2. Gang abrufen" steht da und geht', (t) async {
    await _pump(t, restaurant: false);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    final order = await placeWithCourses(
      ordersOf(t),
      staff: await staffOf(t),
    );
    await t.pumpAndSettle();
    expect(_in(_key('open-orders-notice'), '1 Bestellung ist offen'), findsOne);
    await _tap(t, 'open-orders-open');
    await _tap(t, 'table-tile-5');
    expect(_in(_key('call-course'), '2. Gang abrufen'), findsOneWidget);
    await _tap(t, 'call-course');
    expect(_key('call-course'), findsNothing);
    expect(
      await queryRows(
        t,
        "SELECT COUNT(*) AS c FROM order_events WHERE kind = 'course_called' "
        "AND order_id = '${order.id}'",
      ),
      [
        {'c': 1},
      ],
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('12: im Imbiss lässt sich über keinen Weg eine neue Bestellung '
      'beginnen', (t) async {
    await _pump(t, restaurant: false);
    await _reopenedTable5(t);
    await _tap(t, 'open-orders-open');
    expect(_key('new-counter-order'), findsNothing);
    for (var n = 1; n <= 12; n++) {
      if (n != 5) expect(_key('table-tile-$n'), findsNothing);
    }
    await _tap(t, 'open-orders-back');

    // Auch der Bon selbst beginnt keine: Eine Bestellung, die es nicht gibt,
    // öffnet nichts; eine, die es gibt, geht auf.
    final cart = containerOf(t).read(cartProvider.notifier);
    cart.editOrder(
      orderId: 'neu-tisch-7',
      kind: OrderKind.table,
      number: 7,
      draft: const Cart.empty().add(cola),
    );
    await t.pumpAndSettle();
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(await ordersOf(t).find('neu-tisch-7'), isNull);
    expect(await ordersOf(t).openCount(), 1);
    expect(cartOf(t).isEmpty, isTrue);

    cart.editOrder(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty(),
    );
    await t.pumpAndSettle();
    expect(
      containerOf(t).read(cartTargetProvider),
      isA<OrderDraftTarget>(),
    );
    expect(await ordersOf(t).openCount(), 1);
  });

  testWidgets('12: Imbiss, wieder geöffnete Bestellung getrennt zahlen: '
      '"Nächste Rechnung" zahlt den Rest gegen die Bestellung, der Bon des '
      'Imbiss bleibt, der Hinweis ist weg', (t) async {
    await _pump(t, restaurant: false);
    final order = await _reopenedTable5(t);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    final instantBefore = jsonEncode(cartOf(t).toJson());
    final draftBefore = await draftOf(t);
    expect(draftBefore, isNotNull);
    final before = await queryRows(t, 'SELECT id FROM receipts');

    await _tap(t, 'open-orders-open');
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _tap(t, 'split-table-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'split-continue');
    expect(_key('order-pay-header'), findsOneWidget);
    expect(cartOf(t).order?.orderId, order.id);
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'next-bill');

    // Der Rest: Teigtaschen, wieder gegen die Bestellung.
    await _tap(t, 'split-table-${lineOfItem(order, 'teigtaschen').id}');
    await _tap(t, 'split-continue');
    expect(_key('order-pay-header'), findsOneWidget);
    expect(cartOf(t).order?.orderId, order.id);
    expect(
      [for (final l in cartOf(t).lines) l.item.id],
      ['teigtaschen'],
    );
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'order-done');

    expect((await ordersOf(t).find(order.id))!.state, OrderState.closed);
    final rows = await queryRows(
      t,
      'SELECT order_id, total_cents FROM receipts ORDER BY number',
    );
    final fresh = rows.skip(before.length).toList();
    expect(fresh, [
      {'order_id': order.id, 'total_cents': billOf(order, {'cola': 1}).totalCents},
      {
        'order_id': order.id,
        'total_cents': billOf(order, {'teigtaschen': 1}).totalCents,
      },
    ]);
    // Zurück beim Bon des Imbiss, wie er war, ohne Hinweis.
    expect(_key('open-orders-screen'), findsNothing);
    expect(_key('open-orders-notice'), findsNothing);
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(jsonEncode(cartOf(t).toJson()), instantBefore);
    expect(await draftOf(t), draftBefore);
    expect(t.takeException(), isNull);
  });

  test('12: editExistingOrder: ein Wechsel zurück zum Sofort-Bon, während '
      'die Bestellung noch gelesen wird, gewinnt; zwei schnelle Aufrufe '
      'öffnen einmal', () async {
    final shop = await TestShop.open();
    late _GatedOrders slow;
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        _gated((o) => slow = o),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await shop.close();
    });
    container.listen(cartProvider, (_, _) {});
    expect(await container.read(sessionProvider.notifier).login('1111'), true);
    final settings = container.read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(registerKind: RegisterKind.imbiss),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final orders = container.read(orderRepositoryProvider);
    await tisch5(orders);
    final cart = container.read(cartProvider.notifier);
    Future<bool> open() => cart.editExistingOrder(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty(),
    );

    slow.findGate = Completer<void>();
    final late = open();
    await cart.backToInstant();
    slow.findGate!.complete();
    expect(await late, isFalse);
    expect(container.read(cartTargetProvider), isA<InstantTarget>());

    // Zwei schnelle Aufrufe: nur der zweite öffnet.
    slow.findGate = Completer<void>();
    final first = open();
    final second = open();
    slow.findGate!.complete();
    expect([await first, await second], [false, true]);
    expect(container.read(cartTargetProvider), isA<OrderDraftTarget>());
  });

  testWidgets('16: der Abruf beendet die Bestellung, das Ergebnis kommt erst '
      'nach der Meldung der Datenbank: "Tisch 5 ist erledigt." genau '
      'einmal', (t) async {
    late _GatedOrders gated;
    await _pump(t, extra: [_gated((o) => gated = o)]);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    final o = await placeWithCourses(ordersOf(t), staff: await staffOf(t));
    final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
    for (final s in await repo.forOrder(o.id)) {
      await repo.setState(s.id, KitchenSlipState.printed);
    }
    await _pay(t, o);
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    gated.callGate = Completer<void>();
    await t.tap(_key('call-course'));
    await t.pumpAndSettle();
    // Die Datenbank hat gemeldet: die Kassa hat die Bestellung verlassen,
    // die Taste ist weg, der Satz noch nicht da.
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('call-course'), findsNothing);
    expect(_key('order-done-toast'), findsNothing);

    gated.callGate!.complete();
    await t.pumpAndSettle();
    expect(_key('order-done-toast'), findsOneWidget);
    expect(_in(_key('order-done-toast'), 'Tisch 5 ist erledigt.'), findsOne);
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('16: eine Bestellung, die nur gesperrt oder von Hand verlassen '
      'wird, sagt nichts', (t) async {
    await _pump(t);
    final order = await tableOrder(ordersOf(t), number: 6);
    await _tap(t, 'table-tile-6');
    await ordersOf(t).lockForPayment(cart: billOf(order), paymentId: 'z-6');
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('order-done-toast'), findsNothing);
    await _tap(t, 'table-tile-3');
    await _tap(t, 'back-to-tables');
    expect(_key('order-done-toast'), findsNothing);
  });

  testWidgets('7: laden die offenen Bestellungen mit einem Fehler, steht der '
      'Hinweis einer beendeten Bestellung einmal oben', (t) async {
    await _pump(
      t,
      extra: [
        openOrdersProvider.overrideWith(
          (ref) => Stream<List<OrderSummary>>.error(StateError('kaputt')),
        ),
      ],
    );
    await _endedWithMissingSlips(t, 3);
    expect(_key('kitchen-missing'), findsOneWidget);
  });

  testWidgets('6: zwei Zettel in der Übersicht: "Ausblenden" blendet nur '
      'diese Zeile aus', (t) async {
    final rig = StationRig(mode: KitchenMode.receiptPrinter);
    await pumpRestaurant(t, extra: rig.overrides);
    await setSettings(t, rig.settings);
    await _endedWithMissingSlips(t, 5);
    expect(_key('kitchen-missing'), findsNWidgets(2));
    final bar = find.ancestor(
      of: find.textContaining('Station Bar'),
      matching: _key('kitchen-missing'),
    );
    final before = rig.rendered.length;
    await t.tap(
      find.descendant(of: bar, matching: _key('kitchen-missing-hide')),
    );
    await t.pumpAndSettle();
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(find.textContaining('Station Bar'), findsNothing);
    expect(find.textContaining('Station Küche'), findsOneWidget);
    expect(rig.rendered.length, before);
    expect(
      await queryRows(
        t,
        "SELECT COUNT(*) AS c FROM kitchen_slips WHERE state = 'hidden'",
      ),
      [
        {'c': 1},
      ],
    );
  });

  testWidgets('12: der Bon des Imbiss mit Zeilen übersteht "Öffnen", die '
      'Bestellung und "Zurück zur Kassa"', (t) async {
    await _pump(t, restaurant: false);
    await _reopenedTable5(t);
    await tapItem(t, 'cola');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    final before = jsonEncode(cartOf(t).toJson());
    final total = cartOf(t).totalCents;
    final draft = await draftOf(t);
    final orderBefore = (await ordersOf(t).find(tisch5Id))!;

    await _tap(t, 'open-orders-open');
    await _tap(t, 'table-tile-5');
    expect(_key('order-header'), findsOneWidget);
    // In der Bestellung steht ihr Entwurf, nicht der Bon des Imbiss.
    expect(cartOf(t).isEmpty, isTrue);
    await _tap(t, 'back-to-tables');
    expect(_key('open-orders-screen'), findsOneWidget);
    await _tap(t, 'open-orders-back');

    expect(find.byType(KassaScreen), findsOneWidget);
    expect(jsonEncode(cartOf(t).toJson()), before);
    expect(cartOf(t).totalCents, total);
    expect(await draftOf(t), draft);
    final orderAfter = (await ordersOf(t).find(tisch5Id))!;
    expect(orderAfter.lines.length, orderBefore.lines.length);
    expect(orderAfter.draft.isEmpty, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('12: in der Bestellung des Imbiss: "Tisch wechseln" verschiebt '
      'nur diese Bestellung, eine neue entsteht nicht; die Übersicht bietet '
      'weder freie Tische noch eine neue Theke', (t) async {
    await _pump(t, restaurant: false);
    await setSettings(t, (s) => s.copyWith(tableCount: 12));
    final order = await _reopenedTable5(t);
    await _tap(t, 'open-orders-open');
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsOneWidget);
    // Der Tisch 5 selbst ist nicht frei; nur die freien Tische stehen da.
    await _tap(t, 'move-table-8');
    expect(await ordersOf(t).openCount(), 1);
    final moved = (await ordersOf(t).find(order.id))!;
    expect(moved.number, 8);
    expect(await queryRows(t, 'SELECT id FROM orders'), hasLength(1));
    expect(textOf(t, const Key('order-header')), 'Tisch 8');
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());

    await _tap(t, 'back-to-tables');
    expect(_key('open-orders-screen'), findsOneWidget);
    expect(_key('table-tile-8'), findsOneWidget);
    for (var n = 1; n <= 12; n++) {
      if (n != 8) expect(_key('table-tile-$n'), findsNothing, reason: '$n');
    }
    expect(_key('new-counter-order'), findsNothing);
    expect(_key('instant-sale'), findsNothing);
    expect(find.byKey(const Key('counter-tile-1')), findsNothing);
    expect(await ordersOf(t).openCount(), 1);
  });

  testWidgets('16: Kachel einer Bestellung ohne Offenes getippt: "Tisch 2 '
      'ist erledigt.", Tisch frei; in fünf Sprachen nicht leer', (t) async {
    await _pump(t);
    await _endedByDraftOnly(t, 2);
    expect(_in(_key('table-tile-2'), 'Nicht bestellt'), findsOneWidget);
    await _tap(t, 'table-tile-2');
    expect(_key('order-done-toast'), findsOneWidget);
    expect(_in(_key('order-done-toast'), 'Tisch 2 ist erledigt.'), findsOne);
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('order-header'), findsNothing);
    expect(
      (await ordersOf(t).find('bestellung-tisch-2'))!.state,
      OrderState.closed,
    );
    expect(_key('table-tile-2'), findsOneWidget);
    expect(_in(_key('table-tile-2'), 'Nicht bestellt'), findsNothing);
    expect(_in(_key('table-tile-2'), 'seit 18:42 Anna'), findsNothing);
    // Der Satz liegt für Bildschirmleser als Ansage da.
    expect(
      find.ancestor(
        of: _key('order-done-toast'),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      ),
      findsWidgets,
    );
    for (final language in AppLanguage.values) {
      final l = await L10n.delegate.load(Locale(language.name));
      final sentence = l.orderDoneToast('X 2');
      expect(sentence.trim(), isNotEmpty, reason: language.name);
      expect(sentence, contains('X 2'), reason: language.name);
    }
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('16: Abruf, der die Bestellung beendet: "Tisch 5 ist '
      'erledigt."', (t) async {
    await _pump(t);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    final o = await placeWithCourses(ordersOf(t), staff: await staffOf(t));
    final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
    for (final s in await repo.forOrder(o.id)) {
      await repo.setState(s.id, KitchenSlipState.printed);
    }
    await _pay(t, o);
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    expect(_key('order-done-toast'), findsNothing);
    await _tap(t, 'call-course');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('order-done-toast'), 'Tisch 5 ist erledigt.'), findsOne);
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('16: Kachel mit 0 € und wartendem Gang: öffnet, kein Satz', (
    t,
  ) async {
    await _pump(t);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    final o = await placeWithCourses(ordersOf(t), staff: await staffOf(t));
    final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
    for (final s in await repo.forOrder(o.id)) {
      await repo.setState(s.id, KitchenSlipState.printed);
    }
    await _pay(t, o);
    await t.pumpAndSettle();
    expect(_in(_key('table-tile-5'), '0,00 €'), findsOneWidget);
    await _tap(t, 'table-tile-5');
    expect(_key('order-header'), findsOneWidget);
    expect(_key('order-done-toast'), findsNothing);
    expect(find.textContaining('erledigt'), findsNothing);
    expect((await ordersOf(t).find(o.id))!.state, OrderState.open);
  });
}

/// Tisch [number]: Cola bestellt und bezahlt, in "Neu" liegt noch eine Cola
/// (so bleibt die Bestellung offen); dann ist der Artikel der Zeile in "Neu"
/// nicht mehr in der Speisekarte, und "Neu" liest sich leer. Nichts ist
/// offen, nichts wartet.
Future<void> _endedByDraftOnly(WidgetTester t, int number) async {
  final id = 'bestellung-tisch-$number';
  final staff = await staffOf(t);
  final order = await tableOrder(ordersOf(t), number: number, staff: staff);
  await ordersOf(t).saveDraft(
    orderId: id,
    kind: OrderKind.table,
    number: number,
    draft: const Cart.empty().add(cola),
    staff: staff,
  );
  await _pay(t, order);
  final db = containerOf(t).read(databaseProvider);
  await db.customUpdate(
    'UPDATE orders SET draft_json = ? WHERE id = ?',
    variables: [
      Variable<String>(
        '{"lines":[{"lineId":"x","itemId":"gibt-es-nicht","quantity":1,'
        '"optionIds":[]}]}',
      ),
      Variable<String>(id),
    ],
    updates: {db.orderRows},
  );
  await t.pumpAndSettle();
  expect((await ordersOf(t).find(id))!.state, OrderState.open);
  expect((await ordersOf(t).find(id))!.draft.isEmpty, isTrue);
}
