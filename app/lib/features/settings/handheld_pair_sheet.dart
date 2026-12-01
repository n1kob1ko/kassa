// Stufe 4b-1 (Spec 5.2): das Blatt "Handgerät verbinden" an der Kassa. Es
// zeigt den QR-Code für ein neues Handgerät und schließt, sobald sich das
// Gerät damit wirklich verbunden hat.
//
// Der Code gilt fünf Minuten (pairingValid) und für ein Gerät. Die Zentrale
// meldet einen Code, der nie verbunden wird, nicht von selbst: Das Blatt hat
// darum seine eigene Frist. Wer "Schließen" tippt oder die Frist verstreichen
// lässt, macht den Code ungültig; danach ist nichts mehr offen.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../remote/hub.dart';
import '../../remote/pairing_code.dart';
import '../../remote/remote_providers.dart';
import '../../remote/secure_link.dart' show handheldPort, pairingValid;
import '../../ui/primary_button.dart';
import '../../ui/qr_view.dart';
import '../../ui/tokens.dart';

/// Größe des QR-Codes im Blatt (mindestens 240 dp, Spec 5.2).
const handheldQrSize = 280.0;

/// Öffnet das Blatt über einer Abdunkelung. Ergebnis: die Nummer des
/// Handgeräts, das sich eben verbunden hat; null nach "Schließen".
Future<int?> showHandheldPairSheet(BuildContext context) {
  final instant = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<int>(
    context: context,
    barrierDismissible: false,
    barrierColor: KassaTokens.scrim,
    transitionDuration: instant ? Duration.zero : KassaTokens.motionFade,
    pageBuilder: (context, _, _) => const HandheldPairSheet(),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: KassaTokens.motionCurve),
      child: child,
    ),
  );
}

enum _Phase { loading, code, noWifi, expired, failed }

class HandheldPairSheet extends ConsumerStatefulWidget {
  const HandheldPairSheet({super.key});

  @override
  ConsumerState<HandheldPairSheet> createState() => _HandheldPairSheetState();
}

class _HandheldPairSheetState extends ConsumerState<HandheldPairSheet> {
  _Phase _phase = _Phase.loading;

  /// Der Code, der gerade gilt und noch nicht verbunden ist.
  PairingCode? _code;

  /// Hält die Zentrale, solange das Blatt offen ist.
  ProviderSubscription<HandheldHub>? _hubSub;
  HandheldHub? _hub;
  Timer? _deadline;

  /// Jeder neue Code zählt weiter; was zu einem älteren gehört, zählt nicht.
  int _generation = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_newCode());
  }

  @override
  void dispose() {
    _generation++;
    _deadline?.cancel();
    _dropCode();
    _hubSub?.close();
    super.dispose();
  }

  void _set(_Phase phase) {
    if (mounted) setState(() => _phase = phase);
  }

  /// Der Code, mit dem sich niemand verbunden hat, gilt nicht mehr.
  void _dropCode() {
    final code = _code;
    _code = null;
    final hub = _hub;
    if (code == null || hub == null) return;
    unawaited(hub.remove(code.deviceId).catchError((Object _) {}));
  }

  Future<void> _newCode() async {
    final generation = ++_generation;
    _deadline?.cancel();
    _dropCode();
    if (_phase != _Phase.loading) _set(_Phase.loading);
    final addresses = await ref.read(ownAddressesProvider)();
    if (!mounted || generation != _generation) return;
    if (addresses.isEmpty) {
      // Ohne WLAN kein Code und keine Zentrale.
      _set(_Phase.noWifi);
      return;
    }
    final sub = _hubSub ??= ref.listenManual(handheldHubProvider, (_, _) {});
    final hub = _hub = sub.read();
    final configured = ref.read(hubPortsProvider).tcp;
    final PairingCode code;
    try {
      code = await hub.startPairing(
        addresses: addresses,
        port: configured == 0 ? handheldPort : configured,
      );
    } on Object {
      if (mounted && generation == _generation) _set(_Phase.failed);
      return;
    }
    if (!mounted || generation != _generation) {
      unawaited(hub.remove(code.deviceId).catchError((Object _) {}));
      return;
    }
    _code = code;
    _set(_Phase.code);
    _deadline = Timer(pairingValid, () {
      if (!mounted || generation != _generation) return;
      _dropCode();
      _set(_Phase.expired);
    });
    unawaited(
      hub.paired(code).then((_) {
        if (!mounted || generation != _generation || _closing) return;
        _closing = true;
        // Verbunden: der Code bleibt beim Gerät.
        _code = null;
        _deadline?.cancel();
        Navigator.of(context).pop(code.number);
      }, onError: (Object _) {}),
    );
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final body = text.bodyMedium!.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: c.ink,
    );
    final strong = body.copyWith(fontWeight: FontWeight.w700);
    final code = _code;

    final Widget picture = switch (_phase) {
      _Phase.code when code != null => QrView(
        key: const Key('handheld-pair-qr'),
        data: code.encode(),
        size: handheldQrSize,
        label: l.handheldPairQr,
      ),
      // Der Code entsteht in einem Augenblick: ohne Bewegung.
      _Phase.loading || _Phase.code => _Placeholder(
        child: Icon(LucideIcons.qrCode, size: 56, color: c.line),
      ),
      _Phase.noWifi => _Placeholder(
        child: Icon(LucideIcons.wifiOff, size: 56, color: c.ink2),
      ),
      _Phase.expired => _Placeholder(
        child: Icon(LucideIcons.timerOff, size: 56, color: c.ink2),
      ),
      _Phase.failed => _Placeholder(
        child: Icon(LucideIcons.qrCode, size: 56, color: c.ink2),
      ),
    };

    final List<Widget> words = switch (_phase) {
      _Phase.loading || _Phase.code => [
        Text(l.handheldPairHint, style: body),
        const SizedBox(height: KassaTokens.spaceXl),
        Text(
          l.handheldPairValid,
          style: body.copyWith(color: c.ink2, fontSize: 15),
        ),
      ],
      _Phase.noWifi => [
        Semantics(
          liveRegion: true,
          child: Text(
            l.handheldPairNoWifi,
            key: const Key('handheld-pair-no-wifi'),
            style: strong,
          ),
        ),
      ],
      _Phase.expired || _Phase.failed => [
        Semantics(
          liveRegion: true,
          child: Text(
            _phase == _Phase.expired
                ? l.handheldPairExpired
                : l.handheldPairFailed,
            key: Key(
              _phase == _Phase.expired
                  ? 'handheld-pair-expired'
                  : 'handheld-pair-failed',
            ),
            style: strong,
          ),
        ),
        const SizedBox(height: KassaTokens.spaceXxl),
        PrimaryButton(
          key: const Key('handheld-pair-new'),
          label: l.handheldPairNewCode,
          icon: LucideIcons.qrCode,
          height: 64,
          onPressed: () => unawaited(_newCode()),
        ),
      ],
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(KassaTokens.spaceXxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Material(
            key: const Key('handheld-pair-sheet'),
            color: c.card,
            borderRadius: BorderRadius.circular(KassaTokens.radiusCard),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(32, 28, 32, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(l.handheldCardPair, style: text.headlineMedium),
                  ),
                  const SizedBox(height: KassaTokens.spaceHuge),
                  LayoutBuilder(
                    builder: (context, box) {
                      // Schmal: der Code über dem Text.
                      if (box.maxWidth < handheldQrSize * 2) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(child: picture),
                            const SizedBox(height: KassaTokens.spaceHuge),
                            ...words,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          picture,
                          const SizedBox(width: KassaTokens.spaceHuge + 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: words,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: KassaTokens.spaceHuge),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: SizedBox(
                      width: 200,
                      child: PrimaryButton(
                        key: const Key('handheld-pair-close'),
                        label: l.handheldPairClose,
                        filled: false,
                        height: 64,
                        onPressed: _close,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Fläche des Codes, wenn es keinen gibt: gleich groß, ruhig.
class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Container(
      width: handheldQrSize,
      height: handheldQrSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(KassaTokens.radiusMd),
      ),
      child: child,
    );
  }
}
