// Stufe 4b-2a, Task 2 (Spec 5.8 Punkt 4): Kann die Kassa im WLAN nicht
// lauschen (der Anschluss ist belegt), ist hubListenErrorProvider wahr;
// "Noch einmal versuchen" (retry) bindet von vorn. Echte Sockets auf
// 127.0.0.1; ein fremder Socket hält den Anschluss fest. Echte Zeit nur für
// die Sockets selbst (gestellte Uhr geht mit echten Sockets nicht).

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode, RegisterKind;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/staff_repository.dart';
import 'package:kassa/devices/screen_on.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/station_rig.dart';

class _Screen implements ScreenOn {
  @override
  Future<void> set(bool on) async {}
}

class _Finder implements RegisterFinder {
  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async => '127.0.0.1';
}

/// Wartet, bis [check] gilt (höchstens fünf Sekunden); wirft sonst.
Future<void> _until(bool Function() check, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 5));
  while (!check()) {
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('Wartet vergeblich: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Eine Kassa mit den Providern der App, die an [tcp] und [udp] lauscht.
Future<ProviderContainer> _register({required int tcp, required int udp}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = KassaDatabase(NativeDatabase.memory());
  await CatalogRepository(db).importCatalog(demo.catalog);
  await StaffRepository(
    db,
  ).create(name: 'Anna', pin: '1111', role: StaffRole.staff);
  final resumed = StreamController<void>.broadcast();
  final c = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(FixedClock(DateTime(2026, 12, 1, 18))),
      handheldKeysProvider.overrideWithValue(MemoryHandheldKeys()),
      hubPortsProvider.overrideWithValue((tcp: tcp, udp: udp)),
      screenOnProvider.overrideWithValue(_Screen()),
      appResumedProvider.overrideWithValue(resumed.stream),
    ],
  );
  addTearDown(() async {
    c.dispose();
    await resumed.close();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await db.close();
  });
  final settings = c.read(settingsRepositoryProvider);
  await settings.save(
    StationRig()
        .settings(await settings.current())
        .copyWith(
          registerKind: RegisterKind.restaurant,
          kitchenMode: KitchenMode.kitchenPrinter,
          tableCount: 12,
        ),
  );
  // Wie app.dart: die App hört dem Lauscher immer zu.
  c.listen(hubListeningProvider, (_, _) {});
  c.listen(hubListenErrorProvider, (_, _) {});
  return c;
}

Future<PairingCode> _pair(ProviderContainer c) async {
  final sub = c.listen(handheldHubProvider, (_, _) {});
  try {
    return await sub.read().startPairing(
      addresses: const ['127.0.0.1'],
      port: handheldPort,
    );
  } finally {
    sub.close();
  }
}

/// Ein Handgerät mit echtem Client, das sich an [port] verbindet.
Future<HandheldClient> _handheld(
  ProviderContainer c,
  PairingCode code,
  int port,
) async {
  final ids = MemoryIdentityStore();
  await ids.write(
    DeviceIdentity(deviceId: code.deviceId, key: code.key, installId: 'ab' * 16),
  );
  final client = HandheldClient(
    dial: (address) async => SocketFrameChannel(
      await Socket.connect(
        '127.0.0.1',
        port,
        timeout: const Duration(seconds: 1),
      ),
    ),
    identities: ids,
    finder: _Finder(),
    appVersion: c.read(remoteAppVersionProvider),
    onAddress: (_) async {},
    ping: const Duration(milliseconds: 100),
    silence: const Duration(milliseconds: 1500),
    answer: const Duration(seconds: 2),
    retry: const Duration(milliseconds: 100),
    searchEvery: const Duration(milliseconds: 300),
  );
  addTearDown(client.stop);
  client.start(lastAddress: '127.0.0.1');
  return client;
}

void main() {
  test(
    'der Anschluss ist belegt: hubListenErrorProvider ist wahr; '
    'retryHubListen nach dem Freiwerden: falsch, ein Handgerät verbindet '
    'sich',
    () async {
      final blocker = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
      final port = blocker.port;
      var blocked = true;
      addTearDown(() async {
        if (blocked) await blocker.close();
      });
      final c = await _register(tcp: port, udp: 0);
      // Ohne Handgerät lauscht nichts, also auch kein Fehler.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(c.read(hubListenErrorProvider), isFalse);

      final code = await _pair(c);
      await _until(
        () => c.read(hubListeningProvider).value != null,
        'die Kassa versucht zu lauschen',
      );
      final listening = c.read(hubListeningProvider).value!;
      expect(listening.listener, isNull);
      expect(c.read(hubListenErrorProvider), isTrue);

      await blocker.close();
      blocked = false;
      c.read(hubListenErrorProvider.notifier).retry();
      await _until(
        () => c.read(hubListeningProvider).value?.listener != null,
        'die Kassa lauscht',
      );
      await _until(
        () => !c.read(hubListenErrorProvider),
        'kein Fehler mehr',
      );
      expect(c.read(hubListeningProvider).value!.listener!.port, port);

      final client = await _handheld(c, code, port);
      await _until(
        () => client.state.value.phase == LinkPhase.online,
        'Handgerät online',
      );
    },
  );

  test('die Suche (UDP) ist belegt: hubListenErrorProvider ist wahr, TCP '
      'lauscht trotzdem', () async {
    final blocker = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      0,
      reuseAddress: false,
    );
    addTearDown(blocker.close);
    final c = await _register(tcp: 0, udp: blocker.port);
    await _pair(c);
    await _until(
      () => c.read(hubListeningProvider).value != null,
      'die Kassa versucht zu lauschen',
    );
    final listening = c.read(hubListeningProvider).value!;
    expect(listening.listener, isNotNull);
    expect(listening.responder, isNull);
    expect(c.read(hubListenErrorProvider), isTrue);
  });

  test('alles frei: hubListenErrorProvider bleibt falsch', () async {
    final c = await _register(tcp: 0, udp: 0);
    await _pair(c);
    await _until(
      () => c.read(hubListeningProvider).value?.listener != null,
      'die Kassa lauscht',
    );
    expect(c.read(hubListeningProvider).value!.responder, isNotNull);
    expect(c.read(hubListenErrorProvider), isFalse);
  });
}
