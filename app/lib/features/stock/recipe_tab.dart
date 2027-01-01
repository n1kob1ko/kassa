// Lager, Ansicht "Rezepte" (1.23.0): links die Kategorien und "Auswahl",
// in der Mitte Artikel oder Optionen, rechts das Rezept mit seinen Zutaten.
// "Zählt sich selbst" für Getränke, auch für eine ganze Kategorie.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/stock_repository.dart';
import '../../domain/catalog.dart';
import '../../domain/stock.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../items/item_detail.dart' show FailedHint;
import '../items/name_entry.dart';
import '../kassa/category_rail.dart';
import '../settings/register_kind_section.dart' show ChoiceTile;
import 'quantity_entry.dart';
import 'stock_texts.dart';
import 'stock_widgets.dart';

/// Kennung des Eintrags "Auswahl" in der Leiste.
const _optionsId = '__options';

enum _Panel { editor, pick, amount, newName, newUnit }

/// Ein Artikel oder eine Option, deren Rezept offen ist.
typedef _Owner = ({RecipeOwner kind, String id, String name});

class RecipeTab extends ConsumerStatefulWidget {
  const RecipeTab({super.key});

  @override
  ConsumerState<RecipeTab> createState() => _RecipeTabState();
}

class _RecipeTabState extends ConsumerState<RecipeTab> {
  String? _railId;
  String? _ownerId;
  _Panel _panel = _Panel.editor;
  String? _stockId;
  String _newName = '';
  bool _failed = false;
  bool _busy = false;

  StockRepository get _repo => ref.read(stockRepositoryProvider);

  void _show(_Panel p) => setState(() {
    _panel = p;
    _failed = false;
  });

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

  Future<void> _countSelf(List<Item> items) async {
    final l = L10n.of(context);
    var made = 0;
    final ok = await _run(() async {
      made = (await _repo.countSelf([
        for (final i in items) (id: i.id, name: i.name),
      ])).length;
    });
    if (!ok || !mounted || made == 0) return;
    showUndoToast(
      context,
      message: l.stockCountSelfDone(made),
      viewKey: const Key('count-self-toast'),
      liveRegion: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final menuText = ref.watch(menuTextProvider);
    final catalog = ref.watch(catalogStreamProvider).value;
    final recipes = ref.watch(stockRecipesProvider).value ?? const [];
    final levels = ref.watch(stockLevelsProvider).value ?? const [];
    if (catalog == null) return ColoredBox(color: c.ground);

    final options = [
      for (final t in catalog.templates)
        for (final g in t.groups)
          for (final o in g.options) (group: g, option: o),
    ];
    // Eine Option kann in mehreren Vorlagen stehen: einmal zeigen.
    final seen = <String>{};
    final uniqueOptions = [
      for (final o in options)
        if (seen.add(o.option.id)) o,
    ];

    final entries = [
      for (final k in catalog.categories)
        CategoryEntry(
          id: k.id,
          name: k.name,
          count: catalog.items.where((i) => i.categoryId == k.id).length,
        ),
      if (uniqueOptions.isNotEmpty)
        CategoryEntry(
          id: _optionsId,
          name: l.stockRecipeOptions,
          count: uniqueOptions.length,
        ),
    ];
    final railId =
        entries.where((e) => e.id == _railId).firstOrNull?.id ??
        entries.firstOrNull?.id;
    final showOptions = railId == _optionsId;

    List<RecipeLine> recipeOf(RecipeOwner kind, String id) => [
      for (final r in recipes)
        if (r.owner == kind && r.ownerId == id) r,
    ];
    final stockById = {for (final s in levels) s.item.id: s.item};
    String summary(List<RecipeLine> lines) => lines.isEmpty
        ? l.stockRecipeNone
        : [
            for (final r in lines)
              if (stockById[r.stockItemId] case final s?)
                '${s.name} ${recipeAmount(context, r.amountMilli, s.unit)}',
          ].join(' · ');

    final owners = <_Owner>[
      if (showOptions)
        for (final o in uniqueOptions)
          (
            kind: RecipeOwner.option,
            id: o.option.id,
            name: '${menuText(o.group.name)}: ${menuText(o.option.name)}',
          )
      else
        for (final i in catalog.items)
          if (i.categoryId == railId)
            (kind: RecipeOwner.item, id: i.id, name: menuText(i.name)),
    ];
    final owner =
        owners.where((o) => o.id == _ownerId).firstOrNull ?? owners.firstOrNull;
    final categoryItems = [
      for (final i in catalog.items)
        if (!showOptions && i.categoryId == railId) i,
    ];
    final withoutRecipe = [
      for (final i in categoryItems)
        if (recipeOf(RecipeOwner.item, i.id).isEmpty) i,
    ];

    final middle = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: StockCard(
              child: owners.isEmpty
                  ? StockEmpty(
                      title: l.stockRecipeNothing,
                      body: l.stockRecipeNothingBody,
                    )
                  : ListView.builder(
                      key: const Key('recipe-owner-list'),
                      itemCount: owners.length,
                      itemBuilder: (context, i) {
                        final o = owners[i];
                        final lines = recipeOf(o.kind, o.id);
                        return StockRow(
                          key: ValueKey('recipe-owner-${o.id}'),
                          title: o.name,
                          subtitle: summary(lines),
                          selected: o.id == owner?.id,
                          onTap: () => setState(() {
                            _ownerId = o.id;
                            _panel = _Panel.editor;
                            _failed = false;
                          }),
                          trailing: lines.isEmpty
                              ? null
                              : Icon(
                                  LucideIcons.chefHat,
                                  size: 20,
                                  color: c.accentInk,
                                ),
                        );
                      },
                    ),
            ),
          ),
          if (!showOptions && withoutRecipe.isNotEmpty) ...[
            const SizedBox(height: KassaTokens.spaceMd),
            StockAddButton(
              key: const Key('count-self-category'),
              label: l.stockCountSelfCategory(withoutRecipe.length),
              icon: LucideIcons.glassWater,
              onTap: () => _countSelf(withoutRecipe),
            ),
          ],
        ],
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CategoryRail(
          entries: entries,
          selectedId: railId,
          onSelected: (id) => setState(() {
            _railId = id;
            _ownerId = null;
            _panel = _Panel.editor;
            _failed = false;
          }),
        ),
        Expanded(child: middle),
        StockSideColumn(
          child: owner == null
              ? const SizedBox.shrink()
              : KeyedSubtree(
                  key: ValueKey(('recipe-side', owner.id, _panel, _stockId)),
                  child: _side(
                    context,
                    owner,
                    recipeOf(owner.kind, owner.id),
                    levels,
                    catalog,
                    text,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _side(
    BuildContext context,
    _Owner owner,
    List<RecipeLine> lines,
    List<StockLevel> levels,
    Catalog catalog,
    TextTheme text,
  ) {
    final l = L10n.of(context);
    final c = KassaColors.of(context);
    final stockById = {for (final s in levels) s.item.id: s.item};
    switch (_panel) {
      case _Panel.amount:
        final stock = stockById[_stockId];
        if (stock == null) return const SizedBox.shrink();
        return QuantityEntry(
          title: stock.name,
          label: l.stockEntryRecipe(owner.name),
          symbol: stockEntrySymbol(l, stock.unit, recipe: true),
          thousandths: stock.unit.recipeInThousandths,
          failed: _failed,
          // Beide Eingaben liefern Tausendstel der Einheit (120 g = 120,
          // 0,5 Stk. = 500).
          onSave: (milli) async {
            if (await _run(
              () => _repo.setRecipe(owner.kind, owner.id, stock.id, milli),
            )) {
              _show(_Panel.editor);
            }
          },
          onCancel: () => _show(_Panel.editor),
        );
      case _Panel.newName:
        return NameEntry(
          title: l.stockNewTitle,
          saveLabel: l.stockNext,
          failed: _failed,
          onSave: (name) => setState(() {
            _newName = name;
            _panel = _Panel.newUnit;
          }),
          onCancel: () => _show(_Panel.pick),
        );
      case _Panel.newUnit:
        return Column(
          key: const Key('recipe-new-unit'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                children: [
                  Text(_newName, style: text.headlineMedium),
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
                    (
                      StockUnit.piece,
                      LucideIcons.package,
                      l.stockUnitPieceHelp,
                    ),
                    (StockUnit.kg, LucideIcons.weight, l.stockUnitKgHelp),
                    (
                      StockUnit.liter,
                      LucideIcons.droplet,
                      l.stockUnitLiterHelp,
                    ),
                  ]) ...[
                    KeyedSubtree(
                      key: Key('stock-unit-${unit.name}'),
                      child: ChoiceTile(
                        icon: icon,
                        title: stockUnitName(l, unit),
                        help: help,
                        selected: false,
                        onTap: () async {
                          String? id;
                          if (await _run(() async {
                            id = await _repo.createItem(
                              name: _newName,
                              unit: unit,
                            );
                          })) {
                            setState(() {
                              _stockId = id;
                              _panel = _Panel.amount;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: KassaTokens.spaceLg),
                  ],
                ],
              ),
            ),
            if (_failed) const FailedHint(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: PrimaryButton(
                label: l.kassaCancel,
                filled: false,
                height: KassaTokens.secondaryActionHeight,
                onPressed: () => _show(_Panel.pick),
              ),
            ),
          ],
        );
      case _Panel.pick:
        final used = {for (final r in lines) r.stockItemId};
        final free = [
          for (final s in levels)
            if (!used.contains(s.item.id)) s.item,
        ];
        return Column(
          key: const Key('recipe-pick'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(l.stockPickTitle, style: text.headlineMedium),
            ),
            Expanded(
              child: free.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        levels.isEmpty ? l.stockEmptyBody : l.stockPickEmpty,
                        style: text.bodyMedium!.copyWith(
                          fontSize: 15,
                          color: c.ink2,
                        ),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final s in free)
                          StockRow(
                            key: ValueKey('recipe-pick-${s.id}'),
                            title: s.name,
                            subtitle: stockUnitName(l, s.unit),
                            onTap: () => setState(() {
                              _stockId = s.id;
                              _panel = _Panel.amount;
                              _failed = false;
                            }),
                          ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StockAddButton(
                    key: const Key('recipe-new-stock'),
                    label: l.stockNew,
                    prominent: true,
                    onTap: () => _show(_Panel.newName),
                  ),
                  const SizedBox(height: KassaTokens.spaceMd),
                  PrimaryButton(
                    key: const Key('cancel-pick'),
                    label: l.kassaCancel,
                    filled: false,
                    height: KassaTokens.secondaryActionHeight,
                    onPressed: () => _show(_Panel.editor),
                  ),
                ],
              ),
            ),
          ],
        );
      case _Panel.editor:
        final item = owner.kind == RecipeOwner.item
            ? catalog.items.where((i) => i.id == owner.id).firstOrNull
            : null;
        return Column(
          key: const Key('recipe-editor'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  Text(
                    owner.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.headlineMedium,
                  ),
                  const SizedBox(height: KassaTokens.spaceXs),
                  Text(
                    owner.kind == RecipeOwner.item
                        ? l.stockRecipeItemHint
                        : l.stockRecipeOptionHint,
                    style: text.bodyMedium!.copyWith(
                      fontSize: 15,
                      color: c.ink2,
                    ),
                  ),
                  const SizedBox(height: KassaTokens.spaceXl),
                  for (final r in lines)
                    if (stockById[r.stockItemId] case final s?)
                      _IngredientRow(
                        key: ValueKey('ingredient-${s.id}'),
                        name: s.name,
                        amount: recipeAmount(context, r.amountMilli, s.unit),
                        onTap: () => setState(() {
                          _stockId = s.id;
                          _panel = _Panel.amount;
                          _failed = false;
                        }),
                        onRemove: () => _removeIngredient(owner, r, s.name),
                      ),
                  const SizedBox(height: KassaTokens.spaceXl),
                  StockAddButton(
                    key: const Key('recipe-add'),
                    label: l.stockAddIngredient,
                    prominent: true,
                    onTap: () => _show(_Panel.pick),
                  ),
                  if (lines.isEmpty && item != null) ...[
                    const SizedBox(height: KassaTokens.spaceXxl),
                    PrimaryButton(
                      key: const Key('count-self'),
                      label: l.stockCountSelf,
                      icon: LucideIcons.glassWater,
                      filled: false,
                      onPressed: () => _countSelf([item]),
                    ),
                    const SizedBox(height: KassaTokens.spaceSm),
                    Text(
                      l.stockCountSelfHelp,
                      style: text.bodySmall!.copyWith(
                        fontSize: 14,
                        color: c.ink2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_failed) const FailedHint(),
          ],
        );
    }
  }

  Future<void> _removeIngredient(
    _Owner owner,
    RecipeLine line,
    String name,
  ) async {
    final l = L10n.of(context);
    if (!await _run(
      () => _repo.setRecipe(owner.kind, owner.id, line.stockItemId, 0),
    )) {
      return;
    }
    if (!mounted) return;
    final repo = _repo;
    showUndoToast(
      context,
      message: l.stockIngredientRemoved(name),
      onUndo: () async {
        try {
          await repo.setRecipe(
            line.owner,
            line.ownerId,
            line.stockItemId,
            line.amountMilli,
          );
        } catch (_) {}
      },
    );
  }
}

/// Eine Zutat: Name, Menge (antippen ändert sie) und Entfernen.
class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    super.key,
    required this.name,
    required this.amount,
    required this.onTap,
    required this.onRemove,
  });

  final String name;
  final String amount;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: onTap,
              semanticLabel: '$name, $amount',
              minTapSize: const Size(0, KassaTokens.minTap),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyLarge!.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: KassaTokens.spaceMd),
                    Text(
                      amount,
                      style: text.bodyLarge!.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Pressable(
            onTap: onRemove,
            semanticLabel: l.stockIngredientRemove(name),
            minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
            child: SizedBox(
              width: KassaTokens.minTap,
              height: KassaTokens.minTap,
              child: Icon(LucideIcons.x, size: 22, color: c.ink2),
            ),
          ),
        ],
      ),
    );
  }
}
