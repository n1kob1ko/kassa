// Stufe 4b-1, Task 7: der Client am Handgerät (Spec 5.2, 5.3 "Keine
// Verbindung", 5.5). Die Kassa ist die echte HandheldHub mit einer
// Datenbank im Speicher, verbunden über MemoryFrameChannel. Die Fristen des
// Clients sind im Test kurz (ping 100 ms, Stille 500 ms, Antwort 500 ms,
// neuer Versuch 100 ms, Suche 300 ms); die Tests warten echt.

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/secure_link.dart';
import 'package:uuid/uuid.dart';

import '../support/orders.dart';
import 'handheld_rig.dart';

void main() {
  late HandheldRig rig;

  setUp(() async => rig = await HandheldRig.open());
  tearDown(() => rig.close());

  Future<HandheldClient> online(
    MemoryIdentityStore ids, {
    List<String>? addresses,
  }) async {
    final c = await rig.online(ids, addresses: addresses);
    addTearDown(c.stop);
    return c;
  }

  test('start: Phase connecting, dann online mit Stand, Name der Kassa und '
      'Nummer; onAddress bekommt die Adresse', () async {
    await tableOrder(rig.r.orders, number: 3, staff: rig.r.anna);
    final (code, ids) = await rig.pair();
    final addresses = <String>[];
    final client = rig.client(ids, addresses: addresses);
    addTearDown(client.stop);
    expect(client.state.value.phase, LinkPhase.connecting);
    expect(client.state.value.mirror, isNull);
    final phases = <LinkPhase>[];
    client.state.addListener(() => phases.add(client.state.value.phase));

    client.start(lastAddress: rigAddress);
    await untilPhase(client, LinkPhase.online);
    final s = client.state.value;
    expect(content(s.mirror!), await rig.freshContent());
    expect(s.mirror!.orders.single.number, 3);
    expect(s.registerName, 'YICHI');
    expect(s.number, code.number);
    expect(s.staff, isNull);
    expect(addresses, [rigAddress]);
    expect(phases.toSet(), {LinkPhase.connecting, LinkPhase.online});
    expect(phases.last, LinkPhase.online);
    expect(rig.dials, [rigAddress]);

    // Ohne bekannte Adresse sucht er zuerst.
    final (_, ids2) = await rig.pair();
    final finder = FakeFinder(rig);
    final found = <String>[];
    final second = rig.client(ids2, finder: finder, addresses: found);
    addTearDown(second.stop);
    second.start();
    await untilPhase(second, LinkPhase.online);
    expect(finder.calls, 1);
    expect(found, [rigAddress]);
  });

  test('Änderungen an der Kassa kommen an; der Stand am Handgerät ist nach '
      'jeder gleich dem der Kassa', () async {
    final (_, ids) = await rig.pair();
    final client = await online(ids);

    Future<void> same(String what) async {
      await settle();
      final want = await rig.freshContent();
      await until(
        () => content(client.state.value.mirror!).toString() == want.toString(),
        what: what,
      );
      expect(content(client.state.value.mirror!), want, reason: what);
    }

    await tableOrder(rig.r.orders, number: 3, staff: rig.r.anna);
    await same('Runde an Tisch 3');
    await rig.r.soldOut.mark('cola', staff: rig.r.chef);
    await same('Cola ausverkauft');
    await rig.r.shop.catalogRepo.updateItem('teigtaschen', priceCents: 777);
    await same('neuer Preis');
    await tableOrder(rig.r.orders, number: 7, staff: rig.r.anna);
    await same('Runde an Tisch 7');
    expect(client.state.value.mirror!.orders.map((o) => o.number).toSet(), {
      3,
      7,
    });
    expect(client.state.value.phase, LinkPhase.online);
  });

  test('login, logout; falsche PIN; Pause mit Sekunden; ohne Verbindung '
      'LoginNoLink', () async {
    final (_, ids) = await rig.pair();
    final offline = rig.client(ids);
    expect(await offline.login('1111'), isA<LoginNoLink>());

    final client = await online(ids);
    final ok = await client.login('1111');
    expect((ok as LoginOk).staff.name, 'Anna');
    expect(client.state.value.staff!.id, rig.r.anna.id);
    await until(
      () => rig.hub.presence.value.single.staffName == 'Anna',
      what: 'die Kassa zeigt Anna',
    );

    client.logout();
    expect(client.state.value.staff, isNull);
    await until(
      () => rig.hub.presence.value.single.staffName == null,
      what: 'abgemeldet an der Kassa',
    );

    for (var i = 0; i < 4; i++) {
      expect(await client.login('9999'), isA<LoginWrongPin>());
    }
    final paused = await client.login('9999');
    expect((paused as LoginPaused).seconds, 60);
    expect(client.state.value.pinRetrySeconds, 60);
    expect(await client.login('1111'), isA<LoginPaused>());
    rig.clock.value = rig.clock.value.add(const Duration(seconds: 61));
    expect(await client.login('2222'), isA<LoginOk>());
    expect(client.state.value.staff!.name, 'Chef');
    expect(client.state.value.pinRetrySeconds, isNull);

    await client.stop();
    expect(await client.login('1111'), isA<LoginNoLink>());
  });

  test('Verbindung reißt: nach 5 s Phase offline, der Stand und at bleiben; '
      'sie kommt wieder: online, dieselbe Person ohne PIN', () async {
    final (_, ids) = await rig.pair();
    final client = await online(ids);
    expect(await client.login('1111'), isA<LoginOk>());
    final before = client.state.value.mirror!;

    rig.blackout();
    final watch = Stopwatch()..start();
    await untilPhase(client, LinkPhase.offline);
    expect(watch.elapsed, greaterThanOrEqualTo(rigSilence - rigPing));
    final s = client.state.value;
    expect(s.mirror, same(before));
    expect(s.mirror!.at, before.at);
    expect(s.staff!.name, 'Anna');

    // Er versucht es weiter; der Stand bleibt.
    await settle(400);
    expect(rig.dials.length, greaterThan(2));
    expect(client.state.value.mirror, same(before));

    rig.reachable = true;
    await untilPhase(client, LinkPhase.online);
    expect(client.state.value.staff!.name, 'Anna');
    await until(
      () =>
          rig.hub.presence.value.single.connected &&
          rig.hub.presence.value.single.staffName == 'Anna',
      what: 'die Kassa sieht Anna ohne PIN',
    );
  });

  test('die Kassa startet neu (neue Zentrale, dieselbe Datenbank): online, '
      'aber staff null', () async {
    final (_, ids) = await rig.pair();
    final client = await online(ids);
    expect(await client.login('1111'), isA<LoginOk>());
    final dials = rig.dials.length;

    await rig.restartHub();
    await until(
      () => rig.dials.length > dials,
      what: 'neuer Versuch nach dem Neustart',
    );
    await untilPhase(client, LinkPhase.online);
    await until(() => client.state.value.staff == null, what: 'zur PIN');
    expect(client.state.value.phase, LinkPhase.online);
    expect(await client.login('1111'), isA<LoginOk>());
  });

  test('die Adresse der Kassa hat sich geändert: der Finder liefert die '
      'neue, onAddress merkt sie', () async {
    final (_, ids) = await rig.pair();
    final addresses = <String>[];
    final client = await online(ids, addresses: addresses);
    expect(addresses, [rigAddress]);

    rig.blackout();
    await untilPhase(client, LinkPhase.offline);
    rig
      ..address = rigOtherAddress
      ..reachable = true;
    await untilPhase(client, LinkPhase.online);
    expect(addresses, [rigAddress, rigOtherAddress]);
    expect(rig.dials.last, rigOtherAddress);
    expect(rig.dials, contains(rigAddress));
  });

  test('entfernt, während verbunden: Phase removed; entfernt, während '
      'getrennt: unknownDevice erst nach dem dritten stillen Schließen; nach '
      'restore an der Kassa kommt das Gerät von selbst wieder online',
      () async {
    final (code, ids) = await rig.pair();
    final client = await online(ids);
    await rig.hub.remove(code.deviceId);
    await untilPhase(client, LinkPhase.removed);
    // Er versucht es still weiter, aber nur alle searchEvery (300 ms).
    final dials = rig.dials.length;
    await settle(700);
    expect(rig.dials.length - dials, inInclusiveRange(1, 3));
    expect(client.state.value.phase, LinkPhase.removed);
    await rig.hub.restore(code.deviceId);
    await untilPhase(client, LinkPhase.online);

    final (code2, ids2) = await rig.pair();
    final second = await online(ids2);
    final phases = <LinkPhase>[];
    second.state.addListener(() => phases.add(second.state.value.phase));
    rig.blackout();
    await untilPhase(second, LinkPhase.offline);
    await rig.hub.remove(code2.deviceId);
    final before = rig.dials.length;
    var dialsAtUnknown = 0;
    second.state.addListener(() {
      if (second.state.value.phase == LinkPhase.unknownDevice &&
          dialsAtUnknown == 0) {
        dialsAtUnknown = rig.dials.length;
      }
    });
    final watch = Stopwatch()..start();
    rig.reachable = true;
    await untilPhase(second, LinkPhase.unknownDevice);
    // Drei stille Schließen hintereinander, je retry auseinander (ein
    // Versuch kann schon unterwegs gewesen sein).
    expect(dialsAtUnknown - before, inInclusiveRange(3, 4));
    expect(watch.elapsed, greaterThanOrEqualTo(rigRetry * 2));
    expect(phases.where((p) => p == LinkPhase.unknownDevice), hasLength(1));
    final after = rig.dials.length;
    await settle(700);
    expect(rig.dials.length - after, inInclusiveRange(1, 3));
    expect(second.state.value.phase, LinkPhase.unknownDevice);

    await rig.hub.restore(code2.deviceId);
    await untilPhase(second, LinkPhase.online);
    expect(second.state.value.staff, isNull);
  });

  test('die Kassa schließt einmal still (Zentrale gerade zu, Lauscher '
      'offen): das Handgerät bleibt nicht hängen, der nächste Versuch '
      'gelingt', () async {
    final (_, ids) = await rig.pair();
    final client = await online(ids);
    final phases = <LinkPhase>[];
    client.state.addListener(() => phases.add(client.state.value.phase));
    final dials = rig.dials.length;

    // Die Zentrale schließt; die Adresse nimmt weiter an (der Lauscher ist
    // noch offen), die Begrüßung endet ohne Antwort.
    await rig.hub.close();
    await rig.publisher.close();
    await until(() => rig.dials.length >= dials + 1, what: 'ein Versuch');
    await settle(30);
    rig.startHub();

    await untilPhase(client, LinkPhase.online);
    expect(phases, isNot(contains(LinkPhase.unknownDevice)));
    expect(content(client.state.value.mirror!), await rig.freshContent());
  });

  test('andere Version: Phase versionMismatch mit der Version der Kassa; hat '
      'die Kassa später dieselbe Version, kommt das Gerät von selbst online',
      () async {
    final (_, ids) = await rig.pair();
    final client = rig.client(ids, appVersion: '1.17.1');
    addTearDown(client.stop);
    client.start(lastAddress: rigAddress);
    await untilPhase(client, LinkPhase.versionMismatch);
    expect(client.state.value.requiredApp, rigApp);
    final dials = rig.dials.length;
    await settle(700);
    expect(rig.dials.length - dials, inInclusiveRange(1, 3));
    expect(client.state.value.phase, LinkPhase.versionMismatch);

    // Die Kassa bekommt die neue Version.
    rig.hubApp = '1.17.1';
    await rig.restartHub();
    await untilPhase(client, LinkPhase.online);
    expect(content(client.state.value.mirror!), await rig.freshContent());
  });

  test('nach einem Abriss findet die Suche die Kassa nicht: Phase notFound, '
      'der Stand bleibt; die Kassa ist wieder da: online', () async {
    final (_, ids) = await rig.pair();
    final client = await online(ids);
    final before = client.state.value.mirror!;
    rig
      ..blackout()
      ..hangDial = true; // ein Verbinden kommt nie zurück
    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.notFound);
    expect(client.state.value.mirror, same(before));
    final dials = rig.dials.length;
    await settle(700);
    expect(rig.dials.length, greaterThan(dials), reason: 'sucht weiter');
    expect(client.state.value.phase, LinkPhase.notFound);

    rig
      ..hangDial = false
      ..reachable = true;
    await untilPhase(client, LinkPhase.online);
    expect(content(client.state.value.mirror!), await rig.freshContent());
  });

  test('eine Lücke in seq: das Handgerät trennt, verbindet neu und hat danach '
      'den Stand der Kassa', () async {
    final (_, ids) = await rig.pair();
    final client = await online(ids);
    final links = rig.links.length;
    rig.publisher.dropNext = true;
    await tableOrder(rig.r.orders, number: 3, staff: rig.r.anna);
    await settle();
    expect(client.state.value.mirror!.orders, isEmpty, reason: 'verschluckt');
    await tableOrder(rig.r.orders, number: 7, staff: rig.r.anna);
    await until(() => rig.links.length > links, what: 'neu verbunden');
    await untilPhase(client, LinkPhase.online);
    await until(
      () => client.state.value.mirror!.orders.length == 2,
      what: 'beide Bestellungen',
    );
    expect(content(client.state.value.mirror!), await rig.freshContent());
  });

  test('send: Antwort kommt; Verbindung weg oder 5 s still: null; es wird '
      'nie von selbst noch einmal gesendet (die Kassa sieht genau eine '
      'Nachricht cmd)', () async {
    final (_, ids) = await rig.pair();
    final client = await online(ids);
    expect(await client.login('1111'), isA<LoginOk>());

    final a = await client.send('auftrag-1', rig.round(client, 4));
    expect(a!.ok, isTrue);
    expect(a.data['number'], 4);
    expect(rig.runner.runs, ['auftrag-1']);

    // Still: die Kassa arbeitet, antwortet aber nicht in der Frist.
    final gate = Completer<void>();
    rig.runner.gate = gate;
    final watch = Stopwatch()..start();
    expect(await client.send('auftrag-2', rig.round(client, 5)), isNull);
    expect(watch.elapsed, greaterThanOrEqualTo(rigAnswer - rigPing));
    expect(client.state.value.phase, LinkPhase.online);
    gate.complete();
    await settle(400);

    // Die Verbindung reißt, während er wartet.
    final gate3 = Completer<void>();
    rig.runner.gate = gate3;
    final pending = client.send('auftrag-3', rig.round(client, 6));
    await until(() => rig.runner.runs.contains('auftrag-3'));
    rig.links.last.$1.cut();
    expect(await pending, isNull);
    gate3.complete();
    await untilPhase(client, LinkPhase.online);

    // Ohne Verbindung: nichts geht hinaus.
    rig.blackout();
    await untilPhase(client, LinkPhase.offline);
    expect(await client.send('auftrag-4', rig.round(client, 7)), isNull);
    rig.reachable = true;
    await untilPhase(client, LinkPhase.online);
    await settle(600);

    expect(rig.runner.runs, ['auftrag-1', 'auftrag-2', 'auftrag-3']);
    expect((await rig.orderAt(5))!.rounds, hasLength(1));
    expect((await rig.orderAt(6))!.rounds, hasLength(1));
    expect(await rig.orderAt(7), isNull);
  });

  test('die Uhr des Handgeräts geht drei Stunden vor: nichts ändert sich an '
      'Phase, Stand und Antworten', () async {
    final handheldClock = FixedClock(
      rig.clock.value.add(const Duration(hours: 3)),
    );
    final handheldDb = KassaDatabase(NativeDatabase.memory());
    addTearDown(handheldDb.close);
    final (_, ids) = await rig.pair();
    final client = await online(ids);
    final drafts = HandheldDrafts(
      repo: HandheldDraftRepository(handheldDb, handheldClock),
      client: client,
      uuid: const Uuid(),
    );
    addTearDown(drafts.dispose);
    await drafts.load();

    // Der Stand trägt die Zeit der Kassa.
    expect(client.state.value.mirror!.at, rig.clock.value.toUtc());
    expect(content(client.state.value.mirror!), await rig.freshContent());
    expect(await client.login('1111'), isA<LoginOk>());

    final cola = client.state.value.mirror!.catalog.item('cola');
    await drafts.update('table:4', (c) => c.add(cola));
    final placed = await drafts.place('table:4', const RemotePlace.table(4));
    expect((placed as Placed).number, 4);
    expect(placed.kind, OrderKind.table);

    // Die Zeit springt am Handgerät noch einmal: nichts geschieht.
    handheldClock.value = handheldClock.value.add(const Duration(hours: 5));
    await settle(800);
    expect(client.state.value.phase, LinkPhase.online);
    await until(
      () => client.state.value.mirror!.orders.any((o) => o.number == 4),
    );
    expect(content(client.state.value.mirror!), await rig.freshContent());
    expect(client.state.value.staff!.name, 'Anna');
  });

  test('ein großer Stand kommt in Teilen: das Handgerät setzt ihn zusammen '
      'und ist online; fehlt ein Teil oder kommt eines außer der Reihe, trennt '
      'es und verbindet neu', () async {
    final (code, ids) = await rig.pair();
    // Der Stand der Kassa als Text, in drei Teile geschnitten.
    final text = jsonEncode(
      (await rig.publisher.current()).toJson(),
    );
    final third = text.length ~/ 3;
    final pieces = [
      text.substring(0, third),
      text.substring(third, 2 * third),
      text.substring(2 * third),
    ];
    // Je Verbindung die Reihenfolge der Teile, die die Kassa schickt.
    final scripts = [
      [0, 2],
      [1],
      [0, 1, 2],
    ];
    var dials = 0;
    final closed = <int>[];
    Future<FrameChannel> dial(String to) async {
      final n = dials++;
      final (hand, reg) = MemoryFrameChannel.pair();
      unawaited(() async {
        final accepted = await acceptLink(
          reg,
          lookup: (_) async => code.key,
          bind: (_, _) async => true,
          appVersion: rigApp,
          info: (_) async => (number: code.number, name: 'YICHI'),
        );
        final link = accepted!.link;
        var first = true;
        link.messages.listen(
          (m) {
            if (m['t'] != 'ping') return;
            link.send({'t': 'pong'});
            if (!first) return;
            first = false;
            for (final i in scripts[min(n, scripts.length - 1)]) {
              link.send({
                't': 'state',
                'part': i,
                'parts': pieces.length,
                'text': pieces[i],
              });
            }
          },
          onDone: () => closed.add(n),
        );
      }());
      return hand;
    }

    final client = HandheldClient(
      dial: dial,
      identities: ids,
      finder: FakeFinder(rig),
      appVersion: rigApp,
      onAddress: (_) async {},
      ping: rigPing,
      silence: rigSilence,
      answer: rigAnswer,
      retry: rigRetry,
      searchEvery: rigSearchEvery,
    );
    addTearDown(client.stop);
    client.start(lastAddress: rigAddress);
    await untilPhase(client, LinkPhase.online);
    expect(dials, 3);
    expect(closed, [0, 1], reason: 'Teil 1 fehlte; Teil 1 kam zuerst');
    expect(content(client.state.value.mirror!), await rig.freshContent());
  });
}
