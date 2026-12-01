// Stufe 4b-1 (Spec 5.2 "Am Handgerät"): den QR-Code der Kassa scannen und
// dieses Gerät als Handgerät verbinden.
//
// Ablauf: Ein gelesener Text, der kein Code der Kassa ist, ändert nichts.
// Bei einem Code: "Verbinde …" (kein weiterer Code wird angenommen), dann
// der Reihe nach jede Adresse des Codes mit der echten Begrüßung und einer
// neuen Installation. Gelingt es: Kennung, Schlüssel und Installation in
// den geschützten Speicher, die Rolle "Handgerät" in die Datenbank, drei
// Sekunden "Verbunden mit …", dann zurück zur Wurzel (HandheldHome).
// Scheitert es: ein Satz und "Noch einmal scannen".

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../devices/qr_scanner.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/frame_channel.dart';
import '../../remote/pairing_code.dart';
import '../../remote/remote_providers.dart';
import '../../remote/secure_link.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';

/// So lange bekommt jede Adresse des Codes zum Verbinden.
const pairingDialLimit = Duration(milliseconds: 1500);

/// So lange steht "Verbunden mit …", bevor HandheldHome kommt.
const pairedStay = Duration(seconds: 3);

enum _Phase { scanning, connecting, paired, failed, denied }

enum _Failure { unreachable, expired, version }

final _secure = Random.secure();

/// 32 Zeichen Hex aus [Random.secure]: diese Installation der App.
String _newInstallId() => List.generate(
  16,
  (_) => _secure.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();

/// Merkt, ob die Kassa bei der Begrüßung von sich aus schloss (der Code
/// gilt nicht) oder nur nichts kam (Frist).
class _Watched implements FrameChannel {
  _Watched(this._inner);

  final FrameChannel _inner;
  bool peerClosed = false;

  @override
  late final Stream<Uint8List> frames = _inner.frames.transform(
    StreamTransformer.fromHandlers(
      handleDone: (sink) {
        peerClosed = true;
        sink.close();
      },
    ),
  );

  @override
  void send(Uint8List frame) => _inner.send(frame);

  @override
  Future<void> close() => _inner.close();

  @override
  String? get remoteAddress => _inner.remoteAddress;
}

/// Der Weg zum Scannen. Mit weniger Bewegung (disableAnimations) ohne
/// Übergang; sonst wie bisher.
Route<void> handheldScanRoute(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const HandheldScanScreen(),
      )
    : MaterialPageRoute<void>(builder: (_) => const HandheldScanScreen());

class HandheldScanScreen extends ConsumerStatefulWidget {
  const HandheldScanScreen({super.key});

  @override
  ConsumerState<HandheldScanScreen> createState() => _HandheldScanState();
}

class _HandheldScanState extends ConsumerState<HandheldScanScreen> {
  _Phase _phase = _Phase.scanning;
  _Failure? _failure;
  String? _requiredApp;
  String? _registerName;
  int? _number;

  /// Neu bei "Noch einmal": die Kamera startet frisch.
  int _camera = 0;
  Timer? _leave;

  @override
  void dispose() {
    _leave?.cancel();
    super.dispose();
  }

  void _onCode(String text) {
    if (!mounted || _phase != _Phase.scanning) return;
    final code = PairingCode.tryParse(text);
    if (code == null) return;
    setState(() => _phase = _Phase.connecting);
    unawaited(_pair(code));
  }

  void _onDenied() {
    if (!mounted || _phase != _Phase.scanning) return;
    setState(() => _phase = _Phase.denied);
  }

  void _scanAgain() => setState(() {
    _phase = _Phase.scanning;
    _failure = null;
    _requiredApp = null;
    _camera++;
  });

  Future<void> _pair(PairingCode code) async {
    final dial = ref.read(dialProvider);
    final appVersion = ref.read(remoteAppVersionProvider);
    final identity = DeviceIdentity(
      deviceId: code.deviceId,
      key: code.key,
      installId: _newInstallId(),
    );
    var silent = false;
    String? version;
    for (final address in code.addresses) {
      final dialing = dial(address);
      final FrameChannel raw;
      try {
        raw = await dialing.timeout(pairingDialLimit);
      } on TimeoutException {
        // Kommt die Verbindung doch noch, wird sie gleich geschlossen.
        unawaited(dialing.then((late) => late.close(), onError: (Object _) {}));
        continue;
      } on Object {
        continue;
      }
      final channel = _Watched(raw);
      try {
        final opened = await openLink(
          channel,
          identity: identity,
          appVersion: appVersion,
        );
        // Der Client verbindet sich gleich selbst; diese Begrüßung hat das
        // Gerät an die Kassa gebunden.
        await opened.link.close();
        await _paired(identity, address, opened.registerName, opened.number);
        return;
      } on LinkRefused catch (e) {
        if (e.reason == 'version') {
          version = e.requiredApp ?? code.appVersion;
        } else if (channel.peerClosed) {
          silent = true;
        }
      } on Object {
        unawaited(raw.close());
      }
    }
    _fail(
      version != null
          ? _Failure.version
          : silent
          ? _Failure.expired
          : _Failure.unreachable,
      requiredApp: version,
    );
  }

  Future<void> _paired(
    DeviceIdentity identity,
    String address,
    String registerName,
    int number,
  ) async {
    try {
      await ref.read(identityStoreProvider).write(identity);
      await ref
          .read(settingsRepositoryProvider)
          .becomeHandheld(
            registerName: registerName,
            registerAddress: address,
            number: number,
          );
    } on Object {
      // Ohne gespeicherten Schlüssel kein Handgerät; die Rolle bleibt.
      _fail(_Failure.unreachable);
      return;
    }
    if (!mounted) return;
    setState(() {
      _phase = _Phase.paired;
      _registerName = registerName;
      _number = number;
    });
    _leave = Timer(pairedStay, () {
      if (!mounted) return;
      // Unter diesem Bildschirm steht jetzt HandheldHome.
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  void _fail(_Failure failure, {String? requiredApp}) {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.failed;
      _failure = failure;
      _requiredApp = requiredApp;
    });
  }

  String _failureText(L10n l) => switch (_failure) {
    _Failure.expired => l.handheldCodeExpired,
    _Failure.version => l.handheldNeedsVersion(_requiredApp ?? ''),
    _ => l.handheldUnreachable,
  };

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final busy = _phase == _Phase.connecting || _phase == _Phase.paired;
    final Widget stage = switch (_phase) {
      _Phase.scanning || _Phase.connecting => _CameraStage(
        key: ValueKey('camera-$_camera'),
        builder: ref.watch(qrScanBuilderProvider),
        onCode: _onCode,
        onDenied: _onDenied,
        connecting: _phase == _Phase.connecting,
      ),
      _Phase.paired => _Message(
        key: const ValueKey('paired'),
        icon: LucideIcons.check,
        tone: c.green,
        text: l.handheldPaired(_registerName ?? '', _number ?? 0),
        textKey: const Key('handheld-paired'),
      ),
      _Phase.failed => _Message(
        key: const ValueKey('failed'),
        icon: switch (_failure) {
          _Failure.expired => LucideIcons.qrCode,
          _Failure.version => LucideIcons.smartphone,
          _ => LucideIcons.wifiOff,
        },
        tone: c.red,
        text: _failureText(l),
        textKey: const Key('handheld-scan-failure'),
        action: PrimaryButton(
          key: const Key('scan-again'),
          label: l.handheldScanAgain,
          labelSize: 18,
          height: KassaTokens.primaryActionHeight,
          onPressed: _scanAgain,
        ),
      ),
      _Phase.denied => _Message(
        key: const ValueKey('denied'),
        icon: LucideIcons.cameraOff,
        tone: c.red,
        text: l.handheldCameraDenied,
        textKey: const Key('handheld-camera-denied'),
        action: PrimaryButton(
          key: const Key('camera-retry'),
          label: l.handheldCameraRetry,
          labelSize: 18,
          height: KassaTokens.primaryActionHeight,
          onPressed: _scanAgain,
        ),
      ),
    };
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: c.ground,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(KassaTokens.spaceXxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l.handheldScanHint,
                  key: const Key('handheld-scan-hint'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: KassaTokens.spaceXxl),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : KassaTokens.motionFade,
                    child: stage,
                  ),
                ),
                const SizedBox(height: KassaTokens.spaceXxl),
                PrimaryButton(
                  key: const Key('handheld-scan-back'),
                  label: l.handheldBack,
                  filled: false,
                  height: KassaTokens.courseCallHeight,
                  onPressed: busy ? null : () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Das Bild der Kamera mit Sucherrahmen; während des Verbindens abgedunkelt
/// mit "Verbinde …".
class _CameraStage extends StatelessWidget {
  const _CameraStage({
    super.key,
    required this.builder,
    required this.onCode,
    required this.onDenied,
    required this.connecting,
  });

  final QrScanBuilder builder;
  final void Function(String text) onCode;
  final VoidCallback onDenied;
  final bool connecting;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(KassaTokens.radiusCard),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: c.solid,
            child: builder(onCode: onCode, onDenied: onDenied),
          ),
          // Der Rahmen zeigt, wohin der Code gehört.
          IgnorePointer(
            child: Center(
              child: FractionallySizedBox(
                widthFactor: 0.68,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        KassaTokens.radiusCard,
                      ),
                      border: Border.all(
                        color: KassaTokens.paper.withValues(alpha: 0.9),
                        width: KassaTokens.focusRing,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: connecting ? 1 : 0,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : KassaTokens.motionFade,
            child: IgnorePointer(
              ignoring: !connecting,
              child: ColoredBox(
                color: KassaTokens.scrim,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: KassaTokens.spaceHuge,
                      vertical: KassaTokens.spaceXl,
                    ),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(
                        KassaTokens.radiusPill,
                      ),
                    ),
                    child: Text(
                      connecting ? L10n.of(context).handheldConnecting : '',
                      style: Theme.of(context).textTheme.titleLarge!.copyWith(
                        fontSize: 18,
                        color: c.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Statt der Kamera: ein Zeichen, ein Satz und vielleicht eine Taste.
class _Message extends StatelessWidget {
  const _Message({
    super.key,
    required this.icon,
    required this.tone,
    required this.text,
    required this.textKey,
    this.action,
  });

  final IconData icon;
  final Color tone;
  final String text;
  final Key textKey;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(KassaTokens.radiusCard),
        border: Border.all(color: c.line, width: KassaTokens.borderThin),
        boxShadow: c.cardShadow,
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(KassaTokens.spaceXxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tone.withValues(alpha: 0.14),
                  ),
                  child: Icon(icon, size: 30, color: tone),
                ),
              ),
              const SizedBox(height: KassaTokens.spaceHuge),
              Text(
                text,
                key: textKey,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge!.copyWith(
                  fontSize: 20,
                  height: 1.35,
                  color: c.ink,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: KassaTokens.spaceHuge),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
