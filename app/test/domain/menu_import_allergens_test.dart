// Stufe 3b, Task 7: der Schlüssel `allergene` der Speisekarten-Datei und das
// Einspielen am Tablet (Spec 5.3 "Woher sie kommen").

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/domain/allergen.dart';
import 'package:kassa/domain/menu_import.dart';

const _root = '../shared/fixtures/menu';

String _input(String name) => File('$_root/inputs/$name').readAsStringSync();

Map<String, dynamic> _expected(String name) =>
    jsonDecode(File('$_root/expected/$name').readAsStringSync())
        as Map<String, dynamic>;

/// Eine Datei mit einem Artikel `bowl`; [allergene] ist der rohe Wert des
/// Schlüssels als JSON, ohne ihn fehlt der Schlüssel.
String _file({String? allergene, String id = 'bowl'}) =>
    '''{"betrieb":"Beispiel-Gasthaus","kategorien":[{"id":"k","name":"K"}],
    "artikel":[{"id":"$id","name":"Bowl","preis_cent":990,"kategorie":"k",
    "mwst":10${allergene == null ? '' : ',"allergene":$allergene'}}]}''';

Matcher _problems(List<String> problems) => throwsA(
  isA<MenuImportException>().having((e) => e.problems, 'problems', problems),
);

void main() {
  test('gemeinsame Datei allergene.json: Mengen wie expected, der fünfte '
      'Artikel ist nicht in allergensGiven und hat null', () {
    final c = parseMenuFile(_input('allergene.json'));
    final items = (_expected('allergene.json')['menu'] as Map)['items'] as List;
    expect(c.items, hasLength(5));
    expect(items, hasLength(5));
    for (final (n, raw) in items.indexed) {
      final e = raw as Map<String, dynamic>;
      final item = c.items[n];
      expect(item.id, e['id']);
      if (e.containsKey('allergens')) {
        expect(c.allergensGiven, contains(item.id));
        expect(item.allergens, isNotNull, reason: item.id);
        expect(sortedAllergens(item.allergens!), e['allergens']);
      } else {
        expect(c.allergensGiven, isNot(contains(item.id)));
        expect(item.allergens, isNull, reason: item.id);
      }
    }
    expect(
      [for (final i in c.items) i.allergens == null ? null : sortedAllergens(i.allergens!)],
      [
        ['A', 'F', 'N'],
        ['A', 'G'],
        <String>[],
        <String>[],
        null,
      ],
    );
    expect(c.allergensGiven, hasLength(4));
    expect(c.items.last.id, isNot(isIn(c.allergensGiven)));
  });

  test('gemeinsame Datei fehler-allergen-unbekannt.json: problems wie '
      'expected', () {
    final expected = _expected('fehler-allergen-unbekannt.json');
    expect(expected['problems'], [
      'Artikel "huhn-bowl": Allergen "X" kennt die Kassa nicht.',
    ]);
    expect(
      () => parseMenuFile(_input('fehler-allergen-unbekannt.json')),
      _problems((expected['problems'] as List).cast<String>()),
    );
  });

  test('Wert 5, Wert {"a":1} und Liste ["A", 5] sind Fehler; "a;c g" ergibt '
      '{A, C, G}; "KEINE" ergibt {}', () {
    expect(
      () => parseMenuFile(_file(allergene: '5')),
      _problems(['Artikel "bowl": Allergen "5" kennt die Kassa nicht.']),
    );
    expect(
      () => parseMenuFile(_file(allergene: '{"a":1}')),
      throwsA(
        isA<MenuImportException>().having(
          (e) => e.problems.single,
          'problem',
          allOf(
            startsWith('Artikel "bowl": Allergen "'),
            endsWith('" kennt die Kassa nicht.'),
          ),
        ),
      ),
    );
    expect(
      () => parseMenuFile(_file(allergene: '["A", 5]')),
      _problems(['Artikel "bowl": Allergen "5" kennt die Kassa nicht.']),
    );
    expect(
      () => parseMenuFile(_file(allergene: '"A, Q"')),
      _problems(['Artikel "bowl": Allergen "Q" kennt die Kassa nicht.']),
    );

    expect(parseMenuFile(_file(allergene: '"a;c g"')).items.single.allergens, {
      'A',
      'C',
      'G',
    });
    final keine = parseMenuFile(_file(allergene: '"KEINE"'));
    expect(keine.items.single.allergens, isNotNull);
    expect(keine.items.single.allergens, isEmpty);
    expect(keine.allergensGiven, {'bowl'});
    final leer = parseMenuFile(_file(allergene: '[]'));
    expect(leer.items.single.allergens, isEmpty);
    expect(leer.allergensGiven, {'bowl'});
    final nul = parseMenuFile(_file(allergene: 'null'));
    expect(nul.items.single.allergens, isNull);
    expect(nul.allergensGiven, isEmpty);

    expect(parseAllergenInput(' A, c ;G  '), {'A', 'C', 'G'});
    expect(parseAllergenInput(['g', ' A ']), {'A', 'G'});
    expect(parseAllergenInput('Keine'), isEmpty);
    expect(parseAllergenInput('  '), isEmpty);
    expect(
      () => parseAllergenInput('A, X'),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', 'X')),
    );
    expect(
      () => parseAllergenInput(5),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', '5')),
    );
  });

  group('importCatalog', () {
    late KassaDatabase db;
    late CatalogRepository repo;

    setUp(() async {
      db = KassaDatabase(NativeDatabase.memory());
      repo = CatalogRepository(db);
      await repo.importCatalog(parseMenuFile(_input('allergene.json')));
    });
    tearDown(() => db.close());

    Future<Set<String>?> allergensOf(String id) async =>
        (await repo.current())!.item(id).allergens;

    test('Datei ohne Schlüssel lässt {A, G} und {} am Artikel stehen; ein '
        'neuer Artikel hat null', () async {
      expect(await allergensOf('kaesespaetzle'), {'A', 'G'});
      expect(await allergensOf('salat'), isEmpty);
      final json = jsonDecode(_input('allergene.json')) as Map<String, dynamic>;
      final artikel = json['artikel'] as List;
      for (final a in artikel) {
        (a as Map).remove('allergene');
      }
      artikel.add({
        'id': 'apfelstrudel',
        'name': 'Apfelstrudel',
        'preis_cent': 450,
        'kategorie': 'speisen',
        'mwst': 10,
      });
      final ohne = parseMenuFile(jsonEncode(json));
      expect(ohne.allergensGiven, isEmpty);
      await repo.importCatalog(ohne);

      expect(await allergensOf('schnitzel'), {'A', 'F', 'N'});
      expect(await allergensOf('kaesespaetzle'), {'A', 'G'});
      expect(await allergensOf('salat'), isNotNull);
      expect(await allergensOf('salat'), isEmpty);
      expect(await allergensOf('wasser'), isEmpty);
      expect(await allergensOf('tagessuppe'), isNull);
      expect(await allergensOf('apfelstrudel'), isNull);
    });

    test('Datei mit "allergene": "" setzt einen Artikel mit {A} auf {}', () async {
      await repo.setItemAllergens('tagessuppe', {'A'});
      await repo.setItemAllergens('schnitzel', {'A'});
      final json = jsonDecode(_input('allergene.json')) as Map<String, dynamic>;
      for (final a in json['artikel'] as List) {
        (a as Map)['allergene'] = '';
      }
      await repo.importCatalog(parseMenuFile(jsonEncode(json)));
      expect(await allergensOf('tagessuppe'), isNotNull);
      expect(await allergensOf('tagessuppe'), isEmpty);
      expect(await allergensOf('schnitzel'), isEmpty);
      final rows = await db
          .customSelect("SELECT allergens FROM items WHERE id = 'tagessuppe'")
          .get();
      expect(rows.single.read<String?>('allergens'), '');
    });

    test('importCatalog schreibt keinen Eintrag "noch zu senden" für '
        'allergens', () async {
      await SyncStateRepository(db).saveRegister(
        registerId: 'r-1',
        registerName: 'Kassa 1',
        businessId: 'b-1',
      );
      final json = jsonDecode(_input('allergene.json')) as Map<String, dynamic>;
      for (final a in json['artikel'] as List) {
        (a as Map)['allergene'] = 'D';
      }
      await repo.importCatalog(parseMenuFile(jsonEncode(json)));
      expect(await allergensOf('tagessuppe'), {'D'});
      expect(await allergensOf('schnitzel'), {'D'});
      final outbox = OutboxRepository(db);
      expect(await outbox.pendingItemFields(), isEmpty);
      expect(
        [for (final e in await outbox.nextBatch()) if (e.kind == 'item_change') e],
        isEmpty,
      );
    });
  });
}
