// Stufe 4b-2a, Task 5: Ein Bon vom Handgerät ist derselbe wie an der Kassa
// (Spec 5.3 Schritt 2): dieselbe Stelle (`finalizeCashSale` mit
// `Cart.forOrder`), dieselbe Belegnummer, Signatur, Zahlung, dasselbe
// Protokoll der Bestellung, derselbe Ausdruck.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show ReceiptMode;
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/escpos.dart';
import 'package:kassa/domain/business_info.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/receipt_layout.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/orders.dart';
import 'runner_rig.dart';

/// Die Tabellen, die ein Bar-Bon aus einer Bestellung schreibt oder ändert.
/// `receipt_deliveries` fehlt: Den Druck des Bons vom Handgerät stößt erst
/// `outputRemoteSale` an (Aufgabe 6); die Druckdaten vergleicht der Test
/// selbst.
const _tables = [
  'business_days',
  'receipts',
  'receipt_lines',
  'receipt_line_options',
  'payments',
  'vouchers',
  'voucher_movements',
  'rksv_chains',
  'rksv_entries',
  'rksv_state',
  'orders',
  'order_lines',
  'order_events',
  'order_payments',
  'kitchen_slips',
];

/// Eine Kassa mit laufender Signatur, offenem Tag `tag-1`, Bondrucker und
/// Tisch 5 (feste Kennungen der Zeilen): 2 x Cola, Huhn Bowl XXL mit Nudeln,
/// dann Teigtaschen.
Future<(RunnerRig, Order)> _kassa() async {
  final rig = await RunnerRig.open();
  await rig.shop.insertDay('tag-1', rig.shop.clock.now());
  await rig.startSignature(seed: 11);
  await rig.configure(
    (s) => s.copyWith(
      printerKind: PrinterKind.network,
      printerAddress: '192.0.2.50',
      receiptMode: ReceiptMode.alwaysPrint,
    ),
  );
  await rig.orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'runde-1',
    lines: const Cart.empty()
        .add(cola, lineId: 'z-cola')
        .add(cola, lineId: 'z-cola')
        .add(huhnBowl, options: [xxl, nudeln], lineId: 'z-bowl'),
    staff: rig.ben,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  final placed = await rig.orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'runde-2',
    lines: const Cart.empty().add(teigtaschen, lineId: 'z-teig'),
    staff: rig.ben,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  return (rig, placed.order);
}

/// Alle Zeilen von [_tables] in [rig], je Tabelle in der Reihenfolge des
/// Schreibens. Die Kennungen der Personen und der Zeilen der Bestellung (je
/// Kassa zufällig) stehen als Name oder Platz da, auch in Texten.
Future<Map<String, List<Map<String, Object?>>>> _dump(RunnerRig rig) async {
  final lines = await rig.shop.db
      .customSelect('SELECT id FROM order_lines ORDER BY round, position')
      .get();
  final people = {
    rig.anna.id: '<anna>',
    rig.chef.id: '<chef>',
    rig.ben.id: '<ben>',
    for (var i = 0; i < lines.length; i++)
      lines[i].read<String>('id'): '<zeile-$i>',
  };
  Object? plain(Object? v) {
    if (v is! String) return v;
    var s = v;
    for (final e in people.entries) {
      s = s.replaceAll(e.key, e.value);
    }
    return s;
  }

  return {
    for (final t in _tables)
      t: [
        for (final r
            in await rig.shop.db
                .customSelect('SELECT * FROM $t ORDER BY rowid')
                .get())
          {for (final e in r.data.entries) e.key: plain(e.value)},
      ],
  };
}

/// Die Bytes, die der Bondrucker für [receipt] bekommt (ohne Lade).
List<int> _printBytes(Receipt receipt) => encodeEscPos(
  layoutReceipt(receipt, const BusinessInfo(name: 'Beispiel-Imbiss')),
);

void main() {
  test('derselbe Tisch einmal an der Kassa (SaleService.completeCash) und '
      'einmal über den Auftrag kassiert, mit derselben Uhr und derselben '
      'Kennung: Bon, Zeilen, Steuer, Zahlung, Eintrag im RKSV-Journal und '
      'Druckdaten sind gleich', () async {
    // An der Kassa.
    final (register, atRegister) = await _kassa();
    addTearDown(register.close);
    final printer = FakePrinter();
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(register.shop.db),
        clockProvider.overrideWithValue(register.shop.clock),
        receiptRepositoryProvider.overrideWithValue(register.payReceipts),
        receiptPrinterProvider.overrideWithValue(printer),
      ],
    );
    addTearDown(container.dispose);
    final sale = await container
        .read(saleServiceProvider)
        .completeCash(
          saleId: 'bon-1',
          cart: billOf(atRegister),
          givenCents: 5000,
          staff: register.anna,
        );
    expect((await sale.print).ok, isTrue);

    // Über den Auftrag eines Handgeräts.
    final (remote, atRemote) = await _kassa();
    addTearDown(remote.close);
    final answer = await remote.payRunner.run(
      'auftrag-1',
      PayCash(
        orderId: atRemote.id,
        units: [
          for (final l in atRemote.openLines)
            PayUnit(lineId: l.id, quantity: l.openQuantity),
        ],
        givenCents: 5000,
        expectDueCents: 2470,
        receiptId: 'bon-1',
      ),
      handheldId: 'h1',
      staff: remote.anna,
    );
    expect(answer.ok, isTrue);

    final a = await _dump(register);
    final b = await _dump(remote);
    expect(a['receipts'], hasLength(1));
    expect(a['rksv_entries'], hasLength(1));
    expect(a['order_payments'], isNotEmpty);
    for (final t in _tables) {
      expect(b[t], a[t], reason: t);
    }

    final fromRegister = printer.receiptJobs.single.receipt;
    final fromRemote = remote.remoteSales.single;
    expect(fromRegister.rksv!.damaged, isFalse);
    expect(fromRegister.grossByRate, fromRemote.grossByRate);
    expect(_printBytes(fromRemote), _printBytes(fromRegister));
    expect(
      _printBytes(await remote.payReceipts.byId('bon-1')),
      _printBytes(fromRegister),
    );
    // Der Ausdruck trägt den QR-Code der Signatur.
    expect(fromRemote.rksv!.qrText, fromRegister.rksv!.qrText);
    expect(fromRemote.rksv!.qrText, isNotEmpty);
  });

  test('dieselben Stück, vom Handgerät in umgekehrter Reihenfolge geschickt, '
      'ergeben denselben Bon (Zeilen und Druckbytes) wie in '
      'Bestellreihenfolge', () async {
    Future<(RunnerRig, RemoteAnswer)> payIn({required bool reversed}) async {
      final (rig, order) = await _kassa();
      addTearDown(rig.close);
      final units = [
        for (final l in order.openLines)
          PayUnit(lineId: l.id, quantity: l.openQuantity),
      ];
      final answer = await rig.payRunner.run(
        'auftrag-1',
        PayCash(
          orderId: order.id,
          units: reversed ? units.reversed.toList() : units,
          givenCents: 5000,
          expectDueCents: 2470,
          receiptId: 'bon-1',
        ),
        handheldId: 'h1',
        staff: rig.anna,
      );
      return (rig, answer);
    }

    final (inOrder, a) = await payIn(reversed: false);
    final (backwards, b) = await payIn(reversed: true);
    expect(a.ok, isTrue);
    expect(b, a);

    final first = await _dump(inOrder);
    final second = await _dump(backwards);
    expect(first['receipt_lines'], hasLength(3));
    for (final t in _tables) {
      expect(second[t], first[t], reason: t);
    }
    final r1 = await inOrder.payReceipts.byId('bon-1');
    final r2 = await backwards.payReceipts.byId('bon-1');
    expect([for (final l in r2.lines) l.itemId], [
      'cola',
      'huhn-bowl',
      'teigtaschen',
    ]);
    expect(_printBytes(r2), _printBytes(r1));
  });
}
