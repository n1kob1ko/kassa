import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/discount.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_line_snapshot.dart';

import '../support/demo_fixtures.dart';

const _ref = CartOrderRef(orderId: 'o-1', name: 'Tisch 5');

/// Ein Schnappschuss, wie ihn der Bon von heute für diese Zeile schreiben
/// würde.
OrderLineSnapshot _snap(CartLine l) => l.snapshot({
  for (final g in bowlTemplate.groups)
    for (final o in g.options) o.id: g.name,
});

OrderLine _orderLine(
  String id,
  OrderLineSnapshot snapshot, {
  int ordered = 1,
  int paid = 0,
  int cancelled = 0,
}) => OrderLine(
  id: id,
  orderId: 'o-1',
  roundId: 'r-1',
  round: 1,
  position: 0,
  snapshot: snapshot,
  forKitchen: true,
  orderedQuantity: ordered,
  paidQuantity: paid,
  cancelledQuantity: cancelled,
  createdAt: DateTime.utc(2026, 11, 29, 12),
  staffId: 's-1',
  staffName: 'Anna',
);

void main() {
  final bowlOptions = Selection.defaults(bowlTemplate)
      .toggle(basis, reis)
      .toggle(groesse, xxl)
      .chosen;
  final colaLine = const Cart.empty().add(cola, lineId: 'x').lines.single;
  final bowlLine = const Cart.empty()
      .add(huhnBowl, options: bowlOptions, lineId: 'y')
      .lines
      .single;

  Cart twoLines() => Cart.forOrder(_ref, [
    (line: _orderLine('ol-cola', _snap(colaLine), ordered: 2), quantity: 1),
    (line: _orderLine('ol-bowl', _snap(bowlLine)), quantity: 1),
  ]);

  test('forOrder: 1 von 2 Cola und die Bowl: Summe 3,15 + 11,90, Zeilen tragen '
      'die Kennung der Bestellzeile', () {
    final cart = twoLines();
    expect(cart.order!.orderId, 'o-1');
    expect(cart.order!.name, 'Tisch 5');
    expect(cart.lines.map((l) => (l.lineId, l.quantity)), [
      ('ol-cola', 1),
      ('ol-bowl', 1),
    ]);
    expect(cart.lines.every((l) => l.frozen != null), isTrue);
    expect(cart.lines[0].item.id, 'cola');
    expect(cart.lines[1].options.map((o) => o.id), [
      for (final o in bowlOptions) o.id,
    ]);
    expect(cart.lines[0].goodsCents + cart.lines[0].depositCents, 315);
    expect(cart.lines[1].goodsCents, 1190);
    expect(cart.totalCents, 315 + 1190);
  });

  test(
    'forOrder mit Menge über offen oder leerer Liste wirft ArgumentError',
    () {
      final line = _orderLine('ol', _snap(colaLine), ordered: 2, paid: 1);
      expect(() => Cart.forOrder(_ref, []), throwsArgumentError);
      expect(
        () => Cart.forOrder(_ref, [(line: line, quantity: 2)]),
        throwsArgumentError,
      );
      expect(
        () => Cart.forOrder(_ref, [(line: line, quantity: 0)]),
        throwsArgumentError,
      );
      expect(
        Cart.forOrder(_ref, [(line: line, quantity: 1)]).lines,
        hasLength(1),
      );
    },
  );

  test('Preis in der Speisekarte geändert, Artikel gelöscht, Option gelöscht: '
      'rebind und fromJson(toJson) geben denselben Bon', () {
    final cart = twoLines();
    final changed = Catalog(
      business: catalog.business,
      categories: catalog.categories,
      items: [
        for (final i in catalog.items)
          if (i.id == 'cola')
            i.copyWith(priceCents: 999)
          else if (i.id != 'huhn-bowl')
            i,
      ],
      templates: [
        for (final t in catalog.templates)
          ModifierTemplate(id: t.id, name: t.name, groups: const []),
      ],
    );
    final json = jsonEncode(cart.toJson());
    expect(identical(cart.rebind(changed), cart), isTrue);
    for (final back in [
      cart.rebind(changed),
      Cart.fromJson(cart.toJson(), changed),
      Cart.fromJson(jsonDecode(json) as Map<String, dynamic>, changed),
    ]) {
      expect(jsonEncode(back.toJson()), json);
      expect(back.totalCents, 315 + 1190);
      expect(back.order!.name, 'Tisch 5');
      expect(back.lines.map((l) => l.lineId), ['ol-cola', 'ol-bowl']);
    }
  });

  test('add, setQuantity, remove, addOpenAmount, setDepositReturn, '
      'addVoucherSale werfen StateError', () {
    final cart = twoLines();
    expect(() => cart.add(cola), throwsStateError);
    expect(() => cart.setQuantity('ol-cola', 1), throwsStateError);
    expect(() => cart.setQuantity('ol-cola', 0), throwsStateError);
    expect(() => cart.remove('ol-cola'), throwsStateError);
    expect(
      () => cart.addOpenAmount(amountCents: 100, rate: TaxRate.normal),
      throwsStateError,
    );
    expect(
      () => cart.setDepositReturn(depositCents: 25, quantity: 1),
      throwsStateError,
    );
    expect(() => cart.addVoucherSale(valueCents: 1000), throwsStateError);
  });

  test('Rabatt auf Zeile und Bon und ein gewählter Gutschein rechnen wie beim '
      'Bon von heute', () {
    const lineDiscount = Discount.percent(10, DiscountReason.regular);
    const receiptDiscount = Discount.amount(100, DiscountReason.promotion);
    const voucher = AppliedVoucher(
      voucherId: 'v-1',
      code: '11112222',
      balanceCents: 500,
    );
    Cart style(Cart c) => c
        .setLineDiscount(c.lines[1].lineId, lineDiscount)
        .setReceiptDiscount(receiptDiscount)
        .applyVoucher(voucher);

    final today = style(
      const Cart.empty()
          .add(cola, lineId: 'ol-cola')
          .add(huhnBowl, options: bowlOptions, lineId: 'ol-bowl'),
    );
    final ordered = style(twoLines());
    expect(
      (
        ordered.totalCents,
        ordered.goodsCents,
        ordered.depositCents,
        ordered.pricing.discountCents,
        ordered.pricing.dueCents,
        ordered.pricing.grossByRate.toString(),
      ),
      (
        today.totalCents,
        today.goodsCents,
        today.depositCents,
        today.pricing.discountCents,
        today.pricing.dueCents,
        today.pricing.grossByRate.toString(),
      ),
    );
    expect(ordered.pricing.dueCents, lessThan(ordered.totalCents));
    expect(ordered.order, isNotNull);
    expect(ordered.removeVoucher('v-1').vouchers, isEmpty);
    expect(
      ordered.withVoucherBalance('v-1', 50).vouchers.single.balanceCents,
      50,
    );
    // Rabatt und Gutschein überstehen toJson und fromJson.
    final back = Cart.fromJson(ordered.toJson(), catalog);
    expect(back.pricing.dueCents, ordered.pricing.dueCents);
    expect(back.lines[1].discount, lineDiscount);
    expect(back.discount, receiptDiscount);
  });

  test('ein freier Betrag aus einer Bestellung ist eingefroren und bleibt ein '
      'freier Betrag', () {
    final open = const Cart.empty()
        .addOpenAmount(amountCents: 450, rate: TaxRate.reduced1)
        .lines
        .single;
    final cart = Cart.forOrder(_ref, [
      (line: _orderLine('ol-open', _snap(open)), quantity: 1),
    ]);
    expect(cart.lines.single.isOpenAmount, isTrue);
    expect(cart.lines.single.item.id, openAmountItemId(TaxRate.reduced1));
    expect(cart.totalCents, 450);
    final back = Cart.fromJson(cart.toJson(), catalog);
    expect(back.lines.single.isOpenAmount, isTrue);
    expect(back.totalCents, 450);
  });

  test('toJson eines Bons ohne Bestellung ist gleich dem JSON aus 1.12.0', () {
    final cart = const Cart.empty()
        .add(cola, lineId: 'L0')
        .add(cola)
        .setLineDiscount(
          'L0',
          const Discount.percent(10, DiscountReason.regular),
        );
    expect(cart.order, isNull);
    expect(cart.lines.every((l) => l.frozen == null), isTrue);
    expect(
      jsonEncode(cart.toJson()),
      '{"lines":[{"lineId":"L0","itemId":"cola","quantity":2,"optionIds":[],'
      '"discount":{"percent":10,"reason":"regular"}}]}',
    );
    final open = const Cart.empty().addOpenAmount(
      amountCents: 450,
      rate: TaxRate.normal,
      lineId: 'O',
    );
    expect(
      jsonEncode(open.toJson()),
      '{"lines":[{"lineId":"O","itemId":"open-amount-20","quantity":1,'
      '"optionIds":[],"open":{"cents":450,"taxPercent":20}}]}',
    );
  });

  test('toJson mit Bestellung schreibt order und frozen', () {
    final json = twoLines().toJson();
    expect(json['order'], {'id': 'o-1', 'name': 'Tisch 5'});
    final first = (json['lines'] as List).first as Map;
    expect(first['frozen'], _snap(colaLine).toJson());
    expect(first['lineId'], 'ol-cola');
  });

  test('fromJson: frozen ohne order fällt weg; order mit einer unlesbaren Zeile '
      'behält die anderen; wirft nie', () {
    final json = twoLines().toJson();
    final withoutOrder = {...json}..remove('order');
    expect(Cart.fromJson(withoutOrder, catalog).isEmpty, isTrue);
    expect(
      Cart.fromJson({
        ...withoutOrder,
        'order': {'id': 'o-1'},
      }, catalog).isEmpty,
      isTrue,
    );

    final lines = [...(json['lines'] as List)];
    final broken = {
      ...json,
      'lines': [
        {...(lines[0] as Map), 'frozen': 'kaputt'},
        lines[1],
        {'lineId': 'z', 'itemId': 'cola', 'quantity': 1, 'optionIds': []},
        'quatsch',
        lines[1],
      ],
    };
    final back = Cart.fromJson(broken, catalog);
    expect(back.order!.name, 'Tisch 5');
    expect(back.lines.map((l) => l.lineId), ['ol-bowl']);

    // Gemischt: ein Bon von heute mit einer Zeile "frozen" behält die anderen.
    final today = const Cart.empty().add(cola, lineId: 'a').toJson();
    final mixed = {
      ...today,
      'lines': [...(today['lines'] as List), lines[0]],
    };
    expect(Cart.fromJson(mixed, catalog).lines.map((l) => l.lineId), ['a']);

    for (final bad in <Object?>[
      null,
      5,
      <String, dynamic>{'lines': 3, 'order': 3},
      {
        'order': {'id': 1, 'name': 2},
        'lines': [
          {'lineId': 1, 'frozen': 2},
        ],
      },
    ]) {
      expect(
        () => Cart.fromJson(
          bad is Map<String, dynamic> ? bad : <String, dynamic>{'order': bad},
          catalog,
        ),
        returnsNormally,
      );
    }
  });

  test('CartLine.snapshot trägt Gruppennamen, eigenen Satz und Pfand der '
      'Optionen', () {
    const withOwn = ModifierOption(
      id: 'own',
      name: 'Mit Pfand',
      surchargeCents: 30,
      taxRate: TaxRate.reduced2,
      depositCents: 20,
    );
    final line = const Cart.empty()
        .add(huhnBowl, options: [...bowlOptions, withOwn])
        .lines
        .single;
    final names = {
      for (final g in bowlTemplate.groups)
        for (final o in g.options) o.id: g.name,
      'own': 'Extras',
    };
    final snap = line.snapshot(names);
    expect(snap.itemId, 'huhn-bowl');
    expect(snap.priceCents, huhnBowl.priceCents);
    expect(snap.taxRate, huhnBowl.taxRate);
    expect(snap.categoryId, huhnBowl.categoryId);
    expect(snap.options.map((o) => o.groupName), [
      for (final o in bowlOptions) names[o.id],
      'Extras',
    ]);
    final own = snap.options.last;
    expect(
      (own.surchargeCents, own.taxRate, own.depositCents),
      (30, TaxRate.reduced2, 20),
    );
    // Eine fehlende Gruppe ergibt einen leeren Namen, nie einen Fehler.
    expect(line.snapshot(const {}).options.first.groupName, '');
    // Aus dem Schnappschuss entstehen dieselben Zahlen.
    expect(snap.item.priceCents, line.item.priceCents);
    final frozen = Cart.forOrder(_ref, [
      (line: _orderLine('ol', snap), quantity: 1),
    ]).lines.single;
    expect(
      (frozen.unitPriceCents, frozen.unitDepositCents),
      (line.unitPriceCents, line.unitDepositCents),
    );
  });
}
