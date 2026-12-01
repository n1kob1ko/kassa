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

  /// Wahr, wenn der Auftrag nichts verändert (nur Lesen): Er läuft auch,
  /// während die Lade gezählt wird.
  bool get readOnly => false;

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
        'payCash' => _payCash(json),
        'printReceipt' => PrintReceipt(
          receiptId: _nonEmpty(json, 'receiptId'),
          auto: _optionalBool(json, 'auto'),
        ),
        'receiptShown' => ReceiptShown(receiptId: _nonEmpty(json, 'receiptId')),
        'receiptReady' => ReceiptReady(receiptId: _nonEmpty(json, 'receiptId')),
        'settlement' => const GetSettlement(),
        'printSettlement' => const PrintSettlement(),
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

/// Stück einer Bestellzeile in einer Zahlung.
class PayUnit {
  const PayUnit({required this.lineId, required this.quantity});

  final String lineId;

  /// 1 bis [maxQuantity].
  final int quantity;

  Map<String, dynamic> toJson() => {'lineId': lineId, 'quantity': quantity};

  /// Liest nur die zwei Felder; alles andere (zum Beispiel ein Preis) fällt
  /// weg.
  static PayUnit fromJson(Object? json) {
    final m = _map(json, 'unit');
    final quantity = _int(m, 'quantity');
    if (quantity < 1 || quantity > maxQuantity) {
      throw FormatException('Menge außerhalb 1 bis $maxQuantity: $quantity');
    }
    return PayUnit(lineId: _nonEmpty(m, 'lineId'), quantity: quantity);
  }
}

/// Die meisten Einträge in einer Zahlung.
const maxPayUnits = 200;

/// Der größte Betrag in Cent, den ein Auftrag nennt (99 999,99).
const maxPayCents = 9999999;

RemoteCommand _payCash(Map<String, dynamic> json) {
  final raw = _list(json, 'units');
  if (raw.isEmpty) throw const FormatException('units ist leer');
  if (raw.length > maxPayUnits) {
    throw FormatException('Mehr als $maxPayUnits Einträge: ${raw.length}');
  }
  final units = [for (final u in raw) PayUnit.fromJson(u)];
  if (units.map((u) => u.lineId).toSet().length != units.length) {
    throw const FormatException('Eine Zeile kommt doppelt vor');
  }
  final given = _int(json, 'givenCents');
  if (given < 0 || given > maxPayCents) {
    throw FormatException('Gegeben außerhalb 0 bis $maxPayCents: $given');
  }
  final due = _int(json, 'expectDueCents');
  if (due < 1 || due > maxPayCents) {
    throw FormatException('Summe außerhalb 1 bis $maxPayCents: $due');
  }
  return PayCash(
    orderId: _nonEmpty(json, 'orderId'),
    units: List.unmodifiable(units),
    givenCents: given,
    expectDueCents: due,
    receiptId: _nonEmpty(json, 'receiptId'),
  );
}

/// "Bar abschließen": bezahlt [units] der Bestellung [orderId]. Trägt die
/// Kennung des Bons und die Summe, die das Handgerät erwartet; die Kassa
/// rechnet selbst und bucht nichts, wenn sie abweicht.
class PayCash extends RemoteCommand {
  const PayCash({
    required this.orderId,
    required this.units,
    required this.givenCents,
    required this.expectDueCents,
    required this.receiptId,
  });

  final String orderId, receiptId;

  /// Nicht leer, keine lineId doppelt, höchstens [maxPayUnits].
  final List<PayUnit> units;

  /// 0 bis [maxPayCents].
  final int givenCents;

  /// Über 0.
  final int expectDueCents;

  /// Der Name dieses Auftrags ([kind]), so auch in `handheld_commands`.
  static const wireKind = 'payCash';

  @override
  String get kind => wireKind;

  @override
  Map<String, dynamic> _fields() => {
    'orderId': orderId,
    'units': [for (final u in units) u.toJson()],
    'givenCents': givenCents,
    'expectDueCents': expectDueCents,
    'receiptId': receiptId,
  };
}

/// "Bon drucken" am Bondrucker der Kassa.
class PrintReceipt extends RemoteCommand {
  const PrintReceipt({required this.receiptId, this.auto = false});

  final String receiptId;

  /// Das Handgerät verlangt den Druck von selbst (der Code kam nicht, Spec
  /// 11.3 Punkt 17), nicht nach einem Tipp auf "Bon drucken": Ist für den
  /// Bon schon ein Beleg festgehalten, druckt die Kassa keinen zweiten. Im
  /// JSON nur, wenn wahr.
  final bool auto;

  @override
  String get kind => 'printReceipt';

  @override
  Map<String, dynamic> _fields() => {
    'receiptId': receiptId,
    if (auto) 'auto': true,
  };
}

/// "Code gezeigt": der Gast hat den Beleg am Handgerät gesehen.
class ReceiptShown extends RemoteCommand {
  const ReceiptShown({required this.receiptId});

  final String receiptId;

  @override
  String get kind => 'receiptShown';

  @override
  Map<String, dynamic> _fields() => {'receiptId': receiptId};
}

/// Fragt, ob der Server den Bon [receiptId] schon hat (nur Lesen).
class ReceiptReady extends RemoteCommand {
  const ReceiptReady({required this.receiptId});

  final String receiptId;

  @override
  String get kind => 'receiptReady';

  @override
  bool get readOnly => true;

  @override
  Map<String, dynamic> _fields() => {'receiptId': receiptId};
}

/// "Meine Abrechnung" holen (nur Lesen).
class GetSettlement extends RemoteCommand {
  const GetSettlement();

  @override
  String get kind => 'settlement';

  @override
  bool get readOnly => true;

  @override
  Map<String, dynamic> _fields() => const {};
}

/// "Meine Abrechnung" am Bondrucker der Kassa drucken.
class PrintSettlement extends RemoteCommand {
  const PrintSettlement();

  @override
  String get kind => 'printSettlement';

  @override
  Map<String, dynamic> _fields() => const {};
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

  /// Die Lade wird gezählt (Tagesabschluss).
  counting,

  /// Die Summe ist 0 oder darunter: nichts zu kassieren.
  payAtRegister,

  /// Gegeben liegt unter der Summe.
  tooLittle,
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

String _nonEmpty(Map<Object?, Object?> m, String key) {
  final v = _string(m, key);
  if (v.isEmpty) throw FormatException('$key ist leer');
  return v;
}

/// Ein Schalter, der fehlen darf (dann falsch).
bool _optionalBool(Map<Object?, Object?> m, String key) {
  final v = m[key];
  if (v == null) return false;
  if (v is! bool) throw FormatException('$key ist kein Schalter');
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
