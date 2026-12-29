import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/allergen_texts.dart';
import '../../ui/app_toggle.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../login/session.dart';
import 'allergen_sheet.dart';
import 'item_row.dart';
import 'price_entry.dart';

/// Pfand, das der Schalter setzt.
const standardDepositCents = 25;

/// Die Spalte rechts (392 dp): Preis, Pfand, Vegan, Scharf, Steuersatz und die
/// Auswahl-Vorlage des gewählten Artikels. Mit "Preis ändern" wird sie zur
/// Preiseingabe. Schreiben tut der Aufrufer, [failed] zeigt den Hinweis.
/// [categoryName] kommt schon in der Bediensprache.
class ItemDetail extends StatelessWidget {
  const ItemDetail({
    super.key,
    required this.item,
    required this.categoryName,
    required this.template,
    required this.editingPrice,
    required this.failed,
    required this.onEditPrice,
    required this.onCancelPrice,
    required this.onSavePrice,
    required this.onDeposit,
    required this.onTag,
    this.onEditName,
    this.onTaxRate,
    this.onPickCategory,
    this.onRemove,
    this.panel,
  });

  final Item? item;
  final String categoryName;
  final ModifierTemplate? template;
  final bool editingPrice;
  final bool failed;
  final VoidCallback onEditPrice;
  final VoidCallback onCancelPrice;
  final ValueChanged<int> onSavePrice;
  final ValueChanged<int> onDeposit;
  final void Function(ItemTag tag, bool on) onTag;

  /// 1.22.0: Name ändern (Tipp auf den Namen oben).
  final VoidCallback? onEditName;

  /// 1.22.0: einer der Tasten des Steuersatzes.
  final ValueChanged<TaxRate>? onTaxRate;

  /// 1.22.0: die Zeile "Kategorie" öffnet die Auswahl.
  final VoidCallback? onPickCategory;

  /// 1.22.0: "Artikel entfernen" unten.
  final VoidCallback? onRemove;

  /// Statt des Inhalts (Name ändern, neuer Artikel). Hat Vorrang.
  final Widget? panel;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final item = this.item;
    return Container(
      width: KassaTokens.receiptColumnWidth,
      decoration: BoxDecoration(
        color: c.card,
        border: BorderDirectional(
          start: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child:
          panel ??
          (item == null
              ? const SizedBox.shrink()
              : editingPrice
              ? PriceEntry(
                  header: ItemHeader(item: item, categoryName: categoryName),
                  currentCents: item.priceCents,
                  failed: failed,
                  onSave: onSavePrice,
                  onCancel: onCancelPrice,
                )
              : _Normal(this, item)),
    );
  }
}

class _Normal extends ConsumerWidget {
  const _Normal(this.d, this.item);

  final ItemDetail d;
  final Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final template = d.template;
    final soldOut =
        ref.watch(soldOutProvider).value?.contains(item.id) ?? false;
    final hasDeposit = item.depositCents > 0;
    Widget row(Widget child) => Container(
      constraints: const BoxConstraints(minHeight: 56),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: child,
    );
    final labelStyle = text.bodyMedium!.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const Key('item-detail-scroll'),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ItemHeader(
                  item: item,
                  categoryName: d.categoryName,
                  onEditName: d.onEditName,
                ),
                const SizedBox(height: KassaTokens.spaceXxl),
                Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
                  decoration: BoxDecoration(
                    color: c.fill,
                    borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.itemsPrice,
                              style: text.bodySmall!.copyWith(
                                fontSize: 14,
                                color: c.ink2,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Ltr(
                                child: Text(
                                  formatEuro(item.priceCents),
                                  key: const Key('detail-price'),
                                  maxLines: 1,
                                  style: text.titleLarge!.copyWith(
                                    fontSize: 30,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: KassaTokens.spaceMd),
                      Pressable(
                        key: const Key('edit-price'),
                        onTap: d.onEditPrice,
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(
                              KassaTokens.radiusXl,
                            ),
                          ),
                          child: Text(
                            l.itemsChangePrice,
                            maxLines: 1,
                            style: text.bodyMedium!.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: KassaTokens.spaceMd),
                // Heute ausverkauft (Stufe 3a): dieselbe Sperre wie der lange
                // Tipp in der Kassa; sie gilt bis zum Tagesabschluss.
                row(
                  AppToggle(
                    key: const Key('sold-out-detail-toggle'),
                    label: l.soldOutToday,
                    value: soldOut,
                    onChanged: (on) =>
                        _setSoldOutFor(context, ref, item.id, on),
                  ),
                ),
                row(
                  AppToggle(
                    key: const Key('toggle-deposit'),
                    label: l.itemsDepositToggle(
                      ltrIsolate(
                        context,
                        formatEuro(
                          hasDeposit ? item.depositCents : standardDepositCents,
                        ),
                      ),
                    ),
                    value: hasDeposit,
                    onChanged: (on) =>
                        d.onDeposit(on ? standardDepositCents : 0),
                  ),
                ),
                row(
                  AppToggle(
                    key: const Key('toggle-vegan'),
                    label: l.itemsVegan,
                    value: item.tags.contains(ItemTag.vegan),
                    onChanged: (on) => d.onTag(ItemTag.vegan, on),
                  ),
                ),
                row(
                  AppToggle(
                    key: const Key('toggle-spicy'),
                    label: l.itemsSpicy,
                    value: item.tags.contains(ItemTag.spicy),
                    onChanged: (on) => d.onTag(ItemTag.spicy, on),
                  ),
                ),
                // Allergene (Stufe 3b): die ganze Zeile öffnet das Blatt.
                row(_AllergensRow(item: item)),
                // 1.22.0: der Satz als Tasten; 19 % nur, wenn der Artikel
                // ihn schon hat.
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.itemsTaxRate, style: labelStyle),
                      const SizedBox(height: KassaTokens.spaceSm),
                      TaxRateButtons(
                        selected: item.taxRate,
                        onSelected: d.onTaxRate,
                      ),
                    ],
                  ),
                ),
                row(
                  Pressable(
                    key: const Key('item-category'),
                    onTap: d.onPickCategory,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(l.itemsCategory, style: labelStyle),
                          ),
                          Flexible(
                            child: Text(
                              d.categoryName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium!.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: KassaTokens.spaceSm),
                          Icon(
                            Directionality.of(context) == TextDirection.rtl
                                ? LucideIcons.chevronLeft
                                : LucideIcons.chevronRight,
                            size: 20,
                            color: c.ink2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (template != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l.itemsChoiceWhenRinging, style: labelStyle),
                        const SizedBox(height: KassaTokens.spaceSm),
                        Text(
                          l.itemsChoiceGroups(
                            template.groups
                                .map((g) => menuText(g.name))
                                .join(l.uiListSeparator),
                          ),
                          style: text.bodySmall!.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: c.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (d.failed) const FailedHint(),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: c.line, width: KassaTokens.borderThin),
            ),
          ),
          child: Pressable(
            key: const Key('remove-item'),
            onTap: d.onRemove,
            child: Container(
              height: KassaTokens.secondaryActionHeight,
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.trash2, size: 20, color: c.red),
                  const SizedBox(width: KassaTokens.spaceSm),
                  Text(
                    l.itemsRemove,
                    style: text.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: c.red,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Die Zeile "Allergene" mit dem Stand des Artikels und einem Pfeil am Ende.
/// Ein Tipp irgendwo auf der Zeile öffnet das Blatt mit den 14 Schaltern.
class _AllergensRow extends StatelessWidget {
  const _AllergensRow({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final state = allergenStateText(l, item.allergens);
    return Pressable(
      key: const Key('detail-allergens'),
      onTap: () => showAllergenSheet(context, item),
      semanticLabel: '${l.allergenRowLabel}, $state',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.smallActionHeight,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l.allergenRowLabel,
                style: text.bodyMedium!.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            // Der Stand steht am Ende der Zeile; die Buchstaben darin von
            // links nach rechts, auch auf Arabisch. Viele Buchstaben laufen
            // auf eine zweite Zeile.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: Ltr(
                child: Text(
                  state,
                  key: const Key('detail-allergens-value'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: ltrAlign(context, TextAlign.end),
                  style: text.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                    color: item.allergens == null ? c.ink2 : c.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceXs),
            Icon(
              directionalIcon(
                context,
                ltr: LucideIcons.chevronRight,
                rtl: LucideIcons.chevronLeft,
              ),
              size: 22,
              color: c.ink2,
            ),
          ],
        ),
      ),
    );
  }
}

/// Sperrt oder gibt frei, mit der angemeldeten Person. Scheitert das
/// Schreiben, steht der Schalter weiter, wie er war, und ein Hinweis erscheint.
Future<void> _setSoldOutFor(
  BuildContext context,
  WidgetRef ref,
  String itemId,
  bool on,
) async {
  final staff = ref.read(sessionProvider);
  if (staff == null) return;
  final repo = ref.read(soldOutRepositoryProvider);
  try {
    if (on) {
      await repo.mark(itemId, staff: staff);
    } else {
      await repo.clear(itemId);
    }
  } catch (_) {
    if (!context.mounted) return;
    showUndoToast(
      context,
      message: L10n.of(context).itemsWriteFailed,
      viewKey: const Key('sold-out-write-failed'),
    );
  }
}

/// Bild, Name und Kategorie oben in der Spalte. Mit [onEditName] ist der
/// Name antippbar (Stift daneben) und öffnet "Name ändern".
class ItemHeader extends ConsumerWidget {
  const ItemHeader({
    super.key,
    required this.item,
    required this.categoryName,
    this.onEditName,
  });

  final Item item;
  final String categoryName;
  final VoidCallback? onEditName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final name = Text(
      ref.watch(menuTextProvider)(item.name),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: text.headlineMedium,
    );
    return Row(
      children: [
        ItemPhoto(item: item, size: 88, radius: KassaTokens.radiusXxl),
        const SizedBox(width: KassaTokens.spaceXxl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (onEditName == null)
                name
              else
                Semantics(
                  button: true,
                  label: l.itemsChangeName,
                  child: Pressable(
                    key: const Key('edit-name'),
                    onTap: onEditName,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Flexible(child: name),
                          const SizedBox(width: KassaTokens.spaceSm),
                          Icon(LucideIcons.pencil, size: 18, color: c.ink2),
                        ],
                      ),
                    ),
                  ),
                ),
              Text(
                categoryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall!.copyWith(fontSize: 15, color: c.ink2),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Die Tasten des Steuersatzes: 20, 10, 13 und 0 %; 19 % nur, wenn
/// [selected] 19 % ist. Ohne [onSelected] gesperrt.
class TaxRateButtons extends StatelessWidget {
  const TaxRateButtons({super.key, required this.selected, this.onSelected});

  final TaxRate selected;
  final ValueChanged<TaxRate>? onSelected;

  @override
  Widget build(BuildContext context) {
    final rates = [
      ...editableTaxRates,
      if (selected == TaxRate.special) TaxRate.special,
    ];
    return Ltr(
      child: Segmented<TaxRate>(
        expand: true,
        segments: [for (final r in rates) (r, '${r.percent} %')],
        selected: selected,
        keyFor: (r) => Key('tax-${r.percent}'),
        onSelected: (r) => onSelected?.call(r),
      ),
    );
  }
}

/// Hinweis, wenn eine Änderung nicht gespeichert werden konnte.
class FailedHint extends StatelessWidget {
  const FailedHint({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Text(
        L10n.of(context).itemsWriteFailed,
        key: const Key('write-failed'),
        style: Theme.of(context).textTheme.bodySmall!
            .copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: c.red),
      ),
    );
  }
}
