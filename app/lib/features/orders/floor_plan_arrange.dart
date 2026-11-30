// "Anordnen" (Spec 5.2, nur der Chef): die Tische eines Raums mit zwei Tipps
// in den Plan setzen, erst den Tisch, dann den Platz. Jede Änderung ist
// sofort zu sehen und geht gleich über `placeTable` in die Datenbank; kein
// "Speichern". Raster und Tische kommen aus floor_plan.dart.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/room_settings.dart';
import '../../domain/room.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../kassa/unclear_card_payment.dart' show unclearCardPaymentsProvider;
import 'floor_plan.dart';

/// Das Anordnen im Raum [roomKey] (`plan-arrange-view`). Oben der Satz, wie
/// es geht, und "Fertig" (`plan-arrange-done`); darunter das Raster
/// (`plan-arrange-grid`) und die Tische ohne Platz (`plan-rest-N`); unten die
/// Formen und "Aus dem Plan nehmen". "Fertig" und das Zurück des Tablets
/// rufen [onDone]. Kein Tipp öffnet eine Bestellung; Theken stehen nicht da.
///
/// Ein Tipp auf einen Tisch wählt ihn; dann ist jedes freie Feld ein Ziel
/// (`plan-cell-<x>-<y>`). Die Ansicht zeigt jede Änderung sofort und wartet
/// nicht auf die Datenbank; sagt die nein, steht der alte Stand wieder da
/// und kurz "Hier ist kein Platz." (`plan-no-space`).
class FloorPlanArrange extends ConsumerStatefulWidget {
  const FloorPlanArrange({
    super.key,
    required this.roomKey,
    required this.onDone,
  });

  final String roomKey;
  final VoidCallback onDone;

  @override
  ConsumerState<FloorPlanArrange> createState() => _FloorPlanArrangeState();
}

class _FloorPlanArrangeState extends ConsumerState<FloorPlanArrange> {
  int? _selected;

  /// Was schon zu sehen, aber vielleicht noch nicht gespeichert ist: Tisch →
  /// Platz (`null`: aus dem Plan), mit der Nummer der Änderung.
  final _wanted = <int, ({TablePlace? place, int seq})>{};

  /// Nummer der letzten Änderung und der letzten, die fertig gespeichert ist.
  /// Die Änderungen gehen der Reihe nach in die Datenbank.
  int _seq = 0;
  int _doneSeq = 0;
  Future<void> _writes = Future.value();

  bool _noSpace = false;
  Timer? _noSpaceTimer;

  @override
  void dispose() {
    _noSpaceTimer?.cancel();
    super.dispose();
  }

  /// Der Raum, wie er gespeichert ist; `null`, wenn es ihn nicht mehr gibt.
  Room? get _savedRoom =>
      ref.read(settingsStreamProvider).value?.room(widget.roomKey);

  /// Der Raum, wie die Ansicht ihn zeigt: gespeichert, dazu was gerade
  /// geschrieben wird.
  Room _shownOf(Room saved) {
    if (_wanted.isEmpty) return saved;
    final plan = {...saved.plan};
    for (final MapEntry(key: n, value: w) in _wanted.entries) {
      if (w.place == null) {
        plan.remove(n);
      } else {
        plan[n] = w.place!;
      }
    }
    return saved.copyWith(plan: plan);
  }

  void _showNoSpace() {
    _noSpaceTimer?.cancel();
    setState(() => _noSpace = true);
    _noSpaceTimer = Timer(KassaTokens.planNoSpaceStay, () {
      if (mounted) setState(() => _noSpace = false);
    });
  }

  /// Setzt den gewählten Tisch auf [place] (`null`: aus dem Plan). Passt er
  /// nicht, ändert sich nichts und kurz steht "Hier ist kein Platz.". Ist es
  /// der Platz, den er schon hat, geschieht nichts (ein zweiter schneller
  /// Tipp speichert nicht noch einmal).
  void _place(TablePlace? place) {
    final n = _selected;
    final saved = _savedRoom;
    if (n == null || saved == null) return;
    final shown = _shownOf(saved);
    if (!shown.contains(n) || shown.plan[n] == place) return;
    if (place != null && !canPlace(shown, n, place)) {
      _showNoSpace();
      return;
    }
    final seq = ++_seq;
    setState(() {
      _wanted[n] = (place: place, seq: seq);
      _noSpace = false;
    });
    _noSpaceTimer?.cancel();
    final settings = ref.read(settingsRepositoryProvider);
    final roomKey = widget.roomKey;
    _writes = _writes.then((_) async {
      var ok = false;
      try {
        ok = await settings.placeTable(roomKey, n, place);
      } catch (_) {
        ok = false;
      }
      _doneSeq = seq;
      if (!mounted || ok) return;
      // Die Datenbank sagt nein (inzwischen hat sich etwas geändert): der
      // alte Stand steht wieder da, außer es kam schon eine neuere Änderung.
      if (_wanted[n]?.seq == seq) _wanted.remove(n);
      _showNoSpace();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Ist der neue Stand gespeichert und da, braucht es die Vorschau nicht
    // mehr.
    ref.listen(settingsStreamProvider, (_, _) {
      if (_wanted.values.any((w) => w.seq <= _doneSeq)) {
        setState(() => _wanted.removeWhere((_, w) => w.seq <= _doneSeq));
      }
    });
    final l = L10n.of(context);
    final c = KassaColors.of(context);
    final saved = ref
        .watch(settingsStreamProvider)
        .value
        ?.room(widget.roomKey);
    if (saved == null) return const SizedBox.shrink();
    final room = _shownOf(saved);
    final selected = room.contains(_selected ?? 0) ? _selected : null;
    final place = selected == null ? null : room.plan[selected];
    final language = Directionality.of(context);

    PlanTable table(int n) => PlanTable(
      number: n,
      name: l.tablesTable(n),
      onTap: () => setState(() => _selected = n),
      semantics: n == selected
          ? '${l.tablesTable(n)}\n${l.planSelected}'
          : l.tablesTable(n),
    );

    // Welche Felder andere Tische belegen; die Felder des gewählten Tischs
    // sind ein Ziel (er darf auf sich selbst rücken).
    final taken = <(int, int)>{
      for (final MapEntry(key: n, value: p) in room.plan.entries)
        if (n != selected) ...p.cells,
    };
    final own = place?.cells.toSet() ?? const <(int, int)>{};
    final numbers = room.plan.keys.toList()..sort();

    final board = PlanBoard(
      key: const Key('plan-arrange-grid'),
      pieces: (side) => [
        for (final n in numbers)
          planPiece(
            place: room.plan[n]!,
            side: side,
            language: language,
            child: PlanTableView(
              key: Key('plan-table-$n'),
              table: table(n),
              round: room.plan[n]!.shape == TableShape.round,
              selected: n == selected,
            ),
          ),
        if (selected != null)
          for (var y = 0; y < planRows; y++)
            for (var x = 0; x < planColumns; x++)
              if (!taken.contains((x, y)))
                planPiece(
                  place: TablePlace(x: x, y: y),
                  side: side,
                  language: language,
                  child: _Target(
                    key: Key('plan-cell-$x-$y'),
                    label: l.planCell(x + 1, y + 1),
                    // Auf dem gewählten Tisch selbst unsichtbar.
                    visible: !own.contains((x, y)),
                    onTap: () => _place(
                      TablePlace(
                        x: x,
                        y: y,
                        shape: place?.shape ?? TableShape.square,
                      ),
                    ),
                  ),
                ),
      ],
    );

    // Eine Form geht, wenn der Tisch einen Platz hat und sie dort passt.
    TablePlace? shaped(TableShape shape) => place == null
        ? null
        : TablePlace(x: place.x, y: place.y, shape: shape);

    Widget shapeButton(TableShape shape, IconData icon, String label) {
      final next = shaped(shape);
      return _ArrangeButton(
        key: Key('plan-shape-${shape.name}'),
        icon: icon,
        label: label,
        selected: place?.shape == shape,
        onTap: next != null && canPlace(room, selected!, next)
            ? () => _place(next)
            : null,
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (ref.read(unclearCardPaymentsProvider).isNotEmpty) return;
        widget.onDone();
      },
      child: Padding(
        key: const Key('plan-arrange-view'),
        padding: const EdgeInsets.all(KassaTokens.spaceXxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : KassaTokens.motionFade,
                    child: _noSpace
                        ? _NoSpace(key: const Key('plan-no-space'))
                        : Align(
                            key: const Key('plan-arrange-hint'),
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              l.planArrangeHint,
                              style: Theme.of(context).textTheme.titleMedium!
                                  .copyWith(fontSize: 17, color: c.ink2),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: KassaTokens.gridGap),
                _ArrangeButton(
                  key: const Key('plan-arrange-done'),
                  icon: LucideIcons.check,
                  label: l.planArrangeDone,
                  strong: true,
                  onTap: widget.onDone,
                ),
              ],
            ),
            const SizedBox(height: KassaTokens.gridGap),
            Expanded(
              child: PlanLayout(
                board: board,
                rest: [
                  for (final n in room.unplaced)
                    PlanRestTile(
                      key: Key('plan-rest-$n'),
                      table: table(n),
                      label: '$n',
                      selected: n == selected,
                    ),
                ],
              ),
            ),
            const SizedBox(height: KassaTokens.gridGap),
            // Die Tasten stehen immer da (gesperrt, solange kein Tisch mit
            // Platz gewählt ist), so springt das Raster beim Wählen nicht.
            Wrap(
              spacing: KassaTokens.gridGap,
              runSpacing: KassaTokens.gridGap,
              children: [
                shapeButton(
                  TableShape.square,
                  LucideIcons.square,
                  l.planShapeSquare,
                ),
                shapeButton(
                  TableShape.round,
                  LucideIcons.circle,
                  l.planShapeRound,
                ),
                shapeButton(
                  TableShape.wide,
                  LucideIcons.rectangleHorizontal,
                  l.planShapeWide,
                ),
                shapeButton(
                  TableShape.tall,
                  LucideIcons.rectangleVertical,
                  l.planShapeTall,
                ),
                _ArrangeButton(
                  key: const Key('plan-take-out'),
                  icon: LucideIcons.arrowDownToLine,
                  label: l.planTakeOut,
                  onTap: place == null ? null : () => _place(null),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ein Ziel auf einem freien Feld: hell gefüllt mit einem Plus, ruhiger als
/// der gewählte Tisch. [visible]
/// aus nimmt nur das Bild weg, die Tippfläche bleibt.
class _Target extends StatelessWidget {
  const _Target({
    super.key,
    required this.label,
    required this.visible,
    required this.onTap,
  });

  final String label;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.all(KassaTokens.spaceXs),
        child: visible
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
                ),
                child: Center(
                  child: Icon(LucideIcons.plus, size: 20, color: c.accent),
                ),
              )
            : const SizedBox.expand(),
      ),
    );
  }
}

/// "Hier ist kein Platz.": kurz oben statt des Satzes, mit Warnzeichen; die
/// Vorlese-Hilfe sagt es von selbst.
class _NoSpace extends StatelessWidget {
  const _NoSpace({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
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
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.triangleAlert, size: 20, color: c.warnInk),
              const SizedBox(width: KassaTokens.spaceMd),
              Flexible(
                child: Text(
                  L10n.of(context).planNoSpace,
                  style: text.titleMedium!.copyWith(
                    fontSize: 17,
                    color: c.warnInk,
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

/// Eine Taste beim Anordnen: Zeichen und Wort, mindestens 56 dp hoch.
/// [selected] (die Form, die der Tisch hat) und [strong] ("Fertig") sind
/// gefüllt; ohne [onTap] gesperrt.
class _ArrangeButton extends StatelessWidget {
  const _ArrangeButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.strong = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final filled = selected || strong;
    final ink = filled ? c.onAccent : c.ink;
    return Pressable(
      onTap: onTap,
      selected: strong ? null : selected,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.smallActionHeight,
          minWidth: KassaTokens.smallActionHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: filled ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: filled ? c.accent : c.line,
            width: KassaTokens.borderThin,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: ink),
            const SizedBox(width: KassaTokens.spaceLg),
            Flexible(
              child: Text(
                label,
                style: text.titleMedium!.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
