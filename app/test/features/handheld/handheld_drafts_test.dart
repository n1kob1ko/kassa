// Stufe 4b-1, Task 7: "Neu" je Platz am Handgerät und der Zustand "in
// Zweifel" (Spec 5.3, 5.5). Die Kassa ist die echte HandheldHub mit einer
// Datenbank im Speicher; das Handgerät hat seine eigene Datenbank im
// Speicher. Kurze Fristen wie in test/remote/handheld_rig.dart; die Tests
// warten echt.

import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';
import 'package:uuid/uuid.dart';

import '../../remote/handheld_rig.dart';

void main() {
  late HandheldRig rig;
  late KassaDatabase handheldDb;
  late HandheldDraftRepository repo;

  setUp(() async {
    rig = await HandheldRig.open();
    handheldDb = KassaDatabase(NativeDatabase.memory());
    repo = HandheldDraftRepository(
      handheldDb,
      FixedClock(DateTime(2026, 11, 17, 11)),
    );
  });
  tearDown(() async {
    await handheldDb.close();
    await rig.close();
  });

  /// Ein Handgerät online, Anna angemeldet, "Neu" geladen.
  Future<(HandheldClient, HandheldDrafts)> ready() async {
    final (_, ids) = await rig.pair();
    final client = await rig.online(ids);
    addTearDown(client.stop);
    expect(await client.login('1111'), isA<LoginOk>());
    final drafts = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
    );
    addTearDown(drafts.dispose);
    await drafts.load();
    return (client, drafts);
  }

  Item item(HandheldClient c, String id) =>
      c.state.value.mirror!.catalog.item(id);

  /// Die Zeilen von "Neu" an [place] als (Artikel, Menge, Preis).
  List<(String, int, int)> lines(HandheldDrafts d, String place) => [
    for (final l in d.drafts.value[place]?.cart.lines ?? const [])
      (l.item.id, l.quantity, l.item.priceCents),
  ];

  test('Entwurf: update speichert; nach neuem Aufbau aus der Datenbank ist '
      '"Neu" wieder da', () async {
    final (client, drafts) = await ready();
    final cola = item(client, 'cola');
    await drafts.update('table:4', (c) => c.add(cola).add(cola));
    await drafts.update(
      'table:4',
      (c) => c.add(item(client, 'teigtaschen')),
    );
    expect(lines(drafts, 'table:4'), [
      ('cola', 2, cola.priceCents),
      ('teigtaschen', 1, item(client, 'teigtaschen').priceCents),
    ]);
    final stored = (await repo.find('table:4'))!;
    expect(stored.pendingCommandId, isNull);
    expect(
      (jsonDecode(stored.cartJson) as Map<String, dynamic>)['lines'],
      hasLength(2),
    );

    final again = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
    );
    addTearDown(again.dispose);
    await again.load();
    expect(lines(again, 'table:4'), lines(drafts, 'table:4'));
    expect(again.drafts.value['table:4']!.inDoubt, isFalse);
    expect(
      again.drafts.value['table:4']!.cart.lines.map((l) => l.lineId),
      drafts.drafts.value['table:4']!.cart.lines.map((l) => l.lineId),
    );

    // Leer heißt: keine Zeile mehr.
    await again.update('table:4', (_) => const Cart.empty());
    expect(again.drafts.value, isEmpty);
    expect(await repo.find('table:4'), isNull);
  });

  test('place ok: "Neu" ist leer, die Bestellung steht im Stand; Ablehnung '
      'menuChanged: "Neu" bleibt mit den neuen Preisen, der nächste Tipp hat '
      'eine neue Nummer', () async {
    final (client, drafts) = await ready();
    final cola = item(client, 'cola');
    await drafts.update('table:4', (c) => c.add(cola).add(cola));
    final placed = await drafts.place('table:4', const RemotePlace.table(4));
    expect(placed, isA<Placed>());
    placed as Placed;
    expect((placed.kind, placed.number), (OrderKind.table, 4));
    expect(drafts.drafts.value, isEmpty);
    expect(await repo.find('table:4'), isNull);
    await until(
      () => client.state.value.mirror!.orders.any(
        (o) => o.id == placed.orderId && o.number == 4,
      ),
      what: 'die Bestellung im Stand',
    );

    // Die Kassa ändert den Preis, während der Auftrag unterwegs ist.
    await drafts.update('table:5', (c) => c.add(cola));
    final gate = Completer<void>();
    rig.runner.gate = gate;
    final refused = drafts.place('table:5', const RemotePlace.table(5));
    await until(() => rig.runner.runs.length == 2);
    await rig.r.shop.catalogRepo.updateItem('cola', priceCents: 990);
    gate.complete();
    final outcome = await refused;
    expect((outcome as Refused).refusal, Refusal.menuChanged);
    expect(drafts.drafts.value['table:5']!.inDoubt, isFalse);
    expect((await repo.find('table:5'))!.pendingCommandId, isNull);
    await until(
      () => lines(drafts, 'table:5').single.$3 == 990,
      what: '"Neu" mit dem neuen Preis',
    );
    expect(lines(drafts, 'table:5'), [('cola', 1, 990)]);
    expect(await rig.orderAt(5), isNull);

    final next = await drafts.place('table:5', const RemotePlace.table(5));
    expect(next, isA<Placed>());
    expect(rig.runner.runs, hasLength(3));
    expect(rig.runner.runs.toSet(), hasLength(3), reason: 'neue Nummern');
    expect((await rig.orderAt(5))!.lines.single.snapshot.priceCents, 990);
  });

  test('place, die Antwort geht verloren: inDoubt, update tut nichts; nach '
      'neuem Verbinden klärt resolveDoubts: die Runde ist an der Kassa, '
      '"Neu" ist leer, keine zweite Runde', () async {
    final (client, drafts) = await ready();
    final cola = item(client, 'cola');
    await drafts.update('table:6', (c) => c.add(cola));
    rig.muteRegister();
    expect(
      await drafts.place('table:6', const RemotePlace.table(6)),
      isA<NoAnswer>(),
    );
    final id = (await repo.find('table:6'))!.pendingCommandId;
    expect(id, isNotNull);
    expect(drafts.drafts.value['table:6']!.inDoubt, isTrue);
    await drafts.update('table:6', (c) => c.add(cola));
    expect(lines(drafts, 'table:6'), [('cola', 1, cola.priceCents)]);
    expect(
      await drafts.place('table:6', const RemotePlace.table(6)),
      isA<NoAnswer>(),
    );

    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);
    await drafts.resolveDoubts();
    await until(() => drafts.drafts.value.isEmpty, what: '"Neu" ist leer');
    expect(await repo.find('table:6'), isNull);
    expect(rig.runner.runs, [id]);
    expect((await rig.orderAt(6))!.rounds, hasLength(1));
  });

  test('place, der Auftrag geht verloren: inDoubt; resolveDoubts: unbekannt, '
      '"Neu" ist wieder frei und unverändert, die Kassa hat keine Runde',
      () async {
    final (client, drafts) = await ready();
    final cola = item(client, 'cola');
    await drafts.update('table:7', (c) => c.add(cola).add(cola));
    final before = drafts.drafts.value['table:7']!.cart.toJson();
    rig.muteHandheld();
    expect(
      await drafts.place('table:7', const RemotePlace.table(7)),
      isA<NoAnswer>(),
    );
    expect(drafts.drafts.value['table:7']!.inDoubt, isTrue);

    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);
    await drafts.resolveDoubts();
    await until(
      () => drafts.drafts.value['table:7']?.inDoubt == false,
      what: 'wieder frei',
    );
    expect(drafts.drafts.value['table:7']!.cart.toJson(), before);
    expect((await repo.find('table:7'))!.pendingCommandId, isNull);
    expect(rig.runner.runs, isEmpty);
    expect(await rig.orderAt(7), isNull);

    await drafts.update('table:7', (c) => c.add(cola));
    expect(lines(drafts, 'table:7'), [('cola', 3, cola.priceCents)]);
  });

  test('die App wird beendet, während ein Platz inDoubt ist (neue '
      'HandheldDrafts auf derselben Datenbank): weiter inDoubt, bis '
      'resolveDoubts klärt', () async {
    final (client, drafts) = await ready();
    final cola = item(client, 'cola');
    await drafts.update('table:8', (c) => c.add(cola));
    rig.muteRegister();
    expect(
      await drafts.place('table:8', const RemotePlace.table(8)),
      isA<NoAnswer>(),
    );
    drafts.dispose();
    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);

    final again = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
    );
    addTearDown(again.dispose);
    await again.load();
    expect(again.drafts.value['table:8']!.inDoubt, isTrue);
    await again.update('table:8', (c) => c.add(cola));
    expect(lines(again, 'table:8'), [('cola', 1, cola.priceCents)]);
    expect(
      await again.place('table:8', const RemotePlace.table(8)),
      isA<NoAnswer>(),
    );
    await settle(300);
    expect(again.drafts.value['table:8']!.inDoubt, isTrue);

    await again.resolveDoubts();
    expect(again.drafts.value, isEmpty);
    expect(await repo.find('table:8'), isNull);
    expect(rig.runner.runs, hasLength(1));
    expect((await rig.orderAt(8))!.rounds, hasLength(1));
  });

  test('ohne Verbindung: update geht weiter, place sendet nichts und gibt '
      'NoAnswer; nach neuem Verbinden wird nichts von selbst gesendet',
      () async {
    final (client, drafts) = await ready();
    final cola = item(client, 'cola');
    rig.blackout();
    await untilPhase(client, LinkPhase.offline);
    await drafts.update('table:9', (c) => c.add(cola));
    expect(lines(drafts, 'table:9'), [('cola', 1, cola.priceCents)]);
    expect(
      await drafts.place('table:9', const RemotePlace.table(9)),
      isA<NoAnswer>(),
    );
    expect(drafts.drafts.value['table:9']!.inDoubt, isFalse);
    expect((await repo.find('table:9'))!.pendingCommandId, isNull);

    rig.reachable = true;
    await untilPhase(client, LinkPhase.online);
    await settle(600);
    expect(rig.runner.runs, isEmpty);
    expect(await rig.orderAt(9), isNull);
    expect(lines(drafts, 'table:9'), [('cola', 1, cola.priceCents)]);

    expect(
      await drafts.place('table:9', const RemotePlace.table(9)),
      isA<Placed>(),
    );
    expect(rig.runner.runs, hasLength(1));
  });

  test('ein Artikel in "Neu" wird ausverkauft: place gibt Blocked mit '
      'seinem Namen, sendet nichts; ein Artikel fällt weg: rebind merkt den '
      'Namen, place gibt einmal Blocked, danach geht es ohne ihn', () async {
    final (client, drafts) = await ready();
    final cola = item(client, 'cola');
    final teigtaschen = item(client, 'teigtaschen');
    await drafts.update('table:3', (c) => c.add(cola).add(teigtaschen));

    await rig.r.soldOut.mark('cola', staff: rig.r.chef);
    await until(() => client.state.value.mirror!.soldOut.contains('cola'));
    final blocked = await drafts.place('table:3', const RemotePlace.table(3));
    expect((blocked as Blocked).soldOutNames, [cola.name]);
    expect(blocked.droppedNames, isEmpty);
    expect(rig.runner.runs, isEmpty);
    expect(drafts.drafts.value['table:3']!.inDoubt, isFalse);
    await rig.r.soldOut.clear('cola');
    await until(() => client.state.value.mirror!.soldOut.isEmpty);

    await rig.r.shop.catalogRepo.updateItem('teigtaschen', inSale: false);
    await until(
      () => !client.state.value.mirror!.catalog.items.any(
        (i) => i.id == 'teigtaschen',
      ),
    );
    drafts.rebind(client.state.value.mirror!.catalog);
    expect(drafts.drafts.value['table:3']!.droppedNames, [teigtaschen.name]);
    expect(lines(drafts, 'table:3'), [('cola', 1, cola.priceCents)]);

    final once = await drafts.place('table:3', const RemotePlace.table(3));
    expect((once as Blocked).droppedNames, [teigtaschen.name]);
    expect(once.soldOutNames, isEmpty);
    expect(rig.runner.runs, isEmpty);
    expect(drafts.drafts.value['table:3']!.droppedNames, isEmpty);

    final placed = await drafts.place('table:3', const RemotePlace.table(3));
    expect(placed, isA<Placed>());
    final order = (await rig.orderAt(3))!;
    expect(order.lines.map((l) => l.snapshot.itemId), ['cola']);

    // Auch nach neuem Aufbau aus der Datenbank kennt er den Namen.
    await drafts.update('table:2', (c) => c.add(cola));
    drafts.dispose();
    await rig.r.shop.catalogRepo.updateItem('cola', inSale: false);
    await until(
      () =>
          !client.state.value.mirror!.catalog.items.any((i) => i.id == 'cola'),
    );
    final stopped = HandheldDrafts(
      repo: repo,
      client: client,
      uuid: const Uuid(),
    );
    addTearDown(stopped.dispose);
    await stopped.load();
    expect(stopped.drafts.value['table:2']!.droppedNames, [cola.name]);
  });
}
