// Die Zentrale an der Kassa über die echten Provider (Stufe 4b-1, Task 11,
// Spec 5.2, 3): Lauschen nur mit einem Handgerät bei "Restaurant", neu
// lauschen nach dem Hintergrund, Bildschirm an, solange ein Handgerät
// verbunden ist, und Aufträge ohne Bildschirm der Kassa. Echte Sockets auf
// 127.0.0.1 (Anschluss 0), echter HandheldClient.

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
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/staff_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/devices/screen_on.dart';
import 'package:kassa/domain/device_role.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/fake_devices.dart';
import '../support/station_rig.dart';

/// Merkt sich jeden Aufruf von [ScreenOn.set].
class _Screen implements ScreenOn {
  final calls = <bool>[];

  @override
  Future<void> set(bool on) async => calls.add(on);
}

/// Der Sucher des Handgeräts im Test: die Kassa steht immer auf 127.0.0.1.
class _Finder implements RegisterFinder {
  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async => '127.0.0.1';
}

/// Die Kassa im Test: Datenbank im Speicher, die Provider der App.
class _Register {
  final keys = MemoryHandheldKeys();
  final screen = _Screen();
  final resumed = StreamController<void>.broadcast();
  final kitchen = FakeKitchenService();
  final receipt = FakePrinter();
  final clock = FixedClock(DateTime(2026, 11, 17, 18));
  late final KassaDatabase db;
  late final ProviderContainer c;

  /// [realResumed]: appResumedProvider bleibt der echte (dann lässt sich
  /// mit `.exists` prüfen, dass er nicht entsteht). [handheld]: das Gerät
  /// hat die Rolle Handgerät.
  static Future<_Register> start({
    bool restaurant = true,
    bool realResumed = false,
    bool handheld = false,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final r = _Register();
    r.db = KassaDatabase(NativeDatabase.memory());
    await CatalogRepository(r.db).importCatalog(demo.catalog);
    final staff = StaffRepository(r.db);
    await staff.create(name: 'Anna', pin: '1111', role: StaffRole.staff);
    await staff.create(name: 'Chef', pin: '2222', role: StaffRole.chef);
    r.c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(r.db),
        clockProvider.overrideWithValue(r.clock),
        handheldKeysProvider.overrideWithValue(r.keys),
        hubPortsProvider.overrideWithValue((tcp: 0, udp: 0)),
        screenOnProvider.overrideWithValue(r.screen),
        if (!realResumed) appResumedProvider.overrideWithValue(r.resumed.stream),
        kitchenServiceProvider.overrideWithValue(r.kitchen),
        receiptPrinterProvider.overrideWithValue(r.receipt),
      ],
    );
    final settings = r.c.read(settingsRepositoryProvider);
    await settings.save(
      StationRig()
          .settings(await settings.current())
          .copyWith(
            registerKind: restaurant
                ? RegisterKind.restaurant
                : RegisterKind.imbiss,
            kitchenMode: KitchenMode.kitchenPrinter,
            tableCount: 12,
          ),
    );
    if (handheld) {
      await settings.becomeHandheld(
        registerName: 'YICHI',
        registerAddress: '192.0.2.30',
        number: 1,
      );
    }
    // Wie app.dart: die App hört dem Lauscher immer zu.
    r.c.listen(hubListeningProvider, (_, _) {});
    addTearDown(r.stop);
    return r;
  }

  HubListening? get listening => c.read(hubListeningProvider).value;

  /// Der Anschluss, auf dem die Kassa gerade lauscht.
  int get tcpPort =>
      listening?.listener?.port ??
      (throw const SocketException('Die Kassa lauscht nicht.'));

  Future<void> untilListening() => until(
    () => listening?.listener != null,
    what: 'die Kassa lauscht',
  );

  Future<void> untilNotListening() => until(
    () => c.read(hubListeningProvider).hasValue && listening == null,
    what: 'die Kassa lauscht nicht mehr',
  );

  /// Ein neuer Code (die Zentrale bleibt nur für den Aufruf gehalten).
  Future<PairingCode> pair() async {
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

  Future<void> setKind(RegisterKind kind) async {
    final settings = c.read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(registerKind: kind),
    );
  }

  Future<void> stop() async {
    c.dispose();
    await resumed.close();
    // Die Sockets schließen ohne zu warten; kurz Zeit dafür.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await db.close();
  }
}

/// Ein Handgerät mit echtem Client, verbunden über einen echten Socket.
class _Handheld {
  _Handheld(this.register, this.code);

  final _Register register;
  final PairingCode code;
  final notices = <(String, String)>[];
  late final HandheldClient client;
  Socket? socket;

  static Future<_Handheld> start(_Register r, PairingCode code) async {
    final h = _Handheld(r, code);
    final ids = MemoryIdentityStore();
    await ids.write(
      DeviceIdentity(deviceId: code.deviceId, key: code.key, installId: 'ab' * 16),
    );
    h.client = HandheldClient(
      dial: (address) async {
        final s = await Socket.connect(
          '127.0.0.1',
          r.tcpPort,
          timeout: const Duration(seconds: 1),
        );
        h.socket = s;
        return SocketFrameChannel(s);
      },
      identities: ids,
      finder: _Finder(),
      appVersion: r.c.read(remoteAppVersionProvider),
      onAddress: (_) async {},
      onNotice: (kind, orderId) => h.notices.add((kind, orderId)),
      ping: const Duration(milliseconds: 100),
      silence: const Duration(milliseconds: 1500),
      answer: const Duration(seconds: 2),
      retry: const Duration(milliseconds: 100),
      searchEvery: const Duration(milliseconds: 300),
    );
    addTearDown(h.client.stop);
    h.client.start(lastAddress: '127.0.0.1');
    return h;
  }

  ClientState get state => client.state.value;
  bool get online => state.phase == LinkPhase.online;

  Future<void> untilOnline() =>
      until(() => online, what: 'Handgerät online, jetzt ${state.phase}');

  Future<void> login(String pin) async {
    await untilOnline();
    final r = await client.login(pin);
    expect(r, isA<LoginOk>());
  }

  Future<RemoteAnswer?> send(String id, RemoteCommand command) =>
      client.send(id, command);
}

/// Ob an [port] auf 127.0.0.1 jemand eine Verbindung annimmt.
Future<bool> _accepts(int port) async {
  try {
    final s = await Socket.connect(
      '127.0.0.1',
      port,
      timeout: const Duration(milliseconds: 500),
    );
    s.destroy();
    return true;
  } on SocketException {
    return false;
  }
}

/// Ob der UDP-Anschluss [port] frei ist.
Future<bool> _udpFree(int port) async {
  try {
    final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port);
    s.close();
    return true;
  } on SocketException {
    return false;
  }
}

/// Wartet, bis [check] gilt (höchstens [limit]); wirft sonst.
Future<void> until(
  FutureOr<bool> Function() check, {
  Duration limit = const Duration(seconds: 5),
  String? what,
}) async {
  final end = DateTime.now().add(limit);
  while (!await check()) {
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('Wartet vergeblich: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 200));

void main() {
  // Der echte appResumedProvider braucht die Bindung von Flutter.
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ohne Zeile in handhelds lauscht nichts (ein Verbindungsversuch an '
    'handheldPort wird abgewiesen, finderPort ist frei); mit dem ersten '
    'startPairing lauscht die Kassa; nach dem Entfernen des letzten Geräts '
    'und purge nicht mehr',
    () async {
      final r = await _Register.start(realResumed: true);
      await _settle();
      expect(r.c.read(hubListeningProvider).hasValue, isTrue);
      expect(r.listening, isNull);
      expect(await _accepts(handheldPort), isFalse);
      expect(await _udpFree(finderPort), isTrue);
      // Keine Zentrale, kein Publisher, kein Runner, nichts im Speicher.
      expect(r.c.read(handheldHubProvider.exists), isFalse);
      expect(r.c.read(mirrorPublisherProvider.exists), isFalse);
      expect(r.c.read(commandRunnerProvider.exists), isFalse);
      // Kein Zuhörer für den Hintergrund.
      expect(r.c.read(appResumedProvider.exists), isFalse);
      expect(r.keys.deviceIds, isEmpty);
      expect(r.screen.calls, isEmpty);

      final code = await r.pair();
      await r.untilListening();
      // Erst jetzt, mit einem Handgerät.
      expect(r.c.read(appResumedProvider.exists), isTrue);
      final port = r.tcpPort;
      expect(await _accepts(port), isTrue);
      expect(r.listening!.responder, isNotNull);

      final h = await _Handheld.start(r, code);
      await h.untilOnline();

      // Entfernen: das Gerät ist getrennt, die Kassa lauscht nicht mehr.
      await r.c.read(handheldHubProvider).remove(code.deviceId);
      await r.untilNotListening();
      expect(await _accepts(port), isFalse);
      expect(r.c.read(appResumedProvider.exists), isFalse);
      await until(() => !h.online, what: 'Handgerät getrennt');
      // Nach der Frist ist die Zeile weg; es bleibt still.
      r.clock.value = r.clock.value.add(const Duration(minutes: 2));
      expect(
        await r.c.read(handheldRepositoryProvider).purge(),
        [code.deviceId],
      );
      await _settle();
      expect(r.listening, isNull);
      expect(await _accepts(port), isFalse);
      expect(r.c.read(handheldHubProvider.exists), isFalse);
    },
  );

  test('bei "Imbiss" lauscht nichts, auch nicht mit einer Zeile', () async {
    final r = await _Register.start(restaurant: false, realResumed: true);
    final hubSub = r.c.listen(handheldHubProvider, (_, _) {});
    await hubSub.read().startPairing(
      addresses: const ['127.0.0.1'],
      port: handheldPort,
    );
    hubSub.close();
    await _settle();
    expect(r.listening, isNull);
    expect(r.c.read(handheldLiveCountProvider.exists), isFalse);
    expect(r.c.read(handheldsWantedProvider), isFalse);
    expect(r.c.read(appResumedProvider.exists), isFalse);
    expect(await _udpFree(finderPort), isTrue);
    expect(r.screen.calls, isEmpty);
  });

  test(
    'in der Rolle Handgerät lauscht nichts, auch mit einer Zeile in '
    'handhelds bei "Restaurant": keine Zahl (kein Zeitgeber), keine '
    'Zentrale, kein Publisher, kein Runner, kein Zuhörer für den '
    'Hintergrund, ScreenOn nie gerufen',
    () async {
      final r = await _Register.start(realResumed: true, handheld: true);
      // Eine wartende Zeile: an einer Kassa liefe dafür ein Zeitgeber.
      await r.c.read(handheldRepositoryProvider).createPending(
        id: 'c' * 32,
        expiresAt: r.clock.value.add(const Duration(minutes: 5)),
      );
      await _settle();
      expect(await r.c.read(settingsRepositoryProvider).deviceRole(),
          DeviceRole.handheld);
      expect(r.c.read(hubListeningProvider).hasValue, isTrue);
      expect(r.listening, isNull);
      expect(r.c.read(handheldsWantedProvider), isFalse);
      expect(r.c.read(handheldLiveCountProvider.exists), isFalse);
      expect(r.c.read(handheldHubProvider.exists), isFalse);
      expect(r.c.read(mirrorPublisherProvider.exists), isFalse);
      expect(r.c.read(commandRunnerProvider.exists), isFalse);
      expect(r.c.read(appResumedProvider.exists), isFalse);
      expect(await _accepts(handheldPort), isFalse);
      expect(await _udpFree(finderPort), isTrue);
      expect(r.keys.deviceIds, isEmpty);
      expect(r.screen.calls, isEmpty);
    },
  );

  test(
    'Art wechselt auf "Imbiss": der Lauscher schließt, die Zeilen in '
    'handhelds bleiben; zurück auf "Restaurant": er lauscht wieder',
    () async {
      final r = await _Register.start();
      final code = await r.pair();
      await r.untilListening();
      final h = await _Handheld.start(r, code);
      await h.untilOnline();
      final port = r.tcpPort;

      await r.setKind(RegisterKind.imbiss);
      await r.untilNotListening();
      expect(await _accepts(port), isFalse);
      // Die Zentrale ist zu: das Gerät ist getrennt.
      await until(() => !h.online, what: 'Handgerät getrennt');
      final row = await r.c.read(handheldRepositoryProvider).find(code.deviceId);
      expect(row, isNotNull);
      expect(row!.removedAt, isNull);
      expect(row.isPaired, isTrue);

      await r.setKind(RegisterKind.restaurant);
      await r.untilListening();
      await h.untilOnline();
    },
  );

  test(
    'die Kassa kommt aus dem Hintergrund (resumed): ensureAlive wird gerufen; '
    'war der Anschluss tot, lauscht sie neu, das Handgerät ist ohne PIN '
    'wieder online',
    () async {
      final r = await _Register.start();
      final code = await r.pair();
      await r.untilListening();
      final h = await _Handheld.start(r, code);
      await h.login('1111');
      expect(h.state.staff?.name, 'Anna');
      final port = r.tcpPort;

      // Android hat den Anschluss im Hintergrund geschlossen.
      await r.listening!.listener!.socketForTesting.close();
      expect(await _accepts(port), isFalse);
      r.resumed.add(null);
      await until(() async => _accepts(port), what: 'neu gelauscht');
      expect(r.tcpPort, port);

      // Die Verbindung des Handgeräts reißt ab; es kommt ohne PIN zurück.
      h.socket!.destroy();
      await until(() => !h.online, what: 'Handgerät getrennt');
      await h.untilOnline();
      await until(
        () => h.state.staff?.name == 'Anna',
        what: 'Anna ohne PIN angemeldet',
      );

      // Lebt der Anschluss, bleibt er, wie er ist.
      final listener = r.listening!.listener;
      r.resumed.add(null);
      await _settle();
      expect(r.listening!.listener, same(listener));
      expect(await _accepts(port), isTrue);
    },
  );

  test(
    'ScreenOn: true mit dem ersten verbundenen Gerät, false, wenn keines mehr '
    'verbunden ist; ohne Handgerät nie gerufen',
    () async {
      final r = await _Register.start();
      await _settle();
      expect(r.screen.calls, isEmpty);
      final code = await r.pair();
      await r.untilListening();
      await _settle();
      // Ein wartender Code allein hält den Bildschirm nicht an.
      expect(r.screen.calls, isEmpty);
      final h = await _Handheld.start(r, code);
      await h.untilOnline();
      await until(() => r.screen.calls.isNotEmpty, what: 'Bildschirm an');
      expect(r.screen.calls, [true]);
      await h.client.stop();
      await until(() => r.screen.calls.length == 2, what: 'Bildschirm aus');
      expect(r.screen.calls, [true, false]);
    },
  );

  test(
    'ein Auftrag über die echten Provider: Küchenbon druckt am '
    'Küchendrucker (Attrappe), ohne dass ein Bildschirm der Kassa offen ist; '
    'scheitert die Zwischenrechnung, bekommt das Handgerät notice',
    () async {
      final r = await _Register.start();
      final code = await r.pair();
      await r.untilListening();
      final h = await _Handheld.start(r, code);
      await h.login('1111');
      await until(() => h.state.mirror != null, what: 'Stand da');

      final answer = await h.send(
        'cmd-1',
        PlaceRound(
          place: const RemotePlace.table(5),
          lines: const [
            RemoteLine(lineId: 'l1', itemId: 'teigtaschen', quantity: 2),
          ],
          menuStamp: h.state.mirror!.menuStamp,
        ),
      );
      expect(answer?.ok, isTrue, reason: '$answer');
      final orderId = answer!.data['orderId'] as String;
      await until(
        () => r.kitchen.calls.any((c) => c.startsWith('ticket:')),
        what: 'Küchenbon gedruckt',
      );
      expect(r.kitchen.calls.where((c) => c.startsWith('ticket:')), hasLength(1));

      r.receipt.next = const PrintOutcome.failed(PrintProblem.unreachable);
      final interim = await h.send('cmd-2', PrintInterim(orderId: orderId));
      expect(interim?.ok, isTrue, reason: '$interim');
      await until(() => h.notices.isNotEmpty, what: 'notice');
      expect(h.notices, [('interimFailed', orderId)]);
    },
  );

  test(
    'printSlip zweimal kurz hintereinander ergibt einen Druck '
    '(OrderKitchen.printSlip druckt denselben Zettel nicht doppelt)',
    () async {
      final r = await _Register.start();
      final code = await r.pair();
      await r.untilListening();
      final h = await _Handheld.start(r, code);
      await h.login('1111');
      await until(() => h.state.mirror != null, what: 'Stand da');

      // Der Küchenbon scheitert zuerst: "Küchenbon fehlt".
      r.kitchen.next = const PrintOutcome.failed(PrintProblem.unreachable);
      final answer = await h.send(
        'cmd-1',
        PlaceRound(
          place: const RemotePlace.table(3),
          lines: const [
            RemoteLine(lineId: 'l1', itemId: 'teigtaschen', quantity: 1),
          ],
          menuStamp: h.state.mirror!.menuStamp,
        ),
      );
      expect(answer?.ok, isTrue, reason: '$answer');
      final slips = r.c.read(kitchenSlipRepositoryProvider);
      final orderId = answer!.data['orderId'] as String;
      late KitchenSlip slip;
      await until(() async {
        final all = await slips.forOrder(orderId);
        if (all.isEmpty || all.first.state != KitchenSlipState.failed) {
          return false;
        }
        slip = all.first;
        return true;
      }, what: 'Küchenbon gescheitert');
      final before = r.kitchen.calls.length;

      // Zweimal "Drucken", während der erste Druck noch läuft.
      r.kitchen.next = const PrintOutcome.ok();
      final hold = r.kitchen.hold = Completer<void>();
      final first = h.send('cmd-2', PrintSlip(slipId: slip.id));
      final second = h.send('cmd-3', PrintSlip(slipId: slip.id));
      expect((await first)?.ok, isTrue);
      expect((await second)?.ok, isTrue);
      await _settle();
      r.kitchen.hold = null;
      hold.complete();
      await until(
        () async =>
            (await slips.find(slip.id))?.state == KitchenSlipState.printed,
        what: 'Küchenbon gedruckt',
      );
      await _settle();
      expect(r.kitchen.calls.length - before, 1);
    },
  );
}
