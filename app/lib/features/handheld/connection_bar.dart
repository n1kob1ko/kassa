// Stufe 4b-1 (Spec 5.2 "Wiederfinden", 5.3 "Keine Verbindung"): was das
// Handgerät zeigt, wenn die Verbindung zur Kassa weg ist. Der rote Balken
// oben, der abgeblendete Stand darunter und wann "Kassa nicht gefunden"
// gilt. Keine Zeit kommt von der Uhr des Geräts: Fristen laufen über
// Zeitgeber, und "Stand von 19:42" ist die Uhr der Kassa (`mirror.at`).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart';
import '../../remote/remote_providers.dart';
import '../../ui/ltr.dart';
import '../../ui/tokens.dart';

/// So lange muss die Verbindung weg sein, bis der rote Balken kommt (ein
/// kurzer Wechsel lässt ihn nicht aufblitzen).
const handheldOfflineAfter = Duration(seconds: 1);

/// So lange sucht das Handgerät nach einem Verlust (oder ab dem Start),
/// bevor es "Kassa nicht gefunden" sagt.
const handheldNotFoundAfter = Duration(seconds: 10);

/// true, sobald die Phase [handheldOfflineAfter] lang nicht `online` ist;
/// false, sobald sie es wieder ist.
final handheldOfflineProvider = NotifierProvider<HandheldOffline, bool>(
  HandheldOffline.new,
);

class HandheldOffline extends Notifier<bool> {
  Timer? _timer;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
      (_, online) => _follow(online),
    );
    _follow(ref.read(clientStateProvider).phase == LinkPhase.online);
    return false;
  }

  void _follow(bool online) {
    if (online) {
      _timer?.cancel();
      _timer = null;
      if (stateOrNull == true) state = false;
      return;
    }
    _timer ??= Timer(handheldOfflineAfter, () {
      _timer = null;
      state = true;
    });
  }
}

/// true: "Kassa nicht gefunden" gilt. Die Phase ist `notFound`, und das
/// Gerät war [handheldNotFoundAfter] lang ohne Verbindung (ab dem Start oder
/// ab dem Verlust). Danach zeigt jedes neue `notFound` es sofort (etwa nach
/// "Noch einmal suchen"), bis die Verbindung wieder steht. Ob es jemand zu
/// sehen bekommt, entscheidet die Wurzel (nur ohne Anmeldung).
final handheldNotFoundProvider = NotifierProvider<HandheldNotFound, bool>(
  HandheldNotFound.new,
);

class HandheldNotFound extends Notifier<bool> {
  Timer? _timer;
  bool _due = false;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(
      clientStateProvider.select((s) => s.phase),
      (_, phase) => state = _follow(phase),
    );
    return _follow(ref.read(clientStateProvider).phase);
  }

  bool _follow(LinkPhase phase) {
    if (phase == LinkPhase.online) {
      _timer?.cancel();
      _timer = null;
      _due = false;
      return false;
    }
    if (!_due) {
      _timer ??= Timer(handheldNotFoundAfter, () {
        _timer = null;
        _due = true;
        state =
            ref.read(clientStateProvider).phase == LinkPhase.notFound;
      });
    }
    return _due && phase == LinkPhase.notFound;
  }
}

/// Der rote Balken "Keine Verbindung zur Kassa" (`hh-offline-bar`) mit der
/// Zeile "Stand von 19:42" (`hh-stale-at`, die Uhr der Kassa). Deutlich,
/// aber ruhig: kein Blinken. Mit Verbindung nimmt er keinen Platz ein.
class ConnectionBar extends ConsumerWidget {
  const ConnectionBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(handheldOfflineProvider)) return const SizedBox.shrink();
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final at = ref.watch(mirrorProvider.select((m) => m?.at))?.toLocal();
    final hhmm = at == null
        ? null
        : '${at.hour.toString().padLeft(2, '0')}:'
              '${at.minute.toString().padLeft(2, '0')}';
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('hh-offline-bar'),
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        color: c.red,
        child: Row(
          children: [
            Icon(
              LucideIcons.wifiOff,
              size: KassaTokens.handheldIcon,
              color: c.card,
            ),
            const SizedBox(width: KassaTokens.spaceLg),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.linkOffline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium!.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      color: c.card,
                    ),
                  ),
                  if (hhmm != null)
                    Text(
                      l.handheldStaleAt(ltrIsolate(context, hhmm)),
                      key: const Key('hh-stale-at'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium!.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: c.card,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blendet den Stand der Kassa ab, solange [dimmed] (ohne Verbindung). Er
/// bleibt lesbar und nimmt weiter Tipps an ("Neu" gehört dem Gerät). Mit
/// Verbindung liegt keine Ebene darüber (das Bild ist genau wie ohne diese
/// Hülle); der Inhalt behält beim Wechsel seinen Zustand (Rollen, Auswahl).
class StaleDim extends StatefulWidget {
  const StaleDim({super.key, required this.dimmed, required this.child});

  final bool dimmed;
  final Widget child;

  @override
  State<StaleDim> createState() => _StaleDimState();
}

class _StaleDimState extends State<StaleDim> {
  final _keep = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _keep, child: widget.child);
    if (!widget.dimmed) return child;
    return Opacity(opacity: KassaTokens.handheldStaleOpacity, child: child);
  }
}
