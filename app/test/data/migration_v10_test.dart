import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/card_payment_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/settings_repository.dart';

import 'generated_migrations/schema.dart';
import 'migration_test.dart' show afterStep16, copyFixture;

/// Version 10 (Stufe 2: offene Bestellungen, Tische) nach Version 9 (1.12.0).
/// Die Datei `kassa_v9.sqlite` entsteht mit `tool/make_kassa_v9_fixture.dart`
/// aus dem Code von 1.12.0.
void main() {
  Future<int> userVersion(KassaDatabase db) async =>
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      );

  Future<List<Map<String, Object?>>> rows(KassaDatabase db, String sql) async =>
      [for (final r in await db.customSelect(sql).get()) r.data];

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

  const newTables = [
    'orders',
    'order_lines',
    'order_events',
    'order_payments',
    'kitchen_slips',
  ];

  for (final from in [1, 3, 6, 7, 8, 9]) {
    test('Schema: Version $from wird zu Version 10', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final db = KassaDatabase(await verifier.startAt(from));
      await verifier.migrateAndValidate(db, 12);
      await db.close();
    });
  }

  test('9 → 10: Bons, Gutscheine, Entwurf und offene Kartenzahlung aus 1.12.0 '
      'bleiben', () async {
    final file = await copyFixture('kassa_v9.sqlite');
    final raw = sqlite.sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 9);
    List<Map<String, Object?>> rawRows(String sql) => [
      for (final r in raw.select(sql)) {for (final k in r.keys) k: r[k]},
    ];
    final receiptsBefore = rawRows('SELECT * FROM receipts ORDER BY number');
    final outboxBefore = rawRows('SELECT * FROM outbox ORDER BY id');
    final syncBefore = rawRows('SELECT * FROM sync_state');
    final switchesBefore = rawRows(
      'SELECT deposit_return_access, voucher, invoice, receipt_mode '
      'FROM settings',
    );
    final fixtureReceipts = rawRows(
      'SELECT id, amount_cents FROM ('
      'SELECT r.id, r.number, SUM(p.amount_cents) AS amount_cents '
      'FROM receipts r JOIN payments p ON p.receipt_id = r.id '
      'GROUP BY r.id) ORDER BY number',
    );
    raw.close();
    expect(receiptsBefore, hasLength(8));
    expect(switchesBefore, [
      {
        'deposit_return_access': 'all',
        'voucher': 1,
        'invoice': 1,
        'receipt_mode': 'printAndDigital',
      },
    ]);

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 16);
    expect(
      await rows(
        db,
        'SELECT COUNT(*) AS c FROM receipts WHERE order_id IS NOT NULL '
        'OR order_name IS NOT NULL',
      ),
      [
        {'c': 0},
      ],
    );
    expect(
      await rows(
        db,
        'SELECT register_kind, table_count, order_cancel_chef_only '
        'FROM settings',
      ),
      [
        {
          'register_kind': 'imbiss',
          'table_count': 12,
          'order_cancel_chef_only': 0,
        },
      ],
    );
    expect(
      await rows(
        db,
        'SELECT deposit_return_access, voucher, invoice, receipt_mode '
        'FROM settings',
      ),
      switchesBefore,
    );
    expect(await SettingsRepository(db).readDraft(), isNotNull);
    final pending = await CardPaymentRepository(
      db,
      FixedClock(DateTime.utc(2026, 11, 27)),
    ).pending();
    expect(pending, hasLength(1));
    expect(pending.single.unknown, isTrue);
    expect((pending.single.cashPartCents, pending.single.tipCents), (400, 150));
    expect(await rows(db, 'SELECT order_id FROM pending_card_payments'), [
      {'order_id': null},
    ]);
    expect(await rows(db, 'SELECT COUNT(*) AS c FROM orders'), [
      {'c': 0},
    ]);
    expect(
      await rows(
        db,
        'SELECT ${receiptsBefore.first.keys.join(', ')} FROM receipts '
        'ORDER BY number',
      ),
      receiptsBefore,
    );
    expect(
      await rows(
        db,
        'SELECT id, SUM(amount_cents) AS amount_cents FROM receipts r '
        'JOIN payments p ON p.receipt_id = r.id GROUP BY r.id '
        'ORDER BY r.number',
      ),
      fixtureReceipts,
    );
    expect(
      await rows(
        db,
        'SELECT COUNT(*) AS c FROM business_days WHERE open_order_count '
        'IS NOT NULL OR open_order_cents IS NOT NULL',
      ),
      [
        {'c': 0},
      ],
    );
    expect(
      await rows(db, 'SELECT * FROM sync_state'),
      afterStep16('sync_state', syncBefore),
      reason: 'Kopplung und Stand des Abgleichs bleiben',
    );
    // Die Liste "noch zu senden" bleibt, wie sie war.
    expect(await rows(db, 'SELECT * FROM outbox ORDER BY id'), outboxBefore);
    for (final table in newTables) {
      expect(await rows(db, 'SELECT COUNT(*) AS c FROM $table'), [
        {'c': 0},
      ], reason: table);
    }
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });

  test('frische Installation und Migration haben dasselbe Schema '
      '(drift_schema_v10)', () async {
    final fresh = KassaDatabase(NativeDatabase.memory());
    addTearDown(fresh.close);
    final migrated = KassaDatabase(
      NativeDatabase(await copyFixture('kassa_v9.sqlite')),
    );
    addTearDown(migrated.close);
    expect(await userVersion(fresh), 16);
    expect(await userVersion(migrated), 16);

    // Trigger und Indizes mit ihrem SQL, darunter der eindeutige Teil-Index.
    final freshGuards = await guards(fresh);
    expect(await guards(migrated), freshGuards);
    expect(
      freshGuards.where((g) => g['name'] == 'orders_open_table').single['sql'],
      allOf(
        contains('UNIQUE'),
        contains('number'),
        contains("kind = 'table'"),
        contains("state = 'open'"),
      ),
    );

    // Die neuen Tabellen mit ihrem SQL, darunter der CHECK der Zeilen.
    for (final table in newTables) {
      final sql = 'SELECT sql FROM sqlite_master WHERE name = \'$table\'';
      expect(await rows(migrated, sql), await rows(fresh, sql), reason: table);
    }
    expect(
      (await rows(
        fresh,
        "SELECT sql FROM sqlite_master WHERE name = 'order_lines'",
      )).single['sql'],
      contains('CHECK'),
    );

    // Die geänderten Tabellen: gleiche Spalten.
    for (final table in const [
      'settings',
      'receipts',
      'business_days',
      'pending_card_payments',
      ...newTables,
    ]) {
      expect(
        await columns(migrated, table),
        await columns(fresh, table),
        reason: table,
      );
    }
  });

  test('Schritt 10 ist wiederholbar: Version zurückgesetzt, die Kassa öffnet '
      'auf Version 10, Stand des Abholens bleibt', () async {
    final file = await copyFixture('kassa_v9.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    expect(await userVersion(first), 16);
    await first.customStatement('UPDATE sync_state SET pull_cursor = 12');
    await first.close();

    final raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 9');
    raw.close();

    final db = KassaDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await userVersion(db), 16);
    expect((await db.select(db.syncStateRows).getSingle()).pullCursor, 12);
  });

  group('die neuen Tabellen', () {
    late KassaDatabase db;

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
      await db.customStatement(
        'INSERT INTO order_events (order_id, seq, at, business_day_id, '
        'staff_id, staff_name, kind, details_json) '
        "VALUES ('o1', 1, 1, 'd1', 'staff-anna', 'Anna', 'round', '{}')",
      );
      await db.customStatement(
        'INSERT INTO order_payments (receipt_id, order_line_id, quantity, '
        "order_id) VALUES ('b1', 'l1', 1, 'o1')",
      );
      await db.customStatement(
        'INSERT INTO kitchen_slips (id, order_id, kind, event_seq, state, '
        "created_at, updated_at) VALUES ('k1', 'o1', 'round', 1, 'pending', "
        '1, 1)',
      );
    });
    tearDown(() => db.close());

    test('Vorgaben der neuen Spalten und Tabellen', () async {
      expect(
        await rows(
          db,
          'SELECT draft_json, locked_by_payment_id, closed_at, interim_current, '
          'next_seq FROM orders',
        ),
        [
          {
            'draft_json': null,
            'locked_by_payment_id': null,
            'closed_at': null,
            'interim_current': 0,
            'next_seq': 1,
          },
        ],
      );
      expect(
        await rows(
          db,
          'SELECT cancelled_quantity, paid_quantity FROM order_lines',
        ),
        [
          {'cancelled_quantity': 0, 'paid_quantity': 0},
        ],
      );
    });

    test('Protokoll und Zahlungen der Bestellungen nehmen kein UPDATE und '
        'kein DELETE', () async {
      for (final (table, set) in const [
        ('order_events', "kind = 'cancel'"),
        ('order_payments', 'quantity = 2'),
      ]) {
        await expectLater(
          db.customStatement('UPDATE $table SET $set'),
          throwsA(
            isA<SqliteException>().having(
              (e) => e.message,
              'message',
              contains('Das Protokoll der Bestellungen ist unveränderlich'),
            ),
          ),
          reason: table,
        );
        await expectLater(
          db.customStatement('DELETE FROM $table'),
          throwsA(
            isA<SqliteException>().having(
              (e) => e.message,
              'message',
              contains('Das Protokoll der Bestellungen ist unveränderlich'),
            ),
          ),
          reason: table,
        );
        expect(await rows(db, 'SELECT COUNT(*) AS c FROM $table'), [
          {'c': 1},
        ], reason: table);
      }
      expect(await rows(db, 'SELECT kind FROM order_events'), [
        {'kind': 'round'},
      ]);
      expect(await rows(db, 'SELECT quantity FROM order_payments'), [
        {'quantity': 1},
      ]);
    });

    test('eine bestellte Zeile behält Schnappschuss, Preis und bestellte '
        'Menge; Mengen storniert und bezahlt lassen sich ändern', () async {
      for (final set in const [
        "snapshot_json = '{\"a\":1}'",
        'unit_price_cents = 1',
        'unit_deposit_cents = 0',
        'ordered_quantity = 9',
        'unit_price_cents = 1, ordered_quantity = 9',
      ]) {
        await expectLater(
          db.customStatement('UPDATE order_lines SET $set'),
          throwsA(isA<SqliteException>()),
          reason: set,
        );
      }
      await expectLater(
        db.customStatement('DELETE FROM order_lines'),
        throwsA(isA<SqliteException>()),
      );
      await db.customStatement(
        'UPDATE order_lines SET cancelled_quantity = 1, paid_quantity = 2, '
        'for_kitchen = 1, position = 4, round = 2',
      );
      expect(
        await rows(
          db,
          'SELECT snapshot_json, unit_price_cents, unit_deposit_cents, '
          'ordered_quantity, cancelled_quantity, paid_quantity FROM '
          'order_lines',
        ),
        [
          {
            'snapshot_json': '{}',
            'unit_price_cents': 320,
            'unit_deposit_cents': 25,
            'ordered_quantity': 3,
            'cancelled_quantity': 1,
            'paid_quantity': 2,
          },
        ],
      );
    });

    test('storniert + bezahlt über bestellt wirft (CHECK)', () async {
      for (final set in const [
        'cancelled_quantity = 4',
        'paid_quantity = 4',
        'cancelled_quantity = 2, paid_quantity = 2',
        'cancelled_quantity = -1',
        'paid_quantity = -1',
      ]) {
        await expectLater(
          db.customStatement('UPDATE order_lines SET $set'),
          throwsA(isA<SqliteException>()),
          reason: set,
        );
      }
      // Genau bestellt geht.
      await db.customStatement(
        'UPDATE order_lines SET cancelled_quantity = 1, paid_quantity = 2',
      );
      // Auch eine neue Zeile prüft es.
      await expectLater(
        db.customStatement(
          'INSERT INTO order_lines (id, order_id, round_id, round, position, '
          'item_id, snapshot_json, unit_price_cents, unit_deposit_cents, '
          'for_kitchen, ordered_quantity, cancelled_quantity, created_at, '
          "staff_id, staff_name) VALUES ('l2', 'o1', 'r1', 1, 1, 'cola', "
          "'{}', 320, 0, 0, 1, 2, 1, 'staff-anna', 'Anna')",
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test(
      'zwei offene Bestellungen am selben Tisch wirft; eine offene und '
      'eine beendete geht; zwei an der Theke mit derselben Nummer geht',
      () async {
        Future<void> order(String id, String kind, int number, String state) =>
            db.customStatement(
              'INSERT INTO orders (id, kind, number, state, opened_at, '
              "opened_by_id, opened_by_name) VALUES ('$id', '$kind', $number, "
              "'$state', 1, 'staff-anna', 'Anna')",
            );

        await expectLater(
          order('o2', 'table', 5, 'open'),
          throwsA(isA<SqliteException>()),
        );
        // Ein anderer Tisch geht, eine beendete am selben Tisch auch.
        await order('o3', 'table', 6, 'open');
        await order('o4', 'table', 5, 'closed');
        await order('o5', 'table', 5, 'closed');
        // An der Theke darf die Nummer doppelt vorkommen.
        await order('c1', 'counter', 1, 'open');
        await order('c2', 'counter', 1, 'open');
        // Wird die offene am Tisch 5 beendet, ist der Tisch wieder frei.
        await db.customStatement(
          "UPDATE orders SET state = 'closed' "
          "WHERE id = 'o1'",
        );
        await order('o6', 'table', 5, 'open');
        // Wieder öffnen, solange der Tisch besetzt ist, geht nicht.
        await expectLater(
          db.customStatement(
            "UPDATE orders SET state = 'open' WHERE id = 'o1'",
          ),
          throwsA(isA<SqliteException>()),
        );
        expect(
          await rows(
            db,
            "SELECT COUNT(*) AS c FROM orders WHERE kind = 'table' AND "
            "state = 'open' AND number = 5",
          ),
          [
            {'c': 1},
          ],
        );
      },
    );

    test('die Trigger für "noch zu senden" sind dieselben wie in 1.12.0; neu '
        'sind nur Schutz-Trigger der neuen Tabellen', () async {
      // Nichts, was in setUp geschrieben wurde, landet in der Liste.
      expect(await rows(db, 'SELECT kind, ref FROM outbox'), isEmpty);

      final file = await copyFixture('kassa_v9.sqlite');
      final raw = sqlite.sqlite3.open(file.path);
      final before = {
        for (final r in raw.select(
          "SELECT name FROM sqlite_master WHERE type = 'trigger'",
        ))
          r['name'] as String,
      };
      raw.close();
      final migrated = KassaDatabase(NativeDatabase(file));
      addTearDown(migrated.close);
      final after = {
        for (final r in await rows(
          migrated,
          "SELECT name FROM sqlite_master WHERE type = 'trigger'",
        ))
          r['name']! as String,
      };
      expect(after.containsAll(before), isTrue);
      expect(after.difference(before), {
        'order_events_no_update',
        'order_events_no_delete',
        'order_payments_no_update',
        'order_payments_no_delete',
        'order_lines_no_delete',
        'order_lines_no_update_fixed',
        'order_lines_no_update_route',
      });
      expect(
        after.where((n) => n.startsWith('outbox_')).toSet(),
        before.where((n) => n.startsWith('outbox_')).toSet(),
      );
    });

    test('Schlüssel: je Bestellung und Nummer ein Eintrag im Protokoll, je '
        'Bon und Zeile eine Zahlung', () async {
      for (final sql in const [
        'INSERT INTO order_events (order_id, seq, at, business_day_id, '
            'staff_id, staff_name, kind, details_json) VALUES '
            "('o1', 1, 2, 'd1', 'staff-anna', 'Anna', 'cancel', '{}')",
        'INSERT INTO order_payments (receipt_id, order_line_id, quantity, '
            "order_id) VALUES ('b1', 'l1', 2, 'o1')",
      ]) {
        await expectLater(
          db.customStatement(sql),
          throwsA(isA<SqliteException>()),
          reason: sql,
        );
      }
      await db.customStatement(
        'INSERT INTO order_events (order_id, seq, at, business_day_id, '
        'staff_id, staff_name, kind, details_json) VALUES '
        "('o1', 2, 2, 'd1', 'staff-anna', 'Anna', 'cancel', '{}')",
      );
      // Der Storno-Bon trägt Minus.
      await db.customStatement(
        'INSERT INTO order_payments (receipt_id, order_line_id, quantity, '
        "order_id) VALUES ('b2', 'l1', -1, 'o1')",
      );
      expect(await rows(db, 'SELECT COUNT(*) AS c FROM order_events'), [
        {'c': 2},
      ]);
      expect(await rows(db, 'SELECT quantity FROM order_payments ORDER BY 1'), [
        {'quantity': -1},
        {'quantity': 1},
      ]);
    });
  });
}
