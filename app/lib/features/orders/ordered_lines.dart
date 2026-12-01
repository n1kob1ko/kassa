// "Bestellt" in der Bestellung am Bildschirm (Spec 5.3): alles, was schon an
// die Küche ging, nach Runden mit Uhrzeit. Die Zeilen lassen sich nicht in
// der Menge ändern; ein Tipp auf eine Zeile mit offener Menge führt zum
// Stornieren, ein Tipp auf den Kopf einer Runde zu "Küchenbon noch einmal".

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/cart.dart' show isOpenAmountItemId;
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';

/// Der Grund eines Stornos in der Bediensprache.
String cancelReasonText(L10n l, CancelReason reason) => switch (reason) {
  CancelReason.wrongEntry => l.orderReasonWrongEntry,
  CancelReason.guestDeclined => l.orderReasonGuestDeclined,
  CancelReason.soldOut => l.orderReasonSoldOut,
  CancelReason.complaint => l.orderReasonComplaint,
  CancelReason.notPaid => l.orderReasonNotPaid,
};

/// Der Name einer bestellten Zeile in der Bediensprache: der Artikel, wie
/// die Speisekarte ihn übersetzt, oder "Freier Betrag 10 %".
String orderedLineName(
  L10n l,
  String Function(String) menuText,
  OrderLine line,
) => isOpenAmountItemId(line.snapshot.itemId)
    ? l.openAmountLine(line.snapshot.taxRate.percent)
    : menuText(line.snapshot.name);

/// Was unter dem Namen einer bestellten Zeile steht: die Optionen, sonst
/// die Info des Artikels; null ohne beides.
String? orderedLineSub(
  L10n l,
  String Function(String) menuText,
  OrderLine line,
) {
  final s = line.snapshot;
  final info = s.info;
  final sub = s.options.isNotEmpty
      ? s.options.map((o) => menuText(o.name)).join(l.uiListSeparator)
      : (info == null ? null : menuText(info));
  return sub == null || sub.isEmpty ? null : sub;
}

/// Die Uhrzeit "18:42" in Ortszeit.
String orderClock(DateTime at) {
  final local = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.hour)}:${two(local.minute)}';
}

/// "Bestellt" (`ordered-lines`): die Überschrift, dann je Runde ihr Kopf
/// (`ordered-round-<n>`, "Runde 1, 18:42" und wer boniert hat) und ihre
/// Zeilen (`ordered-line-<id>`). Je Zeile steht, was davon nicht storniert
/// ist, mit dem offenen Betrag und "2 bezahlt", wenn Stück bezahlt sind;
/// darunter, was storniert ist, durchgestrichen und mit dem Grund als Text.
///
/// [onTapLine] macht jede Zeile mit offener Menge zur Tippfläche.
/// [onTapRound] macht den Kopf einer Runde zur Tippfläche, aber nur bei
/// Runden mit etwas für die Küche.
/// Unter dem Kopf der Runde [reprintRound] steht "Küchenbon noch einmal"
/// (`round-reprint`), das [onReprint] ruft.
///
/// Am Handgerät (Stufe 4b-1) stehen die Zeilen nach Gängen: mit
/// [courseHeader] kommen sie nach Gang, Runde und Stelle, vor jedem Gang
/// sein Kopf (nur wenn die Bestellung mehr als einen Gang hat), ohne die
/// Köpfe der Runden. [lineMinHeight] ist die Mindesthöhe einer Zeile,
/// [showTitle] die Überschrift "Bestellt". Die Vorgaben ergeben genau das
/// Bild an der Kassa.
class OrderedLines extends StatelessWidget {
  const OrderedLines({
    super.key,
    required this.order,
    this.onTapLine,
    this.onTapRound,
    this.reprintRound,
    this.onReprint,
    this.reprintStations,
    this.courseHeader,
    this.lineMinHeight = KassaTokens.orderedLineMinHeight,
    this.showTitle = true,
  });

  final Order order;
  final ValueChanged<OrderLine>? onTapLine;
  final ValueChanged<OrderRound>? onTapRound;

  /// Die Runde, unter der "Küchenbon noch einmal" steht; null: bei keiner.
  final int? reprintRound;
  final ValueChanged<OrderRound>? onReprint;

  /// Die Stationen, die gerade drucken: "Küchenbon noch einmal" gibt es nur
  /// bei einer Runde mit einer Zeile für eine von ihnen. `null`: bei jeder
  /// Runde mit einer Zeile für die Küche (wie in 1.13.0).
  final Set<String>? reprintStations;

  /// Der Kopf eines Gangs; null: nach Runden (wie an der Kassa).
  final Widget Function(int course)? courseHeader;

  /// Mindesthöhe einer Zeile (an der Kassa
  /// [KassaTokens.orderedLineMinHeight]).
  final double lineMinHeight;

  /// Die Überschrift "Bestellt" steht da.
  final bool showTitle;

  Widget _row(OrderLine line) => _OrderedLineRow(
    key: Key('ordered-line-${line.id}'),
    line: line,
    waiting: order.isWaiting(line),
    reasons: order.cancelReasons[line.id] ?? const [],
    minHeight: lineMinHeight,
    // Ganz bezahlt oder storniert: nichts mehr zu stornieren.
    onTap: switch (onTapLine) {
      final f? when line.openQuantity > 0 => () => f(line),
      _ => null,
    },
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final header = courseHeader;
    if (header != null) {
      final lines = [...order.lines]
        ..sort((a, b) {
          final byCourse = a.course.compareTo(b.course);
          if (byCourse != 0) return byCourse;
          final byRound = a.round.compareTo(b.round);
          return byRound != 0 ? byRound : a.position.compareTo(b.position);
        });
      final many = lines.map((x) => x.course).toSet().length > 1;
      return Column(
        key: const Key('ordered-lines'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTitle) OrderSectionTitle(label: l.orderOrdered),
          for (final (i, line) in lines.indexed) ...[
            if (many && (i == 0 || lines[i - 1].course != line.course))
              header(line.course),
            _row(line),
          ],
        ],
      );
    }
    return Column(
      key: const Key('ordered-lines'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle) OrderSectionTitle(label: l.orderOrdered),
        for (final round in order.rounds) ...[
          _RoundHead(
            round: round,
            onTap: switch (onTapRound) {
              final f?
                  when round.lines.any(
                    (x) =>
                        x.forKitchen &&
                        (reprintStations == null ||
                            reprintStations!.contains(x.station)),
                  ) =>
                () => f(round),
              _ => null,
            },
          ),
          if (reprintRound == round.number && onReprint != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                0,
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
              ),
              child: PrimaryButton(
                key: const Key('round-reprint'),
                label: l.orderRoundReprint,
                icon: LucideIcons.printer,
                filled: false,
                height: KassaTokens.smallActionHeight,
                onPressed: () => onReprint!(round),
              ),
            ),
          for (final line in round.lines) _row(line),
        ],
      ],
    );
  }
}

/// Eine Überschrift in der Spalte der Bestellung ("Bestellt", "Neu", der
/// Kopf einer Runde): beim Rollen soll keine halb angeschnitten oben stehen.
abstract interface class OrderListTitle {}

/// Überschrift eines Teils der Spalte ("Bestellt", "Neu"), mit [trailing]
/// am Ende (etwa "Leeren"). "Bestellt" ist ruhig (`ink2`), "Neu" ([current])
/// steht in der Akzentschrift und hat eine Linie darüber: was gerade
/// boniert wird, findet man auf einen Blick (das Wort sagt es auch ohne
/// Farbe).
class OrderSectionTitle extends StatelessWidget implements OrderListTitle {
  const OrderSectionTitle({
    super.key,
    required this.label,
    this.count,
    this.trailing,
    this.current = false,
  });

  final String label;

  /// Zahl der Stück daneben ("Neu 3"); null: keine.
  final int? count;
  final Widget? trailing;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: KassaTokens.minTap),
      padding: const EdgeInsetsDirectional.fromSTEB(
        KassaTokens.spaceXxl,
        KassaTokens.spaceMd,
        KassaTokens.spaceMd,
        KassaTokens.spaceXs,
      ),
      alignment: AlignmentDirectional.centerStart,
      decoration: current
          ? BoxDecoration(
              border: Border(
                top: BorderSide(color: c.line, width: KassaTokens.borderThin),
              ),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Wrap(
              spacing: KassaTokens.spaceMd,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  label,
                  style: text.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                    color: current ? c.accentInk : c.ink2,
                  ),
                ),
                if (count case final n?)
                  Text(
                    '$n',
                    style: text.bodySmall!.copyWith(
                      fontSize: 14,
                      color: c.ink2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Der Kopf einer Runde: "Runde 1, 18:42" und wer sie boniert hat. Mit
/// [onTap] eine Tippfläche mit dem Drucker als Zeichen.
class _RoundHead extends StatelessWidget implements OrderListTitle {
  const _RoundHead({required this.round, this.onTap});

  final OrderRound round;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final style = text.labelLarge!.copyWith(
      color: c.ink2,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Pressable(
      key: Key('ordered-round-${round.number}'),
      onTap: onTap,
      dimWhenDisabled: false,
      minTapSize: const Size(0, KassaTokens.minTap),
      child: Container(
        constraints: const BoxConstraints(minHeight: KassaTokens.minTap),
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXxl,
          KassaTokens.spaceXs,
          KassaTokens.spaceXxl,
          KassaTokens.spaceXs,
        ),
        decoration: BoxDecoration(
          color: c.fill,
          border: Border(
            top: BorderSide(color: c.line, width: KassaTokens.borderThin),
          ),
        ),
        child: Row(
          children: [
            // Der Kopf der Runde ist kurz und steht immer ganz da; der Name
            // nimmt den Rest und kürzt.
            Text(
              l.orderRound(
                round.number,
                ltrIsolate(context, orderClock(round.at)),
              ),
              style: style,
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Text(
                round.staffName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: style.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: KassaTokens.spaceMd),
              Icon(LucideIcons.printer, size: 18, color: c.ink2),
            ],
          ],
        ),
      ),
    );
  }
}

/// Eine bestellte Zeile. Oben, was nicht storniert ist ("2 ×", Name,
/// Optionen, offener Betrag, "1 bezahlt"); darunter, was storniert ist,
/// durchgestrichen, mit dem Grund.
class _OrderedLineRow extends ConsumerWidget {
  const _OrderedLineRow({
    super.key,
    required this.line,
    required this.reasons,
    this.waiting = false,
    this.onTap,
    this.minHeight = KassaTokens.orderedLineMinHeight,
  });

  final OrderLine line;
  final List<CancelReason> reasons;

  /// Mindesthöhe der Zeile.
  final double minHeight;

  /// Der Gang der Zeile ist noch nicht abgerufen ([Order.isWaiting]).
  final bool waiting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final name = orderedLineName(l, menuText, line);
    final sub = orderedLineSub(l, menuText, line);
    final standing = line.orderedQuantity - line.cancelledQuantity;
    final tabular = const [FontFeature.tabularFigures()];
    final subStyle = text.bodySmall!.copyWith(
      fontWeight: FontWeight.w400,
      height: 1.2,
      color: c.ink2,
    );

    Widget quantity(int n, TextStyle style) => SizedBox(
      width: KassaTokens.orderedQuantityWidth,
      // Am Zeilenanfang, auch auf Arabisch; die Ziffern bleiben LTR.
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: Ltr(
          child: Text(
            '$n×',
            maxLines: 1,
            style: style.copyWith(fontFeatures: tabular),
          ),
        ),
      ),
    );

    final rows = <Widget>[
      if (standing > 0)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            quantity(
              standing,
              text.bodyLarge!.copyWith(fontWeight: FontWeight.w800),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: text.bodyLarge!.copyWith(
                      height: 1.15,
                      color: line.openQuantity > 0 ? c.ink : c.ink2,
                    ),
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: KassaTokens.spaceXxs),
                    Text(sub, style: subStyle),
                  ],
                  if (line.paidQuantity > 0 || waiting || line.course > 1) ...[
                    const SizedBox(height: KassaTokens.spaceXs),
                    // Zuerst der Gang (wartet oder nicht), dann "bezahlt":
                    // beides steht als Text da, nicht nur als Farbe.
                    Wrap(
                      spacing: KassaTokens.spaceMd,
                      runSpacing: KassaTokens.spaceXs,
                      children: [
                        if (waiting)
                          _Tag(
                            key: Key('line-waiting-${line.id}'),
                            label: l.courseWaitingMark(line.course),
                            bg: c.warnBg,
                            fg: c.warnInk,
                          )
                        else if (line.course > 1)
                          _Tag(
                            key: Key('line-course-${line.id}'),
                            label: l.courseNumber(line.course),
                            bg: c.fill2,
                            fg: c.ink2,
                          ),
                        if (line.paidQuantity > 0)
                          _Tag(
                            label: l.orderLinePaid(line.paidQuantity),
                            bg: c.veganBg,
                            fg: c.veganFg,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (line.openQuantity > 0) ...[
              const SizedBox(width: KassaTokens.spaceMd),
              Ltr(
                child: Text(
                  // Ohne Pfand, wie am Bon; das Pfand steht unter der Summe.
                  formatEuro(line.openGoodsCents),
                  maxLines: 1,
                  style: text.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ],
          ],
        ),
      if (line.cancelledQuantity > 0) _cancelledRow(context, name),
    ];

    return Pressable(
      onTap: onTap,
      dimWhenDisabled: false,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXxl,
          KassaTokens.spaceMd,
          KassaTokens.spaceXxl,
          KassaTokens.spaceMd,
        ),
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: c.line, width: KassaTokens.borderThin),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, r) in rows.indexed) ...[
              if (i > 0) const SizedBox(height: KassaTokens.spaceSm),
              r,
            ],
          ],
        ),
      ),
    );
  }

  /// Das Stornierte: Menge und Name durchgestrichen in `ink2`, daneben der
  /// Grund (nie nur Farbe: das Wort steht da).
  Widget _cancelledRow(BuildContext context, String name) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final struck = text.bodyMedium!.copyWith(
      color: c.ink2,
      decoration: TextDecoration.lineThrough,
      decorationColor: c.ink2,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: KassaTokens.orderedQuantityWidth,
          // Am Zeilenanfang, auch auf Arabisch; die Ziffern bleiben LTR.
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Ltr(
              child: Text(
                '${line.cancelledQuantity}×',
                maxLines: 1,
                style: struck.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Wrap(
            spacing: KassaTokens.spaceMd,
            runSpacing: KassaTokens.spaceXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(name, style: struck),
              for (final r in reasons)
                _Tag(
                  label: cancelReasonText(l, r),
                  bg: c.spicyBg,
                  fg: c.spicyFg,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ein kleines Zeichen mit Text ("1 bezahlt", "Falsch boniert").
class _Tag extends StatelessWidget {
  const _Tag({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KassaTokens.spaceMd,
        vertical: KassaTokens.spaceXxs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
      ),
      child: Text(
        label,
        style: text.labelMedium!.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
