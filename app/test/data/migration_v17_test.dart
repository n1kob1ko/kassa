import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show copyFixture, withoutStep18;

/// Version 17 (1.22.0: `origin` an `categories` und `items`) nach Version 16.
/// Die Datei `kassa_v16.sqlite` ist `kassa_v15.sqlite` mit Schritt 16
/// (`business.plan`, nicht gekoppelt) und Version 16.
void main() {
  Future<int> userVersion(KassaDatabase db) async =>
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      );

  Future<List<Map<String, Object?>>> rows(KassaDatabase db, String sql) async =>
      [for (final r in await db.customSelect(sql).get()) r.data];

  List<Map<String, Object?>> rawRows(sqlite.Database raw, String sql) => [
    for (final r in raw.select(sql)) {for (final k in r.keys) k: r[k]},
  ];

  const tablesSql =
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name";
  const guardsSql =
      "SELECT type, name, sql FROM sqlite_master WHERE type IN ('trigger', "
      "'index') AND sql IS NOT NULL ORDER BY name";
  String columnsSql(String table) =>
      'SELECT name, type, "notnull", dflt_value, pk FROM '
      "pragma_table_info('$table') ORDER BY cid";

  Future<Map<String, List<Map<String, Object?>>>> everything(
    Future<List<Map<String, Object?>>> Function(String sql) query,
  ) async {
    final result = <String, List<Map<String, Object?>>>{};
    for (final t in await query(tablesSql)) {
      final table = t['name']! as String;
      result[table] = await query('SELECT * FROM "$table" ORDER BY rowid');
    }
    return result;
  }

  Future<Map<String, Object?>> schema(KassaDatabase db) async {
    final tables = await rows(db, tablesSql);
    return {
      'tables': tables,
      for (final t in tables)
        t['name']! as String: await rows(db, columnsSql(t['name']! as String)),
      'guards': await rows(db, guardsSql),
    };
  }

  test('Schema: Version 16 wird zu Version 17 (migrateAndValidate)', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = KassaDatabase(await verifier.startAt(16));
    await verifier.migrateAndValidate(db, 17);
    await db.close();
  });

  test(
    'Schritt 17 an kassa_v16.sqlite: jede Kategorie und jeder Artikel '
    'bekommt origin menu, sonst ist jede Zeile jeder Tabelle gleich',
    () async {
      final file = await copyFixture('kassa_v16.sqlite');
      final raw = sqlite.sqlite3.open(file.path);
      expect(raw.select('PRAGMA user_version').single.values.single, 16);
      final before = await everything((sql) async => rawRows(raw, sql));
      raw.close();
      expect(before['items'], isNotEmpty);
      expect(before['categories'], isNotEmpty);

      final db = KassaDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await userVersion(db), 18);
      final after = withoutStep18(await everything((sql) => rows(db, sql)));
      expect(after.keys, before.keys);
      for (final table in before.keys) {
        if (table == 'items' || table == 'categories') continue;
        expect(after[table], before[table], reason: table);
      }
      for (final table in ['items', 'categories']) {
        expect(after[table], [
          for (final r in before[table]!) {...r, 'origin': 'menu'},
        ], reason: table);
      }
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    },
  );

  test('Schema nach dem Schritt ist gleich einer frischen Installation; '
      'origin ist Text mit Vorgabe menu', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v16.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 18);
    expect(await userVersion(migrated), 18);
    expect(await schema(migrated), await schema(fresh));
    for (final table in ['items', 'categories']) {
      expect((await rows(fresh, columnsSql(table))).last, {
        'name': 'origin',
        'type': 'TEXT',
        'notnull': 1,
        'dflt_value': "'menu'",
        'pk': 0,
      });
    }
  });

  test('Schritt 17 ein zweites Mal ändert nichts; halb fertig (nur '
      'categories.origin da) kommt auf 17', () async {
    final file = await copyFixture('kassa_v16.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 18);
    await first.customStatement("UPDATE items SET origin = 'kassa'");
    final firstAll = await everything((sql) => rows(first, sql));
    await first.close();

    var raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 16');
    raw.close();
    final again = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(again), 18);
    expect(await everything((sql) => rows(again, sql)), firstAll);
    await again.close();

    final half = await copyFixture('kassa_v16.sqlite');
    raw = sqlite.sqlite3.open(half.path);
    raw.execute(
      "ALTER TABLE categories ADD COLUMN origin TEXT NOT NULL DEFAULT 'menu'",
    );
    raw.close();
    final db = KassaDatabase(NativeDatabase(half));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await schema(db), await schema(fresh));
  });

  test('Update von kassa_v15.sqlite erreicht 17', () async {
    final db = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v15.sqlite')),
    );
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await schema(db), await schema(fresh));
  });
}
