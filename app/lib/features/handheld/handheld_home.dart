// Stufe 4b-1 (Spec 5.2, 5.3): die Wurzel der App am Handgerät. Sie steht
// statt Einrichtung, Anmeldung und Kassa, sobald die Rolle des Geräts
// "Handgerät" ist.

import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/mirror.dart' show MissingSlip;
import '../../remote/remote_providers.dart';
import '../../ui/kassa_logo.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../login/pin_screen.dart' show LoginLanguageButton;
import '../login/session.dart';
import 'handheld_pin_screen.dart';
import 'handheld_tables_screen.dart';
import 'link_status.dart';

/// Wurzel des Handgeräts. Zeigt je nach Phase und Anmeldung: Verbinden
/// (`handheld-connecting`, bis der erste Stand der Kassa da ist), die PIN
/// (`handheld-pin`), die Tische (`handheld-tables`) und nach einem Tipp auf
/// einen Tisch die Bestellung (Task 13; bis dahin ein Platzhalter
/// `handheld-order`). Wer angemeldet ist, sagt die Kassa
/// ([clientStateProvider]); die Wurzel übernimmt die Person in
/// [sessionProvider] (für "Alle" / "Meine").
class HandheldHome extends ConsumerStatefulWidget {
  const HandheldHome({super.key});

  @override
  ConsumerState<HandheldHome> createState() => _HandheldHomeState();
}

class _HandheldHomeState extends ConsumerState<HandheldHome> {
  /// Der Tisch (oder die Theke), der gerade offen ist.
  HandheldTarget? _target;

  /// Die fehlenden Küchenbons, die das Gerät schon kennt (für das Brummen);
  /// null, solange niemand angemeldet ist. Steht hier über den Tischen und
  /// der Bestellung, damit ein Bon auch brummt, während ein Tisch offen ist.
  Set<String>? _knownSlips;

  static Set<String> _slipIds(List<MissingSlip>? slips) => {
    for (final s in slips ?? const <MissingSlip>[]) s.slipId,
  };

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    // Die Person der Kassa gilt am Gerät; abgemeldet (auch von der Kassa
    // aus): zurück zur PIN.
    ref.listen(clientStateProvider.select((s) => s.staff), (_, staff) {
      ref.read(sessionProvider.notifier).adopt(staff);
      if (staff == null) {
        _knownSlips = null;
        if (_target != null) setState(() => _target = null);
      }
    });
    // Ein Küchenbon fehlt neu, während jemand angemeldet ist: einmal kurz
    // brummen (der Kellner steht nicht bei der Kassa). Was beim Anmelden
    // schon fehlt, brummt nicht.
    ref.listen(mirrorProvider.select((m) => m?.missingSlips), (_, next) {
      final known = _knownSlips;
      if (known == null) return;
      final ids = _slipIds(next);
      _knownSlips = ids;
      if (ids.difference(known).isNotEmpty) {
        unawaited(HapticFeedback.vibrate());
      }
    });
    // Bis der erste Stand der Kassa da ist: Verbinden.
    final hasMirror = ref.watch(mirrorProvider.select((m) => m != null));
    final staff = ref.watch(clientStateProvider.select((s) => s.staff));
    if (staff == null) {
      _knownSlips = null;
    } else {
      _knownSlips ??= _slipIds(ref.read(mirrorProvider)?.missingSlips);
    }
    final target = _target;
    final instant = MediaQuery.disableAnimationsOf(context);
    final duration = instant ? Duration.zero : KassaTokens.motionFade;
    if (!hasMirror || staff == null) {
      // Verbinden und PIN: der Zustand der Verbindung steht oben fest (mit
      // der PIN daneben die Sprachtaste wie an der Kassa).
      return Scaffold(
        backgroundColor: c.ground,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXxl,
                  KassaTokens.spaceMd,
                  KassaTokens.spaceMd,
                  0,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: KassaTokens.handheldMinTap,
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: LinkStatus(),
                        ),
                      ),
                      if (hasMirror) ...[
                        const SizedBox(width: KassaTokens.spaceMd),
                        const LoginLanguageButton(
                          height: KassaTokens.handheldMinTap,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: duration,
                  child: hasMirror
                      ? const HandheldPinScreen(key: Key('handheld-pin'))
                      : const _Connecting(key: Key('handheld-connecting')),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final Widget body = target != null
        ? HandheldOrderPlaceholder(
            key: const Key('handheld-order'),
            target: target,
            onBack: () => setState(() => _target = null),
          )
        : HandheldTablesScreen(
            key: const Key('handheld-tables'),
            onOpen: (t) => setState(() => _target = t),
          );
    return Scaffold(
      backgroundColor: c.ground,
      body: SafeArea(
        child: AnimatedSwitcher(duration: duration, child: body),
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

/// Name und Nummer in der Mitte, bis der erste Stand da ist.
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

/// Platzhalter für die Bestellung an [target] (Task 13 setzt hier den
/// Bildschirm der Bestellung ein): der Name des Platzes und "Zurück"
/// (`handheld-order-back`).
class HandheldOrderPlaceholder extends StatelessWidget {
  const HandheldOrderPlaceholder({
    super.key,
    required this.target,
    required this.onBack,
  });

  final HandheldTarget target;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final number = target.number;
    final name = switch ((target.kind, number)) {
      (OrderKind.table, final n?) => l.tablesTable(n),
      (OrderKind.counter, final n?) => l.tablesCounter(n),
      _ => l.handheldCounterNew,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(KassaTokens.spaceXl),
          child: Row(
            children: [
              Pressable(
                key: const Key('handheld-order-back'),
                onTap: onBack,
                semanticLabel: l.handheldBack,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: KassaTokens.handheldMinTap,
                    minHeight: KassaTokens.handheldMinTap,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                    border: Border.all(
                      color: c.line,
                      width: KassaTokens.borderThin,
                    ),
                  ),
                  child: Icon(
                    directionalIcon(
                      context,
                      ltr: LucideIcons.arrowLeft,
                      rtl: LucideIcons.arrowRight,
                    ),
                    size: 22,
                    color: c.ink,
                  ),
                ),
              ),
              const SizedBox(width: KassaTokens.spaceLg),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
