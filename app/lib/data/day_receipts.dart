// Die Bons eines Geschäftstags, wie Tagesabschluss und Abrechnung je Person
// sie zählen: an einer Stelle, damit beide dieselben Bons nehmen.

import 'package:drift/drift.dart';

import '../domain/receipt.dart';
import 'database.dart';

/// Die Verkäufe und Storno-Bons des Tages [dayId] (Sonderbelege nicht), dazu
/// die Zahlungen und Zeilen je Bon-Id aller Bons des Tages.
Future<
  ({
    List<ReceiptRow> receipts,
    Map<String, List<PaymentRow>> payments,
    Map<String, List<ReceiptLineRow>> lines,
  })
>
loadDayReceipts(KassaDatabase db, String dayId) async {
  final receipts =
      await (db.select(db.receiptRows)
            ..where((t) => t.businessDayId.equals(dayId))
            ..where(
              (t) => t.kind.isIn([
                ReceiptKind.sale.name,
                ReceiptKind.voided.name,
              ]),
            ))
          .get();
  // Die Zahlungen je Bon: ein gemischter Bon hat eine bar und eine mit
  // Karte.
  final payments = <String, List<PaymentRow>>{};
  for (final j in await (db.select(db.paymentRows).join([
    innerJoin(
      db.receiptRows,
      db.receiptRows.id.equalsExp(db.paymentRows.receiptId),
    ),
  ])..where(db.receiptRows.businessDayId.equals(dayId))).get()) {
    final p = j.readTable(db.paymentRows);
    (payments[p.receiptId] ??= []).add(p);
  }
  final lines = <String, List<ReceiptLineRow>>{};
  for (final j in await (db.select(db.receiptLineRows).join([
    innerJoin(
      db.receiptRows,
      db.receiptRows.id.equalsExp(db.receiptLineRows.receiptId),
    ),
  ])..where(db.receiptRows.businessDayId.equals(dayId))).get()) {
    final l = j.readTable(db.receiptLineRows);
    (lines[l.receiptId] ??= []).add(l);
  }
  return (receipts: receipts, payments: payments, lines: lines);
}
