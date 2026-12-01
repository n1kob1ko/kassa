import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/table_access.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show afterStep16, copyFixture;

/// Version 13 (Stufe 4a: zuständige Person, drei Einstellungen) nach
/// Version 12 (1.15.0). Die Datei `kassa_v12.sqlite` entsteht mit
/// `tool/make_kassa_v12_fixture.dart` aus dem Code von 1.15.0.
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

  /// Spalten einer Tabelle: Name, Art, Pflicht und Vorgabe.
  String columnsSql(String table) =>
      'SELECT name, type, "notnull", dflt_value, pk FROM '
      "pragma_table_info('$table') ORDER BY cid";

  /// Die neuen Spalten von Schritt 13, je Tabelle.
  const added = {
    'orders': {'owner_id', 'owner_name'},
    'settings': {'table_access', 'logout_after_order', 'tip_payout_cash'},
  };

  /// Die neuen Tabellen von Schritt 14 (1.17.0).
  const step14Tables = {'handhelds', 'handheld_commands', 'handheld_drafts'};

  /// Die neue Tabelle von Schritt 15 (1.18.0).
  const step15Tables = {'handheld_payments'};

  /// Die neuen Spalten von Schritt 14 (1.17.0), je Tabelle.
  const step14Columns = {
    'settings': {
      'device_role',
      'register_name',
      'register_address',
      'handheld_number',
    },
  };

  /// Jede Zeile jeder Tabelle, ohne die Spalten aus [added]; in fester
  /// Reihenfolge (rowid).
  Future<Map<String, List<Map<String, Object?>>>> everything(
    Future<List<Map<String, Object?>>> Function(String sql) query,
  ) async {
    final result = <String, List<Map<String, Object?>>>{};
    for (final t in await query(tablesSql)) {
      final table = t['name']! as String;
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

  for (final from in [1, 3, 6, 8, 10, 11, 12]) {
    test('Schema: Version $from wird zu Version 13', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final db = KassaDatabase(await verifier.startAt(from));
      await verifier.migrateAndValidate(db, 13);
      await db.close();
    });
  }

  test('Schritt 13 an kassa_v12.sqlite: jede Bestellung hat owner = '
      'opened_by; sonst ist jede Zeile jeder Tabelle gleich', () async {
    final file = await copyFixture('kassa_v12.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 12);
    final before = await everything(
      (sql) async => rawRows(raw, sql),
    );
    final openers = rawRows(
      raw,
      'SELECT id, state, opened_by_id, opened_by_name FROM orders ORDER BY id',
    );
    raw.close();
    // Das Fixture: drei offene und zwei geschlossene Bestellungen von Anna
    // und vom Chef, Räume mit Plan, die Bar, Gänge, Allergene.
    expect(
      {for (final o in openers) o['id']: (o['state'], o['opened_by_name'])},
      {
        'bestellung-theke-1': ('open', 'Anna'),
        'bestellung-theke-2': ('closed', 'Chef'),
        'bestellung-tisch-21': ('open', 'Chef'),
        'bestellung-tisch-3': ('open', 'Anna'),
        'bestellung-tisch-5': ('closed', 'Anna'),
      },
    );
    final settings = before['settings']!.single;
    expect(settings['rooms'], contains('"plan":{"3"'));
    expect(settings['stations'], contains('"key":"bar"'));
    expect(settings['courses'], 1);
    expect(
      before['items']!.where((i) => i['allergens'] != null),
      hasLength(2),
    );
    expect(before['receipts'], hasLength(2));

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 16);
    expect(
      await rows(
        db,
        'SELECT id, owner_id, owner_name FROM orders ORDER BY id',
      ),
      [
        for (final o in openers)
          {
            'id': o['id'],
            'owner_id': o['opened_by_id'],
            'owner_name': o['opened_by_name'],
          },
      ],
    );
    final after = await everything((sql) => rows(db, sql));
    // Schritt 14 (1.17.0) läuft danach auch: seine neuen Tabellen und
    // Spalten gab es vorher nicht (wie in migration_v14_test.dart).
    for (final table in step14Tables) {
      expect(after.remove(table), isEmpty, reason: table);
    }
    // Ebenso Schritt 15 (1.18.0): seine neue Tabelle gab es vorher nicht.
    for (final table in step15Tables) {
      expect(after.remove(table), isEmpty, reason: table);
    }
    for (final MapEntry(key: table, value: names) in step14Columns.entries) {
      after[table] = [
        for (final r in after[table]!)
          {
            for (final e in r.entries)
              if (!names.contains(e.key)) e.key: e.value,
          },
      ];
    }
    expect(after.keys, before.keys);
    for (final table in before.keys) {
      expect(after[table], afterStep16(table, before[table]!), reason: table);
    }
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });

  test('die drei neuen Einstellungen stehen auf all, false, false', () async {
    final db = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v12.sqlite')),
    );
    addTearDown(db.close);
    expect(
      await rows(
        db,
        'SELECT table_access, logout_after_order, tip_payout_cash '
        'FROM settings',
      ),
      [
        {'table_access': 'all', 'logout_after_order': 0, 'tip_payout_cash': 0},
      ],
    );
    final s = await SettingsRepository(db).current();
    expect(
      (s.tableAccess, s.logoutAfterOrder, s.tipPayoutCash),
      (TableAccess.all, false, false),
    );
  });

  test('Schema nach dem Schritt ist gleich einer frischen Installation '
      '(Spalten, Trigger, Indizes)', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v12.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 16);
    expect(await userVersion(migrated), 16);
    final tables = await rows(fresh, tablesSql);
    expect(await rows(migrated, tablesSql), tables);
    for (final t in tables) {
      final table = t['name']! as String;
      expect(
        await rows(migrated, columnsSql(table)),
        await rows(fresh, columnsSql(table)),
        reason: table,
      );
    }
    expect(await rows(migrated, guardsSql), await rows(fresh, guardsSql));
    // Die neuen Spalten, wie die Spec sie will.
    Future<List<Map<String, Object?>>> column(String table, String name) =>
        rows(
          fresh,
          'SELECT name, type, "notnull", dflt_value FROM '
          "pragma_table_info('$table') WHERE name = '$name'",
        );
    expect(await column('orders', 'owner_id'), [
      {'name': 'owner_id', 'type': 'TEXT', 'notnull': 0, 'dflt_value': null},
    ]);
    expect(await column('orders', 'owner_name'), [
      {'name': 'owner_name', 'type': 'TEXT', 'notnull': 0, 'dflt_value': null},
    ]);
    expect(await column('settings', 'table_access'), [
      {
        'name': 'table_access',
        'type': 'TEXT',
        'notnull': 1,
        'dflt_value': "'all'",
      },
    ]);
    for (final name in const ['logout_after_order', 'tip_payout_cash']) {
      expect(await column('settings', name), [
        {'name': name, 'type': 'INTEGER', 'notnull': 1, 'dflt_value': '0'},
      ]);
    }
  });

  test('Schritt 13 ein zweites Mal ändert nichts; halb fertig (Spalten da, '
      'Version 12) kommt auf 15', () async {
    // Ein zweites Mal: Version zurück auf 12, gesetzte Werte bleiben.
    final file = await copyFixture('kassa_v12.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 16);
    await first.customStatement(
      "UPDATE orders SET owner_id = 'staff-x', owner_name = 'Xaver' "
      "WHERE id = 'bestellung-tisch-3'",
    );
    await first.customStatement(
      "UPDATE settings SET table_access = 'own', logout_after_order = 1, "
      'tip_payout_cash = 1',
    );
    final everythingFirst = await everything((sql) => rows(first, sql));
    final ownersFirst = await rows(
      first,
      'SELECT id, owner_id, owner_name FROM orders ORDER BY id',
    );
    final settingsFirst = await rows(
      first,
      'SELECT table_access, logout_after_order, tip_payout_cash FROM settings',
    );
    await first.close();

    var raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 12');
    raw.close();

    final again = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(again), 16);
    expect(await everything((sql) => rows(again, sql)), everythingFirst);
    expect(
      await rows(
        again,
        'SELECT id, owner_id, owner_name FROM orders ORDER BY id',
      ),
      ownersFirst,
    );
    expect(
      await rows(
        again,
        'SELECT table_access, logout_after_order, tip_payout_cash '
        'FROM settings',
      ),
      settingsFirst,
    );
    await again.close();

    // Halb fertig: die Spalten der Bestellungen sind da, aber leer, die
    // der Einstellungen fehlen, Version 12.
    final half = await copyFixture('kassa_v12.sqlite');
    raw = sqlite.sqlite3.open(half.path);
    raw.execute('ALTER TABLE orders ADD COLUMN owner_id TEXT NULL');
    raw.execute('ALTER TABLE orders ADD COLUMN owner_name TEXT NULL');
    raw.execute(
      "UPDATE orders SET owner_id = 'staff-x', owner_name = 'Xaver' "
      "WHERE id = 'bestellung-tisch-21'",
    );
    final openers = rawRows(
      raw,
      'SELECT id, opened_by_id, opened_by_name FROM orders ORDER BY id',
    );
    expect(raw.select('PRAGMA user_version').single.values.single, 12);
    raw.close();

    final db = KassaDatabase(NativeDatabase(half));
    addTearDown(db.close);
    expect(await userVersion(db), 16);
    expect(
      await rows(db, 'SELECT id, owner_id, owner_name FROM orders ORDER BY id'),
      [
        for (final o in openers)
          o['id'] == 'bestellung-tisch-21'
              ? {
                  'id': o['id'],
                  'owner_id': 'staff-x',
                  'owner_name': 'Xaver',
                }
              : {
                  'id': o['id'],
                  'owner_id': o['opened_by_id'],
                  'owner_name': o['opened_by_name'],
                },
      ],
    );
    expect(
      await rows(
        db,
        'SELECT table_access, logout_after_order, tip_payout_cash '
        'FROM settings',
      ),
      [
        {'table_access': 'all', 'logout_after_order': 0, 'tip_payout_cash': 0},
      ],
    );
  });

  test('Update von kassa_v11.sqlite erreicht 15', () async {
    final file = await copyFixture('kassa_v11.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 11);
    final openers = rawRows(
      raw,
      'SELECT id, opened_by_id, opened_by_name FROM orders ORDER BY id',
    );
    raw.close();
    expect(openers, hasLength(4));

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 16);
    expect(
      await rows(db, 'SELECT id, owner_id, owner_name FROM orders ORDER BY id'),
      [
        for (final o in openers)
          {
            'id': o['id'],
            'owner_id': o['opened_by_id'],
            'owner_name': o['opened_by_name'],
          },
      ],
    );
    expect(
      await rows(
        db,
        'SELECT rooms, table_access, logout_after_order, tip_payout_cash '
        'FROM settings',
      ),
      [
        {
          'rooms': '[]',
          'table_access': 'all',
          'logout_after_order': 0,
          'tip_payout_cash': 0,
        },
      ],
    );
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });
}
