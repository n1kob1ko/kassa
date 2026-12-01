// Stufe 4b-1 (Spec 5.3): das Blatt "Neu" am Handgerät. Es steht über der
// Karte, unter dem Balken mit "Bestellen" (der so immer zu sehen bleibt):
// je Zeile Minus, Menge, Plus und "Entfernen"; bei eingeschalteten Gängen
// die Trennlinien und "Nächster Gang" wie an der Kassa. Kein Rabatt, kein
// freier Betrag, kein Pfand zurück, kein Gutschein.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/cart.dart';
import '../../domain/order.dart' show maxCourse;
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../orders/order_panel.dart' show CourseDivider;

/// Das Blatt (`hh-new-sheet`). Je Zeile (`hh-line-<lineId>`): Minus
/// (`hh-line-minus-…`, bis 1), Plus (`hh-line-plus-…`) und "Entfernen"
/// (`hh-line-remove-…`). Ausverkaufte Zeilen ([soldOut]) sind markiert
/// (`hh-line-soldout-…`). Mit [courses] stehen die Trennlinien
/// (`hh-course-<n>`) und "Nächster Gang" (`hh-next-course`) da. Mit
/// [locked] (ein Auftrag ist unterwegs) nimmt nichts einen Tipp. Schließen:
/// `hh-new-close` oder nach unten wischen.
class HandheldNewSheet extends ConsumerWidget {
  const HandheldNewSheet({
    super.key = const Key('hh-new-sheet'),
    required this.cart,
    required this.soldOut,
    required this.courses,
    required this.courseCalled,
    required this.locked,
    required this.onQuantity,
    required this.onRemove,
    required this.onNextCourse,
    required this.onRemoveOpenCourse,
    required this.onClose,
  });

  final Cart cart;
  final Set<String> soldOut;
  final bool courses;

  /// Der zuletzt abgerufene Gang der Bestellung (1 ohne Bestellung).
  final int courseCalled;
  final bool locked;
  final void Function(String lineId, int quantity) onQuantity;
  final ValueChanged<CartLine> onRemove;
  final VoidCallback onNextCourse;
  final VoidCallback onRemoveOpenCourse;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final count = cart.lines.fold<int>(0, (s, x) => s + x.quantity);
    // Die offene letzte Trennlinie: nach ihr liegt noch nichts.
    final openCourse =
        cart.course > 0 && !cart.lines.any((x) => x.course == cart.course);
    final lastCourse = courseCalled > cart.course ? courseCalled : cart.course;
    final rows = <Widget>[
      if (cart.isEmpty && !openCourse)
        Padding(
          padding: const EdgeInsets.all(KassaTokens.spaceXxl),
          child: Text(
            l.orderNewEmpty,
            style: text.bodyLarge!.copyWith(color: c.ink2),
          ),
        ),
      for (final (i, line) in cart.lines.indexed) ...[
        if (line.course > 0 &&
            (i == 0 || cart.lines[i - 1].course != line.course))
          CourseDivider(
            key: Key('hh-course-${line.course}'),
            course: line.course,
            tapSize: KassaTokens.handheldMinTap,
          ),
        _LineRow(
          key: Key('hh-line-${line.lineId}'),
          line: line,
          soldOut: soldOut.contains(line.item.id),
          locked: locked,
          onQuantity: (q) => onQuantity(line.lineId, q),
          onRemove: () => onRemove(line),
        ),
      ],
      if (openCourse)
        CourseDivider(
          key: Key('hh-course-${cart.course}'),
          course: cart.course,
          tapSize: KassaTokens.handheldMinTap,
          onRemove: locked ? null : onRemoveOpenCourse,
        ),
      // Wie an der Kassa; ein leeres "Neu" hat keine Trennlinie.
      if (courses && lastCourse < maxCourse && !cart.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            KassaTokens.spaceXl,
            KassaTokens.spaceXl,
            KassaTokens.spaceXl,
            KassaTokens.spaceXl,
          ),
          child: PrimaryButton(
            key: const Key('hh-next-course'),
            label: l.courseNext,
            icon: LucideIcons.chevronsDown,
            filled: false,
            labelSize: 16,
            height: KassaTokens.handheldMinTap,
            onPressed: locked || !cart.canNextCourse(courseCalled)
                ? null
                : onNextCourse,
          ),
        ),
    ];
    return GestureDetector(
      // Nach unten wischen schließt das Blatt.
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 200) onClose();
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
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                KassaTokens.spaceXxl,
                KassaTokens.spaceXs,
                KassaTokens.spaceXs,
                KassaTokens.spaceXs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      cart.isEmpty ? l.orderNew : '${l.orderNew} · $count',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Pressable(
                    key: const Key('hh-new-close'),
                    onTap: onClose,
                    semanticLabel: l.handheldPairClose,
                    child: SizedBox(
                      width: KassaTokens.handheldMinTap,
                      height: KassaTokens.handheldMinTap,
                      child: Icon(
                        LucideIcons.chevronDown,
                        size: 26,
                        color: c.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: KassaTokens.borderThin, color: c.line),
            Flexible(
              child: ListView(
                key: const Key('hh-new-lines'),
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: rows,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eine Zeile in "Neu": Name, Extras, Preis; Minus, Menge, Plus, Entfernen.
class _LineRow extends ConsumerWidget {
  const _LineRow({
    super.key,
    required this.line,
    required this.soldOut,
    required this.locked,
    required this.onQuantity,
    required this.onRemove,
  });

  final CartLine line;
  final bool soldOut;
  final bool locked;
  final ValueChanged<int> onQuantity;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final menuText = ref.watch(menuTextProvider);
    final id = line.lineId;
    final name = menuText(line.item.name);
    final options = line.options.map((o) => menuText(o.name));
    final q = line.quantity;
    return Container(
      constraints: const BoxConstraints(minHeight: KassaTokens.handheldMinTap),
      padding: const EdgeInsetsDirectional.fromSTEB(
        KassaTokens.spaceXxl,
        KassaTokens.spaceSm,
        KassaTokens.spaceSm,
        KassaTokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: soldOut ? c.warnBg : null,
        border: Border(
          bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                if (options.isNotEmpty)
                  Text(
                    options.join(l.uiListSeparator),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall!.copyWith(
                      height: 1.2,
                      color: c.ink2,
                    ),
                  ),
                if (soldOut)
                  Text(
                    l.soldOutLabel,
                    key: Key('hh-line-soldout-$id'),
                    style: text.labelLarge!.copyWith(
                      fontWeight: FontWeight.w800,
                      color: c.warnInk,
                    ),
                  )
                else
                  Ltr(
                    child: Text(
                      formatEuro(line.goodsCents),
                      style: text.bodyMedium!.copyWith(
                        color: c.ink2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          _Step(
            key: Key('hh-line-minus-$id'),
            icon: LucideIcons.minus,
            label: l.kassaOneLess(name),
            onTap: locked || q <= 1 ? null : () => onQuantity(q - 1),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 32),
            child: Text(
              '$q',
              textAlign: TextAlign.center,
              style: text.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _Step(
            key: Key('hh-line-plus-$id'),
            icon: LucideIcons.plus,
            label: l.kassaOneMore(name),
            onTap: locked || q >= maxQuantity ? null : () => onQuantity(q + 1),
          ),
          _Step(
            key: Key('hh-line-remove-$id'),
            icon: LucideIcons.trash2,
            label: l.discountRemove,
            color: c.red,
            onTap: locked ? null : onRemove,
          ),
        ],
      ),
    );
  }
}

/// Eine Taste in der Zeile, 56 dp für den Daumen.
class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox(
        width: KassaTokens.handheldMinTap,
        height: KassaTokens.handheldMinTap,
        child: Center(
          child: Container(
            width: KassaTokens.drawnControlHeight,
            height: KassaTokens.drawnControlHeight,
            decoration: BoxDecoration(
              color: c.fill,
              borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
            ),
            child: Icon(icon, size: 20, color: color ?? c.ink),
          ),
        ),
      ),
    );
  }
}
