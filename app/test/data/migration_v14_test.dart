import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/device_role.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show afterStep17, copyFixture, withoutStep18;

/// Version 14 (Stufe 4b-1: Rolle des Geräts, Handgeräte, Aufträge, Entwürfe
/// am Handgerät) nach Version 13 (1.16.0). Die Datei `kassa_v13.sqlite`
/// entsteht mit `tool/make_kassa_v13_fixture.dart` aus dem Code von 1.16.0.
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

  /// Die neuen Spalten von Schritt 14, je Tabelle.
  const added = {
    'settings': {
      'device_role',
      'register_name',
      'register_address',
      'handheld_number',
    },
  };

  /// Die neuen Tabellen von Schritt 14.
  const newTables = {'handhelds', 'handheld_commands', 'handheld_drafts'};

  /// Die neue Tabelle von Schritt 15 (1.18.0).
  const step15Tables = {'handheld_payments'};

  /// Jede Zeile jeder alten Tabelle, ohne die Spalten aus [added]; in
  /// fester Reihenfolge (rowid).
  Future<Map<String, List<Map<String, Object?>>>> everything(
    Future<List<Map<String, Object?>>> Function(String sql) query,
  ) async {
    final result = <String, List<Map<String, Object?>>>{};
    for (final t in await query(tablesSql)) {
      final table = t['name']! as String;
      if (newTables.contains(table)) continue;
      final skip = added[table] ?? const <String>{};
      result[table] = [
        for (final r in await query('SELECT * FROM "$table" ORDER BY rowid'))
          {
            for (final e in r.entries)
              if (!skip.contains(e.key)) e.key: e.value,
          },
      ];
    }
    return result;
  }

  Future<List<Map<String, Object?>>> newSettings(KassaDatabase db) => rows(
    db,
    'SELECT device_role, register_name, register_address, handheld_number '
    'FROM settings',
  );

  test('Schema: Version 5 bis 13 wird zu Version 14', () async {
    for (var from = 5; from <= 13; from++) {
      final verifier = SchemaVerifier(GeneratedHelper());
      final db = KassaDatabase(await verifier.startAt(from));
      await verifier.migrateAndValidate(db, 14);
      await db.close();
    }
  });

  test('Schritt 14 an kassa_v13.sqlite: device_role ist register, die drei '
      'neuen Tabellen sind leer, jede Zeile jeder alten Tabelle ist '
      'gleich', () async {
    final file = await copyFixture('kassa_v13.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 13);
    final before = await everything((sql) async => rawRows(raw, sql));
    raw.close();
    // Das Fixture: drei offene Bestellungen (Tisch 21 an Anna übergeben,
    // Theke 1 nur mit Entwurf), zwei geschlossene mit Bons, Restaurant.
    expect(
      {
        for (final o in before['orders']!)
          o['id']: (o['state'], o['owner_name'], o['draft_json'] != null),
      },
      {
        'bestellung-theke-1': ('open', 'Anna', true),
        'bestellung-theke-2': ('closed', 'Chef', false),
        'bestellung-tisch-21': ('open', 'Anna', false),
        'bestellung-tisch-3': ('open', 'Anna', false),
        'bestellung-tisch-5': ('closed', 'Anna', false),
      },
    );
    expect(before['settings']!.single['register_kind'], 'restaurant');
    expect(before['settings']!.single['table_access'], 'own');
    expect(before['staff'], hasLength(2));
    expect(before['receipts'], hasLength(2));
    expect(before['business_days'], hasLength(1));
    expect(
      before['order_events']!.where((e) => e['kind'] == 'handed_over'),
      hasLength(1),
    );

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(await newSettings(db), [
      {
        'device_role': 'register',
        'register_name': null,
        'register_address': null,
        'handheld_number': null,
      },
    ]);
    expect(await SettingsRepository(db).deviceRole(), DeviceRole.register);
    for (final table in newTables) {
      expect(await rows(db, 'SELECT * FROM "$table"'), isEmpty, reason: table);
    }
    final after = withoutStep18(await everything((sql) => rows(db, sql)));
    // Schritt 15 (1.18.0) läuft danach auch: seine neue Tabelle gab es
    // vorher nicht (wie in migration_v15_test.dart).
    for (final table in step15Tables) {
      expect(after.remove(table), isEmpty, reason: table);
    }
    expect(after.keys, before.keys);
    for (final table in before.keys) {
      expect(after[table], afterStep17(table, before[table]!), reason: table);
    }
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });

  test('frisch und hochgezogen haben dasselbe Schema', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v13.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 18);
    expect(await userVersion(migrated), 18);
    final tables = await rows(fresh, tablesSql);
    expect(await rows(migrated, tablesSql), tables);
    expect({for (final t in tables) t['name']}, containsAll(newTables));
    for (final t in tables) {
      final table = t['name']! as String;
      expect(
        await rows(migrated, columnsSql(table)),
        await rows(fresh, columnsSql(table)),
        reason: table,
      );
    }
    expect(await rows(migrated, guardsSql), await rows(fresh, guardsSql));
    // Die neuen Spalten, wie der Auftrag sie will.
    Future<List<Map<String, Object?>>> column(String table, String name) =>
        rows(
          fresh,
          'SELECT name, type, "notnull", dflt_value FROM '
          "pragma_table_info('$table') WHERE name = '$name'",
        );
    expect(await column('settings', 'device_role'), [
      {
        'name': 'device_role',
        'type': 'TEXT',
        'notnull': 1,
        'dflt_value': "'register'",
      },
    ]);
    for (final name in const ['register_name', 'register_address']) {
      expect(await column('settings', name), [
        {'name': name, 'type': 'TEXT', 'notnull': 0, 'dflt_value': null},
      ]);
    }
    expect(await column('settings', 'handheld_number'), [
      {
        'name': 'handheld_number',
        'type': 'INTEGER',
        'notnull': 0,
        'dflt_value': null,
      },
    ]);
    Future<List<(String, String, int, int)>> shape(String table) async => [
      for (final c in await rows(fresh, columnsSql(table)))
        (
          c['name']! as String,
          c['type']! as String,
          c['notnull']! as int,
          c['pk']! as int,
        ),
    ];
    expect(await shape('handhelds'), [
      ('id', 'TEXT', 1, 1),
      ('number', 'INTEGER', 1, 0),
      ('install_id', 'TEXT', 0, 0),
      ('created_at', 'INTEGER', 1, 0),
      ('expires_at', 'INTEGER', 0, 0),
      ('connected_since', 'INTEGER', 0, 0),
      ('last_seen_at', 'INTEGER', 0, 0),
      ('removed_at', 'INTEGER', 0, 0),
    ]);
    expect(await shape('handheld_commands'), [
      ('id', 'TEXT', 1, 1),
      ('handheld_id', 'TEXT', 1, 0),
      ('staff_id', 'TEXT', 1, 0),
      ('kind', 'TEXT', 1, 0),
      ('at', 'INTEGER', 1, 0),
      ('answer_json', 'TEXT', 1, 0),
    ]);
    expect(await shape('handheld_drafts'), [
      ('place', 'TEXT', 1, 1),
      ('cart_json', 'TEXT', 1, 0),
      ('pending_command_id', 'TEXT', 0, 0),
      ('updated_at', 'INTEGER', 1, 0),
    ]);
    // Die Nummer eines Handgeräts gibt es nur einmal, die Kennung hat 32
    // Hex-Zeichen.
    final id1 = 'a' * 32;
    await fresh.customStatement(
      'INSERT INTO handhelds (id, number, created_at) VALUES '
      "('$id1', 1, 0)",
    );
    await expectLater(
      fresh.customStatement(
        'INSERT INTO handhelds (id, number, created_at) VALUES '
        "('${'b' * 32}', 1, 0)",
      ),
      throwsA(isA<sqlite.SqliteException>()),
    );
    for (final bad in ['a' * 31, 'A' * 32, '${'a' * 31}g', 'a' * 33]) {
      await expectLater(
        fresh.customStatement(
          'INSERT INTO handhelds (id, number, created_at) VALUES '
          "('$bad', 2, 0)",
        ),
        throwsA(isA<sqlite.SqliteException>()),
        reason: bad,
      );
    }
  });

  test('Schritt 14 ein zweites Mal ändert nichts; halb fertig kommt auf '
      '14', () async {
    // Ein zweites Mal: Version zurück auf 13, gesetzte Werte und Zeilen der
    // neuen Tabellen bleiben.
    final file = await copyFixture('kassa_v13.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 18);
    await first.customStatement(
      "UPDATE settings SET device_role = 'handheld', register_name = 'Kassa', "
      "register_address = '192.0.2.10', handheld_number = 2",
    );
    await first.customStatement(
      'INSERT INTO handhelds (id, number, created_at) VALUES '
      "('${'c' * 32}', 1, 100)",
    );
    await first.customStatement(
      'INSERT INTO handheld_commands (id, handheld_id, staff_id, kind, at, '
      "answer_json) VALUES ('auftrag-1', '${'c' * 32}', 'anna', 'order', "
      "100, '{}')",
    );
    await first.customStatement(
      'INSERT INTO handheld_drafts (place, cart_json, updated_at) VALUES '
      "('table:5', '{\"lines\":[]}', 100)",
    );
    Future<Map<String, Object?>> all(KassaDatabase db) async => {
      'old': await everything((sql) => rows(db, sql)),
      'settings': await newSettings(db),
      for (final t in newTables) t: await rows(db, 'SELECT * FROM "$t"'),
    };
    final firstAll = await all(first);
    await first.close();

    var raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 13');
    raw.close();

    final again = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(again), 18);
    expect(await all(again), firstAll);
    await again.close();

    // Halb fertig: zwei der vier Spalten und eine der Tabellen sind da,
    // Version 13.
    final half = await copyFixture('kassa_v13.sqlite');
    raw = sqlite.sqlite3.open(half.path);
    raw.execute(
      "ALTER TABLE settings ADD COLUMN device_role TEXT NOT NULL DEFAULT "
      "'register'",
    );
    raw.execute('ALTER TABLE settings ADD COLUMN register_name TEXT NULL');
    raw.execute(
      'CREATE TABLE "handheld_drafts" ("place" TEXT NOT NULL, '
      '"cart_json" TEXT NOT NULL, "pending_command_id" TEXT NULL, '
      '"updated_at" INTEGER NOT NULL, PRIMARY KEY ("place"))',
    );
    expect(raw.select('PRAGMA user_version').single.values.single, 13);
    raw.close();

    final db = KassaDatabase(NativeDatabase(half));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(await newSettings(db), [
      {
        'device_role': 'register',
        'register_name': null,
        'register_address': null,
        'handheld_number': null,
      },
    ]);
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    for (final table in [...newTables, 'settings']) {
      expect(
        await rows(db, columnsSql(table)),
        await rows(fresh, columnsSql(table)),
        reason: table,
      );
    }
  });
}
