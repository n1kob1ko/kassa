// Das Protokoll einer Bestellung noch einmal abspielen: daraus ergibt sich
// der Stand jeder Zeile. Damit lässt sich die Datenbank prüfen. Reines Dart.

import 'order.dart';
import 'station.dart';

class ReplayedLine {
  const ReplayedLine({
    required this.lineId,
    required this.ordered,
    required this.cancelled,
    required this.paid,
    this.station = '',
    this.course = 1,
  });

  final String lineId;
  final int ordered;
  final int cancelled;
  final int paid;

  /// Die Station der Zeile (Schlüssel, leer für keine).
  final String station;

  /// Der Gang der Zeile, 1 bis [maxCourse].
  final int course;
}

class ReplayedOrder {
  const ReplayedOrder({
    required this.kind,
    required this.number,
    required this.state,
    required this.lines,
    required this.interimCount,
    this.courseCalled = 1,
  });

  final OrderKind kind;
  final int number;
  final OrderState state;
  final List<ReplayedLine> lines;

  /// Wie oft eine Zwischenrechnung gedruckt wurde.
  final int interimCount;

  /// Bis zu welchem Gang abgerufen ist.
  final int courseCalled;

  /// Ob eine Zeile wartet: ihr Gang ist höher als [courseCalled] und sie ist
  /// nicht ganz storniert.
  bool get hasWaiting =>
      lines.any((l) => l.course > courseCalled && l.cancelled < l.ordered);
}

/// Spielt [events] der Reihe nach ab. Wirft [FormatException] bei einer Lücke
/// in `seq`, bei einer unbekannten Zeile, bei einem Stand, in dem mehr
/// storniert und bezahlt ist als bestellt, und ohne den Eintrag `opened`.
ReplayedOrder replayOrder(List<OrderEvent> events) {
  final sorted = [...events]..sort((a, b) => a.seq.compareTo(b.seq));
  for (var i = 1; i < sorted.length; i++) {
    if (sorted[i].seq != sorted[i - 1].seq + 1) {
      throw FormatException(
        'Lücke im Protokoll: ${sorted[i - 1].seq} → ${sorted[i].seq}',
      );
    }
  }
  OrderKind? kind;
  int? number;
  var state = OrderState.open;
  var interim = 0;
  final ordered = <String, int>{};
  final cancelled = <String, int>{};
  final paid = <String, int>{};
  final station = <String, String>{};
  final course = <String, int>{};
  var courseCalled = 1;

  void check(String lineId) {
    final o = ordered[lineId];
    if (o == null) throw FormatException('Unbekannte Zeile: $lineId');
  }

  void verify(String lineId) {
    if ((cancelled[lineId] ?? 0) + (paid[lineId] ?? 0) > ordered[lineId]! ||
        (cancelled[lineId] ?? 0) < 0 ||
        (paid[lineId] ?? 0) < 0) {
      throw FormatException('Stand der Zeile $lineId stimmt nicht');
    }
  }

  int intOf(Object? v, String what) {
    if (v is int) return v;
    throw FormatException('Unlesbar: $what');
  }

  int courseOf(Object? v, String what) {
    final c = intOf(v, what);
    if (c < 1 || c > maxCourse) throw FormatException('Unlesbar: $what');
    return c;
  }

  String stringOf(Object? v, String what) {
    if (v is String) return v;
    throw FormatException('Unlesbar: $what');
  }

  List<Map> listOf(Object? v, String what) {
    if (v is List && v.every((e) => e is Map)) return v.cast<Map>();
    throw FormatException('Unlesbar: $what');
  }

  void addUnits(Map<String, int> into, Object? raw, int sign) {
    for (final u in listOf(raw, 'units')) {
      final id = stringOf(u['lineId'], 'lineId');
      final q = intOf(u['quantity'], 'quantity');
      check(id);
      into[id] = (into[id] ?? 0) + sign * q;
      verify(id);
    }
  }

  for (final e in sorted) {
    final d = e.details;
    if (kind == null && e.kind != OrderEventKind.opened) {
      throw const FormatException('Das Protokoll beginnt nicht mit opened');
    }
    switch (e.kind) {
      case OrderEventKind.opened:
        if (kind != null) throw const FormatException('opened doppelt');
        kind = OrderKind.fromWire(stringOf(d['kind'], 'kind'));
        number = intOf(d['number'], 'number');
      case OrderEventKind.reopened:
        kind = OrderKind.fromWire(stringOf(d['kind'], 'kind'));
        number = intOf(d['number'], 'number');
        state = OrderState.open;
      case OrderEventKind.round:
        for (final l in listOf(d['lines'], 'lines')) {
          final id = stringOf(l['lineId'], 'lineId');
          final q = intOf(l['quantity'], 'quantity');
          if (ordered.containsKey(id) || q < 1) {
            throw FormatException('Zeile $id doppelt oder leer');
          }
          ordered[id] = q;
          station[id] = l.containsKey('station')
              ? stringOf(l['station'], 'station')
              : (l['forKitchen'] == true ? kitchenStation : '');
          course[id] = l.containsKey('course')
              ? courseOf(l['course'], 'course')
              : 1;
        }
        if (d.containsKey('courseCalled')) {
          final c = courseOf(d['courseCalled'], 'courseCalled');
          if (c > courseCalled) courseCalled = c;
        }
      case OrderEventKind.courseCalled:
        final c = courseOf(d['course'], 'course');
        if (c > courseCalled) courseCalled = c;
      case OrderEventKind.lineCancelled:
        final id = stringOf(d['lineId'], 'lineId');
        check(id);
        cancelled[id] = (cancelled[id] ?? 0) + intOf(d['quantity'], 'quantity');
        verify(id);
      case OrderEventKind.interimPrinted:
        interim++;
      case OrderEventKind.moved:
        kind = OrderKind.fromWire(stringOf(d['toKind'], 'toKind'));
        number = intOf(d['toNumber'], 'toNumber');
      case OrderEventKind.paid:
        addUnits(paid, d['units'], 1);
      case OrderEventKind.paymentVoided:
        addUnits(paid, d['units'], -1);
      case OrderEventKind.closed:
        state = OrderState.closed;
      case OrderEventKind.handedOver:
        // Wem die Bestellung gehört, ändert keine Zeile und keinen Stand.
        break;
    }
  }
  if (kind == null || number == null) {
    throw const FormatException('Das Protokoll ist leer');
  }
  return ReplayedOrder(
    kind: kind,
    number: number,
    state: state,
    interimCount: interim,
    courseCalled: courseCalled,
    lines: [
      for (final e in ordered.entries)
        ReplayedLine(
          lineId: e.key,
          ordered: e.value,
          cancelled: cancelled[e.key] ?? 0,
          paid: paid[e.key] ?? 0,
          station: station[e.key]!,
          course: course[e.key]!,
        ),
    ],
  );
}
