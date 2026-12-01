// Stufe 4b-1, Task 7: das Handgerät findet die Kassa wieder (Spec 5.2).
// Sockets nur an 127.0.0.1, Anschluss 0. Kein Paket geht an
// 255.255.255.255, keine Suche berührt ein echtes Netz: die eigenen
// Adressen, die Ziele per UDP und der Weg zum Verbinden sind eingespielt,
// und nur 127.0.0.1 nimmt wirklich an.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/hub_listener.dart';
import 'package:kassa/remote/secure_link.dart';

import 'handheld_rig.dart';

final _loopback = InternetAddress.loopbackIPv4;

Uint8List _bytes(int n, int fill) => Uint8List.fromList(List.filled(n, fill));

Uint8List _unhex(String s) => Uint8List.fromList([
  for (var i = 0; i < s.length; i += 2)
    int.parse(s.substring(i, i + 2), radix: 16),
]);

Uint8List _aad(String label, Uint8List id) =>
    Uint8List.fromList([...utf8.encode(label), ...id]);

/// Eine Anfrage, wie das Handgerät sie schickt, mit festen Werten.
Uint8List _ask(String deviceId, Uint8List key, Uint8List challenge) {
  final id = _unhex(deviceId);
  final nonce = _bytes(12, 7);
  final sealed = gcmSeal(key, nonce, _aad('kassa-hh1-find', id), challenge);
  return Uint8List.fromList([0x11, ...id, ...nonce, ...sealed]);
}

/// Schickt [packet] an den Responder und sammelt, was in [wait] zurückkommt.
Future<List<Uint8List>> _exchange(
  int port,
  Uint8List packet, {
  Duration wait = const Duration(milliseconds: 400),
}) async {
  final socket = await RawDatagramSocket.bind(_loopback, 0);
  final got = <Uint8List>[];
  socket.listen((e) {
    if (e != RawSocketEvent.read) return;
    final d = socket.receive();
    if (d != null) got.add(d.data);
  });
  socket.send(packet, _loopback, port);
  await Future<void>.delayed(wait);
  socket.close();
  return got;
}

void main() {
  late HandheldRig rig;

  setUp(() async => rig = await HandheldRig.open());
  tearDown(() => rig.close());

  test('die festen Werte der Suche', () {
    expect(finderLastTry, const Duration(milliseconds: 1500));
    expect(finderBroadcastWait, const Duration(milliseconds: 1500));
    expect(finderProbeTimeout, const Duration(milliseconds: 400));
    expect(finderParallel, 32);
    expect(finderLimit, const Duration(seconds: 10));
    expect(maxFinderPacket, 256);
  });

  test('FinderResponder und LanRegisterFinder über 127.0.0.1: gültige '
      'Anfrage bekommt den Anschluss; falscher Schlüssel, entferntes Gerät, '
      'verändertes Paket bekommen nichts', () async {
    final (code, store) = await rig.pair();
    expect(
      await rig.r.handhelds.bind(code.deviceId, installId: rigInstall),
      isTrue,
    );
    final (other, _) = await rig.pair(); // nicht gekoppelt
    final identity = (await store.read())!;
    final lookups = <String>[];
    final responder = await FinderResponder.bind(
      lookup: (id) {
        lookups.add(id);
        return rig.finderKey(id);
      },
      tcpPort: 4242,
      port: 0,
      address: _loopback,
    );
    addTearDown(responder.close);

    // Gültig: dieselben 16 Bytes und der Anschluss, sonst nichts.
    final challenge = _bytes(16, 0x5a);
    final replies = await _exchange(
      responder.port,
      _ask(code.deviceId, code.key, challenge),
    );
    expect(replies, hasLength(1));
    final reply = replies.single;
    expect(reply.length, 1 + 12 + 18 + 16);
    expect(reply[0], 0x12);
    final plain = gcmOpen(
      code.key,
      Uint8List.sublistView(reply, 1, 13),
      _aad('kassa-hh1-here', _unhex(code.deviceId)),
      Uint8List.sublistView(reply, 13),
    )!;
    expect(plain.sublist(0, 16), challenge);
    expect((plain[16] << 8) | plain[17], 4242);

    // Über den Finder: die Antwort kommt von 127.0.0.1.
    final finder = LanRegisterFinder(
      tcpPort: 1,
      udpPort: responder.port,
      ownAddresses: () async => const [],
      broadcastTargets: () async => const ['127.0.0.1'],
      connect: (_, _, _) async => throw const SocketException('nein'),
    );
    expect(await finder.find(identity: identity), '127.0.0.1');

    // Falscher Schlüssel.
    expect(
      await _exchange(
        responder.port,
        _ask(code.deviceId, _bytes(32, 9), challenge),
      ),
      isEmpty,
    );
    // Gerät noch nicht gekoppelt.
    expect(
      await _exchange(responder.port, _ask(other.deviceId, other.key, challenge)),
      isEmpty,
    );
    // Verändert: jedes Byte nach dem Typ einmal gekippt.
    final good = _ask(code.deviceId, code.key, challenge);
    for (final i in [1, 16, 17, 28, 29, 44, 60]) {
      final bad = Uint8List.fromList(good)..[i] ^= 0x01;
      expect(await _exchange(responder.port, bad, wait: const Duration(milliseconds: 150)), isEmpty, reason: 'Byte $i');
    }
    // Zu lang und zu kurz: nichts; über 256 Bytes nicht einmal gelesen.
    final before = lookups.length;
    expect(
      await _exchange(
        responder.port,
        Uint8List.fromList([...good, ...List.filled(300, 0)]),
      ),
      isEmpty,
    );
    expect(await _exchange(responder.port, good.sublist(0, 60)), isEmpty);
    expect(lookups.length, before);

    // Entfernt.
    await rig.hub.remove(code.deviceId);
    expect(await _exchange(responder.port, good), isEmpty);
    expect(await finder.find(identity: identity), isNull);
  });

  test('find: die zuletzt bekannte Adresse zuerst; sonst UDP; sonst die '
      'Suche im eigenen Netz; nichts da: null nach höchstens zehn Sekunden '
      '(falsche Uhr)', () async {
    final (code, store) = await rig.pair();
    expect(
      await rig.r.handhelds.bind(code.deviceId, installId: rigInstall),
      isTrue,
    );
    final identity = (await store.read())!;
    final listener = await HubListener.bind(rig.hub, port: 0, address: _loopback);
    addTearDown(listener.close);
    var udpAsks = 0;
    final responder = await FinderResponder.bind(
      lookup: (id) {
        udpAsks++;
        return rig.finderKey(id);
      },
      tcpPort: listener.port,
      port: 0,
      address: _loopback,
    );
    addTearDown(responder.close);

    // Im Netz des Tests nimmt nur [kassa] an (über 127.0.0.1); jede andere
    // Adresse lehnt nach kurzer Zeit ab.
    var kassa = '192.0.2.77';
    final tried = <String>[];
    var open = 0, most = 0;
    Future<FrameChannel> connect(String a, int port, Duration timeout) async {
      tried.add(a);
      open++;
      most = open > most ? open : most;
      try {
        if (a == kassa) {
          return SocketFrameChannel(
            await Socket.connect(_loopback, port, timeout: timeout),
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 5));
        throw const SocketException('nimmt nicht an');
      } finally {
        open--;
      }
    }

    LanRegisterFinder finder({List<String> udp = const ['127.0.0.1']}) =>
        LanRegisterFinder(
          tcpPort: listener.port,
          udpPort: responder.port,
          ownAddresses: () async => const ['192.0.2.10'],
          broadcastTargets: () async => udp,
          connect: connect,
        );

    // (1) Die zuletzt bekannte Adresse stimmt: kein UDP, keine Suche.
    expect(
      await finder().find(identity: identity, lastAddress: kassa),
      kassa,
    );
    expect(tried, [kassa]);
    expect(udpAsks, 0);

    // (2) Die alte Adresse nimmt nicht an: die Antwort per UDP.
    tried.clear();
    expect(
      await finder().find(identity: identity, lastAddress: '192.0.2.50'),
      '127.0.0.1',
    );
    expect(tried, ['192.0.2.50']);
    expect(udpAsks, 1);

    // (3) Keine Antwort per UDP: jede Adresse des eigenen /24, 32 zugleich;
    // an der, die annimmt, die echte Begrüßung.
    tried.clear();
    kassa = '192.0.2.200';
    expect(
      await finder(udp: const []).find(identity: identity, lastAddress: '192.0.2.50'),
      '192.0.2.200',
    );
    expect(tried.first, '192.0.2.50');
    expect(tried, isNot(contains('192.0.2.10')), reason: 'nicht sich selbst');
    expect(tried, contains('192.0.2.1'));
    expect(most, lessThanOrEqualTo(32));
    expect(most, greaterThan(1));

    // Die Adresse nimmt an, aber die Kassa kennt den Schlüssel nicht: sie
    // schweigt, die Adresse zählt nicht.
    final wrongKey = DeviceIdentity(
      deviceId: code.deviceId,
      key: _bytes(32, 9),
      installId: rigInstall,
    );
    expect(
      await finder(
        udp: const [],
      ).find(identity: wrongKey, lastAddress: '192.0.2.200'),
      isNull,
    );

    // Nichts nimmt je an, nicht einmal nach der Frist des Verbindens: nach
    // der Grenze null. Der Finder fragt keine Uhr, nur Zeitgeber; hier mit
    // kurzen Zeiten.
    final hang = LanRegisterFinder(
      tcpPort: listener.port,
      udpPort: responder.port,
      ownAddresses: () async => const ['192.0.2.10'],
      broadcastTargets: () async => const [],
      connect: (_, _, _) => Completer<FrameChannel>().future,
      lastTry: const Duration(milliseconds: 100),
      broadcastWait: const Duration(milliseconds: 100),
      probeTimeout: const Duration(milliseconds: 40),
      limit: const Duration(milliseconds: 800),
    );
    // Mit gestellter Zeit (fakeAsync, Spec 5.8 Punkt 7): die Grenze läuft
    // ab, ohne echt zu warten.
    fakeAsync((async) {
      final start = async.elapsed;
      var done = false;
      String? found = 'noch nichts';
      unawaited(
        hang.find(identity: identity, lastAddress: kassa).then((a) {
          found = a;
          done = true;
        }),
      );
      for (var i = 0; !done && i < 2000; i++) {
        async.elapse(const Duration(milliseconds: 10));
      }
      final elapsed = async.elapsed - start;
      expect(done, isTrue);
      expect(found, isNull);
      expect(elapsed, lessThan(const Duration(milliseconds: 1500)));
      expect(elapsed, greaterThanOrEqualTo(const Duration(milliseconds: 790)));
    });
  });
}
