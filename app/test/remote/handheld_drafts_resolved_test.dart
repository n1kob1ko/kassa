// Stufe 4b-1, Schlussprüfung: Der Satz nach dem Klären eines Zweifels geht
// nicht verloren, wenn das Klären vor dem ersten Abo fertig ist (I2: Neustart
// im Zweifel, die Kassa antwortet schneller, als die Wurzel zuhört).
// Gegen die echte HandheldHub (test/remote/handheld_rig.dart).

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:uuid/uuid.dart';

import 'handheld_rig.dart';

void main() {
  late HandheldRig rig;
  late KassaDatabase handheldDb;
  final clock = FixedClock(DateTime(2026, 11, 17, 11));

  setUp(() async {
    rig = await HandheldRig.open();
    handheldDb = KassaDatabase(NativeDatabase.memory());
  });
  tearDown(() async {
    await handheldDb.close();
    await rig.close();
  });

  test('eine Klärung vor dem ersten Abo kommt beim Abo genau einmal an; ein '
      'zweites Abo bekommt sie nicht noch einmal', () async {
    final (_, ids) = await rig.pair();
    final client = await rig.online(ids);
    addTearDown(client.stop);
    final cola = client.state.value.mirror!.catalog.item('cola');

    // Vor dem Neustart: eine Cola an Tisch 4, "Bestellen" ist gemerkt, die
    // Kassa kennt den Auftrag nicht.
    final repo = HandheldDraftRepository(handheldDb, clock);
    final before = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
      askAgain: rigAskAgain,
    );
    await before.load();
    await before.update('table:4', (c) => c.add(cola));
    before.dispose();
    await repo.setPending('table:4', commandId: 'auftrag-ohne-antwort');

    // Nach dem Neustart: Laden mit stehender Verbindung klärt sofort, noch
    // bevor jemand zuhört.
    final drafts = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
      askAgain: rigAskAgain,
    );
    addTearDown(drafts.dispose);
    await drafts.load();
    await until(
      () => drafts.drafts.value['table:4']?.inDoubt == false,
      what: 'Tisch 4 geklärt',
    );
    await settle(100);

    final first = <DoubtResolved>[];
    final sub = drafts.resolved.listen(first.add);
    await settle(100);
    expect(first, hasLength(1));
    expect(first.single.place, 'table:4');
    expect(first.single.placed, isFalse);
    await sub.cancel();

    final second = <DoubtResolved>[];
    final again = drafts.resolved.listen(second.add);
    await settle(100);
    expect(second, isEmpty);
    await again.cancel();
  });

  test('mit stehendem Abo: die Klärung kommt genau einmal (wie bisher)', () async {
    final (_, ids) = await rig.pair();
    final client = await rig.online(ids);
    addTearDown(client.stop);
    final cola = client.state.value.mirror!.catalog.item('cola');
    final repo = HandheldDraftRepository(handheldDb, clock);
    final before = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
      askAgain: rigAskAgain,
    );
    await before.load();
    await before.update('table:4', (c) => c.add(cola));
    before.dispose();
    await repo.setPending('table:4', commandId: 'auftrag-ohne-antwort');

    final drafts = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
      askAgain: rigAskAgain,
    );
    addTearDown(drafts.dispose);
    final heard = <DoubtResolved>[];
    final sub = drafts.resolved.listen(heard.add);
    addTearDown(sub.cancel);
    await drafts.load();
    await until(() => heard.isNotEmpty, what: 'Klärung gehört');
    await settle(100);
    expect(heard, hasLength(1));
    expect(heard.single.placed, isFalse);

    final later = <DoubtResolved>[];
    final second = drafts.resolved.listen(later.add);
    await settle(100);
    expect(later, isEmpty);
    await second.cancel();
  });
}
