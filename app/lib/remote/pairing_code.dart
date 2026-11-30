// Stufe 4b-1: der Text im QR-Code, mit dem ein Handgerät an die Kassa
// gekoppelt wird.
//
// Form (fest): `KASSAHG1.` und dahinter base64url (ohne `=`) von JSON
// `{"v":1,"a":["192.0.2.20"],"p":47816,"i":"<32 Hex>",
//   "k":"<base64url von 32 Bytes>","n":2,"b":"YICHI","app":"1.17.0"}`.
// Der QR-Code wird mit Fehlerkorrektur M gezeichnet.
//
// Der Code enthält den geheimen Schlüssel des Geräts. Er kommt nie in eine
// Ausgabe; [PairingCode] hat darum kein eigenes `toString`.

import 'dart:convert';
import 'dart:typed_data';

const _prefix = 'KASSAHG1.';
const _maxAddresses = 3;
final _hex32 = RegExp(r'^[0-9a-f]{32}$');

class PairingCode {
  const PairingCode({
    required this.addresses,
    required this.port,
    required this.deviceId,
    required this.key,
    required this.number,
    required this.businessName,
    required this.appVersion,
  });

  /// Bis zu drei IPv4-Adressen der Kassa.
  final List<String> addresses;
  final int port;

  /// 32 Zeichen Hex (16 Bytes).
  final String deviceId;

  /// 32 Bytes, der Schlüssel nur für dieses Handgerät.
  final Uint8List key;

  /// "Handgerät 2": die Nummer, die die Kassa vergeben hat.
  final int number;
  final String businessName;
  final String appVersion;

  String encode() {
    final json = jsonEncode({
      'v': 1,
      'a': addresses,
      'p': port,
      'i': deviceId,
      'k': _b64url(key),
      'n': number,
      'b': businessName,
      'app': appVersion,
    });
    return '$_prefix${_b64url(utf8.encode(json))}';
  }

  /// null bei allem, was kein Code dieser Kassa-App ist (anderer Anfang,
  /// kein JSON, falsche Längen, v nicht 1).
  static PairingCode? tryParse(String text) {
    if (!text.startsWith(_prefix)) return null;
    try {
      final body = text.substring(_prefix.length);
      if (body.isEmpty) return null;
      final json = jsonDecode(utf8.decode(_unb64url(body)));
      if (json is! Map<String, dynamic>) return null;
      if (json['v'] != 1) return null;

      final a = json['a'];
      if (a is! List || a.isEmpty || a.length > _maxAddresses) return null;
      final addresses = <String>[];
      for (final x in a) {
        if (x is! String || !_isIPv4(x)) return null;
        addresses.add(x);
      }

      final p = json['p'];
      if (p is! int || p < 1 || p > 65535) return null;

      final i = json['i'];
      if (i is! String || !_hex32.hasMatch(i)) return null;

      final k = json['k'];
      if (k is! String) return null;
      final key = _unb64url(k);
      if (key.length != 32) return null;

      final n = json['n'];
      if (n is! int || n < 1) return null;

      final b = json['b'];
      if (b is! String || b.isEmpty) return null;

      final app = json['app'];
      if (app is! String || app.isEmpty) return null;

      return PairingCode(
        addresses: List.unmodifiable(addresses),
        port: p,
        deviceId: i,
        key: key,
        number: n,
        businessName: b,
        appVersion: app,
      );
    } on FormatException {
      return null;
    }
  }
}

String _b64url(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

/// Nimmt base64url mit und ohne `=` an.
Uint8List _unb64url(String s) {
  if (!RegExp(r'^[A-Za-z0-9_-]*={0,2}$').hasMatch(s)) {
    throw const FormatException('kein base64url');
  }
  final bare = s.replaceAll('=', '');
  if (bare.length % 4 == 1) throw const FormatException('falsche Länge');
  return base64Url.decode(bare + '=' * ((4 - bare.length % 4) % 4));
}

bool _isIPv4(String s) {
  final parts = s.split('.');
  if (parts.length != 4) return false;
  for (final part in parts) {
    if (!RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(part)) return false;
    if (int.parse(part) > 255) return false;
  }
  return true;
}
