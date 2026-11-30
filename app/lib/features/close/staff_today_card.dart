// Die Karte "Mitarbeiter heute" im Abschluss (Stufe 4a, Spec 5.5): je Person
// mit Bons, Trinkgeld oder offenen Tischen eine Zeile mit Name und "Zusammen".
// Nur bei "Restaurant", nur für den Chef, nur wenn außer dem angemeldeten Chef
// noch jemand dabei ist. Ein Tipp öffnet das Blatt "Abrechnung" der Person.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart' show RegisterKind;
import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/staff_settlement.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../login/session.dart';
import '../overview/overview_cards.dart' show OverviewCard;
import 'settlement_sheet.dart';

/// Die Abrechnungen aller Personen von heute, neu bei jeder Änderung an den
/// offenen Bestellungen, den Bons des Tages und am Kassentag.
final staffTodayProvider = FutureProvider.autoDispose<List<StaffSettlement>>((
  ref,
) {
  ref.watch(openOrdersProvider);
  ref.watch(todayReceiptsProvider);
  ref.watch(openDayStreamProvider);
  return ref.watch(settlementRepositoryProvider).today();
});

const double _chevronSize = 22;

/// Die Karte (`close-staff-card`), mit Abstand nach oben. Ohne Grund für sie
/// ist nichts da.
class StaffTodayCard extends ConsumerWidget {
  const StaffTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    final restaurant =
        ref.watch(settingsStreamProvider).value?.registerKind ==
        RegisterKind.restaurant;
    if (me == null || !me.isChef || !restaurant) return const SizedBox.shrink();
    final all = ref.watch(staffTodayProvider).value;
    if (all == null || !all.any((s) => s.staffId != me.id)) {
      return const SizedBox.shrink();
    }
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final head = text.bodySmall!.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: c.ink2,
    );
    return Padding(
      padding: const EdgeInsets.only(top: KassaTokens.spaceXxl),
      child: OverviewCard(
        key: const Key('close-staff-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      l.settlementStaffToday,
                      style: text.titleLarge,
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceMd),
                  Text(l.settlementTotal, style: head),
                  // Endet mit den Beträgen, nicht mit dem Pfeil dahinter.
                  const SizedBox(width: KassaTokens.spaceSm + _chevronSize),
                ],
              ),
            ),
            for (final s in all) _StaffRow(settlement: s),
          ],
        ),
      ),
    );
  }
}

/// Eine Person: Name und "Zusammen", mindestens 56 dp hoch.
class _StaffRow extends StatelessWidget {
  const _StaffRow({required this.settlement});

  final StaffSettlement settlement;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: Key('close-staff-${settlement.staffId}'),
      onTap: () => showSettlementSheet(
        context,
        staffId: settlement.staffId,
        staffName: settlement.staffName,
      ),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.smallActionHeight,
        ),
        padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceSm),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: c.line, width: KassaTokens.borderThin),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                nameIsolateIn(context, settlement.staffName),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge!.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Ltr(
              child: Text(
                formatEuro(settlement.totalCents),
                key: Key('close-staff-total-${settlement.staffId}'),
                textAlign: ltrAlign(context, TextAlign.end),
                style: text.bodyLarge!.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceSm),
            Icon(
              directionalIcon(
                context,
                ltr: LucideIcons.chevronRight,
                rtl: LucideIcons.chevronLeft,
              ),
              size: _chevronSize,
              color: c.ink2,
            ),
          ],
        ),
      ),
    );
  }
}
