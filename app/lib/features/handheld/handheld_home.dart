// Stufe 4b-1 (Spec 5.2, 5.3): die Wurzel der App am Handgerät. Sie steht
// statt Einrichtung, Anmeldung und Kassa, sobald die Rolle des Geräts
// "Handgerät" ist.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../remote/remote_providers.dart';
import '../../ui/kassa_logo.dart';
import '../../ui/tokens.dart';
import 'link_status.dart';

/// Wurzel des Handgeräts. Zeigt je nach Phase und Anmeldung: Verbinden, PIN,
/// Tische (Task 12), die gesperrten Bildschirme (Task 15). In dieser
/// Aufgabe: Verbinden und ein Platzhalter mit `Key('handheld-pin')`.
class HandheldHome extends ConsumerWidget {
  const HandheldHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    // Bis der erste Stand der Kassa da ist: Verbinden.
    final hasMirror = ref.watch(mirrorProvider.select((m) => m != null));
    return Scaffold(
      backgroundColor: c.ground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(
                KassaTokens.spaceXxl,
                KassaTokens.spaceXl,
                KassaTokens.spaceXxl,
                KassaTokens.spaceXl,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: LinkStatus(),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: KassaTokens.motionFade,
                child: hasMirror
                    ? const _PinPlaceholder(key: Key('handheld-pin'))
                    : const _Connecting(key: Key('handheld-connecting')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Name des Betriebs und Nummer des Geräts, groß in der Mitte.
class _Identity extends ConsumerWidget {
  const _Identity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final state = ref.watch(clientStateProvider);
    final saved = ref.watch(handheldLinkProvider).value;
    final name = state.registerName ?? saved?.name;
    final number = state.number ?? saved?.number;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const KassaLogo(size: 56),
        const SizedBox(height: KassaTokens.spaceXxl),
        if (name != null)
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.headlineLarge!.copyWith(fontSize: 28),
          ),
        if (number != null) ...[
          const SizedBox(height: KassaTokens.spaceXs),
          Text(
            L10n.of(context).handheldNumber(number),
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.ink2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

class _Connecting extends StatelessWidget {
  const _Connecting({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(KassaTokens.spaceHuge),
        child: _Identity(),
      ),
    );
  }
}

/// Platzhalter für die PIN (Task 12 setzt hier das Zahlenfeld ein).
class _PinPlaceholder extends StatelessWidget {
  const _PinPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(KassaTokens.spaceHuge),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Identity(),
            const SizedBox(height: KassaTokens.spaceHuge),
            Text(
              L10n.of(context).loginTitle,
              textAlign: TextAlign.center,
              style: text.titleLarge!.copyWith(fontSize: 20),
            ),
          ],
        ),
      ),
    );
  }
}
