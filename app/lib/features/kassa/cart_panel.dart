import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/cart.dart';
import '../../domain/pricing.dart';
import '../../domain/voucher.dart' show formatVoucherCode;
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import 'card_availability.dart';
import 'cart_controller.dart';
import 'cart_edits.dart';
import 'cart_line_row.dart';
import 'voucher_redeem_sheet.dart' show VoucherActionButton;

/// Die Bon-Spalte, 392 dp breit: Kopf, Zeilen, Summenblock, Bar und Karte.
/// [canPay] ist `false`, solange etwas zusammengestellt wird. "Karte" ist nur
/// aktiv, wenn das Terminal angemeldet ist, Internet da ist und die Summe
/// mindestens den Kleinstbetrag des Terminals erreicht; sonst nennt eine Zeile
/// unter dem Wort den ersten Grund. [notice] steht über dem Kopf (der
/// Hinweis zum Ausfall der Signatur), [payNotice] über dem Summenblock (der
/// Hinweis nach einer gescheiterten Karte mit Bar-Teil).
///
/// Ein gesetzter Rabatt steht immer da: unter seiner Zeile und im
/// Summenblock. Mit [onLineDiscount] öffnet ein Tipp auf Name, Preis oder
/// Rabatt einer Zeile das Blatt "Rabatt", mit [onReceiptDiscount] steht im
/// Summenblock die Taste "Rabatt". Ist die Summe 0,00 € und der Bon hat einen
/// Rabatt oder "Pfand zurück", steht mit [onFinishFree] statt "Bar" und
/// "Karte" "Abschließen". Liegt die Summe unter 0 (Pfand zurück), steht mit
/// [onPayOut] dort nur "Bar auszahlen" mit dem Betrag.
///
/// Im Kopf steht höchstens eine Taste, auch am leeren Bon: mit
/// [onOpenAmount] "Freier Betrag", mit [onDepositReturn] "Pfand zurück",
/// mit [onVoucher] "Gutschein", mit [onMore] "Mehr" (die Kassa setzt genau
/// eine davon). Ohne alle vier ist der Kopf genau der von 1.10.0. Eine Zeile
/// "Pfand zurück" ist keine Tippfläche für den Rabatt; ihre Menge geht über
/// "Pfand zurück". Eine Gutschein-Zeile auch nicht.
///
/// Mit [onPayVoucher] steht über "Bar" und "Karte" die kleinere Taste
/// "Gutschein" (`pay-voucher`), solange noch etwas zu zahlen ist
/// (`dueCents > 0`) und auf dem Bon kein Gutschein verkauft wird. Je
/// gewähltem Gutschein steht im Summenblock eine Reihe mit seinem Betrag und
/// × zum Entfernen, darunter "Noch zu zahlen"; "Bar", "Karte" und der
/// Kleinstbetrag rechnen dann mit dem, was noch zu zahlen ist. Decken die
/// Gutscheine alles, steht statt "Bar" und "Karte" nur "Mit Gutschein
/// abschließen" ([onFinishVoucher]). Ohne gewählten Gutschein und ohne
/// [onPayVoucher] ist die Spalte genau die von 1.11.0.
///
/// Mit [fixedLines] (Zahl-Ansicht einer Bestellung) sind die Zeilen fest:
/// kein Minus und Plus, im Kopf kein "Bon leeren". Rabatt geht weiter.
class CartPanel extends ConsumerStatefulWidget {
  const CartPanel({
    super.key,
    required this.onPayCash,
    required this.onPayCard,
    this.canPay = true,
    this.notice,
    this.payNotice,
    this.onLineDiscount,
    this.onReceiptDiscount,
    this.onFinishFree,
    this.onOpenAmount,
    this.onDepositReturn,
    this.onVoucher,
    this.onMore,
    this.onPayOut,
    this.onDepositReturnDenied,
    this.onPayVoucher,
    this.onFinishVoucher,
    this.onTables,
    this.fixedLines = false,
  });

  final VoidCallback onPayCash;
  final VoidCallback onPayCard;
  final bool canPay;
  final Widget? notice;
  final Widget? payNotice;

  /// Rabatt für die Zeile mit dieser Kennung; null: keine Tippfläche.
  final ValueChanged<String>? onLineDiscount;

  /// Rabatt auf den ganzen Bon; null: keine Taste "Rabatt".
  final VoidCallback? onReceiptDiscount;

  /// "Abschließen" bei Summe 0,00 € mit Rabatt.
  final VoidCallback? onFinishFree;

  /// Öffnet das Blatt "Freier Betrag"; null: keine Taste im Kopf.
  final VoidCallback? onOpenAmount;

  /// Öffnet das Blatt "Pfand zurück"; null: keine Taste im Kopf.
  final VoidCallback? onDepositReturn;

  /// Öffnet das Blatt "Gutschein"; null: keine Taste im Kopf.
  final VoidCallback? onVoucher;

  /// Öffnet das Blatt "Mehr"; null: keine Taste im Kopf.
  final VoidCallback? onMore;

  /// "Bar auszahlen" bei einer Summe unter 0.
  final VoidCallback? onPayOut;

  /// Die angemeldete Person darf "Pfand zurück" nicht ("Nur Chef"): das Plus
  /// einer Zeile "Pfand zurück" ruft dies, statt sie zu erhöhen.
  final VoidCallback? onDepositReturnDenied;

  /// Öffnet "Gutschein einlösen"; null: keine Taste `pay-voucher`.
  final VoidCallback? onPayVoucher;

  /// "Mit Gutschein abschließen", wenn die gewählten Gutscheine alles decken.
  final VoidCallback? onFinishVoucher;

  /// Zurück zur Übersicht der Tische (Restaurant, "Sofort kassieren"): die
  /// Taste "Tische" vorn im Kopf. null: keine, der Kopf ist der von 1.12.0.
  final VoidCallback? onTables;

  /// Die Zeilen sind fest (aus einer Bestellung): keine Menge ändern, kein
  /// "Bon leeren".
  final bool fixedLines;

  @override
  ConsumerState<CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends ConsumerState<CartPanel> with CartEdits {
  void _pay() {
    dismissToast();
    widget.onPayCash();
  }

  void _payCard() {
    dismissToast();
    widget.onPayCard();
  }

  void _finishFree() {
    dismissToast();
    widget.onFinishFree?.call();
  }

  void _payOut() {
    dismissToast();
    widget.onPayOut?.call();
  }

  void _payVoucher() {
    dismissToast();
    widget.onPayVoucher?.call();
  }

  void _finishVoucher() {
    dismissToast();
    widget.onFinishVoucher?.call();
  }

  /// Die Taste im Kopf: "Freier Betrag", "Pfand zurück", "Gutschein" oder
  /// "Mehr"; null: keine.
  HeadButtonAction? _headAction(L10n l) {
    VoidCallback tap(VoidCallback f) => () {
      dismissToast();
      f();
    };
    if (widget.onMore case final f?) {
      return (
        key: const Key('more-button'),
        label: l.kassaMore,
        icon: LucideIcons.ellipsis,
        onTap: tap(f),
        halfAtMost: false,
      );
    }
    if (widget.onDepositReturn case final f?) {
      return (
        key: const Key('deposit-return-button'),
        label: l.kassaDepositReturn,
        icon: LucideIcons.undo2,
        onTap: tap(f),
        halfAtMost: false,
      );
    }
    if (widget.onVoucher case final f?) {
      return (
        key: const Key('voucher-button'),
        label: l.kassaVoucher,
        icon: LucideIcons.gift,
        onTap: tap(f),
        halfAtMost: false,
      );
    }
    if (widget.onOpenAmount case final f?) {
      return (
        key: const Key('open-amount-button'),
        label: l.openAmountTitle,
        icon: LucideIcons.plus,
        onTap: tap(f),
        halfAtMost: true,
      );
    }
    return null;
  }

  void _clear() => clearWithUndo(L10n.of(context).kassaCartCleared);

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final cart = ref.watch(cartProvider);
    listenCartEdits();
    final controller = ref.read(cartProvider.notifier);
    final l = L10n.of(context);
    final pricing = cart.pricing;
    // Ohne gewählten Gutschein ist das die Summe des Bons.
    final due = pricing.dueCents;
    final card = cart.isEmpty
        ? (enabled: false, reason: null)
        : cardAvailability(ref, context, due);
    final count = cart.lines.fold<int>(0, (sum, l) => sum + l.quantity);
    final tax = taxBreakdown(grossByRate(cart))
        .fold<int>(0, (s, t) => s + t.taxCents);
    // Mit Gutschein bezahlen: nur, solange etwas zu zahlen ist und kein
    // Gutschein verkauft wird.
    final payVoucher =
        widget.onPayVoucher != null &&
        !cart.isEmpty &&
        !cart.hasVoucherSale &&
        cart.totalCents > 0 &&
        due > 0;
    // Die gewählten Gutscheine decken alles.
    final finishVoucher =
        widget.onFinishVoucher != null &&
        cart.vouchers.isNotEmpty &&
        cart.totalCents > 0 &&
        due == 0;
    final onLineDiscount = widget.onLineDiscount;
    final onReceiptDiscount = widget.onReceiptDiscount;
    // Summe 0,00 € durch einen Rabatt oder "Pfand zurück": nichts zu
    // kassieren, nur abschließen.
    final free =
        widget.onFinishFree != null &&
        !cart.isEmpty &&
        cart.totalCents == 0 &&
        (pricing.discountCents > 0 || cart.lines.any((l) => l.isDepositReturn));
    // Summe unter 0: nur bar auszahlen.
    final payOut =
        widget.onPayOut != null && !cart.isEmpty && cart.totalCents < 0;
    return Container(
      width: KassaTokens.receiptColumnWidth,
      decoration: BoxDecoration(
        color: c.card,
        border: BorderDirectional(
          start: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Column(
        children: [
          ?widget.notice,
          _Header(
            count: count,
            empty: cart.isEmpty,
            onClear: widget.fixedLines ? null : _clear,
            action: _headAction(l),
            onTables: switch (widget.onTables) {
              null => null,
              final f => () {
                dismissToast();
                f();
              },
            },
          ),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              child: cart.isEmpty
                  ? const CartEmptyState()
                  : ListView.builder(
                      key: const Key('cart-lines'),
                      itemCount: cart.lines.length,
                      itemBuilder: (context, i) {
                        final line = cart.lines[i];
                        return CartLineRow(
                          key: Key('line-${line.lineId}'),
                          line: line,
                          flash: flash[line.lineId] ?? 0,
                          onQuantity: (q) =>
                              controller.setQuantity(line.lineId, q),
                          onRaiseDenied: widget.onDepositReturnDenied,
                          fixed: widget.fixedLines,
                          discountCents: pricing.lines[i].ownDiscountCents,
                          onDiscount:
                              onLineDiscount == null ||
                                  line.isDepositReturn ||
                                  line.isVoucherSale
                              ? null
                              : () => onLineDiscount(line.lineId),
                        );
                      },
                    ),
            ),
          ),
          ?widget.payNotice,
          _Totals(
            cart: cart,
            taxCents: tax,
            receiptDiscountCents: pricing.receiptDiscountCents,
            onDiscount: cart.isEmpty ? null : onReceiptDiscount,
            onRemoveVoucher: widget.canPay
                ? (id) {
                    dismissToast();
                    controller.removeVoucher(id);
                  }
                : null,
          ),
          if (payVoucher)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                12,
                0,
                12,
                KassaTokens.spaceLg,
              ),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  key: const Key('pay-voucher'),
                  label: l.kassaPayVoucher,
                  icon: LucideIcons.gift,
                  filled: false,
                  height: KassaTokens.smallActionHeight,
                  onPressed: widget.canPay ? _payVoucher : null,
                ),
              ),
            ),
          MainActionPadding(
            child: finishVoucher
                ? SizedBox(
                    width: double.infinity,
                    child: VoucherActionButton(
                      key: const Key('finish-voucher'),
                      label: l.kassaFinishVoucher,
                      onPressed: widget.canPay ? _finishVoucher : null,
                    ),
                  )
                : payOut
                ? SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                      key: const Key('pay-out'),
                      label: l.kassaPayOut(
                        ltrIsolate(context, formatEuro(-cart.totalCents)),
                      ),
                      icon: LucideIcons.banknote,
                      labelSize: 22,
                      height: KassaTokens.mainActionHeight,
                      onPressed: widget.canPay ? _payOut : null,
                    ),
                  )
                : free
                ? SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                      key: const Key('finish-free'),
                      label: l.kassaFinish,
                      icon: LucideIcons.check,
                      labelSize: 22,
                      height: KassaTokens.mainActionHeight,
                      onPressed: widget.canPay ? _finishFree : null,
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          key: const Key('pay-cash'),
                          label: l.kassaCash,
                          icon: LucideIcons.banknote,
                          labelSize: 22,
                          height: KassaTokens.mainActionHeight,
                          onPressed: cart.isEmpty || !widget.canPay
                              ? null
                              : _pay,
                        ),
                      ),
                      const SizedBox(width: KassaTokens.spaceLg),
                      Expanded(
                        child: PrimaryButton(
                          key: const Key('pay-card'),
                          label: l.kassaCard,
                          sublabel: card.reason,
                          icon: LucideIcons.creditCard,
                          solid: true,
                          // Ausgeschaltet ohne Abdunkeln, damit die Zeile lesbar
                          // bleibt.
                          muted: !card.enabled || !widget.canPay,
                          labelSize: 22,
                          height: KassaTokens.mainActionHeight,
                          onPressed: card.enabled && widget.canPay
                              ? _payCard
                              : null,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Eine Taste im Kopf der Bon-Spalte.
/// [halfAtMost]: die Taste nimmt höchstens die Hälfte des Kopfs ("Freier
/// Betrag", wie in 1.11.0); sonst darf sie bis an den Titel "Bon" reichen.
typedef HeadButtonAction = ({
  Key key,
  String label,
  IconData icon,
  VoidCallback onTap,
  bool halfAtMost,
});

class _Header extends StatelessWidget {
  const _Header({
    required this.count,
    required this.empty,
    required this.onClear,
    this.action,
    this.onTables,
  });

  final int count;
  final bool empty;

  /// "Bon leeren"; null: keine Taste.
  final VoidCallback? onClear;

  /// "Freier Betrag", "Pfand zurück", "Gutschein" oder "Mehr"; null: keine.
  final HeadButtonAction? action;

  /// "Tische" vorn im Kopf; null: keine.
  final VoidCallback? onTables;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final titleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        // Neben "Tische" wird es eng: der Titel darf dann kürzen.
        if (onTables == null)
          Text(l.kassaReceipt, style: text.headlineMedium)
        else
          Flexible(
            child: Text(
              l.kassaReceipt,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.headlineMedium,
            ),
          ),
        const SizedBox(width: KassaTokens.spaceLg),
        Flexible(
          child: Text(
            l.kassaItemCount(count),
            key: const Key('cart-count'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall!.copyWith(fontSize: 14, color: c.ink2),
          ),
        ),
      ],
    );
    return SizedBox(
      height: KassaTokens.receiptHeaderHeight,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          onTables == null ? 16 : 8,
          0,
          8,
          0,
        ),
        child: Row(
          children: [
            if (onTables case final onTables?) ...[
              TablesButton(onTap: onTables),
              const SizedBox(width: KassaTokens.spaceLg),
            ],
            Expanded(
              child: switch (action) {
                null => titleRow,
                // Die Taste im Kopf nimmt, was sie braucht: "Freier Betrag"
                // höchstens die Hälfte, die anderen bis an den Titel "Bon";
                // den Rest behalten der Titel und die Zahl der Artikel.
                final action => LayoutBuilder(
                  builder: (context, box) {
                    final half = box.maxWidth / 2;
                    final title = _titleWidth(context, l.kassaReceipt);
                    final room = box.maxWidth - title - KassaTokens.spaceLg;
                    return Row(
                      children: [
                        Expanded(child: titleRow),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: action.halfAtMost || room < half
                                ? half
                                : room,
                          ),
                          child: HeadButton(action: action),
                        ),
                      ],
                    );
                  },
                ),
              },
            ),
            if (onClear case final onClear?)
              Pressable(
                key: const Key('clear-cart'),
                onTap: empty ? null : onClear,
                minTapSize: const Size(0, KassaTokens.minTap),
                child: Container(
                  height: KassaTokens.minTap,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  child: Text(
                    l.kassaClearCart,
                    style: text.labelLarge!.copyWith(color: c.red),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Unter dieser Höhe (Imbiss mit dem Hinweis "Bestellung ist offen" auf dem
/// kleinen Tablet) steht beim leeren Bon nur die Überschrift, ohne Hinweis
/// und mit schmalem Rand: sonst ragt der Text unten heraus.
const _emptyStateRoomyHeight = 120.0;

/// Der leere Bon: "Noch nichts auf dem Bon" mit dem Hinweis darunter.
class CartEmptyState extends StatelessWidget {
  const CartEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final roomy = box.maxHeight >= _emptyStateRoomyHeight;
        return Padding(
          padding: roomy
              ? const EdgeInsets.all(32)
              : const EdgeInsets.all(KassaTokens.spaceXl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.kassaEmptyTitle, style: text.titleLarge),
              if (roomy) ...[
                const SizedBox(height: KassaTokens.spaceMd),
                Text(
                  l.kassaEmptyHint,
                  style: text.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                    color: c.ink2,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({
    required this.cart,
    required this.taxCents,
    this.receiptDiscountCents = 0,
    this.onDiscount,
    this.onRemoveVoucher,
  });

  final Cart cart;
  final int taxCents;
  final int receiptDiscountCents;

  /// × an einer Reihe eines gewählten Gutscheins; null: das × ist grau.
  final ValueChanged<String>? onRemoveVoucher;

  /// Die Taste "Rabatt"; null: keine Taste, die Reihe des Bon-Rabatts ist
  /// keine Tippfläche.
  final VoidCallback? onDiscount;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return TotalsBlock(
      children: [
        if (onDiscount case final onDiscount?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _DiscountButton(onTap: onDiscount),
          ),
        if (cart.discount case final discount?) ...[
          DiscountRow(
            key: const Key('receipt-discount'),
            discount: discount,
            cents: receiptDiscountCents,
            onTap: onDiscount,
          ),
          const SizedBox(height: KassaTokens.spaceXs),
        ],
        TotalRow(cents: cart.totalCents, amountKey: const Key('cart-total')),
        const SizedBox(height: KassaTokens.spaceXs),
        IncludedRow(depositCents: cart.depositCents, taxCents: taxCents),
        // Die gewählten Gutscheine in ihrer Reihenfolge, mit dem, was jeder
        // deckt (0,00 €, wenn der Bon kleiner geworden ist), darunter, was
        // noch zu zahlen ist.
        if (cart.vouchers.isNotEmpty) ...[
          const SizedBox(height: KassaTokens.spaceSm),
          for (final (i, v) in cart.vouchers.indexed)
            AppliedVoucherRow(
              key: Key('applied-voucher-$i'),
              index: i,
              code: v.code,
              cents: _useOf(v.voucherId),
              onRemove: switch (onRemoveVoucher) {
                null => null,
                final f => () => f(v.voucherId),
              },
            ),
          const SizedBox(height: KassaTokens.spaceXs),
          Row(
            key: const Key('due-row'),
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(l.kassaDue, style: text.bodyLarge)),
              const SizedBox(width: KassaTokens.spaceMd),
              Ltr(
                child: Text(
                  formatEuro(cart.pricing.dueCents),
                  key: const Key('due-amount'),
                  maxLines: 1,
                  style: text.titleLarge!.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  int _useOf(String voucherId) {
    for (final u in cart.pricing.voucherUses) {
      if (u.voucherId == voucherId) return u.amountCents;
    }
    return 0;
  }
}

/// Der Summenblock unten in der Spalte: Linie oben, [children] untereinander.
class TotalsBlock extends StatelessWidget {
  const TotalsBlock({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// "Summe" und der große Betrag [cents] ([amountKey]); der Betrag wird bei
/// wenig Platz kleiner.
class TotalRow extends StatelessWidget {
  const TotalRow({super.key, required this.cents, required this.amountKey});

  final int cents;
  final Key amountKey;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(L10n.of(context).kassaTotal, style: text.bodyLarge),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Ltr(
              child: Text(
                formatEuro(cents),
                key: amountKey,
                maxLines: 1,
                style: KassaText.amount(context),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Die kleine Zeile unter der Summe: "inkl. Pfand …" (`cart-deposit`, nur
/// wenn [depositCents] nicht 0 ist) vorn, mit [taxCents] "inkl. MwSt. …"
/// am Ende.
class IncludedRow extends StatelessWidget {
  const IncludedRow({super.key, required this.depositCents, this.taxCents});

  final int depositCents;

  /// null: keine Steuer in der Zeile.
  final int? taxCents;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final small = Theme.of(context).textTheme.bodySmall!
        .copyWith(fontWeight: FontWeight.w400, color: c.ink2);
    final l = L10n.of(context);
    final tax = taxCents;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (depositCents != 0)
          Flexible(
            child: Text(
              l.kassaDepositIncluded(
                ltrIsolate(context, formatEuro(depositCents)),
              ),
              key: const Key('cart-deposit'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          )
        else
          const SizedBox.shrink(),
        if (tax != null) ...[
          const SizedBox(width: KassaTokens.spaceXl),
          Flexible(
            child: Text(
              l.kassaTaxIncluded(ltrIsolate(context, formatEuro(tax))),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ),
        ],
      ],
    );
  }
}

/// Der Rand um die große Taste unten in der Spalte, über der Gestenleiste.
class MainActionPadding extends StatelessWidget {
  const MainActionPadding({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        12,
        0,
        12,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      child: child,
    );
  }
}

/// Ein gewählter Gutschein im Summenblock: "Gutschein 1234 5678", der
/// Betrag, den er deckt, mit Minus, und × zum Entfernen (48 dp).
class AppliedVoucherRow extends StatelessWidget {
  const AppliedVoucherRow({
    super.key,
    required this.index,
    required this.code,
    required this.cents,
    required this.onRemove,
  });

  final int index;
  final String code;
  final int cents;

  /// null: das × ist grau und tut nichts (etwa während etwas zusammengestellt
  /// wird).
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final tabular = const [FontFeature.tabularFigures()];
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: KassaTokens.minTap),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l.voucherWithCode(ltrIsolate(context, formatVoucherCode(code))),
              style: text.bodyLarge!.copyWith(
                color: c.accentInk,
                fontFeatures: tabular,
              ),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceMd),
          Ltr(
            child: Text(
              '\u2212${formatEuro(cents)}',
              key: Key('applied-voucher-amount-$index'),
              maxLines: 1,
              style: text.bodyLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: c.accentInk,
                fontFeatures: tabular,
              ),
            ),
          ),
          Pressable(
            key: Key('applied-voucher-remove-$index'),
            onTap: onRemove,
            semanticLabel: l.discountRemove,
            minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
            child: SizedBox(
              width: KassaTokens.minTap,
              height: KassaTokens.minTap,
              child: Icon(
                LucideIcons.x,
                size: 20,
                color: onRemove == null ? c.ink2 : c.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Die Taste im Kopf der Bon-Spalte ("Freier Betrag", "Pfand zurück" oder
/// "Mehr"): öffnet ihr Blatt.
class HeadButton extends StatelessWidget {
  const HeadButton({super.key, required this.action});

  final HeadButtonAction action;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: action.key,
      onTap: action.onTap,
      minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
      // "Freier Betrag" genau wie in 1.11.0; die anderen Tasten brechen bei
      // großer Schrift in eine zweite Zeile um und wachsen mit ihr.
      child: Container(
        height: action.halfAtMost ? KassaTokens.drawnControlHeight : null,
        constraints: action.halfAtMost
            ? null
            : const BoxConstraints(minHeight: KassaTokens.drawnControlHeight),
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceSm),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(action.icon, size: 18, color: c.ink),
            const SizedBox(width: KassaTokens.spaceXs),
            Flexible(
              child: Text(
                action.label,
                maxLines: action.halfAtMost ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: action.halfAtMost
                    ? text.labelLarge
                    : text.labelLarge!.copyWith(height: 1.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Tische" vorn im Kopf der Bon-Spalte: zurück zur Übersicht. Wie die Taste
/// im Kopf gezeichnet, mit dem Pfeil zurück (in Arabisch gespiegelt).
class TablesButton extends StatelessWidget {
  const TablesButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: const Key('back-to-tables'),
      onTap: onTap,
      minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.drawnControlHeight,
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXs,
          0,
          KassaTokens.spaceMd,
          0,
        ),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? LucideIcons.chevronRight
                  : LucideIcons.chevronLeft,
              size: 20,
              color: c.ink,
            ),
            const SizedBox(width: KassaTokens.spaceXxs),
            Text(L10n.of(context).tablesBackToTables, style: text.labelLarge),
          ],
        ),
      ),
    );
  }
}

/// "Rabatt" im Summenblock: öffnet das Blatt für den ganzen Bon.
class _DiscountButton extends StatelessWidget {
  const _DiscountButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: const Key('discount-button'),
      onTap: onTap,
      minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
      child: Container(
        height: KassaTokens.drawnControlHeight,
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXl),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.percent, size: 18, color: c.ink),
            const SizedBox(width: KassaTokens.spaceSm),
            Flexible(
              child: Text(
                L10n.of(context).discountTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wie breit der Titel "Bon" im Kopf ist, mit der Schriftgröße des Geräts.
double _titleWidth(BuildContext context, String title) {
  final painter = TextPainter(
    text: TextSpan(
      text: title,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}
