// Wer welchen besetzten Tisch öffnen und übergeben darf (Stufe 4a, Spec
// 5.1, 5.3). Reine Regeln, ohne Flutter und ohne Datenbank.

import 'staff.dart';

/// Die Einstellung "Wer darf einen besetzten Tisch öffnen?".
enum TableAccess {
  /// Jede angemeldete Person (Vorgabe, wie in 1.15.0).
  all('all'),

  /// Nur wer zuständig ist; der Chef jede.
  own('own');

  const TableAccess(this.wire);

  /// Der Name in der Datenbank.
  final String wire;

  /// Unbekanntes und null ergeben [all].
  static TableAccess fromWire(String? s) =>
      values.where((v) => v.wire == s).firstOrNull ?? all;
}

/// Ob [staff] die Bestellung einer Person [ownerId] öffnen darf. [staffIds]
/// sind die Personen, die es am Tablet gibt.
///
/// [TableAccess.all]: immer. [TableAccess.own]: der Chef immer; sonst nur,
/// wenn [ownerId] die eigene Kennung ist oder es die Person [ownerId] am
/// Tablet nicht mehr gibt (so bleibt kein Tisch liegen).
bool canOpenOrder({
  required TableAccess access,
  required Staff staff,
  required String ownerId,
  required Set<String> staffIds,
}) => switch (access) {
  TableAccess.all => true,
  TableAccess.own =>
    staff.isChef || ownerId == staff.id || !staffIds.contains(ownerId),
};

/// Wer öffnen darf, darf übergeben; nie bei [locked] (eine Kartenzahlung
/// hängt an der Bestellung).
bool canHandOver({
  required TableAccess access,
  required Staff staff,
  required String ownerId,
  required Set<String> staffIds,
  required bool locked,
}) =>
    !locked &&
    canOpenOrder(
      access: access,
      staff: staff,
      ownerId: ownerId,
      staffIds: staffIds,
    );
