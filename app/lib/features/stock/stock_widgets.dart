// Bausteine des Bereichs Lager (1.23.0): Karte für Listen, Zeile, rechte
// Spalte, Schild, Taste mit Plus.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/stock.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';

/// Eine Liste in einer Karte mit Rand und Schatten, wie im Bereich Artikel.
class StockCard extends StatelessWidget {
  const StockCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final radius = BorderRadius.circular(KassaTokens.radiusCard);
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: radius,
        border: Border.all(color: c.line, width: KassaTokens.borderThin),
        boxShadow: c.cardShadow,
      ),
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}

/// Die feste rechte Spalte (so breit wie der Bon an der Kassa).
class StockSideColumn extends StatelessWidget {
  const StockSideColumn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Container(
      width: KassaTokens.receiptColumnWidth,
      decoration: BoxDecoration(
        color: c.card,
        border: BorderDirectional(
          start: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: child,
    );
  }
}

/// Eine Zeile einer Liste: mindestens 64 dp hoch, ganz antippbar; gewählt
/// mit der hellen Akzentfarbe.
class StockRow extends StatelessWidget {
  const StockRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.leading,
    this.selected = false,
    this.onTap,
    this.semanticLabel,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;
  final bool selected;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      selected: selected,
      dimWhenDisabled: false,
      semanticLabel: semanticLabel,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.receiptLineMinHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : null,
          border: Border(
            bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
          ),
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: KassaTokens.spaceXl),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge!.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: selected ? c.accentInk : c.ink,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.ink2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: KassaTokens.spaceXl),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Schild "Leer" (rot) oder "Nachkaufen" (Warnfarbe); bei "gut" nichts.
class StockStatusPill extends StatelessWidget {
  const StockStatusPill({super.key, required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == StockStatus.ok) return const SizedBox.shrink();
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final empty = status == StockStatus.empty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: empty ? c.red.withValues(alpha: 0.12) : c.warnBg,
        borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
      ),
      child: Text(
        empty ? l.stockStatusEmpty : l.stockStatusLow,
        style: Theme.of(context).textTheme.bodySmall!.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: empty ? c.red : c.warnInk,
        ),
      ),
    );
  }
}

/// Eine breite Taste mit Plus (oder [icon]) in ruhiger Fläche, 56 dp hoch;
/// [prominent] in der hellen Akzentfarbe.
class StockAddButton extends StatelessWidget {
  const StockAddButton({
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
    final fg = prominent ? c.accentInk : c.ink;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.smallActionHeight,
        ),
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXl),
        decoration: BoxDecoration(
          color: prominent ? c.accentSoft : c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: fg),
            const SizedBox(width: KassaTokens.spaceMd),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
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

/// Eine Fläche für "noch nichts da": Überschrift, Satz, darunter [action].
class StockEmpty extends StatelessWidget {
  const StockEmpty({
    super.key,
    required this.title,
    required this.body,
    this.action,
  });

  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(KassaTokens.spaceHuge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.package, size: 40, color: c.ink2),
              const SizedBox(height: KassaTokens.spaceXl),
              Text(
                title,
                textAlign: TextAlign.center,
                style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: KassaTokens.spaceMd),
              Text(
                body,
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(fontSize: 15, color: c.ink2),
              ),
              if (action != null) ...[
                const SizedBox(height: KassaTokens.spaceXxl),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
