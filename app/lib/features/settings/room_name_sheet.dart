import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/room_settings.dart';
import '../../data/settings_repository.dart';
import '../../domain/room.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/close_if_current.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
import '../../ui/pressable.dart';
import '../../ui/room_texts.dart';
import '../../ui/tokens.dart';

/// Öffnet das Blatt mit den Namen der Räume als große Tasten. Ein Tipp auf
/// einen freien Namen schließt das Blatt und ruft [onPick] mit dem Schlüssel
/// auf; ein vergebener Name ist gesperrt (Haken, abgeblendet) und tut nichts.
Future<void> showRoomNameSheet(
  BuildContext context, {
  required void Function(String key) onPick,
}) => showKassaSheet<void>(
  context,
  builder: (context) => RoomNameSheet(onPick: onPick),
);

/// Der Inhalt des Blatts: Überschrift "Raum" und die zehn Namen der festen
/// Liste, zwei oder vier nebeneinander.
class RoomNameSheet extends ConsumerWidget {
  const RoomNameSheet({super.key, required this.onPick});

  final void Function(String key) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final taken = {
      for (final r
          in (ref.watch(settingsStreamProvider).value ??
                  const RegisterSettings())
              .tableLayout
              .rooms)
        r.key,
    };
    return SingleChildScrollView(
      child: Padding(
        key: const Key('room-name-sheet'),
        padding: EdgeInsets.fromLTRB(
          KassaTokens.spaceHuge,
          0,
          KassaTokens.spaceHuge,
          KassaTokens.spaceHuge + bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.roomSheetTitle,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: KassaTokens.spaceXxl),
            LayoutBuilder(
              builder: (context, box) {
                final columns = box.maxWidth >= 560 ? 4 : 2;
                const gap = KassaTokens.spaceMd;
                final width = (box.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final key in roomKeys)
                      SizedBox(
                        width: width,
                        child: _NameButton(
                          key: Key('room-name-$key'),
                          label: roomName(l, key),
                          taken: taken.contains(key),
                          onTap: () {
                            if (!closeIfCurrent(ModalRoute.of(context))) {
                              return;
                            }
                            onPick(key);
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NameButton extends StatelessWidget {
  const _NameButton({
    super.key,
    required this.label,
    required this.taken,
    required this.onTap,
  });

  final String label;
  final bool taken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: taken ? null : onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.languageButtonHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Vergeben: nicht nur abgeblendet, auch mit Haken.
            if (taken) ...[
              Icon(LucideIcons.check, size: 18, color: c.ink),
              const SizedBox(width: KassaTokens.spaceSm),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: c.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
