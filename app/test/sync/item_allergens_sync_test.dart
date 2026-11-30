// Stufe 3b, Task 7: die Allergene eines Artikels im Abgleich mit dem Server
// (Spec 5.3 "Abgleich"). Mit dem Server im Speicher (`fake_server.dart`) und
// der gemeinsamen Datei `shared/fixtures/sync/item_allergens.json`, die der
// Server in Task 8 ebenso liest.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/sync/push_wire.dart';
import 'package:kassa/sync/server_api.dart';
import 'package:kassa/sync/server_changes.dart';
import 'package:kassa/sync/sync_service.dart';
import 'package:kassa/sync/token_store.dart';
import 'package:kassa/sync/wire.dart';

import '../support/fake_server.dart';

Map<String, dynamic> _json(String name) =>
    jsonDecode(File('../shared/fixtures/sync/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final shared = _json('item_allergens.json');
  final pullRows = [
    for (final r in shared['pullRows'] as List) r as Map<String, Object?>,
  ];
  final pullRowOld = shared['pullRowOld'] as Map<String, Object?>;
  final at = DateTime(2026, 11, 30, 9);

  late KassaDatabase db;
  late FakeServer server;
  late SyncStateRepository syncState;
  late OutboxRepository outbox;
  late CatalogRepository tablet;
  late SyncService service;

  setUp(() async {
    db = KassaDatabase(NativeDatabase.memory());
    server = FakeServer.beispiel(pageSize: 50);
    syncState = SyncStateRepository(db);
    outbox = OutboxRepository(db);
    tablet = CatalogRepository(db, clock: FixedClock(at));
    final tokens = MemoryTokenStore();
    await tokens.write(FakeServer.token);
    await syncState.saveRegister(
      registerId: FakeServer.registerId,
      registerName: 'Kassa 1',
      businessId: FakeServer.businessId,
    );
    await ServerChanges(db).replaceAll(server.pages(), at: at);
    service = SyncService(
      api: ServerApi(
        baseUrl: 'https://kassa.example',
        client: server,
        appVersion: '1.15.0',
      ),
      tokens: tokens,
      syncState: syncState,
      changes: ServerChanges(db),
      outbox: outbox,
      payloads: PushPayloads(db),
      clock: FixedClock(at),
    );
  });

  tearDown(() async {
    service.dispose();
    await db.close();
  });

  /// Die gespeicherte Spalte `allergens` von [id].
  Future<String?> stored(String id) async => (await (db.select(
    db.itemRows,
  )..where((t) => t.id.equals(id))).getSingle()).allergens;

  Future<Set<String>?> allergensOf(String id) async =>
      (await tablet.current())!.item(id).allergens;

  /// Alle Seiten ab dem Cursor über `applyPage`, ohne zu senden.
  Future<void> pullOnly() async {
    while (true) {
      final cursor = (await syncState.current()).pullCursor;
      final page = server.page(cursor);
      expect(
        await ServerChanges(db).applyPage(
          page,
          at: at,
          since: cursor,
          registerId: FakeServer.registerId,
        ),
        isTrue,
      );
      if (!page.more) return;
    }
  }

  test('Abruf mit allergens ["A","C","G"], dann [], dann null: der Artikel '
      'hat {A, C, G}, dann {}, dann null', () async {
    expect(pullRows, hasLength(3));
    expect({for (final r in pullRows) r['id']}, {'huhn-bowl'});
    expect(await allergensOf('huhn-bowl'), isNull);

    server.upsert('items', pullRows[0]);
    await service.syncNow();
    expect(await allergensOf('huhn-bowl'), {'A', 'C', 'G'});
    expect(await stored('huhn-bowl'), 'A,C,G');

    server.upsert('items', pullRows[1]);
    await service.syncNow();
    expect(await allergensOf('huhn-bowl'), isNotNull);
    expect(await allergensOf('huhn-bowl'), isEmpty);
    expect(await stored('huhn-bowl'), '');

    server.upsert('items', pullRows[2]);
    await service.syncNow();
    expect(await allergensOf('huhn-bowl'), isNull);
    expect(await stored('huhn-bowl'), isNull);
    expect((await syncState.current()).lastError, isNull);
  });

  test('Abruf ohne den Schlüssel (pullRowOld): {A, G} am Tablet bleibt; ein '
      'neuer Artikel hat null', () async {
    expect(pullRowOld.containsKey('allergens'), isFalse);
    await tablet.setItemAllergens('huhn-bowl', {'A', 'G'});
    await tablet.setItemAllergens('teigtaschen', {});
    await service.syncNow();
    expect(await outbox.pendingItemFields(), isEmpty, reason: 'gesendet');

    server.upsert('items', {...pullRowOld, 'name': 'Huhn Bowl neu'});
    server.upsert('items', {
      ...pullRowOld,
      'id': 'wasser',
      'name': 'Wasser',
      'priceCents': 250,
    });
    final teigtaschen = {
      ...server.rowOf('items', 'teigtaschen'),
      'priceCents': 700,
    }..remove('allergens');
    expect(teigtaschen.containsKey('allergens'), isFalse);
    server.upsert('items', teigtaschen);
    await service.syncNow();

    final c = (await tablet.current())!;
    expect(c.item('huhn-bowl').name, 'Huhn Bowl neu');
    expect(c.item('huhn-bowl').allergens, {'A', 'G'});
    expect(c.item('teigtaschen').priceCents, 700);
    expect(c.item('teigtaschen').allergens, isEmpty);
    expect(c.item('teigtaschen').allergens, isNotNull);
    expect(c.item('wasser').allergens, isNull);
    // Ein neuer Artikel mit dem Schlüssel bekommt den Wert.
    server.upsert('items', {
      ...pullRowOld,
      'id': 'saft',
      'name': 'Saft',
      'allergens': ['O'],
    });
    await service.syncNow();
    expect(await allergensOf('saft'), {'O'});
  });

  test('eine wartende Änderung ({D}) überschreibt der Abruf mit ["A"] nicht; '
      'nach dem Senden schon', () async {
    await tablet.setItemAllergens('huhn-bowl', {'D'});
    server.change('items', 'huhn-bowl', {
      'allergens': ['A'],
      'name': 'Huhn Bowl neu',
    });
    await pullOnly();
    expect(await allergensOf('huhn-bowl'), {'D'}, reason: 'wartet');
    expect((await tablet.current())!.item('huhn-bowl').name, 'Huhn Bowl neu');
    expect(await outbox.pendingItemFields(), {
      'huhn-bowl': {'allergens'},
    });

    await service.syncNow();
    expect(await outbox.pendingItemFields(), isEmpty);
    final sent = [
      for (final request in server.pushRequests)
        for (final e in request)
          if (e['kind'] == 'item_change') e['change'],
    ];
    expect(sent, [
      {
        'itemId': 'huhn-bowl',
        'field': 'allergens',
        'value': ['D'],
        'changedAt': at.toUtc().toIso8601String(),
      },
    ]);
    expect(await allergensOf('huhn-bowl'), {'D'});

    server.change('items', 'huhn-bowl', {
      'allergens': ['A'],
    });
    await service.syncNow();
    expect(await allergensOf('huhn-bowl'), {'A'});
  });

  test('der Server lehnt den Eintrag ab: der Eintrag ist erledigt, der '
      'Artikel hat weiter {D}', () async {
    await tablet.setItemAllergens('huhn-bowl', {'D'});
    final entry = (await outbox.nextBatch()).single;
    expect(entry.field, 'allergens');
    server.pushStatuses[entry.id] = 'rejected';
    server.upsert('items', {...pullRowOld, 'name': 'Huhn Bowl neu'});

    await service.syncNow();

    final counts = await outbox.watchCounts().first;
    expect((counts.pending, counts.rejected), (0, 1));
    expect(await outbox.nextBatch(), isEmpty);
    expect(await outbox.pendingItemFields(), isEmpty);
    final c = (await tablet.current())!;
    expect(c.item('huhn-bowl').allergens, {'D'});
    expect(c.item('huhn-bowl').name, 'Huhn Bowl neu');
  });

  test('Abruf mit allergens ["X"] wirft FormatException und ändert keinen '
      'Artikel', () async {
    final cursor = (await syncState.current()).pullCursor;
    server.change('items', 'huhn-bowl', {
      'allergens': ['X'],
      'name': 'Huhn Bowl neu',
    });
    final before = await db.select(db.itemRows).get();

    expect(
      () => server.page(cursor),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          'Unbekanntes Allergen: X',
        ),
      ),
    );
    await service.syncNow();

    expect(await db.select(db.itemRows).get(), before);
    expect((await syncState.current()).pullCursor, cursor);
    expect((await syncState.current()).lastError, isNotNull);
  });

  test('pull_full.json (heutige Form, mit oder ohne den Schlüssel) wird '
      'gelesen wie bisher', () {
    final full = _json('pull_full.json');
    final rows = [for (final r in full['items'] as List) r as Map<String, dynamic>];
    expect(rows, isNotEmpty);
    for (final row in rows) {
      final without = {...row}..remove('allergens');
      final withNull = {...without, 'allergens': null};
      final a = WireItem.fromJson(without);
      final b = WireItem.fromJson(withNull);
      expect(a.allergensPresent, isFalse);
      expect(a.allergens, isNull);
      expect(b.allergensPresent, isTrue);
      expect(b.allergens, isNull);
      for (final i in [a, b]) {
        expect(
          (
            i.id,
            i.name,
            i.priceCents,
            i.categoryId,
            i.taxRate.percent,
            i.depositCents,
            i.tags.length,
            i.info,
            i.templateId,
            i.favorite,
            i.inSale,
            i.position,
            i.archived,
            i.photo?.id,
          ),
          (
            row['id'],
            row['name'],
            row['priceCents'],
            row['categoryId'],
            row['taxPercent'],
            row['depositCents'],
            (row['tags'] as List).length,
            row['info'],
            row['templateId'],
            row['favorite'],
            row['inSale'],
            row['position'],
            row['archived'],
            (row['photo'] as Map?)?['id'],
          ),
        );
      }
      final listed = WireItem.fromJson({
        ...without,
        'allergens': ['G', 'A'],
      });
      expect(listed.allergensPresent, isTrue);
      expect(listed.allergens, {'A', 'G'});
    }
    // Die ganze Antwort liest sich, mit oder ohne den Schlüssel.
    final page = PullResponse.fromJson(full);
    expect(page.items, hasLength(rows.length));
    final withNull = PullResponse.fromJson({
      ...full,
      'items': [
        for (final r in rows) {...r, 'allergens': null},
      ],
    });
    expect([for (final i in withNull.items) i.allergensPresent], everyElement(isTrue));
    expect(
      () => WireItem.fromJson({...rows.first, 'allergens': 'A'}),
      throwsFormatException,
    );
  });
}
