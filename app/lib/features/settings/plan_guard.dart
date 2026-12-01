import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_language.dart' show RegisterKind;
import '../../data/providers.dart';
import '../../domain/business_plan.dart';

/// Hält die Kassa im Angebot Imbiss: steht sie noch auf Restaurant, stellt
/// sie sich auf Imbiss, sobald keine Bestellung mehr offen ist. Prüft beim
/// Start, nach jedem Abgleich (das Angebot ändert sich in der Datenbank) und
/// bei jeder Änderung der offenen Bestellungen. `KassaApp` hält ihn wach.
///
/// Den Weg zu Restaurant geht der Abgleich selbst (einmal, wenn das Angebot
/// neu Restaurant ist; `ServerChanges._writePlan`).
final planGuardProvider = Provider<void>((ref) {
  if (ref.watch(planProvider) != BusinessPlan.imbiss) return;
  final kind = ref.watch(
    settingsStreamProvider.select((s) => s.value?.registerKind),
  );
  if (kind != RegisterKind.restaurant) return;
  final open = ref.watch(openOrdersProvider.select((s) => s.value?.length));
  if (open == null || open > 0) return;
  final settings = ref.read(settingsRepositoryProvider);
  final orders = ref.read(orderRepositoryProvider);
  Future(() async {
    // Noch einmal frisch gelesen: inzwischen kann eine Bestellung offen sein.
    if (await orders.openCount() > 0) return;
    final current = await settings.current();
    if (current.registerKind != RegisterKind.restaurant) return;
    await settings.save(current.copyWith(registerKind: RegisterKind.imbiss));
  });
});
