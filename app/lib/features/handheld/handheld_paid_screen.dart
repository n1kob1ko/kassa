// Stufe 4b-2a (Spec 5.1): "Bezahlt" am Handgerät, nach einer Barzahlung,
// die die Kassa gebucht hat. Das Rückgeld steht groß da, bis der Kellner
// "Fertig" tippt; der Beleg richtet sich nach "Kundenbon" an der Kassa (die
// Angaben kommen mit ihrer Antwort).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart' show receiptPageUrl;
import '../../core/app_language.dart' show ReceiptMode;
import '../../core/money.dart';
import '../../data/providers.dart' show serverUrlProvider;
import '../../l10n/generated/l10n.dart';
import '../../remote/command.dart';
import '../../ui/ltr.dart';
import '../../ui/primary_button.dart';
import '../../ui/qr_view.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../kassa/receipt_qr.dart' show receiptQrSize;
import 'handheld_commands.dart';
import 'handheld_pay_choice.dart' show HandheldWarnLine;
import 'handheld_payments.dart';

/// So lange wartet "Bezahlt" höchstens auf den QR-Code (der Server hat den
/// Bon); gefragt wird gleich und dann alle [handheldReceiptAskEvery].
const handheldReceiptWait = Duration(seconds: 5);
const handheldReceiptAskEvery = Duration(seconds: 1);

/// "Bezahlt" (`hh-paid`) für [payment] (Stand `paid`).
///
/// Oben `hh-paid-title` ("Tisch 5 · Bon 1042"), darunter "Bezahlt"
/// (`hh-paid-total`) und groß das Rückgeld (`hh-paid-change`, auch 0,00 €).
/// Der Beleg nach den Angaben der Kassa:
/// - druckt die Kassa (`printing`): `hh-paid-printing` "Der Bon wird an der
///   Kassa gedruckt.";
/// - digital (`printAndDigital`, `digitalOnRequest`) mit Seite des Bons: ein
///   ruhiger Platzhalter (`hh-paid-qr-wait`), bis die Kassa sagt, dass der
///   Server den Bon hat (`ReceiptReady`, gleich und dann jede Sekunde,
///   höchstens [handheldReceiptWait]); dann der Code (`hh-paid-qr`) und
///   "Der Gast scannt den Code.", und einmal `ReceiptShown` an die Kassa.
///   Kommt der Code nicht, verschwindet der Platzhalter; bei
///   `digitalOnRequest` mit Bondrucker schickt das Handgerät einmal
///   `PrintReceipt` (mit `auto`) und sagt erst nach dem `ok` der Kassa
///   "Kein Internet. Der Bon wird an der Kassa gedruckt."; geht der Auftrag
///   nicht hinaus oder sagt die Kassa ab, steht "Bitte den Bon an der Kassa
///   drucken." (`hh-paid-message`), und "Bon drucken" kommt nicht wieder
///   (ohne Antwort weiß niemand, ob die Kassa schon druckt);
/// - "Bon drucken" (`hh-paid-print`), wenn die Kassa einen Bondrucker hat
///   und nicht schon druckt: einmal `PrintReceipt`, danach gesperrt; eine
///   Absage oder keine Antwort steht als Satz da (`hh-paid-message`);
/// - ohne Bondrucker und ohne Code: "Kein Bondrucker eingerichtet."
///   (`hh-paid-no-printer`).
///
/// "Fertig" (`hh-paid-done`) ruft [onDone] (einmal). "Zurück" tut nichts:
/// Der Bildschirm lässt sich nur mit "Fertig" verlassen.
///
/// Ohne [autoPrint] (Stufe 4b-2a, Task 12: "Beleg zeigen" für eine Zahlung,
/// die sich erst später geklärt hat) schickt das Handgerät nach dem Warten
/// nie selbst `PrintReceipt`: Den Druck deckt die Wache der Kassa ab (sie
/// druckt nach 20 Sekunden ohne "Code gezeigt" oder Druck), und derselbe Bon
/// druckt so nie zweimal von selbst. "Bon drucken" bleibt.
class HandheldPaidScreen extends ConsumerStatefulWidget {
  const HandheldPaidScreen({
    super.key = const Key('hh-paid'),
    required this.payment,
    required this.onDone,
    this.autoPrint = true,
  });

  final HandheldPayment payment;
  final VoidCallback onDone;

  /// Kommt der Code nicht, lässt das Handgerät selbst drucken (siehe oben).
  final bool autoPrint;

  @override
  ConsumerState<HandheldPaidScreen> createState() => _HandheldPaidScreenState();
}

class _HandheldPaidScreenState extends ConsumerState<HandheldPaidScreen> {
  /// Die Adresse der Seite des Bons; null: kein Code (kein Server, kein
  /// Schlüssel, oder "Immer drucken").
  String? _url;

  /// Die Kassa hat gesagt, dass der Server den Bon hat.
  bool _ready = false;

  /// Der Code kam nicht rechtzeitig.
  bool _timedOut = false;

  /// Eine Frage `ReceiptReady` ist unterwegs.
  bool _asking = false;
  Timer? _poll;
  int _asked = 0;

  /// `ReceiptShown` ist gesendet.
  bool _shown = false;

  /// "Bon drucken" ist getippt.
  bool _printTapped = false;

  /// Das Handgerät hat nach dem Warten selbst drucken lassen, und die Kassa
  /// hat `ok` gesagt.
  bool _autoPrinted = false;

  /// Das Handgerät hat nach dem Warten den Druck verlangt; die Antwort ist
  /// noch nicht da, oder es kam keine `ok`. "Bon drucken" steht dann nicht.
  bool _autoAsked = false;

  bool _done = false;
  String? _message;

  HandheldPayment get _p => widget.payment;

  @override
  void initState() {
    super.initState();
    final p = _p;
    final digital =
        p.mode == ReceiptMode.printAndDigital ||
        p.mode == ReceiptMode.digitalOnRequest;
    _url = digital
        ? receiptPageUrl(p.publicToken, base: ref.read(serverUrlProvider))
        : null;
    if (_url != null) {
      unawaited(_ask());
      _poll = Timer.periodic(handheldReceiptAskEvery, (_) => _tick());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted || _ready) {
      _poll?.cancel();
      return;
    }
    _asked++;
    if (handheldReceiptAskEvery * _asked >= handheldReceiptWait) {
      _poll?.cancel();
      _giveUp();
      return;
    }
    unawaited(_ask());
  }

  /// Fragt die Kassa, ob der Server den Bon hat; nie zwei Fragen zugleich.
  Future<void> _ask() async {
    if (_asking || _ready || _timedOut) return;
    _asking = true;
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(ref, ReceiptReady(receiptId: _p.receiptId));
    } on Object {
      answer = null;
    }
    _asking = false;
    if (!mounted || _ready || _timedOut) return;
    if (answer != null && answer.ok && answer.data['ready'] == true) {
      _poll?.cancel();
      setState(() => _ready = true);
    }
  }

  /// Der Code kam nicht: Bei "Digital, Druck auf Wunsch" druckt die Kassa
  /// den Bon (einmal), wenn sie einen Drucker hat und noch niemand "Bon
  /// drucken" getippt hat.
  void _giveUp() {
    final p = _p;
    final print =
        widget.autoPrint &&
        p.mode == ReceiptMode.digitalOnRequest &&
        p.printer &&
        !p.printing &&
        !_printTapped;
    setState(() {
      _timedOut = true;
      _autoAsked = print;
    });
    if (print) unawaited(_autoPrint());
  }

  /// Verlangt den Druck von selbst (`auto`): Erst ein `ok` der Kassa zeigt
  /// "Kein Internet. Der Bon wird an der Kassa gedruckt."; sonst "Bitte den
  /// Bon an der Kassa drucken.".
  Future<void> _autoPrint() async {
    final l = L10n.of(context);
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(
        ref,
        PrintReceipt(receiptId: _p.receiptId, auto: true),
      );
    } on Object {
      answer = null;
    }
    if (!mounted) return;
    if (answer != null && answer.ok) {
      setState(() => _autoPrinted = true);
    } else {
      setState(() => _message = l.handheldPaidPrintAtRegister);
    }
  }

  /// Der Code steht das erste Mal da: einmal "Code gezeigt" an die Kassa.
  void _tellShown() {
    if (_shown) return;
    _shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        sendOnce(
          ref,
          ReceiptShown(receiptId: _p.receiptId),
        ).then<void>((_) {}, onError: (Object _) {}),
      );
    });
  }

  Future<void> _print() async {
    if (_printTapped) return;
    final l = L10n.of(context);
    final p = _p;
    setState(() {
      _printTapped = true;
      _message = null;
    });
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(ref, PrintReceipt(receiptId: p.receiptId));
    } on Object {
      answer = null;
    }
    if (!mounted) return;
    if (answer != null && answer.ok) return;
    setState(() {
      _message = answer == null
          ? l.handheldNoAnswer
          : refusalText(
              l,
              answer.refusal!,
              place: handheldPlaceName(l, p.orderKind, p.orderNumber),
              data: answer.data,
            );
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final p = _p;
    final place = handheldPlaceName(l, p.orderKind, p.orderNumber);
    final number = p.number;
    final url = _url;
    final showQr = url != null && _ready;
    final waitQr = url != null && !_ready && !_timedOut;
    if (showQr) _tellShown();
    final printing = p.printing || _autoPrinted;
    final canPrint = p.printer && !printing && !_autoAsked;
    final noReceipt = !p.printer && !p.printing && !showQr && !waitQr;
    final note = text.bodyLarge!.copyWith(
      fontWeight: FontWeight.w600,
      color: c.ink2,
      height: 1.3,
    );
    final message = _message;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) {},
      child: ColoredBox(
        color: c.ground,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
                KassaTokens.spaceXl,
                KassaTokens.spaceSm,
              ),
              child: ConstrainedBox(
                key: const Key('hh-paid-title'),
                constraints: const BoxConstraints(
                  minHeight: KassaTokens.handheldMinTap,
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.circleCheck,
                      size: 28,
                      color: c.accentInk,
                    ),
                    const SizedBox(width: KassaTokens.spaceLg),
                    Expanded(
                      child: Text(
                        number == null
                            ? place
                            : l.handheldPaidTitle(place, number),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge!.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXl,
                  KassaTokens.spaceXs,
                  KassaTokens.spaceXl,
                  KassaTokens.spaceMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TotalRow(
                      key: const Key('hh-paid-total'),
                      label: l.kassaPaid,
                      cents: p.dueCents,
                    ),
                    const SizedBox(height: KassaTokens.spaceMd),
                    _BigChange(
                      key: const Key('hh-paid-change'),
                      cents: p.changeCents ?? p.givenCents - p.dueCents,
                    ),
                    const SizedBox(height: KassaTokens.spaceXl),
                    if (printing)
                      Text(
                        p.printing
                            ? l.handheldPaidPrinting
                            : l.handheldPaidOfflinePrinting,
                        key: const Key('hh-paid-printing'),
                        textAlign: TextAlign.center,
                        style: note,
                      ),
                    if (printing && (showQr || waitQr))
                      const SizedBox(height: KassaTokens.spaceXl),
                    if (showQr) ...[
                      Center(
                        child: QrView(
                          key: const Key('hh-paid-qr'),
                          data: url,
                          size: receiptQrSize,
                        ),
                      ),
                      const SizedBox(height: KassaTokens.spaceMd),
                      Text(
                        l.handheldPaidScan,
                        textAlign: TextAlign.center,
                        style: note,
                      ),
                    ] else if (waitQr)
                      Center(
                        child: Container(
                          key: const Key('hh-paid-qr-wait'),
                          width: receiptQrSize,
                          height: receiptQrSize,
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(
                              KassaTokens.radiusMd,
                            ),
                            border: Border.all(
                              color: c.line,
                              width: KassaTokens.borderThin,
                            ),
                          ),
                        ),
                      ),
                    if (noReceipt)
                      Text(
                        l.printNotSetUp,
                        key: const Key('hh-paid-no-printer'),
                        textAlign: TextAlign.center,
                        style: note,
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                KassaTokens.spaceSm,
                KassaTokens.spaceXl,
                KassaTokens.spaceXl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (message != null) ...[
                    HandheldWarnLine(
                      key: const Key('hh-paid-message'),
                      text: message,
                    ),
                    const SizedBox(height: KassaTokens.spaceSm),
                  ],
                  if (canPrint) ...[
                    PrimaryButton(
                      key: const Key('hh-paid-print'),
                      label: _printTapped
                          ? l.kassaPrinting
                          : l.kassaPrintReceiptNow,
                      filled: false,
                      icon: LucideIcons.printer,
                      height: KassaTokens.handheldMinTap,
                      onPressed: _printTapped ? null : () => unawaited(_print()),
                    ),
                    const SizedBox(height: KassaTokens.spaceMd),
                  ],
                  PrimaryButton(
                    key: const Key('hh-paid-done'),
                    label: l.orderPayDone,
                    height: KassaTokens.handheldPlaceHeight,
                    onPressed: _finish,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Bezahlt" mit dem Betrag.
class _TotalRow extends StatelessWidget {
  const _TotalRow({super.key, required this.label, required this.cents});

  final String label;
  final int cents;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodyLarge,
          ),
        ),
        const SizedBox(width: KassaTokens.spaceMd),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Ltr(
              child: Text(
                formatEuro(cents),
                maxLines: 1,
                style: text.titleLarge!.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Das Rückgeld, groß.
class _BigChange extends StatelessWidget {
  const _BigChange({super.key, required this.cents});

  final int cents;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(KassaTokens.spaceXxl),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              L10n.of(context).kassaChange,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: c.accentInk,
              ),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceMd),
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Ltr(
                child: Text(
                  formatEuro(cents),
                  maxLines: 1,
                  style: KassaText.amount(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
