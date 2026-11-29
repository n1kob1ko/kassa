// Zahlen der Bestellungen für Abschluss und Abrechnung: was offen ist und
// was vor der Rechnung storniert wurde. Braucht nur die Datenbank, damit
// [OrderRepository] und [DayRepository] dieselbe Abfrage nutzen (das
// [OrderRepository] braucht selbst das [DayRepository]).

import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/order.dart' show OrderEventKind;
import 'database.dart';

abstract final class OrderTotals {
  /// Der offene Betrag der Bestellung `o` (Stück mal Preis mit Pfand), als
  /// Unterabfrage; `NULL` ohne Zeile.
  static const openCentsSql =
      'SELECT SUM((l.ordered_quantity - l.cancelled_quantity - '
      'l.paid_quantity) * (l.unit_price_cents + l.unit_deposit_cents)) '
      'FROM order_lines l WHERE l.order_id = o.id';

  /// Wie viele Bestellungen offen sind und ihr offener Betrag.
  static Future<({int count, int cents})> open(KassaDatabase db) async {
    final r = await db
        .customSelect(
          'SELECT COUNT(*) AS c, COALESCE(SUM(($openCentsSql)), 0) AS cents '
          "FROM orders o WHERE o.state = 'open'",
          readsFrom: {db.orderRows, db.orderLineRows},
        )
        .getSingle();
    return (count: r.read<int>('c'), cents: r.read<int>('cents'));
  }

  /// Stück und Summe der Stornos vor der Rechnung am Kassentag
  /// [businessDayId] (nach dem Kassentag des Eintrags, nicht nach der Uhr).
  static Future<({int units, int cents})> cancelledOn(
    KassaDatabase db,
    String businessDayId,
  ) async {
    final rows =
        await (db.select(db.orderEventRows)..where(
              (t) =>
                  t.businessDayId.equals(businessDayId) &
                  t.kind.equals(OrderEventKind.lineCancelled.wire),
            ))
            .get();
    return _sum(rows);
  }

  /// Wie [cancelledOn], über die Kassentage, die in [from, to) geöffnet
  /// wurden.
  static Future<({int units, int cents})> cancelledBetween(
    KassaDatabase db,
    DateTime from,
    DateTime to,
  ) async {
    final e = db.orderEventRows;
    final d = db.businessDayRows;
    final query =
        db.select(e).join([innerJoin(d, d.id.equalsExp(e.businessDayId))])
          ..where(
            e.kind.equals(OrderEventKind.lineCancelled.wire) &
                d.openedAt.isBiggerOrEqualValue(from) &
                d.openedAt.isSmallerThanValue(to),
          );
    return _sum([for (final r in await query.get()) r.readTable(e)]);
  }

  static ({int units, int cents}) _sum(List<OrderEventRow> rows) {
    var units = 0;
    var cents = 0;
    for (final r in rows) {
      final d = jsonDecode(r.detailsJson) as Map<String, dynamic>;
      units += d['quantity'] as int;
      cents += d['cents'] as int;
    }
    return (units: units, cents: cents);
  }
}
