// Die Reihe der Räume in der Übersicht "Tische" (Spec 5.1): eine Taste je
// Raum, die gewählte gefüllt. Bei nur einem Raum gibt es keine Tasten.
// Rechts darin steht für den Chef "Anordnen" (Spec 5.2).

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/room.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/room_texts.dart';
import '../../ui/tokens.dart';

/// Der Raum, der jetzt gilt: der gewählte, wenn es ihn noch gibt, sonst der
/// erste. `null` ohne Räume.
String? currentRoomKey(TableLayout layout, String? selected) {
  if (!layout.hasRooms) return null;
  for (final r in layout.rooms) {
    if (r.key == selected) return r.key;
  }
  return layout.rooms.first.key;
}

/// Die Reihe der Räume (`room-tabs`) mit einer Taste je Raum
/// (`room-tab-<key>`, mindestens 56 dp hoch). Jede zeigt den Namen und, wenn
/// Tische besetzt sind ([occupiedByRoom]), deren Zahl; für Vorlese-Hilfen
/// "Gastgarten, 2 Tische besetzt". Reichen die Tasten nicht in eine Zeile,
/// brechen sie um; mit [scroll] (das Handgerät) stehen sie in einer Zeile
/// zum Wischen. Mit nur einem Raum gibt es keine Tasten; ohne [filter] und
/// [trailing] steht dann nichts da. [trailing] ist der Platz für "Anordnen".
class RoomTabs extends StatelessWidget {
  const RoomTabs({
    super.key,
    required this.layout,
    required this.current,
    required this.occupiedByRoom,
    required this.onSelect,
    this.filter,
    this.trailing,
    this.scroll = false,
  });

  final TableLayout layout;

  /// Der gewählte Raum ([currentRoomKey]).
  final String? current;
  final Map<String, int> occupiedByRoom;
  final ValueChanged<String> onSelect;

  /// "Alle" / "Meine" ([TablesFilterButtons]), am Ende der Tasten.
  final Widget? filter;
  final Widget? trailing;

  /// Eine Zeile zum Wischen statt Umbrechen.
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final several = layout.rooms.length > 1;
    if (!several && trailing == null && filter == null) return const SizedBox.shrink();
    if (scroll) {
      final items = <Widget>[
        if (several)
          for (final room in layout.rooms)
            _RoomTab(
              key: Key('room-tab-${room.key}'),
              name: roomName(l, room.key),
              busy: occupiedByRoom[room.key] ?? 0,
              selected: room.key == current,
              onTap: () => onSelect(room.key),
            ),
        ?filter,
        ?trailing,
      ];
      return Padding(
        padding: const EdgeInsets.only(bottom: KassaTokens.gridGap),
        child: SingleChildScrollView(
          key: const Key('room-tabs'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: KassaTokens.gridGap),
                items[i],
              ],
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: KassaTokens.gridGap),
      child: Row(
        key: const Key('room-tabs'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Wrap(
              spacing: KassaTokens.gridGap,
              runSpacing: KassaTokens.gridGap,
              children: [
                if (several)
                  for (final room in layout.rooms)
                    _RoomTab(
                      key: Key('room-tab-${room.key}'),
                      name: roomName(l, room.key),
                      busy: occupiedByRoom[room.key] ?? 0,
                      selected: room.key == current,
                      onTap: () => onSelect(room.key),
                    ),
              ],
            ),
          ),
          if (filter != null) ...[
            const SizedBox(width: KassaTokens.gridGap),
            filter!,
          ],
          if (trailing != null) ...[
            const SizedBox(width: KassaTokens.gridGap),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _RoomTab extends StatelessWidget {
  const _RoomTab({
    super.key,
    required this.name,
    required this.busy,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final int busy;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final ink = selected ? c.onAccent : c.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: busy > 0 ? l.roomTabBusy(name, busy) : name,
      child: Container(
        constraints: const BoxConstraints(minHeight: KassaTokens.roomTabHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: KassaTokens.borderThin,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name,
                style: text.titleMedium!.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: ink,
                ),
              ),
            ),
            if (busy > 0) ...[
              const SizedBox(width: KassaTokens.spaceLg),
              Container(
                constraints: const BoxConstraints(minWidth: 28),
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceMd,
                  vertical: KassaTokens.spaceXxs,
                ),
                decoration: BoxDecoration(
                  color: selected ? c.onAccent : c.accent,
                  borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
                ),
                child: Ltr(
                  child: Text(
                    '$busy',
                    textAlign: TextAlign.center,
                    style: text.labelLarge!.copyWith(
                      fontWeight: FontWeight.w800,
                      color: selected ? c.accent : c.onAccent,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Anordnen" rechts in der Reihe der Räume: öffnet das
/// Anordnen des gewählten Raums. So hoch wie die Tasten der Räume.
class RoomArrangeButton extends StatelessWidget {
  const RoomArrangeButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: KassaTokens.roomTabHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(color: c.line, width: KassaTokens.borderThin),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.layoutGrid, size: 20, color: c.ink),
            const SizedBox(width: KassaTokens.spaceLg),
            Text(
              L10n.of(context).planArrange,
              style: text.titleMedium!.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                height: 1.2,
                color: c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
