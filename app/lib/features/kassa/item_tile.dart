import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/hex_color.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';

/// Artikeltaste: mit Bild (ca. 157 x 157) oder kompakt (Zeilenhöhe 90).
/// [quantity] ist die Menge dieses Artikels auf dem Bon (0: nicht darauf).
/// Ein Artikel, der nicht im Verkauf ist, ist ausgeschaltet. Ein Artikel, der
/// heute ausverkauft ist ([soldOut]), ist es auch, zeigt aber "Ausverkauft"
/// statt des Preises und öffnet mit einem langen Tipp ([onLongPress]) das
/// Blatt zum Freigeben. Name und Zusatz stehen in der Bediensprache.
class ItemTile extends ConsumerWidget {
  const ItemTile({
    super.key,
    required this.item,
    required this.quantity,
    required this.showImage,
    required this.onTap,
    this.soldOut = false,
    this.onLongPress,
  });

  final Item item;
  final int quantity;
  final bool showImage;
  final VoidCallback onTap;

  /// Heute ausverkauft. Bei einem Artikel, der nicht im Verkauf ist, ohne
  /// Wirkung: er zeigt weiter "Nicht im Verkauf".
  final bool soldOut;

  /// Ein langer Tipp; `null` ohne Blatt (nicht im Verkauf).
  final VoidCallback? onLongPress;

  /// Zusatz rechts unten: die Zusatzangabe des Artikels ([info], schon in der
  /// Bediensprache), sonst der Hinweis auf Pfand.
  static String? extraText(L10n l, Item item, String? info) =>
      info ?? (item.depositCents > 0 ? l.kassaPlusDeposit : null);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final instant = MediaQuery.disableAnimationsOf(context);
    final selected = quantity > 0;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final name = menuText(item.name);
    final info = item.info == null ? null : menuText(item.info!);
    final blocked = soldOut && item.inSale;
    final label = [
      name,
      if (!item.inSale)
        l.kassaNotForSale
      else if (blocked)
        l.soldOutLabel
      else
        formatEuro(item.priceCents),
      if (selected) l.kassaOnReceipt(quantity),
    ].join(l.uiListSeparator);
    final radius = showImage ? KassaTokens.radiusXxl : KassaTokens.radiusXl;
    final body = showImage
        ? _ImageBody(item: item, name: name, info: info, soldOut: blocked)
        : _CompactBody(item: item, name: name, info: info, soldOut: blocked);
    final dim = KassaTokens.disabledOpacity;
    final padding = showImage
        ? const EdgeInsets.all(6)
        : const EdgeInsets.fromLTRB(12, 11, 12, 10);
    final decoration = BoxDecoration(
      color: c.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: selected ? c.accent : c.line,
        width: KassaTokens.borderButton,
      ),
      boxShadow: c.cardShadow,
    );
    final duration = instant ? Duration.zero : KassaTokens.motionFast;
    Widget dimmed(Widget w) => blocked ? Opacity(opacity: dim, child: w) : w;
    return Pressable(
      onTap: item.inSale && !blocked ? onTap : null,
      onLongPress: item.inSale ? onLongPress : null,
      // Ausverkauft: Die Taste ist abgeblendet, das Wort "Ausverkauft" nicht
      // (es muss lesbar bleiben); darum blendet die Taste hier selbst ab.
      dimWhenDisabled: !blocked,
      semanticLabel: label,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (blocked) ...[
            Positioned.fill(
              child: Opacity(
                opacity: dim,
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.linear,
                  decoration: decoration,
                ),
              ),
            ),
            Positioned.fill(
              // Wie ein Container mit Rand: der Rand zählt zum Innenabstand.
              child: Padding(
                padding: padding.add(
                  const EdgeInsets.all(KassaTokens.borderButton),
                ),
                child: body,
              ),
            ),
          ] else
            Positioned.fill(
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.linear,
                padding: padding,
                decoration: decoration,
                child: body,
              ),
            ),
          if (showImage)
            for (final t in _tags(item).take(1))
              PositionedDirectional(
                top: 11,
                start: 11,
                child: dimmed(_TagPill(tag: t, small: false)),
              ),
          if (selected)
            PositionedDirectional(
              top: showImage ? 11 : -7,
              end: showImage ? 11 : -7,
              child: dimmed(
                _QuantityBadge(
                  quantity: quantity,
                  ring: showImage ? c.card : c.ground,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Blendet [w] ab wie eine ausgeschaltete Taste, wenn [on] gilt (ausverkauft:
/// nur das Wort "Ausverkauft" bleibt voll lesbar).
Widget _dim(bool on, Widget w) =>
    on ? Opacity(opacity: KassaTokens.disabledOpacity, child: w) : w;

List<ItemTag> _tags(Item item) => [
  for (final t in ItemTag.values)
    if (item.tags.contains(t)) t,
];

class _QuantityBadge extends StatelessWidget {
  const _QuantityBadge({required this.quantity, required this.ring});

  final int quantity;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Container(
      key: const Key('quantity-badge'),
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.accent,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: ring, spreadRadius: 2)],
      ),
      child: Text(
        '$quantity',
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          height: 1.0,
          color: c.onAccent,
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.tag, required this.small});

  final ItemTag tag;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final vegan = tag == ItemTag.vegan;
    return Container(
      height: small ? 18 : 20,
      padding: EdgeInsets.symmetric(horizontal: small ? 6 : 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: vegan ? c.veganBg : c.spicyBg,
        borderRadius: BorderRadius.circular(small ? KassaTokens.radiusXs : 6),
      ),
      child: Text(
        vegan ? L10n.of(context).kassaTagVegan : L10n.of(context).kassaTagSpicy,
        maxLines: 1,
        // Die Marke hat eine feste Höhe und wächst nicht mit der Schrift.
        textScaler: TextScaler.noScaling,
        style: Theme.of(context).textTheme.labelSmall!.copyWith(
          fontSize: small ? 10 : 10.5,
          height: 1.0,
          color: vegan ? c.veganFg : c.spicyFg,
        ),
      ),
    );
  }
}

class _ImageBody extends StatelessWidget {
  const _ImageBody({
    required this.item,
    required this.name,
    required this.info,
    required this.soldOut,
  });

  final Item item;
  final String name;
  final String? info;
  final bool soldOut;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    // Bei großer Schrift passt nur eine Zeile Name über den Preis.
    final lines = MediaQuery.textScalerOf(context).scale(10) > 11.5 ? 1 : 2;
    final placeholder = Center(
      child: Opacity(
        opacity: 0.55,
        child: Icon(LucideIcons.utensils, size: 30, color: c.accentInk),
      ),
    );
    final path = item.photoPath;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _dim(
          soldOut,
          Container(
            height: 80,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              // Bis das Foto gezeichnet ist, steht seine mittlere Farbe da.
              color: path == null
                  ? c.accentSoft
                  : colorFromHex(item.photoColor) ?? c.accentSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: path == null
                ? placeholder
                : Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    cacheWidth: 400,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _dim(
                    soldOut,
                    FittingName(
                      name,
                      maxLines: lines,
                      style: text.bodyLarge!.copyWith(
                        fontSize: 14.5,
                        height: 1.2,
                        color: c.ink,
                      ),
                    ),
                  ),
                ),
                _PriceRow(item: item, info: info, tag: null, soldOut: soldOut),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactBody extends StatelessWidget {
  const _CompactBody({
    required this.item,
    required this.name,
    required this.info,
    required this.soldOut,
  });

  final Item item;
  final String name;
  final String? info;
  final bool soldOut;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final tags = _tags(item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _dim(
            soldOut,
            FittingName(
              name,
              maxLines: 2,
              style: text.bodyMedium!.copyWith(
                fontSize: 15,
                height: 1.15,
                color: c.ink,
              ),
            ),
          ),
        ),
        _PriceRow(
          item: item,
          info: info,
          tag: tags.isEmpty ? null : tags.first,
          soldOut: soldOut,
        ),
      ],
    );
  }
}

/// Unterste Zeile der Taste: Preis, Marke (nur kompakt), rechts der Zusatz.
/// Passt der Zusatz nicht mehr neben Preis und Marke, steht er in derselben
/// Schrift in einer Zeile direkt über dem Preis, am Anfang der Zeile wie der
/// Preis; die Taste wird dabei nicht höher, der Name bekommt weniger Platz.
/// Passt er, ist alles wie früher.
class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.item,
    required this.info,
    required this.tag,
    required this.soldOut,
  });

  final Item item;
  final String? info;
  final ItemTag? tag;
  final bool soldOut;

  /// Breite von [text] in [style] mit der Schrift des Geräts, in einer Zeile.
  static double _width(
    BuildContext context,
    String text,
    TextStyle style, {
    TextScaler? scaler,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler ?? MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final extra = !item.inSale
        ? l.kassaNotForSale
        : soldOut
        ? null
        : ItemTile.extraText(l, item, info);
    final priceStyle = text.titleMedium!.copyWith(
      fontSize: 15,
      height: 1.0,
      color: c.accentInk,
    );
    final extraStyle = text.bodySmall!.copyWith(
      fontSize: 12,
      height: 1.0,
      color: c.ink2,
    );
    final showTag = tag != null && item.inSale && !soldOut;
    return LayoutBuilder(
      builder: (context, box) {
        // Passt der Zusatz neben Preis und Marke? Der Preis steht in einer
        // Zeile von links nach rechts, die Marke hat ihre Breite (Text ohne
        // Skalierung plus Rand).
        var own = false;
        if (extra != null && item.inSale && !soldOut) {
          var used = _width(context, formatEuro(item.priceCents), priceStyle);
          if (showTag) {
            final vegan = tag == ItemTag.vegan;
            final label = vegan ? l.kassaTagVegan : l.kassaTagSpicy;
            used +=
                KassaTokens.spaceSm +
                _width(
                  context,
                  label,
                  text.labelSmall!.copyWith(
                    fontSize: 10,
                    height: 1.0,
                  ),
                  scaler: TextScaler.noScaling,
                ) +
                6 * 2;
          }
          final need =
              used +
              KassaTokens.spaceSm +
              _width(context, extra, extraStyle) +
              1;
          own = need > box.maxWidth;
        }
        final row = _row(context, own ? null : extra, priceStyle, extraStyle);
        if (!own) return row;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Ist er auch allein breiter als die Taste, wird er kleiner.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                extra!,
                maxLines: 1,
                softWrap: false,
                style: extraStyle,
              ),
            ),
            row,
          ],
        );
      },
    );
  }

  /// Preis, Marke und, wenn [extra] gesetzt ist, der Zusatz rechts.
  Widget _row(
    BuildContext context,
    String? extra,
    TextStyle priceStyle,
    TextStyle extraStyle,
  ) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Heute ausverkauft: das Wort steht an der Stelle des Preises.
        if (soldOut)
          Expanded(
            child: Text(
              l.soldOutLabel,
              key: Key('sold-out-label-${item.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium!.copyWith(
                fontSize: 15,
                height: 1.0,
                color: c.ink,
              ),
            ),
          )
        else if (item.inSale)
          Ltr(
            child: Text(
              formatEuro(item.priceCents),
              maxLines: 1,
              style: priceStyle,
            ),
          ),
        if (tag != null && item.inSale && !soldOut) ...[
          const SizedBox(width: KassaTokens.spaceSm),
          _TagPill(tag: tag!, small: true),
        ],
        if (!soldOut && extra != null)
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: KassaTokens.spaceSm,
              ),
              child: ClipRect(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    extra,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: extraStyle,
                  ),
                ),
              ),
            ),
          )
        else if (!soldOut)
          const Spacer(),
      ],
    );
  }
}
