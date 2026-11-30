import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/catalog.dart';
import '../../data/providers.dart';
import '../../domain/allergen.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/app_toggle.dart';
import '../../ui/hex_color.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';

/// Breiten der Spalten in Kopf und Zeilen der Artikelliste.
const _priceWidth = 84.0;
const _starWidth = 56.0;
const _toggleWidth = 72.0;
const _rowHeight = 64.0;
const _sidePadding = 16.0;

/// Foto des Artikels oder, ohne Foto, der Platzhalter auf `accentSoft`.
class ItemPhoto extends StatelessWidget {
  const ItemPhoto({
    super.key,
    required this.item,
    required this.size,
    required this.radius,
  });

  final Item item;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final placeholder = Center(
      child: Opacity(
        opacity: 0.55,
        child: Icon(
          LucideIcons.utensils,
          size: size * 0.45,
          color: c.accentInk,
        ),
      ),
    );
    final path = item.photoPath;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: path == null
            ? c.accentSoft
            : colorFromHex(item.photoColor) ?? c.accentSoft,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: path == null
          ? placeholder
          : Image.file(
              File(path),
              fit: BoxFit.cover,
              cacheWidth: 200,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

/// Die Marken VEGAN und SCHARF hinter dem Namen.
class ItemTagPills extends StatelessWidget {
  const ItemTagPills(this.item, {super.key});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    Widget pill(String label, Color bg, Color fg) => Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        // Die Marke hat eine feste Höhe und wächst nicht mit der Schrift.
        textScaler: TextScaler.noScaling,
        style: Theme.of(context).textTheme.labelSmall!
            .copyWith(height: 1.0, color: fg),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (item.tags.contains(ItemTag.vegan))
          pill(l.kassaTagVegan, c.veganBg, c.veganFg),
        if (item.tags.contains(ItemTag.vegan) &&
            item.tags.contains(ItemTag.spicy))
          const SizedBox(width: 4),
        if (item.tags.contains(ItemTag.spicy))
          pill(l.kassaTagSpicy, c.spicyBg, c.spicyFg),
      ],
    );
  }
}

/// Zweite Zeile einer Zeile: nicht im Verkauf, sonst Vorlage, Pfand, Zusatz
/// ([info]: die Zusatzangabe in der Bediensprache).
String? itemSecondLine(
  BuildContext context,
  Item item,
  ModifierTemplate? template,
  String? info,
) {
  final l = L10n.of(context);
  if (!item.inSale) return l.kassaNotForSale;
  if (template != null) return l.itemsWithChoice;
  if (item.depositCents > 0) {
    return l.itemsPlusDeposit(
      ltrIsolate(context, formatEuro(item.depositCents)),
    );
  }
  return info;
}

/// Kopf der Liste: Artikel, Preis, Favorit, Im Verkauf (12,5 dp 700, `ink2`).
class ItemListHeader extends StatelessWidget {
  const ItemListHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final style = Theme.of(context).textTheme.bodySmall!
        .copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.ink2);
    Widget cell(String label, double width, AlignmentGeometry alignment) =>
        SizedBox(
          width: width,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignment,
            child: Text(label, maxLines: 1, style: style),
          ),
        );
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: Text(l.itemsColumnItem, style: style)),
          cell(l.itemsPrice, _priceWidth, AlignmentDirectional.centerEnd),
          cell(l.itemsFavorite, _starWidth, Alignment.center),
          cell(l.itemsInSale, _toggleWidth, Alignment.center),
        ],
      ),
    );
  }
}

/// Eine Zeile der Artikelliste. Die Fläche mit Bild, Name und Preis wählt den
/// Artikel (`row-<id>`), Stern (`fav-<id>`) und Schalter (`insale-<id>`)
/// schreiben sofort. Name und Zusatz stehen in der Bediensprache.
class ItemRow extends ConsumerWidget {
  const ItemRow({
    super.key,
    required this.item,
    required this.template,
    required this.selected,
    required this.onSelect,
    required this.onFavorite,
    required this.onInSale,
  });

  final Item item;
  final ModifierTemplate? template;
  final bool selected;
  final VoidCallback onSelect;
  final ValueChanged<bool> onFavorite;
  final ValueChanged<bool> onInSale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final name = menuText(item.name);
    final info = item.info == null ? null : menuText(item.info!);
    final ink = item.inSale ? c.ink : c.ink2;
    final second = itemSecondLine(context, item, template, info);
    // Heute ausverkauft (Stufe 3a): ein Zeichen statt der zweiten Zeile. Ein
    // Artikel, der nicht im Verkauf ist, zeigt weiter das.
    final soldOut =
        item.inSale &&
        (ref.watch(soldOutProvider).value?.contains(item.id) ?? false);
    // Die Buchstaben der Allergene (Stufe 3b), klein; "keine" und "nicht
    // erfasst" zeigen in der Liste nichts.
    final allergens = item.allergens;
    final letters = allergens == null || allergens.isEmpty
        ? null
        : Text(
            allergenLettersText(allergens),
            key: Key('row-allergens-${item.id}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall!.copyWith(
              fontWeight: FontWeight.w700,
              color: c.ink2,
            ),
          );
    final secondStyle = text.bodySmall!.copyWith(color: c.ink2);
    final soldOutStyle = text.bodySmall!.copyWith(
      fontWeight: FontWeight.w700,
      color: c.warnInk,
    );
    final soldOutLine = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.ban, size: 14, color: c.warnInk),
        const SizedBox(width: KassaTokens.spaceXs),
        Flexible(
          child: Text(
            l.soldOutLabel,
            key: Key('sold-out-row-${item.id}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: soldOutStyle,
          ),
        ),
      ],
    );
    return Container(
      height: _rowHeight,
      padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
      decoration: BoxDecoration(
        color: selected ? c.accentSoft : null,
        border: Border(
          bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              key: Key('row-${item.id}'),
              onTap: onSelect,
              child: LayoutBuilder(
                builder: (context, box) {
                  // Auf dem kleinsten Tablet bleibt für den Namen sonst fast
                  // nichts: dann entfallen Bild und Marken (sie stehen im Detail).
                  final narrow = box.maxWidth < _priceWidth + 150;
                  return SizedBox(
                    height: _rowHeight,
                    child: Row(
                      children: [
                        if (!narrow) ...[
                          ItemPhoto(
                            item: item,
                            size: 44,
                            radius: KassaTokens.radiusLg,
                          ),
                          const SizedBox(width: KassaTokens.spaceXl),
                        ],
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodyMedium!.copyWith(
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                  if (item.tags.isNotEmpty && !narrow) ...[
                                    const SizedBox(width: KassaTokens.spaceMd),
                                    Flexible(
                                      flex: 0,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: ItemTagPills(item),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (soldOut)
                                letters == null
                                    ? soldOutLine
                                    : _LineWithLetters(
                                        lead: soldOutLine,
                                        letters: letters,
                                      )
                              else if (second != null && letters != null)
                                _LineWithLetters(
                                  lead: Text(
                                    second,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: secondStyle,
                                  ),
                                  letters: letters,
                                )
                              else if (second != null || letters != null)
                                Row(
                                  children: [
                                    if (second != null)
                                      Flexible(
                                        flex: 3,
                                        child: Text(
                                          second,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: secondStyle,
                                        ),
                                      ),
                                    if (letters != null)
                                      Flexible(
                                        flex: 2,
                                        child: Ltr(child: letters),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: _priceWidth,
                          child: Ltr(
                            child: Text(
                              formatEuro(item.priceCents),
                              maxLines: 1,
                              textAlign: ltrAlign(context, TextAlign.end),
                              style: text.titleMedium!.copyWith(color: ink),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          SizedBox(
            width: _starWidth,
            child: Center(
              child: Pressable(
                key: Key('fav-${item.id}'),
                onTap: () => onFavorite(!item.favorite),
                minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
                semanticLabel: item.favorite
                    ? l.itemsFavoriteRemove(name)
                    : l.itemsFavoriteAdd(name),
                child: SizedBox(
                  width: KassaTokens.minTap,
                  height: KassaTokens.minTap,
                  child: Center(
                    child: CustomPaint(
                      size: const Size(24, 24),
                      painter: _StarPainter(
                        filled: item.favorite,
                        color: item.favorite ? c.accent : c.ink2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            key: Key('insale-${item.id}'),
            width: _toggleWidth,
            child: Semantics(
              toggled: item.inSale,
              label: l.itemsInSaleLabel(name),
              excludeSemantics: true,
              onTap: () => onInSale(!item.inSale),
              child: AppToggle(
                value: item.inSale,
                onChanged: onInSale,
                label: '',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Die zweite Zeile einer Zeile mit Buchstaben der Allergene: der Text vorn
/// ([lead], Pfand, Zusatz oder "Ausverkauft") behält seine Breite und wird nur
/// gekürzt, wenn er allein nicht passt; die Buchstaben bekommen den Rest und
/// weichen, wenn er nicht reicht.
class _LineWithLetters extends StatelessWidget {
  const _LineWithLetters({required this.lead, required this.letters});

  final Widget lead;
  final Widget letters;

  @override
  Widget build(BuildContext context) {
    // Der Abstand gehört zu den Buchstaben: bleibt für sie kein Platz, bleibt
    // er auch weg, und der Text vorn hat die ganze Breite.
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth),
            child: lead,
          ),
          // Ohne Platz bleibt nichts von ihnen stehen (ClipRect).
          Flexible(
            child: ClipRect(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: KassaTokens.spaceMd,
                ),
                child: Ltr(child: letters),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Der Stern aus den Lucide-Symbolen: gefüllt für Favorit, sonst nur Linie.
class _StarPainter extends CustomPainter {
  const _StarPainter({required this.filled, required this.color});

  final bool filled;
  final Color color;

  static const _points = [
    Offset(12, 2),
    Offset(15.09, 8.26),
    Offset(22, 9.27),
    Offset(17, 14.14),
    Offset(18.18, 21.02),
    Offset(12, 17.77),
    Offset(5.82, 21.02),
    Offset(7, 14.14),
    Offset(2, 9.27),
    Offset(8.91, 8.26),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final path = Path()..moveTo(_points[0].dx * k, _points[0].dy * k);
    for (final p in _points.skip(1)) {
      path.lineTo(p.dx * k, p.dy * k);
    }
    path.close();
    final paint = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 2 * k
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
    if (filled) {
      canvas.drawPath(path, paint..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.filled != filled || old.color != color;
}
