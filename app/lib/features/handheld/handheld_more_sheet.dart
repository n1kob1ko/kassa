// Stufe 4b-1 (Spec 5.3): "Mehr" am Handgerät, als Blatt über der
// Bestellung: "Zwischenrechnung", "Tisch wechseln" (die freien Tische als
// Kacheln) und "Tisch übergeben" (die anderen Personen), mit denselben
// Worten und Sperren wie an der Kassa. Das Blatt ändert nichts selbst; jede
// Wahl schickt einen Auftrag, den die Kassa prüft.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/order.dart';
import '../../domain/room.dart' show Room, TableLayout;
import '../../domain/staff.dart';
import '../../domain/table_access.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/room_texts.dart';
import '../../ui/tokens.dart';
import '../orders/hand_over_sheet.dart' show HandOverList;
import 'handheld_cancel_sheet.dart' show HandheldSheetHeader;
import 'handheld_ordered_tab.dart' show HandheldNote;

/// Was gerade gesendet wird.
enum HandheldMoreAction { interim, move, handOver }

enum _View { main, move, handOver }

/// Das Blatt "Mehr" (`hh-more-sheet`) für die Bestellung [order]:
///
/// - "Zwischenrechnung" (`hh-more-interim`, [onInterim]) und "Tisch
///   wechseln" (`hh-more-move`) gehen wie an der Kassa nur, wenn "Neu" leer
///   ist ([newEmpty]) und etwas offen ist; sonst gesperrt mit dem Grund
///   darunter. "Tisch wechseln" zeigt die freien Tische (`hh-move-<n>`, nach
///   Räumen), ein Tipp ruft [onMove].
/// - "Tisch übergeben" (`hh-more-hand-over`) nur, wenn es eine andere Person
///   gibt und [me] übergeben darf ([canHandOver], wie an der Kassa); zeigt
///   die anderen Personen (`hand-over-to-<id>`), ein Tipp ruft [onHandOver].
///
/// Ist die Bestellung gesperrt (Kartenzahlung offen), ist alles gesperrt und
/// oben steht der Satz der Kassa (`hh-more-locked`). Solange [sending] (ein
/// Auftrag ist unterwegs), nimmt das Blatt keinen Tipp, und die Taste des
/// Auftrags zeigt "Wird gesendet …".
class HandheldMoreSheet extends StatefulWidget {
  const HandheldMoreSheet({
    super.key = const Key('hh-more-sheet'),
    required this.order,
    required this.me,
    required this.staff,
    required this.tableCount,
    required this.rooms,
    required this.tableAccess,
    required this.takenTables,
    required this.newEmpty,
    required this.onInterim,
    required this.onMove,
    required this.onHandOver,
    required this.onClose,
    this.sending,
  });

  final Order order;
  final Staff me;
  final List<Staff> staff;
  final int tableCount;
  final List<Room> rooms;
  final TableAccess tableAccess;

  /// Die Tische mit offener Bestellung.
  final Set<int> takenTables;
  final bool newEmpty;
  final VoidCallback onInterim;
  final ValueChanged<int> onMove;
  final ValueChanged<Staff> onHandOver;
  final VoidCallback onClose;
  final HandheldMoreAction? sending;

  @override
  State<HandheldMoreSheet> createState() => _HandheldMoreSheetState();
}

class _HandheldMoreSheetState extends State<HandheldMoreSheet> {
  _View _view = _View.main;

  /// Der Tisch, an den gerade gewechselt wird.
  int? _moving;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final order = widget.order;
    final busy = widget.sending != null;
    final locked = order.isLocked;
    final title = switch (_view) {
      _View.main => l.kassaMore,
      _View.move => l.orderMoveTable,
      _View.handOver =>
        order.kind == OrderKind.table ? l.handOverTable : l.handOverCounter,
    };
    final Widget body = switch (_view) {
      _View.main => _main(context),
      _View.move => _moveBody(context),
      _View.handOver => HandOverList(
        persons: widget.staff,
        leaveOut: order.ownerId,
        onChoose: widget.onHandOver,
      ),
    };
    return GestureDetector(
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 200) widget.onClose();
      },
      child: Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(KassaTokens.radiusXxl),
          ),
          boxShadow: c.cardShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HandheldSheetHeader(
              title: title,
              closeKey: const Key('hh-more-close'),
              onClose: widget.onClose,
              backKey: const Key('hh-more-back'),
              onBack: _view == _View.main
                  ? null
                  : () => setState(() => _view = _View.main),
            ),
            Divider(height: KassaTokens.borderThin, color: c.line),
            if (locked)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXl,
                  KassaTokens.spaceLg,
                  KassaTokens.spaceXl,
                  0,
                ),
                child: HandheldNote(
                  key: const Key('hh-more-locked'),
                  text: l.handOverLocked,
                ),
              ),
            Flexible(
              child: AbsorbPointer(
                absorbing: busy || locked,
                child: body,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _main(BuildContext context) {
    final l = L10n.of(context);
    final order = widget.order;
    final sending = widget.sending;
    final locked = order.isLocked;
    final reason = !widget.newEmpty
        ? l.orderOrderFirst
        : !order.hasOpen
        ? l.orderNothingOpen
        : null;
    final staffIds = {for (final p in widget.staff) p.id};
    final handOver =
        widget.staff.any((p) => p.id != order.ownerId) &&
        canHandOver(
          access: widget.tableAccess,
          staff: widget.me,
          ownerId: order.ownerId,
          staffIds: staffIds,
          locked: false,
        );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        KassaTokens.spaceXl,
        KassaTokens.spaceLg,
        KassaTokens.spaceXl,
        KassaTokens.spaceXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Entry(
            entryKey: const Key('hh-more-interim'),
            label: sending == HandheldMoreAction.interim
                ? l.handheldSending
                : l.orderInterim,
            icon: LucideIcons.printer,
            reason: locked ? null : reason,
            enabled: !locked && sending == null && reason == null,
            onTap: widget.onInterim,
          ),
          const SizedBox(height: KassaTokens.spaceLg),
          _Entry(
            entryKey: const Key('hh-more-move'),
            label: l.orderMoveTable,
            icon: LucideIcons.arrowRightLeft,
            reason: locked ? null : reason,
            enabled: !locked && sending == null && reason == null,
            onTap: () => setState(() => _view = _View.move),
          ),
          if (handOver) ...[
            const SizedBox(height: KassaTokens.spaceLg),
            _Entry(
              entryKey: const Key('hh-more-hand-over'),
              label: order.kind == OrderKind.table
                  ? l.handOverTable
                  : l.handOverCounter,
              icon: LucideIcons.userRoundPlus,
              reason: null,
              enabled: !locked && sending == null,
              onTap: () => setState(() => _view = _View.handOver),
            ),
          ],
        ],
      ),
    );
  }

  Widget _moveBody(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final layout = TableLayout(
      tableCount: widget.tableCount,
      rooms: widget.rooms,
    );
    final groups = [
      for (final g in layout.freeByRoom(widget.takenTables))
        if (g.tables.isNotEmpty) g,
    ];
    final columns =
        MediaQuery.textScalerOf(context).scale(1) >=
            KassaTokens.handheldTwoColumnsFrom
        ? 2
        : 3;
    final sending = widget.sending == HandheldMoreAction.move;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        KassaTokens.spaceXl,
        KassaTokens.spaceLg,
        KassaTokens.spaceXl,
        KassaTokens.spaceXl,
      ),
      child: groups.isEmpty
          ? Text(
              l.orderMoveNoFreeTable,
              key: const Key('hh-move-none'),
              style: text.bodyLarge!.copyWith(
                fontWeight: FontWeight.w600,
                color: c.ink2,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, g) in groups.indexed) ...[
                  if (i > 0) const SizedBox(height: KassaTokens.spaceXxl),
                  if (layout.hasRooms)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: KassaTokens.spaceMd,
                      ),
                      child: Text(
                        roomName(l, g.key),
                        style: text.titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                          color: c.ink2,
                        ),
                      ),
                    ),
                  _Grid(
                    columns: columns,
                    children: [
                      for (final n in g.tables)
                        _TableTile(
                          key: Key('hh-move-$n'),
                          name: sending && _moving == n
                              ? l.handheldSending
                              : l.tablesTable(n),
                          onTap: () {
                            setState(() => _moving = n);
                            widget.onMove(n);
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

/// Eine große Taste im Blatt; mit [reason] gesperrt und der Grund darunter
/// (wie an der Kassa).
class _Entry extends StatelessWidget {
  const _Entry({
    required this.entryKey,
    required this.label,
    required this.icon,
    required this.reason,
    required this.enabled,
    required this.onTap,
  });

  final Key entryKey;
  final String label;
  final IconData icon;
  final String? reason;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final reason = this.reason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(
          key: entryKey,
          child: PrimaryButton(
            label: label,
            icon: icon,
            filled: false,
            height: KassaTokens.handheldPlaceHeight,
            onPressed: enabled ? onTap : null,
          ),
        ),
        if (reason != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KassaTokens.spaceXs,
              KassaTokens.spaceSm,
              KassaTokens.spaceXs,
              0,
            ),
            child: Text(
              reason,
              style: text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
                color: c.ink2,
              ),
            ),
          ),
      ],
    );
  }
}

/// [children] in Reihen zu [columns], gleich breit; jede Reihe so hoch wie
/// ihre höchste Kachel.
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const gap = KassaTokens.gridGap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < children.length; start += columns) ...[
          if (start > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < columns; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    child: start + i < children.length
                        ? children[start + i]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Ein freier Tisch, gezeichnet wie an der Kassa: nur der Name, mit Rand.
class _TableTile extends StatelessWidget {
  const _TableTile({super.key, required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.moveTableTileHeight,
        ),
        padding: const EdgeInsets.all(KassaTokens.spaceMd),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(color: c.line, width: KassaTokens.borderButton),
        ),
        child: Text(
          name,
          textAlign: TextAlign.center,
          style: text.titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
