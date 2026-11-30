// Räume und Tischplan (Stufe 3b, Spec 5.1, 5.2, 5.5): welche Tische zu
// welchem Raum gehören und wo sie im Raster stehen. Reine Regeln ohne
// Datenbank; gespeichert wird die Liste als JSON in den Einstellungen.

import 'dart:convert';

/// Höchstens so viele Räume.
const maxRooms = 6;

/// Die Namen der Räume, die man anlegen kann; der Name ist die Kennung.
const roomKeys = [
  'lokal',
  'gastgarten',
  'terrasse',
  'bar',
  'saal',
  'stueberl',
  'wintergarten',
  'oben',
  'keller',
  'nebenraum',
];

/// Das Raster des Plans: Spalten und Reihen.
const planColumns = 12;
const planRows = 6;

/// So viele Tische bekommt jeder weitere Raum als Vorgabe.
const newRoomTables = 8;

/// Die Form eines Tischs im Plan.
enum TableShape {
  square,
  round,

  /// 2 breit, 1 hoch.
  wide,

  /// 1 breit, 2 hoch.
  tall,
}

extension TableShapeSize on TableShape {
  int get width => this == TableShape.wide ? 2 : 1;
  int get height => this == TableShape.tall ? 2 : 1;
}

/// Der Platz eines Tischs im Plan.
class TablePlace {
  const TablePlace({
    required this.x,
    required this.y,
    this.shape = TableShape.square,
  });

  /// Die linke obere Ecke, 0-basiert.
  final int x, y;
  final TableShape shape;

  /// Alle Felder, die der Tisch belegt.
  Iterable<(int, int)> get cells sync* {
    for (var dy = 0; dy < shape.height; dy++) {
      for (var dx = 0; dx < shape.width; dx++) {
        yield (x + dx, y + dy);
      }
    }
  }

  /// Ob alle Felder im Raster liegen.
  bool get insideGrid => cells.every(
    (c) => c.$1 >= 0 && c.$1 < planColumns && c.$2 >= 0 && c.$2 < planRows,
  );

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'shape': shape.name};

  /// Liest einen Platz; `null` bei Unlesbarem. Wirft nie. Eine fehlende oder
  /// unbekannte Form ist das Quadrat.
  static TablePlace? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final x = raw['x'];
    final y = raw['y'];
    final shape = raw['shape'];
    if (x is! int || y is! int) return null;
    return TablePlace(
      x: x,
      y: y,
      shape: TableShape.values.firstWhere(
        (s) => s.name == shape,
        orElse: () => TableShape.square,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TablePlace &&
      other.x == x &&
      other.y == y &&
      other.shape == shape;

  @override
  int get hashCode => Object.hash(x, y, shape);

  @override
  String toString() => 'TablePlace($x, $y, ${shape.name})';
}

/// Ein Raum: ein Name aus [roomKeys], die Tische [first] bis [last] und ihr
/// Plan.
class Room {
  const Room({
    required this.key,
    required this.first,
    required this.count,
    this.plan = const {},
  });

  final String key;
  final int first, count;

  /// Tischnummer → Platz.
  final Map<int, TablePlace> plan;

  int get last => first + count - 1;

  bool contains(int table) => table >= first && table <= last;

  List<int> get tables => [for (var n = first; n <= last; n++) n];

  /// Ob mindestens ein Tisch einen Platz hat.
  bool get hasPlan => plan.isNotEmpty;

  /// Die Tische des Raums ohne Platz, aufsteigend.
  List<int> get unplaced => [
    for (final n in tables)
      if (!plan.containsKey(n)) n,
  ];

  Room copyWith({int? first, int? count, Map<int, TablePlace>? plan}) => Room(
    key: key,
    first: first ?? this.first,
    count: count ?? this.count,
    plan: plan ?? this.plan,
  );

  /// Der Plan mit aufsteigenden Tischnummern.
  Map<String, dynamic> toJson() => {
    'key': key,
    'first': first,
    'count': count,
    'plan': {
      for (final n in plan.keys.toList()..sort()) '$n': plan[n]!.toJson(),
    },
  };

  /// Liest einen Raum; `null` bei Unlesbarem. Wirft nie. Ein unlesbarer Platz
  /// fällt weg; ob Name, Bereich und Plätze gelten, prüft [cleanRooms].
  static Room? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['key'];
    final first = raw['first'];
    final count = raw['count'];
    if (key is! String || first is! int || count is! int) return null;
    final rawPlan = raw['plan'];
    final plan = <int, TablePlace>{};
    if (rawPlan is Map) {
      for (final e in rawPlan.entries) {
        final n = e.key is String ? int.tryParse(e.key as String) : null;
        final place = TablePlace.fromJson(e.value);
        if (n != null && place != null) plan[n] = place;
      }
    }
    return Room(key: key, first: first, count: count, plan: plan);
  }

  @override
  bool operator ==(Object other) {
    if (other is! Room ||
        other.key != key ||
        other.first != first ||
        other.count != count ||
        other.plan.length != plan.length) {
      return false;
    }
    for (final e in plan.entries) {
      if (other.plan[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    key,
    first,
    count,
    Object.hashAllUnordered([
      for (final e in plan.entries) Object.hash(e.key, e.value),
    ]),
  );

  @override
  String toString() => 'Room($key, $first..$last, $plan)';
}

/// Die Regeln aus Spec 5.5, in dieser Reihenfolge: unbekannter Name weg,
/// doppelter Name weg (der erste bleibt), Bereich außerhalb 1..99 oder
/// count < 1 weg, Bereich überschneidet einen früheren Raum weg, mehr als
/// sechs weg. Je Raum: Platz für eine Nummer außerhalb des Raums weg, Platz
/// außerhalb des Rasters weg, Platz auf einem Feld, das ein Tisch mit
/// kleinerer Nummer schon belegt, weg.
List<Room> cleanRooms(List<Room> rooms) {
  final seen = <String>{};
  final out = <Room>[];
  for (final r in rooms) {
    if (!roomKeys.contains(r.key) || !seen.add(r.key)) continue;
    if (r.count < 1 || r.first < 1 || r.last > 99) continue;
    if (out.any((o) => r.first <= o.last && o.first <= r.last)) continue;
    if (out.length == maxRooms) break;
    out.add(r.copyWith(plan: _cleanPlan(r)));
  }
  return out;
}

/// Die Plätze von [room], die gelten, nach Tischnummer geprüft.
Map<int, TablePlace> _cleanPlan(Room room) {
  final taken = <(int, int)>{};
  final plan = <int, TablePlace>{};
  for (final n in room.plan.keys.toList()..sort()) {
    final place = room.plan[n]!;
    if (!room.contains(n) || !place.insideGrid) continue;
    final cells = place.cells.toList();
    if (cells.any(taken.contains)) continue;
    taken.addAll(cells);
    plan[n] = place;
  }
  return plan;
}

/// Die Liste als Text für die Datenbank: eine JSON-Liste von
/// [cleanRooms] von [rooms].
String encodeRooms(List<Room> rooms) =>
    jsonEncode([for (final r in cleanRooms(rooms)) r.toJson()]);

/// Liest die Liste aus der Datenbank. Wirft nie: Unlesbares ergibt die leere
/// Liste, ein unlesbarer Raum fällt weg, danach gilt [cleanRooms].
List<Room> decodeRooms(String? raw) {
  if (raw == null) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return cleanRooms([for (final r in decoded) ?Room.fromJson(r)]);
    }
  } on FormatException {
    // fällt auf die Vorgabe zurück
  }
  return const [];
}

/// Welche Tische es gibt und was die Übersichten zeigen (Spec 5.1, 5.5): die
/// einzige Stelle, die aus Einstellungen und besetzten Tischen die Listen
/// macht.
class TableLayout {
  const TableLayout({required this.tableCount, this.rooms = const []});

  final int tableCount;

  /// Schon gesäubert ([cleanRooms]).
  final List<Room> rooms;

  bool get hasRooms => rooms.isNotEmpty;

  /// Alle Tische, die es gibt. Ohne Räume 1..[tableCount], mit Räumen die
  /// Bereiche in der Reihenfolge der Räume.
  List<int> get tables => hasRooms
      ? [for (final r in rooms) ...r.tables]
      : [for (var n = 1; n <= tableCount; n++) n];

  /// Der Raum, zu dem [table] gehört, sonst `null`.
  Room? roomOf(int table) {
    for (final r in rooms) {
      if (r.contains(table)) return r;
    }
    return null;
  }

  /// Was die Übersicht ohne Räume zeigt: 1..max([tableCount], höchste besetzte
  /// Nummer). Wie in 1.14.0.
  List<int> shownWithoutRooms(Iterable<int> occupied) {
    var top = tableCount;
    for (final n in occupied) {
      if (n > top) top = n;
    }
    return [for (var n = 1; n <= top; n++) n];
  }

  /// Was die Übersicht im Raum [roomKey] zeigt: seine Tische aufsteigend; im
  /// ersten Raum dahinter jede besetzte Nummer, die zu keinem Raum gehört,
  /// aufsteigend. Ein unbekannter Raum zeigt nichts.
  List<int> shownIn(String roomKey, Iterable<int> occupied) {
    final i = rooms.indexWhere((r) => r.key == roomKey);
    if (i < 0) return const [];
    final shown = [...rooms[i].tables];
    if (i == 0) {
      shown.addAll(
        {
          for (final n in occupied)
            if (roomOf(n) == null) n,
        }.toList()..sort(),
      );
    }
    return shown;
  }

  /// Freie Tische für "Tisch wechseln", je Raum (ohne Räume ein Eintrag mit
  /// Schlüssel '').
  List<({String key, List<int> tables})> freeByRoom(Iterable<int> occupied) {
    final busy = occupied.toSet();
    List<int> free(List<int> all) => [
      for (final n in all)
        if (!busy.contains(n)) n,
    ];
    if (!hasRooms) return [(key: '', tables: free(tables))];
    return [for (final r in rooms) (key: r.key, tables: free(r.tables))];
  }
}

/// Der Raum, den "Raum hinzufügen" anlegt, oder `null`, wenn es nicht geht
/// (Name vergeben oder unbekannt, schon [maxRooms] Räume, 99 erreicht).
/// Erster Raum: 1 bis [tableCount]. Weiterer Raum: ab der höchsten vergebenen
/// Nummer + 1, höchstens [newRoomTables] Tische und höchstens bis 99.
Room? proposeRoom(List<Room> rooms, String key, {required int tableCount}) {
  if (!roomKeys.contains(key) || rooms.any((r) => r.key == key)) return null;
  if (rooms.length >= maxRooms) return null;
  if (rooms.isEmpty) {
    return Room(key: key, first: 1, count: tableCount.clamp(1, 99));
  }
  final highest = rooms.map((r) => r.last).reduce((a, b) => a > b ? a : b);
  if (highest >= 99) return null;
  final left = 99 - highest;
  return Room(
    key: key,
    first: highest + 1,
    count: newRoomTables < left ? newRoomTables : left,
  );
}

/// Ob der Raum [key] auf [first] und [count] gehen darf: 1..99, count >= 1,
/// keine Überschneidung mit einem anderen Raum, und kein Tisch aus
/// [occupied], der jetzt im Raum liegt, fällt heraus.
bool canSetRoomRange(
  List<Room> rooms,
  String key, {
  required int first,
  required int count,
  required Set<int> occupied,
}) {
  final i = rooms.indexWhere((r) => r.key == key);
  if (i < 0 || count < 1 || first < 1 || first + count - 1 > 99) return false;
  final last = first + count - 1;
  for (final o in rooms) {
    if (o.key != key && first <= o.last && o.first <= last) return false;
  }
  for (final n in occupied) {
    if (rooms[i].contains(n) && (n < first || n > last)) return false;
  }
  return true;
}

/// Der Raum mit neuem Bereich; Plätze für Nummern außerhalb fallen weg.
Room withRange(Room room, {required int first, required int count}) {
  final moved = room.copyWith(first: first, count: count);
  return moved.copyWith(
    plan: {
      for (final e in room.plan.entries)
        if (moved.contains(e.key)) e.key: e.value,
    },
  );
}

/// Ob [table] mit [place] in den Plan von [room] passt: der Tisch gehört zum
/// Raum, alle Felder liegen im Raster, kein Feld gehört einem anderen Tisch.
bool canPlace(Room room, int table, TablePlace place) {
  if (!room.contains(table) || !place.insideGrid) return false;
  final mine = place.cells.toSet();
  for (final e in room.plan.entries) {
    if (e.key == table) continue;
    if (e.value.cells.any(mine.contains)) return false;
  }
  return true;
}
