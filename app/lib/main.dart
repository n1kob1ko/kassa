import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/app_language.dart' show RegisterKind;
import 'core/edition.dart';
import 'core/error_capture.dart';
import 'core/orientation_policy.dart';
import 'data/providers.dart';

/// Gerätemodell und Android-Version für die Berichte. Geht etwas schief,
/// bleiben die Angaben leer.
Future<DeviceInfo> _readDeviceInfo() async {
  try {
    if (!Platform.isAndroid) return const DeviceInfo();
    final info = await DeviceInfoPlugin().androidInfo;
    return DeviceInfo(androidVersion: info.version.release, model: info.model);
  } catch (_) {
    return const DeviceInfo();
  }
}

Future<void> main() => runGuarded(() async {
  // Binding und runApp laufen in derselben Zone, sonst beschwert sich Flutter.
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(
    overrides: [deviceInfoProvider.overrideWithValue(await _readDeviceInfo())],
  );
  installErrorCapture(() => container.read(reportRepositoryProvider));
  // Querformat wie das Tablet. Sobald die Rolle des Geräts bekannt ist,
  // setzt `KassaApp` die Lage nach `orientationsFor` (Handgerät: hochkant).
  await SystemChrome.setPreferredOrientations(kassaStartOrientations);
  // Die Gastrokasse (1.23.0) steht bei neuer Installation auf Restaurant.
  if (buildEdition.startsAsRestaurant) {
    try {
      await container
          .read(settingsRepositoryProvider)
          .initRegisterKind(RegisterKind.restaurant);
    } catch (_) {
      // Dann steht sie wie bisher auf Imbiss; der Chef kann wählen.
    }
  }
  runApp(
    UncontrolledProviderScope(container: container, child: const KassaApp()),
  );
});
