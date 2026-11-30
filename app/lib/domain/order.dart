// Die Bestellung: ein Tisch oder eine Theke mit Runden, Zeilen und
// Protokoll. Reines Dart, ohne Flutter und ohne Datenbank.

import 'cart.dart';
import 'order_line_snapshot.dart';
import 'station.dart';

enum OrderKind {
  table('table'),
  counter('counter');

  const OrderKind(this.wire);

  /// Der Name in der Datenbank und im Protokoll.
  final String wire;

  /// Wirft [FormatException] bei einem unbekannten Namen.
  static OrderKind fromWire(String s) => values.firstWhere(
    (v) => v.wire == s,
    orElse: () => throw FormatException('Unbekannte Art: $s'),
  );
}

enum OrderState {
  open('open'),
  closed('closed');

  const OrderState(this.wire);

  final String wire;

  /// Wirft [FormatException] bei einem unbekannten Namen.
  static OrderState fromWire(String s) => values.firstWhere(
    (v) => v.wire == s,
    orElse: () => throw FormatException('Unbekannter Zustand: $s'),
  );
}

enum CancelReason {
  wrongEntry('wrong_entry'),
  guestDeclined('guest_declined'),
  soldOut('sold_out'),
  complaint('complaint'),
  notPaid('not_paid');

  const CancelReason(this.wire);

  final String wire;

  /// Wirft [FormatException] bei einem unbekannten Namen.
  static CancelReason fromWire(String s) => values.firstWhere(
    (v) => v.wire == s,
    orElse: () => throw FormatException('Unbekannter Grund: $s'),
  );
}

enum OrderEventKind {
  opened('opened'),
  round('round'),
  lineCancelled('line_cancelled'),
  interimPrinted('interim_printed'),
  moved('moved'),
  paid('paid'),
  paymentVoided('payment_voided'),
  reopened('reopened'),
  closed('closed'),
  courseCalled('course_called'),

  /// Stufe 4a: die Bestellung geht an eine andere Person. Einzelheiten
  /// `{fromId, fromName, toId, toName}`; die Person des Eintrags ist, wer
  /// getippt hat. Ändert keine Zeile.
  handedOver('handed_over');

  const OrderEventKind(this.wire);

  final String wire;

  /// Wirft [FormatException] bei einem unbekannten Namen.
  static OrderEventKind fromWire(String s) => values.firstWhere(
    (v) => v.wire == s,
    orElse: () => throw FormatException('Unbekannter Eintrag: $s'),
  );
}

/// So steht die Bestellung am Bon, immer deutsch: "Tisch 5", "Theke 3".
String orderNameDe(OrderKind kind, int number) => switch (kind) {
  OrderKind.table => 'Tisch $number',
  OrderKind.counter => 'Theke $number',
};

/// Art und Nummer aus einem Namen, wie [orderNameDe] ihn schreibt ("Tisch 5"
/// → Tisch, 5); `null` bei jedem anderen Text.
(OrderKind, int)? parseOrderNameDe(String name) {
  final m = RegExp(r'^(Tisch|Theke) ([1-9][0-9]*)$').firstMatch(name);
  if (m == null) return null;
  final kind = m.group(1) == 'Tisch' ? OrderKind.table : OrderKind.counter;
  return (kind, int.parse(m.group(2)!));
}

const tableCountMin = 1;
const tableCountMax = 99;
const tableCountDefault = 12;

/// Der höchste Gang einer Bestellung.
const maxCourse = 9;

/// Eine bestellte Zeile mit dem, was davon noch offen ist.
class OrderLine {
  OrderLine({
    required this.id,
    required this.orderId,
    required this.roundId,
    required this.round,
    required this.position,
    required this.snapshot,
    int? unitPriceCents,
    int? unitDepositCents,
    required this.forKitchen,
    String? station,
    this.course = 1,
    required this.orderedQuantity,
    this.cancelledQuantity = 0,
    this.paidQuantity = 0,
    required this.createdAt,
    required this.staffId,
    required this.staffName,
  }) : unitPriceCents =
           unitPriceCents ??
           snapshot.priceCents +
               snapshot.options.fold(0, (s, o) => s + o.surchargeCents),
       unitDepositCents =
           unitDepositCents ??
           snapshot.depositCents +
               snapshot.options.fold(0, (s, o) => s + (o.depositCents ?? 0)),
       station = station ?? (forKitchen ? kitchenStation : '');

  final String id;
  final String orderId;
  final String roundId;
  final int round;
  final int position;
  final OrderLineSnapshot snapshot;

  /// Preis eines Stücks mit den Aufpreisen der Optionen, wie bei CartLine.
  final int unitPriceCents;

  /// Pfand eines Stücks mit dem Pfand der Optionen, wie bei CartLine.
  final int unitDepositCents;
  final bool forKitchen;

  /// Die Station dieser Zeile (Schlüssel, leer für keine). Ändert sich nie.
  final String station;

  /// Der Gang dieser Zeile, 1 bis [maxCourse]. Ändert sich nie.
  final int course;
  final int orderedQuantity;
  final int cancelledQuantity;
  final int paidQuantity;
  final DateTime createdAt;
  final String staffId;
  final String staffName;

  int get openQuantity => orderedQuantity - cancelledQuantity - paidQuantity;

  /// Ob die ganze bestellte Menge storniert ist.
  bool get isFullyCancelled => cancelledQuantity == orderedQuantity;

  /// Preis plus Pfand eines Stücks.
  int get unitTotalCents => unitPriceCents + unitDepositCents;

  int get openCents => openQuantity * unitTotalCents;

  /// Der offene Teil ohne Pfand, wie eine Zeile am Bon ihn zeigt.
  int get openGoodsCents => openQuantity * unitPriceCents;

  /// Das Pfand des offenen Teils.
  int get openDepositCents => openQuantity * unitDepositCents;

  int get cancelledCents => cancelledQuantity * unitTotalCents;
}

/// Die Zeilen einer Runde.
class OrderRound {
  const OrderRound({
    required this.number,
    required this.at,
    required this.staffName,
    required this.lines,
  });

  final int number;
  final DateTime at;
  final String staffName;
  final List<OrderLine> lines;
}

class Order {
  const Order({
    required this.id,
    required this.kind,
    required this.number,
    required this.state,
    required this.openedAt,
    required this.openedById,
    required this.openedByName,
    this.closedAt,
    required this.lines,
    this.draft = const Cart.empty(),
    this.lockedByPaymentId,
    this.interimCurrent = false,
    this.cancelReasons = const {},
    this.courseCalled = 1,
    String? ownerId,
    String? ownerName,
  }) : ownerId = ownerId ?? openedById,
       ownerName = ownerName ?? openedByName;

  final String id;
  final OrderKind kind;
  final int number;
  final OrderState state;
  final DateTime openedAt;
  final String openedById;
  final String openedByName;

  /// Stufe 4a: die zuständige Person. Am Anfang, wer geöffnet hat; ohne
  /// Wert im Konstruktor [openedById] und [openedByName].
  final String ownerId;
  final String ownerName;
  final DateTime? closedAt;
  final List<OrderLine> lines;

  /// Der Entwurf der nächsten Runde.
  final Cart draft;

  /// Die offene Kartenzahlung, die die Bestellung sperrt.
  final String? lockedByPaymentId;

  /// Ob die letzte Zwischenrechnung noch zum Stand der Bestellung passt.
  final bool interimCurrent;

  /// Je Zeile mit Storno die Gründe aus dem Protokoll, jeder einmal, in der
  /// Reihenfolge der Stornos. Zeilen ohne Storno fehlen.
  final Map<String, List<CancelReason>> cancelReasons;

  /// Bis zu welchem Gang abgerufen ist. Sinkt nie.
  final int courseCalled;

  String get nameDe => orderNameDe(kind, number);

  /// Nach Runde, dann nach Stelle geordnet.
  List<OrderRound> get rounds {
    final sorted = [...lines]
      ..sort((a, b) {
        final byRound = a.round.compareTo(b.round);
        return byRound != 0 ? byRound : a.position.compareTo(b.position);
      });
    final result = <OrderRound>[];
    var i = 0;
    while (i < sorted.length) {
      final first = sorted[i];
      final group = <OrderLine>[];
      while (i < sorted.length && sorted[i].round == first.round) {
        group.add(sorted[i]);
        i++;
      }
      result.add(
        OrderRound(
          number: first.round,
          at: first.createdAt,
          staffName: first.staffName,
          lines: List.unmodifiable(group),
        ),
      );
    }
    return result;
  }

  /// Zeilen mit offen über 0, nach Runde und Stelle.
  List<OrderLine> get openLines => [
    for (final r in rounds)
      for (final l in r.lines)
        if (l.openQuantity > 0) l,
  ];

  int get openCents => lines.fold(0, (s, l) => s + l.openCents);

  /// Das Pfand in [openCents].
  int get openDepositCents => lines.fold(0, (s, l) => s + l.openDepositCents);

  bool get hasOpen => lines.any((l) => l.openQuantity > 0);

  bool get hasRounds => lines.isNotEmpty;

  bool get isLocked => lockedByPaymentId != null;

  /// Ob [line] wartet: ihr Gang ist höher als der abgerufene und sie ist
  /// nicht ganz storniert. Ob sie bezahlt ist, spielt keine Rolle.
  bool isWaiting(OrderLine line) =>
      line.course > courseCalled && !line.isFullyCancelled;

  /// Die Gänge, in denen etwas wartet, aufsteigend, ohne Doppelte.
  List<int> get waitingCourses => ({
    for (final l in lines)
      if (isWaiting(l)) l.course,
  }.toList()..sort());

  /// Der niedrigste wartende Gang; null, wenn nichts wartet.
  int? get nextWaitingCourse {
    final w = waitingCourses;
    return w.isEmpty ? null : w.first;
  }

  bool get hasWaiting => lines.any(isWaiting);

  /// Ob die Bestellung zu Ende gehen darf: sie hat bestellte Zeilen, nichts
  /// ist offen, nichts wartet und unter "Neu" steht nichts. Das ist die
  /// Bedingung von `_closeIfDone` aus 1.13.0 plus "nichts wartet".
  bool get isDone => hasRounds && !hasOpen && !hasWaiting && draft.isEmpty;
}

/// Ein Eintrag im Protokoll einer Bestellung.
class OrderEvent {
  const OrderEvent({
    required this.orderId,
    required this.seq,
    required this.at,
    required this.businessDayId,
    required this.staffId,
    required this.staffName,
    required this.kind,
    required this.details,
  });

  final String orderId;
  final int seq;
  final DateTime at;
  final String businessDayId;
  final String staffId;
  final String staffName;
  final OrderEventKind kind;
  final Map<String, dynamic> details;
}

/// Ein Eintrag im Protokoll, wie der Bereich "Bons" ihn liest: [kind] ist
/// `null` bei einer Art, die diese Version nicht kennt (aus einer späteren
/// Version); [details] ist leer, wenn sie sich nicht lesen lassen.
class OrderLogEntry {
  const OrderLogEntry({
    required this.seq,
    required this.at,
    required this.staffName,
    required this.kind,
    required this.details,
  });

  final int seq;
  final DateTime at;
  final String staffName;
  final OrderEventKind? kind;
  final Map<String, dynamic> details;
}

/// Welche Stück gerade auf "Diese Rechnung" liegen. Unveränderlich.
class OrderSplit {
  OrderSplit(List<OrderLine> openLines)
    : _lines = {
        for (final l in openLines)
          if (l.openQuantity > 0) l.id: l,
      },
      _bill = const {};

  OrderSplit._(this._lines, this._bill);

  final Map<String, OrderLine> _lines;
  final Map<String, int> _bill;

  /// Ein Stück nach rechts; ist am Tisch nichts mehr, bleibt alles gleich.
  OrderSplit take(String lineId) {
    if (tableQuantity(lineId) <= 0) return this;
    return OrderSplit._(_lines, {..._bill, lineId: billQuantity(lineId) + 1});
  }

  /// Ein Stück zurück an den Tisch.
  OrderSplit giveBack(String lineId) {
    if (billQuantity(lineId) <= 0) return this;
    return OrderSplit._(_lines, {..._bill, lineId: billQuantity(lineId) - 1});
  }

  OrderSplit takeAll() => OrderSplit._(_lines, {
    for (final l in _lines.values) l.id: l.openQuantity,
  });

  int billQuantity(String lineId) => _bill[lineId] ?? 0;

  int tableQuantity(String lineId) =>
      (_lines[lineId]?.openQuantity ?? 0) - billQuantity(lineId);

  int get tableCents => _lines.values.fold(
    0,
    (s, l) => s + tableQuantity(l.id) * l.unitTotalCents,
  );

  int get billCents => _lines.values.fold(
    0,
    (s, l) => s + billQuantity(l.id) * l.unitTotalCents,
  );

  /// Ob nichts auf der Rechnung liegt.
  bool get isEmpty => units.isEmpty;

  /// Zeilenkennung → Stück auf der Rechnung; nur Zeilen mit Stück über 0.
  Map<String, int> get units => {
    for (final e in _bill.entries)
      if (e.value > 0) e.key: e.value,
  };
}
