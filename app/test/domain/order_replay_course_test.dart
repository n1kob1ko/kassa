import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/station.dart';

int _seq = 0;

OrderEvent _ev(OrderEventKind kind, Map<String, dynamic> details) => OrderEvent(
  orderId: 'o1',
  seq: ++_seq,
  at: DateTime.utc(2026, 11, 29, 12),
  businessDayId: 'd1',
  staffId: 's1',
  staffName: 'Anna',
  kind: kind,
  details: details,
);

Map<String, dynamic> _line(String id, int q, {bool forKitchen = true}) => {
  'lineId': id,
  'itemId': id,
  'name': id,
  'quantity': q,
  'forKitchen': forKitchen,
};

OrderEvent _opened() => _ev(OrderEventKind.opened, {
  'kind': 'table',
  'number': 5,
  'name': 'Tisch 5',
});

void main() {
  setUp(() => _seq = 0);

  test('round mit station/course je Zeile und courseCalled, dann '
      'course_called {course: 2}: Stand wie in der Datenbank', () {
    List<OrderEvent> events() {
      _seq = 0;
      return [
        _opened(),
        _ev(OrderEventKind.round, {
          'round': 1,
          'roundId': 'r1',
          'courseCalled': 1,
          'lines': [
            {..._line('a', 1), 'station': 'bar'},
            {..._line('b', 2), 'course': 2},
            {..._line('c', 1), 'course': 3, 'station': 'grill'},
          ],
        }),
      ];
    }

    var r = replayOrder(events());
    expect(r.lines.map((l) => (l.lineId, l.station, l.course)), [
      ('a', 'bar', 1),
      ('b', kitchenStation, 2),
      ('c', 'grill', 3),
    ]);
    expect(r.courseCalled, 1);
    expect(r.hasWaiting, isTrue);
    r = replayOrder([
      ...events(),
      _ev(OrderEventKind.courseCalled, {
        'course': 2,
        'lines': [
          {'lineId': 'b', 'quantity': 2},
        ],
      }),
    ]);
    expect(r.courseCalled, 2);
    expect(r.hasWaiting, isTrue);
    r = replayOrder([
      ...events(),
      _ev(OrderEventKind.courseCalled, {'course': 2}),
      _ev(OrderEventKind.courseCalled, {'course': 3}),
    ]);
    expect(r.courseCalled, 3);
    expect(r.hasWaiting, isFalse);
  });

  test('ganz stornierte Zeile wartet nicht', () {
    final r = replayOrder([
      _opened(),
      _ev(OrderEventKind.round, {
        'round': 1,
        'roundId': 'r1',
        'lines': [
          {..._line('a', 1), 'course': 2},
        ],
      }),
      _ev(OrderEventKind.lineCancelled, {'lineId': 'a', 'quantity': 1}),
    ]);
    expect(r.hasWaiting, isFalse);
  });

  test('Einträge aus 1.13.0 (ohne die neuen Angaben): Station aus '
      'forKitchen, Gang 1, abgerufen 1', () {
    final r = replayOrder([
      _opened(),
      _ev(OrderEventKind.round, {
        'round': 1,
        'roundId': 'r1',
        'lines': [_line('a', 1), _line('b', 1, forKitchen: false)],
      }),
    ]);
    expect(r.lines.map((l) => (l.lineId, l.station, l.course)), [
      ('a', kitchenStation, 1),
      ('b', '', 1),
    ]);
    expect(r.courseCalled, 1);
    expect(r.hasWaiting, isFalse);
  });

  test('course_called senkt den abgerufenen Gang nie (2 nach 3 bleibt 3)', () {
    final r = replayOrder([
      _opened(),
      _ev(OrderEventKind.courseCalled, {'course': 3}),
      _ev(OrderEventKind.courseCalled, {'course': 2}),
    ]);
    expect(r.courseCalled, 3);
  });

  test('ein unlesbarer Gang wirft FormatException', () {
    expect(
      () => replayOrder([
        _opened(),
        _ev(OrderEventKind.courseCalled, {'course': 'x'}),
      ]),
      throwsFormatException,
    );
    expect(
      () => replayOrder([
        _opened(),
        _ev(OrderEventKind.round, {
          'round': 1,
          'roundId': 'r1',
          'lines': [
            {..._line('a', 1), 'course': 10},
          ],
        }),
      ]),
      throwsFormatException,
    );
  });
}
