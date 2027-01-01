import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show afterStep17, copyFixture, withoutStep18;

/// Version 15 (Stufe 4b-2a: Zahlungen am Handgerät) nach Version 14
/// (1.17.0). Die Datei `kassa_v14.sqlite` entsteht mit
/// `tool/make_kassa_v14_fixture.dart` aus dem Code von 1.17.0.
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

  /// Die Tabellen, nach Namen.
  const tablesSql =
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name";

  /// Trigger und Indizes mit ihrem SQL, nach Namen.
  const guardsSql =
      "SELECT type, name, sql FROM sqlite_master WHERE type IN ('trigger', "
      "'index') AND sql IS NOT NULL ORDER BY name";

  /// Spalten einer Tabelle: Name, Art, Pflicht, Vorgabe und Schlüssel.
  String columnsSql(String table) =>
      'SELECT name, type, "notnull", dflt_value, pk FROM '
      "pragma_table_info('$table') ORDER BY cid";

  /// Die neue Tabelle von Schritt 15.
  const newTable = 'handheld_payments';

  /// Die Tabelle, wie Schritt 15 sie anlegt (für "halb fertig").
  const createSql =
      'CREATE TABLE IF NOT EXISTS "handheld_payments" ("receipt_id" TEXT NOT '
      'NULL, "command_id" TEXT NOT NULL, "order_id" TEXT NOT NULL, '
      '"order_kind" TEXT NOT NULL, "order_number" INTEGER NOT NULL, '
      '"units_json" TEXT NOT NULL, "due_cents" INTEGER NOT NULL, '
      '"given_cents" INTEGER NOT NULL, "staff_id" TEXT NOT NULL, "sent_at" '
      'INTEGER NOT NULL, "state" TEXT NOT NULL, "answer_json" TEXT NULL, '
      'PRIMARY KEY ("receipt_id"))';

  /// Jede Zeile jeder Tabelle außer der neuen; in fester Reihenfolge
  /// (rowid).
  Future<Map<String, List<Map<String, Object?>>>> everything(
    Future<List<Map<String, Object?>>> Function(String sql) query,
  ) async {
    final result = <String, List<Map<String, Object?>>>{};
    for (final t in await query(tablesSql)) {
      final table = t['name']! as String;
      if (table == newTable) continue;
      result[table] = await query('SELECT * FROM "$table" ORDER BY rowid');
    }
    return result;
  }

  /// Das Schema: Tabellen, Spalten jeder Tabelle, Trigger und Indizes.
  Future<Map<String, Object?>> schema(KassaDatabase db) async {
    final tables = await rows(db, tablesSql);
    return {
      'tables': tables,
      for (final t in tables)
        t['name']! as String: await rows(db, columnsSql(t['name']! as String)),
      'guards': await rows(db, guardsSql),
    };
  }

  test('Schema: Version 14 wird zu Version 15 (migrateAndValidate)', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = KassaDatabase(await verifier.startAt(14));
    await verifier.migrateAndValidate(db, 15);
    await db.close();
  });

  test('Schritt 15 an kassa_v14.sqlite: die Tabelle handheld_payments ist '
      'da und leer; sonst ist jede Zeile jeder Tabelle gleich', () async {
    final file = await copyFixture('kassa_v14.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 14);
    final before = await everything((sql) async => rawRows(raw, sql));
    raw.close();
    // Das Fixture: alles aus 1.16.0, dazu die Handgeräte von 1.17.0.
    expect(before.keys, isNot(contains(newTable)));
    expect(before['handhelds'], hasLength(2));
    expect(before['handheld_commands'], hasLength(3));
    expect(before['handheld_drafts'], hasLength(1));
    expect(before['receipts'], hasLength(2));
    expect(before['orders'], hasLength(5));
    expect(before['settings']!.single['device_role'], 'register');

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(await rows(db, 'SELECT * FROM "$newTable"'), isEmpty);
    final after = withoutStep18(await everything((sql) => rows(db, sql)));
    expect(after.keys, before.keys);
    for (final table in before.keys) {
      expect(after[table], afterStep17(table, before[table]!), reason: table);
    }
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });

  test('Schema nach dem Schritt ist gleich einer frischen Installation '
      '(Spalten, Trigger, Indizes)', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v14.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 18);
    expect(await userVersion(migrated), 18);
    expect(await schema(migrated), await schema(fresh));
    // Die neue Tabelle, wie der Auftrag sie will.
    expect(await rows(fresh, columnsSql(newTable)), [
      for (final (name, type, notNull, pk) in const [
        ('receipt_id', 'TEXT', 1, 1),
        ('command_id', 'TEXT', 1, 0),
        ('order_id', 'TEXT', 1, 0),
        ('order_kind', 'TEXT', 1, 0),
        ('order_number', 'INTEGER', 1, 0),
        ('units_json', 'TEXT', 1, 0),
        ('due_cents', 'INTEGER', 1, 0),
        ('given_cents', 'INTEGER', 1, 0),
        ('staff_id', 'TEXT', 1, 0),
        ('sent_at', 'INTEGER', 1, 0),
        ('state', 'TEXT', 1, 0),
        ('answer_json', 'TEXT', 0, 0),
      ])
        {
          'name': name,
          'type': type,
          'notnull': notNull,
          'dflt_value': null,
          'pk': pk,
        },
    ]);
    // Die Tabelle von Schritt 15 legt dieselbe Form an wie eine frische
    // Installation (die Vorlage für "halb fertig" unten).
    final probe = KassaDatabase(NativeDatabase.memory());
    addTearDown(probe.close);
    await probe.customStatement('DROP TABLE "$newTable"');
    await probe.customStatement(createSql);
    expect(
      await rows(probe, columnsSql(newTable)),
      await rows(fresh, columnsSql(newTable)),
    );
  });

  test('Schritt 15 ein zweites Mal ändert nichts; halb fertig kommt auf '
      '15', () async {
    // Ein zweites Mal: Version zurück auf 14, Zeilen der neuen Tabelle
    // bleiben.
    final file = await copyFixture('kassa_v14.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 18);
    await first.customStatement(
      'INSERT INTO handheld_payments (receipt_id, command_id, order_id, '
      'order_kind, order_number, units_json, due_cents, given_cents, '
      "staff_id, sent_at, state, answer_json) VALUES ('bon-1', 'auftrag-1', "
      "'bestellung-tisch-3', 'table', 3, '[]', 630, 1000, 'anna', 100, "
      "'paid', '{}')",
    );
    Future<Map<String, Object?>> all(KassaDatabase db) async => {
      'old': await everything((sql) => rows(db, sql)),
      newTable: await rows(db, 'SELECT * FROM "$newTable"'),
      'schema': await schema(db),
    };
    final firstAll = await all(first);
    expect(firstAll[newTable], hasLength(1));
    await first.close();

    var raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 14');
    raw.close();

    final again = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(again), 18);
    expect(await all(again), firstAll);
    await again.close();

    // Halb fertig: die Tabelle ist schon da, Version 14.
    final half = await copyFixture('kassa_v14.sqlite');
    raw = sqlite.sqlite3.open(half.path);
    raw.execute(createSql);
    expect(raw.select('PRAGMA user_version').single.values.single, 14);
    raw.close();

    final db = KassaDatabase(NativeDatabase(half));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(await rows(db, 'SELECT * FROM "$newTable"'), isEmpty);
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await schema(db), await schema(fresh));
  });

  test('Update von kassa_v13.sqlite erreicht 15', () async {
    final file = await copyFixture('kassa_v13.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 13);
    raw.close();
    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    for (final table in const [
      'handhelds',
      'handheld_commands',
      'handheld_drafts',
      newTable,
    ]) {
      expect(await rows(db, 'SELECT * FROM "$table"'), isEmpty, reason: table);
    }
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    expect(await schema(db), await schema(fresh));
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });
}
