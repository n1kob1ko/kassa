// Die Ausgabe der App (1.23.0): Imbisskasse mit Lager oder Gastrokasse. Siehe
// docs/superpowers/specs/2027-01-01-imbiss-gastro-lager-design.md.

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppEdition {
  /// Ohne Angabe beim Bauen (Tests, Entwicklung): wie 1.22.0, ohne Lager.
  all,

  /// Kassa Imbiss: nur Imbiss, mit Lager.
  imbiss,

  /// Kassa Gastro: startet auf Restaurant, ohne Lager.
  gastro;

  /// Der Wert von `KASSA_EDITION`; Leeres und Unbekanntes ergibt [all].
  static AppEdition parse(String raw) => switch (raw.trim().toLowerCase()) {
    'imbiss' => imbiss,
    'gastro' => gastro,
    _ => all,
  };

  /// Nur die Imbisskasse hat das Lager.
  bool get hasStock => this == imbiss;

  /// Die Imbisskasse kennt kein Restaurant (keine Tische, keine Wahl).
  bool get imbissOnly => this == imbiss;

  /// Die Gastrokasse steht bei neuer Installation auf Restaurant.
  bool get startsAsRestaurant => this == gastro;
}

/// Die Ausgabe dieser Installationsdatei, beim Bauen mit
/// `--dart-define=KASSA_EDITION=imbiss|gastro` festgelegt.
final AppEdition buildEdition = AppEdition.parse(
  const String.fromEnvironment('KASSA_EDITION'),
);

/// Die Ausgabe, nach der sich die App richtet. Tests setzen sie.
final editionProvider = Provider<AppEdition>((ref) => buildEdition);
