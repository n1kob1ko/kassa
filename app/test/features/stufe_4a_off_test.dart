// Mit den Vorgaben der Stufe 4a (wer einen besetzten Tisch öffnen darf:
// alle; nach dem Bonieren nicht abmelden; Trinkgeld nicht bar auszahlen) ist
// kein Bon, kein Küchenbon, kein Tagesbericht und kein Eintrag im Protokoll
// der Bestellungen anders als in 1.15.0. Ein Abend im Restaurant und einer im
// Imbiss: Alles, was an die Drucker geht, und das Protokoll jeder Bestellung
// ist Byte für Byte wie in `stufe_4a_off_expected.json`. Diese Datei hat der
// Test selbst mit dem Code von 1.15.0 aufgezeichnet (vor der Änderung an
// `database.dart`), mit
//
//   KASSA_RECORD_4A_OFF=1 flutter test test/features/stufe_4a_off_test.dart
//
// Danach wird nie mehr aufgezeichnet. Kennungen, die der Zufall vergibt
// (UUIDs von Personen, Zeilen, Tagen und Bons), werden in der Reihenfolge
// ihres ersten Auftretens durch `<id1>`, `<id2>` … ersetzt.
//
// Der Test vergleicht Drucke und das Protokoll der Bestellungen, keine
// Bildschirme. Dass bei "Imbiss" kein Bildschirm anders ist, tragen die
// unveränderten alten Bilder und Tests (keine der genannten Stellen A bis I
// betrifft den Imbiss) und die Tests "bei Imbiss nicht" in jedem Teil der
// Stufe.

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
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/close/report_print.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

const _expectedPath = 'test/features/stufe_4a_off_expected.json';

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
/// [kind], die Vorgaben von 4a. [run] spielt ihn; danach der Tagesbericht.
/// Ergebnis: alles, was an die Drucker ging (Base64, der Reihe nach), und
/// das Protokoll jeder Bestellung.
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
            settings.printerAddress == '192.168.0.50' ? receiptT : kitchenT,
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
        printerAddress: '192.168.0.50',
        cashDrawerEnabled: false,
        kitchenMode: KitchenMode.receiptPrinter,
        registerKind: kind,
        tableCount: 12,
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
    // Die Vorgaben von 4a, nichts eingestellt.
    final s = await repo.current();
    expect(
      (s.tableAccess, s.logoutAfterOrder, s.tipPayoutCash),
      (TableAccess.all, false, false),
    );

    await run(shop, container);

    shop.clock.value = shop.clock.value.add(const Duration(hours: 1));
    final summary = await shop.days.summary();
    expect(
      (await container.read(reportPrintProvider).printDay(summary!)).ok,
      isTrue,
    );

    final names = <String, String>{};
    final orders = container.read(orderRepositoryProvider);
    final ids = [
      for (final r in await shop.db
          .customSelect('SELECT id FROM orders ORDER BY opened_at, id')
          .get())
        r.read<String>('id'),
    ];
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

/// Restaurant: Tisch 5 (Anna, zwei Runden), Storno einer Cola, Tisch
/// wechseln auf 8, Tisch 3 (Chef), Theke 1 nur mit Entwurf; Tisch 8 zahlt
/// alles bar (Anna), Tisch 3 zahlt einen Teil (Chef) und dann den Rest.
Future<void> _restaurant(TestShop shop, ProviderContainer c) async {
  final orders = c.read(orderRepositoryProvider);
  final sales = c.read(saleServiceProvider);
  _later(shop);
  await tisch5(orders, staff: shop.anna);
  await _printSlips(c, tisch5Id);
  _later(shop);
  var order = (await orders.find(tisch5Id))!;
  await orders.cancel(
    tisch5Id,
    lineId: lineOfItem(order, 'cola').id,
    quantity: 1,
    reason: CancelReason.wrongEntry,
    staff: shop.anna,
    kitchenOn: true,
  );
  await _printSlips(c, tisch5Id);
  _later(shop);
  await orders.moveToTable(tisch5Id, 8, staff: shop.anna, kitchenOn: true);
  await _printSlips(c, tisch5Id);
  _later(shop);
  final t3 = await tableOrder(orders, number: 3, staff: shop.chef);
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
  order = (await orders.find(tisch5Id))!;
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
    cart: billOf(t3, {'cola': 1}),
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

  test('Restaurant und Imbiss mit den Vorgaben: Bon, Küchenbon, '
      'Tagesbericht und Protokoll Byte für Byte wie in 1.15.0', () async {
    final actual = {
      'restaurant': await _evening(RegisterKind.restaurant, _restaurant),
      'imbiss': await _evening(RegisterKind.imbiss, _imbiss),
    };
    final file = File(_expectedPath);
    if (Platform.environment['KASSA_RECORD_4A_OFF'] == '1') {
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
    }
    // Es gab etwas zu vergleichen: Bons, Küchenbons und Tagesbericht.
    expect(
      (expected['restaurant'] as Map)['receiptPrinter'],
      hasLength(greaterThan(8)),
    );
    expect((expected['imbiss'] as Map)['receiptPrinter'], hasLength(5));
  });
}
