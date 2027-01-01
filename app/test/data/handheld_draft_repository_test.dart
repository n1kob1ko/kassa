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
  late FixedClock clock;
  late HandheldDraftRepository repo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = KassaDatabase(NativeDatabase.memory());
    clock = FixedClock(DateTime(2026, 11, 30, 18));
    repo = HandheldDraftRepository(db, clock);
  });
  tearDown(() => db.close());

  String encode(Cart cart) => jsonEncode(cart.toJson());
  final full = encode(const Cart.empty().add(cola).add(teigtaschen));
  final other = encode(const Cart.empty().add(cola));
  final empty = encode(const Cart.empty());

  Future<List<Map<String, Object?>>> rows() async => [
    for (final r
        in await db
            .customSelect(
              'SELECT place, cart_json, pending_command_id, updated_at '
              'FROM handheld_drafts ORDER BY place',
            )
            .get())
      r.data,
  ];

  test('Entwurf: save, find, all; leer löscht; setPending und clearPending; '
      'ein leerer Bon mit offenem Auftrag bleibt', () async {
    expect(await repo.find('table:5'), isNull);
    expect(await repo.all(), isEmpty);

    await repo.save('table:5', cartJson: full);
    await repo.save('counter:new', cartJson: other);
    await repo.save('order:bestellung-theke-1', cartJson: full);
    var d = (await repo.find('table:5'))!;
    expect((d.place, d.cartJson, d.pendingCommandId), ('table:5', full, null));
    expect(
      [for (final s in await repo.all()) s.place],
      ['counter:new', 'order:bestellung-theke-1', 'table:5'],
    );

    // Überschreiben.
    clock.value = clock.value.add(const Duration(minutes: 1));
    await repo.save('table:5', cartJson: other);
    expect((await repo.find('table:5'))!.cartJson, other);
    expect(
      (await rows()).firstWhere((r) => r['place'] == 'table:5')['updated_at'],
      clock.value.millisecondsSinceEpoch ~/ 1000,
    );

    // Leer und kein offener Auftrag: die Zeile geht.
    await repo.save('counter:new', cartJson: empty);
    expect(await repo.find('counter:new'), isNull);

    // Offener Auftrag: bleibt, auch mit leerem Bon.
    await repo.setPending('table:5', commandId: 'auftrag-1');
    expect((await repo.find('table:5'))!.pendingCommandId, 'auftrag-1');
    await repo.save('table:5', cartJson: empty);
    d = (await repo.find('table:5'))!;
    expect((d.cartJson, d.pendingCommandId), (empty, 'auftrag-1'));

    // Die Antwort ist da: offen ist nichts mehr, der Bon bleibt, wie er ist.
    await repo.clearPending('table:5');
    d = (await repo.find('table:5'))!;
    expect((d.cartJson, d.pendingCommandId), (empty, null));
    // Jetzt löscht der leere Bon.
    await repo.save('table:5', cartJson: empty);
    expect(await repo.find('table:5'), isNull);

    // setPending an einem Ort ohne Entwurf legt ihn mit leerem Bon an.
    await repo.setPending('table:7', commandId: 'auftrag-2');
    d = (await repo.find('table:7'))!;
    expect((d.cartJson, d.pendingCommandId), (empty, 'auftrag-2'));

    // clearPending an einem Ort ohne Entwurf: nichts.
    await repo.clearPending('table:99');
    expect(await repo.find('table:99'), isNull);

    await repo.delete('order:bestellung-theke-1');
    await repo.delete('table:7');
    expect(await repo.all(), isEmpty);
    expect(await rows(), isEmpty);
  });

  test('ein Bon, den der Leser nicht versteht, gilt nicht als leer', () async {
    await repo.save('table:5', cartJson: 'kaputt');
    expect((await repo.find('table:5'))!.cartJson, 'kaputt');
  });
}
