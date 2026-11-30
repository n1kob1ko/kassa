// "Getrennt" zahlen (Spec 5.6): die offenen Stück einer Bestellung auf zwei
// Spalten aufteilen, links "Am Tisch", rechts "Diese Rechnung".

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/cart.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../kassa/cart_panel.dart' show IncludedRow, TotalRow, TotalsBlock;
import 'ordered_lines.dart';

/// Der Bildschirm "Getrennt zahlen" (`split-screen`) für die offenen Stück
/// von [order], über die ganze Breite.
///
/// Links "Am Tisch" (`split-table`), rechts "Diese Rechnung" (`split-bill`).
/// Jede Zeile (`split-table-<lineId>`, `split-bill-<lineId>`) zeigt die
/// Menge in ihrer Spalte, Name, Optionen und den Betrag dieser Stück ohne
/// Pfand, wie am Bon. Ein Tipp links legt ein Stück nach rechts, ein Tipp
/// rechts eines zurück; Mengen und Summen ändern sich sofort, die Zeile,
/// die ein Stück bekommt, gleitet kurz von der anderen Seite herein (nicht
/// bei "Bewegung reduzieren"). "Alles" (`split-take-all`) legt den Rest
/// nach rechts. Unter jeder Spalte steht ihre Summe mit Pfand
/// (`split-table-total`, `split-bill-total`), darunter "davon Pfand", wenn
/// Pfand dabei ist.
///
/// "Weiter" (`split-continue`) ist gesperrt, solange rechts nichts liegt;
/// sonst ruft es [onContinue] mit dem Bon für genau diese Stück
/// ([Cart.forOrder], in der Reihenfolge der Bestellung). "Zurück"
/// (`split-back`, [onBack]) verwirft die Auswahl. Der Bildschirm ändert an
/// der Bestellung nichts.
class SplitScreen extends ConsumerStatefulWidget {
  const SplitScreen({
    super.key,
    required this.order,
    required this.onContinue,
    required this.onBack,
  });

  final Order order;
  final void Function(Cart orderCart) onContinue;
  final VoidCallback onBack;

  @override
  ConsumerState<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends ConsumerState<SplitScreen> {
  /// Die offenen Zeilen in der Reihenfolge der Bestellung.
  late final List<OrderLine> _lines = widget.order.openLines;
  late OrderSplit _split = OrderSplit(_lines);

  /// Ab dem ersten Tipp: eine neu erscheinende Zeile gleitet herein.
  bool _moved = false;

  void _update(OrderSplit next) => setState(() {
    _split = next;
    _moved = true;
  });

  void _continue() {
    final units = [
      for (final l in _lines)
        if (_split.billQuantity(l.id) > 0)
          (line: l, quantity: _split.billQuantity(l.id)),
    ];
    if (units.isEmpty) return;
    final order = widget.order;
    widget.onContinue(
      Cart.forOrder(CartOrderRef(orderId: order.id, name: order.nameDe), units),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final split = _split;
    final bottom = MediaQuery.paddingOf(context).bottom;
    int deposit(int Function(String id) quantity) =>
        _lines.fold(0, (s, x) => s + quantity(x.id) * x.unitDepositCents);
    final hasDeposit = _lines.any((x) => x.unitDepositCents != 0);
    return ColoredBox(
      key: const Key('split-screen'),
      color: c.ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(order: widget.order, onBack: widget.onBack),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _SplitColumn(
                      key: const Key('split-table'),
                      side: _Side.table,
                      title: l.orderSplitTable,
                      empty: l.orderSplitTableEmpty,
                      lines: _lines,
                      quantityOf: split.tableQuantity,
                      totalCents: split.tableCents,
                      depositCents: deposit(split.tableQuantity),
                      reserveDeposit: hasDeposit,
                      animateIn: _moved,
                      onTap: (id) => _update(split.take(id)),
                      action: PrimaryButton(
                        key: const Key('split-take-all'),
                        label: l.orderSplitTakeAll,
                        icon: directionalIcon(
                          context,
                          ltr: LucideIcons.chevronsRight,
                          rtl: LucideIcons.chevronsLeft,
                        ),
                        filled: false,
                        onPressed:
                            _lines.every((x) => split.tableQuantity(x.id) == 0)
                            ? null
                            : () => _update(split.takeAll()),
                      ),
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceXxl),
                  Expanded(
                    child: _SplitColumn(
                      key: const Key('split-bill'),
                      side: _Side.bill,
                      title: l.orderSplitBill,
                      empty: l.orderSplitBillEmpty,
                      lines: _lines,
                      quantityOf: split.billQuantity,
                      totalCents: split.billCents,
                      depositCents: deposit(split.billQuantity),
                      reserveDeposit: hasDeposit,
                      animateIn: _moved,
                      onTap: (id) => _update(split.giveBack(id)),
                      action: PrimaryButton(
                        key: const Key('split-continue'),
                        label: l.orderSplitContinue,
                        onPressed: split.isEmpty ? null : _continue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Oben: "Zurück", der Name der Bestellung und "Getrennt zahlen".
class _Header extends StatelessWidget {
  const _Header({required this.order, required this.onBack});

  final Order order;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return Container(
      constraints: const BoxConstraints(
        minHeight: KassaTokens.receiptHeaderHeight,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 16, 0),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(
          bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Row(
        children: [
          Pressable(
            key: const Key('split-back'),
            onTap: onBack,
            minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
            child: Container(
              height: KassaTokens.minTap,
              padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 14, 0),
              decoration: BoxDecoration(
                color: c.fill,
                borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    directionalIcon(
                      context,
                      ltr: LucideIcons.chevronLeft,
                      rtl: LucideIcons.chevronRight,
                    ),
                    size: 24,
                    color: c.ink,
                  ),
                  const SizedBox(width: KassaTokens.spaceXs),
                  Text(l.orderSplitBack, style: text.labelLarge),
                ],
              ),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceXl),
          Flexible(
            child: Text(
              switch (order.kind) {
                OrderKind.table => l.tablesTable(order.number),
                OrderKind.counter => l.tablesCounter(order.number),
              },
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.headlineMedium,
            ),
          ),
          const SizedBox(width: KassaTokens.spaceXl),
          Expanded(
            child: Text(
              l.orderSplitTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium!.copyWith(
                fontWeight: FontWeight.w700,
                color: c.ink2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Side { table, bill }

/// Eine Spalte: Überschrift mit der Zahl der Stück, die Zeilen mit Menge
/// über 0, die Summe und unten [action].
class _SplitColumn extends ConsumerWidget {
  const _SplitColumn({
    super.key,
    required this.side,
    required this.title,
    required this.empty,
    required this.lines,
    required this.quantityOf,
    required this.totalCents,
    required this.depositCents,
    required this.reserveDeposit,
    required this.animateIn,
    required this.onTap,
    required this.action,
  });

  final _Side side;
  final String title;
  final String empty;
  final List<OrderLine> lines;
  final int Function(String lineId) quantityOf;
  final int totalCents;
  final int depositCents;

  /// Ob unter der Summe Platz für "davon Pfand" bleibt, auch ohne Pfand in
  /// dieser Spalte (weil die Bestellung Pfand hat).
  final bool reserveDeposit;
  final bool animateIn;
  final ValueChanged<String> onTap;
  final Widget action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final shown = [
      for (final line in lines)
        if (quantityOf(line.id) > 0) line,
    ];
    final count = shown.fold(0, (s, x) => s + quantityOf(x.id));
    final prefix = side == _Side.table ? 'split-table' : 'split-bill';
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(KassaTokens.radiusCard),
        border: Border.all(color: c.line, width: KassaTokens.borderThin),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OrderSectionTitle(label: title, count: count == 0 ? null : count),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Text(
                        empty,
                        style: text.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w400,
                          color: c.ink2,
                        ),
                      ),
                    ),
                  for (final line in shown)
                    _SplitRow(
                      key: Key('$prefix-${line.id}'),
                      slideKey: Key('split-slide-${side.name}-${line.id}'),
                      side: side,
                      quantity: quantityOf(line.id),
                      name: orderedLineName(l, menuText, line),
                      sub: orderedLineSub(l, menuText, line),
                      cents: quantityOf(line.id) * line.unitPriceCents,
                      animateIn: animateIn,
                      onTap: () => onTap(line.id),
                    ),
                ],
              ),
            ),
          ),
          TotalsBlock(
            children: [
              TotalRow(cents: totalCents, amountKey: Key('$prefix-total')),
              if (depositCents != 0 || reserveDeposit) ...[
                const SizedBox(height: KassaTokens.spaceXs),
                // Ohne Pfand in dieser Spalte bleibt die Zeile leer, aber
                // gleich hoch: die Summen beider Spalten stehen auf einer
                // Linie.
                Visibility(
                  visible: depositCents != 0,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: IncludedRow(
                    depositCents: depositCents == 0 ? 1 : depositCents,
                  ),
                ),
              ],
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: action,
          ),
        ],
      ),
    );
  }
}

/// Eine Zeile einer Spalte. Bekommt sie ein Stück (oder erscheint sie neu
/// nach einem Tipp), gleitet sie in [KassaTokens.motionFade] von der Seite
/// der anderen Spalte herein und leuchtet dabei kurz auf; ein neuer Tipp
/// beginnt die Bewegung neu. Bei "Bewegung reduzieren" steht sie still.
class _SplitRow extends StatefulWidget {
  const _SplitRow({
    super.key,
    required this.slideKey,
    required this.side,
    required this.quantity,
    required this.name,
    required this.sub,
    required this.cents,
    required this.animateIn,
    required this.onTap,
  });

  final Key slideKey;
  final _Side side;
  final int quantity;
  final String name;
  final String? sub;
  final int cents;
  final bool animateIn;
  final VoidCallback onTap;

  @override
  State<_SplitRow> createState() => _SplitRowState();
}

class _SplitRowState extends State<_SplitRow>
    with SingleTickerProviderStateMixin {
  /// 1: in Ruhe.
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: KassaTokens.motionFade,
    value: 1,
  );
  late bool _pending = widget.animateIn;

  /// Wie weit die Zeile zu Beginn der Bewegung zur Seite steht.
  static const _distance = 32.0;

  void _arrive() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pending) {
      _pending = false;
      _arrive();
    }
  }

  @override
  void didUpdateWidget(_SplitRow old) {
    super.didUpdateWidget(old);
    if (widget.quantity > old.quantity) _arrive();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Die Rechnung steht am Ende der Zeile: ein Stück für sie kommt vom
    // Anfang her, eines für den Tisch vom Ende.
    final fromStart = widget.side == _Side.bill;
    final sign = (fromStart ? -1.0 : 1.0) * (rtl ? -1.0 : 1.0);
    final sub = widget.sub;
    final tabular = const [FontFeature.tabularFigures()];
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: KassaTokens.orderedQuantityWidth,
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Ltr(
              child: Text(
                '${widget.quantity}×',
                maxLines: 1,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: tabular,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.name, style: text.bodyLarge!.copyWith(height: 1.15)),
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
            ],
          ),
        ),
        const SizedBox(width: KassaTokens.spaceMd),
        Ltr(
          child: Text(
            formatEuro(widget.cents),
            maxLines: 1,
            style: text.bodyLarge!.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: tabular,
            ),
          ),
        ),
        const SizedBox(width: KassaTokens.spaceSm),
        // Wohin ein Tipp das Stück legt.
        Icon(
          directionalIcon(
            context,
            ltr: fromStart ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
            rtl: fromStart ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
          ),
          size: 20,
          color: c.ink2,
        ),
      ],
    );
    return Pressable(
      onTap: widget.onTap,
      // Was die Zeile zeigt, dazu ihre Spalte und was ein Tipp tut.
      semanticLabel: l.orderSplitRow(
        widget.quantity,
        [widget.name, ?sub].join(l.uiListSeparator),
        formatEuro(widget.cents).replaceFirst(' €', ''),
        widget.side == _Side.table ? l.orderSplitTable : l.orderSplitBill,
        widget.side == _Side.table ? l.orderSplitBill : l.orderSplitTable,
      ),
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, child) {
          final t = KassaTokens.motionCurve.transform(_motion.value);
          return Transform.translate(
            key: widget.slideKey,
            offset: Offset(sign * _distance * (1 - t), 0),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: KassaTokens.receiptLineMinHeight,
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(
                KassaTokens.spaceXxl,
                KassaTokens.spaceMd,
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
              ),
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: Color.lerp(c.accentSoft, c.card, t),
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              child: child,
            ),
          );
        },
        child: content,
      ),
    );
  }
}
