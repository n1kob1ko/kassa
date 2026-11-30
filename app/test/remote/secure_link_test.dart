// Begrüßung, Verschlüsselung und Zähler zwischen Handgerät und Kassa.
//
// Alle Schlüssel hier sind offensichtliche Muster, keine echten Werte.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/secure_link.dart';

const _deviceId = '000102030405060708090a0b0c0d0e0f';
const _otherId = 'f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff';
const _install = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

/// Die Bytes 00 bis 1f.
final _key = Uint8List.fromList(List.generate(32, (i) => i));

/// Die Bytes 20 bis 3f, ein falscher Schlüssel.
final _wrongKey = Uint8List.fromList(List.generate(32, (i) => i + 0x20));

Uint8List _filled(int n, int v) => Uint8List(n)..fillRange(0, n, v);

String _hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

Uint8List _unhex(String s) => Uint8List.fromList([
      for (var i = 0; i < s.length; i += 2)
        int.parse(s.substring(i, i + 2), radix: 16)
    ]);

/// Feste Zufallsbytes: rnd (32 Bytes) ist überall [rnd], die Nonce Nullen.
RandomBytes _fixed(int rnd) => (n) => n == 32 ? _filled(32, rnd) : Uint8List(n);

/// Die Kassa im Test: welche Geräte sie kennt, welche entfernt sind, welche
/// Installation an welchem Gerät hängt.
class _Register {
  final keys = <String, Uint8List>{_deviceId: _key};
  final removed = <String>{};
  final installs = <String, String>{};

  Future<Uint8List?> lookup(String id) async =>
      removed.contains(id) ? null : keys[id];

  Future<bool> bind(String id, String install) async {
    final bound = installs.putIfAbsent(id, () => install);
    return bound == install;
  }

  Future<({int number, String name})> info(String id) async =>
      (number: 2, name: 'YICHI');

  Future<({SecureLink link, String deviceId})?> accept(FrameChannel c,
          {String appVersion = '1.17.0', RandomBytes? random}) =>
      acceptLink(c,
          lookup: lookup,
          bind: bind,
          appVersion: appVersion,
          info: info,
          randomBytesForTesting: random);
}

DeviceIdentity _identity({Uint8List? key, String install = _install}) =>
    DeviceIdentity(deviceId: _deviceId, key: key ?? _key, installId: install);

/// Beide Seiten verbunden, im Speicher.
Future<
    ({
      MemoryFrameChannel hand,
      MemoryFrameChannel reg,
      SecureLink handLink,
      SecureLink regLink,
      int number,
      String name,
    })> _linked({RandomBytes? handRandom, RandomBytes? regRandom}) async {
  final (hand, reg) = MemoryFrameChannel.pair();
  final register = _Register();
  final accepted = register.accept(reg, random: regRandom);
  final opened = await openLink(hand,
      identity: _identity(),
      appVersion: '1.17.0',
      randomBytesForTesting: handRandom);
  final acc = (await accepted)!;
  expect(acc.deviceId, _deviceId);
  return (
    hand: hand,
    reg: reg,
    handLink: opened.link,
    regLink: acc.link,
    number: opened.number,
    name: opened.registerName,
  );
}

/// Sammelt alles, was über [messages] kommt, bis der Strom endet.
Future<List<Map<String, dynamic>>> _collectUntilEnd(
        Stream<Map<String, dynamic>> messages) =>
    messages.toList().timeout(const Duration(seconds: 5));

void main() {
  test(
      'Prüfwert: die zwei Schlüssel der Sitzung und die ersten zwei '
      'Nachrichten sind genau die Bytes aus dem Plan', () async {
    final keys = deriveSessionKeys(_key, _filled(32, 1), _filled(32, 2));
    expect(_hex(keys.c2r),
        '0fe40cb805fe67dfc884caf98364d46d7a6164dbeb23d893d604d1eefccc5403');
    expect(_hex(keys.r2c),
        '012da6a094b654d7230e35057569754045016a5fcc9fbe2954b31d13426b5190');

    final sealer = DirectionCipher(keys.c2r);
    final ping = Uint8List.fromList(utf8.encode('{"t":"ping"}'));
    final first = sealer.seal(ping);
    final second = sealer.seal(ping);
    expect(_hex(first),
        '0390dd67d285eb98211e185cda5b21f504cb01e0c1afdd422406e4f86b');
    expect(_hex(second),
        '0376004f7d5840ee924fa1cd2ee359f74fcc22eff2d08c21b246a723fd');

    // Der Empfänger zählt selbst mit.
    final opener = DirectionCipher(keys.c2r);
    expect(opener.open(first), ping);
    expect(opener.open(second), ping);

    // Die echte Begrüßung mit denselben rnd nutzt genau diese Schlüssel.
    final r = await _linked(handRandom: _fixed(1), regRandom: _fixed(2));
    final sent = <Uint8List>[];
    r.hand.onSend = (f) {
      sent.add(Uint8List.fromList(f));
      return f;
    };
    r.handLink.send({'t': 'ping'});
    final got = await r.regLink.messages.first;
    expect(got, {'v': 1, 't': 'ping'});
    final check = DirectionCipher(keys.c2r);
    expect(sent.single,
        check.seal(Uint8List.fromList(utf8.encode('{"v":1,"t":"ping"}'))));
    await r.handLink.close();
  });

  test(
      'openLink und acceptLink: beide Seiten lesen, was die andere sendet; '
      'number und name kommen an', () async {
    final r = await _linked();
    expect(r.number, 2);
    expect(r.name, 'YICHI');
    expect(r.handLink.remoteAddress, isNull);

    final atReg = <Map<String, dynamic>>[];
    final atHand = <Map<String, dynamic>>[];
    r.regLink.messages.listen(atReg.add);
    r.handLink.messages.listen(atHand.add);
    r.handLink.send({'t': 'hello', 'n': 1});
    r.handLink.send({'t': 'hello', 'n': 2});
    r.regLink.send({'t': 'state', 'tables': [1, 2, 3]});
    await _until(() => atReg.length == 2 && atHand.length == 1);
    expect(atReg, [
      {'v': 1, 't': 'hello', 'n': 1},
      {'v': 1, 't': 'hello', 'n': 2},
    ]);
    expect(atHand, [
      {
        'v': 1,
        't': 'state',
        'tables': [1, 2, 3]
      },
    ]);
    await r.regLink.close();
  });

  test(
      'unbekanntes Gerät, falscher Schlüssel, entferntes Gerät, andere '
      'Installation: acceptLink ist null, auf der Leitung liegt kein Byte von '
      'der Kassa, openLink wirft LinkRefused silent', () async {
    Future<void> refused(String what,
        {required DeviceIdentity identity,
        void Function(_Register r)? prepare}) async {
      final register = _Register();
      prepare?.call(register);
      final (hand, reg) = MemoryFrameChannel.pair();
      final fromRegister = <Uint8List>[];
      reg.onSend = (f) {
        fromRegister.add(f);
        return f;
      };
      final accepted = register.accept(reg);
      Object? thrown;
      try {
        await openLink(hand, identity: identity, appVersion: '1.17.0');
      } catch (e) {
        thrown = e;
      }
      expect(await accepted, isNull, reason: what);
      expect(fromRegister, isEmpty, reason: what);
      expect(thrown, isA<LinkRefused>(), reason: what);
      expect((thrown! as LinkRefused).reason, 'silent', reason: what);
      expect((thrown as LinkRefused).requiredApp, isNull, reason: what);
    }

    await refused('unbekanntes Gerät',
        identity: DeviceIdentity(
            deviceId: _otherId, key: _key, installId: _install));
    await refused('falscher Schlüssel', identity: _identity(key: _wrongKey));
    await refused('entferntes Gerät',
        identity: _identity(), prepare: (r) => r.removed.add(_deviceId));
    await refused('andere Installation',
        identity: _identity(install: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'),
        prepare: (r) => r.installs[_deviceId] = _install);

    // Müll statt einer Begrüßung: ebenfalls kein Byte.
    for (final junk in [
      Uint8List.fromList([1, 2, 3]),
      Uint8List.fromList([0x03, ...List.filled(40, 0)]),
      Uint8List(200),
    ]) {
      final (hand, reg) = MemoryFrameChannel.pair();
      final fromRegister = <Uint8List>[];
      reg.onSend = (f) {
        fromRegister.add(f);
        return f;
      };
      final accepted = _Register().accept(reg);
      hand.send(junk);
      expect(await accepted, isNull);
      expect(fromRegister, isEmpty);
    }

    // Schweigt die Kassa, wirft openLink nach der Frist.
    final (hand, _) = MemoryFrameChannel.pair();
    final watch = Stopwatch()..start();
    await expectLater(
        openLink(hand,
            identity: _identity(),
            appVersion: '1.17.0',
            timeout: const Duration(milliseconds: 200)),
        throwsA(isA<LinkRefused>()
            .having((e) => e.reason, 'reason', 'silent')));
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));

    // Schweigt das Handgerät, gibt acceptLink nach der Frist null.
    final (_, reg) = MemoryFrameChannel.pair();
    expect(
        await acceptLink(reg,
            lookup: (_) async => _key,
            bind: (_, _) async => true,
            appVersion: '1.17.0',
            info: (_) async => (number: 1, name: 'YICHI'),
            timeout: const Duration(milliseconds: 200)),
        isNull);
  });

  test(
      'andere App-Version oder proto 2: openLink wirft LinkRefused version '
      'mit der Version der Kassa', () async {
    // Andere App-Version.
    final (hand, reg) = MemoryFrameChannel.pair();
    final accepted = _Register().accept(reg, appVersion: '1.17.0');
    await expectLater(
        openLink(hand, identity: _identity(), appVersion: '1.16.0'),
        throwsA(isA<LinkRefused>()
            .having((e) => e.reason, 'reason', 'version')
            .having((e) => e.requiredApp, 'requiredApp', '1.17.0')));
    expect(await accepted, isNull);

    // proto 2, von Hand gebaut: Die Antwort ist die Ablehnung mit Version.
    final (hand2, reg2) = MemoryFrameChannel.pair();
    final accepted2 = _Register().accept(reg2, appVersion: '1.17.0');
    final answer = hand2.frames.first;
    final nonce = _filled(12, 7);
    final idBytes = _unhex(_deviceId);
    final hello = Uint8List.fromList([
      0x01,
      ...idBytes,
      ...nonce,
      ...gcmSeal(
          _key,
          nonce,
          Uint8List.fromList([...utf8.encode('kassa-hh1-hello'), ...idBytes]),
          Uint8List.fromList(utf8.encode(jsonEncode({
            'proto': 2,
            'app': '1.17.0',
            'install': _install,
            'rnd': base64.encode(_filled(32, 1)),
          })))),
    ]);
    hand2.send(hello);
    final frame = await answer.timeout(const Duration(seconds: 2));
    expect(frame.first, 0x02);
    final plain = gcmOpen(
        _key,
        frame.sublist(1, 13),
        // Die Antwort ist an die Begrüßung gebunden: deren Nonce steht im aad.
        Uint8List.fromList(
            [...utf8.encode('kassa-hh1-welcome'), ...idBytes, ...nonce]),
        frame.sublist(13))!;
    expect(jsonDecode(utf8.decode(plain)),
        {'ok': false, 'reason': 'version', 'app': '1.17.0'});
    expect(await accepted2, isNull);
  });

  test(
      'eine aufgezeichnete Antwort der Kassa (ok und Ablehnung wegen Version) '
      'an eine neue Begrüßung desselben Geräts: openLink wirft LinkRefused '
      'silent, nicht version', () async {
    // Antworten der echten Kassa aufzeichnen: einmal ok, einmal Version.
    Future<Uint8List> recordAnswer(String handApp) async {
      final (hand, reg) = MemoryFrameChannel.pair();
      final fromRegister = <Uint8List>[];
      reg.onSend = (f) {
        fromRegister.add(Uint8List.fromList(f));
        return f;
      };
      final accepted = _Register().accept(reg, appVersion: '1.17.0');
      try {
        final opened =
            await openLink(hand, identity: _identity(), appVersion: handApp);
        await opened.link.close();
      } on LinkRefused catch (e) {
        expect(e.reason, 'version');
      }
      await accepted;
      expect(fromRegister.length, 1);
      expect(fromRegister.single.first, 0x02);
      return fromRegister.single;
    }

    final recordedOk = await recordAnswer('1.17.0');
    final recordedVersion = await recordAnswer('1.16.0');

    // Ein Angreifer spielt sie an eine neue Begrüßung desselben Geräts ein.
    for (final recorded in [recordedOk, recordedVersion]) {
      final (hand, attacker) = MemoryFrameChannel.pair();
      attacker.frames.listen((_) => attacker.send(recorded));
      await expectLater(
          openLink(hand, identity: _identity(), appVersion: '1.17.0'),
          throwsA(isA<LinkRefused>()
              .having((e) => e.reason, 'reason', 'silent')
              .having((e) => e.requiredApp, 'requiredApp', isNull)));
    }
  });

  test(
      'falscher Schlüssel oder andere Installation zusammen mit anderer '
      'App-Version: kein Byte von der Kassa, LinkRefused silent (Siegel und '
      'Installation kommen vor der Version)', () async {
    for (final otherInstall in [false, true]) {
      final register = _Register();
      if (otherInstall) register.installs[_deviceId] = _install;
      final (hand, reg) = MemoryFrameChannel.pair();
      final fromRegister = <Uint8List>[];
      reg.onSend = (f) {
        fromRegister.add(f);
        return f;
      };
      final accepted = register.accept(reg, appVersion: '1.17.0');
      final identity = otherInstall
          ? _identity(install: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb')
          : _identity(key: _wrongKey);
      await expectLater(
          openLink(hand, identity: identity, appVersion: '1.16.0'),
          throwsA(isA<LinkRefused>()
              .having((e) => e.reason, 'reason', 'silent')));
      expect(await accepted, isNull);
      expect(fromRegister, isEmpty);
    }
  });

  test('eine Begrüßung über 1024 Bytes: acceptLink ist null, kein Byte von '
      'der Kassa', () async {
    expect(maxHelloBytes, 1024);
    // Richtig versiegelt, nur zu lang (ein Feld mehr füllt auf).
    Uint8List hello(int size) {
      final idBytes = _unhex(_deviceId);
      final nonce = _filled(12, 9);
      Map<String, dynamic> body(String pad) => {
            'proto': 1,
            'app': '1.17.0',
            'install': _install,
            'rnd': base64.encode(_filled(32, 1)),
            'pad': pad,
          };
      // 1 + 16 + 12 + JSON + 16 Siegel.
      final bare = utf8.encode(jsonEncode(body(''))).length;
      final json = utf8.encode(jsonEncode(body('x' * (size - 45 - bare))));
      final out = Uint8List.fromList([
        0x01,
        ...idBytes,
        ...nonce,
        ...gcmSeal(
            _key,
            nonce,
            Uint8List.fromList(
                [...utf8.encode('kassa-hh1-hello'), ...idBytes]),
            Uint8List.fromList(json)),
      ]);
      expect(out.length, size);
      return out;
    }

    Future<(Object?, List<Uint8List>)> send(Uint8List frame) async {
      final (hand, reg) = MemoryFrameChannel.pair();
      final fromRegister = <Uint8List>[];
      reg.onSend = (f) {
        fromRegister.add(f);
        return f;
      };
      final handEnded = Completer<void>();
      hand.frames.listen((_) {}, onDone: handEnded.complete);
      final accepted = _Register().accept(reg);
      hand.send(frame);
      final result = await accepted;
      if (result == null) {
        await handEnded.future.timeout(const Duration(seconds: 2));
      } else {
        await result.link.close();
      }
      return (result, fromRegister);
    }

    final (tooLong, sentTooLong) = await send(hello(1025));
    expect(tooLong, isNull);
    expect(sentTooLong, isEmpty);
    final (tooLong2, sentTooLong2) = await send(hello(4000));
    expect(tooLong2, isNull);
    expect(sentTooLong2, isEmpty);

    // Genau 1024 Bytes nimmt die Kassa noch an.
    final (exact, sentExact) = await send(hello(1024));
    expect(exact, isNotNull);
    expect(sentExact.length, 1);
  });

  test(
      'eine aufgezeichnete Nachricht noch einmal, eine veränderte, eine '
      'ausgelassene, zwei vertauschte: messages endet, nichts davon kommt als '
      'Nachricht an', () async {
    // Noch einmal: m0 kommt an, die Wiederholung von m0 nicht.
    {
      final r = await _linked();
      final recorded = <Uint8List>[];
      r.hand.onSend = (f) {
        recorded.add(Uint8List.fromList(f));
        return f;
      };
      final all = _collectUntilEnd(r.regLink.messages);
      r.handLink.send({'t': 'order', 'n': 0});
      await _until(() => recorded.length == 1);
      r.hand.onSend = null;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      r.hand.send(recorded.single);
      expect(await all, [
        {'v': 1, 't': 'order', 'n': 0}
      ]);
    }

    // Verändert: ein Bit anders.
    {
      final r = await _linked();
      r.hand.onSend = (f) => Uint8List.fromList(f)..[5] ^= 0x01;
      final all = _collectUntilEnd(r.regLink.messages);
      r.handLink.send({'t': 'order', 'n': 0});
      expect(await all, isEmpty);
    }

    // Ausgelassen: m0 verschwindet, m1 kommt nicht als Nachricht an.
    {
      final r = await _linked();
      r.hand.dropNext(1);
      final all = _collectUntilEnd(r.regLink.messages);
      r.handLink.send({'t': 'order', 'n': 0});
      r.handLink.send({'t': 'order', 'n': 1});
      expect(await all, isEmpty);
    }

    // Vertauscht: m1 vor m0.
    {
      final r = await _linked();
      Uint8List? held;
      r.hand.onSend = (f) {
        if (held == null) {
          held = Uint8List.fromList(f);
          return null;
        }
        return f;
      };
      final all = _collectUntilEnd(r.regLink.messages);
      r.handLink.send({'t': 'order', 'n': 0});
      r.handLink.send({'t': 'order', 'n': 1});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      r.hand.onSend = null;
      r.hand.send(held!);
      expect(await all, isEmpty);
    }

    // Auch in die andere Richtung: Kassa an Handgerät, verändert.
    {
      final r = await _linked();
      r.reg.onSend = (f) => Uint8List.fromList(f)..[f.length - 1] ^= 0x80;
      final all = _collectUntilEnd(r.handLink.messages);
      r.regLink.send({'t': 'state'});
      expect(await all, isEmpty);
    }
  });

  test(
      'eine aufgezeichnete Begrüßung noch einmal an eine neue Verbindung: Die '
      'Kassa antwortet, aber was der Angreifer danach sendet, kommt nie als '
      'Nachricht an', () async {
    // Die echte Sitzung, vollständig aufgezeichnet.
    final (hand, reg) = MemoryFrameChannel.pair();
    final recorded = <Uint8List>[];
    hand.onSend = (f) {
      recorded.add(Uint8List.fromList(f));
      return f;
    };
    final register = _Register();
    final accepted = register.accept(reg);
    final opened =
        await openLink(hand, identity: _identity(), appVersion: '1.17.0');
    final acc = (await accepted)!;
    final firstSession = <Map<String, dynamic>>[];
    acc.link.messages.listen(firstSession.add);
    opened.link.send({'t': 'order', 'n': 0});
    opened.link.send({'t': 'order', 'n': 1});
    await _until(() => firstSession.length == 2);
    await opened.link.close();
    expect(recorded.length, 3);
    expect(recorded.first.first, 0x01);

    // Der Angreifer spielt alles an einer neuen Verbindung noch einmal ein.
    final (attacker, reg2) = MemoryFrameChannel.pair();
    final answers = <Uint8List>[];
    attacker.frames.listen(answers.add);
    final accepted2 = register.accept(reg2);
    attacker.send(recorded[0]);
    final acc2 = await accepted2;
    expect(acc2, isNotNull);
    await _until(() => answers.length == 1);
    expect(answers.single.first, 0x02);

    final all = _collectUntilEnd(acc2!.link.messages);
    attacker.send(recorded[1]);
    attacker.send(recorded[2]);
    expect(await all, isEmpty);
  });

  test('Nachricht mit v 2 oder ohne v: Verbindung zu', () async {
    final keys = deriveSessionKeys(_key, _filled(32, 1), _filled(32, 2));
    for (final body in [
      '{"v":2,"t":"order"}',
      '{"t":"order"}',
      '{"v":"1","t":"order"}',
      '[1,2]',
      'kein json',
    ]) {
      final r = await _linked(handRandom: _fixed(1), regRandom: _fixed(2));
      final all = _collectUntilEnd(r.regLink.messages);
      // Schließt die Kassa, endet auch der Strom am Handgerät.
      final handEnded = _collectUntilEnd(r.handLink.messages);
      // Richtig versiegelt mit dem Schlüssel der Sitzung, nur der Inhalt ist
      // falsch.
      r.hand.send(DirectionCipher(keys.c2r)
          .seal(Uint8List.fromList(utf8.encode(body))));
      expect(await all, isEmpty, reason: body);
      expect(await handEnded, isEmpty, reason: body);
    }

    // Auch am Handgerät.
    final r = await _linked(handRandom: _fixed(1), regRandom: _fixed(2));
    final all = _collectUntilEnd(r.handLink.messages);
    r.reg.send(DirectionCipher(keys.r2c)
        .seal(Uint8List.fromList(utf8.encode('{"v":2,"t":"state"}'))));
    expect(await all, isEmpty);
  });

  test(
      '1000 Nachrichten in beide Richtungen, auch 1 MiB groß: alle kommen in '
      'der Reihenfolge an', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final incoming = server.first;
    final handChannel = SocketFrameChannel(
        await Socket.connect(InternetAddress.loopbackIPv4, server.port));
    final regChannel = SocketFrameChannel(await incoming);
    final register = _Register();
    final accepted = register.accept(regChannel);
    final opened = await openLink(handChannel,
        identity: _identity(), appVersion: '1.17.0');
    final acc = (await accepted)!;
    expect(acc.link.remoteAddress, '127.0.0.1');
    expect(opened.link.remoteAddress, '127.0.0.1');

    final big = 'x' * (1024 * 1024);
    Map<String, dynamic> message(int i) =>
        {'t': 'm', 'i': i, if (i == 7) 'big': big};

    final atReg = <Map<String, dynamic>>[];
    final atHand = <Map<String, dynamic>>[];
    acc.link.messages.listen(atReg.add);
    opened.link.messages.listen(atHand.add);
    for (var i = 0; i < 500; i++) {
      opened.link.send(message(i));
      acc.link.send(message(i));
    }
    await _until(() => atReg.length == 500 && atHand.length == 500,
        limit: const Duration(seconds: 30));
    for (final got in [atReg, atHand]) {
      for (var i = 0; i < 500; i++) {
        expect(got[i]['i'], i);
        expect(got[i]['v'], 1);
        if (i == 7) {
          expect((got[i]['big'] as String).length, 1024 * 1024);
        } else {
          expect(got[i].containsKey('big'), isFalse);
        }
      }
    }
    await opened.link.close();
    await acc.link.close();
    await server.close();
  });
}

Future<void> _until(bool Function() ok,
    {Duration limit = const Duration(seconds: 5)}) async {
  final end = DateTime.now().add(limit);
  while (!ok()) {
    if (DateTime.now().isAfter(end)) fail('Zeit abgelaufen');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
