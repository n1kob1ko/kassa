// Stufe 4b-2a (Spec 5.3, "Kein Bon ohne Beleg"): die Bons, die Handgeräte
// bar kassiert haben und für die die Kassa noch keinen Beleg festgehalten
// hat (weder "gedruckt" noch "digital" in der Belegerteilung). Gelesen aus
// der Datenbank, also auch nach einem Neustart oder Absturz: Die gemerkte
// Antwort `ok` auf `payCash` entsteht mit dem Bon in einer Transaktion. Ob
// die Kassa den Beleg gerade selbst erteilt (Wache oder Druck läuft), weiß
// nur der Speicher (`remoteReceiptsBusyProvider`). Nichts hier druckt.

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/providers.dart';
import '../domain/order.dart';
import '../domain/receipt.dart' show ReceiptKind;
import 'command.dart';

/// Ein Bon vom Handgerät ohne festgehaltenen Beleg.
class HandheldReceiptGap {
  const HandheldReceiptGap({
    required this.receiptId,
    required this.number,
    this.orderKind,
    this.orderNumber,
  });

  final String receiptId;

  /// Die Nummer des Bons.
  final int number;

  /// Tisch oder Theke und ihre Nummer; null, wenn die Bestellung fehlt.
  final OrderKind? orderKind;
  final int? orderNumber;

  @override
  bool operator ==(Object other) =>
      other is HandheldReceiptGap &&
      other.receiptId == receiptId &&
      other.number == number &&
      other.orderKind == orderKind &&
      other.orderNumber == orderNumber;

  @override
  int get hashCode => Object.hash(receiptId, number, orderKind, orderNumber);
}

/// So viele Kennungen gehen höchstens in eine Abfrage `IN (…)`.
const _chunk = 500;

/// Die Bons vom Handgerät ohne Beleg, in der Reihenfolge ihrer Zahlung: je
/// gemerkte Antwort `ok` auf `payCash` ihr Bon (ein Verkauf), wenn es zu ihm
/// keinen Eintrag in der Belegerteilung gibt. Eine unlesbare Antwort zählt
/// nicht. Ohne Handgerät leer. Die gemerkten Antworten löscht der
/// Tagesabschluss nach zwei Geschäftstagen; ältere Bons stehen hier nicht.
Future<List<HandheldReceiptGap>> handheldReceiptGaps(KassaDatabase db) async =>
    _gaps(db, await _paidQuery(db).get());

/// Wie [handheldReceiptGaps], als Strom: neu bei jeder Änderung an den
/// gemerkten Antworten oder an der Belegerteilung. (Der Bon entsteht mit
/// seiner gemerkten Antwort in einer Transaktion; ein neuer Bon der Kassa
/// selbst fragt also nicht neu.)
Stream<List<HandheldReceiptGap>> watchHandheldReceiptGaps(KassaDatabase db) =>
    _paidQuery(db).watch().asyncMap((rows) => _gaps(db, rows));

Selectable<QueryRow> _paidQuery(KassaDatabase db) => db.customSelect(
  'SELECT answer_json FROM handheld_commands WHERE kind = ? '
  'ORDER BY at, id',
  variables: [Variable.withString(PayCash.wireKind)],
  readsFrom: {db.handheldCommandRows, db.receiptDeliveryRows},
);

Future<List<HandheldReceiptGap>> _gaps(
  KassaDatabase db,
  List<QueryRow> rows,
) async {
  final ids = <String>[];
  final seen = <String>{};
  for (final row in rows) {
    try {
      final answer = RemoteAnswer.fromJson(
        jsonDecode(row.read<String>('answer_json')) as Map<String, dynamic>,
      );
      final id = answer.data['receiptId'];
      if (answer.ok && id is String && seen.add(id)) ids.add(id);
    } on Object {
      // Unlesbar: zählt nicht.
    }
  }
  if (ids.isEmpty) return const [];
  final delivered = <String>{};
  final receipts = <String, ReceiptRow>{};
  for (var i = 0; i < ids.length; i += _chunk) {
    final part = ids.sublist(i, (i + _chunk).clamp(0, ids.length));
    for (final d in await (db.select(
      db.receiptDeliveryRows,
    )..where((t) => t.receiptId.isIn(part))).get()) {
      delivered.add(d.receiptId);
    }
    for (final r in await (db.select(
      db.receiptRows,
    )..where((t) => t.id.isIn(part))).get()) {
      receipts[r.id] = r;
    }
  }
  final open = [
    for (final id in ids)
      if (!delivered.contains(id) && receipts[id]?.kind == ReceiptKind.sale.name)
        receipts[id]!,
  ];
  if (open.isEmpty) return const [];
  final orderIds = {
    for (final r in open)
      if (r.orderId != null) r.orderId!,
  }.toList();
  final orders = <String, OrderRow>{};
  for (var i = 0; i < orderIds.length; i += _chunk) {
    final part = orderIds.sublist(i, (i + _chunk).clamp(0, orderIds.length));
    for (final o in await (db.select(
      db.orderRows,
    )..where((t) => t.id.isIn(part))).get()) {
      orders[o.id] = o;
    }
  }
  return [
    for (final r in open)
      HandheldReceiptGap(
        receiptId: r.id,
        number: r.number,
        orderKind: switch (orders[r.orderId]) {
          final o? => OrderKind.fromWire(o.kind),
          null => null,
        },
        orderNumber: orders[r.orderId]?.number,
      ),
  ];
}

/// [watchHandheldReceiptGaps] auf der Datenbank der App.
final handheldReceiptGapsProvider = StreamProvider<List<HandheldReceiptGap>>(
  (ref) => watchHandheldReceiptGaps(ref.watch(databaseProvider)),
);
