// Stufe 4b-2a, Task 1: die Suche im WLAN mit Grenze (Spec 5.8 Punkt 1).
// Sockets nur an 127.0.0.1, Anschluss 0. Fremde Absender stellt der Test
// über `senderOf` (Adressen aus 192.0.2.0/24), die Zeit über `elapsed`.
// Schlüssel und Kennungen sind offensichtliche Muster.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/secure_link.dart';

import 'handheld_rig.dart' show until;

final _loopback = InternetAddress.loopbackIPv4;

const _deviceId = '000102030405060708090a0b0c0d0e0f';
const _strangerId = 'f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff';

/// Die Bytes 00 bis 1f.
final _key = Uint8List.fromList(List.generate(32, (i) => i));

Uint8List _unhex(String s) => Uint8List.fromList([
  for (var i = 0; i < s.length; i += 2)
    int.parse(s.substring(i, i + 2), radix: 16),
]);

/// Eine gültige Anfrage, wie das Handgerät sie schickt.
Uint8List _ask(String deviceId, Uint8List key, {int fill = 0x5a}) {
  final id = _unhex(deviceId);
  final nonce = Uint8List(12)..fillRange(0, 12, 7);
  final challenge = Uint8List(16)..fillRange(0, 16, fill);
  final aad = Uint8List.fromList([...utf8.encode('kassa-hh1-find'), ...id]);
  final sealed = gcmSeal(key, nonce, aad, challenge);
  return Uint8List.fromList([0x11, ...id, ...nonce, ...sealed]);
}

/// Ein Socket an 127.0.0.1, der die Antworten der Kassa zählt.
class _Asker {
  _Asker._(this.socket) {
    socket.listen((e) {
      if (e != RawSocketEvent.read) return;
      while (true) {
        final d = socket.receive();
        if (d == null) break;
        if (d.data.isNotEmpty && d.data[0] == 0x12) replies++;
      }
    });
  }

  final RawDatagramSocket socket;
  int replies = 0;

  static Future<_Asker> open() async =>
      _Asker._(await RawDatagramSocket.bind(_loopback, 0));

  void send(int port, Uint8List packet) => socket.send(packet, _loopback, port);

  void close() => socket.close();
}

void main() {
  var now = Duration.zero;
  var lookups = 0;

  /// Jede Anfrage, die die Kassa empfängt, fragt hier, wer sie schickt.
  late InternetAddress Function() nextSender;
  var senderCalls = 0;

  late FinderResponder responder;

  setUp(() async {
    now = Duration.zero;
    lookups = 0;
    senderCalls = 0;
    nextSender = () => InternetAddress('192.0.2.1');
    responder = await FinderResponder.bind(
      lookup: (id) async {
        lookups++;
        return id == _deviceId ? _key : null;
      },
      tcpPort: 4242,
      port: 0,
      address: _loopback,
      elapsed: () => now,
      senderOf: (real) {
        expect(real.isLoopback, isTrue);
        senderCalls++;
        return nextSender();
      },
    );
  });
  tearDown(() => responder.close());

  /// Schickt [count] Anfragen in Stücken zu 20 und wartet jeweils, bis die
  /// Kassa jede empfangen hat (sonst verwirft sie der Puffer des Systems).
  Future<void> sendMany(_Asker asker, Uint8List packet, int count) async {
    var sent = 0;
    while (sent < count) {
      final start = senderCalls;
      final n = count - sent < 20 ? count - sent : 20;
      for (var i = 0; i < n; i++) {
        asker.send(responder.port, packet);
      }
      sent += n;
      await until(() => senderCalls == start + n, what: 'empfangen');
    }
  }

  test('die festen Werte der Grenze', () {
    expect(finderAsksPerSecond, 5);
    expect(finderAsksPerSecondTotal, 40);
  });

  test('sechs Anfragen eines Absenders (192.0.2.1 über senderOf) in einer '
      'Sekunde: fünf Antworten, lookup fünfmal gerufen', () async {
    final asker = await _Asker.open();
    addTearDown(asker.close);
    await sendMany(asker, _ask(_deviceId, _key), 6);
    // Die sechste ist ungelesen weg, schon beim Empfang (vor lookup).
    expect(lookups, 5);
    await until(() => asker.replies >= 5, what: 'fünf Antworten');
    expect(asker.replies, 5);
  });

  test('nach einer Sekunde antwortet die Kassa demselben Absender wieder',
      () async {
    final asker = await _Asker.open();
    addTearDown(asker.close);
    final packet = _ask(_deviceId, _key);
    await sendMany(asker, packet, 6);
    expect(lookups, 5);
    now += const Duration(milliseconds: 999);
    await sendMany(asker, packet, 1);
    expect(lookups, 5, reason: 'noch in derselben Sekunde');

    now += const Duration(milliseconds: 1);
    await sendMany(asker, packet, 1);
    expect(lookups, 6);
    await until(() => asker.replies >= 6, what: 'die Antwort danach');
    expect(asker.replies, 6);
  });

  test('100 Anfragen von 20 Absendern in einer Sekunde: höchstens 40 '
      'Antworten', () async {
    final asker = await _Asker.open();
    addTearDown(asker.close);
    var i = 0;
    nextSender = () => InternetAddress('192.0.2.${1 + i++ % 20}');
    await sendMany(asker, _ask(_deviceId, _key), 100);
    expect(lookups, 40);
    await until(() => asker.replies >= 40, what: '40 Antworten');
    expect(asker.replies, 40);

    // Auch von 127.0.0.1 nicht mehr in dieser Sekunde.
    nextSender = () => _loopback;
    await sendMany(asker, _ask(_deviceId, _key), 1);
    expect(lookups, 40);
  });

  test('ein gekoppeltes Handgerät bekommt seine Antwort, während ein '
      'fremder Absender 1000 Anfragen schickt', () async {
    final stranger = await _Asker.open();
    final device = await _Asker.open();
    addTearDown(stranger.close);
    addTearDown(device.close);
    final junk = _ask(_strangerId, _key);

    nextSender = () => InternetAddress('192.0.2.66');
    await sendMany(stranger, junk, 600);
    nextSender = () => InternetAddress('192.0.2.50');
    await sendMany(device, _ask(_deviceId, _key), 1);
    nextSender = () => InternetAddress('192.0.2.66');
    await sendMany(stranger, junk, 400);

    await until(() => device.replies == 1, what: 'die Antwort an das Gerät');
    expect(stranger.replies, 0);
    // Vom Fremden nur fünf angesehen, dazu die eine des Geräts.
    expect(lookups, 6);
  });
}
