import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show copyFixture, withoutStep18;

/// Version 16 (Angebote: `business.plan`) nach Version 15 (1.18.0). Die Datei
/// `kassa_v15.sqlite` ist `kassa_v14.sqlite` mit Schritt 15 von 1.18.0 (die
/// Tabelle `handheld_payments`, eine Zeile darin) und Version 15.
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

  /// Wie eine gekoppelte Kassa: Zeile in `sync_state`, erstes Laden erledigt.
  void pair(sqlite.Database raw) => raw.execute(
    'INSERT INTO sync_state (id, register_id, register_name, business_id, '
    "pull_cursor, initial_pull_done) VALUES (1, 'kassa-1', 'Kassa 1', "
    "'betrieb-1', 42, 1)",
  );

  test('Schema: Version 15 wird zu Version 16 (migrateAndValidate)', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = KassaDatabase(await verifier.startAt(15));
    await verifier.migrateAndValidate(db, 16);
    await db.close();
  });

  test('Schritt 16 an kassa_v15.sqlite (nicht gekoppelt): business.plan ist '
      'leer, sonst ist jede Zeile jeder Tabelle gleich', () async {
    final file = await copyFixture('kassa_v15.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 15);
    final before = await everything((sql) async => rawRows(raw, sql));
    raw.close();
    expect(before['handheld_payments'], hasLength(1));
    expect(before['sync_state'], isEmpty);
    expect(before['settings']!.single['register_kind'], 'restaurant');

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    final after = withoutStep18(await everything((sql) => rows(db, sql)));
    expect(after.keys, before.keys);
    for (final table in before.keys) {
      if (table == 'business') continue;
      // Schritt 17 (1.22.0) gibt categories und items origin = menu.
      final expected = table == 'categories' || table == 'items'
          ? [
              for (final r in before[table]!) {...r, 'origin': 'menu'},
            ]
          : before[table];
      expect(after[table], expected, reason: table);
    }
    expect(after['business'], [
      for (final r in before['business']!) {...r, 'plan': null},
    ]);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });

  test('gekoppelte Kassa: Schritt 16 setzt das Nachholen, damit ein '
      'Angebot ankommt, das 1.18.0 überlesen hat; der Cursor bleibt', () async {
    final file = await copyFixture('kassa_v15.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    pair(raw);
    raw.close();

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    final state = await db.select(db.syncStateRows).getSingle();
    expect(state.catchUpPending, isTrue);
    expect(state.pullCursor, 42);
    expect(state.initialPullDone, isTrue);
  });

  test('Schema nach dem Schritt ist gleich einer frischen Installation; '
      'die neue Spalte ist Text und darf leer sein', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v15.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 18);
    expect(await userVersion(migrated), 18);
    expect(await schema(migrated), await schema(fresh));
    expect((await rows(fresh, columnsSql('business'))).last, {
      'name': 'plan',
      'type': 'TEXT',
      'notnull': 0,
      'dflt_value': null,
      'pk': 0,
    });
  });

  test('Schritt 16 ein zweites Mal ändert nichts; halb fertig (Spalte schon '
      'da) kommt auf 16', () async {
    final file = await copyFixture('kassa_v15.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 18);
    await first.customStatement("UPDATE business SET plan = 'imbiss'");
    final firstAll = await everything((sql) => rows(first, sql));
    await first.close();

    var raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 15');
    raw.close();
    final again = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(again), 18);
    expect(await everything((sql) => rows(again, sql)), firstAll);
    await again.close();

    final half = await copyFixture('kassa_v15.sqlite');
    raw = sqlite.sqlite3.open(half.path);
    raw.execute('ALTER TABLE business ADD COLUMN plan TEXT NULL');
    raw.close();
    final db = KassaDatabase(NativeDatabase(half));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await schema(db), await schema(fresh));
  });

  test('Update von kassa_v14.sqlite erreicht 16', () async {
    final db = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v14.sqlite')),
    );
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect((await db.select(db.businessRows).getSingle()).plan, isNull);
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await schema(db), await schema(fresh));
  });
}
