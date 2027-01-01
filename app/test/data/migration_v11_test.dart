import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/data/database.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show afterStep17, copyFixture, withoutStep18Guards;

/// Version 11 (Stufe 3a: Stationen, Gänge, ausverkauft) nach Version 10
/// (1.13.0). Die Datei `kassa_v10.sqlite` entsteht mit
/// `tool/make_kassa_v10_fixture.dart` aus dem Code von 1.13.0.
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
  Future<List<Map<String, Object?>>> guards(KassaDatabase db) => rows(
    db,
    "SELECT type, name, sql FROM sqlite_master WHERE type IN ('trigger', "
    "'index') AND sql IS NOT NULL ORDER BY name",
  );

  /// Spalten einer Tabelle: Name, Art, Pflicht und Vorgabe.
  Future<List<Map<String, Object?>>> columns(KassaDatabase db, String table) =>
      rows(
        db,
        'SELECT name, type, "notnull", dflt_value, pk FROM '
        "pragma_table_info('$table') ORDER BY cid",
      );

  const orderQueries = {
    'orders': 'SELECT id, state, draft_json FROM orders ORDER BY id',
    'events':
        'SELECT order_id, seq, kind, details_json FROM order_events '
        'ORDER BY order_id, seq',
    'lines':
        'SELECT id, order_id, round, position, item_id, for_kitchen, '
        'ordered_quantity, cancelled_quantity, paid_quantity '
        'FROM order_lines ORDER BY id',
    'slips':
        'SELECT id, order_id, kind, event_seq, state FROM kitchen_slips '
        'ORDER BY id',
  };

  for (final from in [1, 3, 6, 7, 8, 9, 10]) {
    test('Schema: Version $from wird zu Version 11', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final db = KassaDatabase(await verifier.startAt(from));
      await verifier.migrateAndValidate(db, 12);
      await db.close();
    });
  }

  test('10 → 11: offene Bestellungen, Zeilen, Zettel und Entwurf aus 1.13.0 '
      'bleiben', () async {
    final file = await copyFixture('kassa_v10.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 10);
    final before = {
      for (final e in orderQueries.entries) e.key: rawRows(raw, e.value),
    };
    final fixtureSlipStates = rawRows(
      raw,
      'SELECT state FROM kitchen_slips ORDER BY state',
    );
    final fixtureOrders = rawRows(
      raw,
      'SELECT id, state, draft_json FROM orders ORDER BY id',
    );
    final fixtureEvents = rawRows(
      raw,
      'SELECT order_id, seq, kind, details_json FROM order_events '
      'ORDER BY order_id, seq',
    );
    final kitchenFlags = rawRows(
      raw,
      'SELECT id, for_kitchen FROM order_lines ORDER BY id',
    );
    final receiptsBefore = rawRows(
      raw,
      'SELECT * FROM receipts ORDER BY number',
    );
    final outboxBefore = rawRows(raw, 'SELECT * FROM outbox ORDER BY id');
    final syncBefore = rawRows(raw, 'SELECT * FROM sync_state');
    final draftBefore = rawRows(raw, 'SELECT receipt_draft FROM settings');
    raw.close();
    // Das Fixture hat von allem etwas.
    expect(fixtureSlipStates, [
      {'state': 'failed'},
      {'state': 'hidden'},
      {'state': 'pending'},
      {'state': 'printed'},
    ]);
    expect(
      {for (final o in fixtureOrders) o['id']! as String: o['state']},
      {
        'bestellung-tisch-5': 'open',
        'bestellung-theke-1': 'open',
        'bestellung-theke-2': 'closed',
      },
    );
    expect({for (final k in kitchenFlags) k['for_kitchen']}, {0, 1});

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);

    // Station und Gang der Zeilen: die Küche, wo for_kitchen wahr war.
    final lines = await rows(
      db,
      'SELECT for_kitchen, station, course FROM order_lines ORDER BY id',
    );
    expect(lines, hasLength(kitchenFlags.length));
    expect(
      lines,
      everyElement(
        anyOf(
          {'for_kitchen': 1, 'station': 'kitchen', 'course': 1},
          {'for_kitchen': 0, 'station': '', 'course': 1},
        ),
      ),
    );
    expect({for (final l in lines) l['for_kitchen']}, {0, 1});
    expect(await rows(db, 'SELECT DISTINCT course_called FROM orders'), [
      {'course_called': 1},
    ]);
    expect(await rows(db, 'SELECT DISTINCT station FROM kitchen_slips'), [
      {'station': 'kitchen'},
    ]);
    expect(
      await rows(db, 'SELECT state FROM kitchen_slips ORDER BY state'),
      fixtureSlipStates,
    );
    expect(
      await rows(
        db,
        'SELECT stations, category_stations, courses FROM settings',
      ),
      [
        {'stations': '[]', 'category_stations': '{}', 'courses': 0},
      ],
    );
    expect(
      await rows(db, 'SELECT id, state, draft_json FROM orders ORDER BY id'),
      fixtureOrders,
    );
    expect(
      await rows(
        db,
        'SELECT order_id, seq, kind, details_json FROM order_events '
        'ORDER BY order_id, seq',
      ),
      fixtureEvents,
    );
    expect(await rows(db, 'SELECT COUNT(*) AS c FROM sold_out_items'), [
      {'c': 0},
    ]);

    // Alles andere bleibt, wie es war.
    for (final e in orderQueries.entries) {
      expect(await rows(db, e.value), before[e.key], reason: e.key);
    }
    expect(
      await rows(db, 'SELECT * FROM receipts ORDER BY number'),
      receiptsBefore,
    );
    expect(await rows(db, 'SELECT * FROM outbox ORDER BY id'), outboxBefore);
    expect(
      await rows(db, 'SELECT * FROM sync_state'),
      afterStep17('sync_state', syncBefore),
    );
    expect(await rows(db, 'SELECT receipt_draft FROM settings'), draftBefore);
    expect(
      await rows(
        db,
        'SELECT register_kind, kitchen_mode, kitchen_skip_categories '
        'FROM settings',
      ),
      [
        {
          'register_kind': 'restaurant',
          'kitchen_mode': 'receiptPrinter',
          'kitchen_skip_categories': '["getraenke"]',
        },
      ],
    );
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });

  group('die neuen Spalten und Tabellen', () {
    late KassaDatabase db;

    Future<void> line(String id, {int course = 1, String station = ''}) =>
        db.customStatement(
          'INSERT INTO order_lines (id, order_id, round_id, round, position, '
          'item_id, snapshot_json, unit_price_cents, unit_deposit_cents, '
          'for_kitchen, ordered_quantity, created_at, staff_id, staff_name, '
          "station, course) VALUES ('$id', 'o1', 'r1', 1, 0, 'cola', '{}', "
          "320, 25, 0, 3, 1, 'staff-anna', 'Anna', '$station', $course)",
        );

    setUp(() async {
      db = KassaDatabase(NativeDatabase.memory());
      await db.customStatement(
        'INSERT INTO orders (id, kind, number, state, opened_at, '
        "opened_by_id, opened_by_name) VALUES ('o1', 'table', 5, 'open', 1, "
        "'staff-anna', 'Anna')",
      );
      await db.customStatement(
        'INSERT INTO order_lines (id, order_id, round_id, round, position, '
        'item_id, snapshot_json, unit_price_cents, unit_deposit_cents, '
        'for_kitchen, ordered_quantity, created_at, staff_id, staff_name) '
        "VALUES ('l1', 'o1', 'r1', 1, 0, 'cola', '{}', 320, 25, 0, 3, 1, "
        "'staff-anna', 'Anna')",
      );
    });
    tearDown(() => db.close());

    test('Vorgaben der neuen Spalten', () async {
      expect(await rows(db, 'SELECT station, course FROM order_lines'), [
        {'station': '', 'course': 1},
      ]);
      expect(await rows(db, 'SELECT course_called FROM orders'), [
        {'course_called': 1},
      ]);
      await db.customStatement(
        'INSERT INTO kitchen_slips (id, order_id, kind, event_seq, state, '
        "created_at, updated_at) VALUES ('k1', 'o1', 'round', 1, 'pending', "
        '1, 1)',
      );
      expect(await rows(db, 'SELECT station FROM kitchen_slips'), [
        {'station': 'kitchen'},
      ]);
    });

    test('Station und Gang einer bestellten Zeile nehmen kein UPDATE an; '
        'storniert und bezahlt weiter schon', () async {
      for (final set in const [
        "station = 'bar'",
        "station = 'kitchen'",
        'course = 2',
        // Auch derselbe Wert gilt als Versuch: das UPDATE selbst wird
        // abgewiesen.
        'course = 1',
        "station = '', course = 1",
        "station = 'bar', course = 3",
      ]) {
        await expectLater(
          db.customStatement('UPDATE order_lines SET $set'),
          throwsA(
            isA<SqliteException>().having(
              (e) => e.message,
              'message',
              contains(
                'Station und Gang einer bestellten Zeile sind unveränderlich',
              ),
            ),
          ),
          reason: set,
        );
      }
      expect(await rows(db, 'SELECT station, course FROM order_lines'), [
        {'station': '', 'course': 1},
      ]);
      await db.customStatement(
        'UPDATE order_lines SET cancelled_quantity = 1, paid_quantity = 2, '
        'for_kitchen = 1, position = 4, round = 2',
      );
      expect(
        await rows(
          db,
          'SELECT cancelled_quantity, paid_quantity FROM order_lines',
        ),
        [
          {'cancelled_quantity': 1, 'paid_quantity': 2},
        ],
      );
      // Der Schutz von 1.13.0 bleibt.
      await expectLater(
        db.customStatement('UPDATE order_lines SET unit_price_cents = 1'),
        throwsA(isA<SqliteException>()),
      );
    });

    test('Gang 0 und Gang 10 werden abgelehnt', () async {
      for (final course in [0, 10, -1]) {
        await expectLater(
          line('bad$course', course: course),
          throwsA(isA<SqliteException>()),
          reason: '$course',
        );
      }
      for (final course in [1, 5, 9]) {
        await line('ok$course', course: course, station: 'bar');
      }
      expect(await rows(db, 'SELECT course FROM order_lines ORDER BY course'), [
        {'course': 1},
        {'course': 1},
        {'course': 5},
        {'course': 9},
      ]);
    });

    test('zwei Zettel für denselben Eintrag und dieselbe Station werden '
        'abgelehnt; zwei Stationen gehen', () async {
      Future<void> slip(String id, int seq, String? station) =>
          db.customStatement(
            'INSERT INTO kitchen_slips (id, order_id, kind, event_seq, state, '
            'created_at, updated_at${station == null ? '' : ', station'}) '
            "VALUES ('$id', 'o1', 'round', $seq, 'pending', 1, 1"
            "${station == null ? '' : ", '$station'"})",
          );
      await slip('k1', 1, null);
      // Dieselbe Station (die Vorgabe ist die Küche).
      await expectLater(slip('k2', 1, null), throwsA(isA<SqliteException>()));
      await expectLater(
        slip('k3', 1, 'kitchen'),
        throwsA(isA<SqliteException>()),
      );
      // Eine andere Station zum selben Eintrag, derselbe Eintrag in einer
      // zweiten Bestellung und ein anderer Eintrag gehen.
      await slip('k4', 1, 'bar');
      await slip('k5', 1, 'sushi');
      await slip('k6', 2, null);
      await expectLater(slip('k7', 1, 'bar'), throwsA(isA<SqliteException>()));
      expect(await rows(db, 'SELECT id FROM kitchen_slips ORDER BY id'), [
        {'id': 'k1'},
        {'id': 'k4'},
        {'id': 'k5'},
        {'id': 'k6'},
      ]);
      // Ein Zettel der Art "Gang" ist möglich (die Spalte hat keinen CHECK).
      await db.customStatement(
        'INSERT INTO kitchen_slips (id, order_id, kind, event_seq, state, '
        "created_at, updated_at) VALUES ('k8', 'o1', 'course', 3, 'pending', "
        '1, 1)',
      );
    });

    test('ausverkaufte Artikel: je Artikel eine Zeile', () async {
      await db.customStatement(
        'INSERT INTO sold_out_items (item_id, since, staff_id, staff_name) '
        "VALUES ('cola', 1, 'staff-anna', 'Anna')",
      );
      await expectLater(
        db.customStatement(
          'INSERT INTO sold_out_items (item_id, since, staff_id, staff_name) '
          "VALUES ('cola', 2, 'staff-anna', 'Anna')",
        ),
        throwsA(isA<SqliteException>()),
      );
      // Die Liste "noch zu senden" bleibt leer: kein Trigger dafür.
      expect(await rows(db, 'SELECT kind, ref FROM outbox'), isEmpty);
    });
  });

  test('Datenbank aus 1.13.0 mit zwei Zetteln zum selben Eintrag (von Hand '
      'eingefügt): Schritt läuft, der älteste bleibt', () async {
    final file = await copyFixture('kassa_v10.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    final victim = rawRows(
      raw,
      "SELECT id, order_id, kind, event_seq, created_at FROM kitchen_slips "
      "WHERE state = 'printed'",
    ).single;
    final total =
        raw.select('SELECT COUNT(*) FROM kitchen_slips').single.columnAt(0)
            as int;
    // Einer älter (gleiche Zeit, kleinere Kennung gewinnt), einer jünger.
    for (final (id, at, state) in [
      ('a-gleich-alt', victim['created_at'], 'failed'),
      ('z-jünger', (victim['created_at'] as int) + 60, 'pending'),
      ('m-älter', (victim['created_at'] as int) - 60, 'hidden'),
    ]) {
      raw.execute(
        'INSERT INTO kitchen_slips (id, order_id, kind, event_seq, state, '
        'created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          id,
          victim['order_id'],
          victim['kind'],
          victim['event_seq'],
          state,
          at,
          at,
        ],
      );
    }
    expect(
      raw.select('SELECT COUNT(*) FROM kitchen_slips').single.columnAt(0)
          as int,
      total + 3,
    );
    raw.close();

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect(await rows(db, 'SELECT COUNT(*) AS c FROM kitchen_slips'), [
      {'c': total},
    ]);
    // Der älteste ist der mit der kleinsten Zeit, "m-älter".
    expect(
      await rows(
        db,
        'SELECT id, state, station FROM kitchen_slips '
        "WHERE event_seq = ${victim['event_seq']} AND order_id = "
        "'${victim['order_id']}'",
      ),
      [
        {'id': 'm-älter', 'state': 'hidden', 'station': 'kitchen'},
      ],
    );
  });

  test(
    'bei gleicher Zeit bleibt der Zettel mit der kleinsten Kennung',
    () async {
      final file = await copyFixture('kassa_v10.sqlite');
      final raw = sqlite.sqlite3.open(file.path);
      final victim = rawRows(
        raw,
        'SELECT order_id, kind, event_seq, created_at FROM kitchen_slips '
        "WHERE state = 'printed'",
      ).single;
      raw.execute("UPDATE kitchen_slips SET id = 'b' WHERE state = 'printed'");
      raw.execute(
        'INSERT INTO kitchen_slips (id, order_id, kind, event_seq, state, '
        "created_at, updated_at) VALUES ('a', ?, ?, ?, 'failed', ?, ?)",
        [
          victim['order_id'],
          victim['kind'],
          victim['event_seq'],
          victim['created_at'],
          victim['created_at'],
        ],
      );
      raw.close();
      final db = KassaDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(
        await rows(db, "SELECT id FROM kitchen_slips WHERE id IN ('a', 'b')"),
        [
          {'id': 'a'},
        ],
      );
    },
  );

  test('die Trigger für "noch zu senden" sind dieselben wie in 1.13.0; neu '
      'ist nur order_lines_no_update_route', () async {
    final file = await copyFixture('kassa_v10.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    final before = rawRows(
      raw,
      "SELECT name, sql FROM sqlite_master WHERE type = 'trigger' "
      'ORDER BY name',
    );
    final indexesBefore = rawRows(
      raw,
      "SELECT name, sql FROM sqlite_master WHERE type = 'index' "
      'AND sql IS NOT NULL ORDER BY name',
    );
    raw.close();
    final migrated = KassaDatabase(NativeDatabase(file));
    addTearDown(migrated.close);
    final after = await rows(
      migrated,
      "SELECT name, sql FROM sqlite_master WHERE type = 'trigger' "
      'ORDER BY name',
    );
    final beforeNames = {for (final r in before) r['name']! as String};
    final afterNames = {for (final r in after) r['name']! as String};
    expect(afterNames.difference(beforeNames), {'order_lines_no_update_route'});
    expect(beforeNames.difference(afterNames), isEmpty);
    // Jeder Trigger von 1.13.0 hat noch genau denselben Wortlaut, darunter
    // "noch zu senden" und order_lines_no_update_fixed.
    final afterSql = {for (final r in after) r['name']: r['sql']};
    for (final r in before) {
      expect(afterSql[r['name']], r['sql'], reason: '${r['name']}');
    }
    expect(
      afterNames.where((n) => n.startsWith('outbox_')).toSet(),
      beforeNames.where((n) => n.startsWith('outbox_')).toSet(),
    );
    expect(
      afterNames.where((n) => n.contains('sold_out')),
      isEmpty,
      reason: 'sold_out_items hat keinen Trigger für die Liste',
    );
    // Neu bei den Indizes ist nur der eindeutige Index der Zettel.
    final indexesAfter = await rows(
      migrated,
      "SELECT name, sql FROM sqlite_master WHERE type = 'index' "
      'AND sql IS NOT NULL ORDER BY name',
    );
    final oldIndexNames = {for (final r in indexesBefore) r['name']};
    expect(
      withoutStep18Guards(indexesAfter)
          .where((r) => !oldIndexNames.contains(r['name'])),
      [
        {
          'name': 'kitchen_slips_event_station',
          'sql':
              'CREATE UNIQUE INDEX kitchen_slips_event_station ON '
              'kitchen_slips (order_id, event_seq, station)',
        },
      ],
    );
    for (final r in indexesBefore) {
      expect(
        indexesAfter.where((a) => a['name'] == r['name']).single['sql'],
        r['sql'],
        reason: '${r['name']}',
      );
    }
  });

  test('frische Installation und Migration haben dasselbe Schema '
      '(drift_schema_v11)', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v10.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 18);
    expect(await userVersion(migrated), 18);

    final freshGuards = await guards(fresh);
    expect(await guards(migrated), freshGuards);
    expect(
      freshGuards.map((g) => g['name']),
      containsAll([
        'kitchen_slips_event_station',
        'order_lines_no_update_route',
      ]),
    );

    final soldOut =
        "SELECT sql FROM sqlite_master WHERE name = 'sold_out_items'";
    expect(await rows(migrated, soldOut), await rows(fresh, soldOut));
    expect(
      (await rows(
        fresh,
        "SELECT sql FROM sqlite_master WHERE name = 'order_lines'",
      )).single['sql'],
      contains('"course" BETWEEN 1 AND 9'),
    );
    expect(
      (await rows(
        migrated,
        "SELECT sql FROM sqlite_master WHERE name = 'order_lines'",
      )).single['sql'],
      contains('"course" BETWEEN 1 AND 9'),
    );

    for (final table in const [
      'settings',
      'orders',
      'order_lines',
      'kitchen_slips',
      'sold_out_items',
    ]) {
      expect(
        await columns(migrated, table),
        await columns(fresh, table),
        reason: table,
      );
    }
  });

  test('Schritt 11 ist wiederholbar: Version zurückgesetzt, die Kassa öffnet '
      'auf Version 11, Stand des Abholens bleibt', () async {
    final file = await copyFixture('kassa_v10.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 18);
    await first.customStatement('UPDATE sync_state SET pull_cursor = 12');
    await first.close();

    final raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 10');
    raw.close();

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 18);
    expect((await db.select(db.syncStateRows).getSingle()).pullCursor, 12);
  });
}
