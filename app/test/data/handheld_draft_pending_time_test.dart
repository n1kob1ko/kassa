// Stufe 4b-1, Schlussprüfung (I1): Die Zeile in handheld_drafts trägt die
// Zeit des "Bestellen", solange der Auftrag offen ist, auch wenn "Neu" danach
// noch einmal geschrieben wird (etwa weil sich die Speisekarte geändert hat).
// Daran misst das Handgerät, wie alt ein Zweifel ist.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';

void main() {
  late KassaDatabase handheldDb;
  late FixedClock clock;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    handheldDb = KassaDatabase(NativeDatabase.memory());
    clock = FixedClock(DateTime(2026, 11, 17, 11));
  });
  tearDown(() => handheldDb.close());

  test('die Zeit des "Bestellen" bleibt in der Zeile, solange der Auftrag '
      'offen ist, auch wenn "Neu" neu geschrieben wird', () async {
    final repo = HandheldDraftRepository(handheldDb, clock);
    final at = clock.value;
    await repo.save('table:5', cartJson: '{"lines":[]}');
    await repo.setPending('table:5', commandId: 'auftrag-1');
    expect((await repo.find('table:5'))!.pendingSince, at);

    // Die Speisekarte ändert sich eine Stunde später: "Neu" wird neu
    // geschrieben, die Zeit des "Bestellen" bleibt.
    clock.value = at.add(const Duration(hours: 1));
    await repo.save('table:5', cartJson: '{"lines":[],"names":{}}');
    final d = (await repo.find('table:5'))!;
    expect(d.pendingCommandId, 'auftrag-1');
    expect(d.pendingSince, at);
    expect((await repo.all()).single.pendingSince, at);

    // Ohne offenen Auftrag gibt es keine Zeit des "Bestellen".
    await repo.clearPending('table:5');
    expect((await repo.find('table:5'))!.pendingSince, isNull);
  });
}
