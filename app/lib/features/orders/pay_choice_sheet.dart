// "Zahlen" in der Bestellung (Spec 5.6): zuerst die Wahl "Alles" oder
// "Getrennt", als Blatt in der rechten Spalte.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../kassa/cash_sheet.dart' show PayColumnFrame;
import '../kassa/more_sheet.dart' show SheetHeader;

/// Das Blatt "Zahlen" (`pay-choice`) in der rechten Spalte der Bestellung
/// [order]: "Alles" (`pay-all`, mit dem offenen Betrag, [onAll]) und
/// "Getrennt" (`pay-split`, [onSplit]). "Zurück" (`pay-choice-back`,
/// [onBack]) führt wieder zur Bestellung. Das Blatt ändert nichts.
class PayChoiceSheet extends StatelessWidget {
  const PayChoiceSheet({
    super.key,
    required this.order,
    required this.onAll,
    required this.onSplit,
    required this.onBack,
  });

  final Order order;
  final VoidCallback onAll;
  final VoidCallback onSplit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return PayColumnFrame(
      child: Column(
        key: const Key('pay-choice'),
        children: [
          SheetHeader(
            title: l.orderPay,
            backKey: const Key('pay-choice-back'),
            onBack: onBack,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Choice(
                    key: const Key('pay-all'),
                    icon: LucideIcons.receiptText,
                    title: l.orderPayAll,
                    hint: l.orderPayAllHint,
                    amount: formatEuro(order.openCents),
                    primary: true,
                    onTap: onAll,
                  ),
                  const SizedBox(height: KassaTokens.spaceLg),
                  _Choice(
                    key: const Key('pay-split'),
                    icon: LucideIcons.split,
                    title: l.orderPaySplit,
                    hint: l.orderPaySplitHint,
                    onTap: onSplit,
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

/// Eine große Taste der Wahl: Zeichen, Titel und darunter ein kurzer Satz,
/// am Ende [amount]. [primary] ist die Hauptaktion in der Akzentfarbe.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
    this.amount,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? amount;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final fg = primary ? c.onAccent : c.ink;
    final amount = this.amount;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.mainActionHeight + KassaTokens.spaceHuge,
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXxl,
          KassaTokens.spaceXl,
          KassaTokens.spaceXxl,
          KassaTokens.spaceXl,
        ),
        decoration: BoxDecoration(
          color: primary ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: primary
              ? null
              : Border.all(color: c.line, width: KassaTokens.borderButton),
        ),
        child: Row(
          children: [
            Icon(icon, size: 26, color: fg),
            const SizedBox(width: KassaTokens.spaceXl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: text.headlineMedium!.copyWith(color: fg)),
                  const SizedBox(height: KassaTokens.spaceXxs),
                  Text(
                    hint,
                    style: text.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: primary ? c.onAccent : c.ink2,
                    ),
                  ),
                ],
              ),
            ),
            if (amount != null) ...[
              const SizedBox(width: KassaTokens.spaceXl),
              Ltr(
                child: Text(
                  amount,
                  maxLines: 1,
                  style: text.headlineMedium!.copyWith(
                    color: fg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
