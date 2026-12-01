// Stufe 4b-2a (Spec 5.1): "Getrennt" am Handgerät, hochkant. Die offenen
// Stück der Bestellung als eine Liste; ein Tipp auf eine Zeile legt ein
// Stück auf "Dieser Bon", ein Tipp auf die Zahl ("2 von 3") nimmt eines
// zurück. Unten "Dieser Bon: 2 Stück · 18,40 €" und "Weiter". Die Liste
// folgt dem Stand der Kassa: Ist ein gewähltes Stück nicht mehr offen,
// schrumpft die Auswahl, und "Der Tisch hat sich geändert." steht da.

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../orders/ordered_lines.dart' show orderedLineName, orderedLineSub;
import 'handheld_pay_choice.dart';

/// "Getrennt" (`hh-split`) für die offenen Stück von [order], wie sie
/// gerade im Stand der Kassa stehen. [title] ist der Name der Bestellung
/// ("Tisch 5").
///
/// Je offener Zeile eine Reihe (`hh-split-line-<lineId>`, mindestens
/// [KassaTokens.handheldMinTap] hoch) mit der offenen Menge, Name, Extras
/// und Einzelpreis; ein Tipp legt ein Stück dazu, bis alles Offene dieser
/// Zeile liegt. Liegt etwas, steht am Ende "2 von 3"
/// (`hh-split-less-<lineId>`); ein Tipp darauf nimmt eines zurück.
///
/// Unten `hh-split-sum` ("Dieser Bon: 2 Stück", die Summe wie an der Kassa
/// in `hh-split-total`) und "Weiter" (`hh-split-next`): gesperrt bei 0
/// Stück, bei einer Summe von 0 oder darunter (dann mit "Bitte an der
/// Kassa kassieren." in `hh-split-message`) und mit [blocked] (der Satz
/// steht dann dort, wenn es einen gibt). Sonst ruft es [onNext] mit genau
/// den gewählten Stück in der Reihenfolge der Bestellung und ihrer Summe.
/// "Zurück" (`hh-split-back`) ruft [onBack]. Der Bildschirm ändert an der
/// Bestellung nichts.
class HandheldSplitScreen extends ConsumerStatefulWidget {
  const HandheldSplitScreen({
    super.key = const Key('hh-split'),
    required this.order,
    required this.title,
    required this.onNext,
    required this.onBack,
    this.blocked = false,
    this.blockedMessage,
  });

  final Order order;
  final String title;
  final void Function(HandheldPayUnits units, int dueCents) onNext;
  final VoidCallback onBack;
  final bool blocked;
  final String? blockedMessage;

  @override
  ConsumerState<HandheldSplitScreen> createState() =>
      _HandheldSplitScreenState();
}

class _HandheldSplitScreenState extends ConsumerState<HandheldSplitScreen> {
  /// Je Zeile die Stück auf diesem Bon (nur Zeilen mit Stück über 0).
  final _chosen = <String, int>{};

  /// Die Auswahl ist geschrumpft, weil die Kassa etwas geändert hat.
  bool _changed = false;

  @override
  void didUpdateWidget(HandheldSplitScreen old) {
    super.didUpdateWidget(old);
    // Nur was noch offen ist, bleibt gewählt.
    final open = {
      for (final l in widget.order.openLines) l.id: l.openQuantity,
    };
    for (final id in [..._chosen.keys]) {
      final max = open[id] ?? 0;
      if (_chosen[id]! > max) {
        _changed = true;
        if (max == 0) {
          _chosen.remove(id);
        } else {
          _chosen[id] = max;
        }
      }
    }
  }

  void _take(OrderLine line) {
    final q = _chosen[line.id] ?? 0;
    setState(() {
      _changed = false;
      if (q < line.openQuantity) _chosen[line.id] = q + 1;
    });
  }

  void _giveBack(String lineId) {
    final q = _chosen[lineId] ?? 0;
    setState(() {
      _changed = false;
      if (q <= 1) {
        _chosen.remove(lineId);
      } else {
        _chosen[lineId] = q - 1;
      }
    });
  }

  HandheldPayUnits get _units => [
    for (final l in widget.order.openLines)
      if ((_chosen[l.id] ?? 0) > 0) (lineId: l.id, quantity: _chosen[l.id]!),
  ];

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final menuText = ref.watch(menuTextProvider);
    final lines = widget.order.openLines;
    final units = _units;
    final count = units.fold(0, (s, u) => s + u.quantity);
    final due = handheldDueCents(widget.order, units);
    final zero = due != null && due <= 0;
    final canNext = due != null && due > 0 && !widget.blocked;
    final message = widget.blocked
        ? widget.blockedMessage
        : zero
        ? l.handheldPayAtRegister
        : null;
    final style = text.titleMedium!.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: c.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return ColoredBox(
      color: c.ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HandheldScreenHeader(
            backKey: const Key('hh-split-back'),
            title: '${widget.title} · ${l.orderPaySplit}',
            onBack: widget.onBack,
          ),
          if (_changed)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                0,
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
              ),
              child: HandheldWarnLine(
                key: const Key('hh-split-changed'),
                text: l.handheldRefusedChanged,
              ),
            ),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.card,
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              child: ListView(
                key: const Key('hh-split-list'),
                children: [
                  for (final line in lines)
                    _SplitLine(
                      key: Key('hh-split-line-${line.id}'),
                      lessKey: Key('hh-split-less-${line.id}'),
                      open: line.openQuantity,
                      chosen: _chosen[line.id] ?? 0,
                      name: orderedLineName(l, menuText, line),
                      sub: orderedLineSub(l, menuText, line),
                      unitCents: line.unitPriceCents,
                      onTap: () => _take(line),
                      onLess: () => _giveBack(line.id),
                    ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(
              KassaTokens.spaceXl,
              KassaTokens.spaceSm,
              KassaTokens.spaceXl,
              KassaTokens.spaceXl,
            ),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(
                top: BorderSide(color: c.line, width: KassaTokens.borderThin),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: KassaTokens.spaceSm),
                    child: HandheldWarnLine(
                      key: const Key('hh-split-message'),
                      text: message,
                    ),
                  ),
                Container(
                  key: const Key('hh-split-sum'),
                  constraints: const BoxConstraints(
                    minHeight: KassaTokens.handheldMinTap,
                  ),
                  padding: const EdgeInsetsDirectional.only(
                    start: KassaTokens.spaceXs,
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          l.handheldSplitSum(count),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      ),
                      Text(' · ', style: style.copyWith(color: c.ink2)),
                      Ltr(
                        child: Text(
                          formatEuro(due ?? 0),
                          key: const Key('hh-split-total'),
                          maxLines: 1,
                          style: style.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                PrimaryButton(
                  key: const Key('hh-split-next'),
                  label: l.orderSplitContinue,
                  icon: LucideIcons.wallet,
                  solid: true,
                  labelSize: 20,
                  height: KassaTokens.handheldPlaceHeight,
                  onPressed: canNext ? () => widget.onNext(units, due) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Eine offene Zeile: links die offene Menge, dann Name, Extras und
/// Einzelpreis; liegt etwas auf diesem Bon, ist die Zeile hinterlegt und
/// trägt am Ende "2 von 3" (ein Tipp darauf nimmt eines zurück), sonst ein
/// Plus.
class _SplitLine extends StatelessWidget {
  const _SplitLine({
    super.key,
    required this.lessKey,
    required this.open,
    required this.chosen,
    required this.name,
    required this.sub,
    required this.unitCents,
    required this.onTap,
    required this.onLess,
  });

  final Key lessKey;
  final int open;
  final int chosen;
  final String name;
  final String? sub;
  final int unitCents;
  final VoidCallback onTap;
  final VoidCallback onLess;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final sub = this.sub;
    const tabular = [FontFeature.tabularFigures()];
    final picked = chosen > 0;
    final price = formatEuro(unitCents);
    final count = l.handheldSplitCount(chosen, open);
    // Der Bildschirmleser hört die Zeile als eine Taste; "Ein Stück zurück"
    // ist darum eine eigene Aktion an ihr.
    return Semantics(
      customSemanticsActions: picked
          ? {CustomSemanticsAction(label: l.handheldSplitLess): onLess}
          : null,
      child: Pressable(
      onTap: chosen < open ? onTap : null,
      // Ganz gewählt ist die Zeile nicht ausgeschaltet, nur voll.
      dimWhenDisabled: false,
      selected: picked,
      semanticLabel: [
        '$open×',
        name,
        ?sub,
        price,
        if (picked) count,
      ].join(l.uiListSeparator),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : KassaTokens.motionFast,
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap + KassaTokens.spaceXl,
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXl,
          KassaTokens.spaceMd,
          KassaTokens.spaceMd,
          KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: picked ? c.accentSoft : c.card,
          border: Border(
            bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: KassaTokens.orderedQuantityWidth,
              child: Ltr(
                child: Text(
                  '$open×',
                  maxLines: 1,
                  style: text.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    style: text.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: KassaTokens.spaceXxs),
                    Text(
                      sub,
                      style: text.bodySmall!.copyWith(
                        fontWeight: FontWeight.w400,
                        height: 1.2,
                        color: c.ink2,
                      ),
                    ),
                  ],
                  const SizedBox(height: KassaTokens.spaceXxs),
                  Ltr(
                    child: Text(
                      price,
                      maxLines: 1,
                      style: text.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.ink2,
                        fontFeatures: tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            if (picked)
              Pressable(
                key: lessKey,
                onTap: onLess,
                semanticLabel: '$count, ${l.handheldSplitLess}',
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: KassaTokens.handheldMinTap,
                    minHeight: KassaTokens.handheldMinTap,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: KassaTokens.spaceLg,
                  ),
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.minus,
                        size: KassaTokens.handheldIcon,
                        color: c.onAccent,
                      ),
                      const SizedBox(width: KassaTokens.spaceSm),
                      Text(
                        count,
                        maxLines: 1,
                        style: text.titleMedium!.copyWith(
                          fontWeight: FontWeight.w800,
                          color: c.onAccent,
                          fontFeatures: tabular,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                width: KassaTokens.handheldMinTap,
                height: KassaTokens.handheldMinTap,
                child: Icon(
                  LucideIcons.plus,
                  size: KassaTokens.handheldActionIcon,
                  color: c.accentInk,
                ),
              ),
          ],
        ),
      ),
    ),
    );
  }
}
