// Bons mit Bestellungen (Task 16, Spec 5.6 und 5.9): der Name der
// Bestellung in Liste und Detail, die Rückfrage beim Storno eines Bons aus
// einer Bestellung und der Reiter "Bestellungen" mit dem Protokoll.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bons_pump.dart';
import '../support/cash_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text), matchRoot: true);

/// Die Uhr der laufenden Kassa aus [_pump].
late FixedClock _clock;

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant (oder mit [restaurant] falsch Imbiss) mit Bondrucker und
/// Küche am Bondrucker (falscher Dienst), Anna angemeldet, Uhr 17.11.2026
/// 18:42. Gibt die falsche Küche zurück.
Future<FakeKitchenService> _pump(
  WidgetTester t, {
  bool restaurant = true,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
}) async {
  final kitchen = FakeKitchenService();
  _clock = FixedClock(DateTime(2026, 11, 17, 18, 42));
  await pumpKassa(
    t,
    size: size,
    textScale: textScale,
    overrides: [
      ...await memoryOverrides(clock: _clock),
      kitchenServiceProvider.overrideWithValue(kitchen),
    ],
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: restaurant ? RegisterKind.restaurant : RegisterKind.imbiss,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
  return kitchen;
}

/// Bezahlt bar von [order] je Artikel in [units] so viele Stück (ohne:
/// alles Offene), als Anna.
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

/// Eine Bestellung an der Theke 1 mit einer Cola.
Future<Order> _counter(WidgetTester t, {String id = 'theke-1'}) async {
  final placed = await ordersOf(t).placeRound(
    orderId: id,
    kind: OrderKind.counter,
    number: 1,
    roundId: '$id-runde-1',
    lines: const Cart.empty().add(cola),
    staff: await staffOf(t),
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
  return placed.order;
}

Future<void> _openBons(WidgetTester t) async {
  await t.tap(_key('tab-Bons'));
  await t.pumpAndSettle();
}

Future<void> _openOrders(WidgetTester t) async {
  await _openBons(t);
  await _tap(t, 'bons-tab-orders');
}

/// Die Einträge des Protokolls von [orderId] aus der Datenbank.
Future<List<OrderEvent>> _events(WidgetTester t, String orderId) =>
    ordersOf(t).events(orderId);

void main() {
  testWidgets('Liste und Detail zeigen "Tisch 5" beim Bon aus der '
      'Bestellung, nichts bei einem Bon aus Sofort kassieren', (t) async {
    await _pump(t);
    final order = await tisch5(ordersOf(t), staff: await staffOf(t));
    final fromOrder = await _pay(t, order, {'cola': 1});
    final instant = await sellCash(t);
    await t.pumpAndSettle();
    await _openBons(t);

    final orderRow = _key('receipt-${fromOrder.number}');
    final instantRow = _key('receipt-${instant.number}');
    expect(
      find.descendant(of: orderRow, matching: _key('receipt-order-name')),
      findsOneWidget,
    );
    expect(_in(orderRow, 'Tisch 5'), findsOneWidget);
    expect(
      find.descendant(of: instantRow, matching: _key('receipt-order-name')),
      findsNothing,
    );

    await openReceipt(t, fromOrder.number);
    expect(_key('receipt-order-name'), findsNWidgets(2));
    expect(find.text('Tisch 5'), findsNWidgets(2));
    // Die Küche hat ihre Zettel je Runde bekommen: keine Kopie hier.
    expect(_key('print-kitchen'), findsNothing);
    expect(_key('print-receipt'), findsOneWidget);

    await openReceipt(t, instant.number);
    expect(_key('receipt-order-name'), findsOneWidget);
    expect(_key('print-kitchen'), findsOneWidget);

    // In der Sprache der Kassa.
    await openReceipt(t, fromOrder.number);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.en));
    expect(find.text('Table 5'), findsNWidgets(2));
    expect(find.text('Tisch 5'), findsNothing);
  });

  testWidgets('Storno eines Bons bei offener Bestellung: Rückfrage nennt '
      '"wieder offen an Tisch 5"; danach Kachel 24,70; Küche druckt '
      'nichts', (t) async {
    final kitchen = await _pump(t);
    final order = await tisch5(ordersOf(t), staff: await staffOf(t));
    final bon = await _pay(t, order, {'cola': 1});
    kitchen.calls.clear();
    await _openBons(t);
    await openReceipt(t, bon.number);
    await _tap(t, 'void-receipt');

    expect(
      _in(
        _key('void-reopens-hint'),
        'Die Zeilen stehen danach wieder offen an Tisch 5.',
      ),
      findsOneWidget,
    );
    // Der Text von heute bleibt.
    expect(
      find.text('Bon Nr. ${bon.number} wirklich stornieren?'),
      findsOneWidget,
    );
    expect(find.textContaining('bar zurück'), findsOneWidget);

    await _tap(t, 'confirm-void');
    expect(kitchen.calls, isEmpty);
    await _tap(t, 'tab-Kassa');
    expect(_in(_key('table-tile-5'), '24,70 €'), findsOneWidget);
    expect(kitchen.calls, isEmpty);
  });

  testWidgets('Storno nach dem Ende, Tisch neu besetzt: Rückfrage nennt die '
      'Theke; danach gibt es "Theke 1", Tisch 5 unverändert', (t) async {
    final kitchen = await _pump(t);
    final order = await tisch5(ordersOf(t), staff: await staffOf(t));
    final bon = await _pay(t, order);
    expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.closed);
    // Neue Gäste an Tisch 5.
    await ordersOf(t).placeRound(
      orderId: 'neu-tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'neu-tisch-5-runde-1',
      lines: const Cart.empty().add(cola),
      staff: await staffOf(t),
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    kitchen.calls.clear();
    await _openBons(t);
    await openReceipt(t, bon.number);
    await _tap(t, 'void-receipt');
    expect(
      _in(
        _key('void-reopens-hint'),
        'Die Zeilen stehen danach wieder offen als Bestellung an der Theke.',
      ),
      findsOneWidget,
    );

    await _tap(t, 'confirm-void');
    final back = (await ordersOf(t).find(tisch5Id))!;
    expect(
      (back.state, back.kind, back.number),
      (OrderState.open, OrderKind.counter, 1),
    );
    final fresh = (await ordersOf(t).find('neu-tisch-5'))!;
    expect(
      (fresh.kind, fresh.number, fresh.openCents),
      (OrderKind.table, 5, 315),
    );
    await _tap(t, 'tab-Kassa');
    expect(_in(_key('counter-tile-1'), 'Theke 1'), findsOneWidget);
    expect(_in(_key('counter-tile-1'), '24,70 €'), findsOneWidget);
    expect(_in(_key('table-tile-5'), '3,15 €'), findsOneWidget);
    expect(kitchen.calls, isEmpty);
  });

  testWidgets('Reiter "Bestellungen": Tisch 5 offen, Theke 1 bezahlt; '
      'Protokoll zeigt Runde, Storno mit Grund, Zahlung mit Bon-Nummer', (
    t,
  ) async {
    await _pump(t);
    final staff = await staffOf(t);
    _clock.value = DateTime(2026, 11, 17, 18, 30);
    final counter = await _counter(t);
    await _pay(t, counter);
    _clock.value = DateTime(2026, 11, 17, 18, 42);
    var order = await tisch5(ordersOf(t), staff: staff);
    order = (await ordersOf(t).cancel(
      tisch5Id,
      lineId: lineOfItem(order, 'cola').id,
      quantity: 1,
      reason: CancelReason.soldOut,
      staff: staff,
      kitchenOn: false,
    )).order;
    final bon = await _pay(t, order, {'teigtaschen': 1});
    order = (await ordersOf(t).find(tisch5Id))!;
    await _openOrders(t);

    expect(_key('bons-tab-receipts'), findsOneWidget);
    expect(_key('order-list'), findsOneWidget);
    final tisch = _key('order-row-$tisch5Id');
    final theke = _key('order-row-theke-1');
    expect(_in(tisch, 'Tisch 5'), findsOneWidget);
    expect(_in(tisch, 'offen'), findsOneWidget);
    expect(_in(tisch, formatEuro(order.openCents)), findsOneWidget);
    expect(_in(tisch, '18:42'), findsOneWidget);
    expect(_in(theke, 'Theke 1'), findsOneWidget);
    expect(_in(theke, 'bezahlt'), findsOneWidget);
    expect(_in(theke, '18:30'), findsOneWidget);
    // Die neueste zuerst: Tisch 5 wurde nach Theke 1 geöffnet.
    expect(t.getTopLeft(tisch).dy, lessThan(t.getTopLeft(theke).dy));

    await _tap(t, 'order-row-$tisch5Id');
    expect(_key('order-log'), findsOneWidget);
    final events = await _events(t, tisch5Id);
    String sentenceOf(OrderEventKind kind) {
      final e = events.firstWhere((e) => e.kind == kind);
      final entry = _key('order-log-entry-${e.seq}');
      expect(entry, findsOneWidget);
      expect(_in(entry, '18:42'), findsOneWidget);
      expect(_in(entry, 'Anna'), findsOneWidget);
      return e.seq.toString();
    }

    sentenceOf(OrderEventKind.opened);
    expect(find.text('Geöffnet'), findsOneWidget);
    sentenceOf(OrderEventKind.round);
    expect(find.text('Runde 2: 1 × Teigtaschen'), findsOneWidget);
    expect(
      find.text('Runde 1: 2 × Cola 0,33 l, 1 × Huhn Bowl'),
      findsOneWidget,
    );
    sentenceOf(OrderEventKind.lineCancelled);
    expect(find.text('Storniert: 1 × Cola 0,33 l, Ist aus'), findsOneWidget);
    sentenceOf(OrderEventKind.paid);
    expect(
      find.text('Bezahlt mit Bon ${bon.number}: ${formatEuro(bon.totalCents)}'),
      findsOneWidget,
    );
    // Reihenfolge der Einträge.
    final tops = [
      for (final e in events) t.getTopLeft(_key('order-log-entry-${e.seq}')).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('Tipp auf "Bezahlt mit Bon …" öffnet das Bon-Detail', (t) async {
    await _pump(t);
    final order = await tisch5(ordersOf(t), staff: await staffOf(t));
    final bon = await _pay(t, order, {'cola': 2});
    await _openOrders(t);
    await _tap(t, 'order-row-$tisch5Id');
    final paid = (await _events(
      t,
      tisch5Id,
    )).firstWhere((e) => e.kind == OrderEventKind.paid);
    await _tap(t, 'order-log-entry-${paid.seq}');

    expect(find.text('Bon Nr. ${bon.number}'), findsOneWidget);
    expect(_key('detail-total'), findsOneWidget);
    expect(_in(_key('receipt-order-name'), 'Tisch 5'), findsOneWidget);
    expect(_key('order-log'), findsNothing);

    await _tap(t, 'order-log-back');
    expect(_key('order-log'), findsOneWidget);
    expect(_key('detail-total'), findsNothing);
  });

  testWidgets('Protokoll: Zwischenrechnung, Tischwechsel, Storno des Bons, '
      'wieder geöffnet, zu Ende und ein unbekannter Eintrag', (t) async {
    await _pump(t);
    final staff = await staffOf(t);
    var order = await tisch5(ordersOf(t), staff: staff);
    order = await ordersOf(t).recordInterim(tisch5Id, staff: staff);
    order = (await ordersOf(
      t,
    ).moveToTable(tisch5Id, 8, staff: staff, kitchenOn: false)).order;
    final bon = await _pay(t, order);
    await containerOf(t)
        .read(receiptRepositoryProvider)
        .voidReceipt(bon.id, staff: staff);
    // Eine Art aus einer späteren Version.
    final day = (await containerOf(t).read(dayRepositoryProvider).openDay())!;
    await containerOf(t)
        .read(databaseProvider)
        .into(containerOf(t).read(databaseProvider).orderEventRows)
        .insert(
          OrderEventRowsCompanion.insert(
            orderId: tisch5Id,
            seq: 99,
            at: DateTime(2026, 11, 17, 19, 5),
            businessDayId: day.id,
            staffId: staff.id,
            staffName: 'Berta',
            kind: 'something_new',
            detailsJson: '{"x": 1}',
          ),
        );
    await t.pumpAndSettle();
    await _openOrders(t);
    await _tap(t, 'order-row-$tisch5Id');

    expect(find.text('Zwischenrechnung 24,70 €'), findsOneWidget);
    expect(find.text('Tisch 5 ist jetzt Tisch 8'), findsOneWidget);
    expect(find.text('Bon ${bon.number} storniert'), findsOneWidget);
    expect(find.text('Wieder geöffnet'), findsOneWidget);
    expect(find.text('Zu Ende'), findsOneWidget);
    final odd = _key('order-log-entry-99');
    expect(_in(odd, '19:05'), findsOneWidget);
    expect(_in(odd, 'Berta'), findsOneWidget);
    expect(_in(odd, 'Anderer Eintrag'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Imbiss ohne Bestellungen: keine Reiter', (t) async {
    await pumpBonsWithSales(t, 2);
    expect(_key('bons-tab-receipts'), findsNothing);
    expect(_key('bons-tab-orders'), findsNothing);
    expect(find.text('Bons'), findsWidgets);
  });

  testWidgets('Imbiss nach dem Umstellen mit einer Bestellung des offenen '
      'Tages: die Reiter stehen da', (t) async {
    await _pump(t);
    await tisch5(ordersOf(t), staff: await staffOf(t));
    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    await _openBons(t);
    expect(_key('bons-tab-receipts'), findsOneWidget);
    await _tap(t, 'bons-tab-orders');
    expect(_key('order-row-$tisch5Id'), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('alle fünf Sprachen (${language.name}), große Schrift, '
        '1024 x 600: kein Überlauf', (t) async {
      await _pump(
        t,
        size: const Size(1024, 600),
        textScale: 1.3,
        language: language,
      );
      final staff = await staffOf(t);
      var order = await tisch5(ordersOf(t), staff: staff);
      order = await ordersOf(t).recordInterim(tisch5Id, staff: staff);
      order = (await ordersOf(t).cancel(
        tisch5Id,
        lineId: lineOfItem(order, 'cola').id,
        quantity: 1,
        reason: CancelReason.guestDeclined,
        staff: staff,
        kitchenOn: false,
      )).order;
      final bon = await _pay(t, order, {'teigtaschen': 1});
      await _openBons(t);
      expect(t.takeException(), isNull);
      await openReceipt(t, bon.number);
      await _tap(t, 'void-receipt');
      expect(_key('void-reopens-hint'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _tap(t, 'cancel-void');
      await _tap(t, 'bons-tab-orders');
      expect(t.takeException(), isNull);
      await _tap(t, 'order-row-$tisch5Id');
      expect(_key('order-log'), findsOneWidget);
      expect(t.takeException(), isNull);
      final paid = (await _events(
        t,
        tisch5Id,
      )).firstWhere((e) => e.kind == OrderEventKind.paid);
      await _tap(t, 'order-log-entry-${paid.seq}');
      expect(_key('order-log-back'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _tap(t, 'bons-tab-receipts');
      expect(t.takeException(), isNull);
    });
  }
}
