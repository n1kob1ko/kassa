// Stufe 4b-2a, Task 13 (Spec 5.1): "Meine Abrechnung" am Handgerät. Ein Tipp
// auf den eigenen Namen im Kopf der Tische (`hh-me`) öffnet sie. Die Zahlen
// rechnet die Kassa ([GetSettlement]) in dem Moment, in dem der Bildschirm
// aufgeht, mit denselben Zeilen und Wörtern wie das Blatt "Abrechnung" an
// der Kassa (features/close/settlement_sheet.dart); "Neu laden" holt sie noch
// einmal, "Drucken" druckt sie am Bondrucker der Kassa ([PrintSettlement]).
// Beides geht über sendOnce: einmal je Tipp, nie von selbst noch einmal.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/staff_settlement.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart' show LinkPhase;
import '../../remote/command.dart';
import '../../remote/remote_providers.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/theme.dart' show KassaText;
import '../../ui/tokens.dart';
import '../close/close_format.dart' show bonsLabel, countText;
import '../close/summary_rows.dart' show SummaryLine;
import 'handheld_commands.dart';
import 'handheld_pay_choice.dart' show HandheldWarnLine;

/// Die Zahlen aus der Antwort der Kassa auf [GetSettlement] (siehe
/// `CommandRunner`) für die Person [staffId]; fehlt ein Wert, gilt 0.
StaffSettlement handheldSettlementOf(
  Map<String, dynamic> data, {
  required String staffId,
  required String staffName,
}) {
  int n(String key) => switch (data[key]) {
    final num v => v.toInt(),
    _ => 0,
  };
  return StaffSettlement(
    staffId: staffId,
    staffName: switch (data['staffName']) {
      final String name when name.isNotEmpty => name,
      _ => staffName,
    },
    receiptCount: n('receiptCount'),
    cashCents: n('cashCents'),
    cardCents: n('cardCents'),
    voucherCents: n('voucherCents'),
    cardTipCents: n('cardTipCents'),
    voidCount: n('voidCount'),
    voidedCents: n('voidedCents'),
    openCount: n('openCount'),
    openCents: n('openCents'),
  );
}

/// "Meine Abrechnung" (`hh-settlement`) der angemeldeten Person.
///
/// Oben "Zurück" (`hh-settlement-back`, ruft [onBack]; ebenso die
/// Zurück-Geste), "Meine Abrechnung" (`hh-settlement-title`) und der Name
/// (`hh-settlement-who`). Darunter die Zeilen wie an der Kassa: Bons, Bar,
/// Karte, Gutschein, Zusammen, Trinkgeld über Karte, Storniert (nur bei
/// Stornos), Noch offen (nur bei offenen Tischen), mit den Schlüsseln
/// `hh-settlement-receipts`, `-cash`, `-card`, `-voucher`, `-total`, `-tip`,
/// `-voided`, `-open`. Solange die Zahlen fehlen, steht ein Platzhalter in
/// derselben Form (`hh-settlement-loading`). Unten fest groß "Bar abzugeben"
/// (`hh-settlement-cash-due`; Bar, oder Bar minus Trinkgeld, wenn die Kassa
/// das Trinkgeld bar auszahlt), gegebenenfalls "Du bekommst noch …
/// Trinkgeld." (`hh-settlement-tip-owed`), und die Tasten "Neu laden"
/// (`hh-settlement-reload`) und "Drucken" (`hh-settlement-print`).
///
/// "Drucken" schickt einmal [PrintSettlement] (solange er unterwegs ist,
/// steht "Wird gesendet …", `hh-settlement-sending`, und die Taste nimmt
/// keinen Tipp); danach steht "Die Abrechnung
/// wird an der Kassa gedruckt." (`hh-settlement-printing`) oder der Satz zur
/// Absage (`hh-settlement-print-failed`, etwa ohne Bondrucker). Ohne Antwort
/// steht "Keine Antwort von der Kassa." (beim Laden statt der Zahlen,
/// `hh-settlement-failed`; beim Drucken unten). Ohne Verbindung nehmen beide
/// Tasten keinen Tipp, und die Zahlen stehen blass (wie beim neu Laden: sie
/// können alt sein); ging der Bildschirm ohne Verbindung auf, holt er die
/// Zahlen, sobald sie wieder steht.
class HandheldSettlementScreen extends ConsumerStatefulWidget {
  const HandheldSettlementScreen({
    super.key = const Key('hh-settlement'),
    required this.onBack,
  });

  final VoidCallback onBack;

  @override
  ConsumerState<HandheldSettlementScreen> createState() =>
      _HandheldSettlementScreenState();
}

/// Wie ein Auftrag ausging: ohne Antwort, oder die Antwort der Kassa.
typedef _Outcome = ({RemoteAnswer? answer});

class _HandheldSettlementScreenState
    extends ConsumerState<HandheldSettlementScreen> {
  StaffSettlement? _data;

  /// "Trinkgeld über Karte wird bar ausbezahlt" laut der Kassa.
  bool _tipPayoutCash = false;

  /// Ein Laden läuft: "Neu laden" nimmt keinen Tipp.
  bool _loading = false;

  /// Die Zahlen sollen kommen, sobald die Verbindung steht (der Bildschirm
  /// ging ohne Verbindung auf).
  bool _pending = true;

  /// Das letzte Laden scheiterte (keine Antwort oder Absage); dann stehen
  /// keine Zahlen da.
  _Outcome? _loadFailed;

  /// "Drucken" ist unterwegs.
  bool _printing = false;

  /// Wie das letzte "Drucken" ausging; null, solange keines fertig ist.
  _Outcome? _printed;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
      (_, online) {
        if (online && _pending) unawaited(_load());
      },
    );
    unawaited(_load(initial: true));
  }

  bool get _online =>
      ref.read(clientStateProvider).phase == LinkPhase.online;

  /// Holt die Zahlen einmal ([sendOnce]); ohne Verbindung erst, sobald sie
  /// steht. Die alten Zahlen bleiben stehen, bis die neuen da sind.
  /// [initial]: aus initState, vor dem ersten Aufbau.
  Future<void> _load({bool initial = false}) async {
    if (_loading) return;
    if (!_online) {
      _pending = true;
      return;
    }
    _pending = false;
    if (initial) {
      _loading = true;
    } else {
      setState(() => _loading = true);
    }
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(ref, const GetSettlement());
    } on Object {
      answer = null;
    }
    if (!mounted) return;
    final me = ref.read(clientStateProvider).staff;
    setState(() {
      _loading = false;
      if (answer != null && answer.ok && me != null) {
        _data = handheldSettlementOf(
          answer.data,
          staffId: me.id,
          staffName: me.name,
        );
        _tipPayoutCash = answer.data['tipPayoutCash'] == true;
        _loadFailed = null;
      } else {
        _data = null;
        _loadFailed = (answer: answer);
      }
    });
  }

  /// "Drucken": einmal [PrintSettlement]; die Kassa druckt mit frischen
  /// Zahlen.
  Future<void> _print() async {
    if (_printing || !_online) return;
    setState(() {
      _printing = true;
      _printed = null;
    });
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(ref, const PrintSettlement());
    } on Object {
      answer = null;
    }
    if (!mounted) return;
    setState(() {
      _printing = false;
      _printed = (answer: answer);
    });
  }

  String _failText(L10n l, _Outcome o) => switch (o.answer) {
    null => l.handheldSettlementNoAnswer,
    final a => refusalText(
      l,
      a.refusal ?? Refusal.failed,
      place: l.settlementMine,
      data: a.data,
      person: (n) => nameIsolateIn(context, n),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final online = ref.watch(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
    );
    final me = ref.watch(clientStateProvider.select((s) => s.staff));
    final data = _data;
    final failed = _loadFailed;
    final name = nameIsolateIn(context, data?.staffName ?? me?.name ?? '');
    final printed = _printed;
    // Beim neu Laden und ohne Verbindung können die Zahlen alt sein: sie
    // stehen blass.
    final faded = _loading || !online;
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : KassaTokens.motionFade;
    final opacity = faded ? KassaTokens.handheldStaleOpacity : 1.0;
    final reload = PrimaryButton(
      key: const Key('hh-settlement-reload'),
      label: l.handheldSettlementReload,
      icon: LucideIcons.refreshCw,
      filled: false,
      height: KassaTokens.handheldMinTap,
      onPressed: online && !_loading ? () => unawaited(_load()) : null,
    );
    final print = PrimaryButton(
      key: const Key('hh-settlement-print'),
      label: l.closePrint,
      icon: LucideIcons.printer,
      filled: false,
      height: KassaTokens.handheldMinTap,
      onPressed: online && !_printing ? () => unawaited(_print()) : null,
    );

    final note = text.bodyLarge!.copyWith(
      fontWeight: FontWeight.w600,
      color: c.ink2,
      height: 1.3,
    );
    final Widget? printLine = _printing
        ? Text(l.handheldSending, key: const Key('hh-settlement-sending'), style: note)
        : switch (printed) {
            null => null,
            (answer: final a?) when a.ok => Semantics(
              liveRegion: true,
              child: Text(
                l.handheldSettlementPrinting,
                key: const Key('hh-settlement-printing'),
                style: note,
              ),
            ),
            final o => HandheldWarnLine(
              key: const Key('hh-settlement-print-failed'),
              text: _failText(l, o),
            ),
          };

    final owed = data == null
        ? 0
        : settlementTipStillOwed(data, tipPayoutCash: _tipPayoutCash);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: ColoredBox(
        color: c.ground,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                KassaTokens.spaceSm,
                KassaTokens.spaceMd,
                KassaTokens.spaceXl,
                KassaTokens.spaceSm,
              ),
              child: Row(
                children: [
                  Pressable(
                    key: const Key('hh-settlement-back'),
                    onTap: widget.onBack,
                    semanticLabel: l.closeBack,
                    minTapSize: const Size(
                      KassaTokens.handheldMinTap,
                      KassaTokens.handheldMinTap,
                    ),
                    child: Icon(
                      directionalIcon(
                        context,
                        ltr: LucideIcons.chevronLeft,
                        rtl: LucideIcons.chevronRight,
                      ),
                      size: 28,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceXs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l.settlementMine,
                            key: const Key('hh-settlement-title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleLarge!.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          name,
                          key: const Key('hh-settlement-who'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                            color: c.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const Key('hh-settlement-scroll'),
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXl,
                  KassaTokens.spaceXs,
                  KassaTokens.spaceXl,
                  KassaTokens.spaceXl,
                ),
                child: data != null
                    ? AnimatedOpacity(
                        opacity: opacity,
                        duration: fade,
                        child: _Rows(data: data),
                      )
                    : failed != null && !_loading
                    ? Padding(
                        padding: const EdgeInsets.only(
                          top: KassaTokens.spaceXl,
                        ),
                        child: HandheldWarnLine(
                          key: const Key('hh-settlement-failed'),
                          text: _failText(l, failed),
                        ),
                      )
                    : const _Skeleton(),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                KassaTokens.spaceXl,
                KassaTokens.spaceXl,
                KassaTokens.spaceXl,
              ),
              decoration: BoxDecoration(
                color: c.card,
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CashDue(
                    opacity: opacity,
                    fade: fade,
                    cents: data == null
                        ? null
                        : settlementCashDue(
                            data,
                            tipPayoutCash: _tipPayoutCash,
                          ),
                  ),
                  if (owed > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: KassaTokens.spaceSm),
                      child: AnimatedOpacity(
                        opacity: opacity,
                        duration: fade,
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            l.settlementTipOwed(
                              ltrIsolate(context, formatEuro(owed)),
                            ),
                            key: const Key('hh-settlement-tip-owed'),
                            style: text.bodyLarge!.copyWith(
                              fontWeight: FontWeight.w700,
                              color: c.ink2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (printLine != null)
                    Padding(
                      padding: const EdgeInsets.only(top: KassaTokens.spaceMd),
                      child: printLine,
                    ),
                  const SizedBox(height: KassaTokens.spaceXl),
                  _Buttons(
                    labels: [l.handheldSettlementReload, l.closePrint],
                    children: [reload, print],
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

/// Die Zeilen der Abrechnung wie im Blatt der Kassa. "Storniert" nur bei
/// Stornos, "Noch offen" nur bei offenen Tischen.
class _Rows extends StatelessWidget {
  const _Rows({required this.data});

  final StaffSettlement data;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      key: const Key('hh-settlement-rows'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryLine(
          key: const Key('hh-settlement-receipts'),
          label: l.bonsTitle,
          amount: countText(data.receiptCount),
        ),
        SummaryLine(
          key: const Key('hh-settlement-cash'),
          label: l.kassaCash,
          amount: formatEuro(data.cashCents),
        ),
        SummaryLine(
          key: const Key('hh-settlement-card'),
          label: l.kassaCard,
          amount: formatEuro(data.cardCents),
        ),
        SummaryLine(
          key: const Key('hh-settlement-voucher'),
          label: l.kassaVoucher,
          amount: formatEuro(data.voucherCents),
        ),
        SummaryLine(
          key: const Key('hh-settlement-total'),
          label: l.settlementTotal,
          amount: formatEuro(data.totalCents),
          bold: true,
        ),
        SummaryLine(
          key: const Key('hh-settlement-tip'),
          label: l.settlementCardTip,
          amount: formatEuro(data.cardTipCents),
        ),
        if (data.voidCount > 0)
          SummaryLine(
            key: const Key('hh-settlement-voided'),
            label: l.bonsVoided,
            middle: bonsLabel(l, data.voidCount),
            amount: formatEuro(data.voidedCents),
            amountMuted: true,
          ),
        if (data.openCount > 0)
          SummaryLine(
            key: const Key('hh-settlement-open'),
            label: l.settlementOpen,
            middle: l.settlementOpenTables(data.openCount),
            amount: formatEuro(data.openCents),
            amountMuted: true,
          ),
      ],
    );
  }
}

/// Die zwei Tasten nebeneinander, solange jede Beschriftung samt Zeichen
/// ganz in ihre Hälfte passt; sonst untereinander (große Schrift, lange
/// Wörter). Keine Beschriftung endet so mit "…".
class _Buttons extends StatelessWidget {
  const _Buttons({required this.labels, required this.children});

  final List<String> labels;
  final List<Widget> children;

  /// Was eine [PrimaryButton] mit Zeichen (nicht gefüllt) neben ihrer
  /// Beschriftung braucht: Rand links und rechts, Zeichen und Abstand.
  static const _chrome =
      2 * KassaTokens.spaceXxl + 26 + KassaTokens.spaceLg;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge!.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w700,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final half = (constraints.maxWidth - KassaTokens.spaceMd) / 2;
        final fits = labels.every((label) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width + _chrome <= half;
        });
        if (!fits) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) const SizedBox(height: KassaTokens.spaceMd),
                child,
              ],
            ],
          );
        }
        return Row(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(width: KassaTokens.spaceMd),
              Expanded(child: child),
            ],
          ],
        );
      },
    );
  }
}

/// "Bar abzugeben" mit dem Betrag groß; solange er fehlt, ein Platzhalter.
/// Der Betrag wird nie abgeschnitten: er wird eher kleiner.
class _CashDue extends StatelessWidget {
  const _CashDue({
    required this.cents,
    required this.opacity,
    required this.fade,
  });

  final int? cents;

  /// Blass, wenn der Betrag alt sein kann (neu Laden, ohne Verbindung).
  final double opacity;
  final Duration fade;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cents = this.cents;
    return Row(
      key: const Key('hh-settlement-cash-due'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            L10n.of(context).settlementCashDue,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: KassaTokens.spaceMd),
        if (cents == null)
          const _Bar(
            key: Key('hh-settlement-cash-due-loading'),
            width: 120,
            height: 32,
          )
        else
          Flexible(
            child: AnimatedOpacity(
              opacity: opacity,
              duration: fade,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Ltr(
                  child: Text(
                    formatEuro(cents),
                    key: const Key('hh-settlement-cash-due-amount'),
                    maxLines: 1,
                    style: KassaText.amount(context),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Ein ruhiger Balken als Platzhalter.
class _Bar extends StatelessWidget {
  const _Bar({super.key, required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: KassaColors.of(context).fill2,
        borderRadius: BorderRadius.circular(KassaTokens.radiusSm),
      ),
    );
  }
}

/// Platzhalter in der Form der Zeilen, solange die Zahlen laden.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Semantics(
      label: L10n.of(context).settlementMine,
      child: Column(
        key: const Key('hh-settlement-loading'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 6; i++)
            Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              child: Row(
                children: [
                  _Bar(width: i == 4 ? 140 : 90, height: 18),
                  const Spacer(),
                  const _Bar(width: 80, height: 18),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
