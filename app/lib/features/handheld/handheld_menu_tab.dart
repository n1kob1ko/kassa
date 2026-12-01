// Stufe 4b-1 (Spec 5.3): der Reiter "Karte" am Handgerät. Kategorien als
// Tasten zum Wischen, darunter die Artikel in zwei Spalten (bei großer
// Schrift in einer) mit den Kacheln der Kassa (kompakt, ohne Foto):
// Name, Preis, die Menge unter "Neu" und "Ausverkauft" wie an der Kassa.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../kassa/item_tile.dart';

const _favorites = 'favorites';

/// Die Karte: Kategorien (`hh-categories`, je `hh-cat-<id>`) und die
/// Artikel (`hh-menu-grid`, je `hh-item-<id>`). [quantities] ist die Menge
/// je Artikel unter "Neu"; [soldOut] die ausverkauften Artikel (gesperrt).
/// Ein Tipp ruft [onItem].
class HandheldMenuTab extends ConsumerStatefulWidget {
  const HandheldMenuTab({
    super.key,
    required this.catalog,
    required this.soldOut,
    required this.quantities,
    required this.onItem,
  });

  final Catalog catalog;
  final Set<String> soldOut;
  final Map<String, int> quantities;
  final ValueChanged<Item> onItem;

  @override
  ConsumerState<HandheldMenuTab> createState() => _HandheldMenuTabState();
}

class _HandheldMenuTabState extends ConsumerState<HandheldMenuTab> {
  String? _category;
  final _grid = ScrollController();

  @override
  void dispose() {
    _grid.dispose();
    super.dispose();
  }

  void _select(String id) {
    if (id == _category) return;
    setState(() => _category = id);
    if (_grid.hasClients) _grid.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final catalog = widget.catalog;
    // Wie an der Kassa: "Favoriten" zuerst, wenn es welche gibt.
    final favorites = [
      for (final i in catalog.items)
        if (i.favorite) i,
    ];
    final entries = <(String, String)>[
      if (favorites.isNotEmpty) (_favorites, l.kassaFavorites),
      for (final k in catalog.categories) (k.id, menuText(k.name)),
    ];
    final selected = entries.any((e) => e.$1 == _category)
        ? _category
        : (entries.isEmpty ? null : entries.first.$1);
    final items = selected == _favorites
        ? favorites
        : [
            for (final i in catalog.items)
              if (i.categoryId == selected) i,
          ];
    final scaler = MediaQuery.textScalerOf(context);
    final columns = scaler.scale(1) >= KassaTokens.handheldItemOneColumnFrom
        ? 1
        : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          key: const Key('hh-categories'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            KassaTokens.spaceXl,
            KassaTokens.spaceMd,
            KassaTokens.spaceXl,
            KassaTokens.spaceXs,
          ),
          child: Row(
            children: [
              for (final (i, (id, name)) in entries.indexed) ...[
                if (i > 0) const SizedBox(width: KassaTokens.spaceMd),
                _CategoryButton(
                  key: Key('hh-cat-$id'),
                  name: name,
                  selected: id == selected,
                  onTap: () => _select(id),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            key: const Key('hh-menu-grid'),
            controller: _grid,
            padding: const EdgeInsets.fromLTRB(
              KassaTokens.spaceXl,
              KassaTokens.spaceLg,
              KassaTokens.spaceXl,
              KassaTokens.spaceXxl,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: KassaTokens.gridGap,
              crossAxisSpacing: KassaTokens.gridGap,
              // Die Kachel wächst mit der Schrift.
              mainAxisExtent: scaler.scale(KassaTokens.handheldItemHeight),
            ),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final item = items[i];
              return ItemTile(
                key: Key('hh-item-${item.id}'),
                item: item,
                quantity: widget.quantities[item.id] ?? 0,
                showImage: false,
                soldOut: widget.soldOut.contains(item.id),
                onTap: () => widget.onItem(item),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Eine Kategorie als Taste, die gewählte gefüllt (wie die Räume an den
/// Tischen).
class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: name,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceMd,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: KassaTokens.borderThin,
          ),
        ),
        child: Text(
          name,
          maxLines: 1,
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
