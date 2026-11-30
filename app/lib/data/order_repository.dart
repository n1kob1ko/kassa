// Offene Bestellungen (Stufe 2): Entwurf, Runde, Storno, Tischwechsel,
// Zwischenrechnung und Protokoll. Jede Änderung läuft in einer Transaktion;
// jeder Eintrag im Protokoll hat einen Kassentag und steht im selben Schritt
// in "noch zu senden".

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/clock.dart';
import '../domain/cart.dart';
import '../domain/catalog.dart';
import '../domain/day.dart';
import '../domain/order.dart';
import '../domain/order_line_snapshot.dart';
import '../domain/receipt.dart';
import '../domain/staff.dart';
import '../domain/station.dart';
import 'catalog_repository.dart';
import 'database.dart';
import 'day_repository.dart';
import 'kitchen_slip_repository.dart';
import 'order_totals.dart';
import 'station_settings.dart';

class TableTakenException implements Exception {
  const TableTakenException(this.number);

  final int number;

  @override
  String toString() =>
      'TableTakenException: Tisch $number hat schon eine offene Bestellung.';
}

class OrderLockedException implements Exception {
  const OrderLockedException();

  @override
  String toString() =>
      'OrderLockedException: Eine Kartenzahlung sperrt die Bestellung.';
}

class OrderClosedException implements Exception {
  const OrderClosedException();

  @override
  String toString() => 'OrderClosedException: Die Bestellung ist zu Ende.';
}

class QuantityNotOpenException implements Exception {
  const QuantityNotOpenException();

  @override
  String toString() =>
      'QuantityNotOpenException: So viel ist von der Zeile nicht offen.';
}

/// Ein Bon kann seine Stück an der Bestellung nicht als bezahlt vermerken:
/// so viel ist nicht mehr offen, die Bestellung ist zu Ende, oder eine andere
/// Zahlung sperrt sie. Der ganze Bon rollt mit zurück.
class OrderPaymentConflictException implements Exception {
  const OrderPaymentConflictException();

  @override
  String toString() =>
      'OrderPaymentConflictException: Die Stück sind nicht mehr offen.';
}

class NothingToOrderException implements Exception {
  const NothingToOrderException();

  @override
  String toString() => 'NothingToOrderException: Es gibt nichts zu bestellen.';
}

/// Eine Kachel der Übersicht "Tische".
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.kind,
    required this.number,
    required this.openedAt,
    required this.openedByName,
    required this.openCents,
    required this.hasDraft,
    required this.kitchenMissing,
    required this.interimCurrent,
    required this.locked,
    this.waitingCourse,
    this.ownerId = '',
    String? ownerName,
  }) : ownerName = ownerName ?? openedByName;

  final String id;
  final OrderKind kind;
  final int number;
  final DateTime openedAt;
  final String openedByName;
  final int openCents;

  /// Es liegen Zeilen darauf, die noch nicht bestellt sind.
  final bool hasDraft;

  /// Ein Zettel für die Küche wartet oder ist gescheitert.
  final bool kitchenMissing;
  final bool interimCurrent;

  /// Eine Kartenzahlung sperrt die Bestellung.
  final bool locked;

  /// Der niedrigste Gang, der an der Bestellung wartet; `null`, wenn nichts
  /// wartet.
  final int? waitingCourse;

  /// Stufe 4a: die zuständige Person. Ohne Wert im Konstruktor `''` und
  /// [openedByName].
  final String ownerId;
  final String ownerName;
}

const _uuid = Uuid();

class OrderRepository {
  OrderRepository(this._db, this._clock, this._days);

  final KassaDatabase _db;
  final Clock _clock;
  final DayRepository _days;
  late final CatalogRepository _catalog = CatalogRepository(_db);

  /// Die offenen Bestellungen: Tische nach Nummer, dann Theke nach Nummer.
  Stream<List<OrderSummary>> watchOpen() => _db
      .customSelect(
        'SELECT o.*, COALESCE((${OrderTotals.openCentsSql}), 0) '
        'AS open_cents, '
        'EXISTS (SELECT 1 FROM kitchen_slips s WHERE s.order_id = o.id '
        "AND s.state IN ('pending', 'failed')) AS kitchen_missing, "
        '(SELECT MIN(l.course) FROM order_lines l WHERE l.order_id = o.id '
        'AND l.course > o.course_called '
        'AND l.cancelled_quantity < l.ordered_quantity) AS waiting_course '
        "FROM orders o WHERE o.state = 'open' "
        "ORDER BY CASE o.kind WHEN 'table' THEN 0 ELSE 1 END, o.number, "
        'o.opened_at',
        readsFrom: {_db.orderRows, _db.orderLineRows, _db.kitchenSlipRows},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            _summaryOf(
              _db.orderRows.map(r.data),
              openCents: r.read<int>('open_cents'),
              kitchenMissing: r.read<bool>('kitchen_missing'),
              waitingCourse: r.read<int?>('waiting_course'),
            ),
        ],
      );

  /// Die Bestellung [orderId], neu bei jeder Änderung an ihr oder an der
  /// Speisekarte (der Entwurf folgt ihr); `null` ohne.
  Stream<Order?> watch(String orderId) => _db
      .customSelect(
        'SELECT id FROM orders WHERE id = ?',
        variables: [Variable.withString(orderId)],
        readsFrom: {
          _db.orderRows,
          _db.orderLineRows,
          _db.categoryRows,
          _db.itemRows,
          _db.modifierTemplateRows,
          _db.modifierGroupRows,
          _db.modifierOptionRows,
        },
      )
      .watch()
      .asyncMap((_) => find(orderId));

  Future<Order?> find(String orderId) async {
    final row = await _orderRow(orderId);
    if (row == null) return null;
    return (await _hydrate([row])).single;
  }

  Future<int> openCount() async {
    final r = await _db
        .customSelect(
          "SELECT COUNT(*) AS c FROM orders WHERE state = 'open'",
          readsFrom: {_db.orderRows},
        )
        .getSingle();
    return r.read<int>('c');
  }

  /// Wie viele offene Bestellungen eine wartende Zeile haben.
  Future<int> waitingOrderCount() async {
    final r = await _db
        .customSelect(
          'SELECT COUNT(*) AS c FROM orders o WHERE o.state = \'open\' '
          'AND EXISTS (SELECT 1 FROM order_lines l WHERE l.order_id = o.id '
          'AND l.course > o.course_called '
          'AND l.cancelled_quantity < l.ordered_quantity)',
          readsFrom: {_db.orderRows, _db.orderLineRows},
        )
        .getSingle();
    return r.read<int>('c');
  }

  /// Wie viele Bestellungen offen sind und ihr offener Betrag
  /// ([OrderTotals.open]).
  Future<({int count, int cents})> openTotals() => OrderTotals.open(_db);

  /// Die höchste Nummer eines Tischs mit offener Bestellung, 0 ohne.
  Future<int> highestOpenTable() async {
    final r = await _db
        .customSelect(
          'SELECT COALESCE(MAX(number), 0) AS n FROM orders '
          "WHERE kind = 'table' AND state = 'open'",
          readsFrom: {_db.orderRows},
        )
        .getSingle();
    return r.read<int>('n');
  }

  /// 1 + die höchste Nummer der Theke seit Beginn des Kassentags (offener
  /// Tag: sein Beginn; sonst das Ende des letzten Tages; sonst immer): aus
  /// den Bestellungen an der Theke, die seither geöffnet wurden, und aus den
  /// Einträgen `opened` und `reopened` an der Theke seither (so vergibt ein
  /// Tischwechsel die Nummer nicht neu). Trägt eine offene Bestellung an der
  /// Theke die Nummer, die nächste freie.
  Future<int> nextCounterNumber() async {
    final start =
        (await _days.openDay())?.openedAt ??
        (await _days.lastClosedDay())?.closedAt;
    final o = _db.orderRows;
    final highest = o.number.max();
    final query = _db.selectOnly(o)
      ..addColumns([highest])
      ..where(
        o.kind.equals(OrderKind.counter.wire) &
            (start == null
                ? const Constant(true)
                : o.openedAt.isBiggerOrEqualValue(start)),
      );
    var max = await query.map((r) => r.read(highest)).getSingle() ?? 0;
    final e = _db.orderEventRows;
    final logged =
        await (_db.select(e)..where(
              (t) =>
                  t.kind.isIn([
                    OrderEventKind.opened.wire,
                    OrderEventKind.reopened.wire,
                  ]) &
                  (start == null
                      ? const Constant(true)
                      : t.at.isBiggerOrEqualValue(start)),
            ))
            .get();
    for (final r in logged) {
      final d = jsonDecode(r.detailsJson);
      if (d is! Map || d['kind'] != OrderKind.counter.wire) continue;
      final n = d['number'];
      if (n is int && n > max) max = n;
    }
    final taken = {
      for (final r
          in await (_db.select(o)..where(
                (t) =>
                    t.kind.equals(OrderKind.counter.wire) &
                    t.state.equals(OrderState.open.wire),
              ))
              .get())
        r.number,
    };
    var n = max + 1;
    while (taken.contains(n)) {
      n++;
    }
    return n;
  }

  /// Schreibt den Entwurf. Fehlt die Bestellung und der Entwurf ist nicht
  /// leer, entsteht sie (ohne Eintrag im Protokoll). Ein leerer Entwurf an
  /// einer Bestellung ohne Zeilen löscht sie. Ein leerer Entwurf an einer
  /// Bestellung mit Zeilen, an der nichts mehr offen ist, beendet sie
  /// (Eintrag `closed`). An einer beendeten Bestellung ändert sich nichts.
  /// Sperrt eine Kartenzahlung die Bestellung, wirft ein anderer Entwurf als
  /// der gespeicherte [OrderLockedException] wie [placeRound]; derselbe Entwurf
  /// ändert nichts.
  Future<void> saveDraft({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
    required Staff staff,
  }) => _db.transaction(() async {
    final json = draft.isEmpty ? null : jsonEncode(draft.toJson());
    final row = await _orderRow(orderId);
    if (row == null) {
      if (json == null) return;
      await _insertOrder(orderId, kind, number, staff, draftJson: json);
      return;
    }
    if (row.state != OrderState.open.wire) return;
    if (row.lockedByPaymentId != null) {
      if (json == row.draftJson) return;
      throw const OrderLockedException();
    }
    if (json == null && !await _hasLines(orderId)) {
      await (_db.delete(
        _db.orderRows,
      )..where((t) => t.id.equals(orderId))).go();
      return;
    }
    await _updateOrder(orderId, OrderRowsCompanion(draftJson: Value(json)));
    if (json == null) await _closeIfDone(orderId, staff);
  });

  /// Speichert [lines] als neue Runde. Gibt es die Runde [roundId] schon
  /// (zweiter Tipp), wird nichts geschrieben und der Stand kommt zurück, ohne
  /// Zettel.
  Future<({Order order, int round, KitchenSlip? slip})> placeRound({
    required String orderId,
    required OrderKind kind,
    required int number,
    required String roundId,
    required Cart lines,
    required Staff staff,
    required bool kitchenOn,
    required Set<String> kitchenSkipCategories,
  }) => _placeRound(
    orderId: orderId,
    kind: kind,
    number: number,
    roundId: roundId,
    lines: lines,
    staff: staff,
    kitchenOn: kitchenOn,
    kitchenSkipCategories: kitchenSkipCategories,
    keepDraft: false,
  );

  /// Wie [placeRound], für eine Runde vom Handgerät (Stufe 4b-1): der
  /// Entwurf der Kassa an der Bestellung bleibt stehen.
  Future<({Order order, int round, KitchenSlip? slip})> placeRemoteRound({
    required String orderId,
    required OrderKind kind,
    required int number,
    required String roundId,
    required Cart lines,
    required Staff staff,
    required bool kitchenOn,
    required Set<String> kitchenSkipCategories,
  }) => _placeRound(
    orderId: orderId,
    kind: kind,
    number: number,
    roundId: roundId,
    lines: lines,
    staff: staff,
    kitchenOn: kitchenOn,
    kitchenSkipCategories: kitchenSkipCategories,
    keepDraft: true,
  );

  /// [placeRound] und [placeRemoteRound]; mit [keepDraft] bleibt der Entwurf
  /// der Bestellung stehen.
  Future<({Order order, int round, KitchenSlip? slip})> _placeRound({
    required String orderId,
    required OrderKind kind,
    required int number,
    required String roundId,
    required Cart lines,
    required Staff staff,
    required bool kitchenOn,
    required Set<String> kitchenSkipCategories,
    required bool keepDraft,
  }) => _db.transaction(() async {
    final extra = await _extraStations();
    final route = StationRouting(
      printing: _printing(kitchenOn, extra.keys),
      categoryStations: extra.categories,
      skipCategories: kitchenSkipCategories,
    );
    final existing =
        await (_db.select(_db.orderLineRows)
              ..where(
                (t) => t.orderId.equals(orderId) & t.roundId.equals(roundId),
              )
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) {
      return (order: (await find(orderId))!, round: existing.round, slip: null);
    }
    if (lines.isEmpty) throw const NothingToOrderException();
    for (final l in lines.lines) {
      if (l.isDepositReturn || l.isVoucherSale) {
        throw ArgumentError.value(
          l.item.id,
          'lines',
          'Pfand zurück und Gutscheine gibt es nur unter "Sofort kassieren"',
        );
      }
    }
    var row = await _orderRow(orderId);
    if (row != null) _requireChangeable(row);
    final day = await _days.openOrCreateDay();
    if (row == null) {
      await _insertOrder(orderId, kind, number, staff);
      row = (await _orderRow(orderId))!;
    }
    if (row.nextSeq == 1) {
      final rowKind = OrderKind.fromWire(row.kind);
      await _log(
        orderId,
        OrderEventKind.opened,
        {
          'kind': rowKind.wire,
          'number': row.number,
          'name': orderNameDe(rowKind, row.number),
        },
        staff,
        day,
      );
    }
    final roundNo = await _nextRound(orderId);
    final groupNames = await _groupNamesOf(lines);
    final now = _clock.now();
    final logged = <Map<String, Object?>>[];
    final stations = <String>{};
    final courseCalled = row.courseCalled;
    for (var i = 0; i < lines.lines.length; i++) {
      final l = lines.lines[i];
      final snapshot = l.frozen ?? l.snapshot(groupNames);
      final station = route.stationOf(
        snapshot.categoryId,
        reserved: isReservedItemId(snapshot.itemId),
      );
      final forKitchen = station != '';
      final course = l.course == 0 ? courseCalled : l.course;
      if (forKitchen) stations.add(station);
      final lineId = _uuid.v4();
      await _db
          .into(_db.orderLineRows)
          .insert(
            OrderLineRowsCompanion.insert(
              id: lineId,
              orderId: orderId,
              roundId: roundId,
              round: roundNo,
              position: i,
              itemId: snapshot.itemId,
              snapshotJson: jsonEncode(snapshot.toJson()),
              unitPriceCents: l.unitPriceCents,
              unitDepositCents: l.unitDepositCents,
              forKitchen: forKitchen,
              station: Value(station),
              course: Value(course),
              orderedQuantity: l.quantity,
              createdAt: now,
              staffId: staff.id,
              staffName: staff.name,
            ),
          );
      logged.add({
        'lineId': lineId,
        'itemId': snapshot.itemId,
        'name': snapshot.name,
        'quantity': l.quantity,
        'unitPriceCents': l.unitPriceCents,
        'unitDepositCents': l.unitDepositCents,
        'taxPercent': snapshot.taxRate.percent,
        'options': [for (final o in snapshot.options) o.name],
        'forKitchen': forKitchen,
        // Nur, was von der Vorgabe abweicht: so bleibt der Eintrag ohne
        // weitere Station und ohne Gänge wie in 1.13.0.
        if (station != (forKitchen ? kitchenStation : '')) 'station': station,
        if (course != 1) 'course': course,
      });
    }
    final seq = await _log(
      orderId,
      OrderEventKind.round,
      {
        'round': roundNo,
        'roundId': roundId,
        'lines': logged,
        if (courseCalled != 1) 'courseCalled': courseCalled,
      },
      staff,
      day,
    );
    final slip = await _addSlips(orderId, KitchenSlipKind.round, seq, stations);
    await _updateOrder(
      orderId,
      OrderRowsCompanion(
        draftJson: keepDraft ? const Value.absent() : const Value(null),
        interimCurrent: const Value(false),
      ),
    );
    return (order: (await find(orderId))!, round: roundNo, slip: slip);
  });

  /// Storniert [quantity] Stück der Zeile [lineId] (1 bis offen, sonst
  /// [QuantityNotOpenException]). Ist danach nichts offen und nichts unter
  /// "Neu" ([_closeIfDone]), ist die Bestellung zu Ende.
  Future<({Order order, KitchenSlip? slip})> cancel(
    String orderId, {
    required String lineId,
    required int quantity,
    required CancelReason reason,
    required Staff staff,
    required bool kitchenOn,
  }) => _db.transaction(() async {
    final row = await _requireOrder(orderId);
    _requireChangeable(row);
    final prints = await _printingNow(kitchenOn);
    final line =
        await (_db.select(_db.orderLineRows)
              ..where((t) => t.id.equals(lineId) & t.orderId.equals(orderId)))
            .getSingleOrNull();
    if (line == null || quantity < 1 || quantity > _openOf(line)) {
      throw const QuantityNotOpenException();
    }
    final day = await _days.openOrCreateDay();
    final seq = await _cancelLine(line, quantity, reason, staff, day);
    final slip = await _addSlips(orderId, KitchenSlipKind.cancel, seq, {
      if (line.station != '' && prints.contains(line.station)) line.station,
    });
    await _updateOrder(
      orderId,
      const OrderRowsCompanion(interimCurrent: Value(false)),
    );
    await _closeIfDone(orderId, staff, day: day);
    return (order: (await find(orderId))!, slip: slip);
  });

  /// Storniert jede offene Zeile (ein Eintrag je Zeile, ein gemeinsamer
  /// Zettel) und beendet die Bestellung, es sei denn, eine bezahlte Zeile
  /// wartet noch (dann bleibt sie offen bis zum Abruf); ein Entwurf geht dabei
  /// weg. Ohne offene Zeile: [QuantityNotOpenException].
  Future<({Order order, KitchenSlip? slip})> cancelAllOpen(
    String orderId, {
    required CancelReason reason,
    required Staff staff,
    required bool kitchenOn,
  }) => _db.transaction(() async {
    final row = await _requireOrder(orderId);
    _requireChangeable(row);
    final prints = await _printingNow(kitchenOn);
    final open = [
      for (final l
          in await (_db.select(_db.orderLineRows)
                ..where((t) => t.orderId.equals(orderId))
                ..orderBy([
                  (t) => OrderingTerm.asc(t.round),
                  (t) => OrderingTerm.asc(t.position),
                ]))
              .get())
        if (_openOf(l) > 0) l,
    ];
    if (open.isEmpty) throw const QuantityNotOpenException();
    final day = await _days.openOrCreateDay();
    int? firstSeq;
    final stations = <String>{};
    for (final l in open) {
      final seq = await _cancelLine(
        l,
        _openOf(l),
        reason,
        staff,
        day,
        all: true,
      );
      firstSeq ??= seq;
      if (l.station != '' && prints.contains(l.station)) {
        stations.add(l.station);
      }
    }
    final slip = await _addSlips(
      orderId,
      KitchenSlipKind.cancel,
      firstSeq!,
      stations,
    );
    await _updateOrder(
      orderId,
      const OrderRowsCompanion(
        draftJson: Value(null),
        interimCurrent: Value(false),
      ),
    );
    // Bezahlt Wartendes hält die Bestellung offen, bis es abgerufen ist.
    if (!await _hasWaiting(orderId)) await _close(orderId, staff, day);
    return (order: (await find(orderId))!, slip: slip);
  });

  /// Verschiebt die Bestellung an den freien Tisch [tableNumber] (auch von
  /// der Theke). Ohne Runde gibt es noch kein Protokoll: dann ändert sich nur
  /// der Platz.
  Future<({Order order, KitchenSlip? slip})> moveToTable(
    String orderId,
    int tableNumber, {
    required Staff staff,
    required bool kitchenOn,
  }) => _db.transaction(() async {
    final row = await _requireOrder(orderId);
    _requireChangeable(row);
    final prints = await _printingNow(kitchenOn);
    await _requireFreeTable(tableNumber);
    final from = OrderKind.fromWire(row.kind);
    KitchenSlip? slip;
    if (row.nextSeq > 1) {
      final day = await _days.openOrCreateDay();
      final seq = await _log(
        orderId,
        OrderEventKind.moved,
        {
          'fromKind': from.wire,
          'fromNumber': row.number,
          'toKind': OrderKind.table.wire,
          'toNumber': tableNumber,
          'fromName': orderNameDe(from, row.number),
          'toName': orderNameDe(OrderKind.table, tableNumber),
        },
        staff,
        day,
      );
      final used = {
        for (final l in await (_db.select(
          _db.orderLineRows,
        )..where((t) => t.orderId.equals(orderId))).get())
          if (l.station != '' && prints.contains(l.station)) l.station,
      };
      slip = await _addSlips(orderId, KitchenSlipKind.move, seq, used);
    }
    await _updateOrder(
      orderId,
      OrderRowsCompanion(
        kind: Value(OrderKind.table.wire),
        number: Value(tableNumber),
      ),
    );
    return (order: (await find(orderId))!, slip: slip);
  });

  /// Übergibt die offene Bestellung an [to]. Schreibt owner und, wenn die
  /// Bestellung schon Einträge hat (nextSeq > 1), den Eintrag `handed_over`
  /// {fromId, fromName, toId, toName} mit [by] als Person. Ist [to] schon
  /// zuständig: nichts. Wirft [OrderClosedException], [OrderLockedException]
  /// wie [moveToTable]. Kein Küchenbon. Ob [by] übergeben darf, prüft der
  /// Bildschirm (`canHandOver`).
  Future<Order> handOver(
    String orderId, {
    required Staff to,
    required Staff by,
  }) => _db.transaction(() async {
    final row = await _requireOrder(orderId);
    _requireChangeable(row);
    await _setOwner(row, to.id, to.name, by);
    return (await find(orderId))!;
  });

  /// Übergibt alle offenen, nicht gesperrten Bestellungen von [fromId] an
  /// [to], in einer Transaktion (je Bestellung ein Eintrag wie [handOver]).
  /// Ergebnis: die Ids der übergebenen (Tische nach Nummer, dann Theke) und
  /// die Zahl der ausgelassenen (gesperrten). Ist [fromId] schon [to]:
  /// nichts.
  Future<({List<String> handed, int skippedLocked})> handOverAll({
    required String fromId,
    required Staff to,
    required Staff by,
  }) => _db.transaction(() async {
    if (fromId == to.id) return (handed: const <String>[], skippedLocked: 0);
    final rows =
        await (_db.select(_db.orderRows)
              ..where(
                (t) =>
                    t.state.equals(OrderState.open.wire) &
                    coalesce([t.ownerId, t.openedById]).equals(fromId),
              )
              ..orderBy([
                (t) => OrderingTerm.asc(
                  t.kind.equals(OrderKind.table.wire).not(),
                ),
                (t) => OrderingTerm.asc(t.number),
                (t) => OrderingTerm.asc(t.openedAt),
              ]))
            .get();
    final handed = <String>[];
    var skipped = 0;
    for (final row in rows) {
      if (row.lockedByPaymentId != null) {
        skipped++;
        continue;
      }
      await _setOwner(row, to.id, to.name, by);
      handed.add(row.id);
    }
    return (handed: handed, skippedLocked: skipped);
  });

  /// "Rückgängig": gibt jede Bestellung aus [orderIds], die noch offen und
  /// nicht gesperrt ist und noch [ownerId] gehört (der Person, die sie
  /// bekommen hat), an die vorige Person ([backId], [backName]) zurück.
  /// Schreibt je Bestellung einen Eintrag `handed_over` in die andere
  /// Richtung (ohne Einträge an der Bestellung keinen, wie [handOver]).
  /// Ergebnis: wie viele zurückgegeben wurden. Wirft nie wegen einer
  /// Bestellung, die das nicht mehr erfüllt; die Person [backId] muss es
  /// nicht mehr geben.
  Future<int> handBack(
    List<String> orderIds, {
    required String ownerId,
    required String backId,
    required String backName,
    required Staff by,
  }) => _db.transaction(() async {
    var count = 0;
    for (final id in orderIds) {
      final row = await _orderRow(id);
      if (row == null ||
          row.state != OrderState.open.wire ||
          row.lockedByPaymentId != null ||
          (row.ownerId ?? row.openedById) != ownerId ||
          ownerId == backId) {
        continue;
      }
      await _setOwner(row, backId, backName, by);
      count++;
    }
    return count;
  });

  /// Ruft den niedrigsten wartenden Gang ab: Eintrag `course_called` mit den
  /// Mengen (bestellt minus storniert) der Zeilen dieses Gangs, der abgerufene
  /// Gang der Bestellung steigt, und je druckender Station mit solchen
  /// Zeilen entsteht ein Zettel `course`. Wartet nichts: [StateError]. Ist die
  /// Bestellung gesperrt oder zu Ende, wirft sie wie [cancel]. Danach geht
  /// eine ganz bezahlte Bestellung zu Ende ([_closeIfDone]). Im Ergebnis ist
  /// `slip` der erste Zettel (Küche zuerst), `null` ohne.
  Future<({Order order, int course, KitchenSlip? slip})> callCourse(
    String orderId, {
    required Staff staff,
    required bool kitchenOn,
  }) => _db.transaction(() async {
    final row = await _requireOrder(orderId);
    _requireChangeable(row);
    final printing = await _printingNow(kitchenOn);
    final order = (await find(orderId))!;
    final course = order.nextWaitingCourse;
    if (course == null) throw StateError('Nichts wartet');
    final called = [
      for (final l in order.lines)
        if (l.course == course && l.orderedQuantity - l.cancelledQuantity > 0)
          l,
    ];
    final day = await _days.openOrCreateDay();
    final seq = await _log(
      orderId,
      OrderEventKind.courseCalled,
      {
        'course': course,
        'lines': [
          for (final l in called)
            {
              'lineId': l.id,
              'quantity': l.orderedQuantity - l.cancelledQuantity,
            },
        ],
      },
      staff,
      day,
    );
    await _updateOrder(
      orderId,
      OrderRowsCompanion(courseCalled: Value(course)),
    );
    final slip = await _addSlips(orderId, KitchenSlipKind.course, seq, {
      for (final l in called)
        if (l.station != '' && printing.contains(l.station)) l.station,
    });
    await _closeIfDone(orderId, staff, day: day);
    return (order: (await find(orderId))!, course: course, slip: slip);
  });

  /// Vermerkt die gedruckte Zwischenrechnung mit der offenen Summe. Ohne
  /// Runde: [NothingToOrderException].
  Future<Order> recordInterim(String orderId, {required Staff staff}) =>
      _db.transaction(() async {
        final row = await _requireOrder(orderId);
        _requireChangeable(row);
        if (row.nextSeq == 1) throw const NothingToOrderException();
        final order = (await find(orderId))!;
        final day = await _days.openOrCreateDay();
        await _log(
          orderId,
          OrderEventKind.interimPrinted,
          {'totalCents': order.openCents},
          staff,
          day,
        );
        await _updateOrder(
          orderId,
          const OrderRowsCompanion(interimCurrent: Value(true)),
        );
        return (await find(orderId))!;
      });

  /// Prüft vor dem Bon, ob [applyPayment] die Stück von [cart] für die
  /// Zahlung [paymentId] (die Id des Bons) vermerken kann. Schreibt nichts.
  /// Wirft [OrderPaymentConflictException] in genau den Fällen von
  /// [applyPayment].
  Future<void> requirePayable({
    required Cart cart,
    required String paymentId,
  }) async {
    await _payable(cart, paymentId);
  }

  /// Sperrt die Bestellung von [cart] für die Kartenzahlung [paymentId] (die
  /// Id der offenen Zahlung und des späteren Bons). Ist sie zu Ende:
  /// [OrderClosedException]; sperrt sie schon eine Zahlung:
  /// [OrderLockedException]; sind die Stück von [cart] nicht mehr offen:
  /// [OrderPaymentConflictException]. Dann ist nichts geschrieben. Die Sperre
  /// ist kein Vorgang der Bestellung: kein Eintrag im Protokoll. Nur
  /// innerhalb der Transaktion aufrufen, die die offene Zahlung schreibt.
  Future<void> lockForPayment({
    required Cart cart,
    required String paymentId,
  }) => _db.transaction(() async {
    final ref = cart.order;
    if (ref == null) {
      throw ArgumentError.value(cart, 'cart', 'Der Bon hat keine Bestellung');
    }
    _requireChangeable(await _requireOrder(ref.orderId));
    await _payable(cart, paymentId);
    await _updateOrder(
      ref.orderId,
      OrderRowsCompanion(lockedByPaymentId: Value(paymentId)),
    );
  });

  /// Gibt die Bestellung frei, die die Zahlung [paymentId] sperrt (die
  /// Zahlung ist verworfen). Sperrt sie keine: nichts geschieht. Kein Eintrag
  /// im Protokoll.
  Future<void> unlockByPayment(String paymentId) =>
      (_db.update(_db.orderRows)
            ..where((t) => t.lockedByPaymentId.equals(paymentId)))
          .write(const OrderRowsCompanion(lockedByPaymentId: Value(null)));

  /// Die eine Stelle der Regeln für [requirePayable] und [applyPayment]: die
  /// Bestellung ist offen und nicht von einer anderen Zahlung als
  /// [paymentId] gesperrt, jede Zeile gibt es und so viele Stück sind offen.
  /// Gibt die Stück je Zeile und die Zeilen zurück.
  Future<
    ({
      String orderId,
      OrderRow row,
      Map<String, int> units,
      Map<String, OrderLineRow> lines,
    })
  >
  _payable(Cart cart, String paymentId) async {
    final ref = cart.order;
    if (ref == null) {
      throw ArgumentError.value(cart, 'cart', 'Der Bon hat keine Bestellung');
    }
    final orderId = ref.orderId;
    final row = await _requireOrder(orderId);
    final lock = row.lockedByPaymentId;
    if (row.state != OrderState.open.wire ||
        (lock != null && lock != paymentId)) {
      throw const OrderPaymentConflictException();
    }
    final units = <String, int>{};
    for (final l in cart.lines) {
      if (l.frozen == null) {
        throw ArgumentError.value(l.lineId, 'cart', 'Zeile nicht eingefroren');
      }
      units[l.lineId] = (units[l.lineId] ?? 0) + l.quantity;
    }
    final lines = await _linesById(orderId);
    for (final e in units.entries) {
      final line = lines[e.key];
      if (line == null || e.value < 1 || e.value > _openOf(line)) {
        throw const OrderPaymentConflictException();
      }
    }
    return (orderId: orderId, row: row, units: units, lines: lines);
  }

  /// Vermerkt die Stück von [cart] (aus `cart.order`) als bezahlt mit dem Bon
  /// [receipt]: je Zeile mehr bezahlt und eine Zeile in `order_payments`,
  /// dazu der Eintrag `paid`. Eine Sperre durch genau diese Zahlung geht weg.
  /// Ist danach nichts offen und nichts unter "Neu" ([_closeIfDone]), ist die
  /// Bestellung zu Ende (Eintrag `closed`). Nur innerhalb der Transaktion des
  /// Bons aufrufen.
  /// Ist ein Stück nicht mehr offen, die Bestellung zu Ende oder von einer
  /// anderen Zahlung gesperrt: [OrderPaymentConflictException].
  Future<void> applyPayment({
    required Receipt receipt,
    required Cart cart,
    required Staff staff,
  }) => _db.transaction(() async {
    // Zweite Sicherung: dieselbe Prüfung wie vor dem Bon.
    final (:orderId, :row, :units, :lines) = await _payable(cart, receipt.id);
    final lock = row.lockedByPaymentId;
    final day = await _days.openOrCreateDay();
    for (final e in units.entries) {
      final line = lines[e.key]!;
      await _setPaid(line, line.paidQuantity + e.value);
      await _db
          .into(_db.orderPaymentRows)
          .insert(
            OrderPaymentRowsCompanion.insert(
              receiptId: receipt.id,
              orderLineId: e.key,
              quantity: e.value,
              orderId: orderId,
            ),
          );
    }
    await _log(
      orderId,
      OrderEventKind.paid,
      {
        'receiptId': receipt.id,
        'receiptNumber': receipt.number,
        'totalCents': receipt.totalCents,
        'units': [
          for (final e in units.entries) {'lineId': e.key, 'quantity': e.value},
        ],
      },
      staff,
      day,
    );
    await _updateOrder(
      orderId,
      OrderRowsCompanion(
        interimCurrent: const Value(false),
        lockedByPaymentId: lock == null
            ? const Value.absent()
            : const Value(null),
      ),
    );
    await _closeIfDone(orderId, staff, day: day);
  });

  /// Nimmt die Zahlung des Bons [original] zurück, den [voidReceipt]
  /// storniert: je Zeile eine Zeile in `order_payments` mit Minus, weniger
  /// bezahlt, Eintrag `payment_voided`. War die Bestellung zu Ende, ist sie
  /// wieder offen (Eintrag `reopened`): an ihrem Tisch, wenn der frei ist,
  /// sonst an der Theke, mit ihrer alten Nummer der Theke, solange keine
  /// andere offene Bestellung an der Theke sie trägt, sonst mit
  /// [nextCounterNumber]. Nur innerhalb der Transaktion des Storno-Bons
  /// aufrufen. `null`, wenn [original] an keiner Bestellung etwas bezahlt hat.
  Future<({Order order, bool reopened})?> revertPayment({
    required Receipt original,
    required Receipt voidReceipt,
    required Staff staff,
  }) => _db.transaction(() async {
    final paid = await (_db.select(
      _db.orderPaymentRows,
    )..where((t) => t.receiptId.equals(original.id))).get();
    if (paid.isEmpty) return null;
    final orderId = paid.first.orderId;
    final row = await _requireOrder(orderId);
    final lines = await _linesById(orderId);
    paid.sort((a, b) {
      final x = lines[a.orderLineId]!, y = lines[b.orderLineId]!;
      final byRound = x.round.compareTo(y.round);
      return byRound != 0 ? byRound : x.position.compareTo(y.position);
    });
    final day = await _days.openOrCreateDay();
    for (final p in paid) {
      final line = lines[p.orderLineId]!;
      await _setPaid(line, line.paidQuantity - p.quantity);
      await _db
          .into(_db.orderPaymentRows)
          .insert(
            OrderPaymentRowsCompanion.insert(
              receiptId: voidReceipt.id,
              orderLineId: p.orderLineId,
              quantity: -p.quantity,
              orderId: orderId,
            ),
          );
    }
    await _log(
      orderId,
      OrderEventKind.paymentVoided,
      {
        'receiptId': original.id,
        'voidReceiptId': voidReceipt.id,
        'units': [
          for (final p in paid)
            {'lineId': p.orderLineId, 'quantity': p.quantity},
        ],
      },
      staff,
      day,
    );
    await _updateOrder(
      orderId,
      const OrderRowsCompanion(interimCurrent: Value(false)),
    );
    final reopened = row.state == OrderState.closed.wire;
    if (reopened) {
      final (kind, number) = await _reopenPlace(row);
      await _log(
        orderId,
        OrderEventKind.reopened,
        {
          'kind': kind.wire,
          'number': number,
          'name': orderNameDe(kind, number),
        },
        staff,
        day,
      );
      await _updateOrder(
        orderId,
        OrderRowsCompanion(
          state: Value(OrderState.open.wire),
          closedAt: const Value(null),
          kind: Value(kind.wire),
          number: Value(number),
        ),
      );
    }
    return (order: (await find(orderId))!, reopened: reopened);
  });

  /// Das Protokoll von [orderId], nach `seq`.
  Future<List<OrderEvent>> events(String orderId) async => [
    for (final r
        in await (_db.select(_db.orderEventRows)
              ..where((t) => t.orderId.equals(orderId))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get())
      _eventOf(r),
  ];

  /// Das Protokoll von [orderId] zum Lesen in "Bons", nach `seq`. Anders als
  /// [events] scheitert es nicht an einer Art aus einer späteren Version
  /// (dann ist `kind` leer) oder an unlesbaren Angaben (dann leer).
  Future<List<OrderLogEntry>> logOf(String orderId) async => [
    for (final r
        in await (_db.select(_db.orderEventRows)
              ..where((t) => t.orderId.equals(orderId))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get())
      OrderLogEntry(
        seq: r.seq,
        at: r.at,
        staffName: r.staffName,
        kind: OrderEventKind.values.where((k) => k.wire == r.kind).firstOrNull,
        details: switch (_tryDecode(r.detailsJson)) {
          final Map<String, dynamic> m => m,
          _ => const {},
        },
      ),
  ];

  static Object? _tryDecode(String json) {
    try {
      return jsonDecode(json);
    } on FormatException {
      return null;
    }
  }

  /// Wo die Stück des Bons [receiptId] nach seinem Storno wieder offen
  /// stehen ([revertPayment]): an der Bestellung, wo sie jetzt ist; ist sie
  /// zu Ende, nach derselben Regel wie beim Storno ([_reopenPlace]).
  /// [toCounter] sagt, dass sie dabei vom Tisch an die Theke kommt. `null`,
  /// wenn der Bon an keiner Bestellung etwas bezahlt hat. Nur lesen.
  Future<({OrderKind kind, int number, bool toCounter})?> placeAfterVoid(
    String receiptId,
  ) async {
    final paid =
        await (_db.select(_db.orderPaymentRows)
              ..where((t) => t.receiptId.equals(receiptId))
              ..limit(1))
            .getSingleOrNull();
    if (paid == null) return null;
    final row = await _requireOrder(paid.orderId);
    final kind = OrderKind.fromWire(row.kind);
    if (row.state == OrderState.open.wire) {
      return (kind: kind, number: row.number, toCounter: false);
    }
    final (to, number) = await _reopenPlace(row);
    return (
      kind: to,
      number: number,
      toCounter: kind == OrderKind.table && to == OrderKind.counter,
    );
  }

  /// Alle offenen Bestellungen und die mit einem Eintrag am offenen
  /// Kassentag, die zuletzt geöffnete zuerst.
  Future<List<Order>> forBons() async {
    final day = await _days.openDay();
    final o = _db.orderRows;
    final query = _db.select(o)
      ..where((t) {
        final open = t.state.equals(OrderState.open.wire);
        if (day == null) return open;
        return open |
            t.id.isInQuery(
              _db.selectOnly(_db.orderEventRows)
                ..addColumns([_db.orderEventRows.orderId])
                ..where(_db.orderEventRows.businessDayId.equals(day.id)),
            );
      })
      ..orderBy([(t) => OrderingTerm.desc(t.openedAt)]);
    return _hydrate(await query.get());
  }

  /// Stufe 4b-1: die offenen Bestellungen für die Handgeräte, Tische nach
  /// Nummer, dann Theke nach Nummer. Ohne den Entwurf der Kassa (er bleibt
  /// leer, die Speisekarte wird dafür nicht gelesen): eine Bestellung nur mit
  /// Entwurf steht ohne Zeilen darin.
  Future<List<Order>> openForHandhelds() async {
    final rows =
        await (_db.select(_db.orderRows)
              ..where((t) => t.state.equals(OrderState.open.wire))
              ..orderBy([
                (t) => OrderingTerm.desc(t.kind.equals(OrderKind.table.wire)),
                (t) => OrderingTerm.asc(t.number),
                (t) => OrderingTerm.asc(t.openedAt),
              ]))
            .get();
    return _hydrate([
      for (final r in rows) r.copyWith(draftJson: const Value(null)),
    ]);
  }

  /// Stück und Summe der Stornos vor der Rechnung am Kassentag
  /// [businessDayId] ([OrderTotals.cancelledOn]).
  Future<({int units, int cents})> cancelledOn(String businessDayId) =>
      OrderTotals.cancelledOn(_db, businessDayId);

  /// Wie [cancelledOn], über die Kassentage, die in [from, to) geöffnet
  /// wurden ([OrderTotals.cancelledBetween]).
  Future<({int units, int cents})> cancelledBetween(
    DateTime from,
    DateTime to,
  ) => OrderTotals.cancelledBetween(_db, from, to);

  // --- intern ---

  Future<OrderRow?> _orderRow(String orderId) => (_db.select(
    _db.orderRows,
  )..where((t) => t.id.equals(orderId))).getSingleOrNull();

  Future<OrderRow> _requireOrder(String orderId) async {
    final row = await _orderRow(orderId);
    if (row == null) throw StateError('Die Bestellung $orderId gibt es nicht.');
    return row;
  }

  void _requireChangeable(OrderRow row) {
    if (row.state != OrderState.open.wire) throw const OrderClosedException();
    if (row.lockedByPaymentId != null) throw const OrderLockedException();
  }

  /// Wirft [TableTakenException], wenn am Tisch [number] eine Bestellung
  /// offen ist.
  Future<void> _requireFreeTable(int number) async {
    if (await _isOpenAt(OrderKind.table, number)) {
      throw TableTakenException(number);
    }
  }

  /// Ob eine offene Bestellung der Art [kind] die Nummer [number] trägt.
  Future<bool> _isOpenAt(OrderKind kind, int number) async =>
      await (_db.select(_db.orderRows)
            ..where(
              (t) =>
                  t.kind.equals(kind.wire) &
                  t.state.equals(OrderState.open.wire) &
                  t.number.equals(number),
            )
            ..limit(1))
          .getSingleOrNull() !=
      null;

  /// Wo die beendete Bestellung [row] wieder aufgeht: an ihrem Tisch, wenn
  /// der frei ist; an der Theke mit ihrer Nummer, wenn keine offene
  /// Bestellung an der Theke sie trägt; sonst an der Theke mit
  /// [nextCounterNumber].
  Future<(OrderKind, int)> _reopenPlace(OrderRow row) async {
    final kind = OrderKind.fromWire(row.kind);
    if (!await _isOpenAt(kind, row.number)) return (kind, row.number);
    return (OrderKind.counter, await nextCounterNumber());
  }

  /// Die Zeilen von [orderId] nach Kennung.
  Future<Map<String, OrderLineRow>> _linesById(String orderId) async => {
    for (final l in await (_db.select(
      _db.orderLineRows,
    )..where((t) => t.orderId.equals(orderId))).get())
      l.id: l,
  };

  /// Setzt die bezahlte Menge von [line]. Nur diese Spalte: Schnappschuss,
  /// Preise und bestellte Menge schützt ein Trigger.
  Future<void> _setPaid(OrderLineRow line, int paidQuantity) =>
      (_db.update(_db.orderLineRows)..where((t) => t.id.equals(line.id))).write(
        OrderLineRowsCompanion(paidQuantity: Value(paidQuantity)),
      );

  Future<void> _insertOrder(
    String orderId,
    OrderKind kind,
    int number,
    Staff staff, {
    String? draftJson,
  }) async {
    if (kind == OrderKind.table) await _requireFreeTable(number);
    // Stufe 4b-1: Die Kassa nennt die Nummer der Theke schon bei "+ Theke"
    // und speichert erst beim ersten Tipp. Hat ein Handgerät die Nummer
    // inzwischen belegt, bekommt die neue Bestellung die nächste freie (der
    // Bon der Kassa folgt ihr wie nach einem Wechsel von außen).
    if (kind == OrderKind.counter && await _isOpenAt(kind, number)) {
      number = await nextCounterNumber();
    }
    await _db
        .into(_db.orderRows)
        .insert(
          OrderRowsCompanion.insert(
            id: orderId,
            kind: kind.wire,
            number: number,
            state: OrderState.open.wire,
            openedAt: _clock.now(),
            openedById: staff.id,
            openedByName: staff.name,
            draftJson: Value(draftJson),
            ownerId: Value(staff.id),
            ownerName: Value(staff.name),
          ),
        );
  }

  /// Macht [toId] ([toName]) zuständig für die offene Bestellung [row]. Mit
  /// Einträgen (nextSeq > 1) dazu der Eintrag `handed_over` mit [by] als
  /// Person. Ist [toId] schon zuständig: nichts. Nur innerhalb einer
  /// Transaktion; die Regeln (offen, nicht gesperrt) prüft der Aufrufer.
  Future<void> _setOwner(
    OrderRow row,
    String toId,
    String toName,
    Staff by,
  ) async {
    final fromId = row.ownerId ?? row.openedById;
    final fromName = row.ownerName ?? row.openedByName;
    if (fromId == toId) return;
    if (row.nextSeq > 1) {
      await _log(
        row.id,
        OrderEventKind.handedOver,
        {
          'fromId': fromId,
          'fromName': fromName,
          'toId': toId,
          'toName': toName,
        },
        by,
        await _days.openOrCreateDay(),
      );
    }
    await _updateOrder(
      row.id,
      OrderRowsCompanion(ownerId: Value(toId), ownerName: Value(toName)),
    );
  }

  Future<void> _updateOrder(String orderId, OrderRowsCompanion changes) =>
      (_db.update(
        _db.orderRows,
      )..where((t) => t.id.equals(orderId))).write(changes);

  Future<bool> _hasLines(String orderId) async =>
      await (_db.select(_db.orderLineRows)
            ..where((t) => t.orderId.equals(orderId))
            ..limit(1))
          .getSingleOrNull() !=
      null;

  Future<bool> _hasOpen(String orderId) async {
    final lines = await (_db.select(
      _db.orderLineRows,
    )..where((t) => t.orderId.equals(orderId))).get();
    return lines.any((l) => _openOf(l) > 0);
  }

  /// Ob eine Zeile wartet: ihr Gang ist höher als der abgerufene und sie ist
  /// nicht ganz storniert (wie [Order.isWaiting]).
  Future<bool> _hasWaiting(String orderId) async {
    final row = await _orderRow(orderId);
    if (row == null) return false;
    final lines = await (_db.select(
      _db.orderLineRows,
    )..where((t) => t.orderId.equals(orderId))).get();
    return lines.any(
      (l) =>
          l.course > row.courseCalled &&
          l.cancelledQuantity < l.orderedQuantity,
    );
  }

  /// Die weiteren Stationen und ihre Kategorien aus der Zeile der
  /// Einstellungen. Wirft nie: Unlesbares oder Fehlendes heißt keine.
  Future<({List<String> keys, Map<String, String> categories})>
  _extraStations() async {
    final row = await (_db.select(
      _db.settingsRows,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    if (row == null) {
      return (keys: const <String>[], categories: const <String, String>{});
    }
    final stations = decodeStations(row.stations);
    return (
      keys: [for (final s in stations) s.key],
      categories: cleanCategoryStations(
        decodeCategoryStations(row.categoryStations),
        stations,
      ),
    );
  }

  /// Die Küche, wenn [kitchenOn], und jede weitere Station.
  static Set<String> _printing(bool kitchenOn, Iterable<String> extraKeys) => {
    if (kitchenOn) kitchenStation,
    ...extraKeys,
  };

  Future<Set<String>> _printingNow(bool kitchenOn) async =>
      _printing(kitchenOn, (await _extraStations()).keys);

  static int _openOf(OrderLineRow l) =>
      l.orderedQuantity - l.cancelledQuantity - l.paidQuantity;

  /// Beendet die offene Bestellung [orderId], wenn sie bestellte Zeilen hat,
  /// nichts mehr offen ist und unter "Neu" nichts steht (Spec 5.5, 5.6). Ein
  /// Entwurf, der sich mit der Speisekarte von jetzt leer liest (Artikel
  /// gelöscht), zählt als leer und geht dabei weg. [day] ist der Kassentag
  /// für den Eintrag `closed`; ohne ihn öffnet sich der Tag erst, wenn die
  /// Bestellung wirklich zu Ende ist. Nur innerhalb einer Transaktion.
  Future<void> _closeIfDone(
    String orderId,
    Staff staff, {
    BusinessDay? day,
  }) async {
    final row = await _orderRow(orderId);
    if (row == null || row.state != OrderState.open.wire) return;
    if (!await _hasLines(orderId) || await _hasOpen(orderId)) return;
    if (await _hasWaiting(orderId)) return;
    final json = row.draftJson;
    if (json != null) {
      if (!_draftOf(json, await _catalog.current()).isEmpty) return;
      await _updateOrder(
        orderId,
        const OrderRowsCompanion(draftJson: Value(null)),
      );
    }
    await _close(orderId, staff, day ?? await _days.openOrCreateDay());
  }

  Future<int> _nextRound(String orderId) async {
    final highest = _db.orderLineRows.round.max();
    final query = _db.selectOnly(_db.orderLineRows)
      ..addColumns([highest])
      ..where(_db.orderLineRows.orderId.equals(orderId));
    return (await query.map((r) => r.read(highest)).getSingle() ?? 0) + 1;
  }

  /// Ein Eintrag im Protokoll mit der nächsten `seq`, dazu seine Zeile in
  /// "noch zu senden". Gibt die `seq` zurück.
  Future<int> _log(
    String orderId,
    OrderEventKind kind,
    Map<String, Object?> details,
    Staff staff,
    BusinessDay day,
  ) async {
    final seq = (await _orderRow(orderId))!.nextSeq;
    await _db
        .into(_db.orderEventRows)
        .insert(
          OrderEventRowsCompanion.insert(
            orderId: orderId,
            seq: seq,
            at: _clock.now(),
            businessDayId: day.id,
            staffId: staff.id,
            staffName: staff.name,
            kind: kind.wire,
            detailsJson: jsonEncode(details),
          ),
        );
    await _updateOrder(orderId, OrderRowsCompanion(nextSeq: Value(seq + 1)));
    await _db
        .into(_db.outboxRows)
        .insert(
          OutboxRowsCompanion.insert(kind: 'order_event', ref: '$orderId/$seq'),
          mode: InsertMode.insertOrIgnore,
        );
    return seq;
  }

  /// Storniert [quantity] Stück von [line] und schreibt den Eintrag.
  Future<int> _cancelLine(
    OrderLineRow line,
    int quantity,
    CancelReason reason,
    Staff staff,
    BusinessDay day, {
    bool all = false,
  }) async {
    // Nur die Mengen-Spalte: Schnappschuss, Preise und bestellte Menge
    // schützt ein Trigger.
    await (_db.update(
      _db.orderLineRows,
    )..where((t) => t.id.equals(line.id))).write(
      OrderLineRowsCompanion(
        cancelledQuantity: Value(line.cancelledQuantity + quantity),
      ),
    );
    return _log(
      line.orderId,
      OrderEventKind.lineCancelled,
      {
        'lineId': line.id,
        'name': _snapshotOf(line).name,
        'quantity': quantity,
        'reason': reason.wire,
        'cents': quantity * (line.unitPriceCents + line.unitDepositCents),
        // Gehört zu "alles Offene stornieren" (ein gemeinsamer Zettel).
        if (all) 'all': true,
      },
      staff,
      day,
    );
  }

  Future<void> _close(String orderId, Staff staff, BusinessDay day) async {
    await _log(orderId, OrderEventKind.closed, const {}, staff, day);
    await _updateOrder(
      orderId,
      OrderRowsCompanion(
        state: Value(OrderState.closed.wire),
        closedAt: Value(_clock.now()),
      ),
    );
  }

  /// Je Station in [stations] ein Zettel zum Eintrag [eventSeq]; die Küche
  /// zuerst. Gibt den ersten zurück, `null` ohne Station.
  Future<KitchenSlip?> _addSlips(
    String orderId,
    KitchenSlipKind kind,
    int eventSeq,
    Set<String> stations,
  ) async {
    KitchenSlip? first;
    for (final station in stations.toList()..sort(compareStations)) {
      final slip = await _addSlip(orderId, kind, eventSeq, station);
      first ??= slip;
    }
    return first;
  }

  Future<KitchenSlip> _addSlip(
    String orderId,
    KitchenSlipKind kind,
    int eventSeq,
    String station,
  ) async {
    final id = _uuid.v4();
    final now = _clock.now();
    await _db
        .into(_db.kitchenSlipRows)
        .insert(
          KitchenSlipRowsCompanion.insert(
            id: id,
            orderId: orderId,
            kind: kind.name,
            eventSeq: eventSeq,
            state: KitchenSlipState.pending.name,
            createdAt: now,
            updatedAt: now,
            station: Value(station),
          ),
        );
    return KitchenSlip(
      id: id,
      orderId: orderId,
      kind: kind,
      eventSeq: eventSeq,
      state: KitchenSlipState.pending,
      createdAt: now,
      station: station,
    );
  }

  /// Options-Id → Gruppenname aus dem Katalog der Datenbank.
  Future<Map<String, String>> _groupNamesOf(Cart cart) async {
    final ids = {
      for (final l in cart.lines)
        for (final o in l.options) o.id,
    };
    if (ids.isEmpty) return {};
    final query = _db.select(_db.modifierOptionRows).join([
      innerJoin(
        _db.modifierGroupRows,
        _db.modifierGroupRows.id.equalsExp(_db.modifierOptionRows.groupId),
      ),
    ])..where(_db.modifierOptionRows.id.isIn(ids));
    return {
      for (final r in await query.get())
        r.readTable(_db.modifierOptionRows).id: r
            .readTable(_db.modifierGroupRows)
            .name,
    };
  }

  static OrderLineSnapshot _snapshotOf(OrderLineRow r) {
    final s = OrderLineSnapshot.fromJson(jsonDecode(r.snapshotJson));
    if (s == null) {
      throw StateError('Der Schnappschuss der Zeile ${r.id} ist unlesbar.');
    }
    return s;
  }

  static OrderEvent _eventOf(OrderEventRow r) => OrderEvent(
    orderId: r.orderId,
    seq: r.seq,
    at: r.at,
    businessDayId: r.businessDayId,
    staffId: r.staffId,
    staffName: r.staffName,
    kind: OrderEventKind.fromWire(r.kind),
    details: jsonDecode(r.detailsJson) as Map<String, dynamic>,
  );

  static OrderSummary _summaryOf(
    OrderRow r, {
    required int openCents,
    required bool kitchenMissing,
    int? waitingCourse,
  }) => OrderSummary(
    id: r.id,
    kind: OrderKind.fromWire(r.kind),
    number: r.number,
    openedAt: r.openedAt,
    openedByName: r.openedByName,
    openCents: openCents,
    hasDraft: r.draftJson != null,
    kitchenMissing: kitchenMissing,
    interimCurrent: r.interimCurrent,
    locked: r.lockedByPaymentId != null,
    waitingCourse: waitingCourse,
    ownerId: r.ownerId ?? r.openedById,
    ownerName: r.ownerName ?? r.openedByName,
  );

  Future<List<Order>> _hydrate(List<OrderRow> rows) async {
    if (rows.isEmpty) return const [];
    final ids = [for (final r in rows) r.id];
    final lineRows =
        await (_db.select(_db.orderLineRows)
              ..where((t) => t.orderId.isIn(ids))
              ..orderBy([
                (t) => OrderingTerm.asc(t.round),
                (t) => OrderingTerm.asc(t.position),
              ]))
            .get();
    final linesOf = <String, List<OrderLine>>{};
    for (final l in lineRows) {
      (linesOf[l.orderId] ??= []).add(
        OrderLine(
          id: l.id,
          orderId: l.orderId,
          roundId: l.roundId,
          round: l.round,
          position: l.position,
          snapshot: _snapshotOf(l),
          unitPriceCents: l.unitPriceCents,
          unitDepositCents: l.unitDepositCents,
          forKitchen: l.forKitchen,
          station: l.station,
          course: l.course,
          orderedQuantity: l.orderedQuantity,
          cancelledQuantity: l.cancelledQuantity,
          paidQuantity: l.paidQuantity,
          createdAt: l.createdAt,
          staffId: l.staffId,
          staffName: l.staffName,
        ),
      );
    }
    final catalog = rows.any((r) => r.draftJson != null)
        ? await _catalog.current()
        : null;
    // Die Gründe der Stornos stehen nur im Protokoll.
    final reasonsOf = <String, Map<String, List<CancelReason>>>{};
    if (lineRows.any((l) => l.cancelledQuantity > 0)) {
      final cancelled =
          await (_db.select(_db.orderEventRows)
                ..where(
                  (t) =>
                      t.orderId.isIn(ids) &
                      t.kind.equals(OrderEventKind.lineCancelled.wire),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
              .get();
      for (final e in cancelled) {
        final d = jsonDecode(e.detailsJson);
        if (d is! Map) continue;
        final lineId = d['lineId'];
        final wire = d['reason'];
        if (lineId is! String || wire is! String) continue;
        final CancelReason reason;
        try {
          reason = CancelReason.fromWire(wire);
        } on FormatException {
          continue;
        }
        final list = (reasonsOf[e.orderId] ??= {})[lineId] ??= [];
        if (!list.contains(reason)) list.add(reason);
      }
    }
    return [
      for (final r in rows)
        Order(
          id: r.id,
          kind: OrderKind.fromWire(r.kind),
          number: r.number,
          state: OrderState.fromWire(r.state),
          openedAt: r.openedAt,
          openedById: r.openedById,
          openedByName: r.openedByName,
          closedAt: r.closedAt,
          lines: List.unmodifiable(linesOf[r.id] ?? const <OrderLine>[]),
          draft: _draftOf(r.draftJson, catalog),
          lockedByPaymentId: r.lockedByPaymentId,
          interimCurrent: r.interimCurrent,
          cancelReasons: {
            for (final MapEntry(:key, :value)
                in (reasonsOf[r.id] ?? const {}).entries)
              key: List.unmodifiable(value),
          },
          courseCalled: r.courseCalled,
          ownerId: r.ownerId ?? r.openedById,
          ownerName: r.ownerName ?? r.openedByName,
        ),
    ];
  }

  /// Der Entwurf folgt der Speisekarte wie der offene Bon von heute; was
  /// sich nicht lesen lässt, ist leer.
  static Cart _draftOf(String? json, Catalog? catalog) {
    if (json == null || catalog == null) return const Cart.empty();
    try {
      final raw = jsonDecode(json);
      if (raw is! Map<String, dynamic>) return const Cart.empty();
      return Cart.fromJson(raw, catalog);
    } on FormatException {
      return const Cart.empty();
    }
  }
}
