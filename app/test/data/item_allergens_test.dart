// Stufe 3b, Task 7: die Allergene eines Artikels in der Datenbank des
// Tablets und der Eintrag "noch zu senden" (Spec 5.3 "Abgleich", 5.5).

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
import 'package:kassa/domain/menu_import.dart';
import 'package:kassa/sync/push_wire.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final demo = File('assets/demo/beispiel-imbiss.json').readAsStringSync();
  final shared =
      jsonDecode(
            File('../shared/fixtures/sync/item_allergens.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  final changedAt = DateTime(2026, 11, 30, 9);

  late KassaDatabase db;
  late FixedClock clock;
  late CatalogRepository repo;
  late OutboxRepository outbox;

  setUp(() async {
    db = KassaDatabase(NativeDatabase.memory());
    clock = FixedClock(changedAt);
    repo = CatalogRepository(db, clock: clock);
    outbox = OutboxRepository(db);
    await repo.importCatalog(parseMenuFile(demo));
  });
  tearDown(() => db.close());

  Future<void> pairTablet() => SyncStateRepository(db).saveRegister(
    registerId: 'r-1',
    registerName: 'Kassa 1',
    businessId: 'b-1',
  );

  Future<Set<String>?> allergensOf(String id) async =>
      (await repo.current())!.item(id).allergens;

  Future<List<(String, String, String, DateTime?)>> pending() async => [
    for (final e in await outbox.nextBatch())
      if (e.kind == 'item_change') (e.ref, e.field!, e.value!, e.changedAt),
  ];

  test('setItemAllergens({A, G}) → lesen {A, G}; ({}) → {}; (null) → null; '
      'nach Neustart der Datenbank gleich', () async {
    await repo.setItemAllergens('cola', {'G', 'A'});
    expect(await allergensOf('cola'), {'A', 'G'});
    await repo.setItemAllergens('cola', {});
    expect(await allergensOf('cola'), isNotNull);
    expect(await allergensOf('cola'), isEmpty);
    await repo.setItemAllergens('cola', null);
    expect(await allergensOf('cola'), isNull);

    final dir = Directory.systemTemp.createTempSync('kassa_allergene_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/kassa.sqlite');
    var disk = KassaDatabase(NativeDatabase(file));
    var onDisk = CatalogRepository(disk);
    await onDisk.importCatalog(parseMenuFile(demo));
    await onDisk.setItemAllergens('cola', {'G', 'A'});
    await onDisk.setItemAllergens('huhn-bowl', {});
    await disk.close();

    disk = KassaDatabase(NativeDatabase(file));
    onDisk = CatalogRepository(disk);
    final c = (await onDisk.current())!;
    expect(c.item('cola').allergens, {'A', 'G'});
    expect(c.item('huhn-bowl').allergens, isNotNull);
    expect(c.item('huhn-bowl').allergens, isEmpty);
    expect(c.item('teigtaschen').allergens, isNull);
    final rows = await disk
        .customSelect(
          "SELECT id, allergens FROM items WHERE id IN ('cola', 'huhn-bowl') "
          'ORDER BY id',
        )
        .get();
    expect(
      [for (final r in rows) (r.read<String>('id'), r.read<String?>('allergens'))],
      [('cola', 'A,G'), ('huhn-bowl', '')],
    );
    await disk.close();
  });

  test('unbekannter Artikel wirft StateError', () async {
    await pairTablet();
    await expectLater(
      repo.setItemAllergens('gibt-es-nicht', {'A'}),
      throwsA(isA<StateError>()),
    );
    expect(await pending(), isEmpty);
  });

  test('gekoppelt: je Änderung ein Eintrag mit field allergens und value '
      '["A","G"], [] und null (JSON-Text "null")', () async {
    await pairTablet();
    await repo.setItemAllergens('cola', {'G', 'A'});
    expect(await pending(), [('cola', 'allergens', '["A","G"]', changedAt)]);
    final first = (await outbox.nextBatch()).single;
    await outbox.remove(first.id, rev: first.rev);

    await repo.setItemAllergens('cola', {});
    expect(await pending(), [('cola', 'allergens', '[]', changedAt)]);
    final second = (await outbox.nextBatch()).single;
    await outbox.remove(second.id, rev: second.rev);

    await repo.setItemAllergens('cola', null);
    expect(await pending(), [('cola', 'allergens', 'null', changedAt)]);
    expect(await outbox.pendingItemFields(), {
      'cola': {'allergens'},
    });
  });

  test('gleicher Wert noch einmal schreibt keinen Eintrag; {} nach null '
      'schreibt einen', () async {
    await pairTablet();
    // Am Anfang nicht erfasst: null noch einmal ändert nichts.
    await repo.setItemAllergens('cola', null);
    expect(await pending(), isEmpty);

    await repo.setItemAllergens('cola', {'A', 'G'});
    final first = (await outbox.nextBatch()).single;
    await outbox.remove(first.id, rev: first.rev);
    await repo.setItemAllergens('cola', {'G', 'A'});
    expect(await pending(), isEmpty);

    await repo.setItemAllergens('cola', null);
    final second = (await outbox.nextBatch()).single;
    await outbox.remove(second.id, rev: second.rev);
    await repo.setItemAllergens('cola', {});
    expect(await pending(), [('cola', 'allergens', '[]', changedAt)]);
    await repo.setItemAllergens('cola', {});
    expect(await pending(), hasLength(1));
  });

  test('nicht gekoppelt: kein Eintrag', () async {
    await repo.setItemAllergens('cola', {'A'});
    await repo.setItemAllergens('huhn-bowl', {});
    expect(await pending(), isEmpty);
    expect(await allergensOf('cola'), {'A'});
  });

  test('der Eintrag wird als {"change": {"field": "allergens", "value": null, '
      '…}} gesendet (push_wire)', () async {
    await pairTablet();
    final payloads = PushPayloads(db);
    final steps = shared['push'] as List<dynamic>;
    expect(steps, hasLength(3));
    for (final step in steps.cast<Map<String, dynamic>>()) {
      final change = step['change'] as Map<String, dynamic>;
      final value = change['value'] as List<dynamic>?;
      clock.value = DateTime.parse(change['changedAt'] as String);
      await repo.setItemAllergens(
        change['itemId'] as String,
        value == null ? null : {for (final l in value) l as String},
      );
      final entry = (await outbox.nextBatch()).single;
      final body = await payloads.build(entry);
      expect(body, {...step, 'seq': entry.id});
      await outbox.remove(entry.id, rev: entry.rev);
    }
    // Der Wert null geht ausdrücklich hinaus, nicht als fehlender Schlüssel.
    await repo.setItemAllergens('cola', {'A'});
    final a = (await outbox.nextBatch()).single;
    await outbox.remove(a.id, rev: a.rev);
    await repo.setItemAllergens('cola', null);
    final entry = (await outbox.nextBatch()).single;
    expect(entry.value, 'null');
    final change = (await payloads.build(entry))!['change']! as Map;
    expect(change.containsKey('value'), isTrue);
    expect(change['value'], isNull);
    expect(change['field'], 'allergens');
  });

  test('addItemChange (alt) schreibt dieselbe Zeile wie vorher', () async {
    final at = DateTime(2026, 11, 19, 8, 10);
    await outbox.addItemChange(
      itemId: 'cola',
      field: 'priceCents',
      value: 300,
      changedAt: at,
    );
    await outbox.addItemChange(
      itemId: 'cola',
      field: 'priceCents',
      value: 310,
      changedAt: at,
    );
    await outbox.addItemChange(
      itemId: 'cola',
      field: 'tags',
      value: ['spicy', 'vegan'],
      changedAt: at,
    );
    await outbox.addItemChange(
      itemId: 'cola',
      field: 'inSale',
      value: false,
      changedAt: at,
    );
    final rows = await (db.select(db.outboxRows)).get();
    expect(
      [
        for (final r in rows)
          (r.kind, r.ref, r.field, r.value, r.changedAt, r.state, r.rev),
      ],
      [
        ('item_change', 'cola', 'priceCents', '310', at, 'pending', 0),
        ('item_change', 'cola', 'tags', '["spicy","vegan"]', at, 'pending', 0),
        ('item_change', 'cola', 'inSale', 'false', at, 'pending', 0),
      ],
    );
  });
}
