// Stufe 4b-1, Task 6: die Zentrale an der Kassa (Spec 5.2, 5.5, 5.6, 7).
// Ein Handgerät ist hier ein `openLink` über `MemoryFrameChannel` und rohe
// Nachrichten. Alle Schlüssel und Installationen sind offensichtliche
// Muster; die PINs sind die der Testkassa.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/handheld_repository.dart';
import 'package:kassa/data/staff_repository.dart';
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/hub.dart';
import 'package:kassa/remote/mirror.dart';
import 'package:kassa/remote/mirror_publisher.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/secure_link.dart';

import '../support/orders.dart';
import 'handheld_rig.dart' show until;
import 'runner_rig.dart';

const _app = '1.17.0';
const _installA = 'a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1';
const _installB = 'b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2';
const _addresses = ['192.0.2.20'];
const _wait = Duration(seconds: 5);

/// Die Abschnitte von [m] ohne Nummer und Zeit.
Map<String, dynamic> _content(RegisterMirror m) =>
    m.toJson()
      ..remove('seq')
      ..remove('at');

var _cmdNo = 0;

/// Eine Runde mit [qty] Cola an Tisch [table], als JSON für `cmd`.
Map<String, dynamic> _round(int table, {int qty = 1}) => PlaceRound(
  place: RemotePlace.table(table),
  lines: [
    RemoteLine(
      lineId: 'zeile-${_cmdNo++}',
      itemId: 'cola',
      quantity: qty,
      optionIds: const [],
      course: 0,
    ),
  ],
  menuStamp: 'karte-1',
).toJson();

/// Ein Handgerät im Test: die Nachrichten der Kassa sammeln sich in
/// [inbox]; [mirror] ist der Stand aus `state` und allen `change`.
class _Hand {
  _Hand(this.hand, this.reg, this.link, this.number, this.name, this.ended) {
    link.messages.listen(
      (m) {
        inbox.add(m);
        if (m['t'] == 'state' && m.containsKey('parts')) {
          // Ein Stand in Teilen: nach dem letzten zusammensetzen.
          _parts.write(m['text'] as String);
          if (m['part'] == (m['parts'] as int) - 1) {
            mirror = RegisterMirror.fromJson(
              jsonDecode(_parts.toString()) as Map<String, dynamic>,
            );
          }
        } else if (m['t'] == 'state') {
          mirror = RegisterMirror.fromJson(
            m['mirror'] as Map<String, dynamic>,
          );
        } else if (m['t'] == 'change') {
          mirror = mirror!.apply(
            MirrorChange.fromJson(m['change'] as Map<String, dynamic>),
          );
        }
        _poke();
      },
      onDone: () {
        closed = true;
        _poke();
      },
    );
  }

  final MemoryFrameChannel hand, reg;
  final SecureLink link;
  final int number;
  final String name;

  /// Das Ende von `hub.attach` für diese Verbindung.
  final Future<void> ended;
  final inbox = <Map<String, dynamic>>[];
  final _parts = StringBuffer();
  final _waiters = <Completer<void>>[];
  RegisterMirror? mirror;
  bool closed = false;

  void _poke() {
    for (final c in [..._waiters]) {
      if (!c.isCompleted) c.complete();
    }
    _waiters.clear();
  }

  void send(Map<String, dynamic> m) => link.send(m);

  /// Die erste noch nicht genommene Nachricht der Art [t].
  Future<Map<String, dynamic>> take(String t) async {
    while (true) {
      final i = inbox.indexWhere((m) => m['t'] == t);
      if (i >= 0) return inbox.removeAt(i);
      if (closed) throw StateError('Verbindung zu, ohne $t');
      final c = Completer<void>();
      _waiters.add(c);
      await c.future.timeout(_wait);
    }
  }

  /// Wartet, bis die Kassa die Verbindung schließt.
  Future<void> untilClosed() async {
    while (!closed) {
      final c = Completer<void>();
      _waiters.add(c);
      await c.future.timeout(_wait);
    }
  }

  bool has(String t) => inbox.any((m) => m['t'] == t);

  Future<Map<String, dynamic>> login(String pin) async {
    send({'t': 'login', 'pin': pin});
    return take('loginResult');
  }

  Future<Map<String, dynamic>> cmd(String id, Map<String, dynamic> c) async {
    send({'t': 'cmd', 'id': id, 'c': c});
    final a = await take('answer');
    expect(a['id'], id);
    return a['a'] as Map<String, dynamic>;
  }
}

/// Die Personen der Kassa für die Zentrale: zählt [findByPin]; ist
/// [gate] gesetzt, wartet der nächste Aufruf von [all] darauf (einmal) und
/// meldet vorher [entered].
class _SpyStaff extends StaffRepository {
  _SpyStaff(super.db);

  int findByPinCalls = 0;
  Completer<void>? gate;
  Completer<void> entered = Completer<void>();

  @override
  Future<Staff?> findByPin(String pin) {
    findByPinCalls++;
    return super.findByPin(pin);
  }

  @override
  Future<List<Staff>> all() async {
    final g = gate;
    if (g != null) {
      gate = null;
      entered.complete();
      await g.future;
    }
    return super.all();
  }
}

class _Rig {
  _Rig._(this.r, this.keys, this.publisher, this.hub, this.staff);

  final RunnerRig r;
  final MemoryHandheldKeys keys;
  final MirrorPublisher publisher;
  final HandheldHub hub;
  final _SpyStaff staff;

  HandheldRepository get handhelds => r.handhelds;

  static MirrorPublisher _publisher(RunnerRig r) => MirrorPublisher(
    catalog: r.shop.catalogRepo,
    translations: TranslationRepository(r.shop.db),
    staff: r.shop.staffRepo,
    settings: r.settings,
    soldOut: r.soldOut,
    orders: r.orders,
    slips: r.slips,
    clock: r.shop.clock,
  );

  static Future<_Rig> open() async {
    final r = await RunnerRig.open();
    final keys = MemoryHandheldKeys();
    final publisher = _publisher(r);
    final staff = _SpyStaff(r.shop.db);
    final hub = HandheldHub(
      handhelds: r.handhelds,
      keys: keys,
      staff: staff,
      runner: r.runner,
      publisher: publisher,
      businessName: () async => 'YICHI',
      clock: r.shop.clock,
      appVersion: _app,
    );
    return _Rig._(r, keys, publisher, hub, staff);
  }

  void advance(Duration d) =>
      r.shop.clock.value = r.shop.clock.value.add(d);

  Future<PairingCode> pair() =>
      hub.startPairing(addresses: _addresses, port: handheldPort);

  DeviceIdentity identity(PairingCode code, [String install = _installA]) =>
      DeviceIdentity(
        deviceId: code.deviceId,
        key: code.key,
        installId: install,
      );

  /// Begrüßt die Kassa; noch keine Nachricht danach.
  Future<_Hand> connect(PairingCode code, [String install = _installA]) async {
    final (hand, reg) = MemoryFrameChannel.pair();
    final ended = hub.attach(reg);
    final opened = await openLink(
      hand,
      identity: identity(code, install),
      appVersion: _app,
    );
    return _Hand(
      hand,
      reg,
      opened.link,
      opened.number,
      opened.registerName,
      ended,
    );
  }

  /// Begrüßt und schickt ein Lebenszeichen: danach gilt das Gerät als
  /// verbunden.
  Future<_Hand> online(PairingCode code) async {
    final h = await connect(code);
    h.send({'t': 'ping'});
    await h.take('pong');
    return h;
  }

  /// Versucht zu begrüßen; die Zahl der Bytes, die die Kassa geschickt hat,
  /// und wie [openLink] ausging (null: verbunden).
  Future<(int, LinkRefused?)> tryConnect(
    PairingCode code, [
    String install = _installA,
  ]) async {
    final (hand, reg) = MemoryFrameChannel.pair();
    var sent = 0;
    reg.onSend = (f) {
      sent += f.length;
      return f;
    };
    final ended = hub.attach(reg);
    LinkRefused? refused;
    try {
      final opened = await openLink(
        hand,
        identity: identity(code, install),
        appVersion: _app,
      );
      await opened.link.close();
    } on LinkRefused catch (e) {
      refused = e;
    }
    await ended;
    return (sent, refused);
  }

  /// Der Stand, wie ein neuer Publisher ihn jetzt aus der Datenbank liest.
  Future<Map<String, dynamic>> fresh() async {
    final p = _publisher(r);
    final m = await p.current();
    await p.close();
    return _content(m);
  }

  Future<void> close() async {
    await hub.close();
    await publisher.close();
    await r.close();
  }
}

/// Etwas länger, als die Zentrale braucht, um nach der Uhr zu schauen
/// (250 ms) und der Publisher, um eine Änderung zu melden (50 ms).
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 400));

void main() {
  late _Rig rig;

  setUp(() async => rig = await _Rig.open());
  tearDown(() => rig.close());

  test('startPairing legt Zeile und Schlüssel an; der Code trägt Nummer, '
      'Name, Adressen; paired meldet beim ersten Verbinden', () async {
    final code = await rig.pair();
    final row = (await rig.handhelds.find(code.deviceId))!;
    expect(row.number, 1);
    expect(row.isPaired, isFalse);
    expect(
      row.expiresAt,
      rig.r.shop.clock.value.add(const Duration(minutes: 5)),
    );
    expect(await rig.keys.keyOf(code.deviceId), code.key);
    expect(code.key.length, 32);
    expect(code.deviceId, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(code.number, 1);
    expect(code.businessName, 'YICHI');
    expect(code.addresses, _addresses);
    expect(code.port, handheldPort);
    expect(code.appVersion, _app);
    expect(PairingCode.tryParse(code.encode())!.deviceId, code.deviceId);

    var paired = false;
    unawaited(rig.hub.paired(code).then((_) => paired = true));
    final h = await rig.connect(code);
    expect((h.number, h.name), (1, 'YICHI'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(paired, isFalse, reason: 'erst nach der ersten Nachricht');
    h.send({'t': 'ping'});
    await rig.hub.paired(code).timeout(_wait);
    expect(paired, isTrue);
    expect((await rig.handhelds.find(code.deviceId))!.isPaired, isTrue);

    final second = await rig.pair();
    expect(second.number, 2);
    expect(second.deviceId, isNot(code.deviceId));
  });

  test('nach fünf Minuten (Uhr der Kassa) wird der Code abgelehnt, ohne '
      'ein Byte; die Uhr des Handgeräts spielt keine Rolle', () async {
    // Der Code trägt keine Zeit: nur die Uhr der Kassa zählt.
    final early = await rig.pair();
    final late = await rig.pair();
    final body = early.encode().substring('KASSAHG1.'.length);
    final json =
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(body))))
            as Map<String, dynamic>;
    expect(json.keys.toSet(), {'v', 'a', 'p', 'i', 'k', 'n', 'b', 'app'});

    rig.advance(const Duration(minutes: 4, seconds: 59));
    final (sentEarly, refusedEarly) = await rig.tryConnect(early);
    expect(refusedEarly, isNull);
    expect(sentEarly, greaterThan(0));

    rig.advance(const Duration(seconds: 1));
    final (sent, refused) = await rig.tryConnect(late);
    expect(refused?.reason, 'silent');
    expect(sent, 0);
    expect((await rig.handhelds.find(late.deviceId))!.isPaired, isFalse);
  });

  test('ein zweites Gerät mit demselben Code (andere Installation) wird '
      'abgelehnt', () async {
    final code = await rig.pair();
    final first = await rig.online(code);

    final (sent, refused) = await rig.tryConnect(code, _installB);
    expect(refused?.reason, 'silent');
    expect(sent, 0);

    first.send({'t': 'ping'});
    await first.take('pong');
    expect(first.closed, isFalse);
    expect(
      (await rig.handhelds.find(code.deviceId))!.installId,
      _installA,
    );
  });

  test('nach der Begrüßung kommt state mit dem Stand der Datenbank; eine '
      'Runde an der Kassa kommt als change', () async {
    await tableOrder(rig.r.orders, number: 3, staff: rig.r.anna);
    final code = await rig.pair();
    final h = await rig.connect(code);
    await _settle();
    expect(h.inbox, isEmpty, reason: 'vor der ersten Nachricht kein Stand');
    expect(rig.publisher.openFeeds, 0);
    h.send({'t': 'ping'});
    final state = await h.take('state');
    await h.take('pong');
    expect(rig.publisher.openFeeds, 1);
    expect(
      _content(
        RegisterMirror.fromJson(state['mirror'] as Map<String, dynamic>),
      ),
      await rig.fresh(),
    );
    expect(h.mirror!.orders.single.number, 3);

    await tableOrder(rig.r.orders, number: 7, staff: rig.r.anna);
    final change = await h.take('change');
    final put = (change['change'] as Map<String, dynamic>)['put'] as List;
    expect(put, hasLength(1));
    expect(_content(h.mirror!), await rig.fresh());
    expect(h.mirror!.orders.map((o) => o.number).toSet(), {3, 7});
  });

  test('login: richtige PIN gibt staff und token; falsche wrongPin; nach '
      'fünf falschen paused mit retrySeconds; nach einer Minute geht es '
      'wieder; die Pause gilt auch nach neuem Verbinden', () async {
    final code = await rig.pair();
    var h = await rig.connect(code);

    final ok = await h.login('1111');
    expect(ok['ok'], isTrue);
    expect(ok['staff'], {
      'id': rig.r.anna.id,
      'name': 'Anna',
      'role': 'staff',
    });
    expect(ok['token'], isA<String>());
    expect(ok.containsKey('reason'), isFalse);

    for (var i = 1; i <= 4; i++) {
      final wrong = await h.login('9999');
      expect(wrong['ok'], isFalse);
      expect(wrong['reason'], 'wrongPin');
      expect(wrong.containsKey('staff'), isFalse);
      expect(wrong.containsKey('token'), isFalse);
    }
    final fifth = await h.login('9999');
    expect((fifth['ok'], fifth['reason'], fifth['retrySeconds']), (
      false,
      'paused',
      60,
    ));
    // In der Pause hilft auch die richtige PIN nicht.
    final right = await h.login('1111');
    expect((right['ok'], right['reason']), (false, 'paused'));
    expect(right.containsKey('token'), isFalse);

    rig.advance(const Duration(seconds: 30));
    await h.link.close();
    h = await rig.connect(code);
    final again = await h.login('2222');
    expect((again['ok'], again['reason'], again['retrySeconds']), (
      false,
      'paused',
      30,
    ));

    rig.advance(const Duration(seconds: 30));
    await h.link.close();
    h = await rig.connect(code);
    final back = await h.login('2222');
    expect(back['ok'], isTrue);
    expect((back['staff'] as Map)['name'], 'Chef');
    expect((back['staff'] as Map)['role'], 'chef');
    expect(await h.login('9999'), containsPair('reason', 'wrongPin'));
  });

  test('resume mit token nach neuem Verbinden: dieselbe Person; nach '
      'logout, nach restore oder mit erfundenem token: nein', () async {
    final code = await rig.pair();
    var h = await rig.connect(code);
    final token = (await h.login('3333'))['token'] as String;
    await h.link.close();

    Future<Map<String, dynamic>> resume(String t) async {
      h = await rig.connect(code);
      h.send({'t': 'resume', 'token': t});
      return h.take('resumeResult');
    }

    final r1 = await resume(token);
    expect(r1['ok'], isTrue);
    expect(r1['staff'], {
      'id': rig.r.ben.id,
      'name': 'Ben',
      'role': 'staff',
    });
    // Angemeldet: ein Auftrag geht durch.
    expect((await h.cmd('r-1', _round(4)))['ok'], isTrue);

    h.send({'t': 'logout'});
    expect(
      (await h.cmd('r-2', _round(4)))['refusal'],
      'notAllowed',
      reason: 'nach logout nicht mehr angemeldet',
    );
    await h.link.close();
    final r2 = await resume(token);
    expect(r2['ok'], isFalse);
    expect(r2.containsKey('staff'), isFalse);

    final token2 = (await h.login('3333'))['token'] as String;
    expect(token2, isNot(token));
    await rig.hub.remove(code.deviceId);
    await h.untilClosed();
    await rig.hub.restore(code.deviceId);
    expect((await resume(token2))['ok'], isFalse);

    final token3 = (await h.login('3333'))['token'] as String;
    await h.link.close();
    final made = token3.split('').reversed.join();
    expect((await resume(made))['ok'], isFalse);
    expect((await resume('abc'))['ok'], isFalse);
    expect((await resume(token3))['ok'], isTrue);
  });

  test('cmd ohne Anmeldung: notAllowed; angemeldet: Antwort des Runners; '
      'derselbe cmd auf einer neuen Verbindung: dieselbe Antwort, einmal '
      'ausgeführt', () async {
    final code = await rig.pair();
    var h = await rig.connect(code);
    final round = _round(5, qty: 2);

    expect(
      await h.cmd('c-1', round),
      const RemoteAnswer.refused(Refusal.notAllowed).toJson(),
    );
    expect(await rig.handhelds.answerOf('c-1'), isNull);

    final token = (await h.login('1111'))['token'] as String;
    final first = await h.cmd('c-1', round);
    expect(first['ok'], isTrue);
    expect((first['data'] as Map)['number'], 5);
    expect(
      jsonDecode((await rig.handhelds.answerOf('c-1'))!),
      first,
    );
    await h.link.close();

    h = await rig.connect(code);
    h.send({'t': 'resume', 'token': token});
    await h.take('resumeResult');
    expect(await h.cmd('c-1', round), first);

    final orders = await rig.r.orders.openForHandhelds();
    final order = orders.single;
    expect(lineOfItem(order, 'cola').orderedQuantity, 2);
    expect(rig.r.kitchen, hasLength(1));
    final events = await rig.r.orders.events(order.id);
    expect(events.where((e) => e.staffName == 'Anna'), isNotEmpty);
  });

  test('ask: bekannte Nummer mit Antwort, unbekannte known false', () async {
    final code = await rig.pair();
    final h = await rig.connect(code);
    await h.login('1111');
    final a = await h.cmd('k-1', _round(6));

    h.send({'t': 'ask', 'id': 'k-1'});
    final known = await h.take('askResult');
    expect(known, {'v': 1, 't': 'askResult', 'id': 'k-1', 'known': true, 'a': a});

    h.send({'t': 'ask', 'id': 'gibt-es-nicht'});
    final unknown = await h.take('askResult');
    expect(unknown['id'], 'gibt-es-nicht');
    expect(unknown['known'], isFalse);
    expect(unknown['a'], isNull);
  });

  test('die Person wird an der Kassa gelöscht: der nächste cmd wird nicht '
      'ausgeführt, sessionEnded kommt; ein früherer Chef bekommt bei cancel '
      'notAllowed', () async {
    final code = await rig.pair();
    final h = await rig.connect(code);
    final token = (await h.login('3333'))['token'] as String;
    await rig.r.shop.db.customUpdate(
      'DELETE FROM staff WHERE id = ?',
      variables: [Variable(rig.r.ben.id)],
      updates: {rig.r.shop.db.staffRows},
    );
    final counts = await rig.r.orderCounts();

    h.send({'t': 'cmd', 'id': 's-1', 'c': _round(8)});
    await h.take('sessionEnded');
    expect(h.has('answer'), isFalse);
    expect(await rig.handhelds.answerOf('s-1'), isNull);
    expect(await rig.r.orderCounts(), counts);
    h.send({'t': 'resume', 'token': token});
    expect((await h.take('resumeResult'))['ok'], isFalse);

    // Ein Chef, der keiner mehr ist.
    await rig.r.configure((s) => s.copyWith(orderCancelChefOnly: true));
    final order = await tableOrder(rig.r.orders, number: 9);
    expect((await h.login('2222'))['ok'], isTrue);
    await rig.r.shop.db.customUpdate(
      "UPDATE staff SET role = 'staff' WHERE id = ?",
      variables: [Variable(rig.r.chef.id)],
      updates: {rig.r.shop.db.staffRows},
    );
    final cancel = CancelLine(
      orderId: order.id,
      lineId: lineOfItem(order, 'cola').id,
      quantity: 1,
      reason: CancelReason.guestDeclined,
    ).toJson();
    expect(
      await h.cmd('s-2', cancel),
      const RemoteAnswer.refused(Refusal.notAllowed).toJson(),
    );
    final after = (await rig.r.orders.find(order.id))!;
    expect(lineOfItem(after, 'cola').cancelledQuantity, 0);
  });

  test('eine aufgezeichnete Begrüßung trennt die lebende Verbindung des '
      'echten Geräts nicht', () async {
    final code = await rig.pair();
    final recorded = <Uint8List>[];
    final (hand, reg) = MemoryFrameChannel.pair();
    hand.onSend = (f) {
      recorded.add(Uint8List.fromList(f));
      return f;
    };
    unawaited(rig.hub.attach(reg));
    final opened = await openLink(
      hand,
      identity: rig.identity(code),
      appVersion: _app,
    );
    final real = _Hand(hand, reg, opened.link, 1, 'YICHI', Future.value());
    await real.login('1111');

    expect(rig.publisher.openFeeds, 1);

    // Dieselbe Begrüßung 20-mal eingespielt: nie mehr als die kurze
    // Antwort, kein Stand, kein Strom.
    final replies = <List<Uint8List>>[];
    final ends = <Future<void>>[];
    for (var i = 0; i < 20; i++) {
      final (fake, fakeReg) = MemoryFrameChannel.pair();
      ends.add(rig.hub.attach(fakeReg));
      final got = <Uint8List>[];
      replies.add(got);
      fake.frames.listen(got.add);
      fake.send(recorded[0]);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _settle();
    expect(rig.publisher.openFeeds, 1);
    for (final got in replies) {
      expect(got, hasLength(1));
      expect(got.single[0], 0x02, reason: 'nur das welcome');
    }
    // Je Gerät höchstens eine wartende: die ersten 19 sind schon zu.
    for (final e in ends.take(19)) {
      await e.timeout(_wait);
    }
    // Die Anmeldung, noch einmal eingespielt, beendet die letzte.
    final (fake, fakeReg) = MemoryFrameChannel.pair();
    final fakeEnded = rig.hub.attach(fakeReg);
    final answers = <Uint8List>[];
    final fakeSub = fake.frames.listen(answers.add);
    fake.send(recorded[0]);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    fake.send(recorded[1]);
    await fakeEnded.timeout(_wait);
    await fakeSub.cancel();
    expect(answers, hasLength(1));
    expect(rig.publisher.openFeeds, 1);

    real.send({'t': 'ping'});
    await real.take('pong');
    expect(real.closed, isFalse);
    expect(rig.hub.presence.value.single.connected, isTrue);
    expect(rig.hub.presence.value.single.staffName, 'Anna');
    expect((await real.cmd('e-1', _round(11)))['ok'], isTrue);
  });

  test('das Gerät verbindet sich neu, während auf der alten Verbindung noch '
      'ein cmd unterwegs ist: kommt er vor dem Ersetzen an, kennt ask ihn; '
      'kommt er danach an, wird er nie ausgeführt', () async {
    final code = await rig.pair();
    final old = await rig.connect(code);
    final token = (await old.login('1111'))['token'] as String;

    // Vorher angekommen: die Antwort geht verloren.
    old.reg.onSend = (_) => null;
    old.send({'t': 'cmd', 'id': 'u-1', 'c': _round(12)});
    for (var i = 0; i < 100; i++) {
      if (await rig.handhelds.answerOf('u-1') != null) break;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final fresh = await rig.connect(code);
    fresh.send({'t': 'resume', 'token': token});
    expect((await fresh.take('resumeResult'))['ok'], isTrue);
    await old.untilClosed();
    fresh.send({'t': 'ask', 'id': 'u-1'});
    final asked = await fresh.take('askResult');
    expect(asked['known'], isTrue);
    expect((asked['a'] as Map)['ok'], isTrue);

    expect(rig.publisher.openFeeds, 1, reason: 'die ersetzte bestellt ab');

    // Danach angekommen: der cmd ist auf "fresh" schon gelesen und wartet
    // auf die Personen der Kassa, als die neue Verbindung gilt.
    final counts = await rig.r.orderCounts();
    final gate = Completer<void>();
    rig.staff
      ..entered = Completer<void>()
      ..gate = gate;
    fresh.send({'t': 'cmd', 'id': 'u-2', 'c': _round(13)});
    await rig.staff.entered.future.timeout(_wait);
    final next = await rig.connect(code);
    next.send({'t': 'ping'});
    await next.take('pong');
    await fresh.untilClosed();
    gate.complete();
    await _settle();

    next.send({'t': 'ask', 'id': 'u-2'});
    expect((await next.take('askResult'))['known'], isFalse);
    expect(await rig.handhelds.answerOf('u-2'), isNull);
    expect(await rig.r.orderCounts(), counts);
    expect(fresh.has('answer'), isFalse);
    expect(rig.publisher.openFeeds, 1);
    final tables = (await rig.r.orders.openForHandhelds())
        .map((o) => o.number)
        .toSet();
    expect(tables, {12});
  });

  test('acht Geräte zugleich, je 50 Aufträge: jeder Stand am Ende gleich '
      'dem der Datenbank', () async {
    final hands = <_Hand>[];
    for (var d = 0; d < 8; d++) {
      final h = await rig.connect(await rig.pair());
      h.send({'t': 'ping'});
      await h.take('state');
      expect((await h.login(['1111', '2222', '3333'][d % 3]))['ok'], isTrue);
      hands.add(h);
    }
    // In zwei Schüben zu 25 (höchstens 32 offene Nachrichten je
    // Verbindung).
    for (final from in [0, 25]) {
      for (var i = from; i < from + 25; i++) {
        for (var d = 0; d < 8; d++) {
          hands[d].send({'t': 'cmd', 'id': 'g-$d-$i', 'c': _round(20 + d)});
        }
      }
      for (var d = 0; d < 8; d++) {
        for (var i = from; i < from + 25; i++) {
          final a = await hands[d].take('answer');
          expect(a['id'], 'g-$d-$i');
          expect((a['a'] as Map)['ok'], isTrue);
        }
      }
    }
    final want = await rig.fresh();
    expect(want['orders'], hasLength(8));
    for (final h in hands) {
      for (var i = 0; i < 50; i++) {
        if (jsonEncode(_content(h.mirror!)) == jsonEncode(want)) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(_content(h.mirror!), want);
    }
    for (final o in await rig.r.orders.openForHandhelds()) {
      final cola = o.lines.where((l) => l.snapshot.itemId == 'cola');
      expect(cola.fold<int>(0, (n, l) => n + l.orderedQuantity), 50);
    }
    expect(rig.publisher.openFeeds, 8);
    await rig.hub.close();
    for (final h in hands) {
      await h.untilClosed();
    }
    expect(rig.publisher.openFeeds, 0);
  });

  test('interimFailed schickt notice an genau dieses Gerät', () async {
    final one = await rig.online(await rig.pair());
    final two = await rig.online(await rig.pair());
    final ids = rig.hub.presence.value.map((p) => p.handheldId).toList();

    rig.hub.interimFailed(ids[0], 'bestellung-1');
    final notice = await one.take('notice');
    expect(notice, {
      'v': 1,
      't': 'notice',
      'k': 'interimFailed',
      'orderId': 'bestellung-1',
    });
    two.send({'t': 'ping'});
    await two.take('pong');
    expect(two.has('notice'), isFalse);
    // Ein Gerät, das nicht verbunden ist: nichts geschieht.
    rig.hub.interimFailed('00000000000000000000000000000000', 'x');
  });

  test('ungültige Nachrichten: cmd mit unlesbarem Auftrag bekommt failed '
      'ohne Runner; unbekanntes t oder fehlendes Feld schließt nur diese '
      'Verbindung', () async {
    final one = await rig.online(await rig.pair());
    final two = await rig.online(await rig.pair());
    await one.login('1111');
    final counts = await rig.r.orderCounts();

    expect(
      await one.cmd('x-1', {'kind': 'placeRound', 'place': 7}),
      const RemoteAnswer.refused(Refusal.failed).toJson(),
    );
    expect(
      await one.cmd('x-2', {
        ..._round(1),
        'place': {'kind': 'table', 'number': 100},
      }),
      const RemoteAnswer.refused(Refusal.failed).toJson(),
    );
    expect(await rig.handhelds.answerOf('x-1'), isNull);
    expect(await rig.r.orderCounts(), counts);

    one.send({'t': 'gibt-es-nicht'});
    await one.untilClosed();
    final three = await rig.online(await rig.pair());
    three.send({'t': 'login'});
    await three.untilClosed();
    final four = await rig.online(await rig.pair());
    await four.login('2222');
    four.send({'t': 'cmd', 'id': 'x-3'});
    await four.untilClosed();
    final five = await rig.online(await rig.pair());
    await five.login('2222');
    five.send({'t': 'cmd', 'id': 'x-4', 'c': [_round(1)]});
    await five.untilClosed();
    expect(four.has('answer') || five.has('answer'), isFalse);
    expect(await rig.r.orderCounts(), counts);

    two.send({'t': 'ping'});
    await two.take('pong');
    expect(two.closed, isFalse);
    await _settle();
    expect(rig.publisher.openFeeds, 1, reason: 'nur noch "two" lebt');
  });

  test('login nimmt nur genau vier Ziffern: alles andere ist wrongPin ohne '
      'Suche und zählt als falscher Versuch', () async {
    final h = await rig.online(await rig.pair());
    for (final pin in ['111', '11111', 'abcd', '', ' 111']) {
      final r = await h.login(pin);
      expect(r['ok'], isFalse);
      expect(r['reason'], pin == ' 111' ? 'paused' : 'wrongPin');
    }
    expect(rig.staff.findByPinCalls, 0);
    expect((await h.login('1111'))['reason'], 'paused');
    expect(rig.staff.findByPinCalls, 0);
  });

  test('mehr als 32 offene Nachrichten einer Verbindung beenden sie', () async {
    expect(maxOpenMessages, 32);
    final one = await rig.online(await rig.pair());
    final two = await rig.online(await rig.pair());
    await one.login('1111');
    await two.login('1111');
    final gate = Completer<void>();
    rig.staff.gate = gate;
    // Die erste wartet auf die Personen, 31 dahinter: 32 offen.
    for (var i = 0; i < 32; i++) {
      one.send({'t': 'cmd', 'id': 'q-$i', 'c': _round(30)});
    }
    await rig.staff.entered.future.timeout(_wait);
    one.send({'t': 'ping'});
    await one.take('pong');
    expect(one.closed, isFalse);
    one.send({'t': 'ask', 'id': 'q-0'});
    await one.untilClosed();
    gate.complete();
    await _settle();

    two.send({'t': 'ping'});
    await two.take('pong');
    expect(two.closed, isFalse);
    expect(rig.publisher.openFeeds, 1);
  });

  test('Schlüssel im geschützten Speicher: je Gerät einer; das eigene Gerät '
      'am Handgerät', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const keys = SecureHandheldKeys();
    final key = Uint8List.fromList(List.generate(32, (i) => i));
    expect(await keys.keyOf(_installA), isNull);
    await keys.put(_installA, key);
    expect(await keys.keyOf(_installA), key);
    expect(await keys.keyOf(_installB), isNull);
    await keys.delete(_installA);
    expect(await keys.keyOf(_installA), isNull);

    const store = SecureIdentityStore();
    expect(await store.read(), isNull);
    await store.write(
      DeviceIdentity(deviceId: _installA, key: key, installId: _installB),
    );
    final read = (await store.read())!;
    expect(read.deviceId, _installA);
    expect(read.key, key);
    expect(read.installId, _installB);
    await store.clear();
    expect(await store.read(), isNull);

    final memory = MemoryIdentityStore();
    expect(await memory.read(), isNull);
  });

  test('remove: das Gerät bekommt removed und wird getrennt; neues '
      'Verbinden wird ohne ein Byte abgelehnt; restore lässt es wieder '
      'herein; nach einer Minute ist der Schlüssel gelöscht', () async {
    final code = await rig.pair();
    final id = code.deviceId;
    final h = await rig.online(code);
    await h.login('1111');

    await rig.hub.remove(id);
    await h.untilClosed();
    expect(h.inbox.where((m) => m['t'] == 'removed'), hasLength(1));
    await _settle();
    expect(rig.hub.presence.value, isEmpty);
    expect(rig.publisher.openFeeds, 0);

    final (sent, refused) = await rig.tryConnect(code);
    expect(refused?.reason, 'silent');
    expect(sent, 0);

    await rig.hub.restore(id);
    final back = await rig.online(code);
    await _settle();
    expect(rig.hub.presence.value.single.connected, isTrue);
    expect(await rig.keys.keyOf(id), code.key);

    await rig.hub.remove(id);
    await back.untilClosed();
    await _settle();
    expect(rig.publisher.openFeeds, 0);
    rig.advance(const Duration(seconds: 30));
    await _settle();
    expect(rig.keys.deviceIds, contains(id));
    expect(await rig.handhelds.find(id), isNotNull);
    rig.advance(const Duration(seconds: 31));
    await _settle();
    expect(rig.keys.deviceIds, isNot(contains(id)));
    expect(await rig.handhelds.find(id), isNull);
  });

  test('presence: verbunden mit Name der Person; nach 6 s ohne Nachricht '
      'getrennt mit lastSeenAt', () async {
    final code = await rig.pair();
    await _settle();
    expect(rig.hub.presence.value, isEmpty, reason: 'noch nicht gekoppelt');
    final h = await rig.connect(code);
    await h.login('1111');
    final seen = rig.r.shop.clock.value;
    await _settle();
    expect(rig.hub.presence.value, [
      HubPresence(
        handheldId: code.deviceId,
        number: 1,
        connected: true,
        lastSeenAt: seen,
        staffName: 'Anna',
      ),
    ]);

    rig.advance(const Duration(seconds: 5, milliseconds: 900));
    await _settle();
    expect(h.closed, isFalse);
    expect(rig.hub.presence.value.single.connected, isTrue);
    rig.advance(const Duration(milliseconds: 100));
    await h.untilClosed();
    await _settle();
    final p = rig.hub.presence.value.single;
    expect(p.connected, isFalse);
    expect(p.lastSeenAt, seen);
    expect(p.staffName, isNull);
    expect(p.number, 1);
    expect(rig.publisher.openFeeds, 0);
  });
  test('ein Stand über 16 KiB kommt in Teilen: jedes höchstens 16 KiB '
      'Klartext, der Reihe nach, zusammen der Stand der Datenbank; zwischen '
      'zwei Teilen antwortet die Kassa auf ping; eine Änderung kommt erst '
      'nach dem letzten Teil; ein kleiner Stand bleibt state {mirror}', () async {
    final small = await rig.online(await rig.pair());
    final whole = await small.take('state');
    expect(whole.containsKey('mirror'), isTrue);
    expect(whole.containsKey('parts'), isFalse);

    // Viele Übersetzungen, auch in Schriften mit drei Bytes je Zeichen.
    await TranslationRepository(rig.r.shop.db).upsert({
      for (var i = 0; i < 1500; i++)
        'Gericht $i': {
          'en': 'Dish number $i with "sauce"',
          'zh': '第$i号菜，配米饭和蔬菜',
          'tr': 'Yemek $i, pilav ile',
          'ar': 'طبق رقم $i مع الأرز',
        },
    });
    // An ein verbundenes Gerät geht das als eine Änderung.
    await small.take('change');
    expect(small.mirror!.dictionary.entries, hasLength(1500));

    final code = await rig.pair();
    final h = await rig.connect(code);
    h.send({'t': 'ping'});
    await h.take('pong');
    // Nach dem ersten Teil: ping und eine Runde an der Kassa.
    await until(
      () => h.inbox.any((m) => m['t'] == 'state'),
      what: 'erster Teil',
    );
    h.send({'t': 'ping'});
    await tableOrder(rig.r.orders, number: 7, staff: rig.r.anna);
    await until(() => h.has('change'), what: 'change');

    final parts = [
      for (final m in h.inbox)
        if (m['t'] == 'state') m,
    ];
    expect(statePartBytes, 16 * 1024);
    expect(parts.length, greaterThan(2));
    for (var i = 0; i < parts.length; i++) {
      final m = parts[i];
      expect(m['part'], i);
      expect(m['parts'], parts.length);
      expect(m.containsKey('mirror'), isFalse);
      expect(
        utf8.encode(jsonEncode(m)).length,
        lessThanOrEqualTo(statePartBytes),
        reason: 'Teil $i',
      );
    }
    final lastPart = h.inbox.indexOf(parts.last);
    final pong = h.inbox.indexWhere((m) => m['t'] == 'pong');
    expect(pong, isNonNegative);
    expect(pong, lessThan(lastPart), reason: 'ping zwischen den Teilen');
    expect(
      h.inbox.indexWhere((m) => m['t'] == 'change'),
      greaterThan(lastPart),
    );
    expect(_content(h.mirror!), await rig.fresh());
    expect(h.mirror!.orders.map((o) => o.number), [7]);
    expect(h.mirror!.dictionary.entries, hasLength(1500));
  });
}
