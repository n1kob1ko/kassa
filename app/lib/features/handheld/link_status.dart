// Stufe 4b-1 (Spec 5.3): die kleine Zeile am Handgerät, die sagt, ob die
// Kassa erreichbar ist.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart';
import '../../remote/remote_providers.dart';
import '../../ui/tokens.dart';

/// Kleine Zeile mit Punkt und Text: "Verbunden mit YICHI" (grün),
/// "Verbinde …", "Keine Verbindung zur Kassa" (rot).
class LinkStatus extends ConsumerWidget {
  const LinkStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final state = ref.watch(clientStateProvider);
    final saved = ref.watch(handheldLinkProvider).value?.name;
    final name = state.registerName ?? saved ?? '';
    final (String label, Color dot, Color ink) = switch (state.phase) {
      LinkPhase.online => (l.linkOnline(name), c.green, c.ink),
      LinkPhase.connecting => (l.linkConnecting, c.ink2, c.ink2),
      _ => (l.linkOffline, c.red, c.red),
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: KassaTokens.motionFade,
            curve: KassaTokens.motionCurve,
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: KassaTokens.spaceMd),
          Flexible(
            child: Text(
              label,
              key: const Key('link-status'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
