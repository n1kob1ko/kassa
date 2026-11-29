import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/order.dart';

import 'order_test.dart' show line, snap;

List<OrderLine> _lines() => [
  line('cola', snap('cola', 'Cola', 290, deposit: 25), ordered: 2),
  line('bowl', snap('bowl', 'Huhn Bowl', 1190), position: 1),
  line('teig', snap('teig', 'Teigtaschen', 650), position: 2),
];

void main() {
  test('take legt ein Stück nach rechts, bis am Tisch 0 ist; giveBack legt '
      'zurück, nie unter 0', () {
    var s = OrderSplit(_lines());
    expect(s.tableQuantity('cola'), 2);
    expect(s.billQuantity('cola'), 0);
    s = s.take('cola');
    expect((s.tableQuantity('cola'), s.billQuantity('cola')), (1, 1));
    s = s.take('cola');
    expect((s.tableQuantity('cola'), s.billQuantity('cola')), (0, 2));
    final same = s.take('cola');
    expect(same.billQuantity('cola'), 2);
    expect(same.tableQuantity('cola'), 0);
    s = s.giveBack('cola');
    expect((s.tableQuantity('cola'), s.billQuantity('cola')), (1, 1));
    s = s.giveBack('cola').giveBack('cola');
    expect((s.tableQuantity('cola'), s.billQuantity('cola')), (2, 0));
    expect(s.take('unbekannt').units, isEmpty);
    expect(s.giveBack('unbekannt').units, isEmpty);
  });

  test('unveränderlich: take ändert das alte Objekt nicht', () {
    final a = OrderSplit(_lines());
    a.take('bowl');
    expect(a.billQuantity('bowl'), 0);
  });

  test('Beträge folgen den Stück', () {
    final s = OrderSplit(_lines()).take('cola').take('bowl');
    expect(s.billCents, 315 + 1190);
    expect(s.tableCents, 315 + 650);
    expect(s.isEmpty, isFalse);
    expect(OrderSplit(_lines()).isEmpty, isTrue);
  });

  test('takeAll: alles rechts, tableCents 0, billCents 24,70', () {
    final s = OrderSplit(_lines()).takeAll();
    expect(s.tableCents, 0);
    expect(s.billCents, 2470);
    expect(s.tableQuantity('cola'), 0);
    expect(s.billQuantity('cola'), 2);
  });

  test('3 Bier auf drei Rechnungen: jede Rechnung 1 Stück', () {
    final bier = line('bier', snap('bier', 'Bier', 420), ordered: 3);
    var table = OrderSplit([bier]);
    final bills = <int>[];
    for (var i = 0; i < 3; i++) {
      final bill = table.take('bier');
      bills.add(bill.billQuantity('bier'));
      expect(bill.billCents, 420);
      // Nach dem Zahlen: neuer Stand mit dem, was am Tisch bleibt.
      final rest = line(
        'bier',
        snap('bier', 'Bier', 420),
        ordered: 3,
        paid: i + 1,
      );
      table = OrderSplit([rest]);
    }
    expect(bills, [1, 1, 1]);
    expect(table.tableQuantity('bier'), 0);
  });

  test('units enthält nur Zeilen mit Stück über 0', () {
    var s = OrderSplit(_lines());
    expect(s.units, isEmpty);
    s = s.take('cola').take('cola').take('teig');
    expect(s.units, {'cola': 2, 'teig': 1});
    s = s.giveBack('teig');
    expect(s.units, {'cola': 2});
  });

  test('Zeilen mit offen 0 zählen nicht', () {
    final s = OrderSplit([line('x', snap('x', 'X', 100), paid: 1)]);
    expect(s.take('x').units, isEmpty);
    expect(s.tableCents, 0);
  });
}
