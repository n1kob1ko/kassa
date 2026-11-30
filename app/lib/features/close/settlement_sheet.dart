// Das Blatt "Abrechnung" (Stufe 4a, Spec 5.5): die Zahlen einer Person für den
// laufenden Geschäftstag, mit "Bar abzugeben" unten fest. Aus "Bons" (die
// eigene Abrechnung) und aus dem Abschluss (die Karte "Mitarbeiter heute",
// nur für den Chef). Das Blatt rechnet bei jedem Öffnen neu; gespeichert wird
// nichts.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../data/settings_repository.dart' show PrinterKind;
import '../../devices/printer.dart' show PrintProblem;
import '../../domain/staff.dart';
import '../../domain/staff_settlement.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/close_if_current.dart';
import '../../ui/dates_text.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
import '../../ui/ltr.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/pressable.dart';
import '../../ui/theme.dart' show KassaText;
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../login/session.dart';
import '../orders/hand_over_sheet.dart' show HandOverList;
import 'close_format.dart';
import 'settlement_print.dart';
import 'summary_rows.dart';

/// Ob [viewer] die Abrechnung der Person [staffId] sehen darf: der Chef jede,
/// alle anderen nur ihre eigene.
bool mayViewSettlement(Staff? viewer, String staffId) =>
    viewer != null && (viewer.isChef || viewer.id == staffId);

/// Öffnet das Blatt (`settlement-sheet`) für die Person [staffId]. Wer nicht
/// Chef ist, kommt nur zur eigenen Abrechnung: bei einer fremden öffnet sich
/// nichts.
Future<void> showSettlementSheet(
  BuildContext context, {
  required String staffId,
  required String staffName,
}) async {
  final session = ProviderScope.containerOf(context).read(sessionProvider);
  if (!mayViewSettlement(session, staffId)) return;
  await showKassaSheet<void>(
    context,
    tall: true,
    builder: (context) =>
        SettlementSheet(staffId: staffId, staffName: staffName),
  );
}

/// Die Höhe eines hohen Blatts: unter dem Griff, mit etwas Luft nach oben.
double _sheetHeight(BuildContext context) =>
    MediaQuery.sizeOf(context).height * 0.9 - 48;

/// Der Inhalt des Blatts: Kopf mit Zurück, "Abrechnung", Name und
/// Geschäftstag; die Zeilen zum Rollen; unten fest "Bar abzugeben" (groß) und,
/// wenn das Trinkgeld höher ist als Bar, der Satz dazu.
class SettlementSheet extends ConsumerStatefulWidget {
  const SettlementSheet({
    super.key,
    required this.staffId,
    required this.staffName,
  });

  final String staffId;
  final String staffName;

  @override
  ConsumerState<SettlementSheet> createState() => _SettlementSheetState();
}

class _SettlementSheetState extends ConsumerState<SettlementSheet> {
  StaffSettlement? _data;
  bool _failed = false;

  /// "Alle übergeben" läuft: ein zweiter Tipp tut nichts.
  bool _handing = false;

  /// Warum der Druck der Abrechnung scheiterte (der Satz steht unten).
  PrintProblem? _printProblem;

  /// Die Nummer des letzten Ladens: eine ältere Antwort wird verworfen.
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (!mayViewSettlement(ref.read(sessionProvider), widget.staffId)) return;
    final id = ++_loadId;
    try {
      final data = await ref
          .read(settlementRepositoryProvider)
          .of(widget.staffId, name: widget.staffName);
      if (!mounted || id != _loadId) return;
      setState(() {
        _data = data;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || id != _loadId) return;
      setState(() => _failed = true);
    }
  }

  /// Sagt, dass die Übergabe nicht ging (an den Tischen ist nichts geändert).
  void _showFailed() => showUndoToast(
    context,
    message: L10n.of(context).handOverFailed,
    viewKey: const Key('hand-over-all-failed'),
    liveRegion: true,
  );

  /// "Alle übergeben": die Namen als Blatt, ein Tipp übergibt alle offenen
  /// Bestellungen der Person; das Blatt rechnet neu, ein Hinweis mit
  /// "Rückgängig" sagt, wie viele.
  Future<void> _handOverAll(StaffSettlement s) async {
    final by = ref.read(sessionProvider);
    if (_handing || by == null) return;
    final repo = ref.read(orderRepositoryProvider);
    final List<Staff> persons;
    try {
      persons = await ref.read(staffListProvider.future);
    } catch (_) {
      if (mounted) _showFailed();
      return;
    }
    if (!mounted) return;
    final to = await showKassaSheet<Staff>(
      context,
      tall: true,
      builder: (context) => _PickPerson(persons: persons, leaveOut: s.staffId),
    );
    if (to == null || !mounted || _handing) return;
    setState(() => _handing = true);
    ({List<String> handed, int skippedLocked}) result;
    try {
      result = await repo.handOverAll(fromId: s.staffId, to: to, by: by);
    } catch (_) {
      if (!mounted) return;
      setState(() => _handing = false);
      _showFailed();
      return;
    }
    if (!mounted) return;
    setState(() => _handing = false);
    unawaited(_load());
    final l = L10n.of(context);
    final message = [
      if (result.handed.isNotEmpty)
        l.handOverAllDone(result.handed.length, nameIsolateIn(context, to.name)),
      if (result.skippedLocked > 0) l.handOverAllSkipped(result.skippedLocked),
    ].join(' ');
    if (message.isEmpty) return;
    final handed = result.handed;
    showUndoToast(
      context,
      message: message,
      onUndo: handed.isEmpty
          ? null
          : () => unawaited(
              repo
                  .handBack(
                    handed,
                    ownerId: to.id,
                    backId: s.staffId,
                    backName: s.staffName,
                    by: by,
                  )
                  .then<void>((_) {
                    if (mounted) unawaited(_load());
                  }, onError: (_) {}),
            ),
      viewKey: const Key('hand-over-all-toast'),
      liveRegion: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final viewer = ref.watch(sessionProvider);
    if (!mayViewSettlement(viewer, widget.staffId)) {
      return const SizedBox.shrink(key: Key('settlement-denied'));
    }
    final settings = ref.watch(settingsStreamProvider).value;
    // "Alle übergeben" nur, wenn es eine Person gibt, die sie bekommen kann.
    final someoneElse =
        ref
            .watch(staffListProvider)
            .value
            ?.any((p) => p.id != widget.staffId) ??
        false;
    final tipPayoutCash = settings?.tipPayoutCash ?? false;
    final opened =
        ref.watch(openDayStreamProvider).value?.openedAt ??
        ref.watch(clockProvider).now();
    final route = ModalRoute.of(context);
    final data = _data;
    final own = viewer!.id == widget.staffId;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final name = nameIsolateIn(context, data?.staffName ?? widget.staffName);

    return SizedBox(
      key: const Key('settlement-sheet'),
      height: _sheetHeight(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: KassaTokens.spaceMd,
              end: KassaTokens.spaceHuge,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Pressable(
                  key: const Key('settlement-back'),
                  onTap: () => closeIfCurrent(route),
                  semanticLabel: l.closeBack,
                  minTapSize: const Size(
                    KassaTokens.smallActionHeight,
                    KassaTokens.smallActionHeight,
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
                          l.settlementTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineMedium,
                        ),
                      ),
                      Text(
                        '$name · ${weekdayDayMonth(l, opened)}',
                        key: const Key('settlement-who'),
                        maxLines: 2,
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
              key: const Key('settlement-scroll'),
              padding: const EdgeInsets.symmetric(
                horizontal: KassaTokens.spaceHuge,
                vertical: KassaTokens.spaceMd,
              ),
              child: data == null
                  ? (_failed
                        ? Padding(
                            padding: const EdgeInsets.only(
                              top: KassaTokens.spaceHuge,
                            ),
                            child: Text(
                              l.closeLoadFailed,
                              key: const Key('settlement-failed'),
                              style: text.bodyMedium!.copyWith(color: c.red),
                            ),
                          )
                        : const _Skeleton())
                  : _Rows(
                      data: data,
                      onHandOverAll: _handing || !someoneElse
                          ? null
                          : () => _handOverAll(data),
                    ),
            ),
          ),
          _CashDue(
            // Solange die Einstellungen fehlen, wüsste das Blatt nicht, ob das
            // Trinkgeld abgezogen wird: der Platzhalter bleibt.
            data: settings == null ? null : data,
            tipPayoutCash: tipPayoutCash,
            own: own,
            bottom: bottom,
            // Ohne eingerichteten Bondrucker gibt es die Taste nicht.
            printButton: settings == null ||
                    settings.printerKind == PrinterKind.none
                ? null
                : SettlementPrintButton(
                    data: data,
                    openedAt: opened,
                    tipPayoutCash: tipPayoutCash,
                    onProblem: (p) {
                      if (mounted) setState(() => _printProblem = p);
                    },
                  ),
            printProblem: _printProblem,
          ),
        ],
      ),
    );
  }
}

/// Die Zeilen der Abrechnung. "Storniert" nur bei Stornos, "Noch offen" nur
/// bei offenen Tischen (mit "Alle übergeben").
class _Rows extends StatelessWidget {
  const _Rows({required this.data, required this.onHandOverAll});

  final StaffSettlement data;
  final VoidCallback? onHandOverAll;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryLine(
          key: const Key('settlement-receipts'),
          label: l.bonsTitle,
          amount: countText(data.receiptCount),
        ),
        SummaryLine(
          key: const Key('settlement-cash'),
          label: l.kassaCash,
          amount: formatEuro(data.cashCents),
        ),
        SummaryLine(
          key: const Key('settlement-card'),
          label: l.kassaCard,
          amount: formatEuro(data.cardCents),
        ),
        SummaryLine(
          key: const Key('settlement-voucher'),
          label: l.kassaVoucher,
          amount: formatEuro(data.voucherCents),
        ),
        SummaryLine(
          key: const Key('settlement-total'),
          label: l.settlementTotal,
          amount: formatEuro(data.totalCents),
          bold: true,
        ),
        SummaryLine(
          key: const Key('settlement-tip'),
          label: l.settlementCardTip,
          amount: formatEuro(data.cardTipCents),
        ),
        if (data.voidCount > 0)
          SummaryLine(
            key: const Key('settlement-voided'),
            label: l.bonsVoided,
            middle: bonsLabel(l, data.voidCount),
            amount: formatEuro(data.voidedCents),
            amountMuted: true,
          ),
        if (data.openCount > 0)
          KeyedSubtree(
            key: const Key('settlement-open'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SummaryLine(
                  label: l.settlementOpen,
                  middle: l.settlementOpenTables(data.openCount),
                  amount: formatEuro(data.openCents),
                  amountMuted: true,
                ),
                if (onHandOverAll != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: _HandOverAllButton(onTap: onHandOverAll!),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "Alle übergeben" (`settlement-hand-over-all`): umrandete Taste, 56 dp.
class _HandOverAllButton extends StatelessWidget {
  const _HandOverAllButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final label = L10n.of(context).settlementHandOverAll;
    return Padding(
      padding: const EdgeInsets.only(top: KassaTokens.spaceSm),
      child: Pressable(
        key: const Key('settlement-hand-over-all'),
        onTap: onTap,
        semanticLabel: label,
        minTapSize: const Size(0, KassaTokens.smallActionHeight),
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
              Icon(LucideIcons.arrowLeftRight, size: 22, color: c.ink),
              const SizedBox(width: KassaTokens.spaceMd),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge!.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Unten fest: "Bar abzugeben" mit dem Betrag groß, und darunter, wenn das
/// Trinkgeld über Karte höher ist als Bar, wie viel der Person noch zusteht.
/// Solange die Zahlen laden, steht ein Platzhalter in derselben Form.
class _CashDue extends StatelessWidget {
  const _CashDue({
    required this.data,
    required this.tipPayoutCash,
    required this.own,
    required this.bottom,
    required this.printButton,
    required this.printProblem,
  });

  final StaffSettlement? data;
  final bool tipPayoutCash;
  final bool own;
  final double bottom;

  /// "Drucken", oder `null`, wenn es keinen Bondrucker gibt.
  final Widget? printButton;
  final PrintProblem? printProblem;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final d = data;
    final due = d == null
        ? 0
        : settlementCashDue(d, tipPayoutCash: tipPayoutCash);
    final owed = d == null
        ? 0
        : settlementTipStillOwed(d, tipPayoutCash: tipPayoutCash);
    final owedText = owed <= 0
        ? null
        : Semantics(
            liveRegion: true,
            child: Text(
              own
                  ? l.settlementTipOwed(ltrIsolate(context, formatEuro(owed)))
                  : l.settlementTipOwedFor(
                      nameIsolateIn(context, d!.staffName),
                      ltrIsolate(context, formatEuro(owed)),
                    ),
              key: const Key('settlement-tip-owed'),
              style: text.bodyLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: c.ink2,
              ),
            ),
          );
    return Container(
      key: const Key('settlement-cash-due'),
      padding: EdgeInsetsDirectional.fromSTEB(
        KassaTokens.spaceHuge,
        KassaTokens.spaceXl,
        KassaTokens.spaceHuge,
        KassaTokens.spaceXl + bottom,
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  l.settlementCashDue,
                  style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: KassaTokens.spaceMd),
              if (d == null)
                const _Bar(key: Key('settlement-cash-due-loading'), width: 120, height: 32)
              else
                Ltr(
                  child: Text(
                    formatEuro(due),
                    key: const Key('settlement-cash-due-amount'),
                    textAlign: ltrAlign(context, TextAlign.end),
                    style: KassaText.amount(context),
                  ),
                ),
            ],
          ),
          if (printButton == null && owedText != null)
            Padding(
              padding: const EdgeInsets.only(top: KassaTokens.spaceMd),
              child: owedText,
            ),
          // Mit Taste stehen der Satz zum Trinkgeld und der Hinweis bei
          // Scheitern neben ihr, damit der feste Fuß niedrig bleibt.
          if (printButton != null)
            Padding(
              padding: const EdgeInsets.only(top: KassaTokens.spaceMd),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: KassaTokens.spaceMd,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ?owedText,
                          if (printProblem != null)
                            Padding(
                              padding: EdgeInsets.only(
                                top: owedText != null ? KassaTokens.spaceXs : 0,
                              ),
                              child: Text(
                                printProblemText(l, printProblem!),
                                key: const Key('settlement-print-failed'),
                                style: text.bodySmall!.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: c.red,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  printButton!,
                ],
              ),
            ),
        ],
      ),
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
    return Column(
      key: const Key('settlement-loading'),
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
    );
  }
}

/// Das Blatt mit den Namen für "Alle übergeben" (`hand-over-all-sheet`): dieselbe
/// Liste wie "Tisch übergeben", ohne die Person, der die Tische jetzt gehören.
/// Ein Tipp schließt das Blatt mit der gewählten Person.
class _PickPerson extends StatelessWidget {
  const _PickPerson({required this.persons, required this.leaveOut});

  final List<Staff> persons;
  final String leaveOut;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final route = ModalRoute.of(context);
    return SizedBox(
      key: const Key('hand-over-all-sheet'),
      height: _sheetHeight(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KassaTokens.spaceHuge,
            ),
            child: Semantics(
              header: true,
              child: Text(
                L10n.of(context).settlementHandOverAll,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.headlineMedium,
              ),
            ),
          ),
          Expanded(
            child: HandOverList(
              persons: persons,
              leaveOut: leaveOut,
              onChoose: (p) => closeIfCurrent(route, p),
            ),
          ),
        ],
      ),
    );
  }
}
