// Stufe 3a, Task 13: die Punkte 3, 8, 9, 11, 13 und 15 aus Spec 5.5, dazu
// zwei Nachträge aus der Prüfung von Task 12 (`_payNext` im Imbiss und
// `payOrder` gegen ein späteres Öffnen). Jeder Test war auf dem Stand davor
// rot.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/cart_panel.dart' show CartEmptyState;
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show setUpPrinter;
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Eine Bestellungsverwaltung, deren Lesen ein Test zählt, aufhält oder
/// scheitern lässt.
class _ProbeOrders extends OrderRepository {
  _ProbeOrders(super.db, super.clock, super.days);

  /// Wie oft [find] gerufen wurde.
  int finds = 0;

  /// Ab dem so vielten Aufruf wirft [find].
  int? failFindsFrom;

  /// Solange gesetzt, wartet [find] darauf.
  Completer<void>? findGate;

  /// Solange gesetzt, wartet [saveDraft] mit einem leeren Entwurf darauf.
  Completer<void>? emptyDraftGate;

  @override
  Future<void> saveDraft({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
    required Staff staff,
  }) async {
    final gate = emptyDraftGate;
    if (draft.isEmpty && gate != null) await gate.future;
    return super.saveDraft(
      orderId: orderId,
      kind: kind,
      number: number,
      draft: draft,
      staff: staff,
    );
  }

  @override
  Future<Order?> find(String orderId) async {
    finds++;
    final gate = findGate;
    if (gate != null) await gate.future;
    final from = failFindsFrom;
    if (from != null && finds >= from) throw StateError('Lesen scheitert');
    return super.find(orderId);
  }
}

Override _probe(void Function(_ProbeOrders) take) =>
    orderRepositoryProvider.overrideWith((ref) {
      final orders = _ProbeOrders(
        ref.watch(databaseProvider),
        ref.watch(clockProvider),
        ref.watch(dayRepositoryProvider),
      );
      take(orders);
      return orders;
    });

/// Ein Bon, dessen [editOrder] nichts tut (wie im Imbiss bei einer neuen
/// Bestellung).
class _NoEditCart extends CartController {
  @override
  void editOrder({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
  }) {}
}

/// Ein Bon, dessen zweiter [editExistingOrder] "gelungen" meldet, ohne die
/// Bestellung zu öffnen.
class _LyingCart extends CartController {
  int calls = 0;

  @override
  Future<bool> editExistingOrder({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
  }) {
    calls++;
    if (calls == 2) return Future.value(true);
    return super.editExistingOrder(
      orderId: orderId,
      kind: kind,
      number: number,
      draft: draft,
    );
  }
}

/// Restaurant (mit [restaurant] falsch: Imbiss) mit Drucker und Küchenbon am
/// Bondrucker.
Future<FakeKitchenService> _pump(
  WidgetTester t, {
  bool restaurant = true,
  Size size = const Size(1280, 800),
  FakeDiscovery? discovery,
  String pin = '1234',
  List<Override> extra = const [],
}) async {
  final kitchen = FakeKitchenService();
  await pumpKassa(
    t,
    size: size,
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
        discovery: discovery,
      ),
      kitchenServiceProvider.overrideWithValue(kitchen),
      ...extra,
    ],
    pin: pin,
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      kitchenMode: KitchenMode.receiptPrinter,
      registerKind: restaurant ? RegisterKind.restaurant : RegisterKind.imbiss,
      tableCount: 12,
    ),
  );
  return kitchen;
}

/// Tisch 5 (Cola, Teigtaschen, Huhn Bowl), alle Zettel gedruckt.
Future<Order> _tisch5(WidgetTester t) async {
  final order = await tisch5(ordersOf(t), staff: await staffOf(t));
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(order.id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  await t.pumpAndSettle();
  return order;
}

/// Wie Tisch 5 aus [_tisch5], ein Bon für die Cola bezahlt und storniert:
/// die Zeilen stehen im Imbiss wieder offen.
Future<Order> _reopenedTable5(WidgetTester t) async {
  final staff = await staffOf(t);
  final order = await _tisch5(t);
  final bill = billOf(order, {'cola': 1});
  final bon = await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-flows-${order.id}',
        cart: bill,
        givenCents: bill.totalCents,
        staff: staff,
      );
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .voidReceipt(bon.id, staff: staff);
  await t.pumpAndSettle();
  return (await ordersOf(t).find(order.id))!;
}

/// Pumpt Bild für Bild, bis [what] im Baum steht (höchstens [frames] Bilder).
/// Danach gilt das Bild, in dem es zuerst da war.
Future<void> _untilFirstFrame(
  WidgetTester t,
  Finder what, {
  int frames = 60,
}) async {
  for (var i = 0; i < frames && what.evaluate().isEmpty; i++) {
    await t.pump();
  }
  expect(what, findsOneWidget, reason: 'nach $frames Bildern nicht da');
}

void main() {
  testWidgets('3: Zwischenrechnung druckt (Drucker hält an): "Tisch '
      'wechseln" gesperrt, auch nach "Mehr" zu und wieder auf; nach dem Druck '
      'frei', (t) async {
    await _pump(t);
    await _tisch5(t);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'order-more');
    expect(_key('order-more-move'), findsOneWidget);

    final hold = printerOf(t).hold = Completer<void>();
    await t.tap(_key('order-more-interim'));
    await t.pump();
    expect(
      textOf(t, const Key('interim-print-state')),
      'Zwischenrechnung wird gedruckt …',
    );
    await t.tap(_key('order-more-move'));
    await t.pumpAndSettle();
    expect(_key('move-table-sheet'), findsNothing);
    expect(_key('order-more-sheet'), findsOneWidget);

    // "Mehr" zu und wieder auf: der Druck läuft noch, die Taste bleibt
    // gesperrt.
    await _tap(t, 'order-more-back');
    await _tap(t, 'order-more');
    await t.tap(_key('order-more-move'));
    await t.pumpAndSettle();
    expect(_key('move-table-sheet'), findsNothing);

    hold.complete();
    printerOf(t).hold = null;
    await t.pumpAndSettle();
    expect(printerOf(t).log.where((e) => e == 'raster'), hasLength(1));

    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('3: Zwischenrechnung druckt, die Bestellung wird verlassen und '
      'neu geöffnet: "Tisch wechseln" bleibt gesperrt, bis der Druck zu Ende '
      'ist', (t) async {
    await _pump(t);
    await _tisch5(t);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'order-more');
    final hold = printerOf(t).hold = Completer<void>();
    await t.tap(_key('order-more-interim'));
    await t.pump();
    expect(
      textOf(t, const Key('interim-print-state')),
      'Zwischenrechnung wird gedruckt …',
    );

    // Zur Übersicht und wieder in die Bestellung: ein neuer Bildschirm.
    await _tap(t, 'order-more-back');
    await _tap(t, 'back-to-tables');
    expect(_key('order-panel'), findsNothing);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'order-more');
    await t.tap(_key('order-more-move'));
    await t.pumpAndSettle();
    expect(_key('move-table-sheet'), findsNothing);

    hold.complete();
    printerOf(t).hold = null;
    await t.pumpAndSettle();
    expect(printerOf(t).log.where((e) => e == 'raster'), hasLength(1));
    if (_key('order-more-sheet').evaluate().isEmpty) {
      await _tap(t, 'order-more');
    }
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('8: Zahl-Ansicht → Zurück: im ersten Bild danach stehen Runde '
      '1 und Runde 2, kein leerer Zustand', (t) async {
    await _pump(t);
    await _tisch5(t);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    expect(_key('order-pay-header'), findsOneWidget);

    await t.tap(_key('order-pay-back'));
    await _untilFirstFrame(t, _key('order-panel'));
    expect(_key('ordered-round-1'), findsOneWidget);
    expect(_key('ordered-round-2'), findsOneWidget);
    expect(find.byType(CartEmptyState), findsNothing);
    await t.pumpAndSettle();
    expect(_key('ordered-round-1'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('8: "Getrennt" → Zurück: ebenso', (t) async {
    await _pump(t);
    await _tisch5(t);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    expect(_key('split-screen'), findsOneWidget);

    await t.tap(_key('split-back'));
    await _untilFirstFrame(t, _key('order-panel'));
    expect(_key('ordered-round-1'), findsOneWidget);
    expect(_key('ordered-round-2'), findsOneWidget);
    expect(find.byType(CartEmptyState), findsNothing);
    await t.pumpAndSettle();
    expect(_key('ordered-round-1'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('9: Semantik einer Zeile links und rechts enthält Menge, '
      'Namen, Option, Betrag und Spalte', (t) async {
    final semantics = t.ensureSemantics();
    await _pump(t);
    final order = await _tisch5(t);
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');

    final bowl = lineOfItem(order, 'huhn-bowl');
    final cola = lineOfItem(order, 'cola');
    String label(String key) =>
        t.getSemantics(find.descendant(
          of: _key(key),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.button == true,
          ),
        )).label;

    expect(
      label('split-table-${bowl.id}'),
      '1 mal Huhn Bowl, XXL, Nudeln, 11,90 Euro, Am Tisch, tippen verschiebt '
      'auf Diese Rechnung',
    );
    expect(
      label('split-table-${cola.id}'),
      '2 mal Cola 0,33 l, 5,80 Euro, Am Tisch, tippen verschiebt auf Diese '
      'Rechnung',
    );
    await t.tap(_key('split-table-${bowl.id}'));
    await t.pumpAndSettle();
    expect(
      label('split-bill-${bowl.id}'),
      '1 mal Huhn Bowl, XXL, Nudeln, 11,90 Euro, Diese Rechnung, tippen '
      'verschiebt auf Am Tisch',
    );
    semantics.dispose();
    expect(t.takeException(), isNull);
  });

  testWidgets('11: editOrder tut nichts (wie im Imbiss bei einer neuen '
      'Bestellung): _show endet nach einem Versuch in der Übersicht, kein '
      'Hänger (pumpAndSettle kehrt zurück)', (t) async {
    late _ProbeOrders orders;
    await _pump(
      t,
      extra: [
        cartProvider.overrideWith(_NoEditCart.new),
        _probe((o) => orders = o),
      ],
    );
    await _tisch5(t);
    // Wäre es ein Kreis, hört er hier auf, damit der Test nicht hängt.
    orders.failFindsFrom = orders.finds + 30;
    final before = orders.finds;

    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    expect(
      orders.finds - before,
      lessThanOrEqualTo(2),
      reason: 'ein Versuch, dann die Übersicht',
    );
    expect(_key('table-tile-5'), findsOneWidget);
    expect(_key('order-panel'), findsNothing);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(t.takeException(), isNull);

    // Ein freier Tisch ebenso.
    await t.tap(_key('table-tile-7'));
    await t.pumpAndSettle();
    expect(_key('order-panel'), findsNothing);
    expect(_key('table-tile-7'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
  });

  testWidgets('13: Erlaubnis abgelehnt, dreimal "Bestellen": die Frage kam '
      'genau einmal', (t) async {
    final discovery = FakeDiscovery(access: false);
    await _pump(t, discovery: discovery);
    await setSettings(
      t,
      (s) => s.copyWith(
        printerKind: PrinterKind.usb,
        printerAddress: '1155:22304',
      ),
    );
    for (var i = 0; i < 3; i++) {
      await t.tap(_key('table-tile-${i + 1}'));
      await t.pumpAndSettle();
      await tapItem(t, 'cola');
      await t.pumpAndSettle();
      await _tap(t, 'place-order');
      expect(_key('table-tile-1'), findsOneWidget, reason: 'Übersicht $i');
    }
    expect(discovery.accessRequests, ['usb:1155:22304']);
    expect(t.takeException(), isNull);
  });

  for (final viaDeviceTest in [false, true]) {
    testWidgets('13: nach einer Ablehnung ${viaDeviceTest ? 'öffnet "Geräte '
        'testen"' : 'öffnen die Drucker-Einstellungen'}: der nächste '
        'Kassenbildschirm fragt genau einmal wieder', (t) async {
      final discovery = FakeDiscovery(access: false);
      await _pump(t, discovery: discovery, pin: '4711');
      await setSettings(
        t,
        (s) => s.copyWith(
          printerKind: PrinterKind.usb,
          printerAddress: '1155:22304',
        ),
      );
      await t.tap(_key('table-tile-1'));
      await t.pumpAndSettle();
      expect(discovery.accessRequests, hasLength(1));
      await _tap(t, 'back-to-tables');
      await t.tap(_key('table-tile-1'));
      await t.pumpAndSettle();
      expect(discovery.accessRequests, hasLength(1));
      await _tap(t, 'back-to-tables');

      await _tap(t, 'settings');
      // Die Karte "Geräte" ist gebaut (das Feld des Druckers steht darin).
      await t.ensureVisible(_key('open-device-test'));
      await t.pumpAndSettle();
      if (viaDeviceTest) {
        // Die Ablehnung gilt wieder, dann erst öffnet "Geräte testen".
        containerOf(t).read(printerAskProvider).refusedAt = DateTime(2026);
        await t.tap(_key('open-device-test'));
        await t.pumpAndSettle();
        expect(_key('device-test-back'), findsOneWidget);
      }
      await _tap(t, 'settings');
      expect(_key('table-tile-1'), findsOneWidget);

      await t.tap(_key('table-tile-1'));
      await t.pumpAndSettle();
      expect(discovery.accessRequests, hasLength(2));
      await _tap(t, 'back-to-tables');
      await t.tap(_key('table-tile-1'));
      await t.pumpAndSettle();
      expect(discovery.accessRequests, hasLength(2));
      expect(t.takeException(), isNull);
    });
  }

  // R26: wie in 1.13.0 fragt jede neue Kassa nach einem Wechsel in den
  // Bereich "Kassa" wieder; innerhalb des Bereichs bleibt die Ablehnung.
  testWidgets('13 (R26): Imbiss: abgelehnt, zu "Bons" und zurück zur Kassa: '
      'die Frage kommt wieder, wie in 1.13.0', (t) async {
    final discovery = FakeDiscovery(access: false);
    await _pump(t, restaurant: false, discovery: discovery, pin: '4711');
    await setSettings(
      t,
      (s) => s.copyWith(
        printerKind: PrinterKind.usb,
        printerAddress: '1155:22304',
      ),
    );
    await _tap(t, 'tab-Bons');
    await _tap(t, 'tab-Kassa');
    expect(_key('area-kassa'), findsOneWidget);
    expect(discovery.accessRequests, ['usb:1155:22304']);
    await _tap(t, 'tab-Bons');
    await _tap(t, 'tab-Kassa');
    expect(discovery.accessRequests, hasLength(2));
    await _tap(t, 'tab-Abschluss');
    await _tap(t, 'tab-Kassa');
    expect(discovery.accessRequests, hasLength(3));
    // Einstellungen auf und zu: wieder eine neue Kassa.
    await _tap(t, 'settings');
    await _tap(t, 'settings');
    expect(_key('area-kassa'), findsOneWidget);
    expect(discovery.accessRequests, hasLength(4));
    expect(t.takeException(), isNull);
  });

  testWidgets('13 (R26): Restaurant: abgelehnt, Bestellung zahlen, zurück, '
      'andere Bestellung öffnen: keine zweite Frage', (t) async {
    final discovery = FakeDiscovery(access: false);
    await _pump(t, discovery: discovery);
    await _tisch5(t);
    await tableOrder(ordersOf(t), number: 6);
    await setSettings(
      t,
      (s) => s.copyWith(
        printerKind: PrinterKind.usb,
        printerAddress: '1155:22304',
      ),
    );
    await _tap(t, 'table-tile-5');
    expect(discovery.accessRequests, hasLength(1));
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(discovery.accessRequests, hasLength(1));
    await _tap(t, 'order-done');
    await _tap(t, 'table-tile-6');
    expect(_key('order-panel'), findsOneWidget);
    expect(discovery.accessRequests, hasLength(1));
    expect(t.takeException(), isNull);
  });

  testWidgets('15: "Neu leeren", im selben Bild Tipp auf Cola: Cola steht in '
      '"Neu" und im gespeicherten Entwurf', (t) async {
    await _pump(t);
    await t.tap(_key('table-tile-3'));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    final target = containerOf(t).read(cartTargetProvider);
    expect(target, isA<OrderDraftTarget>());
    final id = (target as OrderDraftTarget).orderId;
    expect((await ordersOf(t).find(id))!.draft.lines, hasLength(1));

    // Beide Tipps im selben Bild: der Hinweis "geleert" ist noch nicht
    // gebaut, wenn der Tipp ihn wieder schließt.
    await t.tap(_key('clear-new'));
    await t.tap(_key('item-cola'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(_key('undo-toast'), findsNothing);
    expect([for (final l in cartOf(t).lines) l.item.id], ['cola']);
    expect(
      find.descendant(of: _key('new-lines'), matching: find.text('Cola 0,33 l')),
      findsOneWidget,
    );
    final saved = await ordersOf(t).find(id);
    expect([for (final l in saved!.draft.lines) l.item.id], ['cola']);
  });

  testWidgets('15: der Schreibvorgang des leeren Entwurfs ist langsam: der '
      'Tipp danach steht trotzdem im gespeicherten Entwurf', (t) async {
    late _ProbeOrders orders;
    await _pump(t, extra: [_probe((o) => orders = o)]);
    await t.tap(_key('table-tile-3'));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    final id = (containerOf(t).read(cartTargetProvider) as OrderDraftTarget)
        .orderId;

    orders.emptyDraftGate = Completer<void>();
    await t.tap(_key('clear-new'));
    await t.pump();
    await t.tap(_key('item-cola'));
    await t.pump();
    expect([for (final l in cartOf(t).lines) l.item.id], ['cola']);
    orders.emptyDraftGate!.complete();
    await t.pumpAndSettle();
    expect([for (final l in cartOf(t).lines) l.item.id], ['cola']);
    final saved = await ordersOf(t).find(id);
    expect([for (final l in saved!.draft.lines) l.item.id], ['cola']);
    expect(t.takeException(), isNull);
  });

  testWidgets('15: dasselbe an einer Bestellung mit Runden und mit einem '
      'Gang-Strich', (t) async {
    await _pump(t);
    final order = await _tisch5(t);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tap(t, 'next-course');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_key('course-divider-2'), findsOneWidget);

    await t.tap(_key('clear-new'));
    await t.tap(_key('item-teigtaschen'));
    await t.pumpAndSettle();
    expect([for (final l in cartOf(t).lines) l.item.id], ['teigtaschen']);
    expect(cartOf(t).course, 0);
    final saved = await ordersOf(t).find(order.id);
    expect([for (final l in saved!.draft.lines) l.item.id], ['teigtaschen']);

    // Ein Gang-Strich geht danach wie vorher.
    await _tap(t, 'next-course');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    expect(_key('course-divider-2'), findsOneWidget);
    final again = await ordersOf(t).find(order.id);
    expect([for (final l in again!.draft.lines) l.item.id],
        ['teigtaschen', 'cola']);
    expect(t.takeException(), isNull);
  });

  testWidgets('Zusatz A: Imbiss, "Nächste Rechnung": lässt sich die '
      'Bestellung nicht öffnen, geht es zur Übersicht (nicht zu "Getrennt" '
      'unter dem alten Ziel)', (t) async {
    late _ProbeOrders orders;
    await _pump(t, restaurant: false, extra: [_probe((o) => orders = o)]);
    final order = await _reopenedTable5(t);
    await _tap(t, 'open-orders-open');
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _tap(t, 'split-table-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(_key('next-bill'), findsOneWidget);

    // Das erste Lesen gelingt, das zweite (beim Öffnen) scheitert.
    orders.failFindsFrom = orders.finds + 2;
    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsNothing);
    expect(_key('order-pay-header'), findsNothing);
    expect(_key('open-orders-screen'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(t.takeException(), isNull);
  });

  testWidgets('Zusatz A: "Weiter" zeigt die Zahl-Ansicht nur, wenn der Bon '
      'wirklich für diese Bestellung steht', (t) async {
    await _pump(
      t,
      restaurant: false,
      extra: [cartProvider.overrideWith(_LyingCart.new)],
    );
    final order = await _reopenedTable5(t);
    await _tap(t, 'open-orders-open');
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _tap(t, 'split-table-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    // Das Öffnen "gelingt" (die Antwort), aber der Bon steht noch unter dem
    // alten Ziel mit leerem Bon.
    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsOneWidget);
    await _tap(t, 'split-table-${lineOfItem(order, 'teigtaschen').id}');
    await _tap(t, 'split-continue');
    expect(_key('order-pay-header'), findsNothing);
    expect(_key('open-orders-screen'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('Zusatz B: payOrder, während editExistingOrder noch liest: der Bon '
      'bleibt die Zahl-Ansicht, editExistingOrder meldet falsch', () async {
    final shop = await TestShop.open();
    late _ProbeOrders probe;
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        _probe((o) => probe = o),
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
      (await settings.current()).copyWith(registerKind: RegisterKind.restaurant),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final order = await tisch5(container.read(orderRepositoryProvider));
    final cart = container.read(cartProvider.notifier);

    probe.findGate = Completer<void>();
    final pending = cart.editExistingOrder(
      orderId: order.id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty(),
    );
    cart.payOrder(billOf(order));
    expect(container.read(cartTargetProvider), isA<OrderPaymentTarget>());
    probe.findGate!.complete();
    expect(await pending, isFalse);
    expect(container.read(cartTargetProvider), isA<OrderPaymentTarget>());
    expect(container.read(cartProvider).order?.orderId, order.id);
  });
}
