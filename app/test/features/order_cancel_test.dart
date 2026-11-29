// Bestelltes stornieren (Task 11, Spec 5.5): ein Tipp auf eine Zeile in
// "Bestellt" öffnet das Blatt "Stornieren" mit Menge und Grund; "Alles
// Offene stornieren" mit Rückfrage; "Nur Chef".

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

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

/// Hält jedes Speichern des Entwurfs an, solange [save] gesetzt und offen
/// ist.
class _HeldDrafts extends OrderRepository {
  _HeldDrafts(super.db, super.clock, super.days);

  Completer<void>? save;

  @override
  Future<void> saveDraft({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
    required Staff staff,
  }) async {
    await save?.future;
    return super.saveDraft(
      orderId: orderId,
      kind: kind,
      number: number,
      draft: draft,
      staff: staff,
    );
  }
}

/// Restaurant mit 12 Tischen, Küchenbon am Bondrucker; Getränke gehen nicht
/// in die Küche. Mit [held] laufen die Bestellungen über [_HeldDrafts].
Future<_Kitchen> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
  bool chefOnly = false,
  void Function(_HeldDrafts orders)? held,
}) async {
  final k = _Kitchen();
  await pumpRestaurant(
    t,
    size: size,
    textScale: textScale,
    extra: [
      kitchenServiceProvider.overrideWithValue(k),
      if (held != null)
        orderRepositoryProvider.overrideWith((ref) {
          final orders = _HeldDrafts(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          );
          held(orders);
          return orders;
        }),
    ],
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
      language: language,
      orderCancelChefOnly: chefOnly,
    ),
  );
  return k;
}

/// Tisch 5: Runde 1 (2 × Cola, Huhn Bowl XXL mit Nudeln), Runde 2
/// (Teigtaschen); Cola ohne Küche. Offen 24,70 €, 4 Stück. Die Zettel der
/// Runden sind gedruckt.
Future<Order> _tisch5(WidgetTester t, _Kitchen kitchen) async {
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r1',
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  final placed = await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r2',
    lines: const Cart.empty().add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(tisch5Id)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
  kitchen.tickets.clear();
  await t.pumpAndSettle();
  return placed.order;
}

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _openTable(WidgetTester t, int n) async {
  await t.tap(_key('table-tile-$n'));
  await t.pumpAndSettle();
}

/// Tippt die bestellte Zeile mit dem Artikel [itemId]; rollt sie vorher ins
/// Bild.
Future<void> _tapLine(WidgetTester t, Order order, String itemId) async {
  final f = _key('ordered-line-${lineOfItem(order, itemId).id}');
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Rollt das Blatt, bis [key] zu sehen ist, und tippt es.
Future<void> _tapInSheet(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await _tap(t, key);
}

Future<Order> _stored(WidgetTester t, [String id = tisch5Id]) async =>
    (await ordersOf(t).find(id))!;

Future<int> _slipCount(WidgetTester t) async =>
    (await containerOf(t)
            .read(kitchenSlipRepositoryProvider)
            .forOrder(tisch5Id))
        .length;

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
  testWidgets('1 von 2 Cola mit "Ist aus": Zeile zeigt 1 offen und 1 '
      'durchgestrichen mit "Ist aus", Summe 21,55', (t) async {
    final kitchen = await _pump(t);
    final order = await _tisch5(t, kitchen);
    await _openTable(t, 5);
    await _tapLine(t, order, 'cola');
    expect(_key('cancel-sheet'), findsOneWidget);
    expect(textOf(t, const Key('cancel-quantity')), '1');

    await _tap(t, 'cancel-reason-soldOut');
    await _tap(t, 'cancel-confirm');

    expect(_key('cancel-sheet'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    final row = _key('ordered-line-${lineOfItem(order, 'cola').id}');
    expect(_in(row, 'Ist aus'), findsOneWidget);
    expect(_in(row, '1×'), findsNWidgets(2));
    final struck = find.descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.data == 'Cola 0,33 l' &&
            w.style?.decoration == TextDecoration.lineThrough,
      ),
    );
    expect(struck, findsOneWidget);
    expect(textOf(t, const Key('order-total')), '21,55 €');
    // Ein Storno lässt sich nicht zurücknehmen: kein Rückgängig.
    expect(find.text('Rückgängig'), findsNothing);

    final stored = await _stored(t);
    final cola = lineOfItem(stored, 'cola');
    expect(cola.cancelledQuantity, 1);
    expect(cola.openQuantity, 1);
    expect(stored.cancelReasons[cola.id], [CancelReason.soldOut]);
    expect(stored.state, OrderState.open);
    expect(t.takeException(), isNull);
  });

  testWidgets('ohne Grund ist "Stornieren" gesperrt; Plus geht nur bis zur '
      'offenen Menge', (t) async {
    final kitchen = await _pump(t);
    final order = await _tisch5(t, kitchen);
    await _openTable(t, 5);
    await _tapLine(t, order, 'cola');

    // Minus bei 1 tut nichts.
    await _tap(t, 'cancel-minus');
    expect(textOf(t, const Key('cancel-quantity')), '1');
    await _tap(t, 'cancel-plus');
    expect(textOf(t, const Key('cancel-quantity')), '2');
    await _tap(t, 'cancel-plus');
    expect(textOf(t, const Key('cancel-quantity')), '2', reason: 'offen: 2');

    // Ohne Grund: nichts geschieht.
    await _tap(t, 'cancel-confirm');
    expect(_key('cancel-sheet'), findsOneWidget);
    expect(lineOfItem(await _stored(t), 'cola').cancelledQuantity, 0);

    // Die Gründe als große Tasten.
    for (final r in ['wrongEntry', 'guestDeclined', 'soldOut', 'complaint']) {
      expect(
        t.getSize(_key('cancel-reason-$r')).height,
        greaterThanOrEqualTo(48),
      );
    }
    expect(_in(_key('cancel-reason-wrongEntry'), 'Falsch boniert'), findsOne);
    expect(
      _in(_key('cancel-reason-guestDeclined'), 'Gast will es nicht mehr'),
      findsOne,
    );
    expect(_in(_key('cancel-reason-soldOut'), 'Ist aus'), findsOne);
    expect(_in(_key('cancel-reason-complaint'), 'Reklamation'), findsOne);
    expect(t.getSize(_key('cancel-minus')).height, greaterThanOrEqualTo(48));
    expect(t.getSize(_key('cancel-plus')).height, greaterThanOrEqualTo(48));

    await _tap(t, 'cancel-reason-wrongEntry');
    await _tap(t, 'cancel-confirm');
    final cola = lineOfItem(await _stored(t), 'cola');
    expect(cola.cancelledQuantity, 2);
    expect(cola.openQuantity, 0);
    // Ohne Küche: kein Zettel.
    expect(kitchen.tickets, isEmpty);
  });

  testWidgets('Zeile für die Küche: Zettel STORNO mit "Tisch 5"; Cola (ohne '
      'Küche): kein Zettel', (t) async {
    final kitchen = await _pump(t);
    final order = await _tisch5(t, kitchen);
    final slipsBefore = await _slipCount(t);
    await _openTable(t, 5);

    await _tapLine(t, order, 'huhn-bowl');
    await _tap(t, 'cancel-reason-complaint');
    await _tap(t, 'cancel-confirm');

    expect(kitchen.tickets, hasLength(1));
    final ticket = kitchen.tickets.single;
    expect(ticket.banner, 'STORNO');
    expect(ticket.orderName, 'Tisch 5');
    expect([for (final l in ticket.lines) l.name], ['Huhn Bowl']);
    expect(ticket.lines.single.quantity, 1);
    expect(await _slipCount(t), slipsBefore + 1);
    final slip = (await containerOf(
      t,
    ).read(kitchenSlipRepositoryProvider).forOrder(tisch5Id)).last;
    expect(slip.state, KitchenSlipState.printed);

    await _tapLine(t, order, 'cola');
    await _tap(t, 'cancel-reason-wrongEntry');
    await _tap(t, 'cancel-confirm');
    expect(
      kitchen.tickets,
      hasLength(1),
      reason: 'Cola geht nicht in die Küche',
    );
    expect(await _slipCount(t), slipsBefore + 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('"Nur Chef": Mitarbeiter sieht den Hinweis, Chef das Blatt', (
    t,
  ) async {
    final kitchen = await _pump(t, chefOnly: true);
    final order = await _tisch5(t, kitchen);
    await _openTable(t, 5);

    // Angemeldet ist Anna (Mitarbeiterin).
    await _tapLine(t, order, 'cola');
    expect(_key('cancel-chef-only'), findsOneWidget);
    expect(
      _in(_key('cancel-chef-only'), 'Nur der Chef storniert Bestelltes.'),
      findsOneWidget,
    );
    expect(_key('cancel-sheet'), findsNothing);
    expect(_key('cancel-confirm'), findsNothing);
    expect(_key('cancel-all-open'), findsNothing);
    expect(t.getSize(_key('cancel-chef-only-back')).height, greaterThan(47));
    await _tap(t, 'cancel-chef-only-back');
    expect(_key('cancel-chef-only'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);

    await containerOf(t).read(sessionProvider.notifier).login('4711');
    await t.pumpAndSettle();
    expect(_key('order-panel'), findsOneWidget);
    await _tapLine(t, order, 'cola');
    expect(_key('cancel-sheet'), findsOneWidget);
    expect(_key('cancel-chef-only'), findsNothing);
  });

  testWidgets('"Alles Offene stornieren" mit Rückfrage und "Nicht bezahlt": '
      'Bestellung zu Ende, zurück zur Übersicht, Tisch frei', (t) async {
    final kitchen = await _pump(t);
    final order = await _tisch5(t, kitchen);
    await _openTable(t, 5);
    await _tapLine(t, order, 'cola');

    await _tapInSheet(t, 'cancel-all-open');
    expect(
      find.text(
        'Alle 4 offenen Stück stornieren? Das lässt sich nicht '
        'zurücknehmen.',
      ),
      findsOneWidget,
    );
    // "Zurück" führt zum Blatt der Zeile.
    await _tap(t, 'cancel-all-back');
    expect(_key('cancel-quantity'), findsOneWidget);
    expect(_key('cancel-all-confirm'), findsNothing);
    await _tapInSheet(t, 'cancel-all-open');

    // "Nicht bezahlt" ist vorgewählt; die vier anderen gehen auch.
    for (final r in CancelReason.values) {
      expect(_key('cancel-reason-${r.name}'), findsOneWidget);
    }
    await _tapInSheet(t, 'cancel-all-confirm');

    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('table-tile-5'), '24,70 €'), findsNothing);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    final stored = await _stored(t);
    expect(stored.state, OrderState.closed);
    expect(stored.hasOpen, isFalse);
    for (final l in stored.lines) {
      expect(l.cancelledQuantity, l.orderedQuantity);
      expect(stored.cancelReasons[l.id], [CancelReason.notPaid]);
    }
    // Ein Zettel STORNO mit allem für die Küche.
    expect(kitchen.tickets, hasLength(1));
    expect(kitchen.tickets.single.banner, 'STORNO');
    expect(
      [for (final l in kitchen.tickets.single.lines) l.name],
      ['Huhn Bowl', 'Teigtaschen'],
    );
    // Der Tisch ist frei: ein Tipp öffnet eine neue, leere Bestellung.
    await _openTable(t, 5);
    expect(_key('ordered-lines'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('"Alles Offene stornieren" mit anderem Grund', (t) async {
    final kitchen = await _pump(t);
    final order = await _tisch5(t, kitchen);
    await _openTable(t, 5);
    await _tapLine(t, order, 'teigtaschen');
    await _tapInSheet(t, 'cancel-all-open');
    await _tapInSheet(t, 'cancel-reason-guestDeclined');
    await _tapInSheet(t, 'cancel-all-confirm');
    expect(_key('tables-screen'), findsOneWidget);
    final stored = await _stored(t);
    for (final l in stored.lines) {
      expect(stored.cancelReasons[l.id], [CancelReason.guestDeclined]);
    }
  });

  testWidgets('letztes offenes Stück storniert: zurück zur Übersicht', (
    t,
  ) async {
    final kitchen = await _pump(t);
    final placed = await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(teigtaschen),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    await t.pumpAndSettle();
    kitchen.tickets.clear();
    await _openTable(t, 5);
    await _tapLine(t, placed.order, 'teigtaschen');
    await _tap(t, 'cancel-reason-wrongEntry');
    await _tap(t, 'cancel-confirm');

    expect(_key('tables-screen'), findsOneWidget);
    expect((await _stored(t)).state, OrderState.closed);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(t.takeException(), isNull);
  });

  testWidgets('letztes offenes Stück mit Zeilen in "Neu": die Bestellung '
      'bleibt offen, "Neu" bleibt unverändert', (t) async {
    late _HeldDrafts orders;
    final kitchen = await _pump(t, held: (o) => orders = o);
    final placed = await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(teigtaschen),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    await t.pumpAndSettle();
    kitchen.tickets.clear();
    await _openTable(t, 5);
    // Das Speichern des Entwurfs läuft noch, wenn "Stornieren" getippt
    // wird: der Storno wartet darauf und sieht die Zeilen unter "Neu".
    final save = orders.save = Completer<void>();
    await tapItem(t, 'cola');
    await tapItem(t, 'cola');
    await _tapLine(t, placed.order, 'teigtaschen');
    await _tap(t, 'cancel-reason-wrongEntry');
    await t.tap(_key('cancel-confirm'));
    await t.pump();
    expect(
      lineOfItem((await _stored(t)), 'teigtaschen').cancelledQuantity,
      0,
      reason: 'wartet auf das Speichern des Entwurfs',
    );
    save.complete();
    await t.pumpAndSettle();

    expect(_key('order-panel'), findsOneWidget);
    expect(_key('tables-screen'), findsNothing);
    expect(_in(_key('new-lines'), 'Cola 0,33 l'), findsOneWidget);
    expect(cartOf(t).lines.single.quantity, 2);
    final stored = await _stored(t);
    expect(stored.state, OrderState.open);
    expect(stored.hasOpen, isFalse);
    expect(stored.draft.lines.single.item.id, 'cola');
    expect(stored.draft.lines.single.quantity, 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('letztes offenes Stück mit Zeilen in "Neu" storniert, dann '
      '"Neu" mit Minus geleert: die Bestellung ist zu Ende, zurück zur '
      'Übersicht, Tisch 5 frei', (t) async {
    final kitchen = await _pump(t);
    final placed = await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(teigtaschen),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    await t.pumpAndSettle();
    kitchen.tickets.clear();
    await _openTable(t, 5);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tapLine(t, placed.order, 'teigtaschen');
    await _tap(t, 'cancel-reason-wrongEntry');
    await _tap(t, 'cancel-confirm');
    expect(_key('order-panel'), findsOneWidget);
    expect((await _stored(t)).state, OrderState.open);

    final line = cartOf(t).lines.single;
    await _tap(t, 'qty-minus-${line.lineId}');

    expect(_key('tables-screen'), findsOneWidget);
    final stored = await _stored(t);
    expect(stored.state, OrderState.closed);
    expect([
      for (final e in await ordersOf(t).events(tisch5Id))
        if (e.kind == OrderEventKind.closed) e,
    ], hasLength(1));
    expect(_in(_key('table-tile-5'), '0,00 €'), findsNothing);
    expect(_in(_key('table-tile-5'), 'Nicht bestellt'), findsNothing);
    expect(await ordersOf(t).openCount(), 0);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(t.takeException(), isNull);
  });

  testWidgets('nichts offen, "Neu" liest sich leer (Artikel gelöscht): ein '
      'Tipp auf die Kachel beendet die Bestellung, die Übersicht bleibt', (
    t,
  ) async {
    final kitchen = await _pump(t);
    final orders = ordersOf(t);
    final anna = await staffOf(t);
    final placed = await orders.placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(teigtaschen),
      staff: anna,
      kitchenOn: false,
      kitchenSkipCategories: {cola.categoryId},
    );
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: Cart.empty().add(catalog.item('mochi')),
      staff: anna,
    );
    await orders.cancel(
      tisch5Id,
      lineId: placed.order.lines.single.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: anna,
      kitchenOn: false,
    );
    await containerOf(t)
        .read(databaseProvider)
        .customStatement("DELETE FROM items WHERE id = 'mochi'");
    await t.pumpAndSettle();
    expect((await _stored(t)).state, OrderState.open);

    await _openTable(t, 5);
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('order-panel'), findsNothing);
    expect((await _stored(t)).state, OrderState.closed);
    expect(await orders.openCount(), 0);
    expect(_in(_key('table-tile-5'), 'Nicht bestellt'), findsNothing);
    expect(kitchen.tickets, isEmpty);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(t.takeException(), isNull);
  });

  testWidgets('bezahlte Zeile: Tipp öffnet nichts', (t) async {
    final kitchen = await _pump(t);
    final order = await _tisch5(t, kitchen);
    final container = containerOf(t);
    await container
        .read(saleServiceProvider)
        .completeCash(
          saleId: 'bezahlt-1',
          cart: billOf(order, {'teigtaschen': 1}),
          givenCents: 10000,
          staff: await staffOf(t),
        );
    // Cola ganz storniert.
    await ordersOf(t).cancel(
      tisch5Id,
      lineId: lineOfItem(order, 'cola').id,
      quantity: 2,
      reason: CancelReason.wrongEntry,
      staff: await staffOf(t),
      kitchenOn: false,
    );
    await t.pumpAndSettle();
    await _openTable(t, 5);

    await _tapLine(t, order, 'teigtaschen');
    expect(_key('cancel-sheet'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    await _tapLine(t, order, 'cola');
    expect(_key('cancel-sheet'), findsNothing);
    // Die Bowl ist noch offen: ihr Tipp öffnet das Blatt.
    await _tapLine(t, order, 'huhn-bowl');
    expect(_key('cancel-sheet'), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('${language.name}, große Schrift, 1024 x 600: kein Überlauf', (
      t,
    ) async {
      final kitchen = await _pump(
        t,
        size: const Size(1024, 600),
        textScale: 1.3,
        language: language,
      );
      final order = await _tisch5(t, kitchen);
      await _openTable(t, 5);
      await _tapLine(t, order, 'huhn-bowl');
      expect(_key('cancel-sheet'), findsOneWidget);
      _expectClean(t, '${language.name}: Blatt');
      final confirm = t.getRect(_key('cancel-confirm'));
      expect(confirm.bottom, lessThanOrEqualTo(600));
      expect(confirm.height, greaterThanOrEqualTo(64));
      await _tapInSheet(t, 'cancel-reason-guestDeclined');
      _expectClean(t, '${language.name}: Grund gewählt');
      await _tapInSheet(t, 'cancel-all-open');
      _expectClean(t, '${language.name}: Alles Offene');
      final all = t.getRect(_key('cancel-all-confirm'));
      expect(all.bottom, lessThanOrEqualTo(600));
      await _tap(t, 'cancel-all-back');

      await setSettings(t, (s) => s.copyWith(orderCancelChefOnly: true));
      await _tap(t, 'cancel-back');
      await _tapLine(t, order, 'huhn-bowl');
      expect(_key('cancel-chef-only'), findsOneWidget);
      _expectClean(t, '${language.name}: Nur Chef');
    });
  }
}
