// Stufe 4b-1: die Aufträge, die ein Handgerät an die Hauptkassa schickt, und
// die Antworten der Kassa. Reine Werte mit JSON, ohne Datenbank. Ein Auftrag
// trägt nie einen Preis, einen Rabatt oder einen freien Betrag: die Preise
// rechnet die Kassa (Spec 5.5).

import 'dart:convert';

import '../domain/cart.dart' show maxQuantity;
import '../domain/order.dart';

/// Eine Zeile einer Runde vom Handgerät: Artikel, Extras, Menge und Gang.
class RemoteLine {
  const RemoteLine({
    required this.lineId,
    required this.itemId,
    required this.quantity,
    this.optionIds = const [],
    this.course = 0,
  });

  final String lineId, itemId;

  /// 1 bis [maxQuantity].
  final int quantity;
  final List<String> optionIds;

  /// 0 heißt "sofort", sonst der Gang (bis [maxCourse]).
  final int course;

  Map<String, dynamic> toJson() => {
    'lineId': lineId,
    'itemId': itemId,
    'quantity': quantity,
    'optionIds': [...optionIds],
    'course': course,
  };

  /// Liest nur die fünf Felder; alles andere (Preis, Rabatt, freier Betrag
  /// und so weiter) fällt weg.
  static RemoteLine fromJson(Object? json) {
    final m = _map(json, 'line');
    final quantity = _int(m, 'quantity');
    if (quantity < 1 || quantity > maxQuantity) {
      throw FormatException('Menge außerhalb 1 bis $maxQuantity: $quantity');
    }
    final course = _int(m, 'course');
    if (course < 0 || course > maxCourse) {
      throw FormatException('Gang außerhalb 0 bis $maxCourse: $course');
    }
    final raw = m['optionIds'];
    if (raw is! List || raw.any((o) => o is! String)) {
      throw const FormatException('optionIds ist keine Liste von Texten');
    }
    return RemoteLine(
      lineId: _string(m, 'lineId'),
      itemId: _string(m, 'itemId'),
      quantity: quantity,
      optionIds: List.unmodifiable(raw.cast<String>()),
      course: course,
    );
  }
}

/// Wo eine Runde hingeht: ein Tisch, eine neue Bestellung an der Theke oder
/// eine bestimmte Bestellung.
sealed class RemotePlace {
  const RemotePlace();

  const factory RemotePlace.table(int number) = TablePlace;
  const factory RemotePlace.counterNew() = CounterNewPlace;
  const factory RemotePlace.order(String orderId) = OrderPlace;

  Map<String, dynamic> toJson();

  static RemotePlace fromJson(Object? json) {
    final m = _map(json, 'place');
    return switch (m['kind']) {
      'table' => TablePlace(_table(m, 'number')),
      'counterNew' => const CounterNewPlace(),
      'order' => OrderPlace(_string(m, 'orderId')),
      final k => throw FormatException('Unbekannter Ort: $k'),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is RemotePlace && _same(toJson(), other.toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

class TablePlace extends RemotePlace {
  const TablePlace(this.number);

  final int number;

  @override
  Map<String, dynamic> toJson() => {'kind': 'table', 'number': number};
}

class CounterNewPlace extends RemotePlace {
  const CounterNewPlace();

  @override
  Map<String, dynamic> toJson() => {'kind': 'counterNew'};
}

class OrderPlace extends RemotePlace {
  const OrderPlace(this.orderId);

  final String orderId;

  @override
  Map<String, dynamic> toJson() => {'kind': 'order', 'orderId': orderId};
}

/// Ein Auftrag eines Handgeräts.
sealed class RemoteCommand {
  const RemoteCommand();

  /// Die Art im JSON (`kind`).
  String get kind;

  Map<String, dynamic> toJson() => {'kind': kind, ..._fields()};

  Map<String, dynamic> _fields();

  /// Wirft FormatException bei unbekannter Art, fehlendem Feld, falschem Typ,
  /// Menge unter 1 oder über 99 (und bei einem Gang außerhalb 0 bis 9 oder
  /// einem Tisch außerhalb 1 bis 99).
  static RemoteCommand fromJson(Map<String, dynamic> json) =>
      switch (json['kind']) {
        'placeRound' => PlaceRound(
          place: RemotePlace.fromJson(json['place']),
          lines: List.unmodifiable([
            for (final l in _list(json, 'lines')) RemoteLine.fromJson(l),
          ]),
          menuStamp: _string(json, 'menuStamp'),
        ),
        'cancel' => () {
          final quantity = _int(json, 'quantity');
          if (quantity < 1 || quantity > maxQuantity) {
            throw FormatException('Menge außerhalb 1 bis 99: $quantity');
          }
          return CancelLine(
            orderId: _string(json, 'orderId'),
            lineId: _string(json, 'lineId'),
            quantity: quantity,
            reason: CancelReason.fromWire(_string(json, 'reason')),
          );
        }(),
        'callCourse' => CallCourse(orderId: _string(json, 'orderId')),
        'move' => MoveTable(
          orderId: _string(json, 'orderId'),
          table: _table(json, 'table'),
        ),
        'handOver' => HandOverOrder(
          orderId: _string(json, 'orderId'),
          toStaffId: _string(json, 'toStaffId'),
        ),
        'handBack' => HandBackOrder(
          orderId: _string(json, 'orderId'),
          backStaffId: _string(json, 'backStaffId'),
          backStaffName: _string(json, 'backStaffName'),
        ),
        'interim' => PrintInterim(orderId: _string(json, 'orderId')),
        'printSlip' => PrintSlip(slipId: _string(json, 'slipId')),
        final k => throw FormatException('Unbekannter Auftrag: $k'),
      };

  @override
  bool operator ==(Object other) =>
      other is RemoteCommand && _same(toJson(), other.toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// "Bestellen": eine Runde an [place].
class PlaceRound extends RemoteCommand {
  const PlaceRound({
    required this.place,
    required this.lines,
    required this.menuStamp,
  });

  final RemotePlace place;
  final List<RemoteLine> lines;

  /// Der Stempel der Speisekarte, mit der das Handgerät getippt hat.
  final String menuStamp;

  @override
  String get kind => 'placeRound';

  @override
  Map<String, dynamic> _fields() => {
    'place': place.toJson(),
    'lines': [for (final l in lines) l.toJson()],
    'menuStamp': menuStamp,
  };
}

/// Storniert [quantity] Stück der Zeile [lineId].
class CancelLine extends RemoteCommand {
  const CancelLine({
    required this.orderId,
    required this.lineId,
    required this.quantity,
    required this.reason,
  });

  final String orderId, lineId;
  final int quantity;
  final CancelReason reason;

  @override
  String get kind => 'cancel';

  @override
  Map<String, dynamic> _fields() => {
    'orderId': orderId,
    'lineId': lineId,
    'quantity': quantity,
    'reason': reason.wire,
  };
}

/// Ruft den nächsten wartenden Gang ab.
class CallCourse extends RemoteCommand {
  const CallCourse({required this.orderId});

  final String orderId;

  @override
  String get kind => 'callCourse';

  @override
  Map<String, dynamic> _fields() => {'orderId': orderId};
}

/// "Tisch wechseln" an den Tisch [table].
class MoveTable extends RemoteCommand {
  const MoveTable({required this.orderId, required this.table});

  final String orderId;
  final int table;

  @override
  String get kind => 'move';

  @override
  Map<String, dynamic> _fields() => {'orderId': orderId, 'table': table};
}

/// "Tisch übergeben" an die Person [toStaffId].
class HandOverOrder extends RemoteCommand {
  const HandOverOrder({required this.orderId, required this.toStaffId});

  final String orderId, toStaffId;

  @override
  String get kind => 'handOver';

  @override
  Map<String, dynamic> _fields() => {
    'orderId': orderId,
    'toStaffId': toStaffId,
  };
}

/// "Rückgängig" nach einer Übergabe: zurück an [backStaffId].
class HandBackOrder extends RemoteCommand {
  const HandBackOrder({
    required this.orderId,
    required this.backStaffId,
    required this.backStaffName,
  });

  final String orderId, backStaffId, backStaffName;

  @override
  String get kind => 'handBack';

  @override
  Map<String, dynamic> _fields() => {
    'orderId': orderId,
    'backStaffId': backStaffId,
    'backStaffName': backStaffName,
  };
}

/// "Zwischenrechnung drucken" am Bondrucker der Kassa.
class PrintInterim extends RemoteCommand {
  const PrintInterim({required this.orderId});

  final String orderId;

  @override
  String get kind => 'interim';

  @override
  Map<String, dynamic> _fields() => {'orderId': orderId};
}

/// Einen fehlenden Küchenbon drucken.
class PrintSlip extends RemoteCommand {
  const PrintSlip({required this.slipId});

  final String slipId;

  @override
  String get kind => 'printSlip';

  @override
  Map<String, dynamic> _fields() => {'slipId': slipId};
}

/// Warum die Kassa einen Auftrag nicht ausführt.
enum Refusal {
  notYours,
  locked,
  closed,
  menuChanged,
  soldOut,
  changed,
  tableTaken,
  notAllowed,
  nothingToOrder,
  noPrinter,
  failed,
}

/// Die Antwort der Kassa auf einen Auftrag.
class RemoteAnswer {
  const RemoteAnswer.ok([this.data = const {}]) : refusal = null;
  const RemoteAnswer.refused(Refusal this.refusal, [this.data = const {}]);

  bool get ok => refusal == null;
  final Refusal? refusal;
  final Map<String, dynamic> data;

  Map<String, dynamic> toJson() => {
    'ok': ok,
    if (refusal != null) 'refusal': refusal!.name,
    'data': data,
  };

  /// Wirft FormatException bei falschem Typ oder unbekanntem Grund.
  static RemoteAnswer fromJson(Map<String, dynamic> json) {
    final ok = json['ok'];
    final data = json['data'] ?? const <String, dynamic>{};
    if (ok is! bool || data is! Map<String, dynamic>) {
      throw const FormatException('Antwort unlesbar');
    }
    if (ok) return RemoteAnswer.ok(data);
    final name = json['refusal'];
    final refusal = Refusal.values.where((r) => r.name == name).firstOrNull;
    if (refusal == null) throw FormatException('Unbekannter Grund: $name');
    return RemoteAnswer.refused(refusal, data);
  }

  @override
  bool operator ==(Object other) =>
      other is RemoteAnswer && _same(toJson(), other.toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => 'RemoteAnswer(${jsonEncode(toJson())})';
}

bool _same(Object a, Object b) => jsonEncode(a) == jsonEncode(b);

Map<Object?, Object?> _map(Object? json, String what) {
  if (json is! Map) throw FormatException('$what ist kein Objekt');
  return json;
}

String _string(Map<Object?, Object?> m, String key) {
  final v = m[key];
  if (v is! String) throw FormatException('$key fehlt oder ist kein Text');
  return v;
}

int _int(Map<Object?, Object?> m, String key) {
  final v = m[key];
  if (v is! int) throw FormatException('$key fehlt oder ist keine Zahl');
  return v;
}

/// Eine Tischnummer, 1 bis [tableCountMax] (auch mit Räumen liegen alle
/// Tische darin).
int _table(Map<Object?, Object?> m, String key) {
  final v = _int(m, key);
  if (v < 1 || v > tableCountMax) {
    throw FormatException('Tisch außerhalb 1 bis $tableCountMax: $v');
  }
  return v;
}

List<Object?> _list(Map<Object?, Object?> m, String key) {
  final v = m[key];
  if (v is! List) throw FormatException('$key fehlt oder ist keine Liste');
  return v;
}
