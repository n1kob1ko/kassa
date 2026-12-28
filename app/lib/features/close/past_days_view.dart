import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../devices/printer.dart';
import '../../domain/day.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/dates_text.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/segmented.dart' show textWidth;
import '../../ui/tokens.dart';
import 'amount_entry.dart';
import 'close_header.dart';
import 'close_format.dart' show clockTime;
import 'day_closed_view.dart' show ClosedPill, PrintResult, closedPillWidth;
import 'day_summary_cards.dart';
import 'income_card.dart' show OrdersCard;
import 'period_cards.dart' show PeriodNote;
import 'report_print.dart';

/// So viele Tage zeigt die Liste auf einmal; "Ältere Tage zeigen" holt so
/// viele dazu.
const pastDaysPage = 30;

/// Die abgeschlossenen Tage, der zuletzt abgeschlossene zuerst, höchstens
/// [limit].
final pastDaysProvider = FutureProvider.autoDispose
    .family<List<BusinessDay>, int>(
      (ref, limit) => ref.watch(dayRepositoryProvider).closedDays(limit: limit),
    );

/// Die Zahlen eines abgeschlossenen Tages, wie sie sein Bericht druckt.
final pastDaySummaryProvider = FutureProvider.autoDispose
    .family<DaySummary?, String>(
      (ref, id) => ref.watch(dayRepositoryProvider).closedSummary(id),
    );

/// "Frühere Tage" im Bereich Abschluss: rechts in der festen Spalte die
/// abgeschlossenen Tage (der letzte zuerst) und unten "Bericht drucken",
/// links die Zahlen des gewählten Tages wie am Abend des Abschlusses. Beim
/// Öffnen ist der zuletzt abgeschlossene Tag gewählt. Beim Wechsel bleiben
/// die alten Zahlen stehen, bis die neuen da sind. Liest nur, schreibt
/// nichts; der Druck geht über den Bondrucker wie nach "Tag abschließen".
class PastDaysView extends ConsumerStatefulWidget {
  const PastDaysView({super.key, required this.switcher});

  /// Der Umschalter "Tag | Frühere Tage | Monat" rechts in der Kopfzeile.
  final Widget switcher;

  @override
  ConsumerState<PastDaysView> createState() => _PastDaysViewState();
}

class _PastDaysViewState extends ConsumerState<PastDaysView> {
  int _limit = pastDaysPage;
  String? _selected;

  /// Zuletzt geladene Zahlen, bleiben beim Wechsel stehen.
  DaySummary? _shown;

  /// Die Liste, bis die längere da ist ("Ältere Tage zeigen").
  List<BusinessDay>? _days;

  bool _printing = false;

  /// Ergebnis des letzten Drucks und für welchen Tag; `null` ohne.
  (String, PrintOutcome)? _printed;

  void _select(String id) => setState(() {
    _selected = id;
    _printed = null;
  });

  /// Höchstens ein Druck zugleich; wirft nie.
  Future<void> _print(DaySummary summary) async {
    if (_printing) return;
    setState(() {
      _printing = true;
      _printed = null;
    });
    final outcome = await ref.read(reportPrintProvider).printDay(summary);
    if (!mounted) return;
    setState(() {
      _printing = false;
      _printed = (summary.day.id, outcome);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final settings = ref.watch(settingsStreamProvider).value;
    final drawer = settings?.cashDrawerEnabled ?? true;
    final printerSetUp = ref.watch(printerSetUpProvider);

    // Eine mehr holen, um zu wissen, ob es ältere gibt.
    final daysAsync = ref.watch(pastDaysProvider(_limit + 1));
    if (daysAsync.hasValue) _days = daysAsync.value;
    final all = _days;
    if (all == null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Left(
              day: null,
              switcher: widget.switcher,
              body: daysAsync.hasError
                  ? Text(
                      l.closeLoadFailed,
                      style: Theme.of(context).textTheme.bodyMedium!
                          .copyWith(color: c.red),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          CloseColumn(title: l.closePastDays, content: const []),
        ],
      );
    }
    final more = all.length > _limit;
    final days = more ? all.sublist(0, _limit) : all;

    if (days.isEmpty) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Left(
              day: null,
              switcher: widget.switcher,
              body: PeriodNote(
                l.closePastDaysNone,
                key: const Key('past-days-none'),
              ),
            ),
          ),
          CloseColumn(title: l.closePastDays, content: const []),
        ],
      );
    }

    final selected = days.any((d) => d.id == _selected)
        ? _selected!
        : days.first.id;
    final summaryAsync = ref.watch(pastDaySummaryProvider(selected));
    final loaded = summaryAsync.value;
    if (loaded != null) _shown = loaded;
    // Scheitert die Rechnung, stehen keine alten Zahlen neben dem neuen Tag.
    final failed = summaryAsync.hasError && loaded == null;
    final shown = failed ? null : _shown;
    // Gedruckt werden nur die Zahlen des gewählten Tages.
    final printable = shown != null && shown.day.id == selected ? shown : null;
    final printed = _printed;
    final outcome = printed != null && printed.$1 == selected
        ? printed.$2
        : null;

    final Widget body;
    if (failed) {
      body = Text(
        l.closeLoadFailed,
        key: const Key('past-day-error'),
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: c.red),
      );
    } else if (shown == null) {
      body = const SizedBox.shrink();
    } else {
      final orders = OrdersCard.ofDay(shown);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DaySummaryCards(
            summary: shown,
            drawer: drawer,
            movement: null,
            canMove: false,
            onCashIn: () {},
            onCashOut: () {},
          ),
          if (!orders.isEmpty) ...[
            const SizedBox(height: KassaTokens.spaceXxl),
            orders,
          ],
        ],
      );
    }

    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _Left(day: shown?.day, switcher: widget.switcher, body: body),
        ),
        CloseColumn(
          title: l.closePastDays,
          content: [
            for (var i = 0; i < days.length; i++) ...[
              if (i > 0) const SizedBox(height: KassaTokens.spaceMd),
              PastDayRow(
                day: days[i],
                selected: days[i].id == selected,
                onTap: () => _select(days[i].id),
              ),
            ],
            if (more) ...[
              const SizedBox(height: KassaTokens.spaceXl),
              PrimaryButton(
                key: const Key('past-days-more'),
                label: l.closePastDaysMore,
                filled: false,
                height: KassaTokens.smallActionHeight,
                onPressed: () => setState(() => _limit += pastDaysPage),
              ),
            ],
          ],
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!printerSetUp) ...[
                Text(
                  l.closeNoPrinter,
                  key: const Key('past-day-no-printer'),
                  style: text.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: c.ink2,
                  ),
                ),
                const SizedBox(height: KassaTokens.spaceXl),
              ] else if (outcome != null) ...[
                PrintResult(
                  key: const Key('past-day-print-result'),
                  message: switch (outcome) {
                    PrintOutcome(:final problem?) => printProblemText(
                      l,
                      problem,
                    ),
                    _ => l.closeReportPrinted,
                  },
                  failed: !outcome.ok,
                ),
                const SizedBox(height: KassaTokens.spaceXl),
              ],
              PrimaryButton(
                key: const Key('print-past-day'),
                label: l.closePrintReport,
                icon: LucideIcons.printer,
                height: KassaTokens.mainActionHeight,
                onPressed: printerSetUp && !_printing && printable != null
                    ? () => _print(printable)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Mo., 22.12.2026" (das Datum auch in Arabisch von links nach rechts).
String pastDayDate(BuildContext context, DateTime d) =>
    '${weekdayShortName(L10n.of(context), d.weekday)}, '
    '${ltrIsolate(context, '${d.day}.${d.month}.${d.year}')}';

/// Ein abgeschlossener Tag in der Liste, mindestens 64 dp hoch: Datum und
/// Umsatz, darunter von wann bis wann. Gewählt: `accentSoft` mit Rand
/// `accent`. Der Umsatz kommt nach, sobald er gerechnet ist.
class PastDayRow extends ConsumerWidget {
  const PastDayRow({
    super.key,
    required this.day,
    required this.selected,
    required this.onTap,
  });

  final BusinessDay day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final revenue = ref.watch(pastDaySummaryProvider(day.id)).value;
    final date = pastDayDate(context, day.openedAt);
    final closedAt = day.closedAt ?? day.openedAt;
    final from =
        '${day.openedAt.hour.toString().padLeft(2, '0')}:'
        '${day.openedAt.minute.toString().padLeft(2, '0')}';
    final times = l.closePeriodDates(
      ltrIsolate(context, from),
      clockTime(context, closedAt),
    );
    final fg = selected ? c.accentInk : c.ink;
    return Pressable(
      key: Key('past-day-${day.id}'),
      onTap: onTap,
      selected: selected,
      semanticLabel: '$date, $times',
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : KassaTokens.motionFast,
        constraints: const BoxConstraints(
          minHeight: KassaTokens.receiptLineMinHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceLg,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: selected
                ? KassaTokens.borderStrong
                : KassaTokens.borderButton,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    date,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
                const SizedBox(width: KassaTokens.spaceMd),
                Ltr(
                  child: Text(
                    revenue == null ? '' : formatEuro(revenue.revenueCents),
                    key: Key('past-day-total-${day.id}'),
                    maxLines: 1,
                    style: text.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: KassaTokens.spaceXxs),
            Text(
              times,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall!.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? c.accentInk : c.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Linke Seite: Kopfzeile mit "Tagesabschluss", dem Datum des gezeigten
/// Tages, der Pille "Abgeschlossen" und dem Umschalter, darunter [body], der
/// scrollt.
class _Left extends StatelessWidget {
  const _Left({required this.day, required this.switcher, required this.body});

  final BusinessDay? day;
  final Widget switcher;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final d = day;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CloseHeader(
            lead: Row(
              children: [
                Text(l.closeTitle, style: text.headlineMedium),
                const SizedBox(width: KassaTokens.spaceLg),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      d == null ? '' : weekdayDayMonth(l, d.openedAt),
                      key: const Key('past-day-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.ink2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            leadMinWidth:
                textWidth(context, l.closeTitle, text.headlineMedium!) +
                KassaTokens.spaceLg,
            extras: [if (d != null) const ClosedPill()],
            extrasWidth: d != null ? closedPillWidth(context) : 0,
            switcher: switcher,
          ),
          Expanded(
            child: SingleChildScrollView(
              key: const Key('past-days-scroll'),
              padding: const EdgeInsets.only(bottom: KassaTokens.spaceXxl),
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}
