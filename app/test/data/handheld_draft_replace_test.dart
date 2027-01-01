// HandheldDraftRepository.replace (Stufe 4b-1, Task 13): eine Zeile, deren
// Runde schon an der Kassa ist, wird in einem Schritt durch "Neu" ohne
// Auftrag ersetzt.

import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/domain/cart.dart';

import '../support/demo_fixtures.dart';

void main() {
  late KassaDatabase db;
  late HandheldDraftRepository repo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = KassaDatabase(NativeDatabase.memory());
    repo = HandheldDraftRepository(db, FixedClock(DateTime(2026, 11, 30, 18)));
  });
  tearDown(() => db.close());

  String encode(Cart cart) => jsonEncode(cart.toJson());
  final ordered = encode(const Cart.empty().add(teigtaschen));
  final fresh = encode(const Cart.empty().add(cola).add(cola));
  final empty = encode(const Cart.empty());

  test('replace: der alte Auftrag fällt weg, der neue Bon steht ohne '
      'Auftrag', () async {
    await repo.save('table:5', cartJson: ordered);
    await repo.setPending('table:5', commandId: 'alt');
    await repo.replace('table:5', cartJson: fresh);
    final row = (await repo.find('table:5'))!;
    expect(row.pendingCommandId, isNull);
    expect(row.cartJson, fresh);
    expect(await repo.all(), hasLength(1));
  });

  test(
    'replace mit leerem Bon: keine Zeile mehr, auch nicht mit Auftrag',
    () async {
      await repo.save('table:5', cartJson: ordered);
      await repo.setPending('table:5', commandId: 'alt');
      await repo.replace('table:5', cartJson: empty);
      expect(await repo.find('table:5'), isNull);
    },
  );

  test('replace ohne Zeile legt eine an; andere Plätze bleiben', () async {
    await repo.save('table:4', cartJson: ordered);
    await repo.setPending('table:4', commandId: 'vier');
    await repo.replace('table:5', cartJson: fresh);
    expect((await repo.find('table:5'))!.cartJson, fresh);
    expect((await repo.find('table:4'))!.pendingCommandId, 'vier');
  });
}
