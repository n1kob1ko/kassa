import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/sync/server_changes.dart';
import 'package:kassa/sync/wire.dart';

import '../support/fake_server.dart';

// Das Angebot des Betriebs beim Abgleich (1.19.0), siehe
// docs/superpowers/specs/2026-12-01-angebote-imbiss-restaurant-design.md.

final at = DateTime(2026, 12, 1, 10);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late KassaDatabase db;
  late FakeServer server;
  late ServerChanges changes;
  late SyncStateRepository sync;
  late SettingsRepository settings;

  setUp(() async {
    db = KassaDatabase(NativeDatabase.memory());
    server = FakeServer.beispiel();
    changes = ServerChanges(db);
    sync = SyncStateRepository(db);
    settings = SettingsRepository(db);
    await sync.saveRegister(
      registerId: FakeServer.registerId,
      registerName: 'Kassa 1',
      businessId: FakeServer.businessId,
    );
  });
  tearDown(() => db.close());

  Future<String?> plan() async =>
      (await db.select(db.businessRows).getSingle()).plan;

  Future<RegisterKind> kind() async => (await settings.current()).registerKind;

  Future<void> pullAll() async {
    while (true) {
      final page = server.page((await sync.current()).pullCursor);
      expect(
        await changes.applyPage(
          page,
          at: at,
          since: (await sync.current()).pullCursor,
          registerId: FakeServer.registerId,
        ),
        isTrue,
      );
      if (!page.more) return;
    }
  }

  test('wire: plan nur aus der Zeile business; fehlt es, ist es null', () {
    final first = server.pageJson(0);
    final page = server.page(0);
    expect(page.business, isNotNull);
    expect(page.plan, isNull);
    server.changeBusiness({'plan': 'restaurant'});
    expect(server.pages().map((p) => p.plan).whereType<String>(), [
      'restaurant',
    ]);
    expect(
      () => PullResponse.fromJson({
        ...first,
        'business': {...first['business']! as Map<String, Object?>, 'plan': 3},
      }),
      throwsFormatException,
    );
  });

  test(
    'Koppeln ohne Angebot: plan bleibt leer, die Kassa bleibt Imbiss',
    () async {
      await changes.replaceAll(server.pages(), at: at);
      expect(await plan(), isNull);
      expect(await kind(), RegisterKind.imbiss);
    },
  );

  test('Koppeln mit Angebot Restaurant: gespeichert, die Kassa steht auf '
      'Restaurant, auch ohne Zeile der Einstellungen', () async {
    server.changeBusiness({'plan': 'restaurant'});
    expect(await db.select(db.settingsRows).get(), isEmpty);
    await changes.replaceAll(server.pages(), at: at);
    expect(await plan(), 'restaurant');
    expect(await kind(), RegisterKind.restaurant);
  });

  test(
    'Restaurant kommt neu: einmal umgestellt; danach darf der Chef die '
    'Kassa auf Imbiss stellen, und ein späterer Abgleich ändert das nicht',
    () async {
      await changes.replaceAll(server.pages(), at: at);
      server.changeBusiness({'plan': 'restaurant'});
      await pullAll();
      expect(await plan(), 'restaurant');
      expect(await kind(), RegisterKind.restaurant);

      // Der Chef stellt diese Kassa (Abholtheke) auf Imbiss.
      await settings.save(
        (await settings.current()).copyWith(registerKind: RegisterKind.imbiss),
      );
      // Der Name ändert sich, das Angebot bleibt: die Zeile kommt wieder.
      server.changeBusiness({'name': 'Gasthaus Probe'});
      await pullAll();
      expect(await plan(), 'restaurant');
      expect(await kind(), RegisterKind.imbiss);
    },
  );

  test(
    'Imbiss kommt: der Abgleich stellt nichts um (das tut der Wächter, '
    'wenn nichts offen ist); Imbiss nach Restaurant stellt wieder um',
    () async {
      await changes.replaceAll(server.pages(), at: at);
      await settings.save(
        (await settings.current()).copyWith(
          registerKind: RegisterKind.restaurant,
        ),
      );
      server.changeBusiness({'plan': 'imbiss'});
      await pullAll();
      expect(await plan(), 'imbiss');
      expect(await kind(), RegisterKind.restaurant);

      await settings.save(
        (await settings.current()).copyWith(registerKind: RegisterKind.imbiss),
      );
      server.changeBusiness({'plan': 'restaurant'});
      await pullAll();
      expect(await kind(), RegisterKind.restaurant);
    },
  );

  test(
    'ein unbekanntes Angebot wird gespeichert, stellt aber nichts um',
    () async {
      await changes.replaceAll(server.pages(), at: at);
      server.changeBusiness({'plan': 'handel'});
      await pullAll();
      expect(await plan(), 'handel');
      expect(await kind(), RegisterKind.imbiss);
    },
  );

  test('Nachholen nach dem Update (Schritt 16): ein Angebot, das 1.18.0 '
      'überlesen hat, kommt an; Artikel und Cursor bleiben', () async {
    // Wie 1.18.0: das Angebot kam mit der Zeile business, wurde überlesen,
    // der Cursor rückte weiter.
    server.changeBusiness({'plan': 'restaurant'});
    await changes.replaceAll(server.pages(), at: at);
    await db.customStatement('UPDATE business SET plan = NULL');
    await db.customStatement("UPDATE settings SET register_kind = 'imbiss'");
    server.change('items', 'cola', {'priceCents': 999});
    final cursor = (await sync.current()).pullCursor;
    await db
        .into(db.syncStateRows)
        .insertOnConflictUpdate(
          const SyncStateRowsCompanion(
            id: Value(1),
            catchUpPending: Value(true),
          ),
        );

    for (final page in server.pages()) {
      expect(await changes.applyCatchUp(page), isTrue);
    }
    await changes.finishCatchUp();
    expect(await plan(), 'restaurant');
    expect(await kind(), RegisterKind.restaurant);
    final cola = await (db.select(
      db.itemRows,
    )..where((t) => t.id.equals('cola'))).getSingle();
    expect(cola.priceCents, 290, reason: 'das Nachholen lässt Artikel');
    expect((await sync.current()).pullCursor, cursor);
  });
}
