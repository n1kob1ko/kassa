import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';

int _seq = 0;

OrderEvent ev(OrderEventKind kind, Map<String, dynamic> details, {int? seq}) =>
    OrderEvent(
      orderId: 'o1',
      seq: seq ?? ++_seq,
      at: DateTime.utc(2026, 11, 29, 12),
      businessDayId: 'd1',
      staffId: 's1',
      staffName: 'Anna',
      kind: kind,
      details: details,
    );

Map<String, dynamic> roundLine(String id, int q) => {
  'lineId': id,
  'itemId': id,
  'name': id,
  'quantity': q,
  'unitPriceCents': 100,
  'unitDepositCents': 0,
  'taxPercent': 20,
  'options': <String>[],
  'forKitchen': true,
};

OrderEvent opened() => ev(OrderEventKind.opened, {
  'kind': 'table',
  'number': 5,
  'name': 'Tisch 5',
});

ReplayedLine find(ReplayedOrder r, String id) =>
    r.lines.firstWhere((l) => l.lineId == id);

void main() {
  setUp(() => _seq = 0);

  test('Runde, Storno, Zahlung, Storno des Bons, zweite Zahlung, Ende: der '
      'Stand stimmt Zeile für Zeile', () {
    final r = replayOrder([
      opened(),
      ev(OrderEventKind.round, {
        'round': 1,
        'roundId': 'r1',
        'lines': [roundLine('a', 3), roundLine('b', 1)],
      }),
      ev(OrderEventKind.interimPrinted, {'totalCents': 400}),
      ev(OrderEventKind.lineCancelled, {
        'lineId': 'a',
        'name': 'a',
        'quantity': 1,
        'reason': 'wrong_entry',
        'cents': 100,
      }),
      ev(OrderEventKind.paid, {
        'receiptId': 'x1',
        'receiptNumber': 1,
        'totalCents': 300,
        'units': [
          {'lineId': 'a', 'quantity': 2},
          {'lineId': 'b', 'quantity': 1},
        ],
      }),
      ev(OrderEventKind.paymentVoided, {
        'receiptId': 'x1',
        'voidReceiptId': 'x2',
        'units': [
          {'lineId': 'a', 'quantity': 2},
        ],
      }),
      ev(OrderEventKind.paid, {
        'receiptId': 'x3',
        'receiptNumber': 3,
        'totalCents': 200,
        'units': [
          {'lineId': 'a', 'quantity': 2},
        ],
      }),
      ev(OrderEventKind.closed, {}),
    ]);
    expect(r.kind, OrderKind.table);
    expect(r.number, 5);
    expect(r.state, OrderState.closed);
    expect(r.interimCount, 1);
    expect(r.lines.map((l) => l.lineId), ['a', 'b']);
    final a = find(r, 'a');
    expect((a.ordered, a.cancelled, a.paid), (3, 1, 2));
    final b = find(r, 'b');
    expect((b.ordered, b.cancelled, b.paid), (1, 0, 1));
  });

  test('Tischwechsel und Wieder-Öffnen ändern Art und Nummer', () {
    final r = replayOrder([
      opened(),
      ev(OrderEventKind.moved, {
        'fromKind': 'table',
        'fromNumber': 5,
        'toKind': 'table',
        'toNumber': 7,
        'fromName': 'Tisch 5',
        'toName': 'Tisch 7',
      }),
    ]);
    expect((r.kind, r.number, r.state), (OrderKind.table, 7, OrderState.open));
    final again = replayOrder([
      opened(),
      ev(OrderEventKind.closed, {}),
      ev(OrderEventKind.reopened, {
        'kind': 'counter',
        'number': 3,
        'name': 'Theke 3',
      }),
    ]);
    expect(again.kind, OrderKind.counter);
    expect(again.number, 3);
    expect(again.state, OrderState.open);
  });

  test('Lücke in seq oder Storno einer unbekannten Zeile wirft '
      'FormatException', () {
    expect(
      () => replayOrder([opened(), ev(OrderEventKind.closed, {}, seq: 3)]),
      throwsFormatException,
    );
    expect(
      () => replayOrder([
        opened(),
        ev(OrderEventKind.lineCancelled, {
          'lineId': 'nix',
          'name': 'n',
          'quantity': 1,
          'reason': 'sold_out',
          'cents': 1,
        }),
      ]),
      throwsFormatException,
    );
    expect(
      () => replayOrder([
        opened(),
        ev(OrderEventKind.paid, {
          'receiptId': 'x',
          'receiptNumber': 1,
          'totalCents': 1,
          'units': [
            {'lineId': 'nix', 'quantity': 1},
          ],
        }),
      ]),
      throwsFormatException,
    );
  });

  test('mehr storniert oder bezahlt als bestellt wirft; ohne opened wirft', () {
    expect(
      () => replayOrder([
        opened(),
        ev(OrderEventKind.round, {
          'round': 1,
          'roundId': 'r',
          'lines': [roundLine('a', 1)],
        }),
        ev(OrderEventKind.lineCancelled, {
          'lineId': 'a',
          'name': 'a',
          'quantity': 2,
          'reason': 'sold_out',
          'cents': 1,
        }),
      ]),
      throwsFormatException,
    );
    expect(() => replayOrder([]), throwsFormatException);
    expect(
      () => replayOrder([ev(OrderEventKind.closed, {})]),
      throwsFormatException,
    );
  });
}
