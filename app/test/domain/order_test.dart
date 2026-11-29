import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_line_snapshot.dart';

OrderLineSnapshot snap(
  String id,
  String name,
  int price, {
  int deposit = 0,
  List<OrderOptionSnapshot> options = const [],
}) => OrderLineSnapshot(
  itemId: id,
  name: name,
  priceCents: price,
  taxRate: TaxRate.normal,
  depositCents: deposit,
  categoryId: 'c',
  options: options,
);

OrderLine line(
  String id,
  OrderLineSnapshot s, {
  int ordered = 1,
  int cancelled = 0,
  int paid = 0,
  int round = 1,
  int position = 0,
}) => OrderLine(
  id: id,
  orderId: 'o1',
  roundId: 'r$round',
  round: round,
  position: position,
  snapshot: s,
  forKitchen: true,
  orderedQuantity: ordered,
  cancelledQuantity: cancelled,
  paidQuantity: paid,
  createdAt: DateTime.utc(2026, 11, 29, 12, round),
  staffId: 's1',
  staffName: 'Anna',
);

Order order(List<OrderLine> lines) => Order(
  id: 'o1',
  kind: OrderKind.table,
  number: 5,
  state: OrderState.open,
  openedAt: DateTime.utc(2026, 11, 29, 12),
  openedById: 's1',
  openedByName: 'Anna',
  lines: lines,
);

void main() {
  test('orderNameDe', () {
    expect(orderNameDe(OrderKind.table, 5), 'Tisch 5');
    expect(orderNameDe(OrderKind.counter, 3), 'Theke 3');
  });

  test('Namen im Protokoll in beide Richtungen', () {
    for (final k in OrderEventKind.values) {
      expect(OrderEventKind.fromWire(k.wire), k);
    }
    expect(OrderEventKind.lineCancelled.wire, 'line_cancelled');
    expect(OrderEventKind.paymentVoided.wire, 'payment_voided');
    expect(OrderEventKind.interimPrinted.wire, 'interim_printed');
    for (final r in CancelReason.values) {
      expect(CancelReason.fromWire(r.wire), r);
    }
    expect(CancelReason.wrongEntry.wire, 'wrong_entry');
    expect(CancelReason.guestDeclined.wire, 'guest_declined');
    expect(CancelReason.soldOut.wire, 'sold_out');
    expect(CancelReason.notPaid.wire, 'not_paid');
    expect(OrderKind.fromWire('table'), OrderKind.table);
    expect(OrderKind.counter.wire, 'counter');
    expect(OrderState.fromWire('closed'), OrderState.closed);
    expect(OrderState.open.wire, 'open');
    expect(() => OrderEventKind.fromWire('x'), throwsFormatException);
    expect(() => CancelReason.fromWire('x'), throwsFormatException);
    expect(() => OrderKind.fromWire('x'), throwsFormatException);
    expect(() => OrderState.fromWire('x'), throwsFormatException);
  });

  test('tableCount Grenzen', () {
    expect(tableCountMin, 1);
    expect(tableCountMax, 99);
    expect(tableCountDefault, 12);
  });

  test('Preis und Pfand einer Zeile mit Optionen wie CartLine', () {
    final l = line(
      'a',
      snap(
        'cola',
        'Cola',
        290,
        deposit: 25,
        options: const [
          OrderOptionSnapshot(
            id: 'o',
            groupName: 'g',
            name: 'Zitrone',
            surchargeCents: 50,
            depositCents: 10,
          ),
        ],
      ),
    );
    expect(l.unitPriceCents, 340);
    expect(l.unitDepositCents, 35);
    expect(l.unitTotalCents, 375);
  });

  test('Tisch 5: offen 24,70; nach Storno 1 Cola 21,55; nach Zahlung der '
      'Bowl 9,65', () {
    final cola = snap('cola', 'Cola', 290, deposit: 25);
    final bowl = snap('bowl', 'Huhn Bowl', 1190);
    final teig = snap('teig', 'Teigtaschen', 650);
    List<OrderLine> lines({int cancelled = 0, int bowlPaid = 0}) => [
      line('a', cola, ordered: 2, cancelled: cancelled, position: 0),
      line('b', bowl, paid: bowlPaid, position: 1),
      line('c', teig, position: 2),
    ];
    expect(order(lines()).openCents, 2470);
    expect(order(lines()).nameDe, 'Tisch 5');
    final cancelled = order(lines(cancelled: 1));
    expect(cancelled.openCents, 2155);
    expect(cancelled.lines[0].cancelledCents, 315);
    expect(cancelled.lines[0].openQuantity, 1);
    expect(order(lines(cancelled: 1, bowlPaid: 1)).openCents, 965);
    expect(order(lines()).hasOpen, isTrue);
    expect(order(lines()).hasRounds, isTrue);
    expect(order([]).hasRounds, isFalse);
    expect(order([]).hasOpen, isFalse);
    expect(order([]).draft.isEmpty, isTrue);
    expect(order(lines()).isLocked, isFalse);
  });

  test('isLocked folgt lockedByPaymentId', () {
    final o = Order(
      id: 'o',
      kind: OrderKind.counter,
      number: 1,
      state: OrderState.open,
      openedAt: DateTime.utc(2026),
      openedById: 's',
      openedByName: 'A',
      lines: const [],
      lockedByPaymentId: 'p1',
    );
    expect(o.isLocked, isTrue);
    expect(o.interimCurrent, isFalse);
  });

  test('rounds: nach Runde und Stelle geordnet; openLines ohne Zeilen mit '
      'offen 0', () {
    final s = snap('x', 'X', 100);
    final o = order([
      line('r2b', s, round: 2, position: 1),
      line('r1b', s, round: 1, position: 1),
      line('r2a', s, round: 2, position: 0),
      line('r1a', s, round: 1, position: 0, paid: 1),
      line('r1c', s, round: 1, position: 2),
    ]);
    final rounds = o.rounds;
    expect(rounds.map((r) => r.number), [1, 2]);
    expect(rounds[0].lines.map((l) => l.id), ['r1a', 'r1b', 'r1c']);
    expect(rounds[1].lines.map((l) => l.id), ['r2a', 'r2b']);
    expect(rounds[1].staffName, 'Anna');
    expect(rounds[1].at, DateTime.utc(2026, 11, 29, 12, 2));
    expect(o.openLines.map((l) => l.id), ['r1b', 'r1c', 'r2a', 'r2b']);
  });
}
