// Ohne Handgerät ist nichts anders (Stufe 4b-2a): kein Bon, kein Küchenbon,
// kein Befehl an die Lade, kein Bericht des Abschlusses, keine Zahlung und
// kein Eintrag im Protokoll der Bestellungen ist anders als in 1.17.0. Ein
// Abend im Restaurant (bestellen, Gang abrufen, Storno einer Zeile, getrennt
// zahlen bar und mit Karte, Karte mit Bar-Teil, Abschluss) und einer im
// Imbiss (bar, Karte, Storno eines Bons, Abschluss), beide mit Lade am
// Bondrucker: Alles, was an die Drucker geht (die Befehle an die Lade
// stecken in denselben Bytes), die Zahlungen, das Protokoll und der Entwurf
// jeder Bestellung sind Byte für Byte wie in `stufe_4b2_off_expected.json`.
// Diese Datei hat der Test selbst mit dem Code von 1.17.0 aufgezeichnet (vor
// jeder anderen Änderung der Stufe 4b-2a an der Datenbank): am Stand
// `4aff455`, der sich unter `lib/data`, `lib/features/kassa`,
// `lib/features/orders`, `lib/features/close` und `lib/devices` nicht von
// 1.17.0 (`0cee8e8`) unterscheidet. Aufgerufen mit
//
//   KASSA_RECORD_4B2_OFF=1 flutter test test/features/stufe_4b2_off_test.dart
//
// Danach wird nie mehr aufgezeichnet. Kennungen, die der Zufall vergibt
// (UUIDs von Personen, Zeilen, Tagen und Bons), werden in der Reihenfolge
// ihres ersten Auftretens durch `<id1>`, `<id2>` … ersetzt.
//
// Am Ende jedes Abends sind die Tabellen `handhelds` und
// `handheld_payments` leer (dieser Teil kam nach der Aufzeichnung dazu).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/close/report_print.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

const _expectedPath = 'test/features/stufe_4b2_off_expected.json';

/// Der Befehl an die Lade (ESC p), wie er im Bon an den Drucker geht.
const _drawerKick = [0x1B, 0x70, 0x00, 0x19, 0xFA];

/// Zählender Drucker-Ersatz.
class _Transport implements PrinterTransport {
  final sent = <Uint8List>[];

  @override
  void startCall(Duration limit) {}

  @override
  void abandon() {}

  @override
  Future<int?> status(List<int> request) async => null;

  @override
  Future<void> send(Uint8List bytes) async => sent.add(bytes);
}

final _uuid = RegExp(
  '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}',
);

/// Ersetzt jede UUID in [text] durch `<idN>`, N in der Reihenfolge des
/// ersten Auftretens über alle Aufrufe mit derselben [names].
String _stable(String text, Map<String, String> names) => text.replaceAllMapped(
  _uuid,
  (m) => names.putIfAbsent(m[0]!, () => '<id${names.length + 1}>'),
);

/// Wie viele Aufträge an den Drucker den Befehl an die Lade enthalten.
int _kicks(List<Object?> jobs) => jobs.where((j) {
  final bytes = base64Decode(j! as String);
  for (var start = 0; start + _drawerKick.length <= bytes.length; start++) {
    var match = true;
    for (var i = 0; i < _drawerKick.length && match; i++) {
      match = bytes[start + i] == _drawerKick[i];
    }
    if (match) return true;
  }
  return false;
}).length;

/// Ein Abend: Kassa mit Drucker und Lade (Bon und Küchenbon am Bondrucker),
/// Kartenterminal, Art [kind], Gänge im Restaurant an. [run] spielt ihn;
/// danach schließt der Chef den Tag ab (gezählt ist das Soll), und der
/// Bericht wird gedruckt. Ergebnis: alles, was an die Drucker ging (Base64,
/// der Reihe nach), die Zahlungen, das Protokoll und der Entwurf jeder
/// Bestellung.
Future<Map<String, Object?>> _evening(
  RegisterKind kind,
  Future<void> Function(TestShop shop, ProviderContainer c) run,
) async {
  final shop = await TestShop.open();
  final receiptT = _Transport();
  final kitchenT = _Transport();
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(shop.db),
      clockProvider.overrideWithValue(shop.clock),
      cardTerminalProvider.overrideWithValue(FakeCardTerminal()),
      transportFactoryProvider.overrideWithValue(
        (settings) =>
            settings.printerAddress == '192.0.2.50' ? receiptT : kitchenT,
      ),
    ],
  );
  try {
    container.listen(receiptPrinterProvider, (_, _) {});
    container.listen(kitchenPrinterProvider, (_, _) {});
    final repo = container.read(settingsRepositoryProvider);
    await repo.save(
      (await repo.current()).copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.0.2.50',
        cashDrawerEnabled: true,
        kitchenMode: KitchenMode.receiptPrinter,
        registerKind: kind,
        tableCount: 12,
        coursesEnabled: kind == RegisterKind.restaurant,
      ),
    );
    var ready = false;
    for (var i = 0; i < 100 && !ready; i++) {
      final s = container.read(settingsStreamProvider).value;
      final c = container.read(catalogStreamProvider).value;
      ready = s?.kitchenMode == KitchenMode.receiptPrinter && c != null;
      if (!ready) await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    if (!ready) fail('Einstellungen kamen nicht an');

    await run(shop, container);

    // Abschluss: gezählt ist das Soll, nichts bleibt in der Lade.
    shop.clock.value = shop.clock.value.add(const Duration(hours: 1));
    final open = await shop.days.summary();
    await shop.days.close(
      countedCents: open!.expectedCashCents,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );
    final closed = await shop.days.lastClosedSummary();
    expect(
      (await container.read(reportPrintProvider).printDay(closed!)).ok,
      isTrue,
    );

    // Ohne Handgerät bleiben an der Kassa die Handgeräte und die Zahlungen
    // am Handgerät leer (nach der Aufzeichnung dazugekommen, nicht Teil der
    // festgehaltenen Werte).
    for (final table in const ['handhelds', 'handheld_payments']) {
      final rows = await shop.db
          .customSelect('SELECT COUNT(*) AS c FROM "$table"')
          .getSingle();
      expect(rows.read<int>('c'), 0, reason: '$kind: $table');
    }

    final names = <String, String>{};
    final orders = container.read(orderRepositoryProvider);
    final ids = [
      for (final r in await shop.db
          .customSelect('SELECT id FROM orders ORDER BY opened_at, id')
          .get())
        r.read<String>('id'),
    ];
    final drafts = {
      for (final r in await shop.db
          .customSelect('SELECT id, draft_json FROM orders ORDER BY id')
          .get())
        r.read<String>('id'): r.read<String?>('draft_json'),
    };
    final payments = [
      for (final r in await shop.db
          .customSelect(
            'SELECT p.receipt_id, p.position, p.kind, p.amount_cents, '
            'p.given_cents, p.change_cents, p.provider, '
            'p.provider_tx_code, p.tip_cents, p.tip_staff_id, '
            'p.tip_staff_name FROM payments p JOIN receipts r ON '
            'r.id = p.receipt_id ORDER BY r.rowid, p.position',
          )
          .get())
        _stable(jsonEncode(r.data), names),
    ];
    return {
      'receiptPrinter': [for (final b in receiptT.sent) base64Encode(b)],
      'kitchenPrinter': [for (final b in kitchenT.sent) base64Encode(b)],
      'payments': payments,
      'orders': {
        for (final id in ids)
          id: [
            for (final e in await orders.events(id))
              _stable(
                jsonEncode({
                  'seq': e.seq,
                  'at': e.at.toIso8601String(),
                  'day': e.businessDayId,
                  'staffId': e.staffId,
                  'staffName': e.staffName,
                  'kind': e.kind.wire,
                  'details': e.details,
                }),
                names,
              ),
          ],
      },
      'drafts': {
        for (final id in ids)
          id: drafts[id] == null ? null : _stable(drafts[id]!, names),
      },
    };
  } finally {
    container.dispose();
    await shop.close();
  }
}

void _later(TestShop shop) =>
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 7));

/// Druckt alle Zettel der Bestellung [orderId], die noch fehlen.
Future<void> _printSlips(ProviderContainer c, String orderId) async {
  final slips = c.read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(orderId)) {
    if (s.state == KitchenSlipState.printed) continue;
    expect((await c.read(orderKitchenProvider).printSlip(s.id))!.ok, isTrue);
  }
}

/// Eine Kartenzahlung, die das Terminal bestätigt; wartet auf den Druck.
Future<void> _card(
  SaleService sales, {
  required String id,
  required Cart cart,
  required TestShop shop,
  required bool chef,
  int cashPartCents = 0,
  int tipCents = 0,
}) async {
  final outcome = await sales.payByCard(
    paymentId: id,
    cart: cart,
    staff: chef ? shop.chef : shop.anna,
    cashPartCents: cashPartCents,
    tipCents: tipCents,
  );
  expect(outcome, isA<CardSaleDone>(), reason: id);
  expect((await (outcome as CardSaleDone).sale.print).ok, isTrue);
}

/// Restaurant: Tisch 5 (Anna) mit zwei Gängen, Tisch 3 (Chef: zwei Cola und
/// Teigtaschen), Theke 1 nur mit Entwurf; Anna ruft an Tisch 5 den 2. Gang
/// ab, der Chef storniert an Tisch 3 die Teigtaschen. Tisch 5 zahlt
/// getrennt: eine Cola bar, den Rest mit Karte und Trinkgeld (Anna). Tisch 3
/// zahlt eine Cola bar und den Rest mit Karte und 1,00 € bar dazu (Chef).
Future<void> _restaurant(TestShop shop, ProviderContainer c) async {
  final orders = c.read(orderRepositoryProvider);
  final sales = c.read(saleServiceProvider);
  _later(shop);
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-1',
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(teigtaschen)
        .nextCourse(1)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: shop.anna,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  await _printSlips(c, tisch5Id);
  _later(shop);
  final t3 = (await orders.placeRound(
    orderId: 'bestellung-tisch-3',
    kind: OrderKind.table,
    number: 3,
    roundId: 'tisch-3-runde-1',
    lines: const Cart.empty().add(cola).add(cola).add(cola).add(teigtaschen),
    staff: shop.chef,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  )).order;
  await _printSlips(c, t3.id);
  _later(shop);
  await orders.saveDraft(
    orderId: 'bestellung-theke-1',
    kind: OrderKind.counter,
    number: 1,
    draft: const Cart.empty().add(cola),
    staff: shop.anna,
  );

  _later(shop);
  final called = await orders.callCourse(
    tisch5Id,
    staff: shop.anna,
    kitchenOn: true,
  );
  expect(called.course, 2);
  await _printSlips(c, tisch5Id);
  _later(shop);
  await orders.cancel(
    t3.id,
    lineId: lineOfItem(t3, 'teigtaschen').id,
    quantity: 1,
    reason: CancelReason.wrongEntry,
    staff: shop.chef,
    kitchenOn: true,
  );
  await _printSlips(c, t3.id);

  // Tisch 5 getrennt: eine Cola bar, der Rest mit Karte und Trinkgeld.
  _later(shop);
  final r1 = await sales.completeCash(
    saleId: 'abend-1',
    cart: billOf((await orders.find(tisch5Id))!, {'cola': 1}),
    givenCents: 500,
    staff: shop.anna,
  );
  expect((await r1.print).ok, isTrue);
  _later(shop);
  await _card(
    sales,
    id: 'abend-2',
    cart: billOf((await orders.find(tisch5Id))!),
    shop: shop,
    chef: false,
    tipCents: 150,
  );
  // Tisch 3: eine Cola bar, der Rest mit Karte und 1,00 € bar dazu.
  _later(shop);
  final r3 = await sales.completeCash(
    saleId: 'abend-3',
    cart: billOf((await orders.find(t3.id))!, {'cola': 1}),
    givenCents: 1000,
    staff: shop.chef,
  );
  expect((await r3.print).ok, isTrue);
  _later(shop);
  await _card(
    sales,
    id: 'abend-4',
    cart: billOf((await orders.find(t3.id))!),
    shop: shop,
    chef: true,
    cashPartCents: 100,
  );
}

/// Imbiss: ein Bon bar (Anna), einer mit Karte (Chef), der Chef storniert
/// den ersten, dann noch einer bar (Anna); jeder mit Küchenbon.
Future<void> _imbiss(TestShop shop, ProviderContainer c) async {
  final sales = c.read(saleServiceProvider);
  _later(shop);
  final r1 = await sales.completeCash(
    saleId: 'imbiss-1',
    cart: cart,
    givenCents: 2000,
    staff: shop.anna,
  );
  expect((await r1.print).ok, isTrue);
  expect((await r1.kitchen)!.ok, isTrue);
  _later(shop);
  await _card(sales, id: 'imbiss-2', cart: cartCard, shop: shop, chef: true);
  _later(shop);
  final storno = await sales.voidReceipt(r1.receipt.id, staff: shop.chef);
  expect((await storno.print).ok, isTrue);
  _later(shop);
  final r3 = await sales.completeCash(
    saleId: 'imbiss-3',
    cart: cartCard,
    givenCents: 1000,
    staff: shop.anna,
  );
  expect((await r3.print).ok, isTrue);
  expect((await r3.kitchen)!.ok, isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledFonts);

  test('ohne Handgerät: ein Abend an der Kassa (bestellen, bar, Karte, '
      'getrennt, Storno, Abschluss) ergibt dieselben Bons, Drucke, '
      'Lade-Befehle und Protokolle wie die Aufzeichnung aus 1.17.0', () async {
    final actual = {
      'restaurant': await _evening(RegisterKind.restaurant, _restaurant),
      'imbiss': await _evening(RegisterKind.imbiss, _imbiss),
    };
    final file = File(_expectedPath);
    if (Platform.environment['KASSA_RECORD_4B2_OFF'] == '1') {
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(actual)}\n',
      );
      return;
    }
    final expected = jsonDecode(file.readAsStringSync()) as Map;
    for (final evening in const ['restaurant', 'imbiss']) {
      final a = actual[evening]!;
      final e = expected[evening] as Map;
      for (final printer in const ['receiptPrinter', 'kitchenPrinter']) {
        final got = a[printer]! as List;
        final want = e[printer] as List;
        expect(got.length, want.length, reason: '$evening $printer: Anzahl');
        for (var i = 0; i < want.length; i++) {
          expect(
            base64Decode(got[i] as String),
            base64Decode(want[i] as String),
            reason: '$evening $printer #$i',
          );
        }
      }
      expect(a['payments'], e['payments'], reason: '$evening: Zahlungen');
      expect(a['orders'], e['orders'], reason: '$evening: Protokoll');
      expect(a['drafts'], e['drafts'], reason: '$evening: Entwürfe');
    }
    // Es gab etwas zu vergleichen: Bons mit und ohne Lade, Karte mit
    // Trinkgeld und Bar-Teil, Gang, Storno, Bericht.
    final restaurant = expected['restaurant'] as Map;
    final imbiss = expected['imbiss'] as Map;
    expect(restaurant['receiptPrinter'], hasLength(9));
    // Bar, bar, Karte mit Bar-Teil: die Lade geht auf; Karte allein nicht.
    expect(_kicks(restaurant['receiptPrinter'] as List), 3);
    expect(
      (restaurant['orders'] as Map)['bestellung-tisch-5'].toString(),
      contains('course_called'),
    );
    expect(
      (restaurant['payments'] as List).map((p) => jsonDecode(p as String)['kind']),
      ['cash', 'card', 'cash', 'cash', 'card'],
    );
    expect(
      (imbiss['payments'] as List).map((p) => jsonDecode(p as String)['kind']),
      ['cash', 'card', 'cash', 'cash'],
    );
    expect(imbiss['receiptPrinter'], hasLength(9));
    // Bar, bar: die Lade geht auf; Karte und Storno nicht.
    expect(_kicks(imbiss['receiptPrinter'] as List), 2);
  });
}
