// Die Bestellung am Bildschirm (Task 10): links bonieren wie heute, rechts
// "Bestellt" nach Runden und "Neu", unten "Bestellen" oder "Zahlen". Dazu
// der Hinweis "Küchenbon fehlt", "Küchenbon noch einmal" und die Wege
// zurück zur Übersicht.

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart' show TaxRate;
import 'package:kassa/domain/feature_access.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_line_snapshot.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kassa_screen.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/orders/ordered_lines.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show queryRows;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

/// Eine falsche Küche, die sich jeden Zettel merkt.
class _Kitchen extends FakeKitchenService {
  final tickets = <KitchenTicket>[];

  @override
  Future<PrintOutcome> printTicket(
    KitchenTicket ticket,
    RegisterSettings settings,
  ) {
    tickets.add(ticket);
    return super.printTicket(ticket, settings);
  }
}

/// Hält "Bestellen" und das Speichern des Entwurfs an, bis der Test sie
/// freigibt, und ruft nach gelungenem "Bestellen" [afterPlace].
class _Gates {
  Completer<void>? place;
  Completer<void>? save;
  Future<void> Function()? afterPlace;
}

class _GatedOrders extends OrderRepository {
  _GatedOrders(super.db, super.clock, super.days, this.gates);

  final _Gates gates;

  @override
  Future<void> saveDraft({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
    required Staff staff,
  }) async {
    await gates.save?.future;
    return super.saveDraft(
      orderId: orderId,
      kind: kind,
      number: number,
      draft: draft,
      staff: staff,
    );
  }

  @override
  Future<({Order order, int round, KitchenSlip? slip})> placeRound({
    required String orderId,
    required OrderKind kind,
    required int number,
    required String roundId,
    required Cart lines,
    required Staff staff,
    required bool kitchenOn,
    required Set<String> kitchenSkipCategories,
  }) async {
    await gates.place?.future;
    final placed = await super.placeRound(
      orderId: orderId,
      kind: kind,
      number: number,
      roundId: roundId,
      lines: lines,
      staff: staff,
      kitchenOn: kitchenOn,
      kitchenSkipCategories: kitchenSkipCategories,
    );
    await gates.afterPlace?.call();
    return placed;
  }
}

/// Restaurant mit 12 Tischen, Küchenbon am Bondrucker; Getränke gehen nicht
/// in die Küche.
Future<_Kitchen> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
  KitchenMode kitchen = KitchenMode.receiptPrinter,
  _Gates? gates,
}) async {
  final k = _Kitchen();
  await pumpRestaurant(
    t,
    size: size,
    brightness: brightness,
    textScale: textScale,
    extra: [
      kitchenServiceProvider.overrideWithValue(k),
      if (gates != null)
        orderRepositoryProvider.overrideWith(
          (ref) => _GatedOrders(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
            gates,
          ),
        ),
    ],
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      kitchenMode: kitchen,
      kitchenSkipCategories: {cola.categoryId},
      language: language,
    ),
  );
  return k;
}

Finder _tile(int n) => find.byKey(Key('table-tile-$n'));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Rollt die Spalte der Bestellung, bis [key] zu sehen ist, und tippt es.
Future<void> _tapInList(WidgetTester t, String key) async {
  final f = _key(key);
  if (f.hitTestable().evaluate().isEmpty) {
    final list = find
        .descendant(of: _key('order-scroll'), matching: find.byType(Scrollable))
        .first;
    t.state<ScrollableState>(list).position.jumpTo(0);
    await t.pump();
    await t.scrollUntilVisible(f, 60, scrollable: list);
    // Eine laufende Bewegung nähme den Tipp.
    await t.pumpAndSettle();
  }
  await _tap(t, key);
}

Future<void> _openTable(WidgetTester t, int n) async {
  await t.tap(_tile(n));
  await t.pumpAndSettle();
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

/// Runde 1 an Tisch 5: 2 × Cola und Huhn Bowl XXL mit Nudeln, die Küche wie
/// eingestellt (Getränke nicht).
Future<Order> _round1(WidgetTester t, {String roundId = 'r1'}) async {
  final placed = await ordersOf(t).placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: roundId,
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: await staffOf(t),
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  await t.pumpAndSettle();
  return placed.order;
}

Future<void> _allSlips(WidgetTester t, KitchenSlipState state) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(tisch5Id)) {
    await slips.setState(s.id, state);
  }
  await t.pumpAndSettle();
}

/// Die einzige Bestellung (an einem freien Tisch vergibt die Kassa die
/// Kennung selbst).
Future<Order> _onlyOrder(WidgetTester t) async =>
    (await ordersOf(t).forBons()).single;

/// Die Zettel der einzigen Bestellung.
Future<List<KitchenSlip>> _slips(WidgetTester t) async =>
    containerOf(t)
        .read(kitchenSlipRepositoryProvider)
        .forOrder((await _onlyOrder(t)).id);

Future<int> _count(WidgetTester t, String table) async =>
    (await queryRows(t, 'SELECT COUNT(*) AS c FROM $table')).single['c'] as int;

/// Kein Fehler, kein Text ragt aus seinem Rahmen, keiner ist abgeschnitten
/// (Auslassungspunkte dürfen kürzen).
void _expectClean(WidgetTester t, String where) {
  final error = t.takeException();
  expect(error, isNull, reason: '$where: $error');
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.size.isEmpty) continue;
    final text = box.text.toPlainText();
    final parent = box.parent;
    if (parent is RenderBox && parent.hasSize) {
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final outer = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        Offset.zero & parent.size,
      );
      expect(
        outer.inflate(0.5).contains(rect.topLeft) &&
            outer.inflate(0.5).contains(rect.bottomRight),
        isTrue,
        reason: '$where: "$text" ragt aus seinem Rahmen',
      );
    }
    if (box.overflow == TextOverflow.ellipsis) continue;
    expect(
      box.didExceedMaxLines ||
          box.getMinIntrinsicHeight(box.size.width) > box.size.height + 0.5,
      isFalse,
      reason: '$where: "$text" ist abgeschnitten',
    );
  }
}

void main() {
  testWidgets('freier Tisch 5: 2 × Cola und Bowl bonieren, "Bestellen": '
      'zurück zur Übersicht, Kachel 18,20, Küche druckt einen Zettel nur mit '
      'der Bowl', (t) async {
    final kitchen = await _pump(t);
    await _openTable(t, 5);
    expect(textOf(t, const Key('order-header')), 'Tisch 5');
    expect(_key('back-to-tables'), findsOneWidget);
    // Noch nichts bestellt: kein "Bestellt", und "Bestellen" geht nicht.
    expect(_key('ordered-lines'), findsNothing);
    expect(_key('pay-order'), findsNothing);

    await tapItem(t, 'cola');
    await tapItem(t, 'cola');
    await _bowl(t);
    expect(_in(_key('new-lines'), 'Cola 0,33 l'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Huhn Bowl'), findsOneWidget);
    expect(textOf(t, const Key('order-total')), '18,20 €');
    expect(t.getSize(_key('place-order')).height, greaterThanOrEqualTo(64));

    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_tile(5), '18,20 €'), findsOneWidget);
    expect(_in(_tile(5), 'Nicht bestellt'), findsNothing);
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsNothing);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());

    expect(kitchen.tickets, hasLength(1));
    final ticket = kitchen.tickets.single;
    expect(ticket.orderName, 'Tisch 5');
    expect([for (final l in ticket.lines) l.name], ['Huhn Bowl']);
    expect(ticket.lines.single.quantity, 1);
    expect(
      (await _slips(t)).single.state,
      KitchenSlipState.printed,
      reason: 'das Ergebnis ist festgehalten',
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('nachbonieren: Tisch 5 öffnen, Teigtaschen, "Bestellen": '
      'zweite Runde, der Zettel trägt nur Teigtaschen', (t) async {
    final kitchen = await _pump(t);
    await _round1(t);
    await _allSlips(t, KitchenSlipState.printed);
    await _openTable(t, 5);
    expect(_key('ordered-lines'), findsOneWidget);
    expect(_in(_key('ordered-lines'), 'Huhn Bowl'), findsOneWidget);

    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    // Offene Summe der Bestellung plus "Neu".
    expect(textOf(t, const Key('order-total')), '24,70 €');
    await _tap(t, 'place-order');

    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_tile(5), '24,70 €'), findsOneWidget);
    final order = (await ordersOf(t).find(tisch5Id))!;
    expect(order.rounds.map((r) => r.number), [1, 2]);
    expect(order.rounds.last.lines.single.snapshot.name, 'Teigtaschen');
    expect(kitchen.tickets, hasLength(1));
    expect(
      [for (final l in kitchen.tickets.single.lines) l.name],
      ['Teigtaschen'],
    );
  });

  testWidgets('"Bestellt" zeigt Runde 1 und 2 mit Uhrzeit; ohne "Neu" steht '
      '"Zahlen" statt "Bestellen"', (t) async {
    await _pump(t);
    await _round1(t);
    final clock = containerOf(t).read(clockProvider) as FixedClock;
    clock.value = DateTime(2026, 11, 17, 19, 5);
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r2',
      lines: const Cart.empty().add(teigtaschen),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    await _allSlips(t, KitchenSlipState.printed);
    await _openTable(t, 5);

    expect(_in(_key('ordered-round-1'), 'Runde 1, 18:42'), findsOneWidget);
    expect(_in(_key('ordered-round-2'), 'Runde 2, 19:05'), findsOneWidget);
    // Runde 1 steht über Runde 2, "Neu" darunter.
    expect(
      t.getRect(_key('ordered-round-1')).top,
      lessThan(t.getRect(_key('ordered-round-2')).top),
    );
    expect(
      t.getRect(_key('ordered-round-2')).top,
      lessThan(t.getRect(_key('new-lines')).top),
    );
    final order = (await ordersOf(t).find(tisch5Id))!;
    for (final l in order.lines) {
      expect(_key('ordered-line-${l.id}'), findsOneWidget);
    }
    // Bestellte Zeilen haben kein Plus und kein Minus.
    expect(
      find.descendant(
        of: _key('ordered-lines'),
        matching: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('qty-'),
        ),
      ),
      findsNothing,
    );
    expect(textOf(t, const Key('order-total')), '24,70 €');
    expect(_key('pay-order'), findsOneWidget);
    expect(_key('place-order'), findsNothing);

    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    expect(_key('place-order'), findsOneWidget);
    expect(_key('pay-order'), findsNothing);
    // Die große Taste bleibt an ihrer Stelle.
    expect(t.getRect(_key('place-order')).height, greaterThanOrEqualTo(64));
  });

  testWidgets('zwei schnelle Tipps auf "Bestellen": eine Runde, ein Zettel', (
    t,
  ) async {
    final kitchen = await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await t.tap(_key('place-order'));
    await t.tap(_key('place-order'));
    await t.pumpAndSettle();

    expect(_key('tables-screen'), findsOneWidget);
    expect(await _count(t, 'order_lines'), 1);
    expect(await _count(t, 'kitchen_slips'), 1);
    expect(kitchen.tickets, hasLength(1));
    expect((await _onlyOrder(t)).rounds, hasLength(1));
  });

  testWidgets('"Tische" mit Zeilen in "Neu": Kachel "Nicht bestellt"; wieder '
      'öffnen: die Zeilen stehen da; die Küche hat nichts', (t) async {
    final kitchen = await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tap(t, 'back-to-tables');

    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_tile(5), 'Nicht bestellt'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(cartOf(t).isEmpty, isTrue, reason: 'der Sofort-Bon ist leer');

    await _openTable(t, 5);
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Cola 0,33 l'), findsOneWidget);
    expect(_key('ordered-lines'), findsNothing);
    expect(kitchen.tickets, isEmpty);
    expect(await _count(t, 'order_lines'), 0);
    expect(await _count(t, 'kitchen_slips'), 0);
  });

  testWidgets('leere Bestellung verlassen: der Tisch bleibt frei, keine Zeile '
      'in orders', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    expect(_key('place-order'), findsOneWidget);
    // Nichts zu bestellen: die Taste tut nichts.
    await _tap(t, 'place-order');
    expect(_key('order-header'), findsOneWidget);
    await _tap(t, 'back-to-tables');
    expect(await _count(t, 'orders'), 0);
    final texts = find.descendant(of: _tile(5), matching: find.byType(Text));
    expect(texts, findsOneWidget);

    // Ebenso eine neue Bestellung an der Theke.
    await _tap(t, 'new-counter-order');
    expect(textOf(t, const Key('order-header')), 'Theke 1');
    await _tap(t, 'back-to-tables');
    expect(await _count(t, 'orders'), 0);
    expect(_key('counter-tile-1'), findsNothing);

    // Eine Zeile dazu und wieder weg: der Tisch bleibt frei.
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    final line = cartOf(t).lines.single;
    await _tap(t, 'qty-minus-${line.lineId}');
    await _tap(t, 'back-to-tables');
    expect(await _count(t, 'orders'), 0);
  });

  testWidgets('Küchendrucker aus: Runde gespeichert, Kachel "Küchenbon '
      'fehlt", in der Bestellung der Hinweis; "Drucken" druckt, Hinweis weg', (
    t,
  ) async {
    final kitchen = await _pump(t);
    kitchen.next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');

    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsOneWidget);
    expect((await _onlyOrder(t)).rounds, hasLength(1));
    expect((await _slips(t)).single.state, KitchenSlipState.failed);

    await _openTable(t, 5);
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(
      _in(
        _key('kitchen-missing'),
        'Ein Küchenbon für Tisch 5 ist nicht gedruckt. Bitte in der Küche '
        'nachsehen.',
      ),
      findsOneWidget,
    );
    // Der Hinweis steht unter dem Kopf und über "Bestellt".
    expect(
      t.getRect(_key('kitchen-missing')).top,
      greaterThan(t.getRect(_key('order-header')).bottom),
    );
    expect(
      t.getRect(_key('kitchen-missing')).bottom,
      lessThanOrEqualTo(t.getRect(_key('ordered-lines')).top),
    );
    for (final k in ['kitchen-missing-print', 'kitchen-missing-hide']) {
      expect(t.getSize(_key(k)).height, greaterThanOrEqualTo(48), reason: k);
    }

    kitchen.next = const PrintOutcome.ok();
    await _tap(t, 'kitchen-missing-print');
    expect(_key('kitchen-missing'), findsNothing);
    expect(kitchen.tickets, hasLength(2));
    expect((await _slips(t)).single.state, KitchenSlipState.printed);
  });

  testWidgets('"Ausblenden" nimmt den Hinweis weg, ohne zu drucken', (t) async {
    final kitchen = await _pump(t);
    await _round1(t);
    await _allSlips(t, KitchenSlipState.failed);
    await _openTable(t, 5);
    expect(_key('kitchen-missing'), findsOneWidget);

    await _tap(t, 'kitchen-missing-hide');
    expect(_key('kitchen-missing'), findsNothing);
    expect(kitchen.tickets, isEmpty);
    expect((await _slips(t)).single.state, KitchenSlipState.hidden);
  });

  testWidgets('Neustart mit Zettel pending: Hinweis steht da, nichts druckt '
      'von selbst', (t) async {
    final kitchen = await _pump(t);
    // Zwei Runden, deren Zettel warten (der Druck kam nie zu Ende).
    await tisch5(ordersOf(t), staff: await staffOf(t));
    expect(
      [for (final s in await _slips(t)) s.state],
      [KitchenSlipState.pending, KitchenSlipState.pending],
    );

    await pumpKassa(t, sameDatabase: true);
    await _openTable(t, 5);
    expect(_key('kitchen-missing'), findsOneWidget);
    // Der älteste zuerst, die übrigen gezählt.
    expect(
      _in(_key('kitchen-missing'), 'Weitere Küchenbons nicht gedruckt: 1'),
      findsOneWidget,
    );
    await t.pumpAndSettle();
    expect(kitchen.tickets, isEmpty);
    expect(kitchen.calls, isEmpty);

    await _tap(t, 'kitchen-missing-print');
    expect(kitchen.tickets, hasLength(1));
    expect(kitchen.tickets.single.lines.first.name, 'Cola 0,33 l');
    // Der zweite bleibt und wird nun allein gezeigt.
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(
      _in(_key('kitchen-missing'), 'Weitere Küchenbons nicht gedruckt: 1'),
      findsNothing,
    );
  });

  testWidgets('"Küchenbon noch einmal" druckt KOPIE', (t) async {
    final kitchen = await _pump(t);
    await _round1(t);
    // Runde 2 nur mit Getränken: nichts für die Küche.
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r2',
      lines: const Cart.empty().add(cola),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    await _allSlips(t, KitchenSlipState.printed);
    await _openTable(t, 5);
    expect(_key('round-reprint'), findsNothing);

    // Runde 2 hatte nichts für die Küche: kein "Küchenbon noch einmal".
    await _tapInList(t, 'ordered-round-2');
    expect(_key('round-reprint'), findsNothing);

    await _tapInList(t, 'ordered-round-1');
    expect(_key('round-reprint'), findsOneWidget);
    expect(_in(_key('round-reprint'), 'Küchenbon noch einmal'), findsOneWidget);
    expect(t.getSize(_key('round-reprint')).height, greaterThanOrEqualTo(48));
    await _tapInList(t, 'round-reprint');
    expect(kitchen.tickets, hasLength(1));
    expect(kitchen.tickets.single.kind, KitchenTicketKind.copy);
    expect(kitchen.tickets.single.banner, 'KOPIE');
    expect(
      [for (final l in kitchen.tickets.single.lines) l.name],
      ['Huhn Bowl'],
    );
    // Es schreibt nichts.
    expect(
      [for (final s in await _slips(t)) s.state],
      [KitchenSlipState.printed],
    );
    expect(_key('round-reprint'), findsNothing);

    // Küche aus: keine Taste.
    await setSettings(t, (s) => s.copyWith(kitchenMode: KitchenMode.off));
    await _tapInList(t, 'ordered-round-1');
    expect(_key('round-reprint'), findsNothing);
  });

  testWidgets('erstes "Bestellen" des Tages öffnet den Kassentag', (t) async {
    await _pump(t);
    final days = containerOf(t).read(dayRepositoryProvider);
    expect(await days.openDay(), isNull);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    // Bonieren allein öffnet keinen Tag.
    expect(await days.openDay(), isNull);
    await _tap(t, 'place-order');
    final day = await days.openDay();
    expect(day, isNotNull);
    final order = (await ordersOf(t).forBons()).single;
    final events = await ordersOf(t).events(order.id);
    expect(events, isNotEmpty);
    for (final e in events) {
      expect(e.businessDayId, day!.id);
    }
  });

  testWidgets('keine Taste für Rabatt, Pfand zurück, Gutschein, Bar, Karte in '
      'der Bestellung', (t) async {
    await _pump(t);
    await setSettings(
      t,
      (s) => s.copyWith(
        discountAccess: FeatureAccess.all,
        depositReturnAccess: FeatureAccess.all,
        voucherEnabled: true,
        openAmountAccess: FeatureAccess.all,
      ),
    );
    await _round1(t);
    await _allSlips(t, KitchenSlipState.printed);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    for (final k in [
      'discount-button',
      'deposit-return-button',
      'voucher-button',
      'more-button',
      'pay-voucher',
      'pay-cash',
      'pay-card',
      'clear-cart',
      'order-more-button',
      'cart-lines',
    ]) {
      expect(_key(k), findsNothing, reason: k);
    }
    // Ein Tipp auf die Zeile in "Neu" öffnet keinen Rabatt.
    await t.tap(_in(_key('new-lines'), 'Teigtaschen'));
    await t.pumpAndSettle();
    expect(_key('discount-sheet'), findsNothing);
    expect(_key('new-lines'), findsOneWidget);

    // Der freie Betrag geht wie heute über die Taste am Bon.
    expect(_key('open-amount-button'), findsOneWidget);
    await _tap(t, 'open-amount-button');
    await _tap(t, 'open-rate-20');
    await tapKeys(t, '3');
    await _tap(t, 'open-amount-add');
    expect(
      cartOf(t).lines.where((l) => isOpenAmountItemId(l.item.id)),
      hasLength(1),
    );
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());
    expect(_key('new-lines'), findsOneWidget);
  });

  testWidgets('"Neu" leeren: Rückgängig bringt die Zeilen zurück', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapInList(t, 'clear-new');
    expect(cartOf(t).isEmpty, isTrue);
    expect(_key('undo-toast'), findsOneWidget);
    await _tap(t, 'undo');
    expect(cartOf(t).lines, hasLength(2));
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
  });

  testWidgets('"Bestellen" scheitert beim Speichern: die Bestellung bleibt '
      'offen, "Neu" unverändert; der nächste Versuch gelingt', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    // Inzwischen sitzt an Tisch 5 schon eine andere Bestellung.
    await ordersOf(t).saveDraft(
      orderId: 'andere',
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty().add(cola),
      staff: await staffOf(t),
    );
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');

    expect(_key('order-header'), findsOneWidget);
    expect(_key('tables-screen'), findsNothing);
    expect(
      find.text('Der Bon konnte nicht gespeichert werden. Bitte noch einmal.'),
      findsOneWidget,
    );
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    expect(await _count(t, 'order_lines'), 0);

    await ordersOf(t).saveDraft(
      orderId: 'andere',
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty(),
      staff: await staffOf(t),
    );
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    expect(await _count(t, 'order_lines'), 1);
  });

  testWidgets('Zurück des Tablets in der Bestellung: zur Übersicht', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_tile(5), 'Nicht bestellt'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
  });

  testWidgets('gesperrt oder zu Ende, während sie offen ist: zurück zur '
      'Übersicht', (t) async {
    await _pump(t);
    final order = await _round1(t);
    await _allSlips(t, KitchenSlipState.printed);
    await _openTable(t, 5);
    expect(_key('order-header'), findsOneWidget);
    await ordersOf(t).lockForPayment(cart: billOf(order), paymentId: 'z-1');
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());

    // Frei und wieder offen; dann storniert jemand alles: zu Ende.
    await ordersOf(t).unlockByPayment('z-1');
    await t.pumpAndSettle();
    await _openTable(t, 5);
    expect(_key('order-header'), findsOneWidget);
    await ordersOf(t).cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: await staffOf(t),
      kitchenOn: false,
    );
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
  });

  testWidgets('Abmelden und Anmelden lässt die Bestellung stehen; die nächste '
      'Runde trägt die Person von dann', (t) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    containerOf(t).read(sessionProvider.notifier).logout();
    await t.pumpAndSettle();
    await typePin(t, '4711');
    await t.pumpAndSettle();
    await _openTable(t, 5);
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    await _tap(t, 'place-order');
    expect((await _onlyOrder(t)).rounds.single.staffName, 'Chef');
  });

  testWidgets('"Bestellt": storniert durchgestrichen mit Grund, bezahlt mit '
      '"bezahlt"; ein Tipp auf eine Zeile ruft onTapLine', (t) async {
    final at = DateTime(2026, 11, 17, 18, 42);
    OrderLine line(
      String id,
      String name, {
      int ordered = 1,
      int cancelled = 0,
      int paid = 0,
    }) => OrderLine(
      id: id,
      orderId: 'o',
      roundId: 'r1',
      round: 1,
      position: 0,
      snapshot: OrderLineSnapshot(
        itemId: id,
        name: name,
        priceCents: 650,
        taxRate: TaxRate.reduced1,
        depositCents: 0,
        categoryId: 'snacks',
      ),
      forKitchen: true,
      orderedQuantity: ordered,
      cancelledQuantity: cancelled,
      paidQuantity: paid,
      createdAt: at,
      staffId: 'anna',
      staffName: 'Anna',
    );
    final order = Order(
      id: 'o',
      kind: OrderKind.table,
      number: 5,
      state: OrderState.open,
      openedAt: at,
      openedById: 'anna',
      openedByName: 'Anna',
      lines: [
        line('a', 'Teigtaschen', ordered: 2, cancelled: 1),
        line('b', 'Ramen', ordered: 3, paid: 1),
        line('c', 'Sushi', ordered: 1, cancelled: 1),
      ],
      cancelReasons: const {
        'a': [CancelReason.wrongEntry],
        'c': [CancelReason.soldOut],
      },
    );
    final tapped = <String>[];
    await pumpApp(
      t,
      SingleChildScrollView(
        child: SizedBox(
          width: 392,
          child: OrderedLines(order: order, onTapLine: (l) => tapped.add(l.id)),
        ),
      ),
      overrides: await memoryOverrides(),
    );
    await t.pumpAndSettle();

    final a = _key('ordered-line-a');
    expect(_in(a, 'Falsch boniert'), findsOneWidget);
    final c = _key('ordered-line-c');
    expect(_in(c, 'Ist aus'), findsOneWidget);
    // Durchgestrichen: das stornierte Stück von Sushi.
    final struck = find.descendant(
      of: c,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.data == 'Sushi' &&
            w.style?.decoration == TextDecoration.lineThrough,
      ),
    );
    expect(struck, findsOneWidget);
    expect(_in(_key('ordered-line-b'), '1 bezahlt'), findsOneWidget);
    // Offen: 1 Teigtaschen + 2 Ramen; Sushi ohne Preis.
    expect(_in(a, '6,50 €'), findsOneWidget);
    expect(_in(_key('ordered-line-b'), '13,00 €'), findsOneWidget);

    await t.tap(_in(_key('ordered-line-b'), 'Ramen'));
    await t.pump();
    expect(tapped, ['b']);
    expect(t.getSize(_key('ordered-line-b')).height, greaterThanOrEqualTo(48));
  });

  testWidgets('"Zahlen" ruft onPay mit der Bestellung', (t) async {
    final paid = <Order>[];
    final tables = <int>[];
    await pumpApp(
      t,
      KassaScreen(
        mode: OrderMode(
          orderId: tisch5Id,
          kind: OrderKind.table,
          number: 5,
          onTables: () => tables.add(1),
          onPay: paid.add,
        ),
      ),
      overrides: await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
    );
    final container = ProviderScope.containerOf(
      t.element(find.byType(KassaScreen)),
    );
    await container.read(sessionProvider.notifier).login('1234');
    final repo = container.read(settingsRepositoryProvider);
    await repo.save(
      (await repo.current()).copyWith(registerKind: RegisterKind.restaurant),
    );
    await t.pumpAndSettle();
    final staff = container.read(sessionProvider)!;
    final order = await tisch5(
      container.read(orderRepositoryProvider),
      staff: staff,
    );
    container
        .read(cartProvider.notifier)
        .editOrder(
          orderId: tisch5Id,
          kind: OrderKind.table,
          number: 5,
          draft: const Cart.empty(),
        );
    await t.pumpAndSettle();

    expect(_key('pay-order'), findsOneWidget);
    await _tap(t, 'pay-order');
    expect(paid, hasLength(1));
    expect(paid.single.id, order.id);
    expect(paid.single.openCents, 2470);
    expect(tables, isEmpty);
  });

  for (final language in AppLanguage.values) {
    testWidgets('${language.name}, große Schrift, 1024 x 600: kein Überlauf', (
      t,
    ) async {
      await _pump(
        t,
        size: const Size(1024, 600),
        textScale: 1.3,
        language: language,
      );
      final orders = ordersOf(t);
      final order = await tisch5(orders, staff: await staffOf(t));
      await cancelOne(orders, order, 'cola');
      await _allSlips(t, KitchenSlipState.failed);
      await orders.saveDraft(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        draft: const Cart.empty().add(teigtaschen).add(cola),
        staff: await staffOf(t),
      );
      await t.pumpAndSettle();
      await _openTable(t, 5);
      expect(_key('kitchen-missing'), findsOneWidget);
      _expectClean(t, '${language.name}: Bestellung');
      await _tapInList(t, 'ordered-round-1');
      expect(_key('round-reprint'), findsOneWidget);
      _expectClean(t, '${language.name}: Küchenbon noch einmal');
      // Die große Taste bleibt im Bild und groß genug.
      final place = t.getRect(_key('place-order'));
      expect(place.bottom, lessThanOrEqualTo(600));
      expect(place.height, greaterThanOrEqualTo(64));
      // Ohne "Neu": "Zahlen".
      await _tapInList(t, 'clear-new');
      expect(_key('pay-order'), findsOneWidget);
      _expectClean(t, '${language.name}: Zahlen');
    });
  }

  // Fix-Runde 1.

  testWidgets('Beträge wie am Bon: Zeilen in "Bestellt" und "Neu" ohne Pfand, '
      'darunter "davon Pfand", Zeilen plus Pfand ergeben die Summe', (t) async {
    await _pump(t);
    await _round1(t);
    await _allSlips(t, KitchenSlipState.printed);
    await ordersOf(t).saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty().add(cola),
      staff: await staffOf(t),
    );
    await t.pumpAndSettle();
    await _openTable(t, 5);

    final order = (await ordersOf(t).find(tisch5Id))!;
    final colas = lineOfItem(order, 'cola');
    // 2 × Cola 2,90 € (ohne 0,25 € Pfand je Stück), Huhn Bowl 11,90 €.
    expect(_in(_key('ordered-line-${colas.id}'), '5,80 €'), findsOneWidget);
    expect(_in(_key('ordered-line-${colas.id}'), '6,30 €'), findsNothing);
    final bowl = lineOfItem(order, 'huhn-bowl');
    expect(_in(_key('ordered-line-${bowl.id}'), '11,90 €'), findsOneWidget);
    expect(_in(_key('new-lines'), '2,90 €'), findsOneWidget);
    // Pfand: 2 × 0,25 bestellt plus 0,25 in "Neu".
    expect(textOf(t, const Key('cart-deposit')), 'davon Pfand 0,75 €');
    expect(textOf(t, const Key('order-total')), '21,35 €');
    expect(580 + 1190 + 290 + 75, 2135);

    // "Neu" leer: nur noch das Pfand der bestellten Cola.
    await _tapInList(t, 'clear-new');
    expect(textOf(t, const Key('cart-deposit')), 'davon Pfand 0,50 €');
    expect(textOf(t, const Key('order-total')), '18,20 €');
  });

  testWidgets('ohne Pfand an der Bestellung: keine Zeile "davon Pfand"', (
    t,
  ) async {
    await _pump(t);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(textOf(t, const Key('order-total')), '6,50 €');
    expect(_key('cart-deposit'), findsNothing);
  });

  testWidgets('Tipps während "Bestellen" speichert ändern nichts; danach steht '
      'kein Entwurf an der Bestellung, wieder geöffnet ist "Neu" leer', (
    t,
  ) async {
    final gates = _Gates();
    await _pump(t, gates: gates);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    final line = cartOf(t).lines.single;

    gates.place = Completer<void>();
    await t.tap(_key('place-order'));
    await t.pump();
    // Die ganze Kassa nimmt keinen Tipp: Artikel, Plus, "Leeren".
    await t.tap(_key('item-teigtaschen'), warnIfMissed: false);
    await t.pump();
    await t.tap(_key('qty-plus-${line.lineId}'), warnIfMissed: false);
    await t.pump();
    await t.tap(_key('clear-new'), warnIfMissed: false);
    await t.pump();
    expect(cartOf(t).lines, hasLength(1));
    expect(cartOf(t).lines.single.quantity, 1);
    expect(cartOf(t).lines.single.item.id, 'teigtaschen');

    gates.place!.complete();
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    final order = await _onlyOrder(t);
    expect(order.draft.isEmpty, isTrue, reason: 'kein Entwurf');
    expect(order.rounds.single.lines.single.snapshot.name, 'Teigtaschen');
    expect(_in(_tile(5), 'Nicht bestellt'), findsNothing);

    await _openTable(t, 5);
    expect(
      find.descendant(of: _key('new-lines'), matching: find.byType(Text)),
      findsOneWidget,
    );
    expect(_in(_key('new-lines'), 'Noch nichts Neues'), findsOneWidget);
    expect(_key('pay-order'), findsOneWidget);
  });

  testWidgets('Speisekarte ändert sich gleich nach gelungenem "Bestellen": '
      'kein Entwurf an der Bestellung', (t) async {
    final gates = _Gates();
    await _pump(t, gates: gates);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    // Die neue Speisekarte kommt beim Bon an, solange er noch an der
    // Bestellung steht (die Runde ist da schon gespeichert).
    gates.afterPlace = () async {
      await containerOf(t)
          .read(catalogRepositoryProvider)
          .updateItem('teigtaschen', priceCents: 700);
      for (var i = 0; i < 50; i++) {
        if (cartOf(t).lines.first.unitPriceCents == 700) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(cartOf(t).lines.first.unitPriceCents, 700);
    };

    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    final order = await _onlyOrder(t);
    expect(order.rounds, hasLength(1));
    expect(order.draft.isEmpty, isTrue, reason: 'kein Entwurf');
    expect(_in(_tile(5), 'Nicht bestellt'), findsNothing);
    await _openTable(t, 5);
    expect(_in(_key('new-lines'), 'Noch nichts Neues'), findsOneWidget);
  });

  testWidgets('ein Speichern des Entwurfs, das noch läuft, wenn "Bestellen" '
      'getippt wird, füllt den geleerten Entwurf nicht wieder', (t) async {
    final gates = _Gates();
    await _pump(t, gates: gates);
    await _openTable(t, 5);
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    // Das nächste Speichern des Entwurfs hängt; gleich danach "Bestellen".
    gates.save = Completer<void>();
    await tapItem(t, 'cola');
    await t.pump();
    await t.tap(_key('place-order'));
    await t.pump();
    gates.save!.complete();
    gates.save = null;
    await t.pumpAndSettle();

    expect(_key('tables-screen'), findsOneWidget);
    final order = await _onlyOrder(t);
    expect(order.draft.isEmpty, isTrue, reason: 'kein Entwurf');
    expect(
      [for (final l in order.rounds.single.lines) l.snapshot.name],
      ['Teigtaschen', 'Cola 0,33 l'],
    );
    await _openTable(t, 5);
    expect(_in(_key('new-lines'), 'Noch nichts Neues'), findsOneWidget);
  });

  for (final size in const [Size(1280, 800), Size(1024, 600)]) {
    testWidgets('öffnen mit "Neu" (${size.width.toInt()} x '
        '${size.height.toInt()}): keine Überschrift oben halb angeschnitten, '
        '"Neu" ganz zu sehen', (t) async {
      await _pump(t, size: size);
      final orders = ordersOf(t);
      final placed = await tisch5(orders, staff: await staffOf(t));
      await cancelOne(orders, placed, 'cola');
      await _allSlips(t, KitchenSlipState.printed);
      await orders.saveDraft(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        draft: const Cart.empty()
            .add(teigtaschen)
            .add(cola)
            .add(huhnBowl, options: [xxl, nudeln]),
        staff: await staffOf(t),
      );
      await t.pumpAndSettle();
      await _openTable(t, 5);

      final view = t.getRect(_key('order-scroll'));
      final titles = find.descendant(
        of: _key('order-scroll'),
        matching: find.byWidgetPredicate((w) => w is OrderListTitle),
      );
      expect(titles, findsWidgets);
      for (final e in titles.evaluate()) {
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        expect(
          r.top >= view.top - 0.5 || r.bottom <= view.top + 0.5,
          isTrue,
          reason: 'Überschrift $r am oberen Rand $view angeschnitten',
        );
      }
      final newTitle = find.byWidgetPredicate(
        (w) => w is OrderSectionTitle && w.current,
      );
      expect(t.getRect(newTitle).top, greaterThanOrEqualTo(view.top - 0.5));
      expect(
        t.getRect(_key('new-lines')).bottom,
        lessThanOrEqualTo(view.bottom + 0.5),
      );
      // Passt nicht alles, ist die Liste wirklich gerollt.
      final position = t
          .state<ScrollableState>(
            find.descendant(
              of: _key('order-scroll'),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      expect(position.pixels, greaterThan(0));
    });
  }
}
