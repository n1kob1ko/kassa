// 1.23.0: Die Gastrokasse legt bei neuer Installation die Einstellungen mit
// "Restaurant" an; eine vorhandene Zeile bleibt unverändert.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/data/database.dart';
import 'package:kassa/data/settings_repository.dart';

void main() {
  late KassaDatabase db;
  late SettingsRepository repo;

  setUp(() {
    db = KassaDatabase(NativeDatabase.memory());
    repo = SettingsRepository(db);
  });
  tearDown(() => db.close());

  test('ohne Zeile: Restaurant', () async {
    await repo.initRegisterKind(RegisterKind.restaurant);
    expect((await repo.current()).registerKind, RegisterKind.restaurant);
  });

  test('mit Zeile: bleibt, wie sie ist', () async {
    final s = await repo.current();
    await repo.save(
      s.copyWith(registerKind: RegisterKind.imbiss, tableCount: 7),
    );
    await repo.initRegisterKind(RegisterKind.restaurant);
    final now = await repo.current();
    expect(now.registerKind, RegisterKind.imbiss);
    expect(now.tableCount, 7);
  });
}
