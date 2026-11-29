// "Tisch wechseln" in der Bestellung (Spec 5.8): die freien Tische als
// Kacheln, als Blatt in der rechten Spalte.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/order_repository.dart' show OrderSummary;
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../kassa/cash_sheet.dart' show PayColumnFrame;
import '../kassa/more_sheet.dart' show SheetHeader;

/// Spalten der Kacheln im Blatt (die Spalte ist 392 dp breit).
const _columns = 3;

/// Das Blatt "Tisch wechseln" (`move-table-sheet`): je freiem Tisch (1 bis
/// `tableCount`, ohne offene Bestellung) eine Kachel `move-table-<n>`; ein
/// Tipp ruft [onChoose] mit der Nummer. Der Tisch der Bestellung selbst ist
/// besetzt und fehlt darum. Ist kein Tisch frei: "Kein Tisch ist frei."
/// Solange [busy] (die Bestellung wird verschoben), nimmt das Blatt keinen
/// Tipp. "Zurück" (`move-table-back`, [onBack]) führt zu "Mehr".
class MoveTableSheet extends ConsumerWidget {
  const MoveTableSheet({
    super.key,
    required this.onChoose,
    required this.onBack,
    this.busy = false,
  });

  final ValueChanged<int> onChoose;
  final VoidCallback onBack;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final settings =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final open = ref.watch(openOrdersProvider).value ?? const <OrderSummary>[];
    final taken = {
      for (final o in open)
        if (o.kind == OrderKind.table) o.number,
    };
    final free = [
      for (var n = 1; n <= settings.tableCount; n++)
        if (!taken.contains(n)) n,
    ];
    return PayColumnFrame(
      child: Column(
        key: const Key('move-table-sheet'),
        children: [
          SheetHeader(
            title: l.orderMoveTable,
            backKey: const Key('move-table-back'),
            onBack: onBack,
          ),
          Expanded(
            child: AbsorbPointer(
              absorbing: busy,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                child: free.isEmpty
                    ? Text(
                        l.orderMoveNoFreeTable,
                        key: const Key('move-table-none'),
                        style: text.bodyLarge!.copyWith(
                          fontWeight: FontWeight.w600,
                          color: c.ink2,
                        ),
                      )
                    : _Grid(
                        children: [
                          for (final n in free)
                            _TableTile(
                              key: Key('move-table-$n'),
                              name: l.tablesTable(n),
                              onTap: () => onChoose(n),
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// [children] in Reihen zu [_columns], gleich breit; jede Reihe so hoch
/// wie ihre höchste Kachel.
class _Grid extends StatelessWidget {
  const _Grid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const gap = KassaTokens.gridGap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < children.length; start += _columns) ...[
          if (start > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _columns; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    child: start + i < children.length
                        ? children[start + i]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Ein freier Tisch, gezeichnet wie die freie Kachel der Übersicht: nur der
/// Name, mit Rand.
class _TableTile extends StatelessWidget {
  const _TableTile({super.key, required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.moveTableTileHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceMd,
          vertical: KassaTokens.spaceMd,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(color: c.line, width: KassaTokens.borderButton),
        ),
        child: Text(
          name,
          textAlign: TextAlign.center,
          style: text.titleMedium!.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
