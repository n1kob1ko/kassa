// Stufe 2, Task 19 (Spec 7 "Geld" und "Küche"): ein ganzer Abend im
// Restaurant über die echten Bildschirme. Jeder Schritt ist ein Tipp auf eine
// Taste; nur das Prüfen am Ende liest die Datenbank. Die Küche druckt am
// Bondrucker (echter Küchendienst, falscher Zeichner, der jeden Zettel
// mitschreibt). Alle Schalter aus 1a und 1b sind an, die Kassa ist in
// Betrieb (Signatur) und gekoppelt (digitaler Beleg).

import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/domain/cart.dart' show voucherSaleItemId;
import 'package:kassa/domain/feature_access.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../data/order_payment_test.dart' show statesOf;
import '../support/cash_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/digital_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/signature_pump.dart';

final MonoImage _tinyImage = MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));

/// Jeder Zettel, den die Küche zeichnet, in der Reihenfolge.
final _tickets = <KitchenTicket>[];

/// Der Zeichner der Küche schreibt mit, statt zu zeichnen.
Override _recordingRenderer() => kitchenImageRendererProvider.overrideWithValue(
  (ticket, {required widthDots}) async {
    _tickets.add(ticket);
    return _tinyImage;
  },
);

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

/// Die [index]-te Zeile mit einem Schlüssel, der mit [prefix] beginnt und
/// [text] enthält (etwa `split-table-` und "Cola 0,33 l").
Finder _row(String prefix, String text, {int index = 0}) => find
    .ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith(prefix);
      }),
    )
    .at(index);

/// Der erste Schlüssel, der mit [prefix] beginnt.
Finder _first(String prefix) => find.byWidgetPredicate((w) {
  final k = w.key;
  return k is ValueKey<String> && k.value.startsWith(prefix);
}).first;

// ---------------------------------------------------------------- Aufbau

/// Restaurant mit 12 Tischen, Bondrucker, Küche am Bondrucker (Getränke
/// nicht), alle Schalter aus 1a und 1b an, Kassa in Betrieb und gekoppelt.
/// Anna ist angemeldet.
Future<void> _pumpEvening(WidgetTester t) async {
  _tickets.clear();
  await pumpKassa(
    t,
    overrides: await serverKassaOverrides(
      base: [
        ...await memoryOverrides(
          clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
        ),
        ...fakeSignatureOverrides(FakeSignatureUnit()),
        _recordingRenderer(),
      ],
    ),
  );
  await seedLive(t);
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
      // 1a
      splitPaymentEnabled: true,
      cardTipEnabled: true,
      discountAccess: FeatureAccess.all,
      openAmountAccess: FeatureAccess.all,
      // 1b
      depositReturnAccess: FeatureAccess.all,
      voucherEnabled: true,
      invoiceEnabled: true,
      receiptMode: ReceiptMode.printAndDigital,
    ),
  );
  await pairRegister(t);
  await t.pumpAndSettle();
  expect(_key('tables-screen'), findsOneWidget);
}

// ------------------------------------------------------------- Schritte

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

/// Tippt die Artikel [ids] an (die Huhn Bowl XXL mit Nudeln als
/// `huhn-bowl`) und "Bestellen": zurück in der Übersicht.
Future<void> _order(WidgetTester t, List<String> ids) async {
  for (final id in ids) {
    if (id == 'huhn-bowl') {
      await _bowl(t);
    } else {
      await tapItem(t, id);
      await t.pumpAndSettle();
    }
  }
  await _tap(t, 'place-order');
  expect(_key('tables-screen'), findsOneWidget, reason: 'nach Bestellen');
}

/// Ein Gutschein über 10,00 unter "Sofort kassieren", bar; zurück in der
/// Übersicht. Gibt den Code vom gedruckten Abschnitt zurück.
Future<String> _sellVoucher(WidgetTester t) async {
  await _tap(t, 'instant-sale');
  // Mit allen drei Schaltern (freier Betrag, Pfand zurück, Gutschein) liegt
  // der Gutschein unter "Mehr".
  await _tap(t, 'more-button');
  await _tap(t, 'more-voucher');
  await _tap(t, 'voucher-preset-1000');
  await _tap(t, 'voucher-add');
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  await _tap(t, 'next-customer');
  await _tap(t, 'back-to-tables');
  expect(_key('tables-screen'), findsOneWidget);
  return printerOf(t).voucherSlips.single.voucher.code;
}

/// Tisch 5, Runde 1: 2 × Cola, Huhn Bowl XXL mit Nudeln.
Future<void> _tisch5Round1(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _order(t, ['cola', 'cola', 'huhn-bowl']);
}

/// Tisch 5, Runde 2: 2 × Teigtaschen, 1 × Cola.
Future<void> _tisch5Round2(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _order(t, ['teigtaschen', 'teigtaschen', 'cola']);
}

/// Tisch 5: 1 Teigtaschen storniert, "Gast will es nicht mehr".
Future<void> _tisch5CancelOne(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _tapFinder(t, _row('ordered-line-', 'Teigtaschen'));
  expect(_key('cancel-sheet'), findsOneWidget);
  expect(textOf(t, const Key('cancel-quantity')), '1');
  await _tap(t, 'cancel-reason-guestDeclined');
  await _tap(t, 'cancel-confirm');
  expect(_key('cancel-sheet'), findsNothing);
  await _tap(t, 'back-to-tables');
}

/// Theke 1: Teigtaschen und Cola bestellt, gleich "Zahlen", "Alles", bar
/// passend, "Fertig".
Future<void> _counterPaidCash(WidgetTester t) async {
  await _tap(t, 'new-counter-order');
  expect(textOf(t, const Key('order-header')), contains('Theke 1'));
  await _order(t, ['teigtaschen', 'cola']);
  await _tap(t, 'counter-tile-1');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  expect(textOf(t, const Key('order-pay-header')), 'Theke 1');
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  await _tap(t, 'order-done');
  expect(_key('tables-screen'), findsOneWidget);
  expect(_key('counter-tile-1'), findsNothing);
}

/// Tisch 5 wechselt auf Tisch 8.
Future<void> _moveTo8(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _tap(t, 'order-more');
  await _tap(t, 'order-more-move');
  await _tap(t, 'move-table-8');
  expect(textOf(t, const Key('order-header')), contains('Tisch 8'));
}

/// Tisch 8 (noch offen): Zwischenrechnung, zurück zur Übersicht.
Future<void> _interim(WidgetTester t) async {
  await _tap(t, 'order-more');
  await _tap(t, 'order-more-interim');
  expect(_key('order-panel'), findsOneWidget);
  await _tap(t, 'back-to-tables');
  expect(_in(_key('table-tile-8'), 'Zwischenrechnung'), findsOneWidget);
}

/// Legt in "Getrennt" je Name in [names] ein Stück nach rechts (bei zwei
/// Zeilen mit demselben Namen die erste) und tippt "Weiter".
Future<void> _splitTake(WidgetTester t, List<String> names) async {
  expect(_key('split-screen'), findsOneWidget);
  for (final n in names) {
    await _tapFinder(t, _row('split-table-', n));
  }
  await _tap(t, 'split-continue');
  expect(textOf(t, const Key('order-pay-header')), 'Tisch 8');
}

/// Rechnung A: 1 Cola, 1 Teigtaschen, 10 % Stammgast auf den Bon, bar
/// passend. Danach "Nächste Rechnung".
Future<void> _billCashWithDiscount(WidgetTester t) async {
  await _splitTake(t, ['Cola 0,33 l', 'Teigtaschen']);
  await _tap(t, 'discount-button');
  await _tap(t, 'discount-reason-regular');
  await _tap(t, 'discount-percent-10');
  await _tap(t, 'discount-apply');
  expect(_key('receipt-discount'), findsOneWidget);
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  await _tap(t, 'next-bill');
}

/// Rechnung B: die Huhn Bowl mit Karte, Trinkgeld über den ersten
/// Vorschlag. Danach "Nächste Rechnung".
Future<void> _billCardWithTip(WidgetTester t) async {
  await _splitTake(t, ['Huhn Bowl']);
  await _tap(t, 'pay-card');
  await _tapFinder(t, _first('tip-pays-'));
  await _tap(t, 'tip-go');
  expect(terminalOf(t).payments, hasLength(1));
  expect(_key('tip-done'), findsOneWidget);
  await _tap(t, 'next-bill');
}

/// Rechnung C: der Rest (2 × Cola) mit dem Gutschein [code]. Danach
/// "Fertig".
Future<void> _billVoucher(WidgetTester t, String code) async {
  expect(_key('split-screen'), findsOneWidget);
  await _tap(t, 'split-take-all');
  await _tap(t, 'split-continue');
  await _tap(t, 'pay-voucher');
  await tapKeys(t, code.split('').join(' '));
  await t.pumpAndSettle();
  // Deckt der Gutschein alles, schließt "Einlösen" den Bon gleich ab.
  await _tap(t, 'voucher-redeem-go');
  expect(_key('paid-by-voucher'), findsOneWidget);
  await _tap(t, 'order-done');
  expect(_key('tables-screen'), findsOneWidget);
  expect(_in(_key('table-tile-8'), 'Zwischenrechnung'), findsNothing);
}

/// In "Bons" den Bon mit [number] stornieren; zurück zur Kassa.
Future<void> _voidReceipt(WidgetTester t, int number) async {
  await _tap(t, 'tab-Bons');
  await _tap(t, 'receipt-$number');
  await _tap(t, 'void-receipt');
  expect(
    textOf(t, const Key('void-reopens-hint')),
    'Die Zeilen stehen danach wieder offen an Tisch 8.',
  );
  await _tap(t, 'confirm-void');
  await _tap(t, 'tab-Kassa');
  expect(_key('tables-screen'), findsOneWidget);
}

/// Tisch 8 noch einmal: "Zahlen", "Alles", bar passend, "Fertig".
Future<void> _payRestCash(WidgetTester t) async {
  await _tap(t, 'table-tile-8');
  expect(_key('order-panel'), findsOneWidget, reason: 'Tisch 8 bleibt offen');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  await _tap(t, 'order-done');
  expect(_key('tables-screen'), findsOneWidget);
}

/// Der Chef meldet sich an und öffnet den Abschluss.
Future<void> _openCloseAsChef(WidgetTester t) async {
  await containerOf(t).read(sessionProvider.notifier).login('4711');
  await t.pumpAndSettle();
  await _tap(t, 'tab-Abschluss');
}

/// Wechselgeld 0, das Soll gezählt, 0 in der Lade, "Tag abschließen".
Future<void> _closeDay(WidgetTester t) async {
  await tapKeys(t, '0');
  await _tap(t, 'set-float');
  final expected = textOf(t, const Key('expected-cash'));
  final digits = expected.replaceAll(RegExp(r'[^0-9,]'), '');
  await tapKeys(t, digits.split('').join(' '));
  await _tap(t, 'count-next');
  await tapKeys(t, '0');
  await _tap(t, 'close-day');
  expect(find.text('Der Tag ist abgeschlossen.'), findsOneWidget);
}

// ---------------------------------------------------------------- Prüfen

/// Kennungen aller Bestellungen.
Future<List<String>> _orderIds(WidgetTester t) async => [
  for (final r in await queryRows(t, 'SELECT id FROM orders ORDER BY rowid'))
    r['id']! as String,
];

/// Kennungen der gültigen Bons (Verkäufe ohne Storno) von [orderId].
Future<List<String>> _validReceipts(WidgetTester t, String orderId) async => [
  for (final r in await queryRows(
    t,
    "SELECT id FROM receipts r WHERE kind = 'sale' AND order_id = '$orderId' "
    'AND NOT EXISTS (SELECT 1 FROM receipts v WHERE v.voids_receipt_id = r.id)',
  ))
    r['id']! as String,
];

/// Jede Zeile für die Küche steht auf genau einem Zettel einer Runde
/// (Kopien zählen nicht): je Name der Bestellung, Artikel und Optionen
/// dieselbe Menge wie bestellt.
Future<void> _expectKitchenOncePerLine(WidgetTester t) async {
  final ordered = <String, int>{};
  for (final id in await _orderIds(t)) {
    final o = (await ordersOf(t).find(id))!;
    for (final l in o.lines) {
      if (l.snapshot.categoryId == cola.categoryId) continue;
      final key = [
        l.snapshot.name,
        for (final opt in l.snapshot.options) opt.name,
      ].join(' / ');
      ordered[key] = (ordered[key] ?? 0) + l.orderedQuantity;
    }
  }
  final printed = <String, int>{};
  for (final ticket in _tickets.where(
    (k) => k.kind == KitchenTicketKind.order,
  )) {
    expect(ticket.orderName, isNotNull);
    expect(ticket.number, isNull);
    for (final l in ticket.lines) {
      final key = [l.name, ...l.options].join(' / ');
      printed[key] = (printed[key] ?? 0) + l.quantity;
    }
  }
  expect(printed, ordered);
  expect(_tickets.where((k) => k.kind == KitchenTicketKind.copy), isEmpty);
  expect(await queryRows(t, 'SELECT DISTINCT state FROM kitchen_slips'), [
    {'state': 'printed'},
  ]);
}

/// Für jede Bestellung: Summe ihrer gültigen Bons (vor Rabatt) ==
/// bestellt − storniert; kein Stück auf zwei gültigen Bons; das Protokoll
/// ergibt den Stand der Datenbank.
Future<void> _expectMoney(WidgetTester t) async {
  for (final id in await _orderIds(t)) {
    final o = (await ordersOf(t).find(id))!;
    expect(o.state, OrderState.closed, reason: id);
    final valid = await _validReceipts(t, id);
    final ids = valid.map((v) => "'$v'").join(', ');
    final beforeDiscount = await queryRows(
      t,
      'SELECT COALESCE(SUM(goods_cents + deposit_cents), 0) AS c '
      'FROM receipts WHERE id IN ($ids)',
    );
    final orderedMinusCancelled = o.lines.fold(
      0,
      (s, l) =>
          s + (l.orderedQuantity - l.cancelledQuantity) * l.unitTotalCents,
    );
    expect(beforeDiscount.single['c'], orderedMinusCancelled, reason: id);
    // Je Zeile: auf den gültigen Bons zusammen genau die bezahlten Stück,
    // und alles ist bezahlt oder storniert.
    final perLine = {
      for (final r in await queryRows(
        t,
        'SELECT order_line_id, SUM(quantity) AS q FROM order_payments '
        'WHERE receipt_id IN ($ids) GROUP BY order_line_id',
      ))
        r['order_line_id']! as String: r['q']! as int,
    };
    for (final l in o.lines) {
      expect(perLine[l.id] ?? 0, l.paidQuantity, reason: '$id ${l.id}');
      expect(
        l.paidQuantity + l.cancelledQuantity,
        l.orderedQuantity,
        reason: '$id ${l.id}',
      );
    }
    // Kein Stück auf zwei gültigen Bons: je Zeile und Bon nie mehr als die
    // Menge der Zeile, und zusammen nie mehr als bezahlt (oben).
    final (db, replay) = await statesOf(ordersOf(t), id);
    expect(replay, db, reason: id);
  }
}

/// Die Summe der gültigen Bons des Tages, wie sie der Abschluss als Umsatz
/// zeigen muss: ohne verkaufte Gutscheine (die sind wie in 1.12.0 kein
/// Umsatz, `receipt_tally.dart`).
Future<int> _validDayTotal(WidgetTester t) async {
  const valid =
      "kind = 'sale' AND NOT EXISTS (SELECT 1 FROM receipts v "
      'WHERE v.voids_receipt_id = r.id)';
  final total =
      (await queryRows(
            t,
            'SELECT COALESCE(SUM(total_cents), 0) AS c FROM receipts r WHERE $valid',
          )).single['c']!
          as int;
  final vouchersSold =
      (await queryRows(
            t,
            'SELECT COALESCE(SUM(l.unit_price_cents * l.quantity), 0) AS c '
            'FROM receipt_lines l JOIN receipts r ON r.id = l.receipt_id '
            "WHERE l.item_id = '$voucherSaleItemId' AND $valid",
          )).single['c']!
          as int;
  expect(vouchersSold, 1000, reason: 'der Gutschein vom Anfang');
  return total - vouchersSold;
}

/// Kassa mit Bondrucker und Küche am Bondrucker (Getränke nicht), Art
/// [kind], Uhr 17.11.2026 18:42, Anna angemeldet.
Future<void> _pumpKitchen(WidgetTester t, RegisterKind kind) async {
  _tickets.clear();
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
      _recordingRenderer(),
    ],
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: kind,
      tableCount: 12,
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
    ),
  );
}

/// Ein Sofort-Bon wie im Imbiss: Huhn Bowl XXL mit Nudeln, Teigtaschen,
/// Cola, bar passend.
Future<void> _instantSaleCash(WidgetTester t) async {
  await _bowl(t);
  await tapItem(t, 'teigtaschen');
  await tapItem(t, 'cola');
  await t.pumpAndSettle();
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
}

/// Alles an einem Küchenbon, was auf dem Papier steht.
String _describe(KitchenTicket k) => [
  k.language.name,
  k.kind.name,
  k.title,
  '${k.banner}',
  '${k.number}',
  k.time.toIso8601String(),
  k.staffName,
  '${k.orderName}',
  '${k.note}',
  for (final l in k.lines) '${l.quantity}× ${l.name} ${l.info} ${l.options}',
].join(' | ');

/// Was an den Bestellungen steht, ganz.
Future<List<Object>> _ordersState(WidgetTester t) async => [
  for (final table in [
    'orders',
    'order_lines',
    'order_events',
    'kitchen_slips',
  ])
    await queryRows(t, 'SELECT * FROM $table ORDER BY rowid'),
];

void main() {
  testWidgets('Sofort kassieren zwischen zwei Tischen: Küchenbon mit '
      'Bon-Nummer wie in 1.12.0, Tische unberührt', (t) async {
    // Was der Imbiss für diesen Verkauf in die Küche gibt.
    await _pumpKitchen(t, RegisterKind.imbiss);
    await _instantSaleCash(t);
    final imbiss = _tickets.single;

    await _pumpKitchen(t, RegisterKind.restaurant);
    await _tap(t, 'table-tile-5');
    await _order(t, ['cola', 'huhn-bowl']);
    await _tap(t, 'table-tile-3');
    await _order(t, ['teigtaschen']);
    final tables = _tickets.length;
    final before = await _ordersState(t);

    await _tap(t, 'instant-sale');
    await _instantSaleCash(t);
    final instant = _tickets.skip(tables).single;
    expect(instant.number, 1);
    expect(instant.orderName, isNull);
    expect(_describe(instant), _describe(imbiss));

    await _tap(t, 'next-customer');
    await _tap(t, 'back-to-tables');
    expect(_in(_key('table-tile-5'), '15,05 €'), findsOneWidget);
    expect(_in(_key('table-tile-3'), '6,50 €'), findsOneWidget);
    expect(await _ordersState(t), before);
    expect(await queryRows(t, 'SELECT number, order_id FROM receipts'), [
      {'number': 1, 'order_id': null},
    ]);
    expect(_tickets, hasLength(tables + 1));
  });

  // Gefunden vom Abend (Schritt "neu bezahlt"): die Bestellung ging nach dem
  // Öffnen gleich wieder zu, weil der Strom der Bestellung beim Öffnen alte
  // Stände (zu Ende) nachlieferte. Hier kurz, mit Bon und Storno direkt.
  testWidgets('Bestellung war offen am Bildschirm, ist dann bezahlt und ihr '
      'Bon storniert: Tipp auf die Kachel öffnet sie und sie bleibt offen', (
    t,
  ) async {
    await pumpRestaurant(t);
    final staff = await staffOf(t);
    final order = await tisch5(ordersOf(t), staff: staff);
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    expect(_key('order-panel'), findsOneWidget);
    await _tap(t, 'back-to-tables');

    final receipts = containerOf(t).read(receiptRepositoryProvider);
    final bill = billOf(order);
    final bon = await receipts.finalizeCashSale(
      saleId: 'bon-tisch-5',
      cart: bill,
      givenCents: bill.totalCents,
      staff: staff,
    );
    await t.pumpAndSettle();
    expect(_in(_key('table-tile-5'), '24,70 €'), findsNothing);
    await receipts.voidReceipt(bon.id, staff: staff);
    await t.pumpAndSettle();
    expect(_in(_key('table-tile-5'), '24,70 €'), findsOneWidget);

    await _tap(t, 'table-tile-5');
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-total')), '24,70 €');
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());
  });

  testWidgets('Abend: Tisch 5 zwei Runden, Theke 1 bestellt und sofort bar '
      'bezahlt, Tisch 5 wechselt auf 8, Zwischenrechnung, getrennt auf drei '
      'Bons (bar, Karte mit Trinkgeld, Gutschein), ein Bon storniert und neu '
      'bezahlt, Abschluss', (t) async {
    await _pumpEvening(t);
    final code = await _sellVoucher(t); // Bon 1
    await _tisch5Round1(t);
    await _tisch5Round2(t);
    await _tisch5CancelOne(t);
    await _counterPaidCash(t); // Bon 2
    await _moveTo8(t);
    await _interim(t);
    await _tap(t, 'table-tile-8');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _billCashWithDiscount(t); // Bon 3
    await _billCardWithTip(t); // Bon 4
    await _billVoucher(t, code); // Bon 5
    await _voidReceipt(t, 3); // Bon 6 (Storno)
    await _payRestCash(t); // Bon 7

    await _expectKitchenOncePerLine(t);
    expect(
      [
        for (final k in _tickets)
          (k.kind, k.orderName, k.lines.map((l) => l.quantity).join(',')),
      ],
      [
        (KitchenTicketKind.order, 'Tisch 5', '1'),
        (KitchenTicketKind.order, 'Tisch 5', '2'),
        (KitchenTicketKind.voided, 'Tisch 5', '1'),
        (KitchenTicketKind.order, 'Theke 1', '1'),
        (KitchenTicketKind.moved, 'Tisch 8', ''),
      ],
      reason: 'Zahlen und das Storno eines Bons drucken in der Küche nichts',
    );
    await _expectMoney(t);

    await _openCloseAsChef(t);
    expect(_key('close-open-orders'), findsNothing);
    expect(_key('close-open-orders-hint'), findsNothing);
    final total = await _validDayTotal(t);
    expect(textOf(t, const Key('income-total')), formatEuro(total));
    await _closeDay(t);
    expect(t.takeException(), isNull);
  });
}
