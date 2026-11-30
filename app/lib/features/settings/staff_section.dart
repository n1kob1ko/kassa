import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../domain/table_access.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/tokens.dart';
import '../items/item_detail.dart' show FailedHint;
import '../login/session.dart';
import 'register_kind_section.dart' show ChoiceTile;
import 'settings_rows.dart';

/// Die Karte "Mitarbeiter" (`staff-card`) unter der Karte "Räume" (nur
/// Restaurant, Spec 5.3): wer einen besetzten Tisch öffnen darf ("Alle" oder
/// "Nur wer zuständig ist"), "Nach jeder Bestellung abmelden" und "Trinkgeld
/// über Karte wird bar ausbezahlt".
///
/// Nur der Chef ändert; für andere ist alles zu sehen, aber gesperrt (wie die
/// Karte "Räume"). Jede Änderung geht sofort über [SettingsRepository] in den
/// Speicher, auf dem Stand, der dort gerade steht.
class StaffSection extends ConsumerStatefulWidget {
  const StaffSection({super.key, required this.settings});

  final RegisterSettings settings;

  @override
  ConsumerState<StaffSection> createState() => _StaffSectionState();
}

class _StaffSectionState extends ConsumerState<StaffSection> {
  bool _failed = false;

  Future<void> _change(
    RegisterSettings Function(RegisterSettings s) change,
  ) async {
    // Doppelt gesichert: ohne Chef ändert sich nichts, auch wenn ein Tipp
    // durch die Sperre käme.
    if (!(ref.read(sessionProvider)?.isChef ?? false)) return;
    final repo = ref.read(settingsRepositoryProvider);
    try {
      await repo.save(change(await repo.current()));
      if (mounted && _failed) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final s = widget.settings;
    final isChef = ref.watch(sessionProvider)?.isChef ?? false;

    Widget locked(Widget child) => IgnorePointer(
      ignoring: !isChef,
      child: Opacity(opacity: isChef ? 1 : 0.4, child: child),
    );

    Widget access(TableAccess value, IconData icon, String title) => locked(
      ChoiceTile(
        key: Key('staff-access-${value.wire}'),
        icon: icon,
        title: title,
        selected: s.tableAccess == value,
        onTap: isChef
            ? () => _change((cur) => cur.copyWith(tableAccess: value))
            : null,
      ),
    );

    return SettingsCard(
      key: const Key('staff-card'),
      title: l.staffCardTitle,
      rows: [
        SettingsRow(
          title: l.staffCardAccess,
          below: Padding(
            padding: const EdgeInsets.only(top: KassaTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                access(TableAccess.all, LucideIcons.users, l.settingsAccessAll),
                const SizedBox(height: KassaTokens.spaceLg),
                access(
                  TableAccess.own,
                  LucideIcons.userCheck,
                  l.staffCardAccessOwn,
                ),
              ],
            ),
          ),
        ),
        SettingsRow(
          title: l.staffCardLogout,
          help: l.staffCardLogoutHelp,
          control: locked(
            _Toggle(
              key: const Key('staff-logout-after-order'),
              label: l.staffCardLogout,
              value: s.logoutAfterOrder,
              onChanged: (v) =>
                  _change((cur) => cur.copyWith(logoutAfterOrder: v)),
            ),
          ),
        ),
        SettingsRow(
          title: l.staffCardTipPayout,
          help: l.staffCardTipPayoutHelp,
          control: locked(
            _Toggle(
              key: const Key('staff-tip-payout'),
              label: l.staffCardTipPayout,
              value: s.tipPayoutCash,
              onChanged: (v) =>
                  _change((cur) => cur.copyWith(tipPayoutCash: v)),
            ),
          ),
        ),
        if (_failed) const FailedHint(),
      ],
    );
  }
}

/// Ein Schalter der Karte mit einer Antippfläche von 56 dp Höhe
/// ([KassaTokens.smallActionHeight], Spec 3): der Rand um den Schalter
/// schaltet mit (Hit Slop), das Aussehen bleibt das von [RowToggle].
class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => onChanged(!value),
      child: SizedBox(
        height: KassaTokens.smallActionHeight,
        child: Center(
          child: RowToggle(label: label, value: value, onChanged: onChanged),
        ),
      ),
    );
  }
}
