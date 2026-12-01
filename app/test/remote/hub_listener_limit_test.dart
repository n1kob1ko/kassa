// Stufe 4b-2a, Task 1: wartende Verbindungen je Absender und Fristen nach
// einer Zeit, die nicht springt (Spec 5.8 Punkt 2). Echte Sockets nur über
// 127.0.0.1 und Anschluss 0; fremde Absender stellt der Test über
// `senderOf` (Adressen aus 192.0.2.0/24), die Zeit der Zentrale über
// `elapsed`.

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

import 'handheld_rig.dart' show until;
import 'runner_rig.dart';

const _app = '1.17.0';
const _install = 'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3';
const _wait = Duration(seconds: 5);

/// Ein Handgerät über einen echten Socket.
class _Device {
  _Device(this.link) {
    link.messages.listen((m) {
      final want = _want;
      if (want != null && m['t'] == want.$1) {
        _want = null;
        want.$2.complete(m);
      }
    }, onDone: () => closed = true);
  }

  final SecureLink link;
  (String, Completer<Map<String, dynamic>>)? _want;
  bool closed = false;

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

/// Ein roher Socket, der nichts sendet.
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
  HubListener? bound;
  HubListener listener() => bound!;
  var now = Duration.zero;

  /// Die Absender der nächsten Verbindungen, der Reihe nach; danach
  /// [fallbackSender].
  final senders = <String>[];
  var fallbackSender = '192.0.2.1';

  setUp(() async {
    now = Duration.zero;
    bound = null;
    senders.clear();
    fallbackSender = '192.0.2.1';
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
      elapsed: () => now,
    );
  });
  tearDown(() async {
    await bound?.close();
    await hub.close();
    await publisher.close();
    await rig.close();
  });

  Future<void> bind({bool stranger = true}) async {
    bound = await HubListener.bind(
      hub,
      port: 0,
      address: InternetAddress.loopbackIPv4,
      senderOf: stranger
          ? (real) {
              expect(real.isLoopback, isTrue);
              return InternetAddress(
                senders.isEmpty ? fallbackSender : senders.removeAt(0),
              );
            }
          : null,
    );
  }

  Future<PairingCode> pair() =>
      hub.startPairing(addresses: const ['127.0.0.1'], port: listener().port);

  /// Kurz, damit die Kassa eine eben angenommene Verbindung sicher sieht.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 200));

  test('der feste Wert', () {
    expect(maxPendingPerAddress, 2);
    expect(maxPendingGreetings, 8);
  });

  test('acht stumme Verbindungen von 192.0.2.1 (über senderOf): die dritte '
      'wird sofort geschlossen', () async {
    await bind();
    final silent = <_Silent>[];
    for (var i = 0; i < 8; i++) {
      silent.add(await _Silent.open(listener().port));
    }
    for (final s in silent.skip(2)) {
      await s.closed.timeout(const Duration(seconds: 1));
      expect(s.gotBytes, isFalse);
    }
    await settle();
    expect(silent[0].isClosed, isFalse);
    expect(silent[1].isClosed, isFalse);
    for (final s in silent) {
      s.socket.destroy();
    }
  });

  test('acht stumme Verbindungen von 127.0.0.1: alle acht warten, die '
      'neunte wird geschlossen (wie in 1.17.0)', () async {
    await bind(stranger: false);
    final silent = <_Silent>[];
    for (var i = 0; i < 8; i++) {
      silent.add(await _Silent.open(listener().port));
    }
    final ninth = await _Silent.open(listener().port);
    await ninth.closed.timeout(const Duration(seconds: 1));
    expect(ninth.gotBytes, isFalse);
    await settle();
    for (final s in silent) {
      expect(s.isClosed, isFalse);
      s.socket.destroy();
    }
  });

  test('zwei stumme Verbindungen eines Absenders belegen zwei Plätze; ein '
      'anderer Absender verbindet sich und wird angenommen', () async {
    await bind();
    final code = await pair();
    senders.addAll(['192.0.2.1', '192.0.2.1', '192.0.2.1', '192.0.2.2']);
    final a = await _Silent.open(listener().port);
    final b = await _Silent.open(listener().port);
    final third = await _Silent.open(listener().port);
    await third.closed.timeout(const Duration(seconds: 1));
    expect(third.gotBytes, isFalse);

    final device = await _Device.open(listener().port, code);
    expect((await device.ask({'t': 'ping'}, 'pong'))['t'], 'pong');
    expect(a.isClosed, isFalse);
    expect(b.isClosed, isFalse);

    // Ist eine der zwei zu, bekommt derselbe Absender wieder einen Platz.
    a.socket.destroy();
    await settle();
    senders.add('192.0.2.1');
    final again = await _Silent.open(listener().port);
    await settle();
    expect(again.isClosed, isFalse);

    for (final s in [b, again]) {
      s.socket.destroy();
    }
    await device.link.close();
  });

  test('die Uhr der Kassa springt eine Stunde zurück: wartende Verbindungen '
      'laufen trotzdem nach der Frist ab', () async {
    await bind(stranger: false);
    final codes = [for (var i = 0; i < 8; i++) await pair()];
    // Acht Geräte begrüßen und schweigen: alle Plätze belegt.
    final waiting = [
      for (final c in codes) await _Device.open(listener().port, c),
    ];
    final full = await _Silent.open(listener().port);
    await full.closed.timeout(const Duration(seconds: 1));

    rig.shop.clock.value = rig.shop.clock.value.subtract(
      const Duration(hours: 1),
    );
    now += hubSilenceLimit - const Duration(milliseconds: 1);
    // Länger als ein Blick der Zentrale auf die Zeit (250 ms).
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(waiting.where((d) => d.closed), isEmpty, reason: 'noch nicht');

    now += const Duration(milliseconds: 1);
    await until(
      () => waiting.every((d) => d.closed),
      what: 'alle wartenden zu',
    );
    // Die Plätze sind wieder frei.
    await settle();
    final next = await _Silent.open(listener().port);
    await settle();
    expect(next.isClosed, isFalse);
    next.socket.destroy();
  });
}
