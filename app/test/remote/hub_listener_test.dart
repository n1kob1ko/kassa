// Stufe 4b-1, Task 6: der Lauscher der Zentrale auf einem echten TCP-
// Anschluss, nur über 127.0.0.1 und einen freien Anschluss (0).

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/hub.dart';
import 'package:kassa/remote/hub_listener.dart';
import 'package:kassa/remote/mirror_publisher.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/secure_link.dart';

import 'runner_rig.dart';

const _app = '1.17.0';
const _install = 'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3';
const _wait = Duration(seconds: 5);

/// Ein Handgerät über einen echten Socket: die Nachrichten der Kassa.
class _Device {
  _Device(this.link) {
    link.messages.listen((m) {
      final want = _want;
      if (want != null && m['t'] == want.$1) {
        _want = null;
        want.$2.complete(m);
      }
    });
  }

  final SecureLink link;
  (String, Completer<Map<String, dynamic>>)? _want;

  /// Schickt [m] und wartet auf die nächste Nachricht der Art [t].
  Future<Map<String, dynamic>> ask(Map<String, dynamic> m, String t) {
    final c = Completer<Map<String, dynamic>>();
    _want = (t, c);
    link.send(m);
    return c.future.timeout(_wait);
  }

  static Future<_Device> open(int port, PairingCode code) async {
    final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
    final opened = await openLink(
      SocketFrameChannel(socket),
      identity: DeviceIdentity(
        deviceId: code.deviceId,
        key: code.key,
        installId: _install,
      ),
      appVersion: _app,
    );
    return _Device(opened.link);
  }
}

/// Ein roher Socket, der nichts sendet; [closed] endet, wenn die Kassa ihn
/// schließt.
class _Silent {
  _Silent(this.socket) {
    socket.listen(
      (_) => gotBytes = true,
      onDone: () => _done.complete(),
      onError: (Object _) => _done.complete(),
    );
  }

  final Socket socket;
  final _done = Completer<void>();
  bool gotBytes = false;

  Future<void> get closed => _done.future;
  bool get isClosed => _done.isCompleted;

  static Future<_Silent> open(int port) async =>
      _Silent(await Socket.connect(InternetAddress.loopbackIPv4, port));
}

void main() {
  late RunnerRig rig;
  late MirrorPublisher publisher;
  late HandheldHub hub;
  HubListener? listener;

  setUp(() async {
    rig = await RunnerRig.open();
    publisher = MirrorPublisher(
      catalog: rig.shop.catalogRepo,
      translations: TranslationRepository(rig.shop.db),
      staff: rig.shop.staffRepo,
      settings: rig.settings,
      soldOut: rig.soldOut,
      orders: rig.orders,
      slips: rig.slips,
      clock: rig.shop.clock,
    );
    hub = HandheldHub(
      handhelds: rig.handhelds,
      keys: MemoryHandheldKeys(),
      staff: rig.shop.staffRepo,
      runner: rig.runner,
      publisher: publisher,
      businessName: () async => 'YICHI',
      clock: rig.shop.clock,
      appVersion: _app,
    );
    listener = await HubListener.bind(
      hub,
      port: 0,
      address: InternetAddress.loopbackIPv4,
    );
  });
  tearDown(() async {
    await listener?.close();
    await hub.close();
    await publisher.close();
    await rig.close();
  });

  Future<PairingCode> pair() =>
      hub.startPairing(addresses: const ['127.0.0.1'], port: listener!.port);

  test('HubListener über 127.0.0.1 (Anschluss 0): ein Gerät verbindet sich '
      'über einen echten Socket; nach close des inneren Sockets lauscht '
      'ensureAlive neu auf demselben Anschluss, das Gerät kommt mit resume '
      'ohne PIN wieder', () async {
    final port = listener!.port;
    expect(port, isNot(0));
    final code = await pair();

    final device = await _Device.open(port, code);
    final ok = await device.ask({'t': 'login', 'pin': '1111'}, 'loginResult');
    expect(ok['ok'], isTrue);
    final token = ok['token'] as String;

    // Läuft er, bleibt alles, wie es ist.
    await listener!.ensureAlive();
    expect(listener!.port, port);
    expect((await device.ask({'t': 'ping'}, 'pong'))['t'], 'pong');

    await listener!.socketForTesting.close();
    await expectLater(
      Socket.connect(InternetAddress.loopbackIPv4, port),
      throwsA(isA<SocketException>()),
    );
    await device.link.close();

    await listener!.ensureAlive();
    expect(listener!.port, port);
    final again = await _Device.open(port, code);
    final resumed = await again.ask({
      't': 'resume',
      'token': token,
    }, 'resumeResult');
    expect(resumed['ok'], isTrue);
    expect((resumed['staff'] as Map)['name'], 'Anna');
    await again.link.close();
  });

  test('HubListener: die neunte Verbindung ohne Begrüßung wird sofort '
      'geschlossen; sobald eine der acht fertig oder zu ist, geht wieder '
      'eine', () async {
    expect(maxPendingGreetings, 8);
    final port = listener!.port;
    final codes = [for (var i = 0; i < 9; i++) await pair()];

    // Acht Geräte begrüßen, schicken aber noch nichts: sie gelten nicht.
    final waiting = [
      for (var i = 0; i < 8; i++) await _Device.open(port, codes[i]),
    ];
    final ninth = await _Silent.open(port);
    await ninth.closed.timeout(const Duration(seconds: 1));
    expect(ninth.gotBytes, isFalse);
    expect(publisher.openFeeds, 0);

    // Eine gilt (fertig): wieder Platz für eine.
    expect((await waiting[0].ask({'t': 'ping'}, 'pong'))['t'], 'pong');
    final device = await _Device.open(port, codes[8]);
    final tenth = await _Silent.open(port);
    await tenth.closed.timeout(const Duration(seconds: 1));

    // Eine ist zu: wieder Platz für eine.
    await waiting[1].link.close();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final eleventh = await _Silent.open(port);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(eleventh.isClosed, isFalse);
    expect(eleventh.gotBytes, isFalse);

    eleventh.socket.destroy();
    for (final d in [...waiting, device]) {
      await d.link.close();
    }
  });
}
