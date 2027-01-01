import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show copyFixture, step18Tables, withoutStep18;

/// Version 18 (1.23.0: die Tabellen des Lagers) nach Version 17. Als Datei
/// dient `kassa_v16.sqlite`: Schritt 17 und 18 laufen nacheinander.
void main() {
  Future<int> userVersion(KassaDatabase db) async =>
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      );

  Future<List<Map<String, Object?>>> rows(KassaDatabase db, String sql) async =>
      [for (final r in await db.customSelect(sql).get()) r.data];

  const tablesSql =
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name";
  const guardsSql =
      "SELECT type, name, sql FROM sqlite_master WHERE type IN ('trigger', "
      "'index') AND sql IS NOT NULL ORDER BY name";

  Future<Map<String, List<Map<String, Object?>>>> everything(
    KassaDatabase db,
  ) async => {
    for (final t in await rows(db, tablesSql))
      t['name']! as String: await rows(
        db,
        'SELECT * FROM "${t['name']}" ORDER BY rowid',
      ),
  };

  test('Schema: Version 17 wird zu Version 18 (migrateAndValidate)', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = KassaDatabase(await verifier.startAt(17));
    await verifier.migrateAndValidate(db, 18);
    await db.close();
  });

  test(
    'Update von kassa_v16.sqlite: die Tabellen des Lagers sind da und '
    'leer, Trigger und Indizes wie bei einer frischen Installation',
    () async {
      final db = KassaDatabase(
        NativeDatabase(await copyFixture('kassa_v16.sqlite')),
      );
      addTearDown(db.close);
      expect(await userVersion(db), 18);
      final all = await everything(db);
      expect(all.keys, containsAll(step18Tables));
      withoutStep18(all);
      final fresh = KassaDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      expect(await rows(db, guardsSql), await rows(fresh, guardsSql));
      for (final t in step18Tables) {
        expect(
          await rows(db, "SELECT * FROM pragma_table_info('$t')"),
          await rows(fresh, "SELECT * FROM pragma_table_info('$t')"),
          reason: t,
        );
      }
    },
  );

  test('Schritt 18 ein zweites Mal ändert nichts (Bewegung bleibt)', () async {
    final file = await copyFixture('kassa_v16.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 18);
    await first.customStatement(
      "INSERT INTO stock_items (id, name, unit, position, archived, "
      "created_at) VALUES ('w', 'Cola', 'piece', 0, 0, 0)",
    );
    await first.customStatement(
      "INSERT INTO stock_moves (stock_item_id, delta_milli, kind, at) "
      "VALUES ('w', 24000, 'delivery', 0)",
    );
    final before = await everything(first);
    await first.close();
    final raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 17');
    raw.close();
    final again = KassaDatabase(NativeDatabase(file));
    addTearDown(again.close);
    expect(await userVersion(again), 18);
    expect(await everything(again), before);
  });
}
