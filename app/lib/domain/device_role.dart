// Die Rolle des Geräts (Stufe 4b-1): Kassa (wie bisher) oder Handgerät.

enum DeviceRole {
  /// Hat die Daten, die Drucker und die Signatur.
  register('register'),

  /// Bestellt über eine Kassa im WLAN; hat keine eigenen Bestellungen.
  handheld('handheld');

  const DeviceRole(this.wire);

  /// So steht die Rolle in `settings.device_role`.
  final String wire;

  /// Unbekanntes und null ergeben [register].
  static DeviceRole fromWire(String? s) {
    for (final r in values) {
      if (r.wire == s) return r;
    }
    return register;
  }
}
