// Der gedruckte Bon mit dem Namen der Bestellung (Task 16, Spec 5.6): direkt
// unter "Bon Nr." steht "Tisch 5", auch am Storno-Bon und an der Rechnung.
// Ein Bon ohne Bestellung druckt jede Zeile wie in 1.12.0.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/customer.dart';
import 'package:kassa/domain/print_document.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/receipt_layout.dart';

import '../support/orders.dart';
import '../support/sales.dart';
import 'receipt_layout_test.dart' show business, row, texts;

/// Jeder Auftrag mit allem, was der Drucker bekommt.
String _describe(PrintOp o) => switch (o) {
  PrintText() => 'text ${o.align.name} ${o.bold} ${o.size.name} ${o.text}',
  PrintFeed() => 'feed ${o.lines}',
  PrintQr() => 'qr ${o.data}',
  PrintCut() => 'cut',
  PrintDrawerKick() => 'drawer',
};

List<String> _all(List<PrintOp> ops) => [for (final o in ops) _describe(o)];

ReceiptRecipient _recipient(Receipt r) => ReceiptRecipient(
  receiptId: r.id,
  version: 0,
  customerId: 'k1',
  name: 'Muster GmbH',
  addressLine1: 'Musterweg 1',
  addressLine2: '1010 Wien',
  vatId: 'ATU00000000',
  createdAt: DateTime(2026, 11, 17, 11, 5),
  staffId: 's',
  staffName: 'Anna',
);

// Die Vorlage aus 1.12.0: so druckt `layoutReceipt` von Commit 832ef94 den
// Barbon aus [cart] (20,00 € gegeben), seinen Storno-Bon und die Rechnung
// dazu (Zeile für Zeile mit Ausrichtung, Fett und Größe).
const _sale = [
  'text center true doubleBoth Beispiel-Imbiss',
  'text center false normal Musterstraße 1',
  'text center false normal 1010 Wien',
  'text center false normal UID ATU12345678',
  'text left false normal ------------------------------------------------',
  'text left false normal Bon Nr. 1                       17.11.2026 11:00',
  'text left false normal Bedienung: Anna',
  'text left false normal ------------------------------------------------',
  'text left false normal 2 x Cola 0,33 l                             5,80',
  'text left false normal     je 2,90',
  'text left false normal 1 x Huhn Bowl                              11,90',
  'text left false normal     XXL (+2,00)',
  'text left false normal     Nudeln',
  'text left false normal ------------------------------------------------',
  'text left false normal Pfand                                       0,50',
  'text left true doubleHeight SUMME EUR                                  18,20',
  'text left false normal ------------------------------------------------',
  'text left false normal 20 % MwSt 0,97  Netto 4,83                  5,80',
  'text left false normal 10 % MwSt 1,08  Netto 10,82                11,90',
  'text left false normal Bar                                        18,20',
  'text left false normal Gegeben                                    20,00',
  'text left false normal Rückgeld                                    1,80',
  'feed 1',
  'text center false normal Danke und bis bald!',
  'feed 1',
  'text center true normal TESTBON',
  'text center false normal Keine gültige Rechnung',
  'feed 3',
  'cut',
];
const _void = [
  'text center true doubleBoth Beispiel-Imbiss',
  'text center false normal Musterstraße 1',
  'text center false normal 1010 Wien',
  'text center false normal UID ATU12345678',
  'text left false normal ------------------------------------------------',
  'text center true normal STORNO',
  'text center false normal zu Bon Nr. 1',
  'text left false normal Bon Nr. 2                       17.11.2026 11:00',
  'text left false normal Bedienung: Chef',
  'text left false normal ------------------------------------------------',
  'text left false normal -2 x Cola 0,33 l                           -5,80',
  'text left false normal     je 2,90',
  'text left false normal -1 x Huhn Bowl                            -11,90',
  'text left false normal     XXL (+2,00)',
  'text left false normal     Nudeln',
  'text left false normal ------------------------------------------------',
  'text left false normal Pfand                                      -0,50',
  'text left true doubleHeight SUMME EUR                                 -18,20',
  'text left false normal ------------------------------------------------',
  'text left false normal 20 % MwSt -0,97  Netto -4,83               -5,80',
  'text left false normal 10 % MwSt -1,08  Netto -10,82             -11,90',
  'text left false normal Bar                                       -18,20',
  'text left false normal Gegeben                                     0,00',
  'text left false normal Rückgeld                                    0,00',
  'feed 1',
  'text center false normal Danke und bis bald!',
  'feed 1',
  'text center true normal TESTBON',
  'text center false normal Keine gültige Rechnung',
  'feed 3',
  'cut',
];
const _invoice = [
  'text center true doubleBoth Beispiel-Imbiss',
  'text center false normal Musterstraße 1',
  'text center false normal 1010 Wien',
  'text center false normal UID ATU12345678',
  'text left false normal ------------------------------------------------',
  'text center true normal RECHNUNG',
  'text center false normal Rechnung Nr. 1',
  'text left false normal An:',
  'text left false normal     Muster GmbH',
  'text left false normal     Musterweg 1',
  'text left false normal     1010 Wien',
  'text left false normal     UID ATU00000000',
  'text left false normal ------------------------------------------------',
  'text left false normal Bon Nr. 1                       17.11.2026 11:00',
  'text left false normal Bedienung: Anna',
  'text left false normal ------------------------------------------------',
  'text left false normal 2 x Cola 0,33 l                             5,80',
  'text left false normal     je 2,90',
  'text left false normal 1 x Huhn Bowl                              11,90',
  'text left false normal     XXL (+2,00)',
  'text left false normal     Nudeln',
  'text left false normal ------------------------------------------------',
  'text left false normal Pfand                                       0,50',
  'text left true doubleHeight SUMME EUR                                  18,20',
  'text left false normal ------------------------------------------------',
  'text left false normal 20 % MwSt 0,97  Netto 4,83                  5,80',
  'text left false normal 10 % MwSt 1,08  Netto 10,82                11,90',
  'text left false normal Bar                                        18,20',
  'text left false normal Gegeben                                    20,00',
  'text left false normal Rückgeld                                    1,80',
  'feed 1',
  'text center false normal Danke und bis bald!',
  'feed 1',
  'text center true normal TESTBON',
  'text center false normal Keine gültige Rechnung',
  'feed 3',
  'cut',
];

void main() {
  late TestShop shop;
  setUp(() async => shop = await TestShop.open());
  tearDown(() => shop.close());

  test('Bon mit orderName: nach "Bon Nr. 1042" kommt die Zeile "Tisch 5"; '
      'Storno-Bon und Rechnung ebenso', () async {
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    final order = await tisch5(orders);
    final sale = await shop.receipts.finalizeCashSale(
      saleId: 'b1',
      cart: billOf(order, {'cola': 1}),
      givenCents: 1000,
      staff: shop.anna,
    );
    expect(sale.orderName, 'Tisch 5');
    final voided = await shop.receipts.voidReceipt(sale.id, staff: shop.chef);

    void nameAfterNumber(List<PrintOp> ops, int number, [int columns = 48]) {
      final t = texts(ops);
      final at = t.indexOf(row('Bon Nr. $number', '17.11.2026 11:00', columns));
      expect(at, greaterThan(0));
      expect(t[at + 1], 'Tisch 5');
      expect(t[at + 2], startsWith('Bedienung: '));
      final name = ops.whereType<PrintText>().singleWhere(
        (o) => o.text == 'Tisch 5',
      );
      expect(
        (name.align, name.bold, name.size),
        (PrintAlign.left, true, PrintSize.normal),
      );
    }

    nameAfterNumber(layoutReceipt(sale, business), sale.number);
    nameAfterNumber(
      layoutReceipt(voided, business, voidedNumber: sale.number),
      voided.number,
    );
    nameAfterNumber(
      layoutReceipt(sale, business, recipient: _recipient(sale)),
      sale.number,
    );
    // Schmales Papier: dieselbe Zeile.
    nameAfterNumber(
      layoutReceipt(sale, business, columns: 32),
      sale.number,
      32,
    );
  });

  test(
    'Bon ohne Bestellung: derselbe Ausdruck wie die Vorlage aus 1.12.0',
    () async {
      final sale = await shop.sell('s1');
      final voided = await shop.receipts.voidReceipt(sale.id, staff: shop.chef);
      expect((sale.orderId, sale.orderName), (null, null));
      expect(_all(layoutReceipt(sale, business)), _sale);
      expect(
        _all(layoutReceipt(voided, business, voidedNumber: sale.number)),
        _void,
      );
      expect(
        _all(layoutReceipt(sale, business, recipient: _recipient(sale))),
        _invoice,
      );
    },
  );
}
