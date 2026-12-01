// Stufe 4b-2a, Task 1: eine Begrüßung, die die Kassa schon gesehen hat,
// bekommt keine Antwort (Spec 5.8 Punkt 3); die PIN-Pause nach einem
// Sprung der Uhr. Ein Handgerät ist hier ein `openLink` über
// `MemoryFrameChannel`; die Zeit der Zentrale stellt der Test über
// `elapsed`. Schlüssel und Installationen sind offensichtliche Muster.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/handheld_repository.dart';
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/hub.dart';
import 'package:kassa/remote/mirror_publisher.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/secure_link.dart';

import 'runner_rig.dart';

const _app = '1.17.0';
const _install = 'a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1';
const _wait = Duration(seconds: 5);

/// Zählt, wie oft die Zentrale eine Installation bindet.
class _SpyHandhelds extends HandheldRepository {
  _SpyHandhelds(super.db, super.clock);

  int binds = 0;

  @override
  Future<bool> bind(String id, {required String installId}) {
    binds++;
    return super.bind(id, installId: installId);
  }
}

void main() {
  late RunnerRig rig;
  late _SpyHandhelds handhelds;
  late MirrorPublisher publisher;
  late HandheldHub hub;
  var now = Duration.zero;

  setUp(() async {
    now = Duration.zero;
    rig = await RunnerRig.open();
    handhelds = _SpyHandhelds(rig.shop.db, rig.shop.clock);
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
      handhelds: handhelds,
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
    await hub.close();
    await publisher.close();
    await rig.close();
  });

  Future<PairingCode> pair() =>
      hub.startPairing(addresses: const ['192.0.2.20'], port: handheldPort);

  DeviceIdentity identity(PairingCode code, {Uint8List? key}) =>
      DeviceIdentity(
        deviceId: code.deviceId,
        key: key ?? code.key,
        installId: _install,
      );

  /// Begrüßt die Kassa echt; gibt die Verbindung und die aufgezeichnete
  /// Begrüßung.
  Future<(SecureLink, Uint8List)> greet(
    PairingCode code, {
    RandomBytes? random,
  }) async {
    final (hand, reg) = MemoryFrameChannel.pair();
    Uint8List? hello;
    hand.onSend = (f) {
      hello ??= Uint8List.fromList(f);
      return f;
    };
    unawaited(hub.attach(reg));
    final opened = await openLink(
      hand,
      identity: identity(code),
      appVersion: _app,
      randomBytesForTesting: random,
    );
    return (opened.link, hello!);
  }

  /// Spielt [hello] auf einer neuen Verbindung ein; die Bytes, die die
  /// Kassa zurückschickt, nachdem sie die Verbindung beendet oder
  /// angenommen hat.
  Future<int> replay(Uint8List hello) async {
    final (fake, reg) = MemoryFrameChannel.pair();
    var sent = 0;
    reg.onSend = (f) {
      sent += f.length;
      return f;
    };
    final welcomed = Completer<void>();
    final sub = fake.frames.listen((_) {
      if (!welcomed.isCompleted) welcomed.complete();
    });
    final ended = hub.attach(reg);
    fake.send(hello);
    await Future.any([ended, welcomed.future]).timeout(_wait);
    await sub.cancel();
    await fake.close();
    await ended.timeout(_wait);
    return sent;
  }

  test('die festen Werte', () {
    expect(greetingMemoryWindow, const Duration(minutes: 10));
    expect(greetingMemorySize, 4096);
  });

  test('eine aufgezeichnete Begrüßung, noch einmal geschickt: kein Byte '
      'zurück, bind nicht gerufen', () async {
    final code = await pair();
    final (link, hello) = await greet(code);
    expect(handhelds.binds, 1);
    await link.close();

    for (var i = 0; i < 3; i++) {
      expect(await replay(hello), 0);
    }
    expect(handhelds.binds, 1);
    expect(publisher.openFeeds, 0);
  });

  test('eine neue Begrüßung desselben Geräts wird angenommen', () async {
    final code = await pair();
    final (first, hello) = await greet(code);
    await first.close();
    expect(await replay(hello), 0);

    final (second, _) = await greet(code);
    expect(handhelds.binds, 2);
    final pong = second.messages.firstWhere((m) => m['t'] == 'pong');
    second.send({'t': 'ping'});
    await pong.timeout(_wait);
    await second.close();
  });

  test('eine Begrüßung von vor 9 Minuten bleibt abgelehnt; nach 10 Minuten '
      'ist sie vergessen', () async {
    final code = await pair();
    final (link, hello) = await greet(code);
    await link.close();

    now += const Duration(minutes: 9);
    expect(await replay(hello), 0);
    expect(handhelds.binds, 1);

    now += const Duration(minutes: 1);
    expect(await replay(hello), greaterThan(0));
    expect(handhelds.binds, 2);
  });

  test('nach 4097 verschiedenen gültigen Begrüßungen ist die erste '
      'vergessen, die zweite noch nicht', () async {
    // Die Begrüßung selbst, ohne Zentrale: dasselbe Gedächtnis, das die
    // Zentrale führt, und ein gekoppeltes Gerät.
    final key = Uint8List.fromList(List.generate(32, (i) => i));
    const id = '000102030405060708090a0b0c0d0e0f';
    final memory = GreetingMemory(elapsed: () => now);
    var binds = 0;

    Future<int> offer(Uint8List hello) async {
      final (fake, reg) = MemoryFrameChannel.pair();
      var sent = 0;
      reg.onSend = (f) {
        sent += f.length;
        return f;
      };
      fake.send(hello);
      final accepted = await acceptLink(
        reg,
        lookup: (_) async => key,
        bind: (_, _) async {
          binds++;
          return true;
        },
        appVersion: _app,
        info: (_) async => (number: 1, name: 'YICHI'),
        seen: memory,
      );
      await accepted?.link.close();
      await fake.close();
      return sent;
    }

    Future<Uint8List> hello(int n) async {
      final (hand, reg) = MemoryFrameChannel.pair();
      Uint8List? out;
      hand.onSend = (f) {
        out = Uint8List.fromList(f);
        return null;
      };
      unawaited(
        openLink(
          hand,
          identity: DeviceIdentity(deviceId: id, key: key, installId: _install),
          appVersion: _app,
          timeout: Duration.zero,
        ).then((_) {}, onError: (Object _) {}),
      );
      await Future<void>.delayed(Duration.zero);
      await reg.close();
      return out!;
    }

    final hellos = [for (var i = 0; i < 4097; i++) await hello(i)];
    for (final h in hellos) {
      expect(await offer(h), greaterThan(0));
    }
    expect(binds, 4097);

    expect(await offer(hellos[1]), 0, reason: 'die zweite: noch gemerkt');
    expect(binds, 4097);
    expect(await offer(hellos[0]), greaterThan(0), reason: 'die erste: weg');
    expect(binds, 4098);
  });

  test('eine Begrüßung mit falschem Schlüssel wird nicht gemerkt', () async {
    final code = await pair();
    // Dieselben Zufallswerte in beiden Begrüßungen.
    Uint8List fixed(int n) => Uint8List(n)..fillRange(0, n, 0x42);

    final (hand, reg) = MemoryFrameChannel.pair();
    var sent = 0;
    reg.onSend = (f) {
      sent += f.length;
      return f;
    };
    final ended = hub.attach(reg);
    await expectLater(
      openLink(
        hand,
        identity: identity(code, key: Uint8List(32)..fillRange(0, 32, 9)),
        appVersion: _app,
        randomBytesForTesting: fixed,
      ),
      throwsA(isA<LinkRefused>()),
    );
    await ended.timeout(_wait);
    expect(sent, 0);
    expect(handhelds.binds, 0);

    final (link, _) = await greet(code, random: fixed);
    expect(handhelds.binds, 1);
    await link.close();
  });

  test('die Uhr springt zurück: die PIN-Pause dauert höchstens pinPause',
      () async {
    final code = await pair();
    final (link, _) = await greet(code);
    final results = StreamController<Map<String, dynamic>>.broadcast();
    link.messages.listen((m) {
      if (m['t'] == 'loginResult') results.add(m);
    });
    Future<Map<String, dynamic>> login(String pin) async {
      final next = results.stream.first;
      link.send({'t': 'login', 'pin': pin});
      return next.timeout(_wait);
    }

    for (var i = 0; i < pinTries; i++) {
      await login('9999');
    }
    rig.shop.clock.value = rig.shop.clock.value.subtract(
      const Duration(hours: 1),
    );
    final paused = await login('1111');
    expect((paused['ok'], paused['reason']), (false, 'paused'));
    expect(paused['retrySeconds'], lessThanOrEqualTo(pinPause.inSeconds));

    now += pinPause - const Duration(seconds: 1);
    final still = await login('1111');
    expect((still['ok'], still['retrySeconds']), (false, 1));

    now += const Duration(seconds: 1);
    final back = await login('1111');
    expect(back['ok'], isTrue);
    await link.close();
    await results.close();
  });
}
