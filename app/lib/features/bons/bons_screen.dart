import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart' show RegisterKind;
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../domain/order.dart' show Order;
import '../../domain/receipt.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/dates_text.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';
import '../close/settlement_sheet.dart';
import '../login/session.dart';
import 'order_list.dart';
import 'order_log.dart';
import 'receipt_detail.dart';
import 'receipt_list.dart';

/// Die zwei Reiter oben im Bereich Bons (Restaurant, oder Imbiss mit
/// Bestellungen).
enum _BonsTab { receipts, orders }

/// Der Bereich Bons: die Bons des offenen Tages links (neuester zuerst, mit
/// Filter), der gewählte Bon rechts in der festen Spalte. Ein Bon wird hier
/// nie geändert, nur durch einen Storno-Bon storniert.
///
/// Im Restaurant stehen oben zwei Reiter, "Bons" und "Bestellungen"; im
/// Imbiss nur, solange es Bestellungen gibt ([bonsOrdersProvider]), sonst ist
/// der Bildschirm wie in 1.12.0. "Bestellungen" zeigt links die Liste
/// ([OrderList]) und rechts das Protokoll der gewählten ([OrderLog]); ein
/// Tipp auf eine Zahlung zeigt dort ihren Bon mit "Zurück zum Protokoll".
class BonsScreen extends ConsumerStatefulWidget {
  const BonsScreen({super.key});

  @override
  ConsumerState<BonsScreen> createState() => _BonsScreenState();
}

class _BonsScreenState extends ConsumerState<BonsScreen> {
  BonFilter _filter = BonFilter.all;
  String? _selectedId;
  _BonsTab _tab = _BonsTab.receipts;

  /// Die gewählte Bestellung im Reiter "Bestellungen".
  String? _selectedOrderId;

  /// Der Bon, der aus dem Protokoll geöffnet ist, sonst `null`.
  String? _logReceiptId;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final all = ref.watch(todayReceiptsProvider).value;
    final now = ref.watch(clockProvider).now();
    // Der Untertitel nennt den Tag, dessen Bons die Liste zeigt.
    final opened = ref.watch(openDayStreamProvider).value?.openedAt ?? now;
    final isToday =
        opened.year == now.year &&
        opened.month == now.month &&
        opened.day == now.day;
    final dayLabel = l.bonsDayLabel(
      weekdayName(l, opened.weekday),
      opened.day,
      monthName(l, opened.month),
    );
    final newestFirst = [...?all?.reversed];
    // "Gutschein" nur, wenn Gutscheine an sind oder ein Bon des Tages mit
    // Gutschein bezahlt ist; sonst die Filter wie in 1.11.0.
    final settings =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final orders = ref.watch(bonsOrdersProvider).value;
    final tabs =
        settings.registerKind == RegisterKind.restaurant ||
        (orders?.isNotEmpty ?? false);
    final tab = tabs ? _tab : _BonsTab.receipts;
    final withVoucher =
        settings.voucherEnabled ||
        newestFirst.any((r) => r.paymentKinds.contains(PaymentKind.voucher)) ||
        _filter == BonFilter.voucher;
    final filters = [
      for (final f in BonFilter.values)
        if (f != BonFilter.voucher || withVoucher) f,
    ];
    final shown = [
      for (final r in newestFirst)
        if (_filter.matches(r)) r,
    ];
    final subtitleText = isToday ? l.bonsToday(dayLabel) : dayLabel;
    final subtitle = Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text(
        subtitleText,
        key: const Key('bons-day'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: text.labelLarge!.copyWith(
          fontWeight: FontWeight.w600,
          color: c.ink2,
        ),
      ),
    );
    final segmented = Segmented<BonFilter>(
      segments: [for (final f in filters) (f, f.label(l))],
      selected: _filter,
      keyFor: (f) => Key('filter-${f.id}'),
      onSelected: (f) => setState(() => _filter = f),
    );
    Receipt? selected;
    for (final r in newestFirst) {
      if (r.id == _selectedId) selected = r;
    }
    final tabSwitch = Segmented<_BonsTab>(
      segments: [
        (_BonsTab.receipts, l.bonsTabReceipts),
        (_BonsTab.orders, l.bonsTabOrders),
      ],
      selected: tab,
      keyFor: (t) => Key(switch (t) {
        _BonsTab.receipts => 'bons-tab-receipts',
        _BonsTab.orders => 'bons-tab-orders',
      }),
      onSelected: (t) => setState(() => _tab = t),
    );
    if (tab == _BonsTab.orders) {
      return _ordersTab(context, tabSwitch, subtitle, orders, newestFirst);
    }
    // Mit den Reitern ist die Reihe voller: der Filter wischt dann immer.
    final scrollFilters = withVoucher || tabs;
    // "Meine Abrechnung": nur im Restaurant und für eine angemeldete Person.
    final mySettlement =
        settings.registerKind == RegisterKind.restaurant &&
        ref.watch(sessionProvider) != null;
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // "Meine Abrechnung" (nur Restaurant): am Ende der Zeile mit
                // den Filtern, wenn alles Platz hat, sonst in einer Zeile
                // darüber (wie "Allergenliste drucken" unter "Artikel").
                LayoutBuilder(
                  builder: (context, box) {
                    Widget head(Widget? trailing) =>
                        SizedBox(
                          height: KassaTokens.receiptHeaderHeight,
                          child: Row(
                            children: [
                              if (tabs)
                                tabSwitch
                              else
                                Text(l.bonsTitle, style: text.headlineMedium),
                              const SizedBox(width: KassaTokens.spaceLg),
                              if (!scrollFilters) ...[
                                Expanded(child: subtitle),
                                const SizedBox(width: KassaTokens.spaceLg),
                                segmented,
                              ] else
                                // Mit dem fünften Filter (oder den Reitern) passt
                                // der Umschalter bei schmaler Spalte und großer
                                // Schrift nicht immer: dann wischt man ihn.
                                Expanded(
                                  child: LayoutBuilder(
                                    builder: (context, box) => Row(
                                      children: [
                                        Expanded(child: subtitle),
                                        const SizedBox(width: KassaTokens.spaceLg),
                                        ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxWidth: math.max(
                                              0,
                                              box.maxWidth - KassaTokens.spaceLg,
                                            ),
                                          ),
                                          child: SingleChildScrollView(
                                            key: const Key('filter-scroll'),
                                            scrollDirection: Axis.horizontal,
                                            child: segmented,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (trailing != null) ...[
                                const SizedBox(width: KassaTokens.spaceLg),
                                trailing,
                              ],
                            ],
                          ),
                        );
                    if (!mySettlement) return head(null);
                    final button = const _MySettlementButton();
                    // Der Tag muss ganz lesbar bleiben: die Taste steht nur
                    // in der Zeile, wenn Reiter, Tag, Filter und Taste
                    // zusammen Platz haben; sonst darüber.
                    final need =
                        _segmentedWidth(context, [
                          l.bonsTabReceipts,
                          l.bonsTabOrders,
                        ]) +
                        _textWidth(
                          context,
                          subtitleText,
                          text.labelLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ) +
                        _segmentedWidth(context, [
                          for (final f in filters) f.label(l),
                        ]) +
                        _mySettlementWidth(context) +
                        4 * KassaTokens.spaceLg +
                        8;
                    if (need <= box.maxWidth) return head(button);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: button,
                        ),
                        const SizedBox(height: KassaTokens.spaceMd),
                        head(null),
                      ],
                    );
                  },
                ),
                Expanded(
                  child: all == null
                      ? const SizedBox.shrink()
                      : ReceiptList(
                          receipts: shown,
                          selectedId: selected?.id,
                          onSelect: (r) => setState(() => _selectedId = r.id),
                          emptyText: newestFirst.isEmpty
                              ? l.bonsNoneToday
                              : l.bonsNoneForFilter,
                        ),
                ),
              ],
            ),
          ),
        ),
        ReceiptDetail(
          key: ValueKey(selected?.id),
          receipt: selected,
          all: newestFirst,
        ),
      ],
    );
  }

  /// Der Reiter "Bestellungen": links die Liste, rechts das Protokoll der
  /// gewählten Bestellung oder der Bon, der daraus geöffnet ist.
  Widget _ordersTab(
    BuildContext context,
    Widget tabSwitch,
    Widget subtitle,
    List<Order>? orders,
    List<Receipt> today,
  ) {
    final l = L10n.of(context);
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final selectedId =
        orders != null && orders.any((o) => o.id == _selectedOrderId)
        ? _selectedOrderId
        : null;
    final logReceiptId = selectedId == null ? null : _logReceiptId;
    final Widget side;
    if (logReceiptId != null) {
      final receipt = ref.watch(receiptByIdProvider(logReceiptId)).value;
      side = SizedBox(
        width: KassaTokens.receiptColumnWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BonsSideColumn(
              child: Pressable(
                key: const Key('order-log-back'),
                onTap: () => setState(() => _logReceiptId = null),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: KassaTokens.smallActionHeight,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: KassaTokens.spaceXl,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: c.line,
                        width: KassaTokens.borderThin,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        directionalIcon(
                          context,
                          ltr: LucideIcons.chevronLeft,
                          rtl: LucideIcons.chevronRight,
                        ),
                        size: KassaTokens.spaceHuge,
                        color: c.ink,
                      ),
                      const SizedBox(width: KassaTokens.spaceXs),
                      Expanded(
                        child: Text(
                          l.bonsLogBack,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ReceiptDetail(
                key: ValueKey('log-$logReceiptId'),
                receipt: receipt,
                // Ein Bon eines früheren Tages (die Bestellung ist noch offen)
                // steht nicht unter den Bons des Tages.
                all: [
                  ...today,
                  if (receipt != null && !today.any((r) => r.id == receipt.id))
                    receipt,
                ],
              ),
            ),
          ],
        ),
      );
    } else if (selectedId != null) {
      side = OrderLog(
        key: ValueKey(selectedId),
        orderId: selectedId,
        onOpenReceipt: (id) => setState(() => _logReceiptId = id),
      );
    } else {
      side = BonsSideColumn(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(KassaTokens.spaceHuge),
            child: Text(
              l.bonsOrderNothingSelected,
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
                color: c.ink2,
              ),
            ),
          ),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              KassaTokens.spaceXxl,
              0,
              KassaTokens.spaceXxl,
              KassaTokens.spaceXxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: KassaTokens.receiptHeaderHeight,
                  child: Row(
                    children: [
                      tabSwitch,
                      const SizedBox(width: KassaTokens.spaceLg),
                      Expanded(child: subtitle),
                    ],
                  ),
                ),
                Expanded(
                  child: orders == null
                      ? const SizedBox.shrink()
                      : OrderList(
                          orders: orders,
                          selectedId: selectedId,
                          onSelect: (o) => setState(() {
                            _selectedOrderId = o.id;
                            _logReceiptId = null;
                          }),
                        ),
                ),
              ],
            ),
          ),
        ),
        side,
      ],
    );
  }
}

/// Die Breite eines Umschalters ([Segmented]) mit diesen Beschriftungen in
/// einer Zeile, bei der gewählten Schriftgröße.
double _segmentedWidth(BuildContext context, List<String> labels) {
  final style = Theme.of(context).textTheme.labelLarge!.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );
  var width = 6.0 + KassaTokens.spaceXxs * (labels.length - 1);
  for (final label in labels) {
    width += _textWidth(context, label, style) + 28;
  }
  return width;
}

double _textWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

TextStyle _mySettlementStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleLarge!.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w800,
    );

/// Die Breite der Taste "Meine Abrechnung", wenn ihr Text in einer Zeile
/// steht (mit Rand, Symbol und Abstand).
double _mySettlementWidth(BuildContext context) =>
    _textWidth(
      context,
      L10n.of(context).settlementMine,
      _mySettlementStyle(context),
    ) +
    22 +
    KassaTokens.spaceMd +
    2 * KassaTokens.spaceXl +
    2 * KassaTokens.borderStrong;

/// "Meine Abrechnung" (`bons-my-settlement`): öffnet das Blatt "Abrechnung"
/// der angemeldeten Person. Umrandete Taste, mindestens 56 dp hoch.
class _MySettlementButton extends ConsumerWidget {
  const _MySettlementButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final label = L10n.of(context).settlementMine;
    return Pressable(
      key: const Key('bons-my-settlement'),
      onTap: () {
        final me = ref.read(sessionProvider);
        if (me == null) return;
        showSettlementSheet(context, staffId: me.id, staffName: me.name);
      },
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.smallActionHeight,
        ),
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXl),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: Border.all(color: c.ink2, width: KassaTokens.borderStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.clipboardList, size: 22, color: c.ink),
            const SizedBox(width: KassaTokens.spaceMd),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _mySettlementStyle(context).copyWith(color: c.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
