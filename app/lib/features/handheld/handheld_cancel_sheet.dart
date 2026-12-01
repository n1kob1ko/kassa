// Stufe 4b-1 (Spec 5.3, 5.5): "Stornieren" am Handgerät, als Blatt über
// "Bestellt". Derselbe Inhalt wie an der Kassa: die Zeile, was offen ist,
// die Menge mit Minus und Plus (1 bis offen) und der Grund als große
// Tasten. Ob storniert werden darf, prüft die Kassa; das Blatt schickt nur
// den Auftrag.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../bons/void_question.dart' show BonsActionButton;
import '../orders/cancel_sheet.dart' show cancelLineReasons;
import '../orders/ordered_lines.dart';

/// Das Blatt (`hh-cancel-sheet`) für die bestellte Zeile [line]: Name,
/// Extras, "3 offen", die Menge (`hh-cancel-quantity`) mit Minus
/// (`hh-cancel-minus`) und Plus (`hh-cancel-plus`), die Gründe
/// (`hh-cancel-reason-<name>`) und "Stornieren" (`hh-cancel-confirm`), das
/// erst mit Grund geht und [onConfirm] ruft. Mit [sending] zeigt es "Wird
/// gesendet …" und nimmt keinen Tipp. Schließen: `hh-cancel-close`
/// ([onClose]) oder nach unten wischen.
class HandheldCancelSheet extends ConsumerStatefulWidget {
  const HandheldCancelSheet({
    super.key = const Key('hh-cancel-sheet'),
    required this.line,
    required this.onConfirm,
    required this.onClose,
    this.sending = false,
  });

  final OrderLine line;
  final void Function(int quantity, CancelReason reason) onConfirm;
  final VoidCallback onClose;
  final bool sending;

  @override
  ConsumerState<HandheldCancelSheet> createState() =>
      _HandheldCancelSheetState();
}

class _HandheldCancelSheetState extends ConsumerState<HandheldCancelSheet> {
  int _quantity = 1;
  CancelReason? _reason;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final line = widget.line;
    final open = line.openQuantity;
    final quantity = _quantity.clamp(1, open < 1 ? 1 : open);
    final name = orderedLineName(l, menuText, line);
    final sub = orderedLineSub(l, menuText, line);
    final busy = widget.sending;
    final reason = _reason;
    final label = Theme.of(context).textTheme.bodySmall!.copyWith(
      fontWeight: FontWeight.w700,
      color: c.ink2,
    );
    return GestureDetector(
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 200) widget.onClose();
      },
      child: Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(KassaTokens.radiusXxl),
          ),
          boxShadow: c.cardShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HandheldSheetHeader(
              title: l.orderCancelTitle,
              closeKey: const Key('hh-cancel-close'),
              onClose: widget.onClose,
            ),
            Divider(height: KassaTokens.borderThin, color: c.line),
            Flexible(
              child: AbsorbPointer(
                absorbing: busy,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    KassaTokens.spaceXl,
                    KassaTokens.spaceLg,
                    KassaTokens.spaceXl,
                    KassaTokens.spaceLg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(name, style: text.titleLarge),
                      if (sub != null) ...[
                        const SizedBox(height: KassaTokens.spaceXxs),
                        Text(
                          sub,
                          style: text.bodyMedium!.copyWith(color: c.ink2),
                        ),
                      ],
                      const SizedBox(height: KassaTokens.spaceXs),
                      Text(
                        l.orderCancelOpenCount(open),
                        key: const Key('hh-cancel-open'),
                        style: text.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                          color: c.ink2,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: KassaTokens.spaceXl),
                      Text(l.orderCancelQuantity, style: label),
                      const SizedBox(height: KassaTokens.spaceSm),
                      Row(
                        children: [
                          _StepKey(
                            key: const Key('hh-cancel-minus'),
                            icon: LucideIcons.minus,
                            label: l.kassaOneLess(name),
                            onTap: quantity > 1
                                ? () => setState(() => _quantity = quantity - 1)
                                : null,
                          ),
                          Expanded(
                            child: Ltr(
                              child: Text(
                                '$quantity',
                                key: const Key('hh-cancel-quantity'),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                style: text.headlineMedium!.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          _StepKey(
                            key: const Key('hh-cancel-plus'),
                            icon: LucideIcons.plus,
                            label: l.kassaOneMore(name),
                            onTap: quantity < open
                                ? () => setState(() => _quantity = quantity + 1)
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: KassaTokens.spaceXl),
                      Text(l.orderCancelReason, style: label),
                      const SizedBox(height: KassaTokens.spaceSm),
                      LayoutBuilder(
                        builder: (context, box) {
                          final w = (box.maxWidth - KassaTokens.spaceMd) / 2;
                          return Wrap(
                            spacing: KassaTokens.spaceMd,
                            runSpacing: KassaTokens.spaceMd,
                            children: [
                              for (final r in cancelLineReasons)
                                SizedBox(
                                  width: w,
                                  child: _ReasonKey(
                                    key: Key('hh-cancel-reason-${r.name}'),
                                    label: cancelReasonText(l, r),
                                    selected: reason == r,
                                    onTap: () => setState(() => _reason = r),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                0,
                KassaTokens.spaceXl,
                KassaTokens.spaceLg,
              ),
              child: BonsActionButton(
                key: const Key('hh-cancel-confirm'),
                label: busy ? l.handheldSending : l.orderCancelConfirm,
                height: KassaTokens.handheldPlaceHeight,
                radius: KassaTokens.radiusXl,
                bg: c.red,
                fg: c.card,
                bold: true,
                onTap: reason == null || busy || open < 1
                    ? null
                    : () => widget.onConfirm(quantity, reason),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Der Kopf eines Blatts am Handgerät: Titel und "Schließen" (56 dp).
class HandheldSheetHeader extends StatelessWidget {
  const HandheldSheetHeader({
    super.key,
    required this.title,
    required this.closeKey,
    required this.onClose,
    this.onBack,
    this.backKey,
  });

  final String title;
  final Key closeKey;
  final VoidCallback onClose;

  /// Mit [onBack] steht vorn "Zurück" (eine Ebene höher im Blatt).
  final VoidCallback? onBack;
  final Key? backKey;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    Widget key(Key? k, IconData icon, String label, VoidCallback onTap) =>
        Pressable(
          key: k,
          onTap: onTap,
          semanticLabel: label,
          child: SizedBox(
            width: KassaTokens.handheldMinTap,
            height: KassaTokens.handheldMinTap,
            child: Icon(icon, size: KassaTokens.handheldIcon, color: c.ink),
          ),
        );
    final back = onBack;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        back == null ? KassaTokens.spaceXxl : KassaTokens.spaceXs,
        KassaTokens.spaceXs,
        KassaTokens.spaceXs,
        KassaTokens.spaceXs,
      ),
      child: Row(
        children: [
          if (back != null)
            key(
              backKey,
              directionalIcon(
                context,
                ltr: LucideIcons.arrowLeft,
                rtl: LucideIcons.arrowRight,
              ),
              l.handheldBack,
              back,
            ),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          key(closeKey, LucideIcons.chevronDown, l.handheldPairClose, onClose),
        ],
      ),
    );
  }
}

/// Plus oder Minus, 56 dp; ohne [onTap] grau.
class _StepKey extends StatelessWidget {
  const _StepKey({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: KassaTokens.handheldMinTap,
        height: KassaTokens.handheldMinTap,
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Icon(icon, size: KassaTokens.handheldIcon, color: c.ink),
      ),
    );
  }
}

/// Ein Grund als große Taste, der gewählte in der Akzentfarbe (wie an der
/// Kassa); der Text darf umbrechen.
class _ReasonKey extends StatelessWidget {
  const _ReasonKey({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onTap,
      selected: selected,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceMd,
          vertical: KassaTokens.spaceSm,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: KassaTokens.borderButton,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.2,
            color: selected ? c.onAccent : c.ink,
          ),
        ),
      ),
    );
  }
}
