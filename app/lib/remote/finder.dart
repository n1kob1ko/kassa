// Stufe 4b-1: das Handgerät findet die Kassa wieder, wenn sich ihre Adresse
// im WLAN geändert hat (Spec 5.2 "Wiederfinden").
//
// Anfrage (UDP an [finderPort]):
//   0x11 | deviceId (16) | nonce (12) |
//   GCM(deviceKey, nonce, aad = "kassa-hh1-find" + deviceId, 16 zufällige Bytes)
// Antwort der Kassa an den Absender:
//   0x12 | nonce (12) |
//   GCM(deviceKey, nonce, aad = "kassa-hh1-here" + deviceId,
//       dieselben 16 Bytes + Anschluss (2 Bytes, big endian))
// Die Kassa antwortet nur auf ein gültiges Siegel eines gekoppelten, nicht
// entfernten Geräts und nie mit mehr als diesem einen kurzen Paket. Pakete
// über [maxFinderPacket] Bytes verwirft sie ungelesen, ebenso jede Anfrage
// über [finderAsksPerSecond] je Absender oder [finderAsksPerSecondTotal]
// von allen in der Sekunde (Stufe 4b-2a).
//
// Reihenfolge am Handgerät, zusammen höchstens [finderLimit]:
// (1) die zuletzt bekannte Adresse ([finderLastTry]);
// (2) die Anfrage an 255.255.255.255 und an die Broadcast-Adresse jedes
//     eigenen IPv4-Netzes, dann [finderBroadcastWait] warten;
// (3) jede Adresse der eigenen /24-Netze auf [handheldPort]
//     ([finderParallel] zugleich, je [finderProbeTimeout]); an jeder, die
//     annimmt, die echte Begrüßung.
// Eine Adresse gilt als die Kassa, wenn ihre Antwort auf die Begrüßung mit
// dem Schlüssel des Geräts versiegelt ist. Die Begrüßung beim Suchen nennt
// eine Version, die es nie gibt: die Kassa antwortet dann versiegelt mit
// "andere Version" und öffnet keine Verbindung.
//
// Schlüssel und Zufall kommen nie in eine Ausgabe.

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'frame_channel.dart';
import 'secure_link.dart';

/// Größtes Paket, das der [FinderResponder] überhaupt ansieht.
const maxFinderPacket = 256;

/// Schritt 1: so lange bekommt die zuletzt bekannte Adresse.
const finderLastTry = Duration(milliseconds: 1500);

/// Schritt 2: so lange wartet das Handgerät auf eine Antwort per UDP.
const finderBroadcastWait = Duration(milliseconds: 1500);

/// Schritt 3: so lange darf eine Adresse für die Verbindung brauchen.
const finderProbeTimeout = Duration(milliseconds: 400);

/// Schritt 3: so viele Adressen zugleich.
const finderParallel = 32;

/// Die ganze Suche dauert höchstens so lange.
const finderLimit = Duration(seconds: 10);

/// So viele Anfragen je Absender-Adresse beantwortet die Kassa in einer
/// Sekunde (Loopback ausgenommen); mehr verwirft sie ungelesen.
const finderAsksPerSecond = 5;

/// So viele Anfragen von allen zusammen (auch Loopback) in einer Sekunde.
const finderAsksPerSecondTotal = 40;

const _askWindow = Duration(seconds: 1);

const _askType = 0x11;
const _hereType = 0x12;
const _idBytes = 16;
const _nonceBytes = 12;
const _tagBytes = 16;
const _challengeBytes = 16;
const _askLength = 1 + _idBytes + _nonceBytes + _challengeBytes + _tagBytes;
const _hereLength = 1 + _nonceBytes + _challengeBytes + 2 + _tagBytes;

/// Die Version in der Begrüßung beim Suchen; keine App trägt sie.
const _probeApp = 'suche';

final _hex32 = RegExp(r'^[0-9a-f]{32}$');
final _secure = Random.secure();

Duration Function() _stopwatch() {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
}

Uint8List _randomBytes(int n) =>
    Uint8List.fromList(List.generate(n, (_) => _secure.nextInt(256)));

Uint8List _aad(String label, Uint8List id) =>
    Uint8List.fromList([...utf8.encode(label), ...id]);

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List? _unhex(String s) {
  if (!_hex32.hasMatch(s)) return null;
  return Uint8List.fromList([
    for (var i = 0; i < s.length; i += 2)
      int.parse(s.substring(i, i + 2), radix: 16),
  ]);
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

/// An der Kassa: beantwortet Anfragen gekoppelter Handgeräte mit dem
/// Anschluss der Zentrale.
class FinderResponder {
  FinderResponder._(
    this._socket,
    this._lookup,
    this._tcpPort,
    this._elapsed,
    this._senderOf,
  );

  final RawDatagramSocket _socket;
  final Future<Uint8List?> Function(String deviceId) _lookup;
  final int _tcpPort;
  final Duration Function() _elapsed;
  final InternetAddress Function(InternetAddress real) _senderOf;
  bool _closed = false;

  /// Die angesehenen Anfragen der letzten Sekunde, die älteste vorn: wann
  /// und von wem (null: Loopback). Höchstens [finderAsksPerSecondTotal].
  final _recent = Queue<(Duration, String?)>();

  /// Je Absender die Zahl in [_recent].
  final _bySender = <String, int>{};

  /// [lookup] gibt den Schlüssel eines gekoppelten, nicht entfernten Geräts,
  /// sonst null. Je Absender-Adresse sieht er höchstens
  /// [finderAsksPerSecond] Anfragen in der Sekunde an (Loopback
  /// ausgenommen), von allen zusammen höchstens [finderAsksPerSecondTotal];
  /// mehr verwirft er ungelesen, vor [lookup].
  ///
  /// Für Tests: [elapsed] (die Zeit, die nicht springt; ohne: eine
  /// [Stopwatch]) und [senderOf] (wer als Absender gilt; ohne: die echte
  /// Adresse).
  static Future<FinderResponder> bind({
    required Future<Uint8List?> Function(String deviceId) lookup,
    required int tcpPort,
    int port = finderPort,
    InternetAddress? address,
    Duration Function()? elapsed,
    InternetAddress Function(InternetAddress real)? senderOf,
  }) async {
    final socket = await RawDatagramSocket.bind(
      address ?? InternetAddress.anyIPv4,
      port,
    );
    final responder = FinderResponder._(
      socket,
      lookup,
      tcpPort,
      elapsed ?? _stopwatch(),
      senderOf ?? (real) => real,
    );
    socket.listen(
      (event) {
        if (event != RawSocketEvent.read) return;
        while (!responder._closed) {
          final d = socket.receive();
          if (d == null) break;
          if (!responder._admit(d.address)) continue;
          unawaited(responder._handle(d).catchError((Object _) {}));
        }
      },
      onError: (Object _) {},
    );
    return responder;
  }

  /// Der Anschluss, auf dem er lauscht (wichtig bei Anschluss 0).
  int get port => _socket.port;

  /// Ob eine Anfrage von [real] in dieser Sekunde noch angesehen wird; wenn
  /// ja, zählt sie.
  bool _admit(InternetAddress real) {
    final now = _elapsed();
    while (_recent.isNotEmpty && now - _recent.first.$1 >= _askWindow) {
      final (_, gone) = _recent.removeFirst();
      if (gone == null) continue;
      final left = _bySender[gone]! - 1;
      if (left == 0) {
        _bySender.remove(gone);
      } else {
        _bySender[gone] = left;
      }
    }
    final sender = _senderOf(real);
    final key = sender.isLoopback ? null : sender.address;
    if (key != null && (_bySender[key] ?? 0) >= finderAsksPerSecond) {
      return false;
    }
    if (_recent.length >= finderAsksPerSecondTotal) return false;
    _recent.add((now, key));
    if (key != null) _bySender[key] = (_bySender[key] ?? 0) + 1;
    return true;
  }

  Future<void> _handle(Datagram d) async {
    final data = d.data;
    // Zu groß: ungelesen weg.
    if (data.length > maxFinderPacket) return;
    if (data.length != _askLength || data[0] != _askType) return;
    final id = Uint8List.fromList(data.sublist(1, 1 + _idBytes));
    final key = await _lookup(_hex(id));
    if (_closed || key == null || key.length != 32) return;
    final plain = gcmOpen(
      key,
      Uint8List.sublistView(data, 1 + _idBytes, 1 + _idBytes + _nonceBytes),
      _aad('kassa-hh1-find', id),
      Uint8List.sublistView(data, 1 + _idBytes + _nonceBytes),
    );
    if (plain == null || plain.length != _challengeBytes) return;
    final nonce = _randomBytes(_nonceBytes);
    final sealed = gcmSeal(
      key,
      nonce,
      _aad('kassa-hh1-here', id),
      Uint8List.fromList([...plain, (_tcpPort >> 8) & 0xff, _tcpPort & 0xff]),
    );
    if (_closed) return;
    try {
      _socket.send([_hereType, ...nonce, ...sealed], d.address, d.port);
    } on Object {
      // Der Absender ist nicht erreichbar: keine Antwort.
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _socket.close();
  }
}

/// Findet die Kassa im WLAN.
abstract interface class RegisterFinder {
  /// Die Adresse der Kassa oder null nach höchstens zehn Sekunden.
  Future<String?> find({required DeviceIdentity identity, String? lastAddress});
}

/// Verbindet sich mit [address] auf [port]; wirft, wenn die Adresse nicht
/// innerhalb von [timeout] annimmt.
typedef FinderConnect =
    Future<FrameChannel> Function(String address, int port, Duration timeout);

Future<FrameChannel> _socketConnect(
  String address,
  int port,
  Duration timeout,
) async =>
    SocketFrameChannel(await Socket.connect(address, port, timeout: timeout));

/// Die IPv4-Adressen dieses Geräts (ohne Loopback).
Future<List<String>> _listOwnAddresses() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  );
  return [
    for (final i in interfaces)
      for (final a in i.addresses)
        if (!a.isLoopback) a.address,
  ];
}

/// "a.b.c.d" zu den vier Zahlen, null, wenn es keine IPv4-Adresse ist.
List<int>? _octets(String address) {
  final parts = address.split('.');
  if (parts.length != 4) return null;
  final out = <int>[];
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null || n < 0 || n > 255) return null;
    out.add(n);
  }
  return out;
}

/// Die Suche im WLAN, wie oben beschrieben.
///
/// Für Tests: [ownAddresses] (die eigenen IPv4-Adressen), [connect] (der
/// Weg zum Verbinden), [broadcastTargets] (wohin die Anfrage per UDP geht;
/// ohne: 255.255.255.255 und je eigenem Netz x.y.z.255, das Netz als /24
/// angenommen, weil Dart die Netzmaske nicht nennt) und die Zeiten.
class LanRegisterFinder implements RegisterFinder {
  LanRegisterFinder({
    this._tcpPort = handheldPort,
    this._udpPort = finderPort,
    this._ownAddresses,
    this._connect,
    this._broadcastTargets,
    this._lastTry = finderLastTry,
    this._broadcastWait = finderBroadcastWait,
    this._probeTimeout = finderProbeTimeout,
    this._limit = finderLimit,
    this._parallel = finderParallel,
  });

  final int _tcpPort;
  final int _udpPort;
  final Future<List<String>> Function()? _ownAddresses;
  final FinderConnect? _connect;
  final Future<List<String>> Function()? _broadcastTargets;
  final Duration _lastTry, _broadcastWait, _probeTimeout, _limit;
  final int _parallel;

  Future<List<String>> _own() => (_ownAddresses ?? _listOwnAddresses)();

  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async {
    final result = Completer<String?>();
    void finish(String? address) {
      if (!result.isCompleted) result.complete(address);
    }

    var over = false;
    final deadline = Timer(_limit, () => finish(null));
    unawaited(() async {
      try {
        if (lastAddress != null &&
            await _isRegister(lastAddress, identity, _lastTry, () => over)) {
          return finish(lastAddress);
        }
        if (over) return;
        final heard = await _broadcast(identity, () => over);
        if (heard != null) return finish(heard);
        if (over) return;
        finish(await _scan(identity, () => over));
      } on Object {
        finish(null);
      }
    }());
    final found = await result.future;
    over = true;
    deadline.cancel();
    return found;
  }

  /// Ob an [address] die Kassa dieses Geräts lauscht: verbinden (höchstens
  /// [connectTimeout]) und die echte Begrüßung.
  Future<bool> _isRegister(
    String address,
    DeviceIdentity identity,
    Duration connectTimeout,
    bool Function() over,
  ) async {
    final FrameChannel channel;
    try {
      channel = await (_connect ?? _socketConnect)(
        address,
        _tcpPort,
        connectTimeout,
      );
    } on Object {
      return false;
    }
    if (over()) {
      unawaited(channel.close());
      return false;
    }
    try {
      final opened = await openLink(
        channel,
        identity: identity,
        appVersion: _probeApp,
        timeout: _lastTry,
      );
      // Nur möglich, wenn die Kassa diese Version trägt: auch das ist sie.
      await opened.link.close();
      return true;
    } on LinkRefused catch (e) {
      // "andere Version" kommt versiegelt mit dem Schlüssel des Geräts.
      return e.reason == 'version';
    } on Object {
      await channel.close();
      return false;
    }
  }

  /// Schritt 2: die Anfrage per UDP; die Adresse, von der eine gültige
  /// Antwort kam, oder null.
  Future<String?> _broadcast(
    DeviceIdentity identity,
    bool Function() over,
  ) async {
    final id = _unhex(identity.deviceId);
    if (id == null) return null;
    final given = _broadcastTargets;
    final targets = given != null ? await given() : await _defaultTargets();
    if (targets.isEmpty || over()) return null;
    final RawDatagramSocket socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    } on Object {
      return null;
    }
    final challenge = _randomBytes(_challengeBytes);
    final nonce = _randomBytes(_nonceBytes);
    final sealed = gcmSeal(
      identity.key,
      nonce,
      _aad('kassa-hh1-find', id),
      challenge,
    );
    final packet = Uint8List.fromList([_askType, ...id, ...nonce, ...sealed]);
    final heard = Completer<String?>();
    void finish(String? address) {
      if (!heard.isCompleted) heard.complete(address);
    }

    try {
      socket.broadcastEnabled = true;
      socket.listen(
        (event) {
          if (event != RawSocketEvent.read) return;
          while (!heard.isCompleted) {
            final d = socket.receive();
            if (d == null) break;
            if (_validHere(d.data, identity.key, id, challenge)) {
              finish(d.address.address);
            }
          }
        },
        onError: (Object _) {},
        onDone: () => finish(null),
      );
      for (final t in targets) {
        try {
          socket.send(packet, InternetAddress(t), _udpPort);
        } on Object {
          // Dieses Netz ist nicht erreichbar.
        }
      }
      final timer = Timer(_broadcastWait, () => finish(null));
      final found = await heard.future;
      timer.cancel();
      return found;
    } finally {
      socket.close();
    }
  }

  bool _validHere(
    Uint8List data,
    Uint8List key,
    Uint8List id,
    Uint8List challenge,
  ) {
    if (data.length != _hereLength || data[0] != _hereType) return false;
    final plain = gcmOpen(
      key,
      Uint8List.sublistView(data, 1, 1 + _nonceBytes),
      _aad('kassa-hh1-here', id),
      Uint8List.sublistView(data, 1 + _nonceBytes),
    );
    return plain != null &&
        plain.length == _challengeBytes + 2 &&
        _same(plain.sublist(0, _challengeBytes), challenge);
  }

  Future<List<String>> _defaultTargets() async {
    final own = await _own();
    return {
      '255.255.255.255',
      for (final a in own)
        if (_octets(a) case final o?) '${o[0]}.${o[1]}.${o[2]}.255',
    }.toList();
  }

  /// Schritt 3: jede Adresse der eigenen /24-Netze.
  Future<String?> _scan(DeviceIdentity identity, bool Function() over) async {
    final own = await _own();
    final ownSet = own.toSet();
    final candidates = <String>[
      ...{
        for (final a in own)
          if (_octets(a) case final o?)
            for (var last = 1; last <= 254; last++)
              if (!ownSet.contains('${o[0]}.${o[1]}.${o[2]}.$last'))
                '${o[0]}.${o[1]}.${o[2]}.$last',
      },
    ];
    if (candidates.isEmpty) return null;
    var next = 0;
    String? found;
    Future<void> worker() async {
      while (found == null && !over() && next < candidates.length) {
        final address = candidates[next++];
        if (await _isRegister(address, identity, _probeTimeout, over)) {
          found ??= address;
        }
      }
    }

    await Future.wait([
      for (var i = 0; i < min(_parallel, candidates.length); i++) worker(),
    ]);
    return found;
  }
}
