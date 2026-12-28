// Geschäftstag, Bargeld-Bewegungen und Tagesabschluss.

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/clock.dart';
import '../domain/catalog.dart';
import '../domain/day.dart';
import '../domain/pricing.dart';
import '../domain/staff.dart';
import 'database.dart';
import 'day_receipts.dart';
import 'order_totals.dart';
import 'receipt_tally.dart';

class NoOpenDayException implements Exception {
  const NoOpenDayException();

  @override
  String toString() => 'NoOpenDayException: Es gibt keinen offenen Tag.';
}

class LeftInDrawerTooHighException implements Exception {
  const LeftInDrawerTooHighException();

  @override
  String toString() =>
      'LeftInDrawerTooHighException: In der Lade bleibt mehr, als gezählt wurde.';
}

class InvalidAmountException implements Exception {
  const InvalidAmountException();

  @override
  String toString() => 'InvalidAmountException: Der Betrag ist ungültig.';
}

class DayRepository {
  DayRepository(this._db, this._clock);

  final KassaDatabase _db;
  final Clock _clock;

  Future<BusinessDay?> openDay() async {
    final row = await (_db.select(
      _db.businessDayRows,
    )..where((t) => t.closedAt.isNull())).getSingleOrNull();
    return row == null ? null : _toDay(row);
  }

  /// Der offene Tag als Strom: er meldet auch, wenn ein Tag neu beginnt
  /// (zum Beispiel mit dem ersten Verkauf) oder abgeschlossen wird.
  Stream<BusinessDay?> watchOpenDay() =>
      (_db.select(_db.businessDayRows)..where((t) => t.closedAt.isNull()))
          .watchSingleOrNull()
          .map((r) => r == null ? null : _toDay(r));

  Future<BusinessDay?> lastClosedDay() async {
    final row =
        await (_db.select(_db.businessDayRows)
              ..where((t) => t.closedAt.isNotNull())
              ..orderBy([(t) => OrderingTerm.desc(t.closedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toDay(row);
  }

  /// Der offene Tag, sonst ein neuer. Sein Wechselgeld ist, was der letzte
  /// abgeschlossene Tag in der Lade gelassen hat, oder `null` am ersten Tag.
  /// Die einzige Stelle, die einen Tag öffnet.
  Future<BusinessDay> openOrCreateDay() {
    return _db.transaction(() async {
      final open = await openDay();
      if (open != null) return open;
      final last = await lastClosedDay();
      final row = BusinessDayRowsCompanion.insert(
        id: const Uuid().v4(),
        openedAt: _clock.now(),
        openingFloatCents: Value(last?.leftInDrawerCents),
      );
      await _db.into(_db.businessDayRows).insert(row);
      return (await openDay())!;
    });
  }

  /// Wahr, wenn der offene Tag noch kein Wechselgeld hat, und beim allerersten
  /// Start, wenn es noch gar keinen Tag gibt.
  Future<bool> needsOpeningFloat() async {
    final open = await openDay();
    if (open != null) return open.openingFloatCents == null;
    return await lastClosedDay() == null;
  }

  /// Nur am ersten Tag, solange es keinen abgeschlossenen Tag gibt (sonst
  /// [StateError]). Öffnet bei Bedarf den Tag.
  Future<void> setOpeningFloat(int cents) {
    if (cents < 0) throw const InvalidAmountException();
    return _db.transaction(() async {
      if (await lastClosedDay() != null) {
        throw StateError(
          'Das Wechselgeld ergibt sich aus dem letzten Abschluss.',
        );
      }
      final day = await openOrCreateDay();
      await (_db.update(_db.businessDayRows)..where((t) => t.id.equals(day.id)))
          .write(BusinessDayRowsCompanion(openingFloatCents: Value(cents)));
    });
  }

  Future<void> addMovement({
    required CashMovementKind kind,
    required int amountCents,
    required CashReason reason,
    required Staff staff,
  }) {
    if (amountCents <= 0) throw const InvalidAmountException();
    return _db.transaction(() async {
      final day = await openOrCreateDay();
      await _db
          .into(_db.cashMovementRows)
          .insert(
            CashMovementRowsCompanion.insert(
              id: const Uuid().v4(),
              businessDayId: day.id,
              kind: kind.name,
              amountCents: amountCents,
              reason: reason.name,
              createdAt: _clock.now(),
              staffId: staff.id,
              staffName: staff.name,
            ),
          );
    });
  }

  /// Zusammenfassung des offenen Tages, `null` ohne offenen Tag.
  Future<DaySummary?> summary() async {
    final day = await openDay();
    if (day == null) return null;
    return _summarize(day);
  }

  /// Zusammenfassung des zuletzt abgeschlossenen Tages, `null` ohne einen.
  Future<DaySummary?> lastClosedSummary() async {
    final day = await lastClosedDay();
    if (day == null) return null;
    return _summarize(day);
  }

  /// Die abgeschlossenen Tage, der zuletzt abgeschlossene zuerst, höchstens
  /// [limit] (für "Frühere Tage").
  Future<List<BusinessDay>> closedDays({required int limit}) async {
    final rows =
        await (_db.select(_db.businessDayRows)
              ..where((t) => t.closedAt.isNotNull())
              ..orderBy([
                (t) => OrderingTerm.desc(t.closedAt),
                (t) => OrderingTerm.desc(t.openedAt),
              ])
              ..limit(limit))
            .get();
    return [for (final r in rows) _toDay(r)];
  }

  /// Zusammenfassung des abgeschlossenen Tages [dayId], wie sie der Bericht
  /// beim Abschluss druckte; `null`, wenn es ihn nicht gibt oder er noch
  /// offen ist.
  Future<DaySummary?> closedSummary(String dayId) async {
    final row = await (_db.select(
      _db.businessDayRows,
    )..where((t) => t.id.equals(dayId))).getSingleOrNull();
    if (row == null || row.closedAt == null) return null;
    return _summarize(_toDay(row));
  }

  /// Schließt den offenen Tag. Das Soll ist das der Zusammenfassung.
  Future<BusinessDay> close({
    required int countedCents,
    required int leftInDrawerCents,
    required Staff staff,
  }) {
    return _db.transaction(() async {
      final day = await openDay();
      if (day == null) throw const NoOpenDayException();
      if (countedCents < 0 || leftInDrawerCents < 0) {
        throw const InvalidAmountException();
      }
      if (leftInDrawerCents > countedCents) {
        throw const LeftInDrawerTooHighException();
      }
      // Stufe 4b-1: die Antworten an die Handgeräte von vor dem Beginn des
      // vorigen Geschäftstags gehen weg (ohne vorigen Tag: nichts).
      final previous = await lastClosedDay();
      if (previous != null) {
        await (_db.delete(_db.handheldCommandRows)
              ..where((t) => t.at.isSmallerThanValue(previous.openedAt)))
            .go();
      }
      final expected = (await _summarize(day)).expectedCashCents;
      // Die offenen Bestellungen bleiben offen; der Tag hält fest, wie viele
      // es beim Abschließen waren, damit sein Ausdruck später gleich bleibt.
      final open = await OrderTotals.open(_db);
      await (_db.update(
        _db.businessDayRows,
      )..where((t) => t.id.equals(day.id))).write(
        BusinessDayRowsCompanion(
          closedAt: Value(_clock.now()),
          countedCents: Value(countedCents),
          leftInDrawerCents: Value(leftInDrawerCents),
          expectedCents: Value(expected),
          differenceCents: Value(countedCents - expected),
          closedByName: Value(staff.name),
          openOrderCount: Value(open.count),
          openOrderCents: Value(open.cents),
        ),
      );
      // Was heute ausverkauft war, ist morgen wieder da (Stufe 3a).
      await _db.delete(_db.soldOutItemRows).go();
      final row = await (_db.select(
        _db.businessDayRows,
      )..where((t) => t.id.equals(day.id))).getSingle();
      return _toDay(row);
    });
  }

  /// Wahr, wenn der offene Tag an einem früheren Kalendertag begann als heute.
  Future<bool> hasForgottenClose() async =>
      isForgottenClose(await openDay(), _clock.now());

  Future<DaySummary> _summarize(BusinessDay day) async {
    // Nur Verkäufe und Storno-Bons zählen, Sonderbelege nicht.
    final loaded = await loadDayReceipts(_db, day.id);
    final receipts = loaded.receipts;
    final payments = loaded.payments;
    final linesOf = loaded.lines;

    final tally = ReceiptTally();
    for (final r in receipts) {
      tally.add(
        r,
        payments[r.id] ?? const <PaymentRow>[],
        linesOf[r.id] ?? const <ReceiptLineRow>[],
      );
    }
    final gross = sumByRate([
      for (final l in linesOf.values.expand((ls) => ls))
        {
          TaxRate.normal: l.gross20Cents,
          TaxRate.reduced1: l.gross10Cents,
          TaxRate.reduced2: l.gross13Cents,
          TaxRate.zero: l.gross0Cents,
          TaxRate.special: l.gross19Cents,
        },
    ]);

    final movementRows =
        await (_db.select(_db.cashMovementRows)
              ..where((t) => t.businessDayId.equals(day.id))
              ..orderBy([
                (t) => OrderingTerm.asc(t.createdAt),
                (t) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
              ]))
            .get();
    final movements = [
      for (final m in movementRows)
        CashMovement(
          id: m.id,
          kind: CashMovementKind.values.byName(m.kind),
          amountCents: m.amountCents,
          reason: CashReason.values.byName(m.reason),
          createdAt: m.createdAt,
          staffName: m.staffName,
        ),
    ];
    int sumOf(CashMovementKind k) => movements
        .where((m) => m.kind == k)
        .fold(0, (s, m) => s + m.amountCents);
    final cashIn = sumOf(CashMovementKind.deposit);
    final cashOut = sumOf(CashMovementKind.withdrawal);
    final float = day.openingFloatCents ?? 0;
    final openOrders = day.isOpen
        ? await OrderTotals.open(_db)
        : await _openOrdersAtClose(day.id);
    final cancelled = await OrderTotals.cancelledOn(_db, day.id);
    return DaySummary(
      day: day,
      receiptCount: tally.count,
      cashReceiptCount: tally.cashCount,
      cardReceiptCount: tally.cardCount,
      voidCount: tally.voidCount,
      voidedCents: tally.voidedCents,
      revenueCents: tally.revenueCents,
      cashRevenueCents: tally.cashCents,
      cardRevenueCents: tally.cardCents,
      depositCents: tally.depositCents,
      taxLines: taxBreakdown(gross),
      openingFloatCents: float,
      cashInCents: cashIn,
      cashOutCents: cashOut,
      expectedCashCents: float + tally.cashCents + cashIn - cashOut,
      movements: movements,
      firstNumber: tally.firstNumber,
      lastNumber: tally.lastNumber,
      discountCount: tally.discountCount,
      discountCents: tally.discountCents,
      cardTipCents: tally.cardTipCents,
      tipsByStaff: tally.tipsByStaff,
      voucherPaidCents: tally.voucherPaidCents,
      voucherSoldCount: tally.voucherSoldCount,
      voucherSoldCents: tally.voucherSoldCents,
      depositReturnCount: tally.depositReturnCount,
      depositReturnCents: tally.depositReturnCents,
      openOrderCount: openOrders.count,
      openOrderCents: openOrders.cents,
      cancelledBeforeUnits: cancelled.units,
      cancelledBeforeCents: cancelled.cents,
    );
  }

  /// Was [close] festgehalten hat; ein Tag aus der Zeit vor den Bestellungen
  /// hat nichts und zählt 0.
  Future<({int count, int cents})> _openOrdersAtClose(String dayId) async {
    final row = await (_db.select(
      _db.businessDayRows,
    )..where((t) => t.id.equals(dayId))).getSingle();
    return (count: row.openOrderCount ?? 0, cents: row.openOrderCents ?? 0);
  }

  BusinessDay _toDay(BusinessDayRow r) => BusinessDay(
    id: r.id,
    openedAt: r.openedAt,
    closedAt: r.closedAt,
    openingFloatCents: r.openingFloatCents,
    countedCents: r.countedCents,
    leftInDrawerCents: r.leftInDrawerCents,
    expectedCents: r.expectedCents,
    differenceCents: r.differenceCents,
    closedByName: r.closedByName,
  );
}
