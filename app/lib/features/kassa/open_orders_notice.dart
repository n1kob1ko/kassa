// "1 Bestellung ist offen" im Imbiss (Spec 5.5, Punkt 12): Wird im Imbiss ein
// Bon aus einer Bestellung storniert, stehen ihre Zeilen wieder offen. Der
// Hinweis steht dann über dem Bon und führt mit "Öffnen" zu den offenen
// Bestellungen. Ohne offene Bestellung ist hier nichts.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';

/// Der Hinweis `open-orders-notice` mit der Zahl der offenen Bestellungen
/// und der Taste "Öffnen" (`open-orders-open`, ruft [onOpen]). Er erscheint
/// und geht mit einer kurzen Größenänderung (ohne bei "Bewegung
/// reduzieren").
class OpenOrdersNotice extends ConsumerWidget {
  const OpenOrdersNotice({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(openOrdersProvider).value?.length ?? 0;
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: still ? Duration.zero : KassaTokens.motionFade,
      curve: KassaTokens.motionCurve,
      alignment: AlignmentDirectional.topCenter,
      child: count == 0
          ? const SizedBox(width: double.infinity)
          : _Notice(count: count, onOpen: onOpen),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.count, required this.onOpen});

  final int count;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    // Auf dem kleinen Tablet bleibt in der Bon-Spalte kaum Platz für die
    // Zeilen: Der Hinweis ist dort ein schmaler Streifen ohne Rand, so hoch
    // wie seine Taste.
    final compact =
        MediaQuery.sizeOf(context).height < KassaTokens.designHeight;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('open-orders-notice'),
        margin: compact
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                KassaTokens.spaceXl,
                KassaTokens.spaceXl,
                0,
              ),
        padding: EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXl,
          compact ? 0 : KassaTokens.spaceXs,
          compact ? 0 : KassaTokens.spaceXs,
          compact ? 0 : KassaTokens.spaceXs,
        ),
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: compact
              ? BorderRadius.zero
              : BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.clipboardList, size: 20, color: c.accentInk),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Text(
                l.openOrdersNotice(count),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: c.accentInk,
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Pressable(
              key: const Key('open-orders-open'),
              onTap: onOpen,
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: KassaTokens.minTap,
                  minHeight: KassaTokens.minTap,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceXxl,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: compact
                      ? BorderRadius.zero
                      : BorderRadius.circular(KassaTokens.radiusXl),
                ),
                child: Text(
                  l.openOrdersOpen,
                  maxLines: 1,
                  style: text.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                    color: c.onAccent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
