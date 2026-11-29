// Stufe 2, Task 18: Bons aus einer Bestellung gehen als `v: 4`, das Protokoll
// der Bestellungen als `order_event`. Gegenstück am Server:
// `push_schema.ts` (receiptV4) und `push_order_event.ts`; beide prüfen sich an
// `shared/fixtures/sync/push_request_v4.json` und `order_events.json`.
//
// Verglichen wird das JSON, wie es hinausgeht (`jsonEncode`), mit dem JSON der
// Datei nach `jsonDecode` und wieder `jsonEncode`: gleiche Werte, gleiche
// Arten der Zahlen und gleiche Reihenfolge der Schlüssel. Nur Leerzeichen und
// Zeilenumbrüche der Datei zählen nicht.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/sync/push_wire.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart' show billOf, lineOfItem;
import 'push_wire_test.dart' show insertReceiptOf;

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('../shared/fixtures/sync/$name').readAsStringSync())
        as Map<String, dynamic>;

List<Map<String, dynamic>> _entries(String name) =>
    (_fixture(name)['entries'] as List).cast<Map<String, dynamic>>();

/// Schreibt einen Bon aus `push_request_v4.json` in die Tabellen, mit
/// Kennung und Name der Bestellung. Die Bons der Datei haben keine Optionen,
/// keine verkauften Gutscheine und keine Signatur (geprüft).
Future<void> _insertOrderReceipt(
  KassaDatabase db,
  Map<String, dynamic> r,
) async {
  final lines = (r['lines'] as List).cast<Map<String, dynamic>>();
  expect(r['rksv'], isNull);
  expect(r['vouchers'], isEmpty);
  expect(r['discount'], isNull);
  for (final l in lines) {
    expect(l['options'], isEmpty);
    expect(l['discount'], isNull);
  }
  await db
      .into(db.receiptRows)
      .insert(
        ReceiptRowsCompanion.insert(
          id: r['id'] as String,
          number: r['number'] as int,
          createdAt: DateTime.parse(r['createdAt'] as String),
          staffId: r['staffId'] as String,
          staffName: r['staffName'] as String,
          businessDayId: Value(r['businessDayId'] as String?),
          kind: r['kind'] as String,
          voidsReceiptId: Value(r['voidsReceiptId'] as String?),
          goodsCents: r['goodsCents'] as int,
          depositCents: r['depositCents'] as int,
          totalCents: r['totalCents'] as int,
          tipCents: Value(r['tipCents'] as int),
          discountCents: Value(r['discountCents'] as int),
          publicToken: Value(r['publicToken'] as String?),
          orderId: Value(r['orderId'] as String?),
          orderName: Value(r['orderName'] as String?),
        ),
      );
  for (final l in lines) {
    final gross = l['gross'] as Map<String, dynamic>;
    await db
        .into(db.receiptLineRows)
        .insert(
          ReceiptLineRowsCompanion.insert(
            receiptId: r['id'] as String,
            position: l['position'] as int,
            itemId: l['itemId'] as String,
            name: l['name'] as String,
            info: Value(l['info'] as String?),
            unitPriceCents: l['unitPriceCents'] as int,
            quantity: l['quantity'] as int,
            unitDepositCents: l['unitDepositCents'] as int,
            gross20Cents: Value(gross['20'] as int),
            gross10Cents: Value(gross['10'] as int),
            gross13Cents: Value(gross['13'] as int),
            gross0Cents: Value(gross['0'] as int),
            gross19Cents: Value(gross['19'] as int),
            discountCents: Value(l['discountCents'] as int),
          ),
        );
  }
  for (final p in (r['payments'] as List).cast<Map<String, dynamic>>()) {
    await db
        .into(db.paymentRows)
        .insert(
          PaymentRowsCompanion.insert(
            receiptId: r['id'] as String,
            position: Value(p['position'] as int),
            kind: p['kind'] as String,
            amountCents: p['amountCents'] as int,
            givenCents: p['givenCents'] as int,
            changeCents: p['changeCents'] as int,
            tipCents: Value(p['tipCents'] as int),
            tipStaffId: Value(p['tipStaffId'] as String?),
            tipStaffName: Value(p['tipStaffName'] as String?),
            provider: Value(p['provider'] as String?),
            providerTxCode: Value(p['providerTxCode'] as String?),
            cardScheme: Value(p['cardScheme'] as String?),
            cardLast4: Value(p['cardLast4'] as String?),
            voucherId: Value(p['voucherId'] as String?),
            voucherCode: Value(p['voucherCode'] as String?),
            voucherBalanceAfterCents: Value(
              p['voucherBalanceAfterCents'] as int?,
            ),
          ),
        );
  }
}

/// Der Bon [r] der Datei als Bon der App, so weit [OrderRepository] ihn
/// braucht (Kennung, Nummer, Summe).
Receipt _receiptOf(Map<String, dynamic> r) => Receipt(
  id: r['id'] as String,
  number: r['number'] as int,
  createdAt: DateTime.parse(r['createdAt'] as String),
  staffId: r['staffId'] as String,
  staffName: r['staffName'] as String,
  businessDayId: r['businessDayId'] as String?,
  kind: ReceiptKind.values.byName(r['kind'] as String),
  voidsReceiptId: r['voidsReceiptId'] as String?,
  lines: const [],
  payments: const [],
  goodsCents: r['goodsCents'] as int,
  depositCents: r['depositCents'] as int,
  totalCents: r['totalCents'] as int,
  orderId: r['orderId'] as String?,
  orderName: r['orderName'] as String?,
);

void main() {
  late KassaDatabase db;
  late PushPayloads payloads;

  const dayId = '7c1e0d34-2a5b-4c86-8d19-0f3e6b9a7d21';

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = KassaDatabase(NativeDatabase.memory());
    payloads = PushPayloads(db);
    await db
        .into(db.businessDayRows)
        .insert(
          BusinessDayRowsCompanion.insert(
            id: dayId,
            openedAt: DateTime.utc(2026, 11, 27, 10),
            openingFloatCents: const Value(10000),
          ),
        );
  });
  tearDown(() => db.close());

  test('Bon aus Tisch 5 geht als v: 4 mit orderId und orderName; gleich '
      'shared/fixtures/sync/push_request_v4.json', () async {
    final expected = _entries('push_request_v4.json');
    expect(expected, hasLength(4));
    for (final e in expected) {
      await _insertOrderReceipt(db, e['receipt'] as Map<String, dynamic>);
    }
    for (final e in expected) {
      final r = e['receipt'] as Map<String, dynamic>;
      final built = await payloads.build(
        OutboxEntry(
          id: e['seq'] as int,
          kind: 'receipt',
          ref: r['id'] as String,
          rev: 0,
        ),
      );
      // Mit Reihenfolge der Schlüssel: orderId und orderName stehen nach
      // publicToken, wie in der Datei.
      expect(jsonEncode(built), jsonEncode(e), reason: r['id'] as String);
    }
  });

  test('Bon mit orderId, aber ohne oder mit leerem orderName wirft (der '
      'Server lehnte ihn für immer ab; der Abgleich markiert ihn)', () async {
    final e = _entries('push_request_v4.json').first;
    final r = e['receipt'] as Map<String, dynamic>;
    expect(r['orderId'], isNotNull);
    for (final (id, name) in const [('ohne-name', null), ('leerer-name', '')]) {
      await _insertOrderReceipt(db, {
        ...r,
        'id': id,
        'number': (r['number'] as int) + (name == null ? 100 : 200),
        'orderName': name,
      });
      await expectLater(
        payloads.build(OutboxEntry(id: 1, kind: 'receipt', ref: id, rev: 0)),
        throwsA(isA<StateError>()),
        reason: id,
      );
    }
  });

  test('Bon ohne Bestellung: dasselbe JSON wie in 1.12.0 (v: 3, keine neuen '
      'Felder)', () async {
    final expected = _entries('push_request_v3.json');
    expect(expected, hasLength(5));
    for (final e in expected) {
      await insertReceiptOf(db, e['receipt'] as Map<String, dynamic>);
    }
    for (final e in expected) {
      final r = e['receipt'] as Map<String, dynamic>;
      final built = await payloads.build(
        OutboxEntry(
          id: e['seq'] as int,
          kind: 'receipt',
          ref: r['id'] as String,
          rev: 0,
        ),
      );
      final json = jsonEncode(built);
      expect(json, jsonEncode(e), reason: r['id'] as String);
      expect(json, contains('"v":3,'));
      expect(json, isNot(contains('orderId')));
      expect(json, isNot(contains('orderName')));
    }
  });

  test('Einträge opened, round, line_cancelled, paid, closed in der Form aus '
      'shared/fixtures/sync/order_events.json', () async {
    final expected = _entries('order_events.json');
    expect(expected, hasLength(13));
    final receipts = {
      for (final e in _entries('push_request_v4.json'))
        (e['receipt'] as Map)['id'] as String:
            e['receipt'] as Map<String, dynamic>,
    };
    for (final r in receipts.values) {
      await _insertOrderReceipt(db, r);
    }
    const orderId = '6b2e9f40-1d3c-4a57-8e60-3c7a1f9b2d07';
    const anna = Staff(id: 'staff-anna', name: 'Anna', role: StaffRole.staff);
    const chefin = Staff(
      id: 'staff-chefin',
      name: 'Chefin',
      role: StaffRole.chef,
    );
    final clock = FixedClock(DateTime.utc(2026, 11, 27, 11));
    final orders = OrderRepository(db, clock, DayRepository(db, clock));
    void at(int hour, int minute) =>
        clock.value = DateTime.utc(2026, 11, 27, hour, minute);
    Future<Order> order() async => (await orders.find(orderId))!;
    // Wie in der Datei: die Cola zu 3,20 €, Getränke gehen nicht in die
    // Küche.
    final cola320 = cola.copyWith(priceCents: 320);
    final drinks = {cola.categoryId};

    // Geöffnet an Tisch 7 mit Runde 1, Runde 2, ein Storno.
    await orders.placeRound(
      orderId: orderId,
      kind: OrderKind.table,
      number: 7,
      roundId: '6b2e9f40-0000-4000-8000-0000000000b1',
      lines: const Cart.empty()
          .add(cola320)
          .add(cola320)
          .add(huhnBowl, options: [normal]),
      staff: anna,
      kitchenOn: true,
      kitchenSkipCategories: drinks,
    );
    at(11, 20);
    await orders.placeRound(
      orderId: orderId,
      kind: OrderKind.table,
      number: 7,
      roundId: '6b2e9f40-0000-4000-8000-0000000000b2',
      lines: const Cart.empty().add(teigtaschen).add(teigtaschen).add(cola320),
      staff: anna,
      kitchenOn: true,
      kitchenSkipCategories: drinks,
    );
    at(11, 21);
    final secondCola = (await order()).lines.lastWhere(
      (l) => l.snapshot.itemId == 'cola',
    );
    await orders.cancel(
      orderId,
      lineId: secondCola.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: anna,
      kitchenOn: true,
    );
    at(12, 0);
    await orders.recordInterim(orderId, staff: anna);
    at(12, 5);
    await orders.moveToTable(orderId, 5, staff: anna, kitchenOn: true);
    // Zwei Bons, danach ist nichts offen: zu Ende.
    at(12, 30);
    await orders.applyPayment(
      receipt: _receiptOf(receipts['6b2e9f40-0000-4000-8000-0000000000c1']!),
      cart: billOf(await order(), {'cola': 2}),
      staff: anna,
    );
    at(12, 31);
    await orders.applyPayment(
      receipt: _receiptOf(receipts['6b2e9f40-0000-4000-8000-0000000000c3']!),
      cart: billOf(await order(), {'huhn-bowl': 1, 'teigtaschen': 2}),
      staff: anna,
    );
    // Storno des ersten Bons: wieder offen an Tisch 5, dann alles Offene
    // storniert.
    at(12, 40);
    await orders.revertPayment(
      original: _receiptOf(receipts['6b2e9f40-0000-4000-8000-0000000000c1']!),
      voidReceipt: _receiptOf(
        receipts['6b2e9f40-0000-4000-8000-0000000000c2']!,
      ),
      staff: chefin,
    );
    at(12, 45);
    await orders.cancelAllOpen(
      orderId,
      reason: CancelReason.notPaid,
      staff: chefin,
      kitchenOn: true,
    );

    // Die Kennungen der Zeilen vergibt die Kassa selbst: sie werden in der
    // Reihenfolge der Runden auf die der Datei abgebildet (a1 bis a4).
    final done = await order();
    final lineIds = {
      lineOfItem(done, 'cola').id: '6b2e9f40-0000-4000-8000-0000000000a1',
      lineOfItem(done, 'huhn-bowl').id: '6b2e9f40-0000-4000-8000-0000000000a2',
      lineOfItem(done, 'teigtaschen').id:
          '6b2e9f40-0000-4000-8000-0000000000a3',
      secondCola.id: '6b2e9f40-0000-4000-8000-0000000000a4',
    };
    expect(lineIds, hasLength(4));

    final queued = [
      for (final e in await OutboxRepository(db).nextBatch())
        if (e.kind == 'order_event') e,
    ];
    expect(
      [for (final e in queued) e.ref],
      [for (var i = 1; i <= 13; i++) '$orderId/$i'],
    );
    for (var i = 0; i < queued.length; i++) {
      final built = await payloads.build(
        OutboxEntry(
          id: expected[i]['seq'] as int,
          kind: queued[i].kind,
          ref: queued[i].ref,
          rev: queued[i].rev,
        ),
      );
      var json = jsonEncode(built);
      for (final e in lineIds.entries) {
        json = json.replaceAll(e.key, e.value);
      }
      expect(json, jsonEncode(expected[i]), reason: 'eventSeq ${i + 1}');
    }
  });

  test('order_event: Zeit in UTC mit ".000Z" wie die Bons, flach neben seq und '
      'kind', () async {
    await db
        .into(db.orderEventRows)
        .insert(
          OrderEventRowsCompanion.insert(
            orderId: '6b2e9f40-1d3c-4a57-8e60-3c7a1f9b2d07',
            seq: 3,
            // Eine Zeit mit Versatz (Wien) geht in UTC hinaus.
            at: DateTime.parse('2026-11-27T13:20:00+01:00'),
            businessDayId: dayId,
            staffId: 'staff-anna',
            staffName: 'Anna',
            kind: 'interim_printed',
            detailsJson: '{"totalCents":2980}',
          ),
        );
    final built = await payloads.build(
      const OutboxEntry(
        id: 7,
        kind: 'order_event',
        ref: '6b2e9f40-1d3c-4a57-8e60-3c7a1f9b2d07/3',
        rev: 0,
      ),
    );
    expect(
      jsonEncode(built),
      '{"seq":7,"kind":"order_event",'
      '"orderId":"6b2e9f40-1d3c-4a57-8e60-3c7a1f9b2d07","eventSeq":3,'
      '"at":"2026-11-27T12:20:00.000Z","businessDayId":"$dayId",'
      '"staffId":"staff-anna","staffName":"Anna","event":"interim_printed",'
      '"details":{"totalCents":2980}}',
    );
  });

  test('order_event ohne Eintrag im Protokoll oder mit unlesbarem ref wirft '
      '(der Abgleich markiert ihn, statt ihn wegzuwerfen)', () async {
    for (final ref in const ['6b2e9f40-1d3c-4a57-8e60-3c7a1f9b2d07/9', 'x']) {
      await expectLater(
        payloads.build(
          OutboxEntry(id: 1, kind: 'order_event', ref: ref, rev: 0),
        ),
        throwsA(isA<StateError>()),
        reason: ref,
      );
    }
  });

  test('order_event mit Einzelheiten über 64 KB wirft (der Server nähme ihn '
      'nie)', () async {
    Future<Map<String, Object?>?> withNote(int seq, int chars) async {
      await db
          .into(db.orderEventRows)
          .insert(
            OrderEventRowsCompanion.insert(
              orderId: 'bestellung-gross',
              seq: seq,
              at: DateTime.utc(2026, 11, 27, 12),
              businessDayId: dayId,
              staffId: 'staff-anna',
              staffName: 'Anna',
              kind: 'interim_printed',
              detailsJson: jsonEncode({'note': 'x' * chars}),
            ),
          );
      return payloads.build(
        OutboxEntry(
          id: seq,
          kind: 'order_event',
          ref: 'bestellung-gross/$seq',
          rev: 0,
        ),
      );
    }

    // `{"note":"…"}` sind 11 Byte dazu: genau 64 KB geht noch.
    expect(await withNote(1, 64 * 1024 - 11), isNotNull);
    await expectLater(withNote(2, 64 * 1024 - 10), throwsA(isA<StateError>()));
  });
}
