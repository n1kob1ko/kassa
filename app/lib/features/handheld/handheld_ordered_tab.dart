// Stufe 4b-1 (Spec 5.3): der Reiter "Bestellt" am Handgerät. Die bestellten
// Zeilen kommen aus dem Stand der Kassa und stehen wie an der Kassa da
// (dieselben Zeilen, dieselben Zeichen für storniert, bezahlt und "wartet"),
// nach Gängen. Unten "2. Gang abrufen", solange ein Gang wartet. Das
// Handgerät ändert nichts selbst: jeder Tipp schickt einen Auftrag, den die
// Kassa prüft.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../orders/order_panel.dart' show CourseDivider;
import '../orders/ordered_lines.dart';

/// "Bestellt" (`hh-ordered`) für [order] (null oder ohne Zeilen: "Noch
/// nichts bestellt."). Je Zeile `ordered-line-<id>` wie an der Kassa,
/// mindestens [KassaTokens.handheldMinTap] hoch; vor jedem Gang sein Kopf
/// (`hh-ordered-course-<n>`), wenn es mehr als einen gibt.
///
/// [onTapLine] macht jede Zeile mit Offenem zur Tippfläche ("Stornieren");
/// null: kein Tipp. Mit [chefOnly] steht unter den Zeilen derselbe Satz wie
/// an der Kassa ("Nur der Chef storniert Bestelltes.", `hh-cancel-chef-only`).
///
/// Wartet ein Gang, steht unten "2. Gang abrufen" (`hh-call-course`). Mit
/// [calling] zeigt die Taste "Wird gesendet …" und nimmt keinen Tipp; ohne
/// [onCallCourse] (etwa bei offener Kartenzahlung) ist sie gesperrt.
class HandheldOrderedTab extends StatelessWidget {
  const HandheldOrderedTab({
    super.key = const Key('hh-ordered'),
    required this.order,
    required this.onTapLine,
    required this.onCallCourse,
    this.chefOnly = false,
    this.calling = false,
  });

  final Order? order;
  final ValueChanged<OrderLine>? onTapLine;
  final VoidCallback? onCallCourse;
  final bool chefOnly;
  final bool calling;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final order = this.order;
    if (order == null || !order.hasRounds) {
      return ColoredBox(
        color: c.ground,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(KassaTokens.spaceHuge),
            child: Text(
              l.handheldOrderedEmpty,
              textAlign: TextAlign.center,
              style: text.bodyLarge!.copyWith(color: c.ink2),
            ),
          ),
        ),
      );
    }
    final course = order.nextWaitingCourse;
    return ColoredBox(
      color: c.ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              key: const Key('hh-ordered-scroll'),
              padding: const EdgeInsets.only(bottom: KassaTokens.spaceXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: c.card,
                    child: OrderedLines(
                      order: order,
                      showTitle: false,
                      lineMinHeight: KassaTokens.handheldMinTap,
                      onTapLine: chefOnly ? null : onTapLine,
                      courseHeader: (n) => CourseDivider(
                        key: Key('hh-ordered-course-$n'),
                        course: n,
                      ),
                    ),
                  ),
                  if (chefOnly)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        KassaTokens.spaceXl,
                        KassaTokens.spaceXl,
                        KassaTokens.spaceXl,
                        0,
                      ),
                      child: HandheldNote(
                        key: const Key('hh-cancel-chef-only'),
                        text: l.orderCancelChefOnly,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (course != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
              ),
              child: _CallCourseButton(
                label: calling ? l.handheldSending : l.courseCall(course),
                onTap: calling ? null : onCallCourse,
              ),
            ),
        ],
      ),
    );
  }
}

/// "2. Gang abrufen" wie an der Kassa: ruhige Akzentfläche mit Rand und
/// der Glocke.
class _CallCourseButton extends StatelessWidget {
  const _CallCourseButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: const Key('hh-call-course'),
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.courseCallHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceSm,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: Border.all(color: c.accent, width: KassaTokens.borderButton),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.conciergeBell,
              size: KassaTokens.handheldActionIcon,
              color: c.accentInk,
            ),
            const SizedBox(width: KassaTokens.spaceLg),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.titleLarge!.copyWith(
                  fontWeight: FontWeight.w800,
                  color: c.accentInk,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ein Hinweis in `warnBg` mit Schloss ("Kartenzahlung offen.", "Nur der
/// Chef storniert Bestelltes."), wie an der Kassa: das Wort steht da, nicht
/// nur die Farbe.
class HandheldNote extends StatelessWidget {
  const HandheldNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.lock,
              size: KassaTokens.handheldIcon,
              color: c.warnInk,
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: c.warnInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
