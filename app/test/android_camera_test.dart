// Das Handgerät liest den QR-Code der Kassa mit der Kamera (Stufe 4b-1,
// Spec 5.2). Ein Tablet ohne Kamera kann die App weiter installieren, und
// die Kassa bleibt quer: Die Lage für das Handgerät setzt die App selbst.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();

  test('AndroidManifest: CAMERA steht darin; die Kamera ist nicht Pflicht; '
      'sensorLandscape steht weiter an der Activity', () {
    expect(
      manifest,
      contains(
        '<uses-permission android:name="android.permission.CAMERA"/>',
      ),
    );
    final camera = RegExp(
      r'<uses-feature\s+android:name="android\.hardware\.camera"[^>]*/>',
    ).allMatches(manifest).map((m) => m.group(0)!).toList();
    expect(camera, hasLength(1));
    expect(camera.single, contains('android:required="false"'));
    final activity = RegExp(
      r'<activity\b[^>]*>',
    ).firstMatch(manifest)!.group(0)!;
    expect(activity, contains('android:screenOrientation="sensorLandscape"'));
  });
}
