// Stufe 4b-2a, Task 1 (Nachbesserung Runde 1): Die Kassa bekommt die Zeit,
// die nicht springt, über `hubElapsedProvider`; die Zentrale aus den
// Providern misst die Stille danach und nicht nach der Uhr der Kassa.
// Datenbank im Speicher, Verbindung über `MemoryFrameChannel`.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/hub.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/fake_devices.dart';
import 'handheld_rig.dart' show until;

const _install = 'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3';

void main() {
  late KassaDatabase db;
  late FixedClock clock;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = KassaDatabase(NativeDatabase.memory());
    await CatalogRepository(db).importCatalog(demo.catalog);
    clock = FixedClock(DateTime(2026, 12, 1, 18));
  });
  tearDown(() => db.close());

  test('der Wert aus hubElapsedProvider hängt nicht an der gestellten Uhr: '
      'die Uhr eine Stunde zurück, der Wert wird nicht kleiner', () async {
    final c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(clock)],
    );
    addTearDown(c.dispose);
    final elapsed = c.read(hubElapsedProvider);
    final before = elapsed();
    clock.value = clock.value.subtract(const Duration(hours: 1));
    final after = elapsed();
    expect(after, greaterThanOrEqualTo(before));
    expect(after, lessThan(const Duration(minutes: 1)));
  });

  test('die Zentrale aus den Providern schließt eine stille Verbindung nach '
      'der Frist, auch wenn die Uhr der Kassa eine Stunde zurückspringt',
      () async {
    var now = Duration.zero;
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        handheldKeysProvider.overrideWithValue(MemoryHandheldKeys()),
        kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
        receiptPrinterProvider.overrideWithValue(FakePrinter()),
        hubElapsedProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    final hubSub = c.listen(handheldHubProvider, (_, _) {});
    addTearDown(hubSub.close);
    final hub = hubSub.read();

    final code = await hub.startPairing(
      addresses: const ['192.0.2.20'],
      port: handheldPort,
    );
    final (hand, reg) = MemoryFrameChannel.pair();
    final ended = hub.attach(reg);
    final opened = await openLink(
      hand,
      identity: DeviceIdentity(
        deviceId: code.deviceId,
        key: code.key,
        installId: _install,
      ),
      appVersion: c.read(remoteAppVersionProvider),
    );
    var closed = false;
    opened.link.messages.listen(null, onDone: () => closed = true);
    var done = false;
    ended.whenComplete(() => done = true).ignore();

    clock.value = clock.value.subtract(const Duration(hours: 1));
    now += hubSilenceLimit;
    await until(() => closed && done, what: 'die stille Verbindung ist zu');
  });
}
