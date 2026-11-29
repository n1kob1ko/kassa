// Die Zwischenrechnung am Bondrucker (Task 14, Spec 5.7): immer deutsch,
// ohne Bon-Nummer, QR-Code, Signatur, Steuer und Kassen-ID.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/business_info.dart';
import 'package:kassa/domain/interim_layout.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/print_builder.dart' show amount;
import 'package:kassa/domain/print_document.dart';

import '../support/orders.dart';
import '../support/sales.dart';

const _business = BusinessInfo(
  name: 'Beispiel-Gasthaus',
  addressLines: ['Hauptstraße 1', '1010 Wien'],
  vatId: 'ATU12345678',
  receiptFooter: 'Danke und bis bald!',
);

final _at = DateTime(2026, 11, 17, 19, 30);

List<String> _texts(List<PrintOp> ops) => [
  for (final o in ops)
    if (o is PrintText) o.text,
];

/// [line] mit [paid] bezahlten Stück.
OrderLine _paid(OrderLine line, int paid) => OrderLine(
  id: line.id,
  orderId: line.orderId,
  roundId: line.roundId,
  round: line.round,
  position: line.position,
  snapshot: line.snapshot,
  unitPriceCents: line.unitPriceCents,
  unitDepositCents: line.unitDepositCents,
  forKitchen: line.forKitchen,
  orderedQuantity: line.orderedQuantity,
  cancelledQuantity: line.cancelledQuantity,
  paidQuantity: paid,
  createdAt: line.createdAt,
  staffId: line.staffId,
  staffName: line.staffName,
);

void main() {
  late TestShop shop;
  late OrderRepository orders;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
  });
  tearDown(() => shop.close());

  test('Tisch 5: Kopf, zweimal "Zwischenrechnung. Keine Rechnung.", vier '
      'offene Stück, Summe 24,70; kein QR, keine Bon-Nummer, kein '
      '"Kassen-ID"', () async {
    final order = await tisch5(orders);
    final ops = layoutInterimBill(
      order,
      business: _business,
      columns: 48,
      printedAt: _at,
    );
    final texts = _texts(ops);
    final all = texts.join('\n');

    expect(texts.first, 'Beispiel-Gasthaus');
    expect(all, contains('Hauptstraße 1'));
    final titles = [
      for (final o in ops)
        if (o is PrintText && o.text == 'Zwischenrechnung. Keine Rechnung.') o,
    ];
    expect(titles, hasLength(2));
    for (final o in titles) {
      expect(o.bold, isTrue);
      expect(o.size, PrintSize.doubleHeight);
      expect(o.align, PrintAlign.center);
    }
    expect(texts.where((x) => x.contains('Tisch 5')), hasLength(1));
    expect(all, contains('17.11.2026 19:30'));

    final goods = texts.where((x) => x.contains(' x ')).toList();
    expect(goods, hasLength(3));
    expect(goods.where((x) => x.startsWith('2 x Cola')), hasLength(1));
    expect(goods.where((x) => x.startsWith('1 x Huhn Bowl')), hasLength(1));
    expect(goods.where((x) => x.startsWith('1 x Teigtaschen')), hasLength(1));
    // Die Optionen der Bowl eingerückt darunter.
    expect(all, contains('    XXL'));
    expect(all, contains('    Nudeln'));
    // Je Zeile der Betrag ohne Pfand, dann das Pfand, dann die Summe.
    final deposit = order.openDepositCents;
    expect(deposit, greaterThan(0));
    final pfand = texts.singleWhere((x) => x.startsWith('Pfand'));
    expect(pfand.length, 48);
    final sum = ops.whereType<PrintText>().singleWhere(
      (o) => o.text.startsWith('SUMME EUR'),
    );
    expect(sum.text, endsWith('24,70'));
    expect(sum.bold, isTrue);
    expect(order.openCents, 2470);

    expect(ops.whereType<PrintQr>(), isEmpty);
    expect(ops.last, isA<PrintCut>());
    for (final banned in [
      'Bon Nr',
      'Kassen-ID',
      'MwSt',
      'UID',
      'Rechnung Nr',
      'RECHNUNG',
      'Bedienung',
      'Danke',
    ]) {
      expect(all, isNot(contains(banned)), reason: banned);
    }
    // Der Titel steht oben (nach dem Kopf) und unten (vor dem Schnitt).
    expect(texts.indexOf('Zwischenrechnung. Keine Rechnung.'), lessThan(5));
    expect(texts.last, 'Zwischenrechnung. Keine Rechnung.');
  });

  test('stornierte und bezahlte Stück stehen nicht darauf', () async {
    var order = await tisch5(orders);
    order = await cancelOne(orders, order, 'cola');
    // Teigtaschen bezahlt: nur der Stand an der Zeile zählt.
    order = Order(
      id: order.id,
      kind: order.kind,
      number: order.number,
      state: order.state,
      openedAt: order.openedAt,
      openedById: order.openedById,
      openedByName: order.openedByName,
      lines: [
        for (final l in order.lines)
          l.snapshot.itemId == 'teigtaschen' ? _paid(l, 1) : l,
      ],
    );
    final texts = _texts(
      layoutInterimBill(
        order,
        business: _business,
        columns: 48,
        printedAt: _at,
      ),
    );
    final goods = texts.where((x) => x.contains(' x ')).toList();
    expect(goods, hasLength(2));
    expect(goods.where((x) => x.startsWith('1 x Cola')), hasLength(1));
    expect(goods.where((x) => x.startsWith('1 x Huhn Bowl')), hasLength(1));
    expect(texts.join('\n'), isNot(contains('Teigtaschen')));
    final sum = texts.singleWhere((x) => x.startsWith('SUMME EUR'));
    expect(sum, endsWith(amount(order.openCents)));
  });

  for (final columns in [48, 42, 32]) {
    test('$columns Spalten: keine Zeile zu lang', () async {
      final order = await tisch5(orders);
      final ops = layoutInterimBill(
        order,
        business: const BusinessInfo(
          name: 'Gasthaus zum goldenen Hirschen am Stadtrand',
          addressLines: ['Eine sehr lange Straße mit Namen 123', '1010 Wien'],
        ),
        columns: columns,
        printedAt: _at,
      );
      for (final o in ops.whereType<PrintText>()) {
        final width = o.text.length * (o.size == PrintSize.doubleBoth ? 2 : 1);
        expect(width, lessThanOrEqualTo(columns), reason: o.text);
      }
      final all = _texts(ops).join(' ');
      // Der Titel bricht bei 32 Spalten um, steht aber zweimal ganz da.
      expect('Zwischenrechnung. Keine Rechnung.'.allMatches(all).length, 2);
      expect(
        _texts(ops).singleWhere((x) => x.startsWith('SUMME EUR')),
        endsWith('24,70'),
      );
    });
  }
}
