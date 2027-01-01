// 1.23.0: Kassa Imbiss und Kassa Gastro haben je ein eigenes Symbol (Farbe
// und Zeichen), damit man sie am Tablet unterscheidet.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const res = 'android/app/src/main/res';

  test('Manifest nimmt das Symbol der Ausgabe, Gradle ordnet es zu', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains(r'android:icon="${appIcon}"'));
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('"imbiss" -> "@mipmap/ic_launcher_imbiss"'));
    expect(gradle, contains('"gastro" -> "@mipmap/ic_launcher_gastro"'));
  });

  test(
    'jedes Symbol gibt es in allen Dichten, anpassbar mit eigener Farbe',
    () {
      final colors = File('$res/values/ic_launcher_colors.xml')
          .readAsStringSync();
      for (final name in [
        'ic_launcher',
        'ic_launcher_imbiss',
        'ic_launcher_gastro',
      ]) {
        for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
          expect(File('$res/mipmap-$d/$name.png').existsSync(), isTrue);
          expect(
            File('$res/mipmap-$d/${name}_foreground.png').existsSync(),
            isTrue,
          );
        }
        expect(
          File('$res/mipmap-anydpi-v26/$name.xml').readAsStringSync(),
          contains('@color/${name}_background'),
        );
        expect(colors, contains('name="${name}_background"'));
      }
      // Imbiss und Gastro unterscheiden sich in der Farbe.
      final imbiss = RegExp(r'ic_launcher_imbiss_background">(#\w+)')
          .firstMatch(colors)!
          .group(1);
      final gastro = RegExp(r'ic_launcher_gastro_background">(#\w+)')
          .firstMatch(colors)!
          .group(1);
      expect(imbiss, isNot(gastro));
    },
  );
}
