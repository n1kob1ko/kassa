// Helfer für Tests des Angebots (1.19.0): das Angebot speichern, wie es der
// Abgleich tut.

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/sync_state_repository.dart';

import 'kassa_pump.dart' show containerOf;

/// Speichert das Angebot wie der Abgleich; [paired]: die Kassa ist mit dem
/// Server gekoppelt (erstes Laden erledigt).
Future<void> setPlan(WidgetTester t, String? plan, {bool paired = true}) async {
  final db = containerOf(t).read(databaseProvider);
  // Jeder Schritt einzeln, mit einem Bild dazwischen: die Oberfläche liest
  // nach jedem Schreiben neu, und erst dann ist die Datenbank wieder frei.
  Future<void> step(Future<void> Function() write) async {
    await t.runAsync(write);
    await t.pumpAndSettle();
  }

  if (paired) {
    await step(
      () => SyncStateRepository(db).saveRegister(
        registerId: 'kassa-1',
        registerName: 'Kassa 1',
        businessId: 'betrieb-1',
      ),
    );
    await step(
      () => db.customUpdate(
        'UPDATE sync_state SET initial_pull_done = 1',
        updates: {db.syncStateRows},
      ),
    );
  }
  await step(
    () => db.customUpdate(
      'UPDATE business SET plan = ?',
      variables: [Variable<String>(plan)],
      updates: {db.businessRows},
    ),
  );
}
