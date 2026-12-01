// Das Angebot eines Betriebs (Imbiss oder Restaurant), vom Anbieter in der
// Verwaltung festgelegt. Siehe
// docs/superpowers/specs/2026-12-01-angebote-imbiss-restaurant-design.md.

enum BusinessPlan {
  imbiss('imbiss'),
  restaurant('restaurant');

  const BusinessPlan(this.wire);

  /// So steht das Angebot in `business.plan` und beim Abgleich.
  final String wire;

  /// `null` und Unbekanntes (etwa ein späteres Angebot) ergeben `null`: die
  /// Kassa verhält sich dann wie ohne Angebot.
  static BusinessPlan? fromWire(String? s) {
    for (final p in values) {
      if (p.wire == s) return p;
    }
    return null;
  }
}
