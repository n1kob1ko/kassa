// "Bildschirm bleibt an" über den Kanal `kassa/screen` (siehe
// ScreenChannel.kt). Wer es einschaltet, entscheidet der Aufrufer.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const screenChannel = MethodChannel('kassa/screen');

abstract interface class ScreenOn {
  /// `true`: Der Bildschirm geht nicht von selbst aus; `false`: wieder wie
  /// in den Einstellungen von Android.
  Future<void> set(bool on);
}

class ChannelScreenOn implements ScreenOn {
  ChannelScreenOn({this.channel = screenChannel});

  final MethodChannel channel;

  /// Ohne Android (kein Kanal) oder bei einem Fehler: nichts.
  @override
  Future<void> set(bool on) async {
    try {
      await channel.invokeMethod<void>('keepOn', on);
    } catch (_) {
      // Der Bildschirm bleibt, wie er ist.
    }
  }
}

final screenOnProvider = Provider<ScreenOn>((ref) => ChannelScreenOn());
