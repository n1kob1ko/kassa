// Bildvergleich für Tests mit `test()`: `matchesGoldenFile` meldet dort einen
// Unterschied nur als Fehlermeldung, ohne den Test scheitern zu lassen. Hier
// scheitert er.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Vergleicht [image] mit dem Bild [file] (Pfad relativ zur Testdatei, etwa
/// `goldens/x.png`); mit `--update-goldens` schreibt es das Bild neu.
Future<void> expectGoldenImage(ui.Image image, String file) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final bytes = data!.buffer.asUint8List();
  final uri = Uri.parse(file);
  if (autoUpdateGoldenFiles) {
    await goldenFileComparator.update(uri, bytes);
    return;
  }
  expect(await goldenFileComparator.compare(bytes, uri), isTrue);
}
