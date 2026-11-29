// Der Reiter "Bestellungen" im Bereich Bons (Spec 5.9): je Bestellung eine
// Zeile mit Name, Zustand, offener Summe und Uhrzeit. Nur lesen.

import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import 'receipt_list.dart';

/// Wie eine Bestellung in der Liste steht.
enum OrderListState {
  /// Etwas ist offen, oder es gibt nur einen Entwurf.
  open,

  /// Zu Ende, mindestens ein Stück bezahlt.
  paid,

  /// Zu Ende, nichts bezahlt.
  cancelled;

  static OrderListState of(Order order) {
    if (order.state == OrderState.open) return OrderListState.open;
    return order.lines.any((l) => l.paidQuantity > 0)
        ? OrderListState.paid
        : OrderListState.cancelled;
  }

  String label(L10n l) => switch (this) {
    OrderListState.open => l.bonsOrderOpen,
    OrderListState.paid => l.bonsOrderPaid,
    OrderListState.cancelled => l.bonsOrderCancelled,
  };
}

/// Der Zustand als Pille, immer mit Text: offen in der Akzentfarbe, bezahlt
/// ruhig, storniert in Rot.
class OrderStatePill extends StatelessWidget {
  const OrderStatePill(this.state, {super.key, this.onAccent = false});

  final OrderListState state;

  /// Steht auf der Akzentfläche einer gewählten Zeile: "offen" bekommt dann
  /// den Grund der Karte, damit die Pille sichtbar bleibt.
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final (bg, fg) = switch (state) {
      OrderListState.open => (onAccent ? c.card : c.accentSoft, c.accentInk),
      OrderListState.paid => (c.fill, c.ink),
      OrderListState.cancelled => (c.spicyBg, c.spicyFg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KassaTokens.spaceLg,
        vertical: KassaTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
      ),
      child: Text(
        state.label(L10n.of(context)),
        maxLines: 1,
        style: Theme.of(context).textTheme.labelLarge!
            .copyWith(fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Die Liste der Bestellungen als Karte, in der Reihenfolge von [orders]
/// (die neueste zuerst). Ein Tipp wählt eine Bestellung.
class OrderList extends StatelessWidget {
  const OrderList({
    super.key,
    required this.orders,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Order> orders;
  final String? selectedId;
  final ValueChanged<Order> onSelect;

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
      child: ClipRRect(
        borderRadius: radius,
        child: orders.isEmpty
            ? Align(
                alignment: AlignmentDirectional.topStart,
                child: Padding(
                  padding: const EdgeInsets.all(KassaTokens.spaceHuge),
                  child: Text(
                    L10n.of(context).bonsOrdersNone,
                    style: Theme.of(context).textTheme.bodyMedium!
                        .copyWith(fontWeight: FontWeight.w600, color: c.ink2),
                  ),
                ),
              )
            : ListView.builder(
                key: const Key('order-list'),
                itemCount: orders.length,
                itemBuilder: (context, i) {
                  final o = orders[i];
                  return _OrderRow(
                    key: Key('order-row-${o.id}'),
                    order: o,
                    selected: o.id == selectedId,
                    onTap: () => onSelect(o),
                  );
                },
              ),
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    super.key,
    required this.order,
    required this.selected,
    required this.onTap,
  });

  final Order order;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    const gap = SizedBox(width: KassaTokens.spaceXxl);
    return Pressable(
      onTap: onTap,
      selected: selected,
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
            Expanded(
              child: Text(
                orderPlaceName(l, order.kind, order.number),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w800,
                  color: c.ink,
                ),
              ),
            ),
            gap,
            Ltr(
              child: Text(
                receiptTime(order.openedAt),
                maxLines: 1,
                style: text.bodyMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                  color: c.ink2,
                ),
              ),
            ),
            gap,
            OrderStatePill(OrderListState.of(order), onAccent: selected),
            gap,
            Ltr(
              child: Text(
                formatEuro(order.openCents),
                maxLines: 1,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w800,
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
