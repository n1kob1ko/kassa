import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/menu_import.dart';
import 'package:kassa/sync/push_wire.dart';

/// 1.22.0: Artikel und Kategorien am Tablet anlegen, ändern, entfernen
/// (Spec 2026-12-29-artikel-selbst-verwalten, Abschnitte 7 und 8).
void main() {
  final demo = File('assets/demo/beispiel-imbiss.json').readAsStringSync();
  final at = DateTime.utc(2026, 12, 29, 11);

  late KassaDatabase db;
  late CatalogRepository repo;
  late OutboxRepository outbox;

  setUp(() async {
    db = KassaDatabase(NativeDatabase.memory());
    repo = CatalogRepository(db, clock: FixedClock(at));
    outbox = OutboxRepository(db);
    await repo.importCatalog(parseMenuFile(demo));
  });
  tearDown(() => db.close());

  Future<void> pairTablet() => SyncStateRepository(
    db,
  ).saveRegister(registerId: 'r-1', registerName: 'Kassa 1', businessId: 'b-1');

  Future<List<(String, String, String?, String?)>> pending() async => [
    for (final e in await outbox.nextBatch())
      if (OutboxRepository.catalogKinds.contains(e.kind))
        (e.kind, e.ref, e.field, e.value),
  ];

  Future<ItemRow> rowOf(String id) =>
      (db.select(db.itemRows)..where((t) => t.id.equals(id))).getSingle();

  group('Bausteine', () {
    test(
      'newCatalogId: k- und 12 Zeichen aus a-z0-9, zwei sind verschieden',
      () {
        final id = newCatalogId(Random(1));
        expect(id, matches(RegExp(r'^k-[a-z0-9]{12}$')));
        expect(newCatalogId(), isNot(newCatalogId()));
      },
    );

    test('cleanCatalogName kürzt, lehnt leer und über 60 Zeichen ab', () {
      expect(cleanCatalogName('  Mango Lassi '), 'Mango Lassi');
      expect(cleanCatalogName('   '), isNull);
      expect(cleanCatalogName('a' * 60), 'a' * 60);
      expect(cleanCatalogName('a' * 61), isNull);
    });

    test('usualTaxRate: häufigster, bei Gleichstand der höhere, leer 20', () {
      Item i(TaxRate r) => Item(
        id: 'x',
        name: 'x',
        priceCents: 1,
        categoryId: 'k',
        taxRate: r,
        position: 0,
      );
      expect(usualTaxRate([]), TaxRate.normal);
      expect(
        usualTaxRate([
          i(TaxRate.reduced1),
          i(TaxRate.reduced1),
          i(TaxRate.normal),
        ]),
        TaxRate.reduced1,
      );
      expect(
        usualTaxRate([i(TaxRate.reduced1), i(TaxRate.reduced2)]),
        TaxRate.reduced2,
      );
    });
  });

  group('nicht gekoppelt', () {
    test('createItem: am Ende der Kategorie, im Verkauf, origin kassa, '
        'nichts zu senden', () async {
      final id = await repo.createItem(
        name: ' Mango Lassi ',
        priceCents: 450,
        categoryId: 'getraenke',
        taxRate: TaxRate.reduced1,
      );
      final c = (await repo.current())!;
      final item = c.item(id);
      expect(item.name, 'Mango Lassi');
      expect(item.priceCents, 450);
      expect(item.taxRate, TaxRate.reduced1);
      expect(item.inSale, isTrue);
      expect(item.favorite, isFalse);
      expect(item.allergens, isNull);
      expect(c.items.last.id, id);
      expect((await rowOf(id)).origin, 'kassa');
      expect(await pending(), isEmpty);
    });

    test('createItem lehnt leeren Namen, negativen Preis und unbekannte '
        'oder entfernte Kategorie ab', () async {
      Future<String> make({
        String name = 'X',
        int cents = 1,
        String cat = 'bowls',
      }) => repo.createItem(
        name: name,
        priceCents: cents,
        categoryId: cat,
        taxRate: TaxRate.normal,
      );
      await expectLater(make(name: ' '), throwsArgumentError);
      await expectLater(make(cents: -1), throwsArgumentError);
      await expectLater(make(cents: 10000000), throwsArgumentError);
      await expectLater(make(cat: 'gibt-es-nicht'), throwsArgumentError);
      final k = await repo.createCategory('Leer');
      await repo.updateCategory(k, archived: true);
      await expectLater(make(cat: k), throwsArgumentError);
    });

    test(
      'updateItem: Name, Satz, Kategorie, entfernen und zurückholen',
      () async {
        await repo.updateItem(
          'cola',
          name: 'Cola Zero',
          taxRate: TaxRate.reduced1,
          categoryId: 'snacks',
        );
        var item = (await repo.current())!.item('cola');
        expect(
          (item.name, item.taxRate, item.categoryId),
          ('Cola Zero', TaxRate.reduced1, 'snacks'),
        );

        await repo.updateItem('cola', archived: true);
        expect(
          (await repo.current())!.items.any((i) => i.id == 'cola'),
          isFalse,
        );
        expect(
          (await repo.watchArchivedItems('snacks').first).map((a) => a.id),
          ['cola'],
        );
        await repo.updateItem('cola', archived: false);
        item = (await repo.current())!.item('cola');
        expect(item.categoryId, 'snacks');
        expect(await repo.watchArchivedItems('snacks').first, isEmpty);
      },
    );

    test('updateItem: leerer Name und unbekannte Kategorie werfen', () async {
      await expectLater(repo.updateItem('cola', name: ''), throwsArgumentError);
      await expectLater(
        repo.updateItem('cola', categoryId: 'nix'),
        throwsArgumentError,
      );
    });

    test('Kategorie: anlegen am Ende, umbenennen, entfernen nur ohne aktive '
        'Artikel', () async {
      final k = await repo.createCategory('Desserts');
      var c = (await repo.current())!;
      expect(c.categories.last.id, k);
      expect(c.categories.last.name, 'Desserts');
      await repo.updateCategory(k, name: 'Nachspeisen');
      final id = await repo.createItem(
        name: 'Eis',
        priceCents: 300,
        categoryId: k,
        taxRate: TaxRate.reduced1,
      );
      expect(await repo.activeItemCount(k), 1);
      await expectLater(
        repo.updateCategory(k, archived: true),
        throwsStateError,
      );
      await repo.updateItem(id, archived: true);
      await repo.updateCategory(k, archived: true);
      c = (await repo.current())!;
      expect(c.categories.any((x) => x.id == k), isFalse);
    });

    test('Einspielen der Datei: Selbstangelegtes bleibt, auch eine '
        'Kategorie der Datei mit aktivem Kassa-Artikel', () async {
      final k = await repo.createCategory('Desserts');
      final eis = await repo.createItem(
        name: 'Eis',
        priceCents: 300,
        categoryId: k,
        taxRate: TaxRate.reduced1,
      );
      final lassi = await repo.createItem(
        name: 'Lassi',
        priceCents: 450,
        categoryId: 'getraenke',
        taxRate: TaxRate.normal,
      );
      final json = jsonDecode(demo) as Map<String, dynamic>;
      (json['kategorien'] as List).removeWhere(
        (x) => (x as Map)['id'] == 'getraenke',
      );
      (json['artikel'] as List).removeWhere(
        (x) => (x as Map)['kategorie'] == 'getraenke',
      );
      await repo.importCatalog(parseMenuFile(jsonEncode(json)));
      final c = (await repo.current())!;
      expect(c.items.map((i) => i.id), containsAll([eis, lassi]));
      expect(c.items.any((i) => i.id == 'cola'), isFalse);
      expect(c.categories.map((x) => x.id), containsAll([k, 'getraenke']));
    });
  });

  group('gekoppelt', () {
    setUp(pairTablet);

    test('neue Kategorie und Artikel: category_create vor item_create; '
        'das Paket trägt den Stand der Zeile beim Senden', () async {
      final k = await repo.createCategory('Desserts');
      final id = await repo.createItem(
        name: 'Eis',
        priceCents: 300,
        categoryId: k,
        taxRate: TaxRate.reduced1,
      );
      // Vor dem Senden noch geändert: das Anlegen sendet den neuen Preis mit,
      // die Änderung geht zusätzlich als item_change.
      await repo.updateItem(id, priceCents: 350);
      expect(await pending(), [
        ('category_create', k, null, null),
        ('item_create', id, null, '{"categoryId":"$k"}'),
        ('item_change', id, 'priceCents', '350'),
      ]);
      final entries = await outbox.nextBatch();
      final wire = PushPayloads(db);
      final created = await wire.build(entries[1]);
      expect(created, {
        'seq': entries[1].id,
        'kind': 'item_create',
        'item': {
          'id': id,
          'name': 'Eis',
          'priceCents': 350,
          'categoryId': k,
          'taxPercent': 10,
          'depositCents': 0,
          'tags': <String>[],
          'position': (await rowOf(id)).position,
          'createdAt': '2026-12-29T11:00:00.000Z',
        },
      });
      expect((await wire.build(entries[0]))!['category'], {
        'id': k,
        'name': 'Desserts',
        'position': 4,
        'createdAt': '2026-12-29T11:00:00.000Z',
      });
    });

    test('verschoben in eine später angelegte Kategorie: item_create trägt '
        'die Kategorie beim Anlegen, die Verschiebung kommt danach', () async {
      final id = await repo.createItem(
        name: 'Eis',
        priceCents: 300,
        categoryId: 'getraenke',
        taxRate: TaxRate.reduced1,
      );
      final k = await repo.createCategory('Desserts');
      await repo.updateItem(id, categoryId: k);
      final entries = await outbox.nextBatch();
      expect(
        [for (final e in entries) e.kind],
        ['item_create', 'category_create', 'item_change'],
      );
      final wire = PushPayloads(db);
      expect(
        ((await wire.build(entries[0]))!['item']! as Map)['categoryId'],
        'getraenke',
      );
      expect(
        (await wire.build(entries[2]))!['change'],
        containsPair('value', k),
      );
    });

    test('Name, Satz, Kategorie, entfernen gehen als item_change; derselbe '
        'Wert schreibt nichts', () async {
      final same = (await repo.current())!.item('cola');
      await repo.updateItem(
        'cola',
        name: ' ${same.name} ',
        taxRate: same.taxRate,
      );
      expect(await pending(), isEmpty);
      await repo.updateItem(
        'cola',
        name: 'Cola Zero',
        taxRate: TaxRate.reduced1,
        categoryId: 'snacks',
        archived: true,
      );
      expect(await pending(), [
        ('item_change', 'cola', 'name', '"Cola Zero"'),
        ('item_change', 'cola', 'taxPercent', '10'),
        ('item_change', 'cola', 'categoryId', '"snacks"'),
        ('item_change', 'cola', 'archived', 'true'),
      ]);
    });

    test('Kategorie umbenennen und entfernen: category_change, je Feld die '
        'neueste', () async {
      await repo.updateCategory('getraenke', name: 'Drinks');
      await repo.updateCategory('getraenke', name: 'Getränke & mehr');
      final k = await repo.createCategory('Leer');
      await repo.updateCategory(k, archived: true);
      final entries = await outbox.nextBatch();
      expect(await pending(), [
        ('category_change', 'getraenke', 'name', '"Getränke & mehr"'),
        ('category_create', k, null, null),
        ('category_change', k, 'archived', 'true'),
      ]);
      expect((await PushPayloads(db).build(entries.first))!['change'], {
        'categoryId': 'getraenke',
        'field': 'name',
        'value': 'Getränke & mehr',
        'changedAt': '2026-12-29T11:00:00.000Z',
      });
    });

    test('clearItemChanges wirft auch Anlegen und Kategorien weg', () async {
      final k = await repo.createCategory('Desserts');
      await repo.createItem(
        name: 'Eis',
        priceCents: 300,
        categoryId: k,
        taxRate: TaxRate.reduced1,
      );
      await repo.updateCategory('getraenke', name: 'Drinks');
      await outbox.clearItemChanges();
      expect(await pending(), isEmpty);
    });

    test(
      'ein gelöschter neuer Artikel (Zeile weg) wird nicht gesendet',
      () async {
        final id = await repo.createItem(
          name: 'Eis',
          priceCents: 300,
          categoryId: 'suesses',
          taxRate: TaxRate.reduced1,
        );
        await (db.delete(db.itemRows)..where((t) => t.id.equals(id))).go();
        final e = (await outbox.nextBatch()).single;
        expect(await PushPayloads(db).build(e), isNull);
      },
    );
  });

  test('origin bleibt beim Einfügen ohne Angabe menu', () async {
    await db
        .into(db.categoryRows)
        .insert(
          CategoryRowsCompanion.insert(
            id: 'x',
            name: 'X',
            position: 9,
            archived: const Value(false),
          ),
        );
    final row = await (db.select(
      db.categoryRows,
    )..where((t) => t.id.equals('x'))).getSingle();
    expect(row.origin, 'menu');
  });
}
