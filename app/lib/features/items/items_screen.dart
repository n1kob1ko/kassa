import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../devices/printer.dart' show PrintProblem;
import '../../domain/allergen.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/menu_text.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/tokens.dart';
import '../kassa/category_rail.dart';
import 'allergen_print.dart';
import 'item_detail.dart';
import 'item_row.dart';

/// Die Breite von [text] in einer Zeile bei der gewählten Schriftgröße.
double _textWidth(BuildContext context, String text, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Der Bereich Artikel (nur Chef): Kategorien links, die Artikel der Kategorie
/// in der Mitte, der gewählte Artikel rechts in der festen Spalte. Jede
/// Änderung wird sofort geschrieben, die Ansicht folgt dem Katalog. Namen,
/// Fotos und neue Artikel gibt es hier nicht.
class ItemsScreen extends ConsumerStatefulWidget {
  const ItemsScreen({super.key});

  @override
  ConsumerState<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends ConsumerState<ItemsScreen> {
  String? _categoryId;
  String? _itemId;
  bool _editingPrice = false;
  bool _failed = false;

  /// Warum die Allergenliste nicht gedruckt wurde (`null`: kein Problem).
  PrintProblem? _printProblem;

  void _selectCategory(String id) => setState(() {
    _categoryId = id;
    _itemId = null;
    _editingPrice = false;
    _failed = false;
  });

  void _selectItem(String id) => setState(() {
    _itemId = id;
    _editingPrice = false;
    _failed = false;
  });

  /// Schreibt die Änderung. Bei einem Fehler bleibt der alte Wert stehen und
  /// die Detailspalte zeigt den Hinweis. Antwort: ob es geklappt hat.
  Future<bool> _update(
    String id, {
    int? priceCents,
    bool? inSale,
    bool? favorite,
    int? depositCents,
    Set<ItemTag>? tags,
  }) async {
    try {
      await ref
          .read(catalogRepositoryProvider)
          .updateItem(
            id,
            priceCents: priceCents,
            inSale: inSale,
            favorite: favorite,
            depositCents: depositCents,
            tags: tags,
          );
      if (mounted) setState(() => _failed = false);
      return true;
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final catalog = ref.watch(catalogStreamProvider).value;
    if (catalog == null) return ColoredBox(color: c.ground);

    final entries = [
      for (final k in catalog.categories)
        CategoryEntry(
          id: k.id,
          name: k.name,
          count: catalog.items.where((i) => i.categoryId == k.id).length,
        ),
    ];
    final category =
        catalog.categories.where((k) => k.id == _categoryId).firstOrNull ??
        catalog.categories.firstOrNull;
    final items = [
      for (final i in catalog.items)
        if (i.categoryId == category?.id) i,
    ];
    final selected =
        items.where((i) => i.id == _itemId).firstOrNull ?? items.firstOrNull;
    final categoryName = category == null ? '' : menuText(category.name);

    final radius = BorderRadius.circular(KassaTokens.radiusCard);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CategoryRail(
          entries: entries,
          selectedId: category?.id,
          onSelected: _selectCategory,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, box) {
                    final title = Text(
                      l.itemsTitle,
                      style: text.headlineMedium,
                    );
                    final label = Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        l.kassaCategoryLabel(
                          categoryName,
                          l.kassaItemCount(items.length),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge!.copyWith(
                          fontWeight: FontWeight.w600,
                          color: c.ink2,
                        ),
                      ),
                    );
                    final button = AllergenPrintButton(
                      onProblem: (p) {
                        if (mounted) setState(() => _printProblem = p);
                      },
                    );
                    Widget head(Widget? trailing) => SizedBox(
                      height: KassaTokens.receiptHeaderHeight,
                      child: Row(
                        children: [
                          title,
                          const SizedBox(width: KassaTokens.spaceLg),
                          Expanded(child: label),
                          if (trailing != null) ...[
                            const SizedBox(width: KassaTokens.spaceLg),
                            trailing,
                          ],
                        ],
                      ),
                    );
                    if (!anyAllergensRecorded(catalog.items)) {
                      return KeyedSubtree(
                        key: const Key('items-head'),
                        child: head(null),
                      );
                    }
                    // Mit erfassten Allergenen: Passen Titel, Name der
                    // Kategorie samt Zahl und die Taste in einer Zeile, steht
                    // die Taste rechts. Sonst steht sie rechts unter dem
                    // Titel, damit weder die Taste umbricht noch ein Name
                    // gekürzt wird.
                    final labelText = l.kassaCategoryLabel(
                      categoryName,
                      l.kassaItemCount(items.length),
                    );
                    final need =
                        _textWidth(context, l.itemsTitle, text.headlineMedium) +
                        _textWidth(
                          context,
                          labelText,
                          text.labelLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ) +
                        allergenPrintWidth(context) +
                        2 * KassaTokens.spaceLg +
                        8;
                    return KeyedSubtree(
                      key: const Key('items-head'),
                      child: need <= box.maxWidth
                          ? head(button)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                head(null),
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: button,
                                ),
                                const SizedBox(height: KassaTokens.spaceMd),
                              ],
                            ),
                    );
                  },
                ),
                if (_printProblem case final problem?)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: KassaTokens.spaceMd,
                    ),
                    child: Text(
                      printProblemText(l, problem),
                      key: const Key('allergen-print-failed'),
                      style: text.bodySmall!.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.red,
                      ),
                    ),
                  ),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: radius,
                      border: Border.all(
                        color: c.line,
                        width: KassaTokens.borderThin,
                      ),
                      boxShadow: c.cardShadow,
                    ),
                    child: ClipRRect(
                      borderRadius: radius,
                      child: Column(
                        children: [
                          const ItemListHeader(),
                          Expanded(
                            child: ListView.builder(
                              key: const Key('item-list'),
                              itemCount: items.length,
                              itemBuilder: (context, i) {
                                final item = items[i];
                                return ItemRow(
                                  key: ValueKey(item.id),
                                  item: item,
                                  template: catalog.templateOf(item),
                                  selected: item.id == selected?.id,
                                  onSelect: () => _selectItem(item.id),
                                  onFavorite: (v) =>
                                      _update(item.id, favorite: v),
                                  onInSale: (v) => _update(item.id, inSale: v),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ItemDetail(
          key: ValueKey(selected?.id),
          item: selected,
          categoryName: categoryName,
          template: selected == null ? null : catalog.templateOf(selected),
          editingPrice: _editingPrice,
          failed: _failed,
          onEditPrice: () => setState(() => _editingPrice = true),
          onCancelPrice: () => setState(() => _editingPrice = false),
          onSavePrice: (cents) async {
            final ok = await _update(selected!.id, priceCents: cents);
            if (ok && mounted) setState(() => _editingPrice = false);
          },
          onDeposit: (cents) => _update(selected!.id, depositCents: cents),
          onTag: (tag, on) => _update(
            selected!.id,
            tags: {
              for (final t in selected.tags)
                if (t != tag) t,
              if (on) tag,
            },
          ),
        ),
      ],
    );
  }
}
