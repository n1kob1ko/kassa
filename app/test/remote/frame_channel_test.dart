// Nachrichten mit Länge über TCP und im Speicher.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/secure_link.dart' show maxFrameBytes;

Uint8List _bytes(List<int> b) => Uint8List.fromList(b);

Uint8List _header(int length) =>
    (ByteData(4)..setUint32(0, length, Endian.big)).buffer.asUint8List();

Uint8List _wire(List<int> payload) =>
    _bytes([..._header(payload.length), ...payload]);

/// Ein Server nur an 127.0.0.1 mit freiem Anschluss; [raw] ist das rohe Ende
/// des Clients, [channel] das Ende an der Seite des Servers.
Future<({ServerSocket server, Socket raw, SocketFrameChannel channel})>
    _connect() async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final accepted = server.first;
  final raw = await Socket.connect(InternetAddress.loopbackIPv4, server.port);
  final channel = SocketFrameChannel(await accepted);
  return (server: server, raw: raw, channel: channel);
}

void main() {
  test(
      'SocketFrameChannel über 127.0.0.1: drei Nachrichten kommen einzeln an, '
      'auch wenn sie in Stücken oder zusammen gesendet werden; Länge über '
      '4 MiB schließt', () async {
    expect(maxFrameBytes, 4 * 1024 * 1024);
    final a = [1, 2, 3];
    final b = List.generate(1000, (i) => i % 256);
    final c = [42];

    // In Stücken: Byte für Byte, mit Pausen.
    {
      final s = await _connect();
      final got = <Uint8List>[];
      final done = Completer<void>();
      s.channel.frames.listen(got.add, onDone: done.complete);
      expect(s.channel.remoteAddress, '127.0.0.1');
      final all = [..._wire(a), ..._wire(b), ..._wire(c)];
      for (var i = 0; i < all.length; i += 7) {
        s.raw.add(all.sublist(i, i + 7 > all.length ? all.length : i + 7));
        await s.raw.flush();
        if (i % 140 == 0) await Future<void>.delayed(Duration.zero);
      }
      await _until(() => got.length == 3);
      expect(got, [a, b, c]);
      // Die andere Seite schließt: frames endet ohne Fehler.
      await s.raw.close();
      await done.future.timeout(const Duration(seconds: 5));
      await s.channel.close();
      await s.server.close();
    }

    // Zusammen in einem Stück.
    {
      final s = await _connect();
      final got = <Uint8List>[];
      s.channel.frames.listen(got.add);
      s.raw.add([..._wire(a), ..._wire(b), ..._wire(c)]);
      await s.raw.flush();
      await _until(() => got.length == 3);
      expect(got, [a, b, c]);

      // In die andere Richtung: send schreibt Länge und Bytes.
      final back = BytesBuilder();
      s.raw.listen(back.add);
      s.channel.send(_bytes(b));
      await _until(() => back.length == 4 + b.length);
      expect(back.toBytes(), _wire(b));
      await s.channel.close();
      await s.raw.close();
      await s.server.close();
    }

    // Länge über 4 MiB: frames endet ohne Fehler, die Verbindung ist zu.
    for (final length in [maxFrameBytes + 1, 0]) {
      final s = await _connect();
      final got = <Uint8List>[];
      final done = Completer<void>();
      s.channel.frames.listen(got.add,
          onError: (Object e) => fail('Fehler im Strom: $e'),
          onDone: done.complete);
      final rawClosed = Completer<void>();
      s.raw.listen((_) {}, onDone: rawClosed.complete, onError: (_) {
        if (!rawClosed.isCompleted) rawClosed.complete();
      });
      s.raw.add([..._wire(a), ..._header(length), 9, 9, 9]);
      await s.raw.flush();
      await done.future.timeout(const Duration(seconds: 5));
      await rawClosed.future.timeout(const Duration(seconds: 5));
      expect(got, [a]);
      s.raw.destroy();
      await s.server.close();
    }

    // Genau maxFrameBytes geht noch durch.
    {
      final s = await _connect();
      final got = <Uint8List>[];
      s.channel.frames.listen(got.add);
      final big = Uint8List(maxFrameBytes)..[maxFrameBytes - 1] = 7;
      s.raw.add(_header(maxFrameBytes));
      s.raw.add(big);
      await s.raw.flush();
      await _until(() => got.length == 1);
      expect(got.single.length, maxFrameBytes);
      expect(got.single.last, 7);
      await s.channel.close();
      s.raw.destroy();
      await s.server.close();
    }
  });

  test('MemoryFrameChannel: cut beendet beide Enden; dropNext lässt '
      'Nachrichten verschwinden', () async {
    final (left, right) = MemoryFrameChannel.pair();
    expect(left.remoteAddress, isNull);
    final atRight = <Uint8List>[];
    final atLeft = <Uint8List>[];
    final rightDone = Completer<void>();
    final leftDone = Completer<void>();
    right.frames.listen(atRight.add, onDone: rightDone.complete);
    left.frames.listen(atLeft.add, onDone: leftDone.complete);

    left.send(_bytes([1]));
    left.dropNext(2);
    left.send(_bytes([2]));
    left.send(_bytes([3]));
    left.send(_bytes([4]));
    right.send(_bytes([9]));
    await _until(() => atRight.length == 2 && atLeft.length == 1);
    expect(atRight, [
      [1],
      [4]
    ]);
    expect(atLeft, [
      [9]
    ]);

    // onSend sieht jede Nachricht und kann sie verändern oder schlucken.
    final seen = <Uint8List>[];
    right.onSend = (f) {
      seen.add(f);
      if (f.first == 5) return null;
      return _bytes([f.first + 100]);
    };
    right.send(_bytes([5]));
    right.send(_bytes([6]));
    await _until(() => atLeft.length == 2);
    expect(seen, [
      [5],
      [6]
    ]);
    expect(atLeft.last, [106]);

    left.cut();
    await rightDone.future.timeout(const Duration(seconds: 1));
    await leftDone.future.timeout(const Duration(seconds: 1));
    // Nach dem Trennen geht nichts mehr durch, ohne Fehler.
    left.send(_bytes([7]));
    right.send(_bytes([8]));
    await Future<void>.delayed(Duration.zero);
    expect(atRight.length, 2);
    expect(atLeft.length, 2);

    // close an einem Ende beendet auch das andere.
    final (x, y) = MemoryFrameChannel.pair();
    final yDone = Completer<void>();
    y.frames.listen((_) {}, onDone: yDone.complete);
    await x.close();
    await yDone.future.timeout(const Duration(seconds: 1));
  });

  test('MemoryFrameChannel mit separateEvents: jede Nachricht kommt in einem '
      'eigenen Ereignis, der Reihe nach; was beim Trennen noch unterwegs ist, '
      'kommt nicht an', () async {
    final (left, right) = MemoryFrameChannel.pair(separateEvents: true);
    final got = <int>[];
    final turns = <int>[];
    var turn = 0;
    right.frames.listen((f) {
      got.add(f.first);
      turns.add(turn);
      // Ein Microtask nach jeder Nachricht: kommt die nächste im selben
      // Ereignis, sieht sie noch denselben Zähler.
      scheduleMicrotask(() => turn++);
    });
    left.send(_bytes([1]));
    left.send(_bytes([2]));
    left.send(_bytes([3]));
    // Noch nichts da: erst im nächsten Ereignis.
    await Future<void>.value();
    expect(got, isEmpty);
    await _until(() => got.length == 3);
    expect(got, [1, 2, 3]);
    expect(turns.toSet(), hasLength(3), reason: 'je ein eigenes Ereignis');

    left.send(_bytes([4]));
    left.cut();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(got, [1, 2, 3]);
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
