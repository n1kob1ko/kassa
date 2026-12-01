// Stufe 4b-1 (Spec 5.3, 5.5): die Anmeldung am Handgerät. Dieselbe Karte wie
// an der Kassa (PinCard), dieselbe Sprachtaste; die PIN prüft die Kassa. Am
// Handgerät liegt keine PIN: sie geht nach der vierten Ziffer an die Kassa
// und ist danach vergessen.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart';
import '../../remote/remote_providers.dart';
import '../login/pin_screen.dart';

/// Name des Betriebs und vier Ziffern; den Zustand der Verbindung und die
/// Sprachtaste setzt die Wurzel des Handgeräts darüber. Die vierte Ziffer
/// ruft `client.login`. Falsche PIN: wie an der Kassa. Nach fünf falschen sagt die Kassa, wie lange die Pause
/// dauert: "Zu viele falsche PINs. Noch 60 Sekunden.", die Ziffern sind
/// gesperrt und die Zahl zählt herunter. Ohne Verbindung sind die Ziffern
/// gesperrt, und es steht "Keine Verbindung zur Kassa". Mit [signInAgain]
/// (die Kassa hat die Anmeldung beendet, etwa nach ihrem Neustart) steht
/// "Bitte neu anmelden." statt des gewohnten Satzes.
class HandheldPinScreen extends ConsumerStatefulWidget {
  const HandheldPinScreen({super.key, this.signInAgain = false});

  final bool signInAgain;

  @override
  ConsumerState<HandheldPinScreen> createState() => _HandheldPinScreenState();
}

class _HandheldPinScreenState extends ConsumerState<HandheldPinScreen> {
  String _pin = '';
  bool _wrong = false;
  bool _failed = false;
  bool _busy = false;

  /// Sekunden bis zum nächsten Versuch; null ohne Pause.
  int? _pause;
  Timer? _pauseTimer;

  @override
  void dispose() {
    _pauseTimer?.cancel();
    super.dispose();
  }

  bool get _online =>
      ref.read(clientStateProvider).phase == LinkPhase.online;

  void _startPause(int seconds) {
    _pauseTimer?.cancel();
    setState(() {
      _pin = '';
      _wrong = false;
      _failed = false;
      _pause = seconds;
    });
    _pauseTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final left = (_pause ?? 0) - 1;
      setState(() => _pause = left > 0 ? left : null);
      if (left <= 0) timer.cancel();
    });
  }

  Future<void> _onKey(String key) async {
    if (_busy || _pause != null || !_online) return;
    if (key == 'back') {
      setState(() {
        _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1);
        _wrong = false;
        _failed = false;
      });
      return;
    }
    if (_pin.length >= 4 || key.length != 1) return;
    final pin = _pin + key;
    setState(() {
      _pin = pin;
      _wrong = false;
      _failed = false;
    });
    if (pin.length < 4) return;
    setState(() => _busy = true);
    LoginResult result;
    try {
      result = await ref.read(handheldClientProvider).login(pin);
    } on Object {
      result = const LoginNoLink();
    }
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case LoginOk():
        // Die Wurzel zeigt jetzt die Tische.
        setState(() => _pin = '');
      case LoginWrongPin():
        setState(() {
          _pin = '';
          _wrong = true;
        });
      case LoginPaused(:final seconds):
        _startPause(seconds);
      case LoginNoLink():
        setState(() {
          _pin = '';
          _failed = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final state = ref.watch(clientStateProvider);
    final online = state.phase == LinkPhase.online;
    final pause = _pause;
    final String hint;
    final bool error;
    if (!online) {
      (hint, error) = (l.linkOffline, true);
    } else if (pause != null) {
      (hint, error) = (l.handheldPinPaused(pause), true);
    } else if (_failed) {
      (hint, error) = (l.loginFailed, true);
    } else if (_wrong) {
      (hint, error) = (l.loginWrongPin, true);
    } else if (widget.signInAgain) {
      (hint, error) = (l.handheldSignInAgain, false);
    } else {
      (hint, error) = (l.loginHint, false);
    }
    return PinCard(
      // Der Name, den die Kassa beim Verbinden nennt.
      businessName: state.registerName,
      title: l.loginTitle,
      hint: hint,
      hintIsError: error,
      filled: _pin.length,
      onKey: _onKey,
      compact: true,
      enabled: online && pause == null,
    );
  }
}
