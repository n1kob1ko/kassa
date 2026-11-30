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
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/menu_import.dart';

/// Kennzeichen als sortierter Text, weil Mengen in Records nicht nach Inhalt
/// verglichen werden.
String _tags(Item i) => (i.tags.map((t) => t.name).toList()..sort()).join(',');

void main() {
  // Zwei Datenbanken im Speicher sind in einzelnen Tests gewollt.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final demo = File('assets/demo/beispiel-imbiss.json').readAsStringSync();
  final demoOhneTeigtaschen = () {
    final json = jsonDecode(demo) as Map<String, dynamic>;
    (json['artikel'] as List).removeWhere(
      (a) => (a as Map)['id'] == 'teigtaschen',
    );
    return jsonEncode(json);
  }();

  late KassaDatabase db;
  late CatalogRepository repo;

  setUp(() async {
    db = KassaDatabase(NativeDatabase.memory());
    repo = CatalogRepository(db);
    await repo.importCatalog(parseMenuFile(demo));
  });
  tearDown(() => db.close());

  test('Einspielen und Lesen', () async {
    final c = (await repo.current())!;
    expect(c.items, hasLength(14));
    expect(c.templateOf(c.item('huhn-bowl'))!.groups, hasLength(4));
  });

  test('Katalog kommt unverändert wieder heraus', () async {
    final original = parseMenuFile(demo);
    final c = (await repo.current())!;
    expect(c.businessName, original.businessName);
    expect(c.staffSeeds, isEmpty);
    expect(
      c.categories.map((k) => (k.id, k.name, k.position)),
      original.categories.map((k) => (k.id, k.name, k.position)),
    );
    expect(
      c.items.map(
        (i) => (
          i.id,
          i.name,
          i.priceCents,
          i.categoryId,
          i.taxRate,
          i.depositCents,
          _tags(i),
          i.info,
          i.templateId,
          i.favorite,
          i.inSale,
          i.photoPath,
          i.position,
        ),
      ),
      original.items.map(
        (i) => (
          i.id,
          i.name,
          i.priceCents,
          i.categoryId,
          i.taxRate,
          i.depositCents,
          _tags(i),
          i.info,
          i.templateId,
          i.favorite,
          i.inSale,
          i.photoPath,
          i.position,
        ),
      ),
    );
    expect(c.templates.map((t) => t.id), original.templates.map((t) => t.id));
    for (var t = 0; t < original.templates.length; t++) {
      final a = c.templates[t], b = original.templates[t];
      expect(a.name, b.name);
      expect(
        a.groups.map((g) => (g.id, g.name, g.min, g.max)),
        b.groups.map((g) => (g.id, g.name, g.min, g.max)),
      );
      for (var g = 0; g < b.groups.length; g++) {
        expect(
          a.groups[g].options.map(
            (o) => (
              o.id,
              o.name,
              o.surchargeCents,
              o.isDefault,
              o.taxRate,
              o.depositCents,
            ),
          ),
          b.groups[g].options.map(
            (o) => (
              o.id,
              o.name,
              o.surchargeCents,
              o.isDefault,
              o.taxRate,
              o.depositCents,
            ),
          ),
        );
      }
    }
  });

  test('Optionen mit eigenem Steuersatz und Pfand bleiben erhalten', () async {
    final catalog = Catalog(
      business: BusinessInfo(name: 'X'),
      categories: const [Category(id: 'k', name: 'K', position: 0)],
      items: const [
        Item(
          id: 'a',
          name: 'A',
          priceCents: 100,
          categoryId: 'k',
          taxRate: TaxRate.special,
          depositCents: 50,
          tags: {ItemTag.vegan, ItemTag.spicy},
          info: 'Info',
          templateId: 't',
          position: 0,
        ),
      ],
      templates: const [
        ModifierTemplate(
          id: 't',
          name: 't',
          groups: [
            ModifierGroup(
              id: 't/g',
              name: 'g',
              min: 0,
              max: null,
              options: [
                ModifierOption(
                  id: 't/g/o',
                  name: 'o',
                  surchargeCents: 30,
                  isDefault: true,
                  taxRate: TaxRate.reduced2,
                  depositCents: 25,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    await repo.importCatalog(catalog);
    final c = (await repo.current())!;
    final i = c.item('a');
    expect(
      (i.taxRate, i.depositCents, _tags(i), i.info),
      (TaxRate.special, 50, 'spicy,vegan', 'Info'),
    );
    final g = c.templateOf(i)!.groups.single;
    expect(g.max, isNull);
    final o = g.options.single;
    expect(
      (o.taxRate, o.depositCents, o.isDefault, o.surchargeCents),
      (TaxRate.reduced2, 25, true, 30),
    );
  });

  test('nichts eingespielt: current und watch geben null', () async {
    final leer = KassaDatabase(NativeDatabase.memory());
    addTearDown(leer.close);
    final r = CatalogRepository(leer);
    expect(await r.current(), isNull);
    expect(await r.watch().first, isNull);
  });

  test('watch meldet das Einspielen', () async {
    final leer = KassaDatabase(NativeDatabase.memory());
    addTearDown(leer.close);
    final r = CatalogRepository(leer);
    final emitted = expectLater(
      r.watch(),
      emitsInOrder([isNull, isA<Catalog>()]),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await r.importCatalog(parseMenuFile(demo));
    await emitted;
  });

  test('erneutes Einspielen behält Favorit und Im-Verkauf, nimmt den Preis aus der Datei, legt fehlende Artikel still', () async {
    await repo.updateItem(
      'cola',
      favorite: true,
      inSale: false,
      priceCents: 310,
    );
    await repo.importCatalog(parseMenuFile(demoOhneTeigtaschen));
    final c = (await repo.current())!;
    expect(
      (
        c.item('cola').favorite,
        c.item('cola').inSale,
        c.item('cola').priceCents,
      ),
      (true, false, 290),
    );
    expect(c.items.any((i) => i.id == 'teigtaschen'), isFalse);
    final rows = await db
        .customSelect("SELECT archived FROM items WHERE id = 'teigtaschen'")
        .get();
    expect(rows.single.read<bool>('archived'), isTrue);
  });

  test(
    'ein stillgelegter Artikel ist nach erneutem Auftauchen wieder aktiv',
    () async {
      await repo.importCatalog(parseMenuFile(demoOhneTeigtaschen));
      await repo.importCatalog(parseMenuFile(demo));
      final c = (await repo.current())!;
      expect(c.items, hasLength(14));
      expect(c.items.any((i) => i.id == 'teigtaschen'), isTrue);
    },
  );

  test(
    'eine stillgelegte Kategorie ist nach erneutem Auftauchen wieder aktiv',
    () async {
      final original = parseMenuFile(demo);
      final weg = original.categories.last;
      final json = jsonDecode(demo) as Map<String, dynamic>;
      (json['kategorien'] as List).removeWhere(
        (k) => (k as Map)['id'] == weg.id,
      );
      (json['artikel'] as List).removeWhere(
        (a) => (a as Map)['kategorie'] == weg.id,
      );
      await repo.importCatalog(parseMenuFile(jsonEncode(json)));
      expect(
        (await repo.current())!.categories.any((k) => k.id == weg.id),
        isFalse,
      );

      await repo.importCatalog(original);
      final c = (await repo.current())!;
      expect(
        c.categories.map((k) => (k.id, k.position)),
        original.categories.map((k) => (k.id, k.position)),
      );
      expect(c.items, hasLength(original.items.length));
      final ids = c.categories.map((k) => k.id).toSet();
      expect(c.items.every((i) => ids.contains(i.categoryId)), isTrue);
    },
  );

  test('scheitert das Einspielen, bleibt der alte Stand', () async {
    final vorher = (await repo.current())!;
    final kaputt = Catalog(
      business: BusinessInfo(name: 'Anderer Betrieb'),
      categories: const [Category(id: 'k', name: 'K', position: 0)],
      items: const [
        Item(
          id: 'x',
          name: 'X',
          priceCents: 100,
          categoryId: 'gibt-es-nicht',
          taxRate: TaxRate.normal,
          position: 0,
        ),
      ],
      templates: const [],
    );
    await expectLater(repo.importCatalog(kaputt), throwsA(anything));
    final nachher = (await repo.current())!;
    expect(nachher.businessName, vorher.businessName);
    expect(
      nachher.categories.map((k) => k.id),
      vorher.categories.map((k) => k.id),
    );
    expect(
      nachher.items.map((i) => (i.id, i.priceCents)),
      vorher.items.map((i) => (i.id, i.priceCents)),
    );
    expect(
      nachher.templates.map((t) => t.id),
      vorher.templates.map((t) => t.id),
    );
  });

  test(
    'scheitert der Import mitten in der Transaktion, wird zurückgerollt',
    () async {
      // Die Prüfung vorab greift hier nicht: zwei Gruppen mit derselben
      // Kennung scheitern erst beim Schreiben, nachdem der Betrieb schon
      // geändert und alte Vorlagen gelöscht wurden.
      final vorher = (await repo.current())!;
      final kaputt = Catalog(
        business: BusinessInfo(name: 'Anderer Betrieb'),
        categories: const [Category(id: 'k', name: 'K', position: 0)],
        items: const [],
        templates: const [
          ModifierTemplate(
            id: 't',
            name: 't',
            groups: [
              ModifierGroup(id: 'g', name: 'g', min: 0, max: 1, options: []),
              ModifierGroup(id: 'g', name: 'g', min: 0, max: 1, options: []),
            ],
          ),
        ],
      );
      await expectLater(repo.importCatalog(kaputt), throwsA(anything));
      final nachher = (await repo.current())!;
      expect(nachher.businessName, vorher.businessName);
      expect(nachher.items, hasLength(14));
      expect(nachher.templates, hasLength(vorher.templates.length));
    },
  );

  test('updateItem', () async {
    await repo.updateItem('cola', priceCents: 320, tags: {ItemTag.vegan});
    final cola = (await repo.current())!.item('cola');
    expect(cola.priceCents, 320);
    expect(cola.tags, {ItemTag.vegan});
  });

  test('updateItem ändert nur die angegebenen Felder', () async {
    final vorher = (await repo.current())!.item('cola');
    await repo.updateItem('cola', depositCents: 25);
    final nachher = (await repo.current())!.item('cola');
    expect(nachher.depositCents, 25);
    expect(
      (nachher.priceCents, nachher.inSale, nachher.favorite, _tags(nachher)),
      (vorher.priceCents, vorher.inSale, vorher.favorite, _tags(vorher)),
    );
  });

  test('updateItem mit unbekannter Kennung wirft StateError', () async {
    await expectLater(
      repo.updateItem('gibt-es-nicht', priceCents: 1),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'Einspielen speichert die Betriebsdaten, neues Einspielen ersetzt sie',
    () async {
      final first = (await repo.current())!.business;
      expect(first.addressLines, ['Musterstraße 1', '1010 Wien']);
      expect(first.vatId, 'ATU12345678');
      expect(first.receiptFooter, 'Danke und bis bald!');

      final json = jsonDecode(demo) as Map<String, dynamic>
        ..['adresse'] = ['Andere Gasse 2']
        ..remove('uid')
        ..remove('bon_ende');
      await repo.importCatalog(parseMenuFile(jsonEncode(json)));
      final second = (await repo.current())!.business;
      expect(second.name, 'Beispiel-Imbiss');
      expect(second.addressLines, ['Andere Gasse 2']);
      expect(second.vatId, isNull);
      expect(second.receiptFooter, isNull);

      json.remove('adresse');
      await repo.importCatalog(parseMenuFile(jsonEncode(json)));
      expect((await repo.current())!.business.addressLines, isEmpty);
    },
  );

  group('Artikel-Änderungen für den Server', () {
    final changedAt = DateTime(2026, 11, 19, 8, 10);
    late OutboxRepository outbox;
    late CatalogRepository synced;

    Future<void> pairTablet() => SyncStateRepository(db).saveRegister(
      registerId: 'r-1',
      registerName: 'Kassa 1',
      businessId: 'b-1',
    );

    Future<List<(String, String, String, DateTime?)>> pending() async => [
      for (final e in await outbox.nextBatch())
        if (e.kind == 'item_change') (e.ref, e.field!, e.value!, e.changedAt),
    ];

    setUp(() {
      outbox = OutboxRepository(db);
      synced = CatalogRepository(db, clock: FixedClock(changedAt));
    });

    test('gekoppelt: Preis ändern schreibt genau einen Eintrag priceCents mit Zeitpunkt', () async {
      await pairTablet();
      await synced.updateItem('cola', priceCents: 310);
      expect(await pending(), [('cola', 'priceCents', '310', changedAt)]);
      expect(
        (await repo.current())!.item('cola').priceCents,
        310,
        reason: 'der Artikel selbst ist geschrieben',
      );
    });

    test(
      'alle fünf Felder zusammen: ein Eintrag je Feld, Kennzeichen als Liste',
      () async {
        await pairTablet();
        final before = (await repo.current())!.item('cola');
        await synced.updateItem(
          'cola',
          priceCents: before.priceCents + 10,
          favorite: !before.favorite,
          tags: {ItemTag.vegan, ItemTag.spicy},
          depositCents: before.depositCents + 5,
          inSale: !before.inSale,
        );
        final rows = await pending();
        expect(
          {for (final r in rows) r.$2},
          {'priceCents', 'favorite', 'tags', 'depositCents', 'inSale'},
        );
        expect(rows.every((r) => r.$4 == changedAt), isTrue);
        expect(rows.firstWhere((r) => r.$2 == 'tags').$3, '["spicy","vegan"]');
        expect(
          rows.firstWhere((r) => r.$2 == 'favorite').$3,
          '${!before.favorite}',
        );
      },
    );

    test(
      'gekoppelt: Preis und Favorit zusammen ergeben zwei Einträge',
      () async {
        await pairTablet();
        final before = (await repo.current())!.item('cola');
        await synced.updateItem(
          'cola',
          priceCents: before.priceCents + 10,
          favorite: !before.favorite,
          inSale: before.inSale,
          depositCents: before.depositCents,
        );
        expect([for (final r in await pending()) r.$2]..sort(), [
          'favorite',
          'priceCents',
        ]);
      },
    );

    test('gleicher Wert noch einmal: kein Eintrag', () async {
      await pairTablet();
      final before = (await repo.current())!.item('cola');
      await synced.updateItem(
        'cola',
        priceCents: before.priceCents,
        inSale: before.inSale,
        favorite: before.favorite,
        depositCents: before.depositCents,
        tags: before.tags,
      );
      expect(await pending(), isEmpty);
    });

    test('nicht gekoppelt: kein Eintrag', () async {
      await synced.updateItem('cola', priceCents: 310);
      expect(await pending(), isEmpty);
      expect((await repo.current())!.item('cola').priceCents, 310);
    });

    test('Artikel fehlt: StateError, kein Eintrag', () async {
      await pairTablet();
      await expectLater(
        synced.updateItem('gibt-es-nicht', priceCents: 1),
        throwsA(isA<StateError>()),
      );
      expect(await pending(), isEmpty);
    });

    test('zweite Preisänderung ersetzt die wartende erste', () async {
      await pairTablet();
      await synced.updateItem('cola', priceCents: 310);
      await synced.updateItem('cola', priceCents: 320);
      expect(await pending(), [('cola', 'priceCents', '320', changedAt)]);
    });
  });

  test(
    'Einspielen behält alte Übersetzungen und überschreibt genannte',
    () async {
      await db
          .into(db.translationRows)
          .insert(
            TranslationRowsCompanion.insert(
              source: 'Cola 0,33 l',
              valuesJson: '{"en":"Cola","tr":"Kola"}',
            ),
          );
      await db
          .into(db.translationRows)
          .insert(
            TranslationRowsCompanion.insert(
              source: 'Wasser',
              valuesJson: '{"en":"Water"}',
            ),
          );
      final json = jsonDecode(demo) as Map<String, dynamic>;
      json['uebersetzungen'] = {
        'Cola 0,33 l': {'en': 'Soda', 'zh': '可乐'},
        'Bowls': {'en': 'Rice bowls'},
      };
      await repo.importCatalog(parseMenuFile(jsonEncode(json)));
      final d = await TranslationRepository(db).current();
      expect(d.entries, {
        'Cola 0,33 l': {'en': 'Soda', 'tr': 'Kola', 'zh': '可乐'},
        'Wasser': {'en': 'Water'},
        'Bowls': {'en': 'Rice bowls'},
      });
    },
  );

  test('Einspielen ohne Übersetzungen lässt das Wörterbuch', () async {
    await TranslationRepository(db).upsert({
      'Cola 0,33 l': {'en': 'Soda'},
    });
    await repo.importCatalog(parseMenuFile(demo));
    expect((await TranslationRepository(db).current()).entries, {
      'Cola 0,33 l': {'en': 'Soda'},
    });
  });

  test('Artikel aus 1.14.0 liest sich mit allergens == null; "" liest sich '
      'als leere Menge; "A,G" als {A, G}', () async {
    final before = (await repo.current())!;
    expect([for (final i in before.items) i.allergens], everyElement(isNull));
    // Die Spalte von Hand gesetzt: geschrieben wird sie erst in Task 7.
    await db.customStatement(
      "UPDATE items SET allergens = '' WHERE id = 'cola'",
    );
    await db.customStatement(
      "UPDATE items SET allergens = 'A,G' WHERE id = 'huhn-bowl'",
    );
    await db.customStatement(
      "UPDATE items SET allergens = 'X,g' WHERE id = 'teigtaschen'",
    );
    await db.customStatement(
      "UPDATE items SET allergens = 'X,A' WHERE id = 'limonade'",
    );
    final c = (await repo.current())!;
    expect(c.item('cola').allergens, isEmpty);
    expect(c.item('cola').allergens, isNotNull);
    expect(c.item('huhn-bowl').allergens, {'A', 'G'});
    // "X,g" hat keinen bekannten Buchstaben: nicht erfasst. "keine" kommt nur
    // aus dem leeren Text.
    expect(c.item('teigtaschen').allergens, isNull);
    // Unbekannte Buchstaben fallen neben bekannten weg.
    expect(c.item('limonade').allergens, {'A'});
    expect(
      [
        for (final i in c.items)
          if (!{'cola', 'huhn-bowl', 'teigtaschen', 'limonade'}.contains(i.id))
            i.allergens,
      ],
      everyElement(isNull),
    );
    // copyWith reicht den Wert durch.
    expect(c.item('huhn-bowl').copyWith(name: 'Bowl').allergens, {'A', 'G'});
  });
}
