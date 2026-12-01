// Stufe 4b-2a (Spec 5.2): die Zeilen zu Zahlungen dieses Handgeräts über den
// Tischen, und was eine Zahlung im Zweifel an ihrer Bestellung sperrt.
//
// Jede Zahlung, die das Handgerät festgehalten hat und die der Kellner noch
// nicht bestätigt hat, steht als Zeile da, bis sie geklärt und bestätigt
// ist: "bezahlt" bis "Fertig" auf "Bezahlt" (so geht kein Rückgeld
// verloren), "nicht bezahlt" und "an der Kassa nachsehen" bis "Verstanden".
// Eine Zahlung im Zweifel hat keine Taste: Sie klärt sich von selbst.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/handheld_payment_repository.dart' show HandheldPaymentState;
import '../../domain/order.dart' show OrderKind;
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import 'handheld_commands.dart' show handheldPlaceName;
import 'handheld_payments.dart';

/// Was eine Zahlung dieses Geräts an einer Bestellung sperrt.
enum HandheldPayLock {
  /// Nichts: Zahlen und Bestellen gehen.
  none,

  /// Eine Zahlung ist im Zweifel oder unterwegs.
  doubt,

  /// Eine Zahlung ist älter als sechs Stunden und der Kassa unbekannt; bis
  /// "Verstanden" bleibt die Bestellung gesperrt, damit sie nicht zweimal
  /// bezahlt wird.
  check,
}

/// Was die Zahlungen [payments] an der Bestellung [orderId] oder am Tisch
/// [table] für die angemeldete Person [staffId] sperren (Spec 5.2: "An
/// diesem Tisch lässt sich an diesem Handgerät solange nichts zahlen und
/// nichts bestellen").
///
/// - Im Zweifel (`sent`) sperrt eine Zahlung für jede Person am Gerät, an
///   ihrer Bestellung und an ihrem Tisch, auch wenn die Kassa die
///   Bestellung schon abgeschlossen hat und der Tisch frei aussieht:
///   Vielleicht ist genau diese Zahlung gebucht. Sie klärt sich von selbst.
/// - Alt und der Kassa unbekannt (`check`) sperrt eine Zahlung nur für die
///   Person, die kassiert hat (nur sie sieht die Zeile und kann
///   "Verstanden" tippen), und nur an ihrer Bestellung, nie nach der Nummer
///   des Tisches: Nach sechs Stunden sitzen dort wahrscheinlich neue Gäste.
HandheldPayLock handheldPayLockOf(
  HandheldPayments payments, {
  String? orderId,
  int? table,
  String? staffId,
}) {
  if (orderId != null && payments.inDoubt(orderId)) {
    return HandheldPayLock.doubt;
  }
  var lock = HandheldPayLock.none;
  for (final p in payments.open.value) {
    final sameOrder = orderId != null && p.orderId == orderId;
    final sameTable =
        table != null &&
        p.orderKind == OrderKind.table &&
        p.orderNumber == table;
    switch (p.state) {
      case HandheldPaymentState.sent:
        if (sameOrder || sameTable) return HandheldPayLock.doubt;
      case HandheldPaymentState.check:
        if (sameOrder && staffId != null && p.staffId == staffId) {
          lock = HandheldPayLock.check;
        }
      case HandheldPaymentState.paid || HandheldPaymentState.notPaid:
        break;
    }
  }
  return lock;
}

/// Der Satz zu [lock] über dem Balken der Bestellung [place] ("Tisch 5");
/// null ohne Sperre.
String? handheldPayLockText(L10n l, HandheldPayLock lock, String place) =>
    switch (lock) {
      HandheldPayLock.none => null,
      HandheldPayLock.doubt => l.handheldPayInDoubt,
      HandheldPayLock.check => l.handheldPayLineCheck(place),
    };

/// So viele Zeilen stehen über den Tischen, bevor "+ n weitere" kommt.
const handheldPaidLinesShown = 3;

/// Die Zeilen der Zahlungen [payments] (die älteste zuerst), höchstens
/// [handheldPaidLinesShown]; darunter "+ n weitere" (`hh-pay-line-more`), das
/// alle zeigt. Ohne Zahlungen nichts.
class HandheldPaidLines extends StatefulWidget {
  const HandheldPaidLines({
    super.key,
    required this.payments,
    required this.onShow,
    required this.onOk,
  });

  final List<HandheldPayment> payments;

  /// "Beleg zeigen" bei einer gebuchten Zahlung.
  final void Function(HandheldPayment payment) onShow;

  /// "Verstanden" bei "nicht bezahlt" oder "an der Kassa nachsehen".
  final void Function(HandheldPayment payment) onOk;

  @override
  State<HandheldPaidLines> createState() => _HandheldPaidLinesState();
}

class _HandheldPaidLinesState extends State<HandheldPaidLines> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final payments = widget.payments;
    if (payments.isEmpty) return const SizedBox.shrink();
    final hidden = _all ? 0 : payments.length - handheldPaidLinesShown;
    final shown = hidden > 0
        ? payments.take(handheldPaidLinesShown).toList()
        : payments;
    return Column(
      key: const Key('hh-pay-lines'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, p) in shown.indexed) ...[
          if (i > 0) const SizedBox(height: KassaTokens.spaceSm),
          HandheldPaidLine(
            key: Key('hh-pay-line-${p.receiptId}'),
            payment: p,
            onShow: () => widget.onShow(p),
            onOk: () => widget.onOk(p),
          ),
        ],
        if (hidden > 0) ...[
          const SizedBox(height: KassaTokens.spaceSm),
          _MoreButton(count: hidden, onTap: () => setState(() => _all = true)),
        ],
      ],
    );
  }
}

/// Eine Zeile zu einer Zahlung (`hh-pay-line-<receiptId>` setzt, wer sie
/// zeigt):
/// - im Zweifel: "Tisch 5: Ob die Zahlung gebucht ist, …", ohne Taste;
/// - gebucht: "Tisch 5: bezahlt. Rückgeld 1,60 €" mit "Beleg zeigen"
///   (`hh-pay-line-show`);
/// - nicht gebucht: "Tisch 5 ist noch nicht bezahlt. …" mit "Verstanden"
///   (`hh-pay-line-ok`);
/// - alt und der Kassa unbekannt: "Bitte an der Kassa nachsehen, ob Tisch 5
///   bezahlt ist." mit "Verstanden".
class HandheldPaidLine extends StatelessWidget {
  const HandheldPaidLine({
    super.key,
    required this.payment,
    required this.onShow,
    required this.onOk,
  });

  final HandheldPayment payment;
  final VoidCallback onShow;
  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final style = Theme.of(context).textTheme;
    final p = payment;
    final place = handheldPlaceName(l, p.orderKind, p.orderNumber);
    final paid = p.state == HandheldPaymentState.paid;
    final change = p.changeCents ?? (p.givenCents - p.dueCents);
    final (text, icon) = switch (p.state) {
      HandheldPaymentState.sent => (
        l.handheldPayLineSent(place),
        LucideIcons.hourglass,
      ),
      HandheldPaymentState.paid => (
        l.handheldPayLinePaid(
          place,
          ltrIsolate(context, formatEuro(change < 0 ? 0 : change)),
        ),
        LucideIcons.check,
      ),
      HandheldPaymentState.notPaid => (
        l.handheldPayLineNotPaid(place),
        LucideIcons.triangleAlert,
      ),
      HandheldPaymentState.check => (
        l.handheldPayLineCheck(place),
        LucideIcons.triangleAlert,
      ),
    };
    final ink = paid ? c.solidInk : c.warnInk;
    final Widget? button = switch (p.state) {
      HandheldPaymentState.sent => null,
      HandheldPaymentState.paid => _LineButton(
        key: const Key('hh-pay-line-show'),
        label: l.handheldPayLineShow,
        icon: LucideIcons.receiptText,
        onTap: onShow,
        onSolid: true,
      ),
      HandheldPaymentState.notPaid ||
      HandheldPaymentState.check => _LineButton(
        key: const Key('hh-pay-line-ok'),
        label: l.handheldPayLineOk,
        icon: LucideIcons.check,
        onTap: onOk,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap,
        ),
        padding: EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXl,
          KassaTokens.spaceXs,
          button == null ? KassaTokens.spaceXl : KassaTokens.spaceXs,
          KassaTokens.spaceXs,
        ),
        decoration: BoxDecoration(
          color: paid ? c.solid : c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: ink),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: KassaTokens.spaceSm,
                ),
                child: Text(
                  text,
                  style: style.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    color: ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            if (button != null) ...[
              const SizedBox(width: KassaTokens.spaceMd),
              button,
            ],
          ],
        ),
      ),
    );
  }
}

/// Die Taste in einer Zeile, 56 dp. [onSolid]: auf der dunklen Zeile
/// "bezahlt" hell, sonst dunkel.
class _LineButton extends StatelessWidget {
  const _LineButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.onSolid = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool onSolid;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final ink = onSolid ? c.ink : c.solidInk;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minWidth: KassaTokens.handheldMinTap,
          minHeight: KassaTokens.handheldMinTap,
        ),
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceLg),
        decoration: BoxDecoration(
          color: onSolid ? c.card : c.solid,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: ink),
            const SizedBox(width: KassaTokens.spaceSm),
            Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "+ 2 weitere": zeigt alle Zeilen.
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      key: const Key('hh-pay-line-more'),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap,
          minWidth: KassaTokens.handheldMinTap,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXl),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(color: c.line, width: KassaTokens.borderThin),
        ),
        child: Text(
          L10n.of(context).handheldPayLineMore(count),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
            color: c.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
