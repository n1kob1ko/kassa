import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/catalog_repository.dart' show ArchivedItem;

import '../../data/providers.dart';
import '../../devices/printer.dart' show PrintProblem;
import '../../domain/allergen.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/menu_text.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../kassa/category_rail.dart';
import 'allergen_print.dart';
import 'category_picker.dart';
import 'category_sheet.dart';
import 'item_detail.dart';
import 'item_row.dart';
import 'name_entry.dart';
import 'price_entry.dart';

/// Was die rechte Spalte gerade zeigt (1.22.0).
enum _Panel { detail, editName, newName, newPrice }

/// Die entfernten Artikel einer Kategorie (1.22.0).
final _archivedProvider = StreamProvider.autoDispose
    .family<List<ArchivedItem>, String>(
      (ref, categoryId) =>
          ref.watch(catalogRepositoryProvider).watchArchivedItems(categoryId),
    );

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
/// Änderung wird sofort geschrieben, die Ansicht folgt dem Katalog. Seit
/// 1.22.0 auch neue Artikel und Kategorien, Name, Steuersatz, Kategorie und
/// Entfernen. Fotos gibt es hier nicht.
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
  bool _creating = false;
  _Panel _panel = _Panel.detail;

  /// Der Name des neuen Artikels zwischen den zwei Schritten.
  String _newName = '';

  /// Der Satz des neuen Artikels; `null` heißt der übliche der Kategorie.
  TaxRate? _newTax;

  /// Ob die Liste der entfernten Artikel offen ist.
  bool _showArchived = false;

  /// Warum die Allergenliste nicht gedruckt wurde (`null`: kein Problem).
  PrintProblem? _printProblem;

  void _selectCategory(String id) => setState(() {
    _categoryId = id;
    _itemId = null;
    _editingPrice = false;
    _failed = false;
    _panel = _Panel.detail;
    _showArchived = false;
  });

  void _selectItem(String id) => setState(() {
    _itemId = id;
    _editingPrice = false;
    _failed = false;
    _panel = _Panel.detail;
  });

  void _startNewItem() => setState(() {
    _editingPrice = false;
    _failed = false;
    _newName = '';
    _newTax = null;
    _panel = _Panel.newName;
  });

  void _backToDetail() => setState(() {
    _failed = false;
    _panel = _Panel.detail;
  });

  Future<void> _createItem(String categoryId, int cents, TaxRate rate) async {
    // Ein zweiter Tipp auf "Anlegen", bevor die Spalte wechselt, legt nicht
    // noch einen Artikel an.
    if (_creating) return;
    _creating = true;
    try {
      final id = await ref
          .read(catalogRepositoryProvider)
          .createItem(
            name: _newName,
            priceCents: cents,
            categoryId: categoryId,
            taxRate: rate,
          );
      if (!mounted) return;
      setState(() {
        _itemId = id;
        _failed = false;
        _panel = _Panel.detail;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _creating = false;
    }
  }

  Future<void> _rename(String id, String name) async {
    try {
      await ref.read(catalogRepositoryProvider).updateItem(id, name: name);
      if (mounted) _backToDetail();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _remove(Item item) async {
    final l = L10n.of(context);
    final name = ref.read(menuTextProvider)(item.name);
    if (!await _update(item.id, archived: true) || !mounted) return;
    setState(() => _itemId = null);
    // Das Repository vorher holen: Rückgängig geht auch, wenn der Bereich
    // Artikel schon zu ist.
    final repo = ref.read(catalogRepositoryProvider);
    showUndoToast(
      context,
      message: l.itemsRemoved(name),
      onUndo: () async {
        try {
          await repo.updateItem(item.id, archived: false);
        } catch (_) {}
      },
    );
  }

  Future<void> _moveItem(Catalog catalog, Item item) async {
    final target = await showCategoryPicker(
      context,
      categories: catalog.categories,
      currentId: item.categoryId,
    );
    if (target == null || !mounted) return;
    if (await _update(item.id, categoryId: target) && mounted) {
      setState(() {
        _categoryId = target;
        _itemId = item.id;
      });
    }
  }

  Future<void> _newCategory() async {
    final id = await showCategorySheet(context);
    if (id != null && mounted) _selectCategory(id);
  }

  /// Schreibt die Änderung. Bei einem Fehler bleibt der alte Wert stehen und
  /// die Detailspalte zeigt den Hinweis. Antwort: ob es geklappt hat.
  Future<bool> _update(
    String id, {
    int? priceCents,
    bool? inSale,
    bool? favorite,
    int? depositCents,
    Set<ItemTag>? tags,
    TaxRate? taxRate,
    String? categoryId,
    bool? archived,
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
            taxRate: taxRate,
            categoryId: categoryId,
            archived: archived,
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
          footer: _AddButton(
            key: const Key('new-category'),
            label: l.itemsNewCategory,
            onTap: _newCategory,
          ),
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
                    padding: const EdgeInsets.only(bottom: KassaTokens.spaceMd),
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
                              itemCount: items.length + 1,
                              itemBuilder: (context, i) {
                                if (i == items.length) {
                                  return category == null
                                      ? const SizedBox.shrink()
                                      : _ArchivedSection(
                                          categoryId: category.id,
                                          open: _showArchived,
                                          onToggle: () => setState(
                                            () =>
                                                _showArchived = !_showArchived,
                                          ),
                                          onRestore: (id) =>
                                              _update(id, archived: false),
                                        );
                                }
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
                const SizedBox(height: KassaTokens.spaceMd),
                Row(
                  children: [
                    Expanded(
                      child: _AddButton(
                        key: const Key('new-item'),
                        label: l.itemsNewItem,
                        onTap: category == null ? null : _startNewItem,
                        prominent: true,
                      ),
                    ),
                    const SizedBox(width: KassaTokens.spaceMd),
                    _AddButton(
                      key: const Key('edit-category'),
                      label: l.itemsEditCategory,
                      icon: LucideIcons.pencil,
                      onTap: category == null
                          ? null
                          : () =>
                                showCategorySheet(context, category: category),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        ItemDetail(
          // Beim neuen Artikel hängt die Spalte nicht am gewählten Artikel:
          // ändert der Abgleich ihn, bleibt das Getippte stehen.
          key: switch (_panel) {
            _Panel.newName || _Panel.newPrice => const ValueKey('new-item'),
            _ => ValueKey(selected?.id),
          },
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
          onEditName: () => setState(() {
            _failed = false;
            _panel = _Panel.editName;
          }),
          onTaxRate: (rate) => _update(selected!.id, taxRate: rate),
          onPickCategory: () => _moveItem(catalog, selected!),
          onRemove: () => _remove(selected!),
          panel: switch (_panel) {
            _Panel.detail => null,
            _Panel.editName when selected != null => NameEntry(
              key: const Key('rename-item'),
              title: l.itemsChangeName,
              initial: selected.name,
              saveLabel: l.itemsSave,
              failed: _failed,
              onSave: (name) => _rename(selected.id, name),
              onCancel: _backToDetail,
            ),
            _Panel.editName => null,
            _Panel.newName => NameEntry(
              key: const Key('new-item-name'),
              title: l.itemsNewItem,
              initial: _newName,
              saveLabel: l.itemsNext,
              failed: false,
              onSave: (name) => setState(() {
                _newName = name;
                _panel = _Panel.newPrice;
              }),
              onCancel: _backToDetail,
            ),
            _Panel.newPrice when category != null => _NewItemPrice(
              name: _newName,
              categoryName: categoryName,
              taxRate: _newTax ?? usualTaxRate(items),
              failed: _failed,
              onTaxRate: (r) => setState(() => _newTax = r),
              onSave: (cents) => _createItem(
                category.id,
                cents,
                _newTax ?? usualTaxRate(items),
              ),
              onCancel: () => setState(() => _panel = _Panel.newName),
            ),
            _Panel.newPrice => null,
          },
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

/// Eine Taste mit Plus (oder [icon]) für "Neuer Artikel", "Kategorie" und
/// "Kategorie bearbeiten": mindestens 56 dp hoch. [prominent] in der
/// Akzentfarbe. Ohne [onTap] gesperrt.
class _AddButton extends StatelessWidget {
  const _AddButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = LucideIcons.plus,
    this.prominent = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData icon;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final enabled = onTap != null;
    final fg = !enabled
        ? c.ink2
        : prominent
        ? c.accentInk
        : c.ink;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: prominent && enabled ? c.accentSoft : c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: KassaTokens.spaceSm),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unten in der Liste: "Entfernte Artikel (n)", aufklappbar, jede Zeile mit
/// "Zurückholen". Ohne entfernte Artikel nichts.
class _ArchivedSection extends ConsumerWidget {
  const _ArchivedSection({
    required this.categoryId,
    required this.open,
    required this.onToggle,
    required this.onRestore,
  });

  final String categoryId;
  final bool open;
  final VoidCallback onToggle;
  final ValueChanged<String> onRestore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final name = ref.watch(menuTextProvider);
    final archived = ref.watch(_archivedProvider(categoryId)).value ?? const [];
    if (archived.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('archived-items'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          key: const Key('archived-toggle'),
          onTap: onToggle,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.itemsRemovedList(archived.length),
                    style: text.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: c.ink2,
                    ),
                  ),
                ),
                Icon(
                  open ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 20,
                  color: c.ink2,
                ),
              ],
            ),
          ),
        ),
        if (open)
          for (final a in archived)
            Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 4),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name(a.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium!.copyWith(color: c.ink2),
                    ),
                  ),
                  Ltr(
                    child: Text(
                      formatEuro(a.priceCents),
                      style: text.bodyMedium!.copyWith(
                        color: c.ink2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceMd),
                  Pressable(
                    key: Key('restore-${a.id}'),
                    onTap: () => onRestore(a.id),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.fill,
                        borderRadius: BorderRadius.circular(
                          KassaTokens.radiusXl,
                        ),
                      ),
                      child: Text(
                        l.itemsRestore,
                        style: text.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// Schritt 2 beim neuen Artikel: Name oben, Steuersatz als Tasten, darunter
/// der Preis über das Zahlenfeld und "Anlegen". 0 € geht, sobald getippt.
class _NewItemPrice extends StatelessWidget {
  const _NewItemPrice({
    required this.name,
    required this.categoryName,
    required this.taxRate,
    required this.failed,
    required this.onTaxRate,
    required this.onSave,
    required this.onCancel,
  });

  final String name;
  final String categoryName;
  final TaxRate taxRate;
  final bool failed;
  final ValueChanged<TaxRate> onTaxRate;
  final ValueChanged<int> onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return PriceEntry(
      key: const Key('new-item-price'),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.headlineMedium,
          ),
          Text(
            categoryName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall!.copyWith(fontSize: 15, color: c.ink2),
          ),
          const SizedBox(height: KassaTokens.spaceXl),
          Text(
            l.itemsTaxRate,
            style: text.bodyMedium!.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: KassaTokens.spaceSm),
          TaxRateButtons(selected: taxRate, onSelected: onTaxRate),
        ],
      ),
      currentCents: 0,
      label: l.itemsPrice,
      saveLabel: l.itemsCreate,
      allowZero: true,
      failed: failed,
      onSave: onSave,
      onCancel: onCancel,
    );
  }
}
