import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_language.dart' show RegisterKind;
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import 'session.dart';

/// Meldet ab, wenn die Einstellung "Nach jeder Bestellung abmelden" an ist
/// und die Art der Kassa Restaurant ist (Spec 5.4). Sonst nichts. Die Kassa
/// wartet auf nichts: Die PIN-Eingabe steht sofort da. Wer es ruft, tut es
/// erst, wenn die Bestellung gespeichert oder ganz bezahlt ist und die Kassa
/// zur Übersicht geht, nie mitten in einer Bestellung oder Zahlung.
void logoutAfterOrderIfSet(WidgetRef ref) {
  final settings =
      ref.read(settingsStreamProvider).value ?? const RegisterSettings();
  if (!settings.logoutAfterOrder ||
      settings.registerKind != RegisterKind.restaurant) {
    return;
  }
  ref.read(sessionProvider.notifier).logout();
}
