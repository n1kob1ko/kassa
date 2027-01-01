// Lager der Imbisskasse (1.23.0): Waren, Rezepte und Bewegungen am Tablet.
// Nichts davon geht an den Server. Siehe
// docs/superpowers/specs/2027-01-01-imbiss-gastro-lager-design.md.

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/clock.dart';
import '../domain/cart.dart';
import '../domain/staff.dart';
import '../domain/stock.dart';
import 'database.dart';

/// Die Einheit einer Ware lässt sich nur ändern, solange es keine Bewegung
/// gibt: sonst stimmten die alten Mengen nicht mehr.
class StockUnitLockedException implements Exception {
  const StockUnitLockedException();
}

/// Eine Zutat eines Rezepts.
class RecipeLine {
  const RecipeLine({
    required this.owner,
    required this.ownerId,
    required this.stockItemId,
    required this.amountMilli,
  });

  final RecipeOwner owner;
  final String ownerId;
  final String stockItemId;
  final int amountMilli;

  @override
  bool operator ==(Object other) =>
      other is RecipeLine &&
      other.owner == owner &&
      other.ownerId == ownerId &&
      other.stockItemId == stockItemId &&
      other.amountMilli == amountMilli;

  @override
  int get hashCode => Object.hash(owner, ownerId, stockItemId, amountMilli);
}

class StockRepository {
  StockRepository(this._db, this._clock);

  final KassaDatabase _db;
  final Clock _clock;

  static const _levelsSql =
      'SELECT s.*, COALESCE((SELECT SUM(m.delta_milli) FROM stock_moves m '
      'WHERE m.stock_item_id = s.id), 0) AS milli, EXISTS (SELECT 1 FROM '
      'stock_moves m2 WHERE m2.stock_item_id = s.id) AS has_moves '
      'FROM stock_items s '
      'WHERE s.archived = 0 ORDER BY s.position, s.created_at, s.id';

  /// Alle Waren, die nicht entfernt sind, mit Bestand; zuerst der Stand,
  /// danach nach jeder Änderung.
  Stream<List<StockLevel>> watchLevels() => _db
      .customSelect(
        _levelsSql,
        readsFrom: {_db.stockItemRows, _db.stockMoveRows},
      )
      .watch()
      .map((rows) => [for (final r in rows) _level(r)]);

  Future<List<StockLevel>> levels() async => [
    for (final r
        in await _db
            .customSelect(
              _levelsSql,
              readsFrom: {_db.stockItemRows, _db.stockMoveRows},
            )
            .get())
      _level(r),
  ];

  StockLevel _level(QueryRow r) => StockLevel(
    item: StockItem(
      id: r.read<String>('id'),
      name: r.read<String>('name'),
      unit: StockUnit.fromWire(r.read<String>('unit')),
      minMilli: r.readNullable<int>('min_milli'),
      targetMilli: r.readNullable<int>('target_milli'),
      packMilli: r.readNullable<int>('pack_milli'),
      position: r.read<int>('position'),
    ),
    milli: r.read<int>('milli'),
    hasMoves: r.read<int>('has_moves') == 1,
  );

  /// Der Bestand einer Ware.
  Future<int> milliOf(String id) async {
    final r = await _db
        .customSelect(
          'SELECT COALESCE(SUM(delta_milli), 0) AS m FROM stock_moves '
          'WHERE stock_item_id = ?',
          variables: [Variable(id)],
        )
        .getSingle();
    return r.read<int>('m');
  }

  /// Legt eine Ware am Ende der Liste an, Bestand 0. Antwort: ihre Kennung.
  Future<String> createItem({
    required String name,
    required StockUnit unit,
  }) async {
    final id = const Uuid().v4();
    await _db.transaction(() async {
      final last = await _db
          .customSelect(
            'SELECT COALESCE(MAX(position), -1) AS p FROM stock_items',
          )
          .getSingle();
      await _db
          .into(_db.stockItemRows)
          .insert(
            StockItemRowsCompanion.insert(
              id: id,
              name: name.trim(),
              unit: unit.name,
              position: last.read<int>('p') + 1,
              createdAt: _clock.now(),
            ),
          );
    });
    return id;
  }

  Future<void> rename(String id, String name) =>
      (_db.update(_db.stockItemRows)..where((t) => t.id.equals(id))).write(
        StockItemRowsCompanion(name: Value(name.trim())),
      );

  /// Schreibt Mindestbestand, "Auffüllen bis" und Gebinde; `null` oder 0
  /// heißt ohne.
  Future<void> setLimits(
    String id, {
    required int? minMilli,
    required int? targetMilli,
    required int? packMilli,
  }) {
    int? clean(int? v) => v == null || v <= 0 ? null : v;
    return (_db.update(_db.stockItemRows)..where((t) => t.id.equals(id))).write(
      StockItemRowsCompanion(
        minMilli: Value(clean(minMilli)),
        targetMilli: Value(clean(targetMilli)),
        packMilli: Value(clean(packMilli)),
      ),
    );
  }

  /// Ob die Ware schon eine Bewegung hat.
  Future<bool> hasMoves(String id) async =>
      (await (_db.select(_db.stockMoveRows)
                ..where((t) => t.stockItemId.equals(id))
                ..limit(1))
              .get())
          .isNotEmpty;

  /// Neue Einheit; mit einer Bewegung [StockUnitLockedException].
  Future<void> setUnit(String id, StockUnit unit) => _db.transaction(() async {
    if (await hasMoves(id)) throw const StockUnitLockedException();
    await (_db.update(_db.stockItemRows)..where((t) => t.id.equals(id))).write(
      StockItemRowsCompanion(unit: Value(unit.name)),
    );
  });

  /// Entfernt (stilllegt) eine Ware und löscht ihre Rezept-Zeilen. Antwort:
  /// die gelöschten Zeilen, für [restore].
  Future<List<RecipeLine>> archive(String id) => _db.transaction(() async {
    final lines = [
      for (final r in await (_db.select(
        _db.stockRecipeRows,
      )..where((t) => t.stockItemId.equals(id))).get())
        _line(r),
    ];
    await (_db.delete(
      _db.stockRecipeRows,
    )..where((t) => t.stockItemId.equals(id))).go();
    await (_db.update(_db.stockItemRows)..where((t) => t.id.equals(id))).write(
      const StockItemRowsCompanion(archived: Value(true)),
    );
    return lines;
  });

  /// Holt eine entfernte Ware mit ihren Rezept-Zeilen zurück.
  Future<void> restore(String id, {List<RecipeLine> recipes = const []}) =>
      _db.transaction(() async {
        await (_db.update(_db.stockItemRows)..where((t) => t.id.equals(id)))
            .write(const StockItemRowsCompanion(archived: Value(false)));
        for (final l in recipes) {
          await setRecipe(l.owner, l.ownerId, l.stockItemId, l.amountMilli);
        }
      });

  /// Bucht von Hand: Lieferung (+[milli]), Weggeworfen (−[milli]) oder
  /// Gezählt (der Bestand ist danach [milli]). Antwort: die Kennung der
  /// Bewegung (für [undoMove]), `null` wenn Gezählt nichts ändert.
  Future<int?> book(String id, StockMoveKind kind, int milli, {Staff? staff}) =>
      _db.transaction(() async {
        final delta = switch (kind) {
          StockMoveKind.delivery => milli,
          StockMoveKind.waste => -milli,
          StockMoveKind.count => milli - await milliOf(id),
          StockMoveKind.sale ||
          StockMoveKind.void_ => throw ArgumentError.value(
            kind,
            'kind',
            'Verkauf und Storno bucht der Bon',
          ),
        };
        if (delta == 0) return null;
        return _db
            .into(_db.stockMoveRows)
            .insert(
              StockMoveRowsCompanion.insert(
                stockItemId: id,
                deltaMilli: delta,
                kind: kind.wire,
                at: _clock.now(),
                staffId: Value(staff?.id),
                staffName: Value(staff?.name),
              ),
            );
      });

  /// Nimmt eine Bewegung von Hand zurück ("Rückgängig"). Bewegungen eines
  /// Bons bleiben.
  Future<void> undoMove(int moveId) => (_db.delete(
    _db.stockMoveRows,
  )..where((t) => t.id.equals(moveId) & t.receiptId.isNull())).go();

  /// Alle Rezept-Zeilen von Waren, die nicht entfernt sind.
  Stream<List<RecipeLine>> watchRecipes() {
    final q = _db.select(_db.stockRecipeRows).join([
      innerJoin(
        _db.stockItemRows,
        _db.stockItemRows.id.equalsExp(_db.stockRecipeRows.stockItemId),
      ),
    ])..where(_db.stockItemRows.archived.equals(false));
    return q.watch().map(
      (rows) => [for (final r in rows) _line(r.readTable(_db.stockRecipeRows))],
    );
  }

  RecipeLine _line(StockRecipeRow r) => RecipeLine(
    owner: r.ownerKind == 'option' ? RecipeOwner.option : RecipeOwner.item,
    ownerId: r.ownerId,
    stockItemId: r.stockItemId,
    amountMilli: r.amountMilli,
  );

  /// Setzt die Menge einer Zutat; 0 oder weniger entfernt sie.
  Future<void> setRecipe(
    RecipeOwner owner,
    String ownerId,
    String stockItemId,
    int amountMilli,
  ) async {
    if (amountMilli <= 0) {
      await (_db.delete(_db.stockRecipeRows)..where(
            (t) =>
                t.ownerKind.equals(owner.name) &
                t.ownerId.equals(ownerId) &
                t.stockItemId.equals(stockItemId),
          ))
          .go();
      return;
    }
    await _db
        .into(_db.stockRecipeRows)
        .insertOnConflictUpdate(
          StockRecipeRowsCompanion.insert(
            ownerKind: owner.name,
            ownerId: ownerId,
            stockItemId: stockItemId,
            amountMilli: amountMilli,
          ),
        );
  }

  /// "Zählt sich selbst" (Getränke): für jeden Artikel aus [items] ohne
  /// Rezept eine Ware mit seinem Namen in Stück und das Rezept 1 Stück.
  /// Artikel mit Rezept bleiben, wie sie sind. Antwort: die neuen Waren je
  /// Artikel.
  Future<Map<String, String>> countSelf(
    List<({String id, String name})> items,
  ) => _db.transaction(() async {
    final made = <String, String>{};
    final withRecipe = {
      for (final r
          in await (_db.select(_db.stockRecipeRows).join([
                innerJoin(
                  _db.stockItemRows,
                  _db.stockItemRows.id.equalsExp(
                    _db.stockRecipeRows.stockItemId,
                  ),
                ),
              ])..where(
                _db.stockRecipeRows.ownerKind.equals(RecipeOwner.item.name) &
                    _db.stockItemRows.archived.equals(false),
              ))
              .get())
        r.readTable(_db.stockRecipeRows).ownerId,
    };
    for (final i in items) {
      if (withRecipe.contains(i.id) || made.containsKey(i.id)) continue;
      final stockId = await createItem(name: i.name, unit: StockUnit.piece);
      await setRecipe(RecipeOwner.item, i.id, stockId, 1000);
      made[i.id] = stockId;
    }
    return made;
  });

  /// Bucht den Verkauf [cart] zum Bon [receiptId] ab: je Zeile das Rezept
  /// des Artikels und jeder gewählten Option mal Menge, eine Bewegung je
  /// Ware. Läuft in der Transaktion des Bons. Ohne Rezept geschieht nichts.
  Future<void> bookSale({
    required String receiptId,
    required Cart cart,
    required Staff staff,
  }) async {
    final itemIds = {for (final l in cart.lines) l.item.id};
    final optionIds = {
      for (final l in cart.lines)
        for (final o in l.options) o.id,
    };
    if (itemIds.isEmpty) return;
    final rows =
        await (_db.select(_db.stockRecipeRows).join([
              innerJoin(
                _db.stockItemRows,
                _db.stockItemRows.id.equalsExp(_db.stockRecipeRows.stockItemId),
              ),
            ])..where(
              _db.stockItemRows.archived.equals(false) &
                  ((_db.stockRecipeRows.ownerKind.equals(
                            RecipeOwner.item.name,
                          ) &
                          _db.stockRecipeRows.ownerId.isIn(itemIds)) |
                      (_db.stockRecipeRows.ownerKind.equals(
                            RecipeOwner.option.name,
                          ) &
                          _db.stockRecipeRows.ownerId.isIn(optionIds))),
            ))
            .get();
    if (rows.isEmpty) return;
    final byOwner = <(String, String), List<StockRecipeRow>>{};
    for (final r in rows) {
      final line = r.readTable(_db.stockRecipeRows);
      (byOwner[(line.ownerKind, line.ownerId)] ??= []).add(line);
    }
    final deltas = <String, int>{};
    void take(String kind, String id, int quantity) {
      for (final r in byOwner[(kind, id)] ?? const <StockRecipeRow>[]) {
        deltas[r.stockItemId] =
            (deltas[r.stockItemId] ?? 0) - r.amountMilli * quantity;
      }
    }

    for (final l in cart.lines) {
      // Freier Betrag, Pfand zurück und Gutschein sind keine Ware.
      if (l.isOpenAmount || l.isDepositReturn || l.isVoucherSale) continue;
      take(RecipeOwner.item.name, l.item.id, l.quantity);
      for (final o in l.options) {
        take(RecipeOwner.option.name, o.id, l.quantity);
      }
    }
    await _insertMoves(deltas, StockMoveKind.sale, receiptId, staff);
  }

  /// Bucht den Storno [voidId] des Bons [originalId]: seine Bewegungen
  /// `sale` gespiegelt. Läuft in der Transaktion des Stornos.
  Future<void> bookVoid({
    required String originalId,
    required String voidId,
    required Staff staff,
  }) async {
    final sold =
        await (_db.select(_db.stockMoveRows)..where(
              (t) =>
                  t.receiptId.equals(originalId) &
                  t.kind.equals(StockMoveKind.sale.wire),
            ))
            .get();
    await _insertMoves(
      {for (final m in sold) m.stockItemId: -m.deltaMilli},
      StockMoveKind.void_,
      voidId,
      staff,
    );
  }

  Future<void> _insertMoves(
    Map<String, int> deltas,
    StockMoveKind kind,
    String receiptId,
    Staff staff,
  ) async {
    final at = _clock.now();
    for (final e in deltas.entries) {
      if (e.value == 0) continue;
      await _db
          .into(_db.stockMoveRows)
          .insert(
            StockMoveRowsCompanion.insert(
              stockItemId: e.key,
              deltaMilli: e.value,
              kind: kind.wire,
              receiptId: Value(receiptId),
              at: at,
              staffId: Value(staff.id),
              staffName: Value(staff.name),
            ),
          );
    }
  }
}
