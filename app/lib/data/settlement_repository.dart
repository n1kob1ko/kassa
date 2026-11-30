// Abrechnung je Person für den offenen Geschäftstag (Stufe 4a, Spec 5.5).
// Liest nur: Bons, Zahlungen und offene Bestellungen. Gerechnet wird mit
// [ReceiptTally] wie im Tagesabschluss, je Person einmal.

import '../domain/receipt.dart';
import '../domain/staff_settlement.dart';
import 'database.dart';
import 'day_receipts.dart';
import 'order_totals.dart';
import 'receipt_tally.dart';

class SettlementRepository {
  SettlementRepository(this._db);

  final KassaDatabase _db;

  /// Alle Personen mit Bons, Trinkgeld oder offenen Bestellungen im offenen
  /// Geschäftstag, nach Name. Kein offener Tag: leer.
  Future<List<StaffSettlement>> today() async {
    final day = await (_db.select(
      _db.businessDayRows,
    )..where((t) => t.closedAt.isNull())).getSingleOrNull();
    if (day == null) return const [];
    return _settle(day.id);
  }

  /// Die Abrechnung einer Person; ohne Bons eine mit lauter Nullen und
  /// [name]. Ohne offenen Tag (nach dem Abschluss) stehen nur die offenen
  /// Bestellungen der Person darin, alles Geld ist 0.
  Future<StaffSettlement> of(String staffId, {required String name}) async {
    for (final s in await today()) {
      if (s.staffId == staffId) return s;
    }
    final hasOpenDay = await (_db.select(
      _db.businessDayRows,
    )..where((t) => t.closedAt.isNull())).getSingleOrNull();
    final o = hasOpenDay == null ? (await _openByOwner())[staffId] : null;
    return StaffSettlement(
      staffId: staffId,
      staffName: name,
      openCount: o?.count ?? 0,
      openCents: o?.cents ?? 0,
    );
  }

  /// Die offenen Bestellungen nach der zuständigen Person.
  Future<Map<String, ({int count, int cents, String name})>>
  _openByOwner() async {
    final open = <String, ({int count, int cents, String name})>{};
    for (final row in await _db
        .customSelect(
          'SELECT COALESCE(o.owner_id, o.opened_by_id) AS owner_id, '
          'COALESCE(o.owner_name, o.opened_by_name) AS owner_name, '
          'COALESCE((${OrderTotals.openCentsSql}), 0) AS open_cents '
          "FROM orders o WHERE o.state = 'open' ORDER BY o.opened_at, o.id",
          readsFrom: {_db.orderRows, _db.orderLineRows},
        )
        .get()) {
      final id = row.read<String>('owner_id');
      final old = open[id];
      open[id] = (
        count: (old?.count ?? 0) + 1,
        cents: (old?.cents ?? 0) + row.read<int>('open_cents'),
        name: row.read<String>('owner_name'),
      );
    }
    return open;
  }

  Future<List<StaffSettlement>> _settle(String dayId) async {
    // Dieselben Bons wie im Tagesabschluss.
    final loaded = await loadDayReceipts(_db, dayId);
    final receipts = loaded.receipts;
    final payments = loaded.payments;
    final lines = loaded.lines;

    // Die Bons, auf die ein Storno zeigt, auch von früheren Tagen.
    final originalIds = {
      for (final r in receipts)
        if (r.kind == ReceiptKind.voided.name && r.voidsReceiptId != null)
          r.voidsReceiptId!,
    };
    final originals = {
      for (final r
          in originalIds.isEmpty
              ? const <ReceiptRow>[]
              : await (_db.select(
                  _db.receiptRows,
                )..where((t) => t.id.isIn(originalIds))).get())
        r.id: r,
    };

    final day = ReceiptTally();
    final tallies = <String, ReceiptTally>{};
    final names = <String, _Name>{};
    for (final r in receipts) {
      final ps = payments[r.id] ?? const <PaymentRow>[];
      final ls = lines[r.id] ?? const <ReceiptLineRow>[];
      day.add(r, ps, ls);
      // Ein Storno zählt bei der Person des alten Bons.
      final owner = r.kind == ReceiptKind.voided.name
          ? originals[r.voidsReceiptId] ?? r
          : r;
      (tallies[owner.staffId] ??= ReceiptTally()).add(r, ps, ls);
      final old = names[owner.staffId];
      if (old == null ||
          r.createdAt.isAfter(old.at) ||
          (r.createdAt == old.at && r.id.compareTo(old.receiptId) > 0)) {
        names[owner.staffId] = _Name(owner.staffName, r.createdAt, r.id);
      }
    }
    final tips = {for (final t in day.tipsByStaff) t.staffId: t};

    final open = await _openByOwner();

    final ids = {...tallies.keys, ...tips.keys, ...open.keys};
    final result = [
      for (final id in ids)
        () {
          final t = tallies[id];
          final o = open[id];
          return StaffSettlement(
            staffId: id,
            staffName: names[id]?.name ?? o?.name ?? tips[id]!.staffName,
            receiptCount: t?.count ?? 0,
            cashCents: t?.cashCents ?? 0,
            cardCents: t?.cardCents ?? 0,
            voucherCents: t?.voucherPaidCents ?? 0,
            cardTipCents: tips[id]?.cents ?? 0,
            voidCount: t?.voidCount ?? 0,
            voidedCents: t?.voidedCents ?? 0,
            openCount: o?.count ?? 0,
            openCents: o?.cents ?? 0,
          );
        }(),
    ];
    return result..sort((a, b) {
      final n = a.staffName.compareTo(b.staffName);
      return n != 0 ? n : a.staffId.compareTo(b.staffId);
    });
  }
}

/// Der Name am spätesten Bon einer Person.
class _Name {
  const _Name(this.name, this.at, this.receiptId);

  final String name;
  final DateTime at;
  final String receiptId;
}
