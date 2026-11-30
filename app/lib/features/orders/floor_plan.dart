// Der Tischplan eines Raums in der Übersicht "Tische" (Spec 5.2): ein Raster
// mit 12 x 6 Feldern, jeder Tisch auf seinen Feldern; darunter die kleinen
// Kacheln für alles, was keinen Platz im Plan hat. Nur zum Ansehen und
// Antippen; Anordnen kommt woanders.

import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/order_repository.dart';
import '../../domain/room.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';

/// Was ein Tisch im Plan zeigt. Dieselben Angaben, aus denen die Kachel heute
/// gebaut wird.
class PlanTable {
  const PlanTable({
    required this.number,
    required this.name,
    this.order,
    this.kitchenMissing = false,
    this.onTap,
    required this.semantics,
  });

  final int number;

  /// "Tisch 5" oder "Theke 1".
  final String name;

  /// Die offene Bestellung; `null`: frei.
  final OrderSummary? order;
  final bool kitchenMissing;

  /// `null`: gesperrt (Kartenzahlung offen).
  final VoidCallback? onTap;

  /// Derselbe Satz für Vorlese-Hilfen wie die Kachel.
  final String semantics;
}

/// Der Plan von [room] (`floor-plan`): die Tische aus [tables], die einen
/// Platz haben, als `plan-table-N`; darunter [rest] in einer Reihe, die
/// umbricht (`plan-rest`), wenn es etwas gibt. Das Raster füllt die Fläche:
/// ein Feld ist so groß, wie Breite und Höhe es erlauben, nie unter
/// [KassaTokens.planCellMin] (mit der Schrift größer); passt es dann nicht,
/// rollt nur das Raster. Es läuft in jeder Sprache von links nach rechts.
class FloorPlan extends StatelessWidget {
  const FloorPlan({
    super.key,
    required this.room,
    required this.tables,
    required this.rest,
  });

  final Room room;

  /// Alle Tische des Raums.
  final Map<int, PlanTable> tables;

  /// Kleine Kacheln unter dem Plan (ohne Platz, fremde Nummern, Theke).
  final List<Widget> rest;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      key: const Key('floor-plan'),
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: LayoutBuilder(builder: _grid)),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: KassaTokens.gridGap),
            // Sehr viele Kacheln nehmen höchstens die halbe Fläche und rollen
            // dort; so bleibt jede erreichbar und das Raster sichtbar.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight / 2),
              child: SingleChildScrollView(
                child: Wrap(
                  key: const Key('plan-rest'),
                  spacing: KassaTokens.gridGap,
                  runSpacing: KassaTokens.gridGap,
                  children: rest,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, BoxConstraints box) {
    final c = KassaColors.of(context);
    // Wächst mit der Schrift, wird mit kleiner Schrift nie kleiner.
    final min = math.max(
      KassaTokens.planCellMin,
      MediaQuery.textScalerOf(context).scale(KassaTokens.planCellMin),
    );
    final side = math.max(
      min,
      math.min(box.maxWidth / planColumns, box.maxHeight / planRows),
    );
    final width = side * planColumns;
    final height = side * planRows;
    final numbers = room.plan.keys.toList()..sort();
    final language = Directionality.of(context);
    final grid = SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          // Der Umriss des Raums: wo ein Tisch steht, ist nur im Verhältnis
          // zum Raum etwas wert.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
                border: Border.all(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
            ),
          ),
          for (final n in numbers)
            if (tables[n] case final table?)
              Positioned(
                left: room.plan[n]!.x * side,
                top: room.plan[n]!.y * side,
                width: room.plan[n]!.shape.width * side,
                height: room.plan[n]!.shape.height * side,
                // Nur das Raster steht fest von links nach rechts; Satz und
                // Texte eines Tischs folgen der Sprache.
                child: Directionality(
                  textDirection: language,
                  child: _PlanTableView(
                    key: Key('plan-table-$n'),
                    table: table,
                    round: room.plan[n]!.shape == TableShape.round,
                  ),
                ),
              ),
        ],
      ),
    );
    // Ist das Raster schmäler als die Fläche, steht es in der Mitte.
    return Ltr(
      child: SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Align(alignment: Alignment.topCenter, child: grid),
          ),
        ),
      ),
    );
  }
}

/// Höchstens zwei Zeichen eines besetzten Tischs, das Wichtigste zuerst:
/// Kartenzahlung offen, Küchenbon fehlt, Gang wartet, noch nicht bestellt.
/// "Zwischenrechnung" hat kein Zeichen.
List<_PlanMark> _marksOf(PlanTable table) {
  final o = table.order;
  if (o == null) return const [];
  return [
    if (o.locked) _PlanMark.locked,
    if (table.kitchenMissing) _PlanMark.kitchen,
    if (o.waitingCourse != null) _PlanMark.waiting,
    if (o.hasDraft) _PlanMark.draft,
  ].take(2).toList();
}

enum _PlanMark { locked, kitchen, waiting, draft }

/// Ob am Tisch noch nichts bestellt ist (nur ein Entwurf): dann steht kein
/// Betrag da, wie auf der Kachel.
bool _onlyDraft(OrderSummary o) => o.hasDraft && o.openCents == 0;

/// Ein Tisch auf seinen Feldern. Der Abstand zum Nachbarn liegt innen, so
/// ist die ganze Fläche der Felder Tippfläche.
class _PlanTableView extends StatelessWidget {
  const _PlanTableView({super.key, required this.table, required this.round});

  final PlanTable table;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final o = table.order;
    final busy = o != null;
    final ink = busy ? c.onAccent : c.ink2;
    final marks = _marksOf(table);
    return Pressable(
      onTap: table.onTap,
      dimWhenDisabled: false,
      semanticLabel: table.semantics,
      child: Padding(
        padding: const EdgeInsets.all(KassaTokens.spaceXs),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: busy ? c.accent : null,
            shape: round ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: round
                ? null
                : BorderRadius.circular(KassaTokens.radiusXxl),
            border: Border.all(
              color: busy ? c.accent : c.line,
              width: KassaTokens.borderButton,
            ),
            boxShadow: busy ? c.cardShadow : null,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              // Im Kreis bleibt der Inhalt im eingeschriebenen Quadrat.
              final inset = round
                  ? math.min(box.maxWidth, box.maxHeight) *
                        (1 - math.sqrt1_2) /
                        2
                  : KassaTokens.spaceXs;
              return Padding(
                padding: EdgeInsets.all(inset),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      flex: 5,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${table.number}',
                          maxLines: 1,
                          style: text.titleLarge!.copyWith(
                            height: 1.1,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                    if (busy && !_onlyDraft(o))
                      Flexible(
                        flex: 4,
                        // Wird kleiner, wenn er nicht passt; nie
                        // abgeschnitten, von links nach rechts.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Ltr(
                            child: Text(
                              formatEuro(o.openCents),
                              maxLines: 1,
                              softWrap: false,
                              style: text.bodyLarge!.copyWith(
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (marks.isNotEmpty)
                      Flexible(
                        flex: 4,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            top: KassaTokens.spaceXxs,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _Marks(marks: marks),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Die Zeichen nebeneinander, jedes in einem kleinen Kreis, der sich auch
/// auf dem gefüllten Tisch abhebt. Den Text dazu trägt der Satz des Tischs.
class _Marks extends StatelessWidget {
  const _Marks({required this.marks});

  final List<_PlanMark> marks;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, m) in marks.indexed) ...[
          if (i > 0) const SizedBox(width: KassaTokens.spaceXs),
          Container(
            key: Key('plan-mark-${m.name}'),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: switch (m) {
                _PlanMark.locked => c.solid,
                _PlanMark.kitchen => c.warnBg,
                _PlanMark.waiting => c.onAccent,
                _PlanMark.draft => c.accentSoft,
              },
            ),
            child: Icon(
              switch (m) {
                _PlanMark.locked => LucideIcons.lock,
                _PlanMark.kitchen => LucideIcons.triangleAlert,
                _PlanMark.waiting => LucideIcons.clock,
                _PlanMark.draft => LucideIcons.dot,
              },
              size: m == _PlanMark.draft ? 22 : 14,
              color: switch (m) {
                _PlanMark.locked => c.solidInk,
                _PlanMark.kitchen => c.warnInk,
                _PlanMark.waiting => c.accent,
                _PlanMark.draft => c.accentInk,
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// Eine kleine Kachel unter dem Plan: [label] (die Nummer, bei der Theke der
/// Name), bei einer offenen Bestellung der Betrag und die Zeichen wie im
/// Plan. Mindestens [KassaTokens.planCellMin] hoch; frei umrandet, besetzt
/// gefüllt.
class PlanRestTile extends StatelessWidget {
  const PlanRestTile({super.key, required this.table, required this.label});

  final PlanTable table;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final o = table.order;
    final busy = o != null;
    final ink = busy ? c.onAccent : c.ink2;
    final marks = _marksOf(table);
    return Pressable(
      onTap: table.onTap,
      dimWhenDisabled: false,
      semanticLabel: table.semantics,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.planCellMin,
          minWidth: KassaTokens.planCellMin + KassaTokens.spaceXxl,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceSm,
        ),
        decoration: BoxDecoration(
          color: busy ? c.accent : null,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: busy ? c.accent : c.line,
            width: KassaTokens.borderButton,
          ),
          boxShadow: busy ? c.cardShadow : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: text.titleMedium!.copyWith(fontSize: 17, color: ink),
            ),
            if (busy && !_onlyDraft(o)) ...[
              const SizedBox(width: KassaTokens.spaceMd),
              Ltr(
                child: Text(
                  formatEuro(o.openCents),
                  maxLines: 1,
                  softWrap: false,
                  style: text.labelLarge!.copyWith(
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
              ),
            ],
            if (marks.isNotEmpty) ...[
              const SizedBox(width: KassaTokens.spaceMd),
              _Marks(marks: marks),
            ],
          ],
        ),
      ),
    );
  }
}
