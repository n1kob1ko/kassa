// Stufe 4b-1 (Spec 5.2, 5.3): die Wurzel der App am Handgerät. Sie steht
// statt Einrichtung, Anmeldung und Kassa, sobald die Rolle des Geräts
// "Handgerät" ist.

import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart' show translationRepositoryProvider;
import '../../l10n/generated/l10n.dart';
import '../../remote/mirror.dart' show MissingSlip;
import '../../remote/remote_providers.dart';
import '../../ui/kassa_logo.dart';
import '../../ui/tokens.dart';
import '../login/pin_screen.dart' show LoginLanguageButton;
import '../login/session.dart';
import 'handheld_commands.dart' show handheldPlaceName;
import 'handheld_drafts.dart' show Placed;
import 'handheld_order_screen.dart';
import 'handheld_pin_screen.dart';
import 'handheld_tables_screen.dart';
import 'link_status.dart';

/// Wurzel des Handgeräts. Zeigt je nach Phase und Anmeldung: Verbinden
/// (`handheld-connecting`, bis der erste Stand der Kassa da ist), die PIN
/// (`handheld-pin`), die Tische (`handheld-tables`) und nach einem Tipp auf
/// einen Tisch die Bestellung (`handheld-order`, [HandheldOrderScreen]). Wer
/// angemeldet ist, sagt die Kassa ([clientStateProvider]); die Wurzel
/// übernimmt die Person in [sessionProvider] (für "Alle" / "Meine"). Das
/// Wörterbuch der Speisekarte aus dem Stand schreibt sie bei jeder Änderung
/// in die eigene Tabelle (für [menuTextProvider]).
class HandheldHome extends ConsumerStatefulWidget {
  const HandheldHome({super.key});

  @override
  ConsumerState<HandheldHome> createState() => _HandheldHomeState();
}

class _HandheldHomeState extends ConsumerState<HandheldHome> {
  /// Der Tisch (oder die Theke), der gerade offen ist.
  HandheldTarget? _target;

  /// "Tisch 5: bestellt." für die Tische, nach "Bestellen".
  String? _placed;

  /// Die fehlenden Küchenbons, die das Gerät schon kennt (für das Brummen);
  /// null, solange niemand angemeldet ist. Steht hier über den Tischen und
  /// der Bestellung, damit ein Bon auch brummt, während ein Tisch offen ist.
  Set<String>? _knownSlips;

  static Set<String> _slipIds(List<MissingSlip>? slips) => {
    for (final s in slips ?? const <MissingSlip>[]) s.slipId,
  };

  @override
  void initState() {
    super.initState();
    // Das Wörterbuch der Kassa ersetzt das eigene, damit die Namen der
    // Speisekarte in der Sprache des Geräts stehen.
    ref.listenManual(mirrorProvider.select((m) => m?.dictionary), (_, d) {
      if (d == null) return;
      unawaited(
        ref
            .read(translationRepositoryProvider)
            .replaceAll(d)
            .catchError((Object _) {}),
      );
    }, fireImmediately: true);
  }

  /// Die Kassa hat die Runde gespeichert: zurück zu den Tischen mit "Tisch
  /// 5: bestellt."; gilt "Nach jeder Bestellung abmelden", zur PIN.
  void _onPlaced(Placed p) {
    final l = L10n.of(context);
    final logout =
        ref.read(mirrorProvider)?.config.logoutAfterOrder ?? false;
    setState(() {
      _target = null;
      _placed = logout
          ? null
          : l.handheldPlaced(handheldPlaceName(l, p.kind, p.number));
    });
    if (logout) ref.read(handheldClientProvider).logout();
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    // Die Person der Kassa gilt am Gerät; abgemeldet (auch von der Kassa
    // aus): zurück zur PIN.
    ref.listen(clientStateProvider.select((s) => s.staff), (_, staff) {
      ref.read(sessionProvider.notifier).adopt(staff);
      if (staff == null) {
        _knownSlips = null;
        _placed = null;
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
    // Der Satz geht genau einmal an die Tische, die jetzt entstehen; nie an
    // eine spätere Anmeldung oder nach einem neuen Verbinden.
    final placed = target == null ? _placed : null;
    _placed = null;
    final Widget body = target != null
        ? HandheldOrderScreen(
            key: const Key('handheld-order'),
            target: target,
            onTables: () => setState(() => _target = null),
            onPlaced: _onPlaced,
          )
        : HandheldTablesScreen(
            key: const Key('handheld-tables'),
            placed: placed,
            onOpen: (t) => setState(() {
              _target = t;
              _placed = null;
            }),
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
