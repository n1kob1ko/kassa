import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/order_repository.dart' show OrderSummary;
import '../../data/room_settings.dart';
import '../../data/settings_repository.dart';
import '../../domain/order.dart';
import '../../domain/room.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/outlined_danger_button.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/room_texts.dart';
import '../../ui/tokens.dart';
import '../items/item_detail.dart' show FailedHint;
import '../login/session.dart';
import 'kitchen_section.dart' show SettingsLine;
import 'register_kind_section.dart' show StepButton;
import 'room_name_sheet.dart';
import 'settings_rows.dart';

/// Die Karte "Räume" unter der Karte "Tische" (nur Restaurant): ohne Raum ein
/// Satz und "Raum hinzufügen", sonst je Raum ein Block mit Name, Zählern für
/// den ersten Tisch und die Zahl der Tische, dem Bereich und "Raum entfernen".
///
/// Nur der Chef ändert; für andere ist alles zu sehen, aber gesperrt. Räume
/// gehen über die Methoden von [SettingsRepository] (nicht über die Kopie der
/// Einstellungen im Bildschirm), und jede Änderung wird sofort gespeichert.
class RoomSection extends ConsumerStatefulWidget {
  const RoomSection({super.key, required this.settings});

  final RegisterSettings settings;

  @override
  ConsumerState<RoomSection> createState() => _RoomSectionState();
}

class _RoomSectionState extends ConsumerState<RoomSection> {
  bool _failed = false;
  bool _busy = false;

  void _add() => showRoomNameSheet(context, onPick: _pick);

  Future<void> _pick(String key) async {
    if (_busy) return;
    _busy = true;
    try {
      await ref.read(settingsRepositoryProvider).addRoom(key);
      if (mounted && _failed) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _busy = false;
    }
  }

  Future<void> _setRange(
    String key, {
    required int first,
    required int count,
  }) async {
    if (_busy) return;
    _busy = true;
    try {
      await ref
          .read(settingsRepositoryProvider)
          .setRoomRange(key, first: first, count: count);
      if (mounted && _failed) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final isChef = ref.watch(sessionProvider)?.isChef ?? false;
    final layout = widget.settings.tableLayout;
    final rooms = layout.rooms;
    final occupied = {
      for (final o
          in ref.watch(openOrdersProvider).value ?? const <OrderSummary>[])
        if (o.kind == OrderKind.table) o.number,
    };
    final highest = rooms.isEmpty
        ? 0
        : rooms.map((r) => r.last).reduce((a, b) => a > b ? a : b);
    final canAdd = isChef && rooms.length < maxRooms && highest < 99;
    return SettingsCard(
      key: const Key('room-section'),
      title: l.roomSectionTitle,
      rows: [
        IgnorePointer(
          ignoring: !isChef,
          child: Opacity(
            opacity: isChef ? 1 : 0.4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: KassaTokens.spaceXl,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: rooms.isEmpty
                            ? Text(
                                l.roomEmptyHint,
                                style: Theme.of(context).textTheme.bodyMedium!
                                    .copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: PrimaryButton(
                          key: const Key('room-add'),
                          label: l.roomAdd,
                          icon: LucideIcons.plus,
                          filled: false,
                          height: KassaTokens.minTap,
                          labelSize: 15,
                          onPressed: canAdd ? _add : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_failed) const FailedHint(),
              ],
            ),
          ),
        ),
        for (final room in rooms)
          IgnorePointer(
            ignoring: !isChef,
            child: Opacity(
              opacity: isChef ? 1 : 0.4,
              child: _RoomBlock(
                key: Key('room-block-${room.key}'),
                room: room,
                rooms: rooms,
                occupied: occupied,
                onRange: (first, count) =>
                    _setRange(room.key, first: first, count: count),
              ),
            ),
          ),
      ],
    );
  }
}

enum _Remove { none, question, blocked }

/// Der Block eines Raums: Name, die zwei Zähler, der Bereich und "Raum
/// entfernen" mit Rückfrage.
class _RoomBlock extends ConsumerStatefulWidget {
  const _RoomBlock({
    super.key,
    required this.room,
    required this.rooms,
    required this.occupied,
    required this.onRange,
  });

  final Room room;
  final List<Room> rooms;
  final Set<int> occupied;
  final void Function(int first, int count) onRange;

  @override
  ConsumerState<_RoomBlock> createState() => _RoomBlockState();
}

class _RoomBlockState extends ConsumerState<_RoomBlock> {
  _Remove _remove = _Remove.none;
  int _open = 0;
  bool _busy = false;
  bool _failed = false;
  final _questionKey = GlobalKey();

  String get _key => widget.room.key;

  /// Die Rückfrage steht unten in der Karte und kann aus dem Bild ragen: so
  /// weit rollen, dass sie ganz zu sehen ist.
  void _showQuestion() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _questionKey.currentContext;
      if (context == null || !context.mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : KassaTokens.motionSlow,
        curve: KassaTokens.motionCurve,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  Future<void> _confirmRemove() async {
    if (_busy) return;
    _busy = true;
    try {
      await ref.read(settingsRepositoryProvider).removeRoom(_key);
      // Der Block verschwindet mit dem neuen Stand der Einstellungen.
    } on RoomInUse catch (e) {
      if (mounted) {
        setState(() {
          _open = e.open;
          _remove = _Remove.blocked;
          _failed = false;
        });
        _showQuestion();
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _busy = false;
    }
  }

  void _askRemove() {
    setState(() {
      _remove = _Remove.question;
      _failed = false;
    });
    _showQuestion();
  }

  void _back() => setState(() {
    _remove = _Remove.none;
    _failed = false;
  });

  bool _can(int first, int count) => canSetRoomRange(
    widget.rooms,
    _key,
    first: first,
    count: count,
    occupied: widget.occupied,
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final room = widget.room;
    final name = roomName(l, _key);
    final first = room.first;
    final count = room.count;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Der Name steht größer als die Zeilen darunter: So ist zu sehen,
          // zu welchem Raum sie gehören.
          Text(
            name,
            style: text.titleLarge!.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          _Counter(
            title: l.roomFirstTable,
            keyPart: 'first',
            roomKey: _key,
            value: first,
            minusOn: _can(first - 1, count),
            plusOn: _can(first + 1, count),
            onMinus: () => widget.onRange(first - 1, count),
            onPlus: () => widget.onRange(first + 1, count),
          ),
          _Counter(
            title: l.roomCount,
            keyPart: 'count',
            roomKey: _key,
            value: count,
            minusOn: _can(first, count - 1),
            plusOn: _can(first, count + 1),
            onMinus: () => widget.onRange(first, count - 1),
            onPlus: () => widget.onRange(first, count + 1),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: KassaTokens.spaceLg),
            child: Text(
              room.count == 1
                  ? l.roomRangeOne(room.first)
                  : l.roomRange(room.first, room.last),
              key: Key('room-range-$_key'),
              style: text.bodyMedium!.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: c.ink2,
              ),
            ),
          ),
          const SettingsLine(),
          if (_remove == _Remove.none)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Pressable(
                key: Key('room-remove-$_key'),
                onTap: _askRemove,
                minTapSize: const Size(0, KassaTokens.minTap),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: KassaTokens.spaceLg,
                    vertical: KassaTokens.spaceMd,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.trash2, size: 20, color: c.red),
                      const SizedBox(width: KassaTokens.spaceMd),
                      Text(
                        l.roomRemove,
                        style: text.bodyMedium!.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            _removeBox(context, l, name),
          const SizedBox(height: KassaTokens.spaceLg),
        ],
      ),
    );
  }

  /// Die Rückfrage mit "Entfernen" und "Zurück", oder bei einer offenen
  /// Bestellung der Satz dazu mit "Zurück".
  Widget _removeBox(BuildContext context, L10n l, String name) {
    final c = KassaColors.of(context);
    final blocked = _remove == _Remove.blocked;
    return Container(
      key: _questionKey,
      margin: const EdgeInsets.only(top: KassaTokens.spaceLg),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        border: Border.all(color: c.line, width: KassaTokens.borderButton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              blocked ? l.roomRemoveBlocked(_open) : l.roomRemoveQuestion(name),
              key: Key(blocked ? 'room-remove-blocked' : 'room-remove-question'),
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
            ),
          ),
          if (_failed) const FailedHint(),
          const SizedBox(height: KassaTokens.spaceXl),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  key: const Key('room-remove-back'),
                  label: l.roomRemoveBack,
                  filled: false,
                  height: 60,
                  onPressed: _back,
                ),
              ),
              if (!blocked) ...[
                const SizedBox(width: KassaTokens.spaceLg),
                Expanded(
                  child: KeyedSubtree(
                    key: const Key('room-remove-confirm'),
                    child: OutlinedDangerButton(
                      label: l.roomRemoveConfirm,
                      onPressed: _confirmRemove,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Eine Zeile mit Zähler: Titel links, rechts Minus, Zahl und Plus (56 dp,
/// von links nach rechts auch auf Arabisch, wie Zahlen).
class _Counter extends StatelessWidget {
  const _Counter({
    required this.title,
    required this.keyPart,
    required this.roomKey,
    required this.value,
    required this.minusOn,
    required this.plusOn,
    required this.onMinus,
    required this.onPlus,
  });

  final String title;

  /// `first` oder `count`: der Teil der Schlüssel der Tasten.
  final String keyPart;
  final String roomKey;
  final int value;
  final bool minusOn, plusOn;
  final VoidCallback onMinus, onPlus;

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      title: title,
      control: Ltr(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StepButton(
              key: Key('room-$keyPart-minus-$roomKey'),
              icon: LucideIcons.minus,
              label: '$title −',
              onTap: minusOn ? onMinus : null,
            ),
            SizedBox(
              width: 56,
              child: Text(
                '$value',
                key: Key('room-$keyPart-value-$roomKey'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            StepButton(
              key: Key('room-$keyPart-plus-$roomKey'),
              icon: LucideIcons.plus,
              label: '$title +',
              onTap: plusOn ? onPlus : null,
            ),
          ],
        ),
      ),
    );
  }
}
