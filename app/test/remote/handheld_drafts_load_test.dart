// Stufe 4b-1, Task 15: "Neu" ließ sich beim Start nicht lesen. Bis das
// Laden gelingt, nimmt "Neu" nichts an: Ein neuer Bon überschriebe sonst die
// gespeicherte Zeile samt gemerktem Auftrag, der Zweifel ginge verloren, und
// ein neues "Bestellen" ergäbe vielleicht eine zweite Runde in der Küche.
// Gegen die echte HandheldHub (test/remote/handheld_rig.dart).

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show FlutterError, FlutterErrorDetails;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/client.dart';
import 'package:uuid/uuid.dart';

import 'handheld_rig.dart';

/// Liest beim ersten [all] nicht (eine Platte, die gerade nicht will).
class _FailingOnce extends HandheldDraftRepository {
  _FailingOnce(super.db, super.clock);

  int failures = 1;

  @override
  Future<List<StoredDraft>> all() async {
    if (failures > 0) {
      failures--;
      throw StateError('Platte nicht lesbar');
    }
    return super.all();
  }
}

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

  test('"Neu" ist nicht geladen: ein neuer Bon überschreibt die gespeicherte '
      'Zeile mit gemerktem Auftrag nicht; nach dem Laden ist der Platz in '
      'Zweifel', () async {
    final (_, ids) = await rig.pair();
    final client = await rig.online(ids);
    addTearDown(client.stop);
    expect(await client.login('1111'), isA<LoginOk>());
    final cola = client.state.value.mirror!.catalog.item('cola');

    // Vor dem Neustart der App: eine Cola an Tisch 4, "Bestellen" ist
    // gemerkt, die Antwort fehlt.
    final plain = HandheldDraftRepository(handheldDb, clock);
    final before = HandheldDrafts(
      repo: plain,
      client: client,
      uuid: const Uuid(),
      askAgain: rigAskAgain,
    );
    await before.load();
    await before.update('table:4', (c) => c.add(cola));
    before.dispose();
    await plain.setPending('table:4', commandId: 'auftrag-ohne-antwort');
    final stored = (await plain.find('table:4'))!;

    // Nach dem Neustart: das Lesen scheitert einmal, der Fehler wird
    // gemeldet.
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);
    final drafts = HandheldDrafts(
      repo: _FailingOnce(handheldDb, clock),
      client: client,
      uuid: const Uuid(),
      askAgain: rigAskAgain,
    );
    addTearDown(drafts.dispose);
    await drafts.tryLoad();
    expect(reported.single.exception, isA<StateError>());

    // Ein neuer Stand kommt (die Speisekarte ist damit bekannt).
    final answer = await client.send('runde-tisch-3', rig.round(client, 3));
    expect(answer?.ok, isTrue);
    await until(
      () =>
          client.state.value.mirror!.orders.any(
            (o) => o.kind == OrderKind.table && o.number == 3,
          ),
      what: 'Tisch 3 im Stand',
    );

    // Der Kellner tippt an Tisch 4: "Neu" nimmt nichts an.
    await drafts.update('table:4', (c) => c.add(cola).add(cola));
    expect(drafts.drafts.value, isEmpty);
    final still = (await plain.find('table:4'))!;
    expect(still.cartJson, stored.cartJson);
    expect(still.pendingCommandId, 'auftrag-ohne-antwort');

    // Das Laden gelingt: der Platz ist in Zweifel, mit der einen Cola.
    await drafts.tryLoad();
    final d = drafts.drafts.value['table:4']!;
    expect(d.inDoubt, isTrue);
    expect(d.cart.lines.single.item.id, 'cola');
    expect(d.cart.lines.single.quantity, 1);
    expect(reported, hasLength(1));
  });
}
