import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/print_document.dart';
import 'package:kassa/domain/shopping_list_layout.dart';
import 'package:kassa/domain/stock.dart';

StockLevel _l(
  String name,
  int milli,
  StockUnit unit, {
  int? min,
  int? target,
  int? pack,
}) => StockLevel(
  item: StockItem(
    id: name,
    name: name,
    unit: unit,
    minMilli: min,
    targetMilli: target,
    packMilli: pack,
    position: 0,
  ),
  milli: milli,
);

List<String> _lines(List<PrintOp> ops) => [
  for (final o in ops)
    if (o is PrintText) o.text,
];

String _row(String left, String right) =>
    left + ' ' * (32 - left.length - right.length) + right;

void main() {
  test('Kopf, nur Waren auf der Liste, Gebinde und Bestand, Schnitt', () {
    final ops = layoutShoppingList(
      [
        _l(
          'Cola 0,5',
          5000,
          StockUnit.piece,
          min: 24000,
          target: 48000,
          pack: 24000,
        ),
        _l('Fleisch', 800, StockUnit.kg, min: 2000, target: 5000),
        _l('Salat', 3000, StockUnit.kg, min: 1000),
        _l('Brot', 0, StockUnit.piece),
      ],
      businessName: 'Kebap Eck',
      printedAt: DateTime(2027, 1, 1, 18),
      columns: 32,
    );
    final lines = _lines(ops);
    expect(lines.sublist(0, 3), [
      'Kebap Eck',
      'Einkaufsliste',
      'Stand: 01.01.2027',
    ]);
    expect(lines, contains(_row('Cola 0,5', '2 x 24 Stk.')));
    expect(lines, contains('    Bestand: 5 Stk.'));
    expect(lines, contains(_row('Fleisch', '4,2 kg')));
    expect(lines, contains('    Bestand: 800 g'));
    expect(lines, contains(_row('Brot', '?')));
    expect(lines.where((l) => l.startsWith('Salat')), isEmpty);
    expect(ops.last, isA<PrintCut>());
    for (final l in lines) {
      expect(l.length, lessThanOrEqualTo(32), reason: l);
    }
  });

  test('ohne Ware auf der Liste: "Alles da."', () {
    final lines = _lines(
      layoutShoppingList(
        [_l('Salat', 3000, StockUnit.kg, min: 1000)],
        businessName: '',
        printedAt: DateTime(2027, 1, 1),
        columns: 48,
      ),
    );
    expect(lines.first, 'Einkaufsliste');
    expect(lines, contains('Alles da.'));
  });
}
