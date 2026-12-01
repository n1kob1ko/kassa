// Stufe 4b-1 (Spec 5.3): eine Kachel der Tische am Handgerät. Farben und
// Zeichen wie an der Tischübersicht der Kassa, damit Kellner beides
// wiedererkennen; kleiner, weil drei nebeneinander auf ein Telefon passen.

import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../orders/tables_screen.dart' show TableTileMark;

/// Eine Kachel (Tisch oder Theke). Frei: nur [label], ruhig auf dem Grund.
/// Besetzt ([order]): [label], die zuständige Person, die offene Summe (nicht,
/// solange nichts bestellt ist) und die Zeichen "Kartenzahlung offen",
/// [kitchenMissing] und "2. Gang wartet". Mit [newCount] über 0 trägt sie
/// oben am Ende einen Punkt mit der Zahl der Artikel unter "Neu" dieses
/// Geräts ([newKey]). Ohne [onTap] (Kartenzahlung offen) bleibt sie lesbar.
class HandheldTableTile extends StatelessWidget {
  const HandheldTableTile({
    super.key,
    required this.label,
    required this.name,
    required this.onTap,
    this.order,
    this.kitchenMissing,
    this.newCount = 0,
    this.newKey,
  });

  /// Was groß auf der Kachel steht: die Nummer des Tischs ("5") oder der
  /// Name an der Theke ("Theke 1").
  final String label;

  /// Der ganze Name für Vorlese-Hilfen ("Tisch 5").
  final String name;
  final VoidCallback? onTap;
  final Order? order;

  /// Der Text des Zeichens "Küchenbon fehlt"; null, wenn keiner fehlt.
  final String? kitchenMissing;
  final int newCount;
  final Key? newKey;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final o = order;
    final minHeight = MediaQuery.textScalerOf(
      context,
    ).scale(KassaTokens.handheldTileMinHeight);
    final labelStyle = text.titleLarge!.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.15,
      color: o == null ? c.ink2 : c.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final marks = o == null ? const <_Mark>[] : _marks(l, o, kitchenMissing);
    final showSum = o != null && o.lines.isNotEmpty;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          // Platz für den Punkt "Neu" oben am Ende.
          padding: EdgeInsetsDirectional.only(
            end: newCount > 0 ? KassaTokens.handheldNewDot : 0,
          ),
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: labelStyle,
          ),
        ),
        if (o != null) ...[
          const SizedBox(height: KassaTokens.spaceXxs),
          Text(
            o.ownerName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall!.copyWith(
              fontWeight: FontWeight.w600,
              color: c.ink2,
            ),
          ),
        ],
        if (showSum) ...[
          const SizedBox(height: KassaTokens.spaceXxs),
          // Der Betrag steht in jeder Sprache von links nach rechts, bricht
          // nie um und wird bei großen Summen kleiner statt abgeschnitten.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Ltr(
              child: Text(
                formatEuro(o.openCents),
                maxLines: 1,
                softWrap: false,
                style: text.titleMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
        if (marks.isNotEmpty) ...[
          const SizedBox(height: KassaTokens.spaceSm),
          Wrap(
            spacing: KassaTokens.spaceXs,
            runSpacing: KassaTokens.spaceXs,
            children: [
              for (final m in marks)
                TableTileMark(
                  label: m.label,
                  compact: true,
                  bg: switch (m.kind) {
                    _MarkKind.locked => c.solid,
                    _MarkKind.kitchen => c.warnBg,
                    _MarkKind.waiting => c.accent,
                  },
                  fg: switch (m.kind) {
                    _MarkKind.locked => c.solidInk,
                    _MarkKind.kitchen => c.warnInk,
                    _MarkKind.waiting => c.onAccent,
                  },
                ),
            ],
          ),
        ],
      ],
    );

    return Pressable(
      onTap: onTap,
      dimWhenDisabled: false,
      semanticLabel: [
        name,
        if (o != null) o.ownerName,
        if (showSum) formatEuro(o.openCents),
        for (final m in marks) m.label,
        if (newCount > 0) l.handheldNewCount(newCount),
      ].join('\n'),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceMd,
          vertical: KassaTokens.spaceMd,
        ),
        alignment: AlignmentDirectional.topStart,
        decoration: o == null
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
                border: Border.all(
                  color: c.line,
                  width: KassaTokens.borderButton,
                ),
              )
            : BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
                border: Border.all(color: c.line, width: KassaTokens.borderThin),
                boxShadow: c.cardShadow,
              ),
        child: newCount <= 0
            ? content
            : SizedBox(
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    content,
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      child: _NewDot(key: newKey, count: newCount),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

enum _MarkKind { locked, kitchen, waiting }

typedef _Mark = ({_MarkKind kind, String label});

/// Die drei Zeichen in der Reihenfolge der Kachel an der Kassa.
List<_Mark> _marks(L10n l, Order o, String? kitchenMissing) => [
  if (o.isLocked) (kind: _MarkKind.locked, label: l.tablesCardPending),
  if (kitchenMissing != null) (kind: _MarkKind.kitchen, label: kitchenMissing),
  if (o.nextWaitingCourse case final course?)
    (kind: _MarkKind.waiting, label: l.courseWaiting(course)),
];

/// Der Punkt mit der Zahl der Artikel unter "Neu".
class _NewDot extends StatelessWidget {
  const _NewDot({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Container(
      constraints: const BoxConstraints(
        minWidth: KassaTokens.handheldNewDot,
        minHeight: KassaTokens.handheldNewDot,
      ),
      padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceSm),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.accent,
        borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
      ),
      child: Ltr(
        child: Text(
          '$count',
          style: Theme.of(context).textTheme.labelLarge!.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.1,
            color: c.onAccent,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
