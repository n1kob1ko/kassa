import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/station.dart';

import '../support/demo_fixtures.dart';
import 'order_test.dart' show snap;

OrderLine _line(
  String id, {
  int course = 1,
  int ordered = 1,
  int cancelled = 0,
  int paid = 0,
  bool forKitchen = true,
  String? station,
}) => OrderLine(
  id: id,
  orderId: 'o1',
  roundId: 'r1',
  round: 1,
  position: 0,
  snapshot: snap(id, id, 100),
  forKitchen: forKitchen,
  station: station,
  course: course,
  orderedQuantity: ordered,
  cancelledQuantity: cancelled,
  paidQuantity: paid,
  createdAt: DateTime.utc(2026, 11, 29, 12),
  staffId: 's1',
  staffName: 'Anna',
);

Order _order(
  List<OrderLine> lines, {
  int courseCalled = 1,
  Cart draft = const Cart.empty(),
}) => Order(
  id: 'o1',
  kind: OrderKind.table,
  number: 5,
  state: OrderState.open,
  openedAt: DateTime.utc(2026, 11, 29, 12),
  openedById: 's1',
  openedByName: 'Anna',
  lines: lines,
  courseCalled: courseCalled,
  draft: draft,
);

void main() {
  test('wartet: Gang 2 bei abgerufen 1 wartet; bei abgerufen 2 nicht; ganz '
      'storniert wartet nie; bezahlt wartet weiter', () {
    final dessert = _line('d', course: 2);
    expect(_order([dessert]).isWaiting(dessert), isTrue);
    expect(_order([dessert], courseCalled: 2).isWaiting(dessert), isFalse);
    final cancelled = _line('c', course: 2, ordered: 2, cancelled: 2);
    expect(cancelled.isFullyCancelled, isTrue);
    expect(_order([cancelled]).isWaiting(cancelled), isFalse);
    final partly = _line('p', course: 2, ordered: 2, cancelled: 1);
    expect(_order([partly]).isWaiting(partly), isTrue);
    final paid = _line('x', course: 2, paid: 1);
    expect(_order([paid]).isWaiting(paid), isTrue);
    final first = _line('f');
    expect(_order([first]).isWaiting(first), isFalse);
  });

  test('waitingCourses [2, 3], nextWaitingCourse 2; nach Abruf 2: [3]', () {
    final lines = [
      _line('a'),
      _line('b', course: 3),
      _line('c', course: 2),
      _line('d', course: 3),
    ];
    final o = _order(lines);
    expect(o.waitingCourses, [2, 3]);
    expect(o.nextWaitingCourse, 2);
    expect(o.hasWaiting, isTrue);
    final after = _order(lines, courseCalled: 2);
    expect(after.waitingCourses, [3]);
    expect(after.nextWaitingCourse, 3);
    final none = _order(lines, courseCalled: 3);
    expect(none.waitingCourses, isEmpty);
    expect(none.nextWaitingCourse, isNull);
    expect(none.hasWaiting, isFalse);
  });

  test('isDone: alles bezahlt, Gang 2 wartet → false; nach Abruf → true', () {
    final lines = [_line('a', paid: 1), _line('b', course: 2, paid: 1)];
    expect(_order(lines).isDone, isFalse);
    expect(_order(lines, courseCalled: 2).isDone, isTrue);
  });

  test('isDone wie _closeIfDone in 1.13.0: ohne Zeilen, mit Offenem oder mit '
      'Entwurf nicht', () {
    expect(_order([]).isDone, isFalse);
    expect(_order([_line('a')]).isDone, isFalse);
    final paid = [_line('a', paid: 1)];
    expect(_order(paid).isDone, isTrue);
    expect(_order(paid, draft: const Cart.empty().add(cola)).isDone, isFalse);
    expect(_order([_line('a', cancelled: 1)]).isDone, isTrue);
  });

  test('OrderLine ohne station: forKitchen true → kitchen, false → leer; '
      'course 1 (Konstruktor aus 1.13.0 geht weiter)', () {
    final kitchen = _line('a');
    expect((kitchen.station, kitchen.course), (kitchenStation, 1));
    final none = _line('b', forKitchen: false);
    expect((none.station, none.course), ('', 1));
    expect(_line('c', station: 'bar').station, 'bar');
    expect(_order([kitchen]).courseCalled, 1);
  });

  test('courseCalled ist die zehnte Art, im Protokoll course_called', () {
    expect(OrderEventKind.values.last, OrderEventKind.courseCalled);
    expect(OrderEventKind.values, hasLength(10));
    expect(
      OrderEventKind.fromWire('course_called'),
      OrderEventKind.courseCalled,
    );
    expect(maxCourse, 9);
  });
}
