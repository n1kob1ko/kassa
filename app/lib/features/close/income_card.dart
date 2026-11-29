import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/catalog.dart' show TaxRate;
import '../../domain/day.dart';
import '../../domain/period_report.dart';
import '../../domain/pricing.dart' show TaxLine;
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/tokens.dart';
import '../overview/overview_cards.dart' show OverviewCard;
import 'close_format.dart';
import 'summary_rows.dart';

/// Die Zahlen der Karte "Einnahmen | Steuer": ein Tag oder ein Zeitraum.
class IncomeFigures {
  const IncomeFigures({
    required this.cashCount,
    required this.cashCents,
    required this.cardCount,
    required this.cardCents,
    required this.count,
    required this.revenueCents,
    required this.voidCount,
    required this.voidedCents,
    required this.taxLines,
    required this.depositCents,
    this.discountCount = 0,
    this.discountCents = 0,
    this.cardTipCents = 0,
    this.tipsByStaff = const [],
    this.voucherPaidCents = 0,
    this.voucherSoldCount = 0,
    this.voucherSoldCents = 0,
    this.depositReturnCount = 0,
    this.depositReturnCents = 0,
  });

  factory IncomeFigures.ofDay(DaySummary s) => IncomeFigures(
    cashCount: s.cashReceiptCount,
    cashCents: s.cashRevenueCents,
    cardCount: s.cardReceiptCount,
    cardCents: s.cardRevenueCents,
    count: s.receiptCount,
    revenueCents: s.revenueCents,
    voidCount: s.voidCount,
    voidedCents: s.voidedCents,
    taxLines: s.taxLines,
    depositCents: s.depositCents,
    discountCount: s.discountCount,
    discountCents: s.discountCents,
    cardTipCents: s.cardTipCents,
    tipsByStaff: s.tipsByStaff,
    voucherPaidCents: s.voucherPaidCents,
    voucherSoldCount: s.voucherSoldCount,
    voucherSoldCents: s.voucherSoldCents,
    depositReturnCount: s.depositReturnCount,
    depositReturnCents: s.depositReturnCents,
  );

  factory IncomeFigures.ofPeriod(PeriodReport r) => IncomeFigures(
    cashCount: r.cashReceiptCount,
    cashCents: r.cashRevenueCents,
    cardCount: r.cardReceiptCount,
    cardCents: r.cardRevenueCents,
    count: r.receiptCount,
    revenueCents: r.revenueCents,
    voidCount: r.voidCount,
    voidedCents: r.voidedCents,
    taxLines: r.taxLines,
    depositCents: r.depositCents,
    discountCount: r.discountCount,
    discountCents: r.discountCents,
    cardTipCents: r.cardTipCents,
    tipsByStaff: r.tipsByStaff,
    voucherPaidCents: r.voucherPaidCents,
    voucherSoldCount: r.voucherSoldCount,
    voucherSoldCents: r.voucherSoldCents,
    depositReturnCount: r.depositReturnCount,
    depositReturnCents: r.depositReturnCents,
  );

  final int cashCount;
  final int cashCents;
  final int cardCount;
  final int cardCents;
  final int count;
  final int revenueCents;
  final int voidCount;
  final int voidedCents;
  final List<TaxLine> taxLines;
  final int depositCents;

  /// Bons mit Rabatt und die Summe der Rabatte (positiv).
  final int discountCount;
  final int discountCents;

  /// Trinkgeld der Kartenzahlungen, auch je Person.
  final int cardTipCents;
  final List<StaffTip> tipsByStaff;

  /// Mit Gutschein bezahlt; verkaufte Gutscheine (Anzahl, Summe); Pfand
  /// zurück (Stück, Summe). Alle positiv, ein Storno zieht ab.
  final int voucherPaidCents;
  final int voucherSoldCount;
  final int voucherSoldCents;
  final int depositReturnCount;
  final int depositReturnCents;

  /// Was am Kartenkonto ankommt: Kartenumsatz und Trinkgeld.
  int get cardAccountCents => cardCents + cardTipCents;
}

class IncomeCard extends StatelessWidget {
  const IncomeCard(this.f, {super.key});

  final IncomeFigures f;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final income = _Section(
      title: l.closeIncome,
      rows: [
        SummaryLine(
          label: l.kassaCash,
          middle: bonsLabel(l, f.cashCount),
          amount: formatEuro(f.cashCents),
          amountKey: const Key('income-cash'),
        ),
        SummaryLine(
          label: l.kassaCard,
          middle: bonsLabel(l, f.cardCount),
          amount: formatEuro(f.cardCents),
          amountKey: const Key('income-card'),
        ),
        // Nur, wenn es sie gibt: so ergibt die Spalte von oben nach unten
        // "Gesamt" (bar + Karte + mit Gutschein bezahlt − verkaufte
        // Gutscheine), wie am Ausdruck.
        if (f.voucherPaidCents != 0)
          SummaryLine(
            label: l.closeVoucherPaid,
            amount: formatEuro(f.voucherPaidCents),
            amountKey: const Key('income-voucher-paid'),
          ),
        if (f.voucherSoldCount != 0 || f.voucherSoldCents != 0)
          SummaryLine(
            label: l.closeVoucherSold,
            middle: countText(f.voucherSoldCount),
            amount: formatEuro(-f.voucherSoldCents),
            amountKey: const Key('income-voucher-sold'),
          ),
        SummaryLine(
          label: l.closeTotal,
          middle: bonsLabel(l, f.count),
          amount: formatEuro(f.revenueCents),
          bold: true,
          amountKey: const Key('income-total'),
        ),
        if (f.voidCount > 0)
          SummaryLine(
            label: l.bonsVoided,
            middle: bonsLabel(l, f.voidCount),
            amount: formatEuro(f.voidedCents),
            amountMuted: true,
            amountKey: const Key('left-voided'),
          ),
        // Nur, wo es etwas zu zeigen gibt: Rabatte, Karten-Trinkgeld je
        // Person und was am Kartenkonto ankommt.
        if (f.discountCount != 0 || f.discountCents != 0)
          SummaryLine(
            label: l.closeDiscounts,
            middle: bonsLabel(l, f.discountCount),
            amount: formatEuro(-f.discountCents),
            amountKey: const Key('income-discounts'),
          ),
        if (f.depositReturnCount != 0 || f.depositReturnCents != 0)
          SummaryLine(
            label: l.closeDepositReturn,
            middle: countText(f.depositReturnCount),
            amount: formatEuro(-f.depositReturnCents),
            amountKey: const Key('income-deposit-return'),
          ),
        if (f.tipsByStaff.isNotEmpty) ...[
          SummaryLine(
            label: l.closeCardTip,
            amount: formatEuro(f.cardTipCents),
            amountKey: const Key('income-card-tip'),
          ),
          for (final tip in f.tipsByStaff)
            SummaryLine(
              label: nameIsolateIn(context, tip.staffName),
              amount: formatEuro(tip.cents),
              amountMuted: true,
              amountKey: Key('income-tip-${tip.staffId}'),
            ),
          SummaryLine(
            label: l.closeCardAccount,
            amount: formatEuro(f.cardAccountCents),
            bold: true,
            amountKey: const Key('income-card-account'),
          ),
        ],
      ],
    );
    final vouchers = _TaxLine(
      l.closeTaxVouchers,
      formatEuro(f.voucherSoldCents),
      null,
      grossKey: const Key('tax-vouchers'),
    );
    final tax = _Section(
      title: l.closeTax,
      headers: [l.closeRevenue, l.closeOfWhichVat],
      rows: [
        for (final t in f.taxLines) ...[
          _TaxLine(
            l.closeVatRate(t.rate.percent),
            formatEuro(t.grossCents),
            formatEuro(t.taxCents),
          ),
          // Der Satz 0 bleibt, wie er signiert wird; darunter der Teil der
          // verkauften Gutscheine.
          if (t.rate == TaxRate.zero && f.voucherSoldCents != 0) vouchers,
        ],
        if (f.voucherSoldCents != 0 &&
            !f.taxLines.any((t) => t.rate == TaxRate.zero))
          vouchers,
        if (f.depositCents != 0)
          _TaxLine(l.closeDepositNoVat, formatEuro(f.depositCents), null),
      ],
    );
    return OverviewCard(
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                income,
                const SizedBox(height: KassaTokens.spaceHuge),
                tax,
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: income),
                Container(
                  width: KassaTokens.borderThin,
                  margin: const EdgeInsets.symmetric(
                    horizontal: KassaTokens.spaceHuge,
                  ),
                  color: c.line,
                ),
                Expanded(child: tax),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Karte "Bestellungen" (Restaurant) unter den Summen: offene Bestellungen
/// und was vor der Rechnung storniert wurde. Beides ist kein Geld des Tages
/// oder Zeitraums. Jede Zeile nur, wenn sie nicht 0 ist; ohne Zeile gibt es
/// die Karte nicht (im Imbiss also nie). Mit [hint] steht unter den offenen
/// Bestellungen der Satz, dass sie morgen wieder da sind.
class OrdersCard extends StatelessWidget {
  const OrdersCard({
    super.key,
    this.openCount = 0,
    this.openCents = 0,
    this.cancelledUnits = 0,
    this.cancelledCents = 0,
    this.hint = false,
    required this.cancelledKey,
  });

  factory OrdersCard.ofDay(DaySummary s) => OrdersCard(
    openCount: s.openOrderCount,
    openCents: s.openOrderCents,
    cancelledUnits: s.cancelledBeforeUnits,
    cancelledCents: s.cancelledBeforeCents,
    hint: s.day.isOpen,
    cancelledKey: const Key('close-cancelled-before'),
  );

  factory OrdersCard.ofPeriod(PeriodReport r) => OrdersCard(
    cancelledUnits: r.cancelledBefore?.units ?? 0,
    cancelledCents: r.cancelledBefore?.cents ?? 0,
    cancelledKey: const Key('month-cancelled-before'),
  );

  final int openCount;
  final int openCents;
  final int cancelledUnits;
  final int cancelledCents;
  final bool hint;
  final Key cancelledKey;

  bool get _open => openCount != 0 || openCents != 0;
  bool get _cancelled => cancelledUnits != 0 || cancelledCents != 0;

  /// Ob die Karte etwas zeigt.
  bool get isEmpty => !_open && !_cancelled;

  @override
  Widget build(BuildContext context) {
    if (isEmpty) return const SizedBox.shrink();
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    return OverviewCard(
      child: _Section(
        title: l.closeOrders,
        rows: [
          if (_open) ...[
            SummaryLine(
              key: const Key('close-open-orders'),
              label: l.closeOpenOrders,
              middle: countText(openCount),
              amount: formatEuro(openCents),
              amountMuted: true,
            ),
            if (hint)
              Padding(
                padding: const EdgeInsets.only(
                  top: KassaTokens.spaceSm,
                  bottom: KassaTokens.spaceMd,
                ),
                child: Text(
                  l.closeOpenOrdersHint(openCount),
                  key: const Key('close-open-orders-hint'),
                  style: Theme.of(context).textTheme.bodyMedium!
                      .copyWith(fontWeight: FontWeight.w600, color: c.ink2),
                ),
              ),
          ],
          if (_cancelled)
            SummaryLine(
              key: cancelledKey,
              label: l.closeCancelledBefore,
              middle: countText(cancelledUnits),
              amount: formatEuro(cancelledCents),
              amountMuted: true,
            ),
        ],
      ),
    );
  }
}

class _TaxLine extends StatelessWidget {
  const _TaxLine(this.label, this.gross, this.tax, {this.grossKey});

  final String label;
  final String gross;
  final String? tax;
  final Key? grossKey;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: text.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 100),
            child: Ltr(
              child: Text(
                gross,
                key: grossKey,
                textAlign: ltrAlign(context, TextAlign.end),
                style: text.bodyMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                  color: c.ink2,
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 96),
            child: Ltr(
              child: Text(
                tax ?? '',
                textAlign: ltrAlign(context, TextAlign.end),
                style: text.bodyLarge!.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Titelzeile (mit Spaltenköpfen) und darunter die Zeilen.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows, this.headers});

  final String title;
  final List<String>? headers;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final head = text.bodySmall!.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: c.ink2,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text(title, style: text.titleLarge)),
              if (headers != null) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 100),
                  child: Text(
                    headers![0],
                    textAlign: TextAlign.end,
                    style: head,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 96),
                  child: Text(
                    headers![1],
                    textAlign: TextAlign.end,
                    style: head,
                  ),
                ),
              ],
            ],
          ),
        ),
        ...rows,
      ],
    );
  }
}
