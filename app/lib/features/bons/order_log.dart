// Das Protokoll einer Bestellung im Bereich Bons (Spec 5.9): je Eintrag
// Uhrzeit, Person und ein Satz in der Bediensprache, in der Reihenfolge der
// Einträge. Nur lesen; ein Tipp auf "Bezahlt mit Bon …" öffnet den Bon.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../orders/ordered_lines.dart' show cancelReasonText;
import 'order_list.dart';
import 'receipt_list.dart';

/// Der Satz zu [entry] in der Bediensprache, `null` bei einer unbekannten
/// Art oder Angaben, die sich nicht lesen lassen (dann steht eine neutrale
/// Zeile da). [numbers] sind die Bon-Nummern nach Kennung des Bons aus den
/// Zahlungen desselben Protokolls. Namen von Artikeln bleiben, wie sie
/// bestellt wurden.
String? orderLogSentence(
  BuildContext context,
  OrderLogEntry entry,
  Map<String, int> numbers,
) {
  final l = L10n.of(context);
  final d = entry.details;
  String? lineText(Object? name, Object? quantity) =>
      name is String && quantity is int
      ? '$quantity × ${nameIsolateIn(context, name)}'
      : null;
  String? place(Object? kind, Object? number) {
    if (kind is! String || number is! int) return null;
    final k = OrderKind.values.where((v) => v.wire == kind).firstOrNull;
    return k == null ? null : orderPlaceName(l, k, number);
  }

  String money(int cents) => ltrIsolate(context, formatEuro(cents));

  switch (entry.kind) {
    case null:
      return null;
    case OrderEventKind.opened:
      return l.bonsLogOpened;
    case OrderEventKind.round:
      final round = d['round'];
      final lines = d['lines'];
      if (round is! int || lines is! List) return null;
      final texts = [
        for (final line in lines)
          if (line is Map) lineText(line['name'], line['quantity']),
      ];
      if (texts.isEmpty || texts.contains(null)) return null;
      return l.bonsLogRound(round, texts.join(l.uiListSeparator));
    case OrderEventKind.lineCancelled:
      final line = lineText(d['name'], d['quantity']);
      final wire = d['reason'];
      final reason = CancelReason.values
          .where((r) => r.wire == wire)
          .firstOrNull;
      if (line == null || reason == null) return null;
      return l.bonsLogCancelled(line, cancelReasonText(l, reason));
    case OrderEventKind.interimPrinted:
      final total = d['totalCents'];
      return total is int ? l.bonsLogInterim(money(total)) : null;
    case OrderEventKind.moved:
      final from = place(d['fromKind'], d['fromNumber']);
      final to = place(d['toKind'], d['toNumber']);
      return from == null || to == null ? null : l.bonsLogMoved(from, to);
    case OrderEventKind.paid:
      final number = d['receiptNumber'];
      final total = d['totalCents'];
      return number is int && total is int
          ? l.bonsLogPaid(number, money(total))
          : null;
    case OrderEventKind.paymentVoided:
      final number = numbers[d['receiptId']];
      return number == null ? null : l.bonsLogPaymentVoided(number);
    case OrderEventKind.reopened:
      return l.bonsLogReopened;
    case OrderEventKind.closed:
      return l.bonsLogClosed;
    case OrderEventKind.courseCalled:
      final course = d['course'];
      return course is int ? l.courseCalledLog(course) : null;
    case OrderEventKind.handedOver:
      final from = d['fromName'];
      final to = d['toName'];
      return from is String && to is String
          ? l.orderLogHandedOver(
              nameIsolateIn(context, from),
              nameIsolateIn(context, to),
            )
          : null;
  }
}

/// Die Spalte rechts (392 dp) im Reiter "Bestellungen": oben der Name und
/// der Zustand der Bestellung [orderId], darunter ihr Protokoll. Ein Tipp
/// auf eine Zahlung ruft [onOpenReceipt] mit der Kennung ihres Bons.
class OrderLog extends ConsumerWidget {
  const OrderLog({super.key, required this.orderId, this.onOpenReceipt});

  final String orderId;
  final ValueChanged<String>? onOpenReceipt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final order = ref.watch(orderProvider(orderId)).value;
    final entries = ref.watch(orderLogProvider(orderId)).value ?? const [];
    final numbers = <String, int>{
      for (final e in entries)
        if (e.kind == OrderEventKind.paid &&
            e.details['receiptId'] is String &&
            e.details['receiptNumber'] is int)
          e.details['receiptId'] as String: e.details['receiptNumber'] as int,
    };
    return BonsSideColumn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: KassaTokens.receiptHeaderHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: KassaTokens.spaceXxl,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
            ),
            child: order == null
                ? null
                : Row(
                    children: [
                      Expanded(
                        child: Text(
                          orderPlaceName(l, order.kind, order.number),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineMedium,
                        ),
                      ),
                      const SizedBox(width: KassaTokens.spaceLg),
                      OrderStatePill(OrderListState.of(order)),
                    ],
                  ),
          ),
          Expanded(
            child: ListView(
              key: const Key('order-log'),
              padding: EdgeInsets.zero,
              children: [
                for (final e in entries)
                  _Entry(
                    key: Key('order-log-entry-${e.seq}'),
                    entry: e,
                    sentence:
                        orderLogSentence(context, e, numbers) ?? l.bonsLogOther,
                    onTap: switch ((e.kind, e.details['receiptId'])) {
                      (OrderEventKind.paid, final String id)
                          when onOpenReceipt != null =>
                        () => onOpenReceipt!(id),
                      _ => null,
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    super.key,
    required this.entry,
    required this.sentence,
    required this.onTap,
  });

  final OrderLogEntry entry;
  final String sentence;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final tap = onTap;
    final row = Container(
      constraints: const BoxConstraints(minHeight: KassaTokens.minTap),
      padding: const EdgeInsets.symmetric(
        horizontal: KassaTokens.spaceXxl,
        vertical: KassaTokens.spaceXl,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Ltr(
            child: Text(
              receiptTime(entry.at),
              maxLines: 1,
              style: text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
                color: c.ink2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceXl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sentence,
                  key: entry.kind == OrderEventKind.courseCalled
                      ? Key('log-course-called-${entry.seq}')
                      : null,
                  style: text.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tap == null ? c.ink : c.accentInk,
                  ),
                ),
                const SizedBox(height: KassaTokens.spaceXxs),
                Text(
                  nameIsolateIn(context, entry.staffName),
                  style: text.bodySmall!.copyWith(color: c.ink2),
                ),
              ],
            ),
          ),
          if (tap != null) ...[
            const SizedBox(width: KassaTokens.spaceMd),
            Icon(
              directionalIcon(
                context,
                ltr: LucideIcons.chevronRight,
                rtl: LucideIcons.chevronLeft,
              ),
              size: KassaTokens.spaceHuge,
              color: c.accentInk,
            ),
          ],
        ],
      ),
    );
    return tap == null ? row : Pressable(onTap: tap, child: row);
  }
}

/// Die feste Spalte rechts im Bereich Bons (392 dp), wie beim Detail eines
/// Bons: Karte mit Linie an der Anfangsseite.
class BonsSideColumn extends StatelessWidget {
  const BonsSideColumn({super.key, required this.child});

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
