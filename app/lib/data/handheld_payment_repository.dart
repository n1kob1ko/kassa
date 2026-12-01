// Am Handgerät (Stufe 4b-2a): jede bar kassierte Zahlung, die das Handgerät
// an die Kassa geschickt hat, bis der Kellner sie mit "Fertig" bestätigt.
// Die Zeile steht, bevor der Auftrag hinausgeht: So übersteht die Frage nach
// der Antwort und die Zeile "bezahlt, Rückgeld" einen Neustart. Kein Betrag
// wird daraus gebucht; Bons schreibt nur die Kassa.

import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/order.dart';
import 'database.dart';

/// Wo eine Zahlung vom Handgerät steht.
enum HandheldPaymentState {
  /// Abgeschickt, die Antwort fehlt noch.
  sent,

  /// Die Kassa hat den Bon geschrieben.
  paid,

  /// Die Kassa hat nichts gebucht.
  notPaid,

  /// Alt (über sechs Stunden) und der Kassa unbekannt: Ob gebucht ist, weiß
  /// das Handgerät nicht; der Kellner sieht an der Kassa nach. Bis
  /// "Verstanden" ist nur diese Bestellung gesperrt, und nur für die Person,
  /// die kassiert hat. Das Handgerät fragt nicht mehr nach.
  check,
}

/// Eine Zahlung vom Handgerät.
class HandheldPaymentRecord {
  const HandheldPaymentRecord({
    required this.receiptId,
    required this.commandId,
    required this.orderId,
    required this.orderKind,
    required this.orderNumber,
    required this.units,
    required this.dueCents,
    required this.givenCents,
    required this.staffId,
    required this.sentAt,
    required this.state,
    this.answer,
  });

  /// Die Kennung des Bons, die das Handgerät vergibt.
  final String receiptId;

  /// Die Nummer des Auftrags.
  final String commandId;
  final String orderId;
  final String staffId;
  final OrderKind orderKind;
  final int orderNumber;
  final int dueCents;
  final int givenCents;

  /// Die bezahlten Stück je Zeile der Bestellung.
  final List<({String lineId, int quantity})> units;

  /// Wann "Bar abschließen" getippt wurde.
  final DateTime sentAt;
  final HandheldPaymentState state;

  /// Die Angaben der Kassa bei [HandheldPaymentState.paid].
  final Map<String, dynamic>? answer;
}

class HandheldPaymentRepository {
  HandheldPaymentRepository(this._db);

  final KassaDatabase _db;

  /// Alle Einträge, nach [HandheldPaymentRecord.sentAt] (bei gleicher Zeit
  /// nach der Kennung des Bons).
  Future<List<HandheldPaymentRecord>> all() async => [
    for (final r in await (_db.select(_db.handheldPaymentRows)..orderBy([
          (t) => OrderingTerm.asc(t.sentAt),
          (t) => OrderingTerm.asc(t.receiptId),
        ]))
        .get())
      _toRecord(r),
  ];

  /// Ein neuer Eintrag, abgeschickt und ohne Antwort. Ein [record] in einem
  /// anderen Stand oder mit Antwort: [ArgumentError], nichts ist
  /// geschrieben. Gibt es die Kennung des Bons schon, wirft der Aufruf, und
  /// der vorhandene Eintrag bleibt, wie er ist.
  Future<void> insert(HandheldPaymentRecord record) async {
    if (record.state != HandheldPaymentState.sent || record.answer != null) {
      throw ArgumentError.value(
        record.state,
        'record',
        'Ein neuer Eintrag ist abgeschickt und ohne Antwort',
      );
    }
    await _db
        .into(_db.handheldPaymentRows)
        .insert(
          HandheldPaymentRowsCompanion.insert(
            receiptId: record.receiptId,
            commandId: record.commandId,
            orderId: record.orderId,
            orderKind: record.orderKind.wire,
            orderNumber: record.orderNumber,
            unitsJson: jsonEncode([
              for (final u in record.units)
                {'lineId': u.lineId, 'quantity': u.quantity},
            ]),
            dueCents: record.dueCents,
            givenCents: record.givenCents,
            staffId: record.staffId,
            sentAt: record.sentAt,
            state: HandheldPaymentState.sent.name,
          ),
          mode: InsertMode.insert,
        );
  }

  /// Setzt den Stand des Eintrags [receiptId] und die Antwort (ohne
  /// [answer]: keine). Die Zeit des Abschickens bleibt.
  Future<void> setState(
    String receiptId,
    HandheldPaymentState state, {
    Map<String, dynamic>? answer,
  }) =>
      (_db.update(
        _db.handheldPaymentRows,
      )..where((t) => t.receiptId.equals(receiptId))).write(
        HandheldPaymentRowsCompanion(
          state: Value(state.name),
          answerJson: Value(answer == null ? null : jsonEncode(answer)),
        ),
      );

  /// Löscht den Eintrag ("Fertig"). Ohne Eintrag geschieht nichts.
  Future<void> remove(String receiptId) => (_db.delete(
    _db.handheldPaymentRows,
  )..where((t) => t.receiptId.equals(receiptId))).go();

  static HandheldPaymentRecord _toRecord(HandheldPaymentRow r) =>
      HandheldPaymentRecord(
        receiptId: r.receiptId,
        commandId: r.commandId,
        orderId: r.orderId,
        orderKind: OrderKind.fromWire(r.orderKind),
        orderNumber: r.orderNumber,
        units: [
          for (final u in jsonDecode(r.unitsJson) as List)
            (
              lineId: (u as Map)['lineId'] as String,
              quantity: u['quantity'] as int,
            ),
        ],
        dueCents: r.dueCents,
        givenCents: r.givenCents,
        staffId: r.staffId,
        sentAt: r.sentAt,
        state: HandheldPaymentState.values.byName(r.state),
        answer: r.answerJson == null
            ? null
            : jsonDecode(r.answerJson!) as Map<String, dynamic>,
      );
}
