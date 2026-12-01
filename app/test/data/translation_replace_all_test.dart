// TranslationRepository.replaceAll (Stufe 4b-1, Task 13): das Handgerät
// schreibt das Wörterbuch aus dem Stand der Kassa ganz neu, in einer
// Transaktion.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/domain/menu_dictionary.dart';

void main() {
  late KassaDatabase db;
  late TranslationRepository repo;

  setUp(() {
    db = KassaDatabase(NativeDatabase.memory());
    repo = TranslationRepository(db);
  });
  tearDown(() => db.close());

  test('replaceAll: danach steht genau das neue Wörterbuch da', () async {
    await repo.upsert({
      'Cola': {'en': 'Cola', 'tr': 'Kola'},
      'Mochi': {'en': 'Mochi'},
    });
    await repo.replaceAll(
      const MenuDictionary({
        'Cola': {'en': 'Soda'},
        'Huhn Bowl': {'en': 'Chicken bowl', 'ar': 'وعاء دجاج'},
        'Leer': {},
      }),
    );
    expect((await repo.current()).entries, {
      'Cola': {'en': 'Soda'},
      'Huhn Bowl': {'en': 'Chicken bowl', 'ar': 'وعاء دجاج'},
    });
    expect(
      (await repo.current()).text('Mochi', AppLanguage.en),
      'Mochi',
      reason: 'fehlt jetzt: der Name aus der Speisekarte',
    );
  });

  test('replaceAll mit leerem Wörterbuch leert die Tabelle', () async {
    await repo.upsert({
      'Cola': {'en': 'Cola'},
    });
    await repo.replaceAll(MenuDictionary.empty);
    expect((await repo.current()).entries, isEmpty);
  });

  test('watch meldet nach replaceAll einmal den neuen Stand', () async {
    await repo.upsert({
      'Cola': {'en': 'Cola'},
    });
    final seen = <Map<String, Map<String, String>>>[];
    final sub = repo.watch().listen((d) => seen.add(d.entries));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await repo.replaceAll(
      const MenuDictionary({
        'Cola': {'en': 'Soda'},
      }),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();
    // Kein Zwischenstand mit leerer Tabelle (eine Transaktion).
    expect(seen.where((e) => e.isEmpty), isEmpty);
    expect(seen.last, {
      'Cola': {'en': 'Soda'},
    });
  });
}
