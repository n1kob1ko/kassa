// Stufe 3a, Task 14: die fehlenden und schwachen Tests aus Stufe 2 (Spec 5.5
// Punkt 17). Alles läuft über die echten Bildschirme und die echte
// Datenbank im Speicher; nur Drucker, Kartenleser und Küche sind falsche
// Geräte.

import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/receipt_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/discount.dart';
import 'package:kassa/domain/feature_access.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/settings_pump.dart';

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

/// Bons, deren Abschluss als Kartenzahlung scheitert (die Karte ist da schon
/// belastet).
class _FailingReceipts extends ReceiptRepository {
  _FailingReceipts(super.db, super.clock, super.days);

  @override
  Future<Receipt> finalizeCardSale({
    required String saleId,
    required Cart cart,
    required Staff staff,
    required String provider,
    String? txCode,
    String? cardScheme,
    String? cardLast4,
    int cashPartCents = 0,
    int tipCents = 0,
    bool allowOverdraw = false,
  }) async => throw StateError('Datenbank voll');
}

/// Bestellungen, deren "Bestellen" die Runde schreibt und danach scheitert
/// (die Antwort geht verloren); jede [roundId] steht in [rounds].
class _LostAnswer extends OrderRepository {
  _LostAnswer(super.db, super.clock, super.days);

  final rounds = <String>[];
  bool failNext = true;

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
    rounds.add(roundId);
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
    if (failNext) {
      failNext = false;
      throw StateError('Antwort weg');
    }
    return placed;
  }
}

/// Bestellungen, deren Storno einer Zeile ein Test aufhält oder scheitern
/// lässt; [calls] zählt die Aufrufe.
class _HeldCancel extends OrderRepository {
  _HeldCancel(super.db, super.clock, super.days);

  int calls = 0;
  Completer<void>? hold;
  Object? failWith;

  @override
  Future<({Order order, KitchenSlip? slip})> cancel(
    String orderId, {
    required String lineId,
    required int quantity,
    required CancelReason reason,
    required Staff staff,
    required bool kitchenOn,
  }) async {
    calls++;
    await hold?.future;
    final error = failWith;
    if (error != null) throw error;
    return super.cancel(
      orderId,
      lineId: lineId,
      quantity: quantity,
      reason: reason,
      staff: staff,
      kitchenOn: kitchenOn,
    );
  }
}

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant mit 12 Tischen, Drucker eingerichtet, Küchenbon am Bondrucker
/// (falscher Dienst); Uhr 17.11.2026 18:42. [extra] kommt zu den
/// Ersatzteilen dazu.
Future<_Kitchen> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  List<Override> extra = const [],
}) async {
  final kitchen = _Kitchen();
  await pumpKassa(
    t,
    size: size,
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
      kitchenServiceProvider.overrideWithValue(kitchen),
      ...extra,
    ],
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
  return kitchen;
}

/// Tisch 5 aus [tisch5] (offen 24,70 €, 4 Stück); alle Zettel gedruckt.
Future<Order> _tisch5(WidgetTester t, _Kitchen kitchen) async {
  final order = await tisch5(ordersOf(t), staff: await staffOf(t));
  await _slipsPrinted(t, order.id);
  kitchen.tickets.clear();
  kitchen.calls.clear();
  await t.pumpAndSettle();
  return order;
}

Future<void> _slipsPrinted(WidgetTester t, String orderId) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(orderId)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
}

Future<Order> _stored(WidgetTester t, [String id = tisch5Id]) async =>
    (await ordersOf(t).find(id))!;

/// Je Artikel von Tisch 5 wie viel offen und bezahlt ist.
Future<Map<String, (int, int)>> _units(WidgetTester t) async => {
  for (final l in (await _stored(t)).lines)
    l.snapshot.itemId: (l.openQuantity, l.paidQuantity),
};

/// Tisch 5 öffnen, "Zahlen", "Alles": die Zahl-Ansicht.
Future<void> _payAll(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  expect(_key('order-pay-header'), findsOneWidget);
}

Future<int> _count(WidgetTester t, String table) async =>
    (await queryRows(t, 'SELECT COUNT(*) AS n FROM $table')).single['n']! as int;

/// Die Anzahl der Einträge der Art [kind] im Protokoll von Tisch 5.
Future<int> _events(WidgetTester t, OrderEventKind kind) async => [
  for (final e in await ordersOf(t).events(tisch5Id))
    if (e.kind == kind) e,
].length;

/// Jede Tippfläche ([Pressable]) in [root] ist mindestens 48 dp hoch und
/// breit; es gibt mindestens [atLeast] davon.
void _expectBigTaps(WidgetTester t, String root, {int atLeast = 1}) {
  final taps = find.descendant(
    of: _key(root),
    matching: find.byType(Pressable),
  );
  expect(taps, findsAtLeastNWidgets(atLeast), reason: root);
  for (final e in taps.evaluate()) {
    final size = t.getSize(find.byWidget(e.widget));
    expect(
      size.height,
      greaterThanOrEqualTo(48),
      reason: '$root: ${e.widget.key} Höhe',
    );
    expect(
      size.width,
      greaterThanOrEqualTo(48),
      reason: '$root: ${e.widget.key} Breite',
    );
  }
}

void main() {
  testWidgets('abgelehnte Karte bei einem Bon aus einer Bestellung: Sperre '
      'weg, pending weg, Stück weiter offen', (t) async {
    final kitchen = await _pump(t);
    await _tisch5(t, kitchen);
    final draftBefore = await draftOf(t);
    await _payAll(t);
    terminalOf(t).next = const CardFailed(CardFailure.declined);
    await _tap(t, 'pay-card');

    // Das Terminal wurde gefragt und hat abgelehnt.
    expect(terminalOf(t).payments.single.amountCents, 2470);
    expect(
      _in(_key('card-message'), 'Die Kartenzahlung wurde nicht abgeschlossen.'),
      findsOneWidget,
    );
    // Die Sperre ist weg, die offene Zahlung auch, nichts ist bezahlt.
    expect((await _stored(t)).isLocked, isFalse);
    expect(await _count(t, 'pending_card_payments'), 0);
    expect(await _count(t, 'receipts'), 0);
    expect(await _count(t, 'order_payments'), 0);
    expect(await _units(t), {
      'cola': (2, 0),
      'huhn-bowl': (1, 0),
      'teigtaschen': (1, 0),
    });
    expect(_key('unclear-card'), findsNothing);
    expect(_key('order-pay-header'), findsOneWidget);
    expect(await draftOf(t), draftBefore);

    // Frei: dieselbe Zahl-Ansicht nimmt die nächste Karte.
    terminalOf(t).next = const CardPaid(txCode: 'TX2');
    await _tap(t, 'pay-card');
    expect(await _count(t, 'receipts'), 1);
    expect((await _stored(t)).state, OrderState.closed);
  });

  testWidgets('Karte bezahlt, aber finalizeCardSale wirft: Sperre bleibt, '
      'Zahlung unklar', (t) async {
    final kitchen = await _pump(
      t,
      extra: [
        receiptRepositoryProvider.overrideWith(
          (ref) => _FailingReceipts(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          ),
        ),
      ],
    );
    await _tisch5(t, kitchen);
    await _payAll(t);
    terminalOf(t).next = const CardPaid(txCode: 'TX1');
    await _tap(t, 'pay-card');

    // Bezahlt ist bezahlt: das Terminal hat 24,70 € gebucht, die Kassa
    // weiß es nicht sicher und fragt.
    expect(terminalOf(t).payments.single.amountCents, 2470);
    expect(_key('unclear-card'), findsOneWidget);
    expect(textOf(t, const Key('unclear-order')), 'Tisch 5');
    final pending = await queryRows(
      t,
      'SELECT order_id, state FROM pending_card_payments',
    );
    expect(pending, [
      {'order_id': tisch5Id, 'state': 'unknown'},
    ]);
    // Die Bestellung bleibt gesperrt, kein Bon, kein Stück bezahlt.
    final paymentId = (await queryRows(
      t,
      'SELECT id FROM pending_card_payments',
    )).single['id'];
    expect((await _stored(t)).lockedByPaymentId, paymentId);
    expect(await _count(t, 'receipts'), 0);
    expect(await _count(t, 'order_payments'), 0);
    expect(await _units(t), {
      'cola': (2, 0),
      'huhn-bowl': (1, 0),
      'teigtaschen': (1, 0),
    });
    expect(_in(_key('table-tile-5'), 'Kartenzahlung offen'), findsOneWidget);
    // Die Zahl-Ansicht ist weg, die Taste "Karte" gibt es nicht mehr: eine
    // zweite Karte lässt sich nicht starten, das Terminal wurde nur einmal
    // gefragt.
    expect(_key('pay-card'), findsNothing);
    expect(terminalOf(t).payments, hasLength(1));
  });

  testWidgets('Rabatt und Gutschein-Einlösen im Entwurf einer Bestellung '
      'werden abgelehnt', (t) async {
    final kitchen = await _pump(t);
    await setSettings(
      t,
      (s) => s.copyWith(discountAccess: FeatureAccess.all, voucherEnabled: true),
    );
    await _tisch5(t, kitchen);
    await _tap(t, 'table-tile-5');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());
    // Am Bildschirm gibt es dafür keine Taste.
    for (final k in ['discount-button', 'pay-voucher', 'voucher-redeem-go']) {
      expect(_key(k), findsNothing, reason: k);
    }

    final register = containerOf(t).read(cartProvider.notifier);
    final before = cartOf(t);
    final lineId = before.lines.single.lineId;
    final stored = (await _stored(t)).draft.toJson();
    register.setLineDiscount(
      lineId,
      const Discount.percent(10, DiscountReason.regular),
    );
    register.setReceiptDiscount(
      const Discount.percent(10, DiscountReason.regular),
    );
    register.applyVoucher(
      const AppliedVoucher(voucherId: 'v1', code: '12345678', balanceCents: 500),
    );
    await t.pumpAndSettle();
    expect(identical(cartOf(t), before), isTrue);
    expect(cartOf(t).discount, isNull);
    expect(cartOf(t).lines.single.discount, isNull);
    expect(cartOf(t).vouchers, isEmpty);
    expect((await _stored(t)).draft.toJson(), stored);

    // Gegenprobe: in der Zahl-Ansicht derselben Bestellung gehen sie.
    await _tap(t, 'clear-new');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    expect(containerOf(t).read(cartTargetProvider), isA<OrderPaymentTarget>());
    final payRegister = containerOf(t).read(cartProvider.notifier);
    payRegister.setReceiptDiscount(
      const Discount.percent(10, DiscountReason.regular),
    );
    expect(cartOf(t).discount, isNotNull);
  });

  testWidgets('"Bestellen" scheitert beim Speichern, zweiter Tipp: dieselbe '
      'roundId geht an placeRound (genau eine Runde)', (t) async {
    late _LostAnswer orders;
    await _pump(
      t,
      extra: [
        orderRepositoryProvider.overrideWith((ref) {
          orders = _LostAnswer(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          );
          return orders;
        }),
      ],
    );
    await _tap(t, 'table-tile-5');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();

    // Die Runde ist geschrieben, die Antwort kommt nie an.
    await _tap(t, 'place-order');
    expect(
      find.text('Der Bon konnte nicht gespeichert werden. Bitte noch einmal.'),
      findsOneWidget,
    );
    expect(_key('order-header'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
    expect(orders.rounds, hasLength(1));

    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    expect(orders.rounds, hasLength(2));
    expect(orders.rounds[1], orders.rounds[0]);
    final order = (await ordersOf(t).find(
      (await queryRows(t, 'SELECT id FROM orders')).single['id']! as String,
    ))!;
    expect(order.rounds, hasLength(1));
    expect(
      [for (final l in order.lines) (l.snapshot.itemId, l.orderedQuantity)],
      [('teigtaschen', 1)],
    );
    expect(await _count(t, 'kitchen_slips'), 1);
  });

  testWidgets('zweiter Tipp auf "Stornieren", während gespeichert wird: ein '
      'Eintrag; Speicherfehler zeigt cancel-failed', (t) async {
    late _HeldCancel orders;
    final kitchen = await _pump(
      t,
      extra: [
        orderRepositoryProvider.overrideWith((ref) {
          orders = _HeldCancel(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          );
          return orders;
        }),
      ],
    );
    final order = await _tisch5(t, kitchen);
    final colaLine = _key('ordered-line-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'table-tile-5');

    // Zwei schnelle Tipps, das Speichern hängt.
    await t.tap(colaLine);
    await t.pumpAndSettle();
    expect(_key('cancel-sheet'), findsOneWidget);
    await _tap(t, 'cancel-reason-wrongEntry');
    orders.hold = Completer<void>();
    await t.tap(_key('cancel-confirm'));
    await t.pump();
    await t.tap(_key('cancel-confirm'), warnIfMissed: false);
    await t.pump();
    expect(orders.calls, 1);
    orders.hold!.complete();
    orders.hold = null;
    await t.pumpAndSettle();
    expect(orders.calls, 1);
    expect(_key('cancel-sheet'), findsNothing);
    expect(await _events(t, OrderEventKind.lineCancelled), 1);
    expect(lineOfItem(await _stored(t), 'cola').cancelledQuantity, 1);

    // Das Speichern scheitert: der Hinweis, nichts geschrieben, das Blatt
    // bleibt und nimmt den nächsten Versuch.
    orders.failWith = StateError('Datenbank voll');
    await t.tap(colaLine);
    await t.pumpAndSettle();
    await _tap(t, 'cancel-reason-wrongEntry');
    await _tap(t, 'cancel-confirm');
    expect(orders.calls, 2);
    expect(_key('cancel-failed'), findsOneWidget);
    expect(
      find.text('Der Bon konnte nicht gespeichert werden. Bitte noch einmal.'),
      findsOneWidget,
    );
    expect(_key('cancel-sheet'), findsOneWidget);
    expect(await _events(t, OrderEventKind.lineCancelled), 1);
    expect(lineOfItem(await _stored(t), 'cola').cancelledQuantity, 1);

    orders.failWith = null;
    await _tap(t, 'cancel-confirm');
    expect(orders.calls, 3);
    expect(_key('cancel-sheet'), findsNothing);
    expect(await _events(t, OrderEventKind.lineCancelled), 2);
    expect(lineOfItem(await _stored(t), 'cola').cancelledQuantity, 2);
  });

  testWidgets('"Bestellen" nach einem Tischwechsel druckt "Tisch 8"', (
    t,
  ) async {
    final kitchen = await _pump(t);
    await _tisch5(t, kitchen);
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    await _tap(t, 'move-table-8');
    expect(textOf(t, const Key('order-header')), 'Tisch 8');
    expect(kitchen.tickets.single.note, 'Tisch 5 ist jetzt Tisch 8');
    kitchen.tickets.clear();
    kitchen.calls.clear();

    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);

    // Genau ein Zettel für die neue Runde, mit dem neuen Namen.
    expect(kitchen.calls, ['ticket:Tisch 8']);
    final ticket = kitchen.tickets.single;
    expect(ticket.orderName, 'Tisch 8');
    expect(ticket.note, isNull);
    expect(ticket.kind, KitchenTicketKind.order);
    expect([for (final l in ticket.lines) l.name], ['Teigtaschen']);
    expect((await _stored(t)).number, 8);
  });

  testWidgets('gesperrt: Blatt schließt, Kachel "Kartenzahlung offen", '
      'Tischwechsel wirft', (t) async {
    final kitchen = await _pump(t);
    final order = await _tisch5(t, kitchen);
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    expect(_key('order-more-sheet'), findsOneWidget);
    expect(
      t.widget<Pressable>(
        find.descendant(
          of: _key('order-more-move'),
          matching: find.byType(Pressable),
        ),
      ).onTap,
      isNotNull,
      reason: 'ohne Sperre geht die Taste',
    );
    final before = await ordersOf(t).events(tisch5Id);

    // Eine Kartenzahlung sperrt die Bestellung, während das Blatt offen ist.
    await ordersOf(t).lockForPayment(cart: billOf(order), paymentId: 'karte-1');
    await t.pumpAndSettle();
    expect(_key('order-more-sheet'), findsNothing);
    expect(_key('order-more-move'), findsNothing);
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('table-tile-5'), 'Kartenzahlung offen'), findsOneWidget);

    // Ein Tipp auf die Kachel öffnet nichts, an Tisch 8 ist nichts passiert.
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    expect(_key('order-header'), findsNothing);
    await expectLater(
      ordersOf(t).moveToTable(
        tisch5Id,
        8,
        staff: await staffOf(t),
        kitchenOn: true,
      ),
      throwsA(isA<OrderLockedException>()),
    );
    final after = await _stored(t);
    expect((after.kind, after.number), (OrderKind.table, 5));
    expect(after.lockedByPaymentId, 'karte-1');
    expect((await ordersOf(t).events(tisch5Id)).length, before.length);
    expect(kitchen.tickets, isEmpty);
    expect(kitchen.calls, isEmpty);
  });

  testWidgets('Bon-Detail eines stornierten Bons aus einer Bestellung zeigt '
      'den Zustand "storniert"', (t) async {
    await _pump(t);
    final staff = await staffOf(t);
    final order = await tableOrder(ordersOf(t), number: 5, staff: staff);
    await _slipsPrinted(t, order.id);
    final bon = await containerOf(t)
        .read(receiptRepositoryProvider)
        .finalizeCashSale(
          saleId: 'bon-tisch-5',
          cart: billOf(order),
          givenCents: billOf(order).totalCents,
          staff: staff,
        );
    await containerOf(t)
        .read(receiptRepositoryProvider)
        .voidReceipt(bon.id, staff: staff);
    await t.pumpAndSettle();
    // Der Bon ist storniert, die Stück stehen wieder offen: "offen".
    await t.tap(_key('tab-Bons'));
    await t.pumpAndSettle();
    await _tap(t, 'bons-tab-orders');
    expect(_in(_key('order-row-$tisch5Id'), 'offen'), findsOneWidget);

    // Dann wird alles storniert: zu Ende, nichts bezahlt.
    await ordersOf(t).cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: staff,
      kitchenOn: false,
    );
    await t.pumpAndSettle();
    final stored = await _stored(t);
    expect(stored.state, OrderState.closed);
    expect(stored.lines.every((l) => l.paidQuantity == 0), isTrue);
    expect(_in(_key('order-row-$tisch5Id'), 'storniert'), findsOneWidget);
    expect(_in(_key('order-row-$tisch5Id'), 'offen'), findsNothing);

    await _tap(t, 'order-row-$tisch5Id');
    expect(_key('order-log'), findsOneWidget);
    // Die Pille in der Liste und die im Kopf des Protokolls (über ihm).
    final pills = find.text('storniert');
    expect(pills, findsNWidgets(2));
    final logTop = t.getTopLeft(_key('order-log')).dy;
    expect(
      [for (final e in pills.evaluate()) t.getTopLeft(find.byWidget(e.widget)).dy]
          .where((y) => y < logTop),
      hasLength(1),
    );
    expect(find.text('offen'), findsNothing);
    expect(find.text('bezahlt'), findsNothing);
    expect(find.text('Bon ${bon.number} storniert'), findsOneWidget);
    // Zu Ende nach der Zahlung, wieder geöffnet durch den Storno des Bons,
    // zu Ende nach "Alles Offene stornieren".
    expect(find.text('Wieder geöffnet'), findsOneWidget);
    expect(find.text('Zu Ende'), findsNWidgets(2));
    expect(t.takeException(), isNull);
  });

  testWidgets('"Nächste Rechnung" mit genau einem Stück führt zu '
      '"Getrennt"', (t) async {
    await _pump(t);
    final staff = await staffOf(t);
    // Zwei Stück: eine Cola und eine Teigtasche.
    final order = await tableOrder(ordersOf(t), number: 5, staff: staff);
    await _slipsPrinted(t, order.id);
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _tap(t, 'split-table-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'split-continue');
    expect(_key('order-pay-header'), findsOneWidget);
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(_key('next-bill'), findsOneWidget);
    expect(_key('order-done'), findsNothing);

    await _tap(t, 'next-bill');
    // Genau ein Stück ist noch offen: es geht trotzdem zu "Getrennt".
    expect(_key('split-screen'), findsOneWidget);
    expect(_key('order-pay-header'), findsNothing);
    final rest = lineOfItem(await _stored(t), 'teigtaschen');
    expect(rest.openQuantity, 1);
    expect(_key('split-table-${rest.id}'), findsOneWidget);
    expect(_key('split-table-${lineOfItem(order, 'cola').id}'), findsNothing);
    expect(await _count(t, 'receipts'), 1);

    // Von dort weiter wie immer: alles auf die Rechnung, zahlen, fertig.
    await _tap(t, 'split-take-all');
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(_key('order-done'), findsOneWidget);
    expect((await _stored(t, order.id)).state, OrderState.closed);
    expect(await _count(t, 'receipts'), 2);
  });

  testWidgets('Tippflächen ab 48 dp: Blatt "Mehr", Blatt "Zahlen", "Tisch '
      'wechseln", Karte "Tische"', (t) async {
    final kitchen = await _pump(t, size: const Size(1024, 600));
    await _tisch5(t, kitchen);
    await _tap(t, 'table-tile-5');

    await _tap(t, 'order-more');
    _expectBigTaps(t, 'order-more-sheet', atLeast: 3);
    await _tap(t, 'order-more-move');
    _expectBigTaps(t, 'move-table-sheet', atLeast: 8);
    await _tap(t, 'move-table-back');
    await _tap(t, 'order-more-back');

    await _tap(t, 'pay-order');
    _expectBigTaps(t, 'pay-choice', atLeast: 3);

    // Die Karte "Tische" der Einstellungen.
    await pumpSettings(t, size: const Size(1024, 600));
    await _tap(t, 'register-kind-restaurant');
    expect(_key('tables-section'), findsOneWidget);
    _expectBigTaps(t, 'tables-section', atLeast: 4);
  });
}
