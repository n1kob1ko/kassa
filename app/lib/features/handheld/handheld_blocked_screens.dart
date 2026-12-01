// Stufe 4b-1 (Spec 5.2 "Wiederfinden", 5.5 "Versionen"): die Bildschirme
// des Handgeräts, wenn es die Kassa nicht erreicht oder nicht darf. Jeder
// zeigt einen Satz und höchstens zwei große Tasten; sie stoßen nur den
// Client an (suchen, versuchen) oder öffnen die Kamera. Kein Auftrag geht
// von hier hinaus.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';

/// "Kassa nicht gefunden. Ist die Kassa an und im selben WLAN?" mit "Noch
/// einmal suchen" (`hh-search-again`) und "Neu scannen" (`hh-rescan`). Nur
/// ohne Anmeldung (Start, PIN); die Wurzel setzt den Zustand der Verbindung
/// darüber.
class HandheldNotFoundView extends StatelessWidget {
  const HandheldNotFoundView({
    super.key = const Key('hh-not-found'),
    required this.onSearchAgain,
    required this.onRescan,
  });

  final VoidCallback onSearchAgain;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    return _Blocked(
      icon: LucideIcons.searchX,
      tone: c.red,
      text: l.handheldNotFound,
      actions: [
        PrimaryButton(
          key: const Key('hh-search-again'),
          label: l.handheldSearchAgain,
          icon: LucideIcons.refreshCw,
          labelSize: 18,
          height: KassaTokens.handheldPlaceHeight,
          onPressed: onSearchAgain,
        ),
        PrimaryButton(
          key: const Key('hh-rescan'),
          label: l.handheldRescan,
          icon: LucideIcons.qrCode,
          filled: false,
          height: KassaTokens.handheldPlaceHeight,
          onPressed: onRescan,
        ),
      ],
    );
  }
}

/// "Dieses Handgerät ist an der Kassa nicht mehr angemeldet." (`hh-removed`)
/// mit "Noch einmal versuchen" (`hh-retry`) und "Neu scannen" (`hh-rescan`).
/// Über den ganzen Bildschirm; "Neu" bleibt am Gerät.
class HandheldRemovedScreen extends StatelessWidget {
  const HandheldRemovedScreen({
    super.key = const Key('hh-removed'),
    required this.onRetry,
    required this.onRescan,
  });

  final VoidCallback onRetry;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    return _BlockedScreen(
      child: _Blocked(
        icon: LucideIcons.smartphone,
        tone: c.red,
        text: l.handheldRemoved,
        actions: [
          PrimaryButton(
            key: const Key('hh-retry'),
            label: l.handheldTryAgain,
            icon: LucideIcons.refreshCw,
            labelSize: 18,
            height: KassaTokens.handheldPlaceHeight,
            onPressed: onRetry,
          ),
          PrimaryButton(
            key: const Key('hh-rescan'),
            label: l.handheldRescan,
            icon: LucideIcons.qrCode,
            filled: false,
            height: KassaTokens.handheldPlaceHeight,
            onPressed: onRescan,
          ),
        ],
      ),
    );
  }
}

/// Nur "Dieses Handgerät braucht Version 1.17.0." (`hh-version`) und "Noch
/// einmal versuchen" (`hh-retry`). [version] ist die Version der Kassa.
class HandheldVersionScreen extends StatelessWidget {
  const HandheldVersionScreen({
    super.key = const Key('hh-version'),
    required this.version,
    required this.onRetry,
  });

  final String version;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    return _BlockedScreen(
      child: _Blocked(
        icon: LucideIcons.smartphone,
        tone: c.ink2,
        text: l.handheldNeedsVersion(version),
        actions: [
          PrimaryButton(
            key: const Key('hh-retry'),
            label: l.handheldTryAgain,
            icon: LucideIcons.refreshCw,
            labelSize: 18,
            height: KassaTokens.handheldPlaceHeight,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

/// Der ganze Bildschirm, innerhalb der sicheren Fläche.
class _BlockedScreen extends StatelessWidget {
  const _BlockedScreen({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KassaColors.of(context).ground,
    body: SafeArea(child: child),
  );
}

/// Ein rundes Zeichen, der Satz und die Tasten darunter; rollt, wenn die
/// Schrift groß ist.
class _Blocked extends StatelessWidget {
  const _Blocked({
    required this.icon,
    required this.tone,
    required this.text,
    required this.actions,
  });

  final IconData icon;
  final Color tone;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.all(KassaTokens.spaceHuge),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (box.maxHeight - 2 * KassaTokens.spaceHuge).clamp(
              0.0,
              double.infinity,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: KassaTokens.handheldBlockedBadge,
                  height: KassaTokens.handheldBlockedBadge,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tone.withValues(alpha: 0.14),
                  ),
                  child: Icon(
                    icon,
                    size: KassaTokens.handheldBlockedIcon,
                    color: tone,
                  ),
                ),
              ),
              const SizedBox(height: KassaTokens.spaceHuge),
              Semantics(
                liveRegion: true,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge!.copyWith(
                    fontSize: 20,
                    height: 1.35,
                    color: c.ink,
                  ),
                ),
              ),
              const SizedBox(height: KassaTokens.spaceHuge),
              for (final (i, a) in actions.indexed) ...[
                if (i > 0) const SizedBox(height: KassaTokens.spaceLg),
                a,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
