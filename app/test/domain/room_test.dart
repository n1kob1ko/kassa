import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/room.dart';

/// Das Beispiel aus dem Plan: Lokal (Tisch 1 bis 12) mit Tisch 1 Quadrat auf
/// (0,0), Tisch 2 rund auf (2,0), Tisch 3 quer auf (4,0), Tisch 4 hoch auf
/// (0,2); Gastgarten (Tisch 20 bis 27) ohne Plan.
const _lokal = Room(
  key: 'lokal',
  first: 1,
  count: 12,
  plan: {
    1: TablePlace(x: 0, y: 0),
    2: TablePlace(x: 2, y: 0, shape: TableShape.round),
    3: TablePlace(x: 4, y: 0, shape: TableShape.wide),
    4: TablePlace(x: 0, y: 2, shape: TableShape.tall),
  },
);
const _gastgarten = Room(key: 'gastgarten', first: 20, count: 8);

List<String> _keys(List<Room> rooms) => [for (final r in rooms) r.key];

void main() {
  test('Konstanten', () {
    expect(maxRooms, 6);
    expect(roomKeys, hasLength(10));
    expect((planColumns, planRows), (12, 6));
    expect(newRoomTables, 8);
  });

  test('Formen: Felder je Form', () {
    expect(
      [for (final s in TableShape.values) (s.width, s.height)],
      [(1, 1), (1, 1), (2, 1), (1, 2)],
    );
    expect(const TablePlace(x: 4, y: 0, shape: TableShape.wide).cells, [
      (4, 0),
      (5, 0),
    ]);
    expect(const TablePlace(x: 0, y: 2, shape: TableShape.tall).cells, [
      (0, 2),
      (0, 3),
    ]);
    expect(const TablePlace(x: 3, y: 1).cells, [(3, 1)]);
  });

  test('Raum: last, contains, tables, hasPlan', () {
    expect(_gastgarten.last, 27);
    expect(_gastgarten.tables, [20, 21, 22, 23, 24, 25, 26, 27]);
    expect(_gastgarten.contains(19), isFalse);
    expect(_gastgarten.contains(20), isTrue);
    expect(_gastgarten.contains(27), isTrue);
    expect(_gastgarten.contains(28), isFalse);
    expect(_gastgarten.hasPlan, isFalse);
    expect(_lokal.hasPlan, isTrue);
    expect(_lokal.copyWith(count: 4).last, 4);
    expect(_lokal.copyWith(first: 30).plan, _lokal.plan);
  });

  test('cleanRooms: unbekannter und doppelter Name fallen weg, der erste '
      'bleibt', () {
    final clean = cleanRooms(const [
      Room(key: 'lokal', first: 1, count: 4),
      Room(key: 'Lokal', first: 10, count: 2),
      Room(key: 'dachboden', first: 20, count: 2),
      Room(key: 'lokal', first: 30, count: 2),
      Room(key: 'bar', first: 40, count: 2),
    ]);
    expect(_keys(clean), ['lokal', 'bar']);
    expect(clean.first.first, 1);
  });

  test('cleanRooms: Bereich 0..5, 95..104 und count 0 fallen weg', () {
    final clean = cleanRooms(const [
      Room(key: 'lokal', first: 0, count: 6),
      Room(key: 'gastgarten', first: 95, count: 10),
      Room(key: 'terrasse', first: 10, count: 0),
      Room(key: 'bar', first: 10, count: -1),
      Room(key: 'saal', first: 1, count: 1),
      Room(key: 'oben', first: 99, count: 1),
    ]);
    expect(_keys(clean), ['saal', 'oben']);
  });

  test('cleanRooms: Gastgarten 10..17 überschneidet Lokal 1..12 und fällt '
      'weg; 13..20 bleibt', () {
    expect(
      _keys(
        cleanRooms(const [
          Room(key: 'lokal', first: 1, count: 12),
          Room(key: 'gastgarten', first: 10, count: 8),
        ]),
      ),
      ['lokal'],
    );
    expect(
      _keys(
        cleanRooms(const [
          Room(key: 'lokal', first: 1, count: 12),
          Room(key: 'gastgarten', first: 13, count: 8),
        ]),
      ),
      ['lokal', 'gastgarten'],
    );
    // Auch ein Raum, der einen früheren ganz einschließt, fällt weg.
    expect(
      _keys(
        cleanRooms(const [
          Room(key: 'bar', first: 30, count: 2),
          Room(key: 'saal', first: 20, count: 20),
        ]),
      ),
      ['bar'],
    );
  });

  test('cleanRooms: der siebte Raum fällt weg', () {
    final rooms = [
      for (var i = 0; i < 7; i++)
        Room(key: roomKeys[i], first: 1 + 10 * i, count: 5),
    ];
    expect(_keys(cleanRooms(rooms)), roomKeys.take(6).toList());
  });

  test('cleanRooms: Platz für Tisch 30 im Lokal 1..12 fällt weg', () {
    final clean = cleanRooms([
      _lokal.copyWith(plan: {..._lokal.plan, 30: const TablePlace(x: 8, y: 4)}),
    ]);
    expect(clean.single.plan, _lokal.plan);
  });

  test('cleanRooms: Platz auf (12,0), (0,6), quer auf (11,0) und hoch auf '
      '(0,5) fallen weg', () {
    const room = Room(
      key: 'lokal',
      first: 1,
      count: 12,
      plan: {
        1: TablePlace(x: 12, y: 0),
        2: TablePlace(x: 0, y: 6),
        3: TablePlace(x: 11, y: 0, shape: TableShape.wide),
        4: TablePlace(x: 0, y: 5, shape: TableShape.tall),
        5: TablePlace(x: -1, y: 0),
        6: TablePlace(x: 11, y: 5),
        7: TablePlace(x: 10, y: 0, shape: TableShape.wide),
        8: TablePlace(x: 0, y: 4, shape: TableShape.tall),
      },
    );
    expect(cleanRooms(const [room]).single.plan, const {
      6: TablePlace(x: 11, y: 5),
      7: TablePlace(x: 10, y: 0, shape: TableShape.wide),
      8: TablePlace(x: 0, y: 4, shape: TableShape.tall),
    });
  });

  test('cleanRooms: Tisch 2 auf dem zweiten Feld des queren Tisch 1 fällt '
      'weg, Tisch 1 bleibt', () {
    const room = Room(
      key: 'lokal',
      first: 1,
      count: 12,
      plan: {
        2: TablePlace(x: 1, y: 0),
        1: TablePlace(x: 0, y: 0, shape: TableShape.wide),
      },
    );
    expect(cleanRooms(const [room]).single.plan, const {
      1: TablePlace(x: 0, y: 0, shape: TableShape.wide),
    });
  });

  test('decodeRooms: kein Wert, "", "{", "[1,2]", Liste mit einem Text '
      'ergeben [] und werfen nicht', () {
    for (final bad in const [
      null,
      '',
      '{',
      '[1,2]',
      '["lokal"]',
      'null',
      '{"key":"lokal","first":1,"count":4}',
      '[{"key":"lokal","first":"1","count":4}]',
    ]) {
      expect(decodeRooms(bad), isEmpty, reason: '$bad');
    }
    // Ein unlesbarer Platz fällt weg, der Raum bleibt.
    expect(
      decodeRooms(
        '[{"key":"lokal","first":1,"count":4,"plan":{"x":{"x":0,"y":0},'
        '"2":{"x":1},"3":{"x":2,"y":0,"shape":"oval"},"4":7}}]',
      ),
      const [
        Room(
          key: 'lokal',
          first: 1,
          count: 4,
          plan: {3: TablePlace(x: 2, y: 0)},
        ),
      ],
    );
  });

  test('encode und decode: Lokal mit dem Plan aus dem Beispiel und '
      'Gastgarten kommen gleich zurück, Reihenfolge bleibt', () {
    final text = encodeRooms(const [_lokal, _gastgarten]);
    expect(decodeRooms(text), const [_lokal, _gastgarten]);
    expect(
      decodeRooms(encodeRooms(const [_gastgarten, _lokal])),
      const [_gastgarten, _lokal],
    );
    expect(
      text,
      '[{"key":"lokal","first":1,"count":12,"plan":{'
      '"1":{"x":0,"y":0,"shape":"square"},'
      '"2":{"x":2,"y":0,"shape":"round"},'
      '"3":{"x":4,"y":0,"shape":"wide"},'
      '"4":{"x":0,"y":2,"shape":"tall"}}},'
      '{"key":"gastgarten","first":20,"count":8,"plan":{}}]',
    );
    expect(encodeRooms(const []), '[]');
    // encode nimmt cleanRooms.
    expect(
      encodeRooms(const [_lokal, Room(key: 'keller', first: 5, count: 2)]),
      encodeRooms(const [_lokal]),
    );
  });

  test('unplaced: im Beispiel 5 bis 12', () {
    expect(_lokal.unplaced, [5, 6, 7, 8, 9, 10, 11, 12]);
    expect(_gastgarten.unplaced, _gastgarten.tables);
  });

  test('cleanRooms: erstes "lokal" mit schlechtem Bereich, dann gültiges '
      '"lokal": beide fallen weg', () {
    // Das folgt der Reihenfolge der Regeln: der Name ist schon vergeben,
    // wenn der Bereich geprüft wird.
    expect(
      cleanRooms(const [
        Room(key: 'lokal', first: 0, count: 5),
        Room(key: 'lokal', first: 1, count: 5),
      ]),
      isEmpty,
    );
  });

  test('proposeRoom: erster Raum übernimmt 1..tableCount', () {
    final r = proposeRoom(const [], 'lokal', tableCount: 12)!;
    expect((r.key, r.first, r.count), ('lokal', 1, 12));
    expect(proposeRoom(const [], 'dachboden', tableCount: 12), isNull);
  });

  test('proposeRoom: zweiter Raum nach Lokal 1..12 ist 13..20; nach '
      'Gastgarten 20..27 der dritte 28..35', () {
    final second = proposeRoom(
      const [Room(key: 'lokal', first: 1, count: 12)],
      'gastgarten',
      tableCount: 12,
    )!;
    expect((second.first, second.last), (13, 20));
    final third = proposeRoom([_lokal, _gastgarten], 'bar', tableCount: 12)!;
    expect((third.first, third.last), (28, 35));
  });

  test('proposeRoom: höchste Nummer 95 → count 4; höchste 99 → null; sechs '
      'Räume → null; Name vergeben → null', () {
    final at95 = proposeRoom(
      const [Room(key: 'lokal', first: 90, count: 6)],
      'bar',
      tableCount: 12,
    )!;
    expect((at95.first, at95.count), (96, 4));
    expect(
      proposeRoom(
        const [Room(key: 'lokal', first: 90, count: 10)],
        'bar',
        tableCount: 12,
      ),
      isNull,
    );
    final six = [
      for (var i = 0; i < 6; i++) Room(key: roomKeys[i], first: 1 + i * 2, count: 2),
    ];
    expect(proposeRoom(six, 'keller', tableCount: 12), isNull);
    expect(proposeRoom([_lokal], 'lokal', tableCount: 12), isNull);
  });

  test('canSetRoomRange: Lokal auf count 20 überschneidet Gastgarten ab 20 '
      '→ false; count 19 → true', () {
    final rooms = [_lokal, _gastgarten];
    bool ok(int count) => canSetRoomRange(
      rooms,
      'lokal',
      first: 1,
      count: count,
      occupied: const {},
    );
    expect(ok(20), isFalse);
    expect(ok(19), isTrue);
    expect(
      canSetRoomRange(rooms, 'bar', first: 40, count: 2, occupied: const {}),
      isFalse,
    );
  });

  test('canSetRoomRange: Tisch 12 besetzt → Lokal count 11 false; first 2 '
      'mit count 11 true', () {
    final rooms = [_lokal, _gastgarten];
    expect(
      canSetRoomRange(
        rooms,
        'lokal',
        first: 1,
        count: 11,
        occupied: const {12},
      ),
      isFalse,
    );
    expect(
      canSetRoomRange(
        rooms,
        'lokal',
        first: 2,
        count: 11,
        occupied: const {12},
      ),
      isTrue,
    );
  });

  test('canSetRoomRange: first 0, last 100, count 0 → false', () {
    final rooms = [_lokal];
    bool ok(int first, int count) => canSetRoomRange(
      rooms,
      'lokal',
      first: first,
      count: count,
      occupied: const {},
    );
    expect(ok(0, 5), isFalse);
    expect(ok(95, 6), isFalse);
    expect(ok(1, 0), isFalse);
    expect(ok(95, 5), isTrue);
  });

  test('withRange: Lokal auf count 3 verliert den Platz von Tisch 4; Tisch '
      '1 bis 3 behalten ihn', () {
    final r = withRange(_lokal, first: 1, count: 3);
    expect(r.plan.keys.toList()..sort(), [1, 2, 3]);
    expect(r.plan[3], _lokal.plan[3]);
    expect((r.first, r.count), (1, 3));
  });

  test('canPlace: quer auf (11,0) nein; auf das Feld von Tisch 3 nein; '
      'Tisch 3 selbst von (4,0) auf (5,0) ja', () {
    expect(
      canPlace(_lokal, 5, const TablePlace(x: 11, y: 0, shape: TableShape.wide)),
      isFalse,
    );
    expect(canPlace(_lokal, 5, const TablePlace(x: 5, y: 0)), isFalse);
    expect(
      canPlace(_lokal, 3, const TablePlace(x: 5, y: 0, shape: TableShape.wide)),
      isTrue,
    );
    expect(canPlace(_lokal, 30, const TablePlace(x: 8, y: 4)), isFalse);
    expect(canPlace(_lokal, 5, const TablePlace(x: 8, y: 4)), isTrue);
  });
}
