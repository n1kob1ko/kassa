// Der Tischplan eines Raums in der Übersicht "Tische" (Spec 5.2): ein Raster
// mit 12 x 6 Feldern, jeder Tisch auf seinen Feldern; darunter die kleinen
// Kacheln für alles, was keinen Platz im Plan hat. Nur zum Ansehen und
// Antippen; das Anordnen (floor_plan_arrange.dart) baut aus denselben
// Stücken: [PlanLayout], [PlanBoard], [PlanTableView], [PlanRestTile].

import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/order_repository.dart';
import '../../domain/room.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import 'tables_filter.dart';

/// Was ein Tisch im Plan zeigt. Dieselben Angaben, aus denen die Kachel heute
/// gebaut wird.
class PlanTable {
  const PlanTable({
    required this.number,
    required this.name,
    this.order,
    this.kitchenMissing = false,
    this.onTap,
    this.dimmed = false,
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

  /// Abgeblendet durch den Filter "Meine"; die Tippfläche bleibt.
  final bool dimmed;

  /// Derselbe Satz für Vorlese-Hilfen wie die Kachel.
  final String semantics;
}

/// Der Plan von [room] (`floor-plan`): die Tische aus [tables], die einen
/// Platz haben, als `plan-table-N`; darunter [rest] in einer Reihe, die
/// umbricht (`plan-rest`), wenn es etwas gibt ([PlanLayout]). Das Raster
/// füllt die Fläche ([PlanBoard]).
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
    final numbers = room.plan.keys.toList()..sort();
    final language = Directionality.of(context);
    return PlanLayout(
      key: const Key('floor-plan'),
      board: PlanBoard(
        pieces: (side) => [
          for (final n in numbers)
            if (tables[n] case final table?)
              planPiece(
                place: room.plan[n]!,
                side: side,
                language: language,
                child: PlanTableView(
                  key: Key('plan-table-$n'),
                  table: table,
                  round: room.plan[n]!.shape == TableShape.round,
                ),
              ),
        ],
      ),
      rest: rest,
    );
  }
}

/// Das Raster ([board]) über der Fläche, darunter [rest] in einer Reihe, die
/// umbricht (`plan-rest`), wenn es etwas gibt. Für den Plan in der Übersicht
/// und beim Anordnen derselbe Aufbau.
class PlanLayout extends StatelessWidget {
  const PlanLayout({super.key, required this.board, required this.rest});

  final Widget board;
  final List<Widget> rest;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: board),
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
}

/// Die Seite eines Felds in einer Fläche [box]: so groß, wie Breite und Höhe
/// es erlauben, nie unter [KassaTokens.planCellMin]; wächst mit der Schrift,
/// wird mit kleiner Schrift nie kleiner.
double planCellSide(BuildContext context, BoxConstraints box) {
  final min = math.max(
    KassaTokens.planCellMin,
    MediaQuery.textScalerOf(context).scale(KassaTokens.planCellMin),
  );
  return math.max(
    min,
    math.min(box.maxWidth / planColumns, box.maxHeight / planRows),
  );
}

/// Das Raster mit 12 x 6 Feldern ([planCellSide]) und dem Umriss des Raums;
/// darauf [pieces], gebaut für die Seite eines Felds (je ein [planPiece]).
/// Passt es nicht, rollt es; ist es schmäler als die Fläche, steht es in der
/// Mitte. Es läuft in jeder Sprache von links nach rechts.
class PlanBoard extends StatelessWidget {
  const PlanBoard({super.key, required this.pieces});

  final List<Widget> Function(double side) pieces;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final c = KassaColors.of(context);
        final side = planCellSide(context, box);
        final grid = SizedBox(
          width: side * planColumns,
          height: side * planRows,
          child: Stack(
            children: [
              // Der Umriss des Raums: wo ein Tisch steht, ist nur im
              // Verhältnis zum Raum etwas wert.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      KassaTokens.radiusXxl,
                    ),
                    border: Border.all(
                      color: c.line,
                      width: KassaTokens.borderThin,
                    ),
                  ),
                ),
              ),
              ...pieces(side),
            ],
          ),
        );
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
      },
    );
  }
}

/// [child] auf den Feldern von [place] im [PlanBoard]. Nur das Raster steht
/// fest von links nach rechts; Satz und Texte von [child] folgen [language].
Widget planPiece({
  required TablePlace place,
  required double side,
  required TextDirection language,
  required Widget child,
}) => Positioned(
  left: place.x * side,
  top: place.y * side,
  width: place.shape.width * side,
  height: place.shape.height * side,
  child: Directionality(textDirection: language, child: child),
);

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

/// Ein Tisch auf seinen Feldern (`plan-table-N`). Der Abstand zum Nachbarn
/// liegt innen, so ist die ganze Fläche der Felder Tippfläche. [selected]
/// (beim Anordnen, wo kein Tisch besetzt aussieht) zeigt ihn gefüllt.
class PlanTableView extends StatelessWidget {
  const PlanTableView({
    super.key,
    required this.table,
    required this.round,
    this.selected = false,
  });

  final PlanTable table;
  final bool round;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final o = table.order;
    final busy = o != null;
    final ink = busy || selected ? c.onAccent : c.ink2;
    final marks = _marksOf(table);
    final tile = Pressable(
      onTap: table.onTap,
      dimWhenDisabled: false,
      semanticLabel: table.semantics,
      selected: selected ? true : null,
      child: Padding(
        padding: const EdgeInsets.all(KassaTokens.spaceXs),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: busy || selected ? c.accent : null,
            shape: round ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: round
                ? null
                : BorderRadius.circular(KassaTokens.radiusXxl),
            border: Border.all(
              color: busy || selected ? c.accent : c.line,
              width: KassaTokens.borderButton,
            ),
            boxShadow: busy || selected ? c.cardShadow : null,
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
    return FilterDim(dimmed: table.dimmed, child: tile);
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
/// gefüllt, [selected] (beim Anordnen) wie [PlanTableView].
class PlanRestTile extends StatelessWidget {
  const PlanRestTile({
    super.key,
    required this.table,
    required this.label,
    this.selected = false,
  });

  final PlanTable table;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final o = table.order;
    final busy = o != null;
    final ink = busy || selected ? c.onAccent : c.ink2;
    final marks = _marksOf(table);
    final tile = Pressable(
      onTap: table.onTap,
      dimWhenDisabled: false,
      semanticLabel: table.semantics,
      selected: selected ? true : null,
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
          color: busy || selected ? c.accent : null,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: busy || selected ? c.accent : c.line,
            width: KassaTokens.borderButton,
          ),
          boxShadow: busy || selected ? c.cardShadow : null,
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
    return FilterDim(dimmed: table.dimmed, child: tile);
  }
}
