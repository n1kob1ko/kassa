// Stufe 4b-1: wo die Schlüssel der Handgeräte liegen. An der Kassa ein
// Schlüssel je Gerät, am Handgerät das eigene Gerät. Beides nur im
// geschützten Speicher (wie der Schlüssel für den Server), nie in der
// Datenbank, in einer Ausgabe oder in einer Fehlermeldung.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/secure_storage.dart';
import 'secure_link.dart' show DeviceIdentity;

/// An der Kassa: ein Schlüssel je Gerät.
abstract interface class HandheldKeys {
  Future<Uint8List?> keyOf(String deviceId);
  Future<void> put(String deviceId, Uint8List key);
  Future<void> delete(String deviceId);
}

/// Geschützter Speicher des Geräts (Android Keystore).
class SecureHandheldKeys implements HandheldKeys {
  const SecureHandheldKeys([this._storage = kassaSecureStorage]);

  static const prefix = 'kassa_handheld_key_';

  final FlutterSecureStorage _storage;

  @override
  Future<Uint8List?> keyOf(String deviceId) async {
    final value = await _storage.read(key: '$prefix$deviceId');
    if (value == null) return null;
    try {
      return base64.decode(value);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> put(String deviceId, Uint8List key) =>
      _storage.write(key: '$prefix$deviceId', value: base64.encode(key));

  @override
  Future<void> delete(String deviceId) =>
      _storage.delete(key: '$prefix$deviceId');
}

/// Für Tests: nur im Arbeitsspeicher.
class MemoryHandheldKeys implements HandheldKeys {
  final _keys = <String, Uint8List>{};

  /// Die Geräte, für die ein Schlüssel da ist.
  Set<String> get deviceIds => {..._keys.keys};

  @override
  Future<Uint8List?> keyOf(String deviceId) async {
    final key = _keys[deviceId];
    return key == null ? null : Uint8List.fromList(key);
  }

  @override
  Future<void> put(String deviceId, Uint8List key) async =>
      _keys[deviceId] = Uint8List.fromList(key);

  @override
  Future<void> delete(String deviceId) async => _keys.remove(deviceId);
}

/// Am Handgerät: das eigene Gerät.
abstract interface class IdentityStore {
  Future<DeviceIdentity?> read();
  Future<void> write(DeviceIdentity identity);
  Future<void> clear();
}

/// Geschützter Speicher des Geräts. Ein unlesbarer Eintrag gilt als keiner.
class SecureIdentityStore implements IdentityStore {
  const SecureIdentityStore([this._storage = kassaSecureStorage]);

  static const key = 'kassa_handheld_identity';

  final FlutterSecureStorage _storage;

  @override
  Future<DeviceIdentity?> read() async {
    final value = await _storage.read(key: key);
    if (value == null) return null;
    try {
      final json = jsonDecode(value);
      if (json is! Map<String, dynamic>) return null;
      final id = json['id'], k = json['key'], install = json['install'];
      if (id is! String || k is! String || install is! String) return null;
      return DeviceIdentity(
        deviceId: id,
        key: base64.decode(k),
        installId: install,
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(DeviceIdentity identity) => _storage.write(
    key: key,
    value: jsonEncode({
      'id': identity.deviceId,
      'key': base64.encode(identity.key),
      'install': identity.installId,
    }),
  );

  @override
  Future<void> clear() => _storage.delete(key: key);
}

/// Für Tests: nur im Arbeitsspeicher.
class MemoryIdentityStore implements IdentityStore {
  DeviceIdentity? _identity;

  @override
  Future<DeviceIdentity?> read() async => _identity;

  @override
  Future<void> write(DeviceIdentity identity) async => _identity = identity;

  @override
  Future<void> clear() async => _identity = null;
}
