// Stufe 4b-1: der Stand, den ein Handgerät von der Kassa hält, und die
// Änderungen dazwischen (Spec 5.1, 5.5). Reine Werte mit JSON, ohne
// Datenbank und ohne Netz.
//
// Das JSON nennt nichts über die Verbindung (keine Version, keine Art der
// Nachricht); das setzt, wer die Nachricht verschickt. Leere Abschnitte und
// Vorgaben fallen im Stand weg; in einer Änderung steht jeder geänderte
// Abschnitt, auch ein leerer.

import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;

import '../domain/catalog.dart';
import '../domain/menu_dictionary.dart';
import '../domain/order.dart';
import '../domain/room.dart';
import '../domain/staff.dart';
import '../domain/station.dart';
import '../domain/table_access.dart';
import 'mirror_wire.dart';

/// Eine Änderung passt nicht an den Stand: ihre Nummer ist nicht die nächste.
/// Das Handgerät holt dann den ganzen Stand neu.
class MirrorGapException implements Exception {
  const MirrorGapException({required this.expected, required this.got});

  final int expected, got;

  @override
  String toString() =>
      'MirrorGapException: erwartet Nummer $expected, bekommen $got.';
}

/// Die Einstellungen der Kassa, die das Handgerät braucht.
class MirrorConfig {
  const MirrorConfig({
    this.tableCount = tableCountDefault,
    this.rooms = const [],
    this.coursesEnabled = false,
    this.tableAccess = TableAccess.all,
    this.logoutAfterOrder = false,
    this.orderCancelChefOnly = false,
  });

  final int tableCount;
  final List<Room> rooms;
  final bool coursesEnabled;
  final TableAccess tableAccess;
  final bool logoutAfterOrder;

  /// Nur der Chef darf eine bestellte Zeile stornieren.
  final bool orderCancelChefOnly;

  /// Vorgaben fallen weg.
  Map<String, dynamic> toJson() => {
    if (tableCount != tableCountDefault) 'tables': tableCount,
    if (rooms.isNotEmpty) 'rooms': [for (final r in rooms) r.toJson()],
    if (coursesEnabled) 'courses': 1,
    if (tableAccess != TableAccess.all) 'access': tableAccess.wire,
    if (logoutAfterOrder) 'logout': 1,
    if (orderCancelChefOnly) 'cancelChef': 1,
  };

  static MirrorConfig fromJson(Map<String, dynamic> json) {
    final tables = json['tables'] ?? tableCountDefault;
    if (tables is! int || tables < tableCountMin || tables > tableCountMax) {
      throw FormatException('Tische: $tables');
    }
    final rooms = json['rooms'] ?? const [];
    if (rooms is! List) throw const FormatException('Räume');
    return MirrorConfig(
      tableCount: tables,
      rooms: List.unmodifiable([
        for (final r in rooms)
          Room.fromJson(r) ?? (throw const FormatException('Raum')),
      ]),
      coursesEnabled: json['courses'] == 1,
      tableAccess: TableAccess.fromWire(json['access'] as String?),
      logoutAfterOrder: json['logout'] == 1,
      orderCancelChefOnly: json['cancelChef'] == 1,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MirrorConfig &&
      other.tableCount == tableCount &&
      listEquals(other.rooms, rooms) &&
      other.coursesEnabled == coursesEnabled &&
      other.tableAccess == tableAccess &&
      other.logoutAfterOrder == logoutAfterOrder &&
      other.orderCancelChefOnly == orderCancelChefOnly;

  @override
  int get hashCode => Object.hash(
    tableCount,
    Object.hashAll(rooms),
    coursesEnabled,
    tableAccess,
    logoutAfterOrder,
    orderCancelChefOnly,
  );

  @override
  String toString() => 'MirrorConfig(${toJson()})';
}

/// Ein Küchenbon, dessen Druck gescheitert ist ("Küchenbon fehlt").
class MissingSlip {
  const MissingSlip({
    required this.slipId,
    required this.orderId,
    this.station = kitchenStation,
  });

  final String slipId, orderId;

  /// Die Station des Zettels (Schlüssel; die Küche `kitchen`).
  final String station;

  /// `[slipId, orderId]`, eine andere Station als die Küche dahinter.
  List<String> toJson() => [
    slipId,
    orderId,
    if (station != kitchenStation) station,
  ];

  static MissingSlip fromJson(Object? json) {
    if (json is! List ||
        json.length < 2 ||
        json.length > 3 ||
        json.any((v) => v is! String)) {
      throw const FormatException('Küchenbon');
    }
    return MissingSlip(
      slipId: json[0] as String,
      orderId: json[1] as String,
      station: json.length == 3 ? json[2] as String : kitchenStation,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MissingSlip &&
      other.slipId == slipId &&
      other.orderId == orderId &&
      other.station == station;

  @override
  int get hashCode => Object.hash(slipId, orderId, station);

  @override
  String toString() => 'MissingSlip($slipId, $orderId, $station)';
}

/// Der Stand der Kassa, wie ein Handgerät ihn hält. Nur offene Bestellungen;
/// Personen ohne PIN. Gleich heißt: dasselbe JSON ([toJson]).
class RegisterMirror {
  const RegisterMirror({
    required this.seq,
    required this.at,
    required this.catalog,
    required this.menuStamp,
    required this.dictionary,
    required this.staff,
    required this.config,
    required this.soldOut,
    required this.orders,
    required this.missingSlips,
  });

  /// Die Nummer des Stands; jede Änderung zählt eins weiter.
  final int seq;

  /// Die Uhr der Kassa, als der Stand gelesen wurde (UTC, auf ms genau).
  final DateTime at;
  final Catalog catalog;

  /// Der Stempel der Speisekarte ([menuStampOf]); ein Auftrag nennt ihn.
  final String menuStamp;
  final MenuDictionary dictionary;
  final List<Staff> staff;
  final MirrorConfig config;
  final Set<String> soldOut;
  final List<Order> orders;
  final List<MissingSlip> missingSlips;

  /// Wirft [MirrorGapException], wenn `change.seq` nicht `seq + 1` ist.
  /// [MirrorChange.ordersPut] ersetzt eine Bestellung mit derselben Kennung
  /// an ihrer Stelle oder fügt sie hinten an; [MirrorChange.ordersDrop]
  /// entfernt.
  RegisterMirror apply(MirrorChange change) {
    if (change.seq != seq + 1) {
      throw MirrorGapException(expected: seq + 1, got: change.seq);
    }
    var nextOrders = orders;
    final put = change.ordersPut ?? const <Order>[];
    final drop = (change.ordersDrop ?? const <String>[]).toSet();
    if (put.isNotEmpty || drop.isNotEmpty) {
      final byId = {for (final o in put) o.id: o};
      nextOrders = [
        for (final o in orders)
          if (!drop.contains(o.id)) byId.remove(o.id) ?? o,
        for (final o in put)
          if (byId.containsKey(o.id) && !drop.contains(o.id)) o,
      ];
    }
    return RegisterMirror(
      seq: change.seq,
      at: change.at,
      catalog: change.catalog ?? catalog,
      menuStamp: change.catalog == null ? menuStamp : change.menuStamp!,
      dictionary: change.dictionary ?? dictionary,
      staff: change.staff ?? staff,
      config: change.config ?? config,
      soldOut: change.soldOut ?? soldOut,
      orders: List.unmodifiable(nextOrders),
      missingSlips: change.missingSlips ?? missingSlips,
    );
  }

  /// Form: `seq`, `at` (ms seit 1970, UTC), `menu` ([catalogToWire]),
  /// `dict`, `staff`, `config`, `soldOut`, `orders` ([orderToWire]),
  /// `slips`. Der Stempel geht nicht mit: das Handgerät rechnet ihn aus der
  /// gelesenen Karte nach (`menuStampOf(catalogFromWire(menu))`, unabhängig
  /// von der Reihenfolge der Schlüssel; gleich dem der Kassa, weil
  /// [catalogToWire] nach [catalogFromWire] dasselbe JSON ergibt). Leere Abschnitte fallen weg; die
  /// Bestellungen stehen nach Kennung geordnet.
  Map<String, dynamic> toJson() {
    final dict = _dictionaryToJson(dictionary);
    final cfg = config.toJson();
    return {
      'seq': seq,
      'at': at.millisecondsSinceEpoch,
      'menu': catalogToWire(catalog),
      if (dict.isNotEmpty) 'dict': dict,
      if (staff.isNotEmpty) 'staff': _staffToJson(staff),
      if (cfg.isNotEmpty) 'config': cfg,
      if (soldOut.isNotEmpty) 'soldOut': _soldOutToJson(soldOut),
      if (orders.isNotEmpty) 'orders': _ordersToJson(orders),
      if (missingSlips.isNotEmpty)
        'slips': [for (final s in missingSlips) s.toJson()],
    };
  }

  /// Wirft [FormatException] bei Unlesbarem.
  static RegisterMirror fromJson(Map<String, dynamic> json) {
    final catalog = catalogFromWire(_map(json['menu'], 'menu'));
    return RegisterMirror(
      seq: _seq(json),
      at: _at(json),
      catalog: catalog,
      menuStamp: menuStampOf(catalog),
      dictionary: _dictionaryFromJson(json['dict']),
      staff: _staffFromJson(json['staff']),
      config: MirrorConfig.fromJson(_map(json['config'] ?? const <String, dynamic>{}, 'config')),
      soldOut: _soldOutFromJson(json['soldOut']),
      orders: _ordersFromJson(json['orders']),
      missingSlips: _slipsFromJson(json['slips']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RegisterMirror &&
      other.seq == seq &&
      other.menuStamp == menuStamp &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => Object.hash(seq, menuStamp);

  @override
  String toString() => 'RegisterMirror(seq $seq, $at, ${orders.length} offen)';
}

/// Was sich am Stand ändert. Jeder Abschnitt ist wahlfrei; `null` heißt
/// unverändert. Gleich heißt: dasselbe JSON ([toJson]).
class MirrorChange {
  const MirrorChange({
    required this.seq,
    required this.at,
    this.catalog,
    this.menuStamp,
    this.dictionary,
    this.staff,
    this.config,
    this.soldOut,
    this.missingSlips,
    this.ordersPut,
    this.ordersDrop,
  }) : assert((catalog == null) == (menuStamp == null));

  final int seq;
  final DateTime at;

  /// Die neue Speisekarte und ihr Stempel, immer zusammen.
  final Catalog? catalog;
  final String? menuStamp;
  final MenuDictionary? dictionary;
  final List<Staff>? staff;
  final MirrorConfig? config;
  final Set<String>? soldOut;
  final List<MissingSlip>? missingSlips;

  /// Neue oder geänderte offene Bestellungen.
  final List<Order>? ordersPut;

  /// Kennungen der Bestellungen, die nicht mehr offen sind.
  final List<String>? ordersDrop;

  /// Wie [RegisterMirror.toJson]; dazu `put` und `drop`. Jeder Abschnitt,
  /// der nicht `null` ist, steht darin, auch leer.
  Map<String, dynamic> toJson() => {
    'seq': seq,
    'at': at.millisecondsSinceEpoch,
    if (catalog != null) 'menu': catalogToWire(catalog!),
    if (dictionary != null) 'dict': _dictionaryToJson(dictionary!),
    if (staff != null) 'staff': _staffToJson(staff!),
    if (config != null) 'config': config!.toJson(),
    if (soldOut != null) 'soldOut': _soldOutToJson(soldOut!),
    if (missingSlips != null)
      'slips': [for (final s in missingSlips!) s.toJson()],
    if (ordersPut != null) 'put': _ordersToJson(ordersPut!),
    if (ordersDrop != null) 'drop': [...ordersDrop!],
  };

  /// Wirft [FormatException] bei Unlesbarem.
  static MirrorChange fromJson(Map<String, dynamic> json) {
    final catalog = json['menu'] == null
        ? null
        : catalogFromWire(_map(json['menu'], 'menu'));
    final drop = json['drop'];
    if (drop != null && (drop is! List || drop.any((d) => d is! String))) {
      throw const FormatException('drop');
    }
    return MirrorChange(
      seq: _seq(json),
      at: _at(json),
      catalog: catalog,
      menuStamp: catalog == null ? null : menuStampOf(catalog),
      dictionary: json.containsKey('dict')
          ? _dictionaryFromJson(json['dict'])
          : null,
      staff: json.containsKey('staff') ? _staffFromJson(json['staff']) : null,
      config: json['config'] == null
          ? null
          : MirrorConfig.fromJson(_map(json['config'], 'config')),
      soldOut: json.containsKey('soldOut')
          ? _soldOutFromJson(json['soldOut'])
          : null,
      missingSlips: json.containsKey('slips')
          ? _slipsFromJson(json['slips'])
          : null,
      ordersPut: json.containsKey('put') ? _ordersFromJson(json['put']) : null,
      ordersDrop: drop == null ? null : List.unmodifiable(drop.cast<String>()),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MirrorChange &&
      other.seq == seq &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => Object.hash(seq, menuStamp);

  @override
  String toString() =>
      'MirrorChange(seq $seq, ${toJson().keys.skip(2).join(', ')})';
}

/// Was sich von [from] zu [to] geändert hat, mit seq = from.seq + 1; null,
/// wenn nichts. Jeder Abschnitt geht ganz; nur Bestellungen gehen einzeln.
/// Die Speisekarte gilt als gleich, wenn der Stempel gleich ist.
MirrorChange? diffMirror(RegisterMirror from, RegisterMirror to) {
  bool same(Object a, Object b) => jsonEncode(a) == jsonEncode(b);

  final menuChanged = from.menuStamp != to.menuStamp;
  final dictChanged = !same(
    _dictionaryToJson(from.dictionary),
    _dictionaryToJson(to.dictionary),
  );
  final staffChanged = !same(_staffToJson(from.staff), _staffToJson(to.staff));
  final configChanged = from.config != to.config;
  final soldOutChanged =
      from.soldOut.length != to.soldOut.length ||
      !from.soldOut.containsAll(to.soldOut);
  final slipsChanged = !listEquals(from.missingSlips, to.missingSlips);

  final before = {
    for (final o in from.orders) o.id: jsonEncode(orderToWire(o)),
  };
  final put = <Order>[];
  final seen = <String>{};
  for (final o in to.orders) {
    seen.add(o.id);
    if (before[o.id] != jsonEncode(orderToWire(o))) put.add(o);
  }
  final drop = [
    for (final id in before.keys)
      if (!seen.contains(id)) id,
  ];

  if (!menuChanged &&
      !dictChanged &&
      !staffChanged &&
      !configChanged &&
      !soldOutChanged &&
      !slipsChanged &&
      put.isEmpty &&
      drop.isEmpty) {
    return null;
  }
  return MirrorChange(
    seq: from.seq + 1,
    at: to.at,
    catalog: menuChanged ? to.catalog : null,
    menuStamp: menuChanged ? to.menuStamp : null,
    dictionary: dictChanged ? to.dictionary : null,
    staff: staffChanged ? to.staff : null,
    config: configChanged ? to.config : null,
    soldOut: soldOutChanged ? to.soldOut : null,
    missingSlips: slipsChanged ? to.missingSlips : null,
    ordersPut: put.isEmpty ? null : List.unmodifiable(put),
    ordersDrop: drop.isEmpty ? null : List.unmodifiable(drop),
  );
}

// Die Abschnitte im JSON.

/// Name -> Texte in der Reihenfolge von [translationLanguages]; ein
/// fehlender oder leerer Text ist `""`, hinten fallen sie weg. Andere
/// Sprachen kennt das Handgerät nicht. Nach Name geordnet.
Map<String, dynamic> _dictionaryToJson(MenuDictionary d) {
  final out = <String, dynamic>{};
  for (final source in d.entries.keys.toList()..sort()) {
    final texts = [
      for (final l in translationLanguages) d.entries[source]![l] ?? '',
    ];
    while (texts.isNotEmpty && texts.last.trim().isEmpty) {
      texts.removeLast();
    }
    if (texts.isNotEmpty) out[source] = texts;
  }
  return out;
}

MenuDictionary _dictionaryFromJson(Object? json) {
  if (json == null) return MenuDictionary.empty;
  final m = _map(json, 'dict');
  final entries = <String, Map<String, String>>{};
  for (final e in m.entries) {
    final texts = e.value;
    if (texts is! List || texts.length > translationLanguages.length) {
      throw const FormatException('dict');
    }
    final values = <String, String>{};
    for (var n = 0; n < texts.length; n++) {
      final t = texts[n];
      if (t is! String) throw const FormatException('dict');
      if (t.trim().isNotEmpty) values[translationLanguages[n]] = t;
    }
    if (values.isNotEmpty) entries[e.key] = values;
  }
  return MenuDictionary(entries);
}

/// `[id, name]`, beim Chef `[id, name, 1]`. Nie eine PIN.
List<List<Object>> _staffToJson(List<Staff> staff) => [
  for (final s in staff) [s.id, s.name, if (s.isChef) 1],
];

List<Staff> _staffFromJson(Object? json) {
  if (json == null) return const [];
  if (json is! List) throw const FormatException('staff');
  return List.unmodifiable([
    for (final raw in json)
      if (raw is List &&
          (raw.length == 2 || (raw.length == 3 && raw[2] == 1)) &&
          raw[0] is String &&
          raw[1] is String)
        Staff(
          id: raw[0] as String,
          name: raw[1] as String,
          role: raw.length == 3 ? StaffRole.chef : StaffRole.staff,
        )
      else
        throw const FormatException('Person'),
  ]);
}

List<String> _soldOutToJson(Set<String> ids) => ids.toList()..sort();

Set<String> _soldOutFromJson(Object? json) {
  if (json == null) return const {};
  if (json is! List || json.any((v) => v is! String)) {
    throw const FormatException('soldOut');
  }
  return Set.unmodifiable(json.cast<String>());
}

/// Nach Kennung geordnet: so ist das JSON gleich, egal in welcher
/// Reihenfolge die Bestellungen angekommen sind.
List<Map<String, dynamic>> _ordersToJson(List<Order> orders) => [
  for (final o in [...orders]..sort((a, b) => a.id.compareTo(b.id)))
    orderToWire(o),
];

List<Order> _ordersFromJson(Object? json) {
  if (json == null) return const [];
  if (json is! List) throw const FormatException('orders');
  return List.unmodifiable([
    for (final o in json) orderFromWire(_map(o, 'Bestellung')),
  ]);
}

List<MissingSlip> _slipsFromJson(Object? json) {
  if (json == null) return const [];
  if (json is! List) throw const FormatException('slips');
  return List.unmodifiable([for (final s in json) MissingSlip.fromJson(s)]);
}

int _seq(Map<String, dynamic> json) {
  final seq = json['seq'];
  if (seq is! int) throw const FormatException('seq');
  return seq;
}

DateTime _at(Map<String, dynamic> json) {
  final at = json['at'];
  if (at is! int) throw const FormatException('at');
  return DateTime.fromMillisecondsSinceEpoch(at, isUtc: true);
}

Map<String, dynamic> _map(Object? v, String what) {
  if (v is! Map<String, dynamic>) throw FormatException('$what ist kein Objekt');
  return v;
}
