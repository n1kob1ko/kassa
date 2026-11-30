// Inhalt des QR-Codes, mit dem ein Handgerät gekoppelt wird.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/remote/pairing_code.dart';

/// Offensichtliches Muster, kein echter Schlüssel: die Bytes 00 bis 1f.
final _key = Uint8List.fromList(List.generate(32, (i) => i));

PairingCode _code({
  List<String> addresses = const ['192.0.2.20'],
  int port = 47816,
}) =>
    PairingCode(
      addresses: addresses,
      port: port,
      deviceId: '00112233445566778899aabbccddeeff',
      key: _key,
      number: 2,
      businessName: 'YICHI',
      appVersion: '1.17.0',
    );

/// Baut einen Code mit eigenem JSON, um Fehler einzeln zu prüfen.
String _raw(Map<String, dynamic> json) =>
    'KASSAHG1.${base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '')}';

Map<String, dynamic> _json() => {
      'v': 1,
      'a': ['192.0.2.20'],
      'p': 47816,
      'i': '00112233445566778899aabbccddeeff',
      'k': base64Url.encode(_key).replaceAll('=', ''),
      'n': 2,
      'b': 'YICHI',
      'app': '1.17.0',
    };

void main() {
  test(
      'PairingCode: encode und tryParse; ein fremder QR-Code, abgeschnittener '
      'Text, v 2, Schlüssel mit 31 Bytes, Anschluss 0 ergeben null', () {
    final text = _code().encode();
    expect(text, startsWith('KASSAHG1.'));
    final body = text.substring('KASSAHG1.'.length);
    expect(body, isNot(contains('=')));
    expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(body), isTrue);

    // Die Form des JSON ist fest, mit dieser Reihenfolge der Felder.
    final padded = body + '=' * ((4 - body.length % 4) % 4);
    expect(
      utf8.decode(base64Url.decode(padded)),
      '{"v":1,"a":["192.0.2.20"],"p":47816,'
      '"i":"00112233445566778899aabbccddeeff",'
      '"k":"${base64Url.encode(_key).replaceAll('=', '')}",'
      '"n":2,"b":"YICHI","app":"1.17.0"}',
    );

    final back = PairingCode.tryParse(text)!;
    expect(back.addresses, ['192.0.2.20']);
    expect(back.port, 47816);
    expect(back.deviceId, '00112233445566778899aabbccddeeff');
    expect(back.key, _key);
    expect(back.number, 2);
    expect(back.businessName, 'YICHI');
    expect(back.appVersion, '1.17.0');

    // Bis zu drei Adressen.
    final three = PairingCode.tryParse(
        _code(addresses: ['192.0.2.20', '192.0.2.21', '192.0.2.22'])
            .encode())!;
    expect(three.addresses, ['192.0.2.20', '192.0.2.21', '192.0.2.22']);

    // Der Schlüssel kommt nie in eine Ausgabe.
    expect(back.toString(), isNot(contains(base64Url.encode(_key))));

    expect(PairingCode.tryParse(_raw(_json())), isNotNull);

    // Ein fremder QR-Code.
    expect(PairingCode.tryParse('https://example.com/menu'), isNull);
    expect(PairingCode.tryParse('WIFI:S:Lokal;T:WPA;P:geheim;;'), isNull);
    expect(PairingCode.tryParse(''), isNull);
    expect(PairingCode.tryParse('KASSAHG1.'), isNull);
    // Kein JSON hinter dem Anfang.
    expect(
        PairingCode.tryParse(
            'KASSAHG1.${base64Url.encode(utf8.encode('hallo'))}'),
        isNull);
    expect(PairingCode.tryParse('KASSAHG1.!!!'), isNull);
    // Abgeschnittener Text.
    expect(PairingCode.tryParse(text.substring(0, text.length - 7)), isNull);
    expect(PairingCode.tryParse(text.substring(0, 20)), isNull);
    // v 2.
    expect(PairingCode.tryParse(_raw(_json()..['v'] = 2)), isNull);
    expect(PairingCode.tryParse(_raw(_json()..remove('v'))), isNull);
    // Schlüssel mit 31 Bytes.
    expect(
        PairingCode.tryParse(_raw(_json()
          ..['k'] =
              base64Url.encode(_key.sublist(0, 31)).replaceAll('=', ''))),
        isNull);
    // Anschluss 0.
    expect(PairingCode.tryParse(_raw(_json()..['p'] = 0)), isNull);
    expect(PairingCode.tryParse(_raw(_json()..['p'] = 65536)), isNull);
    // Weitere falsche Längen und Formen.
    expect(PairingCode.tryParse(_raw(_json()..['i'] = 'abc')), isNull);
    expect(PairingCode.tryParse(_raw(_json()..['a'] = <String>[])), isNull);
    expect(
        PairingCode.tryParse(_raw(_json()
          ..['a'] = ['192.0.2.1', '192.0.2.2', '192.0.2.3', '192.0.2.4'])),
        isNull);
    expect(PairingCode.tryParse(_raw(_json()..['a'] = ['192.0.2.300'])),
        isNull);
    expect(PairingCode.tryParse(_raw(_json()..['a'] = ['kassa.local'])),
        isNull);
    expect(PairingCode.tryParse(_raw(_json()..['n'] = 0)), isNull);
    expect(PairingCode.tryParse(_raw(_json()..['b'] = '')), isNull);
    expect(PairingCode.tryParse(_raw(_json()..remove('app'))), isNull);
  });
}
