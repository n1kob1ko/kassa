import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show afterStep16, copyFixture, withoutStep18Guards;

/// Version 12 (Stufe 3b: Räume, Allergene) nach Version 11 (1.14.0). Die
/// Datei `kassa_v11.sqlite` entsteht mit `tool/make_kassa_v11_fixture.dart`
/// aus dem Code von 1.14.0.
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

  /// Trigger und Indizes mit ihrem SQL, nach Namen.
  const guardsSql =
      "SELECT type, name, sql FROM sqlite_master WHERE type IN ('trigger', "
      "'index') AND sql IS NOT NULL ORDER BY name";

  /// Spalten einer Tabelle: Name, Art, Pflicht und Vorgabe.
  String columnsSql(String table) =>
      'SELECT name, type, "notnull", dflt_value, pk FROM '
      "pragma_table_info('$table') ORDER BY cid";

  const keptQueries = {
    'settings':
        'SELECT stations, category_stations, courses, table_count, '
        'register_kind, kitchen_mode, kitchen_skip_categories, receipt_draft '
        'FROM settings',
    'items':
        'SELECT id, name, price_cents, tags, favorite, in_sale FROM items '
        'ORDER BY id',
    'orders':
        'SELECT id, state, course_called, draft_json FROM orders ORDER BY id',
    'lines':
        'SELECT id, order_id, round, item_id, station, course, '
        'ordered_quantity, cancelled_quantity, paid_quantity FROM order_lines '
        'ORDER BY id',
    'events':
        'SELECT order_id, seq, kind, details_json FROM order_events '
        'ORDER BY order_id, seq',
    'slips': 'SELECT id, station, state FROM kitchen_slips ORDER BY id',
    'soldOut': 'SELECT item_id, since, staff_name FROM sold_out_items',
    'receipts': 'SELECT * FROM receipts ORDER BY number',
    'outbox': 'SELECT * FROM outbox ORDER BY id',
    'sync': 'SELECT * FROM sync_state',
  };

  for (final from in [1, 3, 6, 8, 10, 11]) {
    test('Schema: Version $from wird zu Version 12', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final db = KassaDatabase(await verifier.startAt(from));
      await verifier.migrateAndValidate(db, 12);
      await db.close();
    });
  }

  test('11 → 12: Einstellungen, Artikel, offene Bestellungen, Zettel und '
      'Sperren aus 1.14.0 bleiben', () async {
    final file = await copyFixture('kassa_v11.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 11);
    final before = {
      for (final e in keptQueries.entries) e.key: rawRows(raw, e.value),
    };
    raw.close();
    // Das Fixture hat von allem etwas: die Bar mit eigenem Drucker, Gänge an,
    // ein wartender und ein abgerufener Gang, ein ausverkaufter Artikel und
    // Zettel der Bar in zwei Zuständen.
    final settings = before['settings']!.single;
    expect(settings['stations'], contains('"key":"bar"'));
    expect(settings['stations'], contains('"ownPrinter":true'));
    expect(settings['category_stations'], '{"getraenke":"bar"}');
    expect(settings['courses'], 1);
    expect(
      {for (final o in before['orders']!) o['id']: o['course_called']},
      {
        'bestellung-tisch-5': 1,
        'bestellung-theke-1': 1,
        'bestellung-theke-2': 1,
        'bestellung-tisch-7': 2,
      },
    );
    expect(
      before['lines']!.where(
        (l) => l['order_id'] == 'bestellung-tisch-5' && l['course'] == 2,
      ),
      hasLength(1),
    );
    expect(
      {
        for (final s in before['slips']!)
          if (s['station'] == 'bar') s['state'],
      },
      {'failed', 'printed'},
    );
    expect(before['soldOut'], hasLength(1));

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(await rows(db, 'SELECT rooms FROM settings'), [
      {'rooms': '[]'},
    ]);
    expect(await rows(db, 'SELECT DISTINCT allergens FROM items'), [
      {'allergens': null},
    ]);
    // Alles andere bleibt, wie es war.
    for (final e in keptQueries.entries) {
      expect(
        await rows(db, e.value),
        afterStep16(e.key, before[e.key]!),
        reason: e.key,
      );
    }
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });

  test('die Trigger und Indizes sind dieselben wie in 1.14.0', () async {
    final file = await copyFixture('kassa_v11.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    final before = rawRows(raw, guardsSql);
    raw.close();
    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(withoutStep18Guards(await rows(db, guardsSql)), before);
    // Darunter die Trigger für "noch zu senden".
    expect(
      before.where((g) => (g['name']! as String).startsWith('outbox_')),
      isNotEmpty,
    );
  });

  test('frische Installation und Migration haben dasselbe Schema '
      '(drift_schema_v12)', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v11.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 18);
    expect(await userVersion(migrated), 18);
    expect(await rows(migrated, guardsSql), await rows(fresh, guardsSql));
    for (final table in const ['settings', 'items']) {
      expect(
        await rows(migrated, columnsSql(table)),
        await rows(fresh, columnsSql(table)),
        reason: table,
      );
    }
    expect(
      (await rows(
        fresh,
        "SELECT name, type, \"notnull\", dflt_value FROM "
        "pragma_table_info('settings') WHERE name = 'rooms'",
      )),
      [
        {'name': 'rooms', 'type': 'TEXT', 'notnull': 1, 'dflt_value': "'[]'"},
      ],
    );
    expect(
      (await rows(
        fresh,
        "SELECT name, type, \"notnull\", dflt_value FROM "
        "pragma_table_info('items') WHERE name = 'allergens'",
      )),
      [
        {'name': 'allergens', 'type': 'TEXT', 'notnull': 0, 'dflt_value': null},
      ],
    );
  });

  test('Schritt 12 ist wiederholbar: Version zurückgesetzt, die Kassa öffnet '
      'auf Version 12, gesetzte Werte bleiben', () async {
    final file = await copyFixture('kassa_v11.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 18);
    await first.customStatement(
      "UPDATE settings SET rooms = '[{\"key\":\"lokal\",\"first\":1,"
      "\"count\":12,\"plan\":{}}]'",
    );
    await first.customStatement("UPDATE items SET allergens = 'A,G'");
    await first.close();

    final raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 11');
    raw.close();

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(
      (await rows(db, 'SELECT rooms FROM settings')).single['rooms'],
      contains('lokal'),
    );
    expect(await rows(db, 'SELECT DISTINCT allergens FROM items'), [
      {'allergens': 'A,G'},
    ]);
  });
}
