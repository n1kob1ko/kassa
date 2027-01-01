// Lager, Ansicht "Bestand" (1.23.0): links die Waren, rechts die gewählte
// Ware mit Lieferung, Gezählt, Weggeworfen, Grenzen, Einheit, "Verwendet in"
// und Entfernen. Neue Ware: Name, dann Einheit.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/stock_repository.dart';
import '../../domain/catalog.dart';
import '../../domain/stock.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/menu_text.dart';
import '../../ui/outlined_danger_button.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../items/item_detail.dart' show FailedHint;
import '../items/name_entry.dart';
import '../login/session.dart';
import '../settings/register_kind_section.dart' show ChoiceTile;
import 'quantity_entry.dart';
import 'stock_texts.dart';
import 'stock_widgets.dart';

/// Was die rechte Spalte zeigt.
enum _Panel { detail, rename, newName, newUnit, entry }

/// Was im Zahlenfeld eingegeben wird.
enum StockEntry { delivery, count, waste, min, target, pack }

/// Die Ansicht "Bestand". [selectedId] ist die gewählte Ware (`null`: die
/// erste), [onSelect] wählt eine.
class StockTab extends ConsumerStatefulWidget {
  const StockTab({super.key, required this.selectedId, required this.onSelect});

  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  ConsumerState<StockTab> createState() => _StockTabState();
}

class _StockTabState extends ConsumerState<StockTab> {
  _Panel _panel = _Panel.detail;
  StockEntry _entry = StockEntry.delivery;
  String _newName = '';
  bool _failed = false;
  bool _busy = false;

  void _show(_Panel p) => setState(() {
    _panel = p;
    _failed = false;
  });

  StockRepository get _repo => ref.read(stockRepositoryProvider);

  /// Führt [step] aus; bei einem Fehler bleibt die Spalte mit dem Hinweis
  /// stehen. Ein zweiter Tipp während des Schritts tut nichts.
  Future<bool> _run(Future<void> Function() step) async {
    if (_busy) return false;
    _busy = true;
    try {
      await step();
      if (mounted) setState(() => _failed = false);
      return true;
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<void> _create(StockUnit unit) async {
    String? id;
    final ok = await _run(() async {
      id = await _repo.createItem(name: _newName, unit: unit);
    });
    if (!ok || !mounted) return;
    widget.onSelect(id!);
    _show(_Panel.detail);
  }

  Future<void> _saveEntry(StockLevel level, int milli) async {
    final l = L10n.of(context);
    final item = level.item;
    final staff = ref.read(sessionProvider);
    int? moveId;
    final ok = await _run(() async {
      switch (_entry) {
        case StockEntry.delivery:
          moveId = await _repo.book(
            item.id,
            StockMoveKind.delivery,
            milli,
            staff: staff,
          );
        case StockEntry.count:
          moveId = await _repo.book(
            item.id,
            StockMoveKind.count,
            milli,
            staff: staff,
          );
        case StockEntry.waste:
          moveId = await _repo.book(
            item.id,
            StockMoveKind.waste,
            milli,
            staff: staff,
          );
        case StockEntry.min:
          await _repo.setLimits(
            item.id,
            minMilli: milli,
            targetMilli: item.targetMilli,
            packMilli: item.packMilli,
          );
        case StockEntry.target:
          await _repo.setLimits(
            item.id,
            minMilli: item.minMilli,
            targetMilli: milli,
            packMilli: item.packMilli,
          );
        case StockEntry.pack:
          await _repo.setLimits(
            item.id,
            minMilli: item.minMilli,
            targetMilli: item.targetMilli,
            packMilli: milli,
          );
      }
    });
    if (!ok || !mounted) return;
    _show(_Panel.detail);
    final amount = stockAmount(context, milli, item.unit);
    final message = switch (_entry) {
      StockEntry.delivery => l.stockDeliveredToast(item.name, amount),
      StockEntry.count => l.stockCountedToast(item.name, amount),
      StockEntry.waste => l.stockWasteToast(item.name, amount),
      _ => null,
    };
    if (message == null) return;
    final repo = _repo;
    final id = moveId;
    showUndoToast(
      context,
      message: message,
      viewKey: const Key('stock-booked-toast'),
      onUndo: id == null
          ? null
          : () async {
              try {
                await repo.undoMove(id);
              } catch (_) {}
            },
    );
  }

  Future<void> _remove(StockLevel level) async {
    final l = L10n.of(context);
    List<RecipeLine>? removed;
    final ok = await _run(() async {
      removed = await _repo.archive(level.item.id);
    });
    if (!ok || !mounted) return;
    final repo = _repo;
    showUndoToast(
      context,
      message: l.stockRemoved(level.item.name),
      onUndo: () async {
        try {
          await repo.restore(level.item.id, recipes: removed ?? const []);
        } catch (_) {}
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final levels = ref.watch(stockLevelsProvider).value;
    if (levels == null) return ColoredBox(color: c.ground);
    final selected =
        levels.where((x) => x.item.id == widget.selectedId).firstOrNull ??
        levels.firstOrNull;

    final newButton = StockAddButton(
      key: const Key('stock-new'),
      label: l.stockNew,
      prominent: true,
      onTap: () => _show(_Panel.newName),
    );

    final list = levels.isEmpty
        ? StockEmpty(
            key: const Key('stock-empty'),
            title: l.stockEmptyTitle,
            body: l.stockEmptyBody,
          )
        : ListView.builder(
            key: const Key('stock-list'),
            itemCount: levels.length,
            itemBuilder: (context, i) {
              final level = levels[i];
              final amount = stockAmount(context, level.milli, level.item.unit);
              return StockRow(
                key: ValueKey('stock-row-${level.item.id}'),
                title: level.item.name,
                selected:
                    _panel == _Panel.detail &&
                    level.item.id == selected?.item.id,
                onTap: () {
                  widget.onSelect(level.item.id);
                  _show(_Panel.detail);
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StockStatusPill(status: level.status),
                    const SizedBox(width: KassaTokens.spaceXl),
                    Text(
                      amount,
                      style: Theme.of(context).textTheme.titleMedium!.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: level.milli <= 0 ? c.red : c.ink,
                      ),
                    ),
                  ],
                ),
              );
            },
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: StockCard(child: list)),
                const SizedBox(height: KassaTokens.spaceMd),
                newButton,
              ],
            ),
          ),
        ),
        StockSideColumn(
          child: KeyedSubtree(
            key: ValueKey(('stock-side', _panel, selected?.item.id)),
            child: _side(context, selected),
          ),
        ),
      ],
    );
  }

  Widget _side(BuildContext context, StockLevel? selected) {
    final l = L10n.of(context);
    switch (_panel) {
      case _Panel.newName:
        return NameEntry(
          title: l.stockNewTitle,
          saveLabel: l.stockNext,
          failed: _failed,
          onSave: (name) => setState(() {
            _newName = name;
            _panel = _Panel.newUnit;
          }),
          onCancel: () => _show(_Panel.detail),
        );
      case _Panel.newUnit:
        return _UnitChoice(
          name: _newName,
          failed: _failed,
          onChoose: _create,
          onCancel: () => _show(_Panel.detail),
        );
      case _Panel.rename:
        if (selected == null) return const SizedBox.shrink();
        return NameEntry(
          title: l.stockRename,
          initial: selected.item.name,
          saveLabel: l.itemsApply,
          failed: _failed,
          onSave: (name) async {
            if (await _run(() => _repo.rename(selected.item.id, name))) {
              _show(_Panel.detail);
            }
          },
          onCancel: () => _show(_Panel.detail),
        );
      case _Panel.entry:
        if (selected == null) return const SizedBox.shrink();
        final unit = selected.item.unit;
        return QuantityEntry(
          title: selected.item.name,
          label: switch (_entry) {
            StockEntry.delivery => l.stockEntryDelivery,
            StockEntry.count => l.stockEntryCount,
            StockEntry.waste => l.stockEntryWaste,
            StockEntry.min => l.stockMin,
            StockEntry.target => l.stockTarget,
            StockEntry.pack => l.stockPack,
          },
          help: switch (_entry) {
            StockEntry.min => l.stockMinHelp,
            StockEntry.target => l.stockTargetHelp,
            StockEntry.pack => l.stockPackHelp,
            StockEntry.count => l.stockCountHelp(
              stockAmount(context, selected.milli, unit),
            ),
            _ => null,
          },
          symbol: stockEntrySymbol(l, unit, recipe: false),
          thousandths: false,
          allowZero: switch (_entry) {
            StockEntry.delivery || StockEntry.waste => false,
            _ => true,
          },
          failed: _failed,
          onSave: (milli) => _saveEntry(selected, milli),
          onCancel: () => _show(_Panel.detail),
        );
      case _Panel.detail:
        if (selected == null) return const SizedBox.shrink();
        return _Detail(
          level: selected,
          failed: _failed,
          onRename: () => _show(_Panel.rename),
          onEntry: (e) => setState(() {
            _entry = e;
            _panel = _Panel.entry;
            _failed = false;
          }),
          onUnit: (u) => _run(() => _repo.setUnit(selected.item.id, u)),
          onRemove: () => _remove(selected),
        );
    }
  }
}

/// Die Einheit einer neuen Ware als drei große Tasten.
class _UnitChoice extends StatelessWidget {
  const _UnitChoice({
    required this.name,
    required this.failed,
    required this.onChoose,
    required this.onCancel,
  });

  final String name;
  final bool failed;
  final ValueChanged<StockUnit> onChoose;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final c = KassaColors.of(context);
    return Column(
      key: const Key('stock-unit-choice'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            children: [
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.headlineMedium,
              ),
              const SizedBox(height: KassaTokens.spaceMd),
              Text(
                l.stockUnitQuestion,
                style: text.bodyMedium!.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.ink2,
                ),
              ),
              const SizedBox(height: KassaTokens.spaceXl),
              for (final (unit, icon, help) in [
                (StockUnit.piece, LucideIcons.package, l.stockUnitPieceHelp),
                (StockUnit.kg, LucideIcons.weight, l.stockUnitKgHelp),
                (StockUnit.liter, LucideIcons.droplet, l.stockUnitLiterHelp),
              ]) ...[
                KeyedSubtree(
                  key: Key('stock-unit-${unit.name}'),
                  child: ChoiceTile(
                    icon: icon,
                    title: stockUnitName(l, unit),
                    help: help,
                    selected: false,
                    onTap: () => onChoose(unit),
                  ),
                ),
                const SizedBox(height: KassaTokens.spaceLg),
              ],
            ],
          ),
        ),
        if (failed) const FailedHint(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: PrimaryButton(
            key: const Key('cancel-unit'),
            label: l.kassaCancel,
            filled: false,
            height: KassaTokens.secondaryActionHeight,
            onPressed: onCancel,
          ),
        ),
      ],
    );
  }
}

/// Die gewählte Ware.
class _Detail extends ConsumerWidget {
  const _Detail({
    required this.level,
    required this.failed,
    required this.onRename,
    required this.onEntry,
    required this.onUnit,
    required this.onRemove,
  });

  final StockLevel level;
  final bool failed;
  final VoidCallback onRename;
  final ValueChanged<StockEntry> onEntry;
  final ValueChanged<StockUnit> onUnit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final item = level.item;
    final unit = item.unit;
    String? amount(int? milli) =>
        milli == null ? null : stockAmount(context, milli, unit);

    Widget limitRow(StockEntry e, String title, int? milli) => Pressable(
      key: Key('stock-limit-${e.name}'),
      onTap: () => onEntry(e),
      semanticLabel: title,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceMd),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: text.bodyLarge!.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              amount(milli) ?? l.stockNotSet,
              style: text.bodyLarge!.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: milli == null ? c.ink2 : c.ink,
              ),
            ),
            const SizedBox(width: KassaTokens.spaceSm),
            Icon(LucideIcons.chevronRight, size: 20, color: c.ink2),
          ],
        ),
      ),
    );

    final usages = _usages(
      ref.watch(stockRecipesProvider).value ?? const [],
      ref.watch(catalogStreamProvider).value,
      ref.watch(menuTextProvider),
      item.id,
    );

    return Column(
      key: const Key('stock-detail'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Pressable(
                key: const Key('stock-rename'),
                onTap: onRename,
                semanticLabel: l.stockRename,
                minTapSize: const Size(0, KassaTokens.minTap),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.headlineMedium,
                      ),
                    ),
                    Icon(LucideIcons.pencil, size: 20, color: c.ink2),
                  ],
                ),
              ),
              const SizedBox(height: KassaTokens.spaceMd),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        stockAmount(context, level.milli, unit),
                        key: const Key('stock-detail-amount'),
                        style: text.headlineLarge!.copyWith(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: level.milli <= 0 ? c.red : c.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceXl),
                  StockStatusPill(status: level.status),
                ],
              ),
              if (level.onShoppingList && level.buyMilli != null) ...[
                const SizedBox(height: KassaTokens.spaceXs),
                Text(
                  l.stockShoppingBuy(buyText(context, level)),
                  style: text.bodyMedium!.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.warnInk,
                  ),
                ),
              ],
              const SizedBox(height: KassaTokens.spaceXxl),
              PrimaryButton(
                key: const Key('stock-delivery'),
                label: l.stockDelivery,
                icon: LucideIcons.truck,
                onPressed: () => onEntry(StockEntry.delivery),
              ),
              const SizedBox(height: KassaTokens.spaceMd),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      key: const Key('stock-count'),
                      label: l.stockCounted,
                      filled: false,
                      height: KassaTokens.smallActionHeight,
                      onPressed: () => onEntry(StockEntry.count),
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceMd),
                  Expanded(
                    child: PrimaryButton(
                      key: const Key('stock-waste'),
                      label: l.stockWaste,
                      filled: false,
                      height: KassaTokens.smallActionHeight,
                      onPressed: () => onEntry(StockEntry.waste),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: KassaTokens.spaceXl),
              limitRow(StockEntry.min, l.stockMin, item.minMilli),
              limitRow(StockEntry.target, l.stockTarget, item.targetMilli),
              limitRow(StockEntry.pack, l.stockPack, item.packMilli),
              const SizedBox(height: KassaTokens.spaceXl),
              Text(
                l.stockUnitTitle,
                style: text.bodyMedium!.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.ink2,
                ),
              ),
              const SizedBox(height: KassaTokens.spaceSm),
              Opacity(
                opacity: level.hasMoves ? KassaTokens.disabledOpacity : 1,
                child: IgnorePointer(
                  ignoring: level.hasMoves,
                  child: Segmented<StockUnit>(
                    expand: true,
                    segments: [
                      for (final u in StockUnit.values)
                        (u, stockUnitName(l, u)),
                    ],
                    selected: unit,
                    keyFor: (u) => Key('stock-unit-segment-${u.name}'),
                    onSelected: (u) {
                      if (u != unit) onUnit(u);
                    },
                  ),
                ),
              ),
              if (level.hasMoves) ...[
                const SizedBox(height: KassaTokens.spaceXs),
                Text(
                  l.stockUnitLocked,
                  style: text.bodySmall!.copyWith(fontSize: 13, color: c.ink2),
                ),
              ],
              const SizedBox(height: KassaTokens.spaceXxl),
              Text(
                l.stockUsedIn,
                style: text.bodyMedium!.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.ink2,
                ),
              ),
              const SizedBox(height: KassaTokens.spaceSm),
              if (usages.isEmpty)
                Text(
                  l.stockUsedNowhere,
                  key: const Key('stock-used-nowhere'),
                  style: text.bodyMedium!.copyWith(fontSize: 15, color: c.ink2),
                )
              else
                for (final u in usages)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            u.name,
                            style: text.bodyMedium!.copyWith(fontSize: 15),
                          ),
                        ),
                        Text(
                          recipeAmount(context, u.amountMilli, unit),
                          style: text.bodyMedium!.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: KassaTokens.spaceHuge),
              OutlinedDangerButton(
                key: const Key('stock-remove'),
                label: l.stockRemove,
                onPressed: onRemove,
              ),
            ],
          ),
        ),
        if (failed) const FailedHint(),
      ],
    );
  }
}

/// Wo die Ware [stockId] im Rezept steht: Artikel und Optionen mit Menge.
List<({String name, int amountMilli})> _usages(
  List<RecipeLine> recipes,
  Catalog? catalog,
  String Function(String) menuText,
  String stockId,
) {
  if (catalog == null) return const [];
  final items = {for (final i in catalog.items) i.id: i};
  final options = <String, String>{};
  for (final t in catalog.templates) {
    for (final g in t.groups) {
      for (final o in g.options) {
        options[o.id] = '${menuText(g.name)}: ${menuText(o.name)}';
      }
    }
  }
  return [
    for (final r in recipes)
      if (r.stockItemId == stockId)
        if (switch (r.owner) {
              RecipeOwner.item =>
                items[r.ownerId] == null
                    ? null
                    : menuText(items[r.ownerId]!.name),
              RecipeOwner.option => options[r.ownerId],
            }
            case final name?)
          (name: name, amountMilli: r.amountMilli),
  ];
}
