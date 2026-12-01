// "Bildschirm bleibt an" über den Kanal `kassa/screen` (ScreenChannel.kt).

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/devices/screen_on.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('kassa/screen');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('ChannelScreenOn ruft keepOn mit true und false; ein Fehler des '
      'Kanals wirft nicht', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    final screen = ChannelScreenOn();
    await screen.set(true);
    await screen.set(false);
    expect(calls.map((c) => c.method), ['keepOn', 'keepOn']);
    expect(calls.map((c) => c.arguments), [true, false]);

    // Android meldet einen Fehler.
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'boom');
    });
    await expectLater(screen.set(true), completes);

    // Kein Android: der Kanal fehlt.
    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(screen.set(false), completes);
  });
}
