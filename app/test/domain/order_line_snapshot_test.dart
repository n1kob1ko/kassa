import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order_line_snapshot.dart';

OrderLineSnapshot _snapshot() => const OrderLineSnapshot(
  itemId: 'cola',
  name: 'Cola',
  info: '0,33 l',
  priceCents: 290,
  taxRate: TaxRate.normal,
  depositCents: 25,
  categoryId: 'drinks',
  options: [
    OrderOptionSnapshot(
      id: 'o1',
      groupName: 'Eis',
      name: 'Mit Eis',
      surchargeCents: 0,
    ),
    OrderOptionSnapshot(
      id: 'o2',
      groupName: 'Extra',
      name: 'Zitrone',
      surchargeCents: 50,
      taxRate: TaxRate.reduced1,
      depositCents: 10,
    ),
  ],
);

void main() {
  test('toJson und fromJson geben denselben Schnappschuss, mit Optionen, '
      'eigenem Satz und Pfand einer Option', () {
    final json = _snapshot().toJson();
    final back = OrderLineSnapshot.fromJson(json)!;
    expect(back.toJson(), json);
    expect(back.itemId, 'cola');
    expect(back.info, '0,33 l');
    expect(back.options, hasLength(2));
    expect(back.options[0].taxRate, isNull);
    expect(back.options[0].depositCents, isNull);
    expect(back.options[1].taxRate, TaxRate.reduced1);
    expect(back.options[1].depositCents, 10);
    expect(back.options[1].groupName, 'Extra');
  });

  test('fromJson: fehlendes Feld, falscher Typ, unbekannter Satz → null, '
      'wirft nie', () {
    Map<String, dynamic> base() => _snapshot().toJson();
    expect(OrderLineSnapshot.fromJson(null), isNull);
    expect(OrderLineSnapshot.fromJson('x'), isNull);
    expect(OrderLineSnapshot.fromJson(<String, dynamic>{}), isNull);
    for (final key in [
      'itemId',
      'name',
      'priceCents',
      'taxPercent',
      'depositCents',
      'categoryId',
      'options',
    ]) {
      expect(
        OrderLineSnapshot.fromJson(base()..remove(key)),
        isNull,
        reason: 'fehlt $key',
      );
    }
    expect(OrderLineSnapshot.fromJson(base()..['priceCents'] = '290'), isNull);
    expect(OrderLineSnapshot.fromJson(base()..['name'] = 5), isNull);
    expect(OrderLineSnapshot.fromJson(base()..['info'] = 5), isNull);
    expect(OrderLineSnapshot.fromJson(base()..['taxPercent'] = 7), isNull);
    expect(OrderLineSnapshot.fromJson(base()..['options'] = 'x'), isNull);
    expect(OrderLineSnapshot.fromJson(base()..['options'] = [5]), isNull);
    final badOption = base()
      ..['options'] = [
        {
          'id': 'o',
          'groupName': 'g',
          'name': 'n',
          'surchargeCents': 0,
          'taxPercent': 7,
        },
      ];
    expect(OrderLineSnapshot.fromJson(badOption), isNull);
    final missing = base()
      ..['options'] = [
        {'id': 'o', 'groupName': 'g', 'name': 'n'},
      ];
    expect(OrderLineSnapshot.fromJson(missing), isNull);
  });

  test('item und modifierOptions tragen Preis, Satz, Pfand und Kategorie '
      'des Schnappschusses', () {
    final s = _snapshot();
    final item = s.item;
    expect(item.id, 'cola');
    expect(item.name, 'Cola');
    expect(item.info, '0,33 l');
    expect(item.priceCents, 290);
    expect(item.taxRate, TaxRate.normal);
    expect(item.depositCents, 25);
    expect(item.categoryId, 'drinks');
    expect(item.position, 0);
    expect(item.templateId, isNull);
    final options = s.modifierOptions;
    expect(options.map((o) => o.id), ['o1', 'o2']);
    expect(options[1].surchargeCents, 50);
    expect(options[1].taxRate, TaxRate.reduced1);
    expect(options[1].depositCents, 10);
    expect(s.groupNames, {'o1': 'Eis', 'o2': 'Extra'});
  });
}
