// Ausverkauft (Stufe 3a, Spec 5.3): die Artikel, die heute nicht mehr zu
// haben sind. Die Sperre liegt nur am Tablet und geht nicht zum Server. Der
// Tagesabschluss ([DayRepository.close]) leert sie in seiner Transaktion.

import 'package:drift/drift.dart';

import '../core/clock.dart';
import '../domain/staff.dart';
import 'database.dart';

class SoldOutRepository {
  SoldOutRepository(this._db, this._clock);

  final KassaDatabase _db;
  final Clock _clock;

  /// Die Kennungen der gesperrten Artikel; meldet jede Änderung.
  Stream<Set<String>> watch() => _db
      .select(_db.soldOutItemRows)
      .watch()
      .map((rows) => {for (final r in rows) r.itemId});

  /// Sperrt [itemId] für heute, mit wem und seit wann. Ist er schon gesperrt,
  /// bleibt die Zeile, wie sie ist.
  Future<void> mark(String itemId, {required Staff staff}) => _db
      .into(_db.soldOutItemRows)
      .insert(
        SoldOutItemRowsCompanion.insert(
          itemId: itemId,
          since: _clock.now(),
          staffId: staff.id,
          staffName: staff.name,
        ),
        mode: InsertMode.insertOrIgnore,
      );

  /// Hebt die Sperre von [itemId] auf; ist er nicht gesperrt, geschieht nichts.
  Future<void> clear(String itemId) => (_db.delete(
    _db.soldOutItemRows,
  )..where((t) => t.itemId.equals(itemId))).go();

  /// Wie viele gesperrte Artikel es in der Speisekarte noch gibt (ein
  /// gesperrter Artikel, der aus der Speisekarte verschwunden ist, zählt
  /// nicht).
  Future<int> countInCatalog() async {
    final row = await _db
        .customSelect(
          'SELECT COUNT(*) AS n FROM sold_out_items s '
          'WHERE EXISTS (SELECT 1 FROM items i WHERE i.id = s.item_id)',
          readsFrom: {_db.soldOutItemRows, _db.itemRows},
        )
        .getSingle();
    return row.read<int>('n');
  }
}
