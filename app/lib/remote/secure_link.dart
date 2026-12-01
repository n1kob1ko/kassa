// Stufe 4b-1: die verschlüsselte Verbindung zwischen Handgerät und Kassa.
//
// Begrüßung vom Handgerät:
//   0x01 | deviceId (16) | nonce (12) |
//   GCM(deviceKey, nonce, aad = "kassa-hh1-hello" + deviceId,
//       JSON {"proto":1,"app":"1.17.0","install":"<32 Hex>","rnd":"<base64>"})
// Antwort der Kassa:
//   0x02 | nonce (12) |
//   GCM(deviceKey, nonce,
//       aad = "kassa-hh1-welcome" + deviceId + nonce der Begrüßung (12),
//       JSON {"ok":true,"rnd":"<base64>","number":2,"name":"YICHI"}
//         oder {"ok":false,"reason":"version","app":"1.17.0"})
// Unbekanntes Gerät, falsches Siegel, entferntes Gerät, andere Installation,
// eine Begrüßung, die die Kassa schon gesehen hat ([GreetingMemory]):
// Die Kassa schließt, ohne ein Byte zu senden. Diese Prüfungen kommen vor
// der Prüfung der Version. Eine Begrüßung über [maxHelloBytes]: ebenso still.
// Weil die Nonce der Begrüßung im aad der Antwort steht, passt eine alte
// Antwort nie zu einer neuen Begrüßung (für das Handgerät: keine Antwort).
//
// Schlüssel der Sitzung: HKDF-SHA256, ikm = deviceKey,
// salt = rnd des Handgeräts + rnd der Kassa, info = "kassa-hh1 c2r"
// (Handgerät an Kassa) und "kassa-hh1 r2c", je 32 Bytes.
//
// Danach jede Nachricht: 0x03 | GCM(Schlüssel der Richtung,
// nonce = 4 Nullbytes + Zähler (8 Bytes, big endian), kein aad, UTF-8 von
// JSON). Der Zähler beginnt je Richtung bei 0; er steht nicht in der
// Nachricht. Ein Siegel, das nicht passt, oder ein JSON ohne "v":1 schließt
// die Verbindung.
//
// Schlüssel, rnd und Klartext kommen nie in eine Ausgabe.

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show Hmac, sha256;
import 'package:pointycastle/export.dart'
    show
        AEADParameters,
        AESEngine,
        GCMBlockCipher,
        InvalidCipherTextException,
        KeyParameter;

import 'frame_channel.dart';

/// "v" in jeder Nachricht.
const remoteProtocol = 1;

/// TCP, die Zentrale an der Kassa.
const handheldPort = 47816;

/// Größte Nachricht auf der Leitung, ohne die 4 Bytes Länge.
const maxFrameBytes = 4 * 1024 * 1024;

/// Größte Begrüßung (die ganze erste Nachricht); eine längere lehnt die
/// Kassa still ab.
const maxHelloBytes = 1024;

/// So lange gilt ein Code zum Koppeln (nach der Uhr der Kassa).
const pairingValid = Duration(minutes: 5);

/// Das Handgerät schickt so oft ein Lebenszeichen.
const pingEvery = Duration(seconds: 2);

/// Das Handgerät hört so lange nichts: die Verbindung gilt als weg.
const silenceLimit = Duration(seconds: 5);

/// So lange wartet das Handgerät auf eine Antwort.
const answerTimeout = Duration(seconds: 5);

/// Nach so vielen falschen PINs eines Geräts gilt [pinPause].
const pinTries = 5;
const pinPause = Duration(minutes: 1);

/// UDP: das Handgerät sucht die Kassa im WLAN.
const finderPort = 47817;

const _helloType = 0x01;
const _welcomeType = 0x02;
const _messageType = 0x03;
const _nonceBytes = 12;
const _tagBytes = 16;
const _idBytes = 16;
const _rndBytes = 32;
const _keyBytes = 32;
const _defaultTimeout = Duration(seconds: 3);

final _hex32 = RegExp(r'^[0-9a-f]{32}$');

/// Gibt [length] Zufallsbytes. Nur Tests geben eine eigene Quelle vor.
typedef RandomBytes = Uint8List Function(int length);

final _secure = Random.secure();

Uint8List _secureRandomBytes(int length) =>
    Uint8List.fromList(List.generate(length, (_) => _secure.nextInt(256)));

class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.key,
    required this.installId,
  });

  /// 32 Zeichen Hex (16 Bytes).
  final String deviceId;

  /// 32 Bytes.
  final Uint8List key;

  /// 32 Zeichen Hex: diese Installation der App am Handgerät.
  final String installId;
}

class LinkRefused implements Exception {
  const LinkRefused(this.reason, [this.requiredApp]);

  /// 'silent' (die Kassa schloss ohne Antwort) oder 'version'.
  final String reason;

  /// Bei 'version': die Version der App an der Kassa.
  final String? requiredApp;

  @override
  String toString() =>
      'LinkRefused($reason${requiredApp == null ? '' : ', $requiredApp'})';
}

/// AES-GCM mit Siegel 128 Bit: gibt Geheimtext und Siegel zusammen.
Uint8List gcmSeal(
    Uint8List key, Uint8List nonce, Uint8List aad, Uint8List plaintext) {
  final cipher = GCMBlockCipher(AESEngine())
    ..init(true, AEADParameters(KeyParameter(key), 128, nonce, aad));
  return cipher.process(plaintext);
}

/// Gegenstück zu [gcmSeal]; null, wenn das Siegel nicht passt.
Uint8List? gcmOpen(
    Uint8List key, Uint8List nonce, Uint8List aad, Uint8List sealed) {
  if (sealed.length < _tagBytes) return null;
  final cipher = GCMBlockCipher(AESEngine())
    ..init(false, AEADParameters(KeyParameter(key), 128, nonce, aad));
  try {
    return cipher.process(sealed);
  } on InvalidCipherTextException {
    return null;
  }
}

/// Die zwei Schlüssel der Sitzung (HKDF-SHA256).
({Uint8List c2r, Uint8List r2c}) deriveSessionKeys(
    Uint8List deviceKey, Uint8List handheldRnd, Uint8List registerRnd) {
  final salt = Uint8List.fromList([...handheldRnd, ...registerRnd]);
  final prk = Hmac(sha256, salt).convert(deviceKey).bytes;
  Uint8List expand(String info) => Uint8List.fromList(
      Hmac(sha256, prk).convert([...utf8.encode(info), 1]).bytes);
  return (c2r: expand('kassa-hh1 c2r'), r2c: expand('kassa-hh1 r2c'));
}

/// Eine Richtung einer Sitzung: versiegelt oder öffnet Nachrichten (0x03)
/// und zählt dabei selbst mit.
class DirectionCipher {
  DirectionCipher(Uint8List key) : _key = Uint8List.fromList(key);

  final Uint8List _key;
  int _counter = 0;
  static final _noAad = Uint8List(0);

  Uint8List _nonce() {
    final nonce = Uint8List(_nonceBytes);
    ByteData.sublistView(nonce)
      ..setUint32(4, (_counter ~/ 0x100000000) & 0xffffffff, Endian.big)
      ..setUint32(8, _counter & 0xffffffff, Endian.big);
    return nonce;
  }

  Uint8List seal(Uint8List plaintext) {
    final sealed = gcmSeal(_key, _nonce(), _noAad, plaintext);
    _counter++;
    final out = Uint8List(1 + sealed.length)
      ..[0] = _messageType
      ..setRange(1, 1 + sealed.length, sealed);
    return out;
  }

  /// null, wenn es keine Nachricht ist oder das Siegel für den erwarteten
  /// Zähler nicht passt (verändert, wiederholt, ausgelassen, vertauscht).
  Uint8List? open(Uint8List frame) {
    if (frame.length < 1 + _tagBytes || frame[0] != _messageType) return null;
    final plain = gcmOpen(
        _key, _nonce(), _noAad, Uint8List.sublistView(frame, 1));
    if (plain != null) _counter++;
    return plain;
  }
}

/// Eine fertige, verschlüsselte Verbindung. [messages] endet, wenn die
/// Verbindung endet oder ein Siegel nicht passt.
class SecureLink {
  SecureLink._(this._channel, this._sub,
      {required Uint8List sendKey, required Uint8List receiveKey})
      : _sealer = DirectionCipher(sendKey),
        _opener = DirectionCipher(receiveKey) {
    _sub
      ..onData(_onFrame)
      ..onError((Object _) => _shutDown())
      ..onDone(_shutDown);
    if (_sub.isPaused) _sub.resume();
  }

  final FrameChannel _channel;
  final StreamSubscription<Uint8List> _sub;
  final DirectionCipher _sealer;
  final DirectionCipher _opener;
  final _messages = StreamController<Map<String, dynamic>>();
  bool _closed = false;

  Stream<Map<String, dynamic>> get messages => _messages.stream;

  String? get remoteAddress => _channel.remoteAddress;

  /// Sendet [message] mit "v":1 vorn. Nach dem Ende geschieht nichts.
  void send(Map<String, dynamic> message) {
    if (_closed) return;
    final json = <String, dynamic>{'v': remoteProtocol};
    message.forEach((k, v) {
      if (k != 'v') json[k] = v;
    });
    final plain = Uint8List.fromList(utf8.encode(jsonEncode(json)));
    if (1 + plain.length + _tagBytes > maxFrameBytes) {
      throw ArgumentError('Nachricht über $maxFrameBytes Bytes');
    }
    _channel.send(_sealer.seal(plain));
  }

  Future<void> close() async {
    if (_closed) return;
    _shutDown();
  }

  void _onFrame(Uint8List frame) {
    if (_closed) return;
    final plain = _opener.open(frame);
    if (plain == null) {
      _shutDown();
      return;
    }
    final json = _decodeObject(plain);
    final v = json?['v'];
    if (json == null || v is! int || v != remoteProtocol) {
      _shutDown();
      return;
    }
    _messages.add(json);
  }

  void _shutDown() {
    if (_closed) return;
    _closed = true;
    unawaited(_sub.cancel());
    unawaited(_messages.close());
    unawaited(_channel.close());
  }
}

/// Handgerät: begrüßt die Kassa. Wirft LinkRefused('silent'), wenn die Kassa
/// ohne Antwort schließt oder [timeout] (3 s) vergeht, LinkRefused('version',
/// requiredApp) bei anderer Version.
///
/// [randomBytesForTesting] ist nur für Tests: feste Werte für Nonce und rnd.
Future<({SecureLink link, int number, String registerName})> openLink(
  FrameChannel channel, {
  required DeviceIdentity identity,
  required String appVersion,
  Duration timeout = _defaultTimeout,
  RandomBytes? randomBytesForTesting,
}) async {
  final random = randomBytesForTesting ?? _secureRandomBytes;
  final id = _idToBytes(identity.deviceId);
  final rnd = random(_rndBytes);
  final nonce = random(_nonceBytes);
  final body = utf8.encode(jsonEncode({
    'proto': remoteProtocol,
    'app': appVersion,
    'install': identity.installId,
    'rnd': base64.encode(rnd),
  }));
  final sealed = gcmSeal(identity.key, nonce, _aad('kassa-hh1-hello', id),
      Uint8List.fromList(body));
  final hello = Uint8List.fromList([_helloType, ...id, ...nonce, ...sealed]);

  final answer = _firstFrame(channel, timeout);
  channel.send(hello);
  final (frame, sub) = await answer;

  Future<Never> refuse(LinkRefused why) async {
    await sub.cancel();
    await channel.close();
    throw why;
  }

  const silent = LinkRefused('silent');
  if (frame == null ||
      frame.length < 1 + _nonceBytes + _tagBytes ||
      frame[0] != _welcomeType) {
    return refuse(silent);
  }
  final plain = gcmOpen(
      identity.key,
      Uint8List.sublistView(frame, 1, 1 + _nonceBytes),
      _aad('kassa-hh1-welcome', id, nonce),
      Uint8List.sublistView(frame, 1 + _nonceBytes));
  final json = plain == null ? null : _decodeObject(plain);
  if (json == null) return refuse(silent);

  if (json['ok'] == false && json['reason'] == 'version') {
    final app = json['app'];
    return refuse(LinkRefused('version', app is String ? app : null));
  }
  final registerRnd = _decodeRnd(json['rnd']);
  final number = json['number'];
  final name = json['name'];
  if (json['ok'] != true ||
      registerRnd == null ||
      number is! int ||
      name is! String) {
    return refuse(silent);
  }

  final keys = deriveSessionKeys(identity.key, rnd, registerRnd);
  final link =
      SecureLink._(channel, sub, sendKey: keys.c2r, receiveKey: keys.r2c);
  return (link: link, number: number, registerName: name);
}

/// So lange merkt sich die Kassa eine Begrüßung.
const greetingMemoryWindow = Duration(minutes: 10);

/// So viele Begrüßungen merkt sie sich höchstens.
const greetingMemorySize = 4096;

/// Die Kassa merkt sich die Zufallswerte (rnd) der Begrüßungen, die die
/// Prüfung mit dem Schlüssel des Geräts bestanden haben, für
/// [greetingMemoryWindow], höchstens [greetingMemorySize] (die ältesten
/// fallen heraus). Nur im Speicher.
class GreetingMemory {
  GreetingMemory({Duration Function()? elapsed})
    : _elapsed = elapsed ?? _stopwatch();

  final Duration Function() _elapsed;

  /// Gerät und rnd, wann gesehen; die älteste vorn.
  final _seen = <String, Duration>{};

  /// true, wenn [rnd] von [deviceId] neu ist (und merkt es sich dann);
  /// false, wenn die Kassa diese Begrüßung schon gesehen hat.
  bool firstTime(String deviceId, Uint8List rnd) {
    final now = _elapsed();
    while (_seen.isNotEmpty) {
      final oldest = _seen.entries.first;
      if (now - oldest.value < greetingMemoryWindow) break;
      _seen.remove(oldest.key);
    }
    final key = '$deviceId:${base64.encode(rnd)}';
    if (_seen.containsKey(key)) return false;
    if (_seen.length >= greetingMemorySize) _seen.remove(_seen.keys.first);
    _seen[key] = now;
    return true;
  }
}

Duration Function() _stopwatch() {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
}

/// Kassa: nimmt eine Begrüßung an. [lookup] gibt den Schlüssel des Geräts,
/// null für unbekannt oder entfernt; [bind] bindet die Installation (false:
/// ablehnen). null: abgelehnt, nichts gesendet, Verbindung zu. Nur bei
/// anderer Version (nach gültigem Siegel, bekanntem Gerät und gebundener
/// Installation) geht eine Ablehnung zurück. Eine Begrüßung über
/// [maxHelloBytes] wird still abgelehnt. Mit [seen]: eine Begrüßung, deren
/// rnd schon darin steht, wird still abgelehnt, ohne [bind] (gemerkt wird
/// nur eine Begrüßung mit gültigem Siegel).
///
/// [randomBytesForTesting] ist nur für Tests: feste Werte für Nonce und rnd.
Future<({SecureLink link, String deviceId})?> acceptLink(
  FrameChannel channel, {
  required Future<Uint8List?> Function(String deviceId) lookup,
  required Future<bool> Function(String deviceId, String installId) bind,
  required String appVersion,
  required Future<({int number, String name})> Function(String deviceId) info,
  Duration timeout = _defaultTimeout,
  RandomBytes? randomBytesForTesting,
  GreetingMemory? seen,
}) async {
  final random = randomBytesForTesting ?? _secureRandomBytes;
  final (frame, sub) = await _firstFrame(channel, timeout);

  Future<Null> refuse() async {
    await sub.cancel();
    await channel.close();
    return null;
  }

  try {
    if (frame == null ||
        frame.length < 1 + _idBytes + _nonceBytes + _tagBytes ||
        frame.length > maxHelloBytes ||
        frame[0] != _helloType) {
      return await refuse();
    }
    final id = Uint8List.fromList(frame.sublist(1, 1 + _idBytes));
    final deviceId = _bytesToId(id);
    final key = await lookup(deviceId);
    if (key == null || key.length != _keyBytes) return await refuse();

    final helloNonce = Uint8List.fromList(
        frame.sublist(1 + _idBytes, 1 + _idBytes + _nonceBytes));
    final plain = gcmOpen(
        key,
        helloNonce,
        _aad('kassa-hh1-hello', id),
        Uint8List.sublistView(frame, 1 + _idBytes + _nonceBytes));
    final json = plain == null ? null : _decodeObject(plain);
    if (json == null) return await refuse();
    final proto = json['proto'];
    final app = json['app'];
    final install = json['install'];
    final handheldRnd = _decodeRnd(json['rnd']);
    if (proto is! int ||
        app is! String ||
        install is! String ||
        !_hex32.hasMatch(install) ||
        handheldRnd == null) {
      return await refuse();
    }
    // Schon gesehen (aufgezeichnet und noch einmal geschickt): still.
    if (seen != null && !seen.firstTime(deviceId, handheldRnd)) {
      return await refuse();
    }
    if (!await bind(deviceId, install)) return await refuse();

    Uint8List answer(Map<String, dynamic> body) {
      final nonce = random(_nonceBytes);
      final sealed = gcmSeal(
          key, nonce, _aad('kassa-hh1-welcome', id, helloNonce),
          Uint8List.fromList(utf8.encode(jsonEncode(body))));
      return Uint8List.fromList([_welcomeType, ...nonce, ...sealed]);
    }

    if (proto != remoteProtocol || app != appVersion) {
      channel.send(
          answer({'ok': false, 'reason': 'version', 'app': appVersion}));
      return await refuse();
    }

    final about = await info(deviceId);
    final registerRnd = random(_rndBytes);
    channel.send(answer({
      'ok': true,
      'rnd': base64.encode(registerRnd),
      'number': about.number,
      'name': about.name,
    }));
    final keys = deriveSessionKeys(key, handheldRnd, registerRnd);
    final link =
        SecureLink._(channel, sub, sendKey: keys.r2c, receiveKey: keys.c2r);
    return (link: link, deviceId: deviceId);
  } catch (_) {
    await refuse();
    rethrow;
  }
}

/// Wartet auf die erste Nachricht; danach ist [sub] angehalten, damit keine
/// weitere verloren geht, bis die Verbindung sie übernimmt. null: Ende oder
/// Frist vorbei.
Future<(Uint8List?, StreamSubscription<Uint8List>)> _firstFrame(
    FrameChannel channel, Duration timeout) async {
  final first = Completer<Uint8List?>();
  void finish(Uint8List? frame) {
    if (!first.isCompleted) first.complete(frame);
  }

  late final StreamSubscription<Uint8List> sub;
  sub = channel.frames.listen((frame) {
    if (first.isCompleted) return;
    sub.pause();
    finish(frame);
  }, onError: (Object _) => finish(null), onDone: () => finish(null));
  final timer = Timer(timeout, () => finish(null));
  final frame = await first.future;
  timer.cancel();
  return (frame, sub);
}

Uint8List _aad(String label, Uint8List id, [Uint8List? helloNonce]) =>
    Uint8List.fromList([...utf8.encode(label), ...id, ...?helloNonce]);

Uint8List _idToBytes(String deviceId) {
  if (!_hex32.hasMatch(deviceId)) {
    throw ArgumentError.value(deviceId, 'deviceId', 'keine 32 Zeichen Hex');
  }
  return Uint8List.fromList([
    for (var i = 0; i < deviceId.length; i += 2)
      int.parse(deviceId.substring(i, i + 2), radix: 16)
  ]);
}

String _bytesToId(Uint8List id) =>
    id.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List? _decodeRnd(Object? value) {
  if (value is! String) return null;
  try {
    final bytes = base64.decode(value);
    return bytes.length == _rndBytes ? bytes : null;
  } on FormatException {
    return null;
  }
}

Map<String, dynamic>? _decodeObject(Uint8List bytes) {
  try {
    final json = jsonDecode(utf8.decode(bytes));
    return json is Map<String, dynamic> ? json : null;
  } on FormatException {
    return null;
  }
}
