// Der Filter "Alle" / "Meine" über den Tischen (Stufe 4a, Spec 5.1). Er steht
// nur da, wenn offene Bestellungen von mindestens zwei Personen da sind. Bei
// "Meine" sind fremde besetzte Tische und fremde Bestellungen an der Theke
// abgeblendet; öffnen lassen sie sich wie sonst ([mayOpenOrder] entscheidet).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/order_repository.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../login/session.dart';

enum TablesFilter { all, mine }

/// Die Wahl; sie gilt, bis sich eine andere Person anmeldet, dann steht wieder
/// "Alle". Ein Abmelden allein setzt nichts zurück.
final tablesFilterProvider = NotifierProvider<TablesFilterController, TablesFilter>(
  TablesFilterController.new,
);

class TablesFilterController extends Notifier<TablesFilter> {
  // Die Person, zu der die Wahl gehört, und die Wahl selbst; beide bleiben
  // über ein Abmelden hinweg stehen.
  String? _personId;
  TablesFilter _choice = TablesFilter.all;

  @override
  TablesFilter build() {
    final id = ref.watch(sessionProvider.select((s) => s?.id));
    // Nur eine andere Person setzt die Wahl zurück, kein Abmelden.
    if (id != null && id != _personId) {
      _personId = id;
      _choice = TablesFilter.all;
    }
    return _choice;
  }

  void select(TablesFilter filter) => state = _choice = filter;
}

/// Ob der Filter da ist: offene Bestellungen von mindestens zwei Personen.
bool hasTablesFilter(Iterable<OrderSummary> open) =>
    open.map((o) => o.ownerId).toSet().length >= 2;

/// Ob [order] bei dieser Wahl abgeblendet ist: nur bei "Meine" und nur, wenn
/// sie einer anderen Person als [meId] gehört.
bool dimmedByFilter(TablesFilter filter, String? meId, OrderSummary? order) =>
    filter == TablesFilter.mine &&
    meId != null &&
    order != null &&
    order.ownerId != meId;

/// Deckkraft einer abgeblendeten Kachel (wie eine ausgeschaltete Taste).
const double tablesFilterDimOpacity = 0.4;

/// Blendet [child] ab, wenn [dimmed]; die Tippfläche bleibt.
class FilterDim extends StatelessWidget {
  const FilterDim({super.key, required this.dimmed, required this.child});

  final bool dimmed;
  final Widget child;

  @override
  Widget build(BuildContext context) => dimmed
      ? Opacity(opacity: tablesFilterDimOpacity, child: child)
      : child;
}

/// Die zwei Tasten (`tables-filter` mit `tables-filter-all` und
/// `tables-filter-mine`), so hoch wie die Tasten der Räume.
class TablesFilterButtons extends StatelessWidget {
  const TablesFilterButtons({
    super.key,
    required this.value,
    required this.onSelect,
  });

  final TablesFilter value;
  final ValueChanged<TablesFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FilterButton(
          key: const Key('tables-filter-all'),
          label: l.tablesFilterAll,
          selected: value == TablesFilter.all,
          onTap: () => onSelect(TablesFilter.all),
        ),
        const SizedBox(width: KassaTokens.gridGap),
        _FilterButton(
          key: const Key('tables-filter-mine'),
          label: l.tablesFilterMine,
          selected: value == TablesFilter.mine,
          onTap: () => onSelect(TablesFilter.mine),
        ),
      ],
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: KassaTokens.roomTabHeight),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: KassaTokens.borderThin,
          ),
        ),
        child: Text(
          label,
          style: text.titleMedium!.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.2,
            color: selected ? c.onAccent : c.ink,
          ),
        ),
      ),
    );
  }
}
