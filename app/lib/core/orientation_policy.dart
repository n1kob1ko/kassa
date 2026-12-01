// Hoch- und Querformat nach der Rolle des Geräts (Stufe 4b-1, Spec 3): Ein
// Handgerät läuft hochkant, eine Kassa weiter quer.

import 'package:flutter/services.dart';

import '../domain/device_role.dart';

/// Die Lage beim Start (`main.dart`), bevor Rolle und Einrichtung bekannt
/// sind: quer, wie das Tablet.
const kassaStartOrientations = [
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];

const _portrait = [DeviceOrientation.portraitUp];

/// Unter dieser kurzen Seite ist das Gerät ein Telefon.
const _phoneShortestSideDp = 600.0;

/// Handgerät: nur hochkant. Noch nicht eingerichtet und kurze Seite unter
/// 600 dp: nur hochkant. Sonst quer (beide).
List<DeviceOrientation> orientationsFor({
  required DeviceRole role,
  required bool setUp,
  required double shortestSideDp,
}) {
  if (role == DeviceRole.handheld) return _portrait;
  if (!setUp && shortestSideDp < _phoneShortestSideDp) return _portrait;
  return kassaStartOrientations;
}
