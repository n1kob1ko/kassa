// Stufe 4b-2a (Spec 5.1): "Zahlen" am Handgerät, zuerst die Wahl "Alles"
// oder "Getrennt", über den ganzen Bildschirm (hochkant). Dazu, was die
// Bildschirme beim Zahlen teilen: die Stück einer Zahlung, ihre Summe (wie
// an der Kassa gerechnet), der Kopf mit "Zurück" und die Zeile mit einem
// Satz, der eine Taste sperrt.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/cart.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';

/// Stück einer Zahlung: je bestellte Zeile wie viele, in der Reihenfolge
/// der Bestellung.
typedef HandheldPayUnits = List<({String lineId, int quantity})>;

/// Alle offenen Stück von [order], in der Reihenfolge der Bestellung.
HandheldPayUnits allOpenUnits(Order order) => [
  for (final l in order.openLines) (lineId: l.id, quantity: l.openQuantity),
];

/// Die Summe der Stück [units] von [order], an derselben Stelle gerechnet
/// wie an der Kassa (`Cart.forOrder(...).pricing.dueCents`). null, wenn
/// keine Stück gewählt sind oder sie nicht mehr offen sind.
int? handheldDueCents(Order order, HandheldPayUnits units) {
  if (units.isEmpty) return null;
  final open = {for (final l in order.openLines) l.id: l};
  final lines = <({OrderLine line, int quantity})>[];
  for (final u in units) {
    final line = open[u.lineId];
    if (line == null) return null;
    lines.add((line: line, quantity: u.quantity));
  }
  try {
    return Cart.forOrder(
      CartOrderRef(orderId: order.id, name: order.nameDe),
      lines,
    ).pricing.dueCents;
  } on ArgumentError {
    return null;
  }
}

/// Die Wahl "Zahlen" (`hh-pay-choice`) für die Bestellung mit dem Namen
/// [title] ("Tisch 5"). "Alles" (`hh-pay-all`) zeigt [allCents] und ruft
/// [onAll]; "Getrennt" (`hh-pay-split`) ruft [onSplit]; ohne Rückruf ist die
/// Taste gesperrt. "Zurück" (`hh-pay-back`, auch die Zurück-Geste beim
/// Aufrufer) ruft [onBack]. [message] steht über den Tasten und sagt, warum
/// etwas gesperrt ist (`hh-pay-message`). Die Tasten stehen unten, wo der
/// Daumen ist.
class HandheldPayChoice extends StatelessWidget {
  const HandheldPayChoice({
    super.key = const Key('hh-pay-choice'),
    required this.title,
    required this.allCents,
    required this.onAll,
    required this.onSplit,
    required this.onBack,
    this.message,
  });

  final String title;
  final int allCents;
  final VoidCallback? onAll;
  final VoidCallback? onSplit;
  final VoidCallback onBack;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final message = this.message;
    return ColoredBox(
      color: c.ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HandheldScreenHeader(
            backKey: const Key('hh-pay-back'),
            title: '$title · ${l.orderPay}',
            onBack: onBack,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.all(KassaTokens.spaceXl),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: box.maxHeight - 2 * KassaTokens.spaceXl,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (message != null) ...[
                        HandheldWarnLine(
                          key: const Key('hh-pay-message'),
                          text: message,
                        ),
                        const SizedBox(height: KassaTokens.spaceXl),
                      ],
                      _Choice(
                        key: const Key('hh-pay-all'),
                        icon: LucideIcons.receiptText,
                        title: l.orderPayAll,
                        hint: l.orderPayAllHint,
                        amount: formatEuro(allCents),
                        primary: true,
                        onTap: onAll,
                      ),
                      const SizedBox(height: KassaTokens.spaceXl),
                      _Choice(
                        key: const Key('hh-pay-split'),
                        icon: LucideIcons.split,
                        title: l.orderPaySplit,
                        hint: l.orderPaySplitHint,
                        onTap: onSplit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Eine große Taste der Wahl wie an der Kassa: Zeichen, Titel, darunter ein
/// kurzer Satz, am Ende [amount]. [primary] ist die Hauptaktion.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
    this.amount,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? amount;
  final bool primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final fg = primary ? c.onAccent : c.ink;
    final amount = this.amount;
    return Pressable(
      onTap: onTap,
      semanticLabel: [title, hint, ?amount].join(', '),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldTileMinHeight,
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXxl,
          KassaTokens.spaceXl,
          KassaTokens.spaceXxl,
          KassaTokens.spaceXl,
        ),
        decoration: BoxDecoration(
          color: primary ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: primary
              ? null
              : Border.all(color: c.line, width: KassaTokens.borderButton),
        ),
        child: Row(
          children: [
            Icon(icon, size: KassaTokens.handheldActionIcon, color: fg),
            const SizedBox(width: KassaTokens.spaceXl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: text.titleLarge!.copyWith(
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: KassaTokens.spaceXxs),
                  Text(
                    hint,
                    style: text.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: primary ? c.onAccent : c.ink2,
                    ),
                  ),
                ],
              ),
            ),
            if (amount != null) ...[
              const SizedBox(width: KassaTokens.spaceLg),
              Ltr(
                child: Text(
                  amount,
                  maxLines: 1,
                  style: text.titleLarge!.copyWith(
                    fontWeight: FontWeight.w800,
                    color: fg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Oben auf den Bildschirmen beim Zahlen: "Zurück" ([backKey], mindestens
/// [KassaTokens.handheldMinTap]) und der Titel ("Tisch 5 · Zahlen"), wie in
/// der Bestellung am Handgerät.
class HandheldScreenHeader extends StatelessWidget {
  const HandheldScreenHeader({
    super.key,
    required this.backKey,
    required this.title,
    required this.onBack,
  });

  final Key backKey;
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        KassaTokens.spaceXl,
        KassaTokens.spaceMd,
        KassaTokens.spaceXl,
        KassaTokens.spaceSm,
      ),
      child: Row(
        children: [
          Pressable(
            key: backKey,
            onTap: onBack,
            semanticLabel: l.handheldBack,
            child: Container(
              constraints: const BoxConstraints(
                minWidth: KassaTokens.handheldMinTap,
                minHeight: KassaTokens.handheldMinTap,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                border: Border.all(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
              child: Icon(
                directionalIcon(
                  context,
                  ltr: LucideIcons.arrowLeft,
                  rtl: LucideIcons.arrowRight,
                ),
                size: 22,
                color: c.ink,
              ),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceLg),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.titleLarge!.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ein Satz in `warnBg` mit Warnzeichen, etwa warum eine Taste gesperrt ist
/// ("Bitte an der Kassa kassieren.") oder "Der Tisch hat sich geändert.".
/// Auch der Satz einer Ablehnung über dem Balken der Bestellung (dort mit
/// [maxLines] 4 und dem Zeichen in [iconSize] 20, wie in 1.17.0).
class HandheldWarnLine extends StatelessWidget {
  const HandheldWarnLine({
    super.key,
    required this.text,
    this.maxLines,
    this.iconSize = KassaTokens.handheldIcon,
  });

  final String text;

  /// Höchstens so viele Zeilen, danach "…"; null: alle.
  final int? maxLines;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.triangleAlert,
              size: iconSize,
              color: c.warnInk,
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Text(
                text,
                maxLines: maxLines,
                overflow: maxLines == null ? null : TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: c.warnInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
