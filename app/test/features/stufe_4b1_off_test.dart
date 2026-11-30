// Ohne Handgerät ist nichts anders (Stufe 4b-1): kein Bon, kein Küchenbon,
// kein Bericht des Abschlusses, kein Eintrag im Protokoll der Bestellungen
// und kein gespeicherter Entwurf ist anders als in 1.16.0. Ein Abend im
// Restaurant (bestellen, Gang abrufen, Storno, kassieren, Abschluss) und
// einer im Imbiss (kassieren, Abschluss): Alles, was an die Drucker geht,
// das Protokoll und der Entwurf jeder Bestellung sind Byte für Byte wie in
// `stufe_4b1_off_expected.json`. Diese Datei hat der Test selbst mit dem
// Code von 1.16.0 aufgezeichnet (vor der Änderung an `database.dart`), mit
//
//   KASSA_RECORD_4B1_OFF=1 flutter test test/features/stufe_4b1_off_test.dart
//
// Danach wird nie mehr aufgezeichnet. Kennungen, die der Zufall vergibt
// (UUIDs von Personen, Zeilen, Tagen und Bons), werden in der Reihenfolge
// ihres ersten Auftretens durch `<id1>`, `<id2>` … ersetzt.
//
// Am Ende jedes Abends sind die Tabellen `handhelds` und
// `handheld_commands` leer (dieser Teil kam nach der Aufzeichnung dazu).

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
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

const _expectedPath = 'test/features/stufe_4b1_off_expected.json';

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

/// Ein Abend: Kassa mit Drucker (Bon und Küchenbon am Bondrucker), Art
/// [kind], Gänge im Restaurant an. [run] spielt ihn; danach schließt der
/// Chef den Tag ab (gezählt ist das Soll), und der Bericht wird gedruckt.
/// Ergebnis: alles, was an die Drucker ging (Base64, der Reihe nach), das
/// Protokoll und der Entwurf jeder Bestellung.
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
        cashDrawerEnabled: false,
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

    // Ohne Handgerät bleiben die Tabellen der Handgeräte leer (nach der
    // Aufzeichnung dazugekommen, nicht Teil der festgehaltenen Werte).
    for (final table in const ['handhelds', 'handheld_commands']) {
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
    return {
      'receiptPrinter': [for (final b in receiptT.sent) base64Encode(b)],
      'kitchenPrinter': [for (final b in kitchenT.sent) base64Encode(b)],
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

/// Restaurant: Tisch 5 (Anna) mit zwei Gängen, Tisch 3 (Chef: zwei Cola und
/// Teigtaschen), Theke 1 nur
/// mit Entwurf; Anna ruft an Tisch 5 den 2. Gang ab, der Chef storniert an
/// Tisch 3 die Teigtaschen; Tisch 5 zahlt alles bar (Anna), Tisch 3 zahlt
/// eine Cola (Chef) und dann den Rest.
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
    lines: const Cart.empty().add(cola).add(cola).add(teigtaschen),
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

  _later(shop);
  final order = (await orders.find(tisch5Id))!;
  final r1 = await sales.completeCash(
    saleId: 'abend-1',
    cart: billOf(order),
    givenCents: 5000,
    staff: shop.anna,
  );
  expect((await r1.print).ok, isTrue);
  _later(shop);
  final r2 = await sales.completeCash(
    saleId: 'abend-2',
    cart: billOf((await orders.find(t3.id))!, {'cola': 1}),
    givenCents: 500,
    staff: shop.chef,
  );
  expect((await r2.print).ok, isTrue);
  _later(shop);
  final rest = (await orders.find(t3.id))!;
  final r3 = await sales.completeCash(
    saleId: 'abend-3',
    cart: billOf(rest),
    givenCents: 1000,
    staff: shop.chef,
  );
  expect((await r3.print).ok, isTrue);
}

/// Imbiss: zwei Bons bar (Anna, dann Chef), jeder mit Küchenbon.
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
  final r2 = await sales.completeCash(
    saleId: 'imbiss-2',
    cart: cartCard,
    givenCents: 1000,
    staff: shop.chef,
  );
  expect((await r2.print).ok, isTrue);
  expect((await r2.kitchen)!.ok, isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledFonts);

  test('stufe_4b1_off: ein Abend bei "Restaurant" ohne Handgerät (bestellen, '
      'Gang, Storno, kassieren, Abschluss): Bons, Küchenbons, Protokoll und '
      'Bericht Byte für Byte wie die festgehaltenen Werte aus 1.16.0; '
      'handhelds und handheld_commands bleiben leer', () async {
    final actual = {
      'restaurant': await _evening(RegisterKind.restaurant, _restaurant),
      'imbiss': await _evening(RegisterKind.imbiss, _imbiss),
    };
    final file = File(_expectedPath);
    if (Platform.environment['KASSA_RECORD_4B1_OFF'] == '1') {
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
      expect(a['orders'], e['orders'], reason: '$evening: Protokoll');
      expect(a['drafts'], e['drafts'], reason: '$evening: Entwürfe');
    }
    // Es gab etwas zu vergleichen: Bons, Küchenbons, Gang, Storno, Bericht.
    final restaurant = expected['restaurant'] as Map;
    expect(restaurant['receiptPrinter'], hasLength(8));
    expect(
      (restaurant['orders'] as Map)['bestellung-tisch-5'].toString(),
      contains('course_called'),
    );
    expect((expected['imbiss'] as Map)['receiptPrinter'], hasLength(5));
  });
}
