import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/room.dart';

import '../support/rooms.dart';

void main() {
  const plain = TableLayout(tableCount: 12);
  final withRooms = TableLayout(tableCount: 12, rooms: beispielRooms());

  test('ohne Räume: tables ist 1..12; shownWithoutRooms mit besetztem '
      'Tisch 15 ist 1..15', () {
    expect(plain.hasRooms, isFalse);
    expect(plain.tables, [for (var n = 1; n <= 12; n++) n]);
    expect(plain.shownWithoutRooms(const {}), plain.tables);
    expect(plain.shownWithoutRooms(const {15}), [
      for (var n = 1; n <= 15; n++) n,
    ]);
    expect(plain.roomOf(3), isNull);
  });

  test('mit Lokal 1..12 und Gastgarten 20..27: tables hat 20 Einträge, '
      'roomOf(21) ist gastgarten, roomOf(15) ist null', () {
    expect(withRooms.hasRooms, isTrue);
    expect(withRooms.tables, hasLength(20));
    expect(withRooms.tables.first, 1);
    expect(withRooms.tables.last, 27);
    expect(withRooms.roomOf(21)!.key, 'gastgarten');
    expect(withRooms.roomOf(15), isNull);
  });

  test('shownIn(lokal) mit besetztem Tisch 15 (kein Raum): 1..12, dann 15; '
      'shownIn(gastgarten): 20..27', () {
    expect(withRooms.shownIn('lokal', const {15}), [
      for (var n = 1; n <= 12; n++) n,
      15,
    ]);
    expect(withRooms.shownIn('gastgarten', const {15}), [
      for (var n = 20; n <= 27; n++) n,
    ]);
    expect(withRooms.shownIn('bar', const {15}), isEmpty);
  });

  test('freeByRoom: besetzt 3 und 21 → lokal ohne 3, gastgarten ohne 21; '
      'ohne Räume ein Eintrag mit key leer', () {
    final free = withRooms.freeByRoom(const {3, 21});
    expect([for (final e in free) e.key], ['lokal', 'gastgarten']);
    expect(free[0].tables, [
      for (var n = 1; n <= 12; n++)
        if (n != 3) n,
    ]);
    expect(free[1].tables, [
      for (var n = 20; n <= 27; n++)
        if (n != 21) n,
    ]);
    final none = plain.freeByRoom(const {3});
    expect(none, hasLength(1));
    expect(none.single.key, '');
    expect(none.single.tables, [
      for (var n = 1; n <= 12; n++)
        if (n != 3) n,
    ]);
  });
}
