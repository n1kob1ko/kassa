// Stufe 4b-2a, Task 11: Kassa und Handgerät als App, die bar kassieren, für
// die Tests von "Bar" und "Bezahlt" (Spec 5.1). Die Kassa hat die
// Verdrahtung der App (commandRunnerProvider mit SaleService, Beleg und
// Wache, mirrorPublisherProvider) wie `PayRegister` in
// test/remote/handheld_rig.dart, dazu "Kundenbon" ([ReceiptMode]) und, bei
// einem digitalen Wert, einen Server mit Platz (gekoppelt), ohne dass der
// Abgleich läuft: Was der Server hat, nimmt der Test selbst aus "noch zu
// senden" ([CashRegister.serverHas]). Das Handgerät ist die ganze App
// (KassaApp) mit eigener Datenbank, verbunden über Leitungen im Speicher.
// Task 12 (im Zweifel): [CashHandheldApp] startet das Handgerät neu, mit
// eigener Uhr und vorab festgehaltenen Zahlungen, und lässt über
// [AskSwitch] jede Nachfrage der Zahlungen ohne Antwort. Task 14 (Abläufe
// im Ganzen): Mit `screens: true` trägt der Container der Kassa auch ihre
// echten Bildschirme (wie `RegisterUnderTest` mit `screens: true`), und
// [cashHandheldContainer] gibt ein Handgerät als Container für
// `pumpDevices`. Keine Erwartungen.

import 'dart:async';
import 'dart:io' show SocketException;

import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/app_sync_providers.dart' show hasServerProvider;
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart' show PrinterKind;
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer_discovery.dart'
    show printerDiscoveryProvider;
import 'package:kassa/devices/qr_scanner.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/remote/client.dart'
    show ClientState, HandheldClient, LinkPhase;
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/hub.dart';
import 'package:kassa/remote/mirror_publisher.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';
import 'package:material_ui/material_ui.dart';

import '../../remote/handheld_rig.dart' show RelayRunner, rigApp;
import '../../support/demo_fixtures.dart' as demo;
import '../../support/fake_devices.dart';
import '../../support/pump.dart';
import '../../support/remote_harness.dart'
    show FakeCamera, HookedHandhelds, enterHandheldPin, handheldRun,
        handheldTick, handheldUntil;

/// Die Adresse der Kassa im Netz des Tests (nur ein Name).
const cashAddress = '192.0.2.40';

/// Die erfundene Adresse des Servers (für die Seite des Bons).
const cashServerUrl = 'https://kassa.example';

/// Ein fester Schlüssel der Seite des Bons für Bilder: Der echte ist
/// zufällig, der QR-Code wäre jedes Mal anders.
const cashFixedToken = 'AbCdEfGhIjKlMnOpQrStUv';

/// Der Runner der Zentrale: wie [RelayRunner], dazu jeder Auftrag in
/// [commands] und feste Antworten je Art ([answerOnce]), ohne dass der
/// Auftrag ausgeführt wird.
class CashRunner extends RelayRunner {
  CashRunner(super.c, super.inner);

  /// Jeder Auftrag, der hier ankam, in der Reihenfolge.
  final commands = <RemoteCommand>[];

  final _fixed = <String, List<RemoteAnswer>>{};

  /// Ersetzt in jeder Antwort auf `payCash` den Schlüssel der Seite (für
  /// Bilder).
  String? fixedToken;

  /// Die nächste Antwort auf einen Auftrag der Art [kind], ohne ihn
  /// auszuführen.
  void answerOnce(String kind, RemoteAnswer answer) =>
      (_fixed[kind] ??= []).add(answer);

  /// Die Aufträge der Art [T].
  List<T> of<T extends RemoteCommand>() => commands.whereType<T>().toList();

  @override
  Future<RemoteAnswer> run(
    String commandId,
    RemoteCommand command, {
    required String handheldId,
    required Staff staff,
  }) async {
    commands.add(command);
    final fixed = _fixed[command.kind];
    if (fixed != null && fixed.isNotEmpty) return fixed.removeAt(0);
    final answer = await super.run(
      commandId,
      command,
      handheldId: handheldId,
      staff: staff,
    );
    final token = fixedToken;
    if (command is PayCash &&
        token != null &&
        answer.ok &&
        answer.data['publicToken'] != null) {
      return RemoteAnswer.ok({...answer.data, 'publicToken': token});
    }
    return answer;
  }
}

/// Die Kassa im Test: Restaurant, ohne Küchenbon, mit oder ohne Bondrucker
/// (Lade an), "Kundenbon" [mode].
class CashRegister {
  CashRegister._(
    this.mode,
    this.printer,
    this.logoutAfterOrder, {
    this.screens = false,
  });

  final ReceiptMode mode;
  final bool printer;
  final bool logoutAfterOrder;

  /// true: [container] trägt auch die echten Bildschirme der Kassa (Task
  /// 14). Die App lauscht dann nicht selbst; die Zentrale ist [hub].
  final bool screens;

  final clock = FixedClock(DateTime(2026, 12, 1, 17));
  final keys = MemoryHandheldKeys();
  final kitchenPrinter = FakeKitchenService();
  final receiptPrinter = FakePrinter();
  final terminal = FakeCardTerminal();

  late KassaDatabase db;
  late ProviderContainer container;
  late HookedHandhelds handhelds;
  late CashRunner runner;
  late Staff anna, ben, chef;
  HandheldHub? _hub;
  final _keep = <ProviderSubscription<Object?>>[];

  /// false: keine Verbindung kommt an.
  bool reachable = true;
  bool _down = false;

  /// Jede Leitung: (Handgerät, Kassa).
  final links = <(MemoryFrameChannel, MemoryFrameChannel)>[];

  bool get _digital => mode != ReceiptMode.alwaysPrint;

  static Future<CashRegister> start({
    ReceiptMode mode = ReceiptMode.alwaysPrint,
    bool printer = true,
    bool logoutAfterOrder = false,
    bool screens = false,
  }) async {
    final r = CashRegister._(
      mode,
      printer,
      logoutAfterOrder,
      screens: screens,
    );
    await r._open();
    return r;
  }

  Future<void> _open() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = KassaDatabase(NativeDatabase.memory());
    handhelds = HookedHandhelds(db, clock);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        kitchenServiceProvider.overrideWithValue(kitchenPrinter),
        receiptPrinterProvider.overrideWithValue(receiptPrinter),
        cardTerminalProvider.overrideWithValue(terminal),
        handheldRepositoryProvider.overrideWithValue(handhelds),
        handheldKeysProvider.overrideWithValue(keys),
        remoteAppVersionProvider.overrideWithValue(rigApp),
        if (_digital) hasServerProvider.overrideWithValue(true),
        // Die Bildschirme der Kassa: keine Sockets (die Zentrale des Tests
        // statt einer eigenen, kein Lauschen, keine Druckersuche), Internet.
        if (screens) ...[
          hubListeningProvider.overrideWith((ref) async => null),
          handheldHubProvider.overrideWith((ref) => hub),
          printerDiscoveryProvider.overrideWithValue(FakeDiscovery()),
          internetProvider.overrideWith((ref) => Stream.value(true)),
        ],
      ],
    );
    final staffRepo = container.read(staffRepositoryProvider);
    final settings = container.read(settingsRepositoryProvider);
    await container.read(catalogRepositoryProvider).importCatalog(demo.catalog);
    await staffRepo.create(name: 'Anna', pin: '1111', role: StaffRole.staff);
    await staffRepo.create(name: 'Ben', pin: '3333', role: StaffRole.staff);
    await staffRepo.create(name: 'Chef', pin: '2222', role: StaffRole.chef);
    await settings.save(
      (await settings.current()).copyWith(
        registerKind: RegisterKind.restaurant,
        kitchenMode: KitchenMode.off,
        printerKind: printer ? PrinterKind.network : PrinterKind.none,
        printerAddress: printer ? '192.0.2.50' : null,
        printerName: printer ? 'Kassendrucker' : null,
        cashDrawerEnabled: printer,
        tableCount: 12,
        receiptMode: mode,
        logoutAfterOrder: logoutAfterOrder,
      ),
    );
    if (_digital) {
      await container
          .read(syncStateRepositoryProvider)
          .saveRegister(
            registerId: 'kassa-1',
            registerName: 'Kassa 1',
            businessId: 'betrieb-1',
          );
    }
    final people = await staffRepo.all();
    Staff named(String n) => people.firstWhere((p) => p.name == n);
    anna = named('Anna');
    ben = named('Ben');
    chef = named('Chef');
    final runnerSub = container.listen<CommandRunner>(
      commandRunnerProvider,
      (_, _) {},
    );
    final publisherSub = container.listen<MirrorPublisher>(
      mirrorPublisherProvider,
      (_, _) {},
    );
    _keep.addAll([runnerSub, publisherSub]);
    runner = CashRunner(container, runnerSub.read());
    final catalog = container.read(catalogRepositoryProvider);
    _hub = HandheldHub(
      handhelds: handhelds,
      keys: keys,
      staff: staffRepo,
      runner: runner,
      publisher: publisherSub.read(),
      businessName: () async => (await catalog.current())?.businessName ?? '',
      clock: clock,
      appVersion: rigApp,
      elapsed: container.read(hubElapsedProvider),
    );
  }

  HandheldHub get hub => _hub ?? (throw StateError('Keine Zentrale'));

  OrderRepository get orders => container.read(orderRepositoryProvider);

  /// Ein Handgerät klopft an.
  Future<(MemoryFrameChannel, MemoryFrameChannel)> connect(String to) async {
    final hub = _hub;
    if (!reachable || _down || hub == null || to != cashAddress) {
      throw SocketException('nicht erreichbar: $to');
    }
    final (hand, reg) = MemoryFrameChannel.pair(separateEvents: true);
    links.add((hand, reg));
    unawaited(hub.attach(reg));
    return (hand, reg);
  }

  /// Die Verbindung reißt, und keine neue kommt an.
  void cut() {
    reachable = false;
    for (final (hand, _) in links) {
      hand.cut();
    }
  }

  /// Eine Runde an der Kassa (ohne Küchenbon).
  Future<Order> placeAtRegister({
    required String orderId,
    required int number,
    required Cart lines,
    Staff? staff,
  }) async {
    final placed = await orders.placeRound(
      orderId: orderId,
      kind: OrderKind.table,
      number: number,
      roundId: 'runde-$orderId',
      lines: lines,
      staff: staff ?? anna,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    return placed.order;
  }

  /// Alle Verkäufe, nach Nummer.
  Future<List<Receipt>> sales() async {
    final repo = container.read(receiptRepositoryProvider);
    final rows = await db
        .customSelect(
          'SELECT id FROM receipts WHERE kind = ? ORDER BY number',
          variables: [Variable.withString(ReceiptKind.sale.name)],
        )
        .get();
    return [
      for (final r in rows) (await repo.find(r.read<String>('id')))!,
    ];
  }

  /// Der Server hat den Bon [receiptId]: Er ist nicht mehr "noch zu senden".
  Future<void> serverHas(String receiptId) => db.customStatement(
    "DELETE FROM outbox WHERE kind = 'receipt' AND ref = ?",
    [receiptId],
  );

  Future<void> stop() async {
    _down = true;
    final hub = _hub;
    _hub = null;
    await hub?.close();
    for (final (_, reg) in links) {
      reg.cut();
    }
    links.clear();
    for (final s in _keep) {
      s.close();
    }
    _keep.clear();
    container.dispose();
    await db.close();
  }
}

class _CashFinder implements RegisterFinder {
  _CashFinder(this.register);

  final CashRegister register;

  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async {
    if (register.reachable && !register._down) return cashAddress;
    return null;
  }
}

/// Startet die Kassa (in echter Zeit: ihre Datenbank).
Future<CashRegister> startCashRegister(
  WidgetTester t, {
  ReceiptMode mode = ReceiptMode.alwaysPrint,
  bool printer = true,
  bool logoutAfterOrder = false,
  bool screens = false,
}) async => (await t.runAsync(
  () => CashRegister.start(
    mode: mode,
    printer: printer,
    logoutAfterOrder: logoutAfterOrder,
    screens: screens,
  ),
))!;

/// Ein neues Handgerät an [register] als Container (für `pumpDevices`,
/// Task 14): gekoppelt, Rolle Handgerät, eigene Datenbank im Speicher. Jedes
/// Handgerät braucht seine eigene [installId] (32 Zeichen).
Future<ProviderContainer> cashHandheldContainer(
  WidgetTester t,
  CashRegister register, {
  required String installId,
  AppLanguage? language,
}) async => ProviderContainer(
  overrides: await _pairedOverrides(
    t,
    register,
    language: language,
    installId: installId,
  ),
);

/// Startet die App als gekoppeltes Handgerät an [register] und meldet Anna
/// an; danach stehen die Tische.
Future<void> startCashHandheld(
  WidgetTester t,
  CashRegister register, {
  Size size = const Size(360, 640),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  AppLanguage? language,
  String pin = '1111',
}) async {
  final overrides = await _pairedOverrides(t, register, language: language);
  await pumpApp(
    t,
    const KassaApp(),
    overrides: overrides,
    size: size,
    brightness: brightness,
    textScale: textScale,
  );
  await t.pump();
  await t.pump();
  await handheldUntil(t, find.byKey(const Key('handheld-pin')));
  for (var i = 0; i < 200; i++) {
    if (cashContainer(t).read(clientStateProvider).phase == LinkPhase.online) {
      break;
    }
    await handheldTick(t);
  }
  expect(cashContainer(t).read(clientStateProvider).phase, LinkPhase.online);
  await t.pumpAndSettle();
  await enterHandheldPin(t, pin);
  await handheldUntil(t, find.byKey(const Key('handheld-tables')));
}

/// Koppelt ein neues Handgerät an [register] und gibt die Überschreibungen
/// seiner App zurück (eigene Datenbank im Speicher, Leitungen zur Kassa); die
/// Rolle ist schon "Handgerät". [extra] kommt dazu (Task 12: Uhr und
/// Zahlungen).
Future<List<Override>> _pairedOverrides(
  WidgetTester t,
  CashRegister register, {
  AppLanguage? language,
  Clock? clock,
  List<Override> extra = const [],
  String? installId,
}) async {
  final code = await handheldRun(
    t,
    register.hub.startPairing(addresses: [cashAddress], port: handheldPort),
  );
  final ids = MemoryIdentityStore();
  await ids.write(
    DeviceIdentity(
      deviceId: code.deviceId,
      key: code.key,
      installId: installId ?? 'b2' * 16,
    ),
  );
  final camera = FakeCamera();
  final overrides = [
    ...await memoryOverrides(seeded: false, clock: clock),
    qrScanBuilderProvider.overrideWithValue(camera.build),
    identityStoreProvider.overrideWithValue(ids),
    dialProvider.overrideWithValue((address) async {
      final (hand, _) = await register.connect(address);
      return hand;
    }),
    registerFinderProvider.overrideWithValue(_CashFinder(register)),
    remoteAppVersionProvider.overrideWith((ref) => rigApp),
    serverUrlProvider.overrideWithValue(cashServerUrl),
    ...extra,
  ];
  final c = ProviderContainer(overrides: overrides);
  final settings = c.read(settingsRepositoryProvider);
  await settings.becomeHandheld(
    registerName: 'YICHI',
    registerAddress: cashAddress,
    number: code.number,
  );
  if (language != null) {
    await settings.save((await settings.current()).copyWith(language: language));
  }
  c.dispose();
  return overrides;
}

/// Der Client für [HandheldPayments] im Test (Task 12): wie der echte, nur
/// dass `ask` mit [muted] ohne Antwort bleibt (die Antwort auf die Frage
/// geht verloren). So bleibt eine Zahlung im Zweifel, während die
/// Verbindung steht. Gesendet wird dann nichts.
class AskSwitch implements HandheldClient {
  AskSwitch(this._inner);

  final HandheldClient _inner;

  /// true: jede Frage bleibt ohne Antwort.
  bool muted = false;

  /// Wie oft gefragt wurde, auch stumm.
  int asks = 0;

  @override
  ValueListenable<ClientState> get state => _inner.state;

  @override
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command) =>
      _inner.send(commandId, command);

  @override
  Future<({bool known, RemoteAnswer? answer})?> ask(String commandId) async {
    asks++;
    if (muted) return null;
    return _inner.ask(commandId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

/// Ein Handgerät als App, das sich abmelden, neu starten (dieselbe
/// Datenbank, dieselbe Uhr [clock]) und Zahlungen vorab in seiner Tabelle
/// haben kann (Task 12). Die Zahlungen fragen über [asks].
class CashHandheldApp {
  CashHandheldApp._(this.t, this.register, this.overrides, this.clock);

  final WidgetTester t;
  final CashRegister register;
  final List<Override> overrides;

  /// Die Uhr des Handgeräts (sie bestimmt das Alter einer Frage).
  final FixedClock clock;

  /// Der Client der Zahlungen; nach jedem Start der App neu.
  AskSwitch? asks;

  /// Bleibt über einen Neustart: [asks] entsteht mit diesem Wert.
  bool _muted = false;

  /// Jede Frage der Zahlungen bleibt ohne Antwort (auch nach einem Neustart).
  bool get muted => _muted;
  set muted(bool value) {
    _muted = value;
    asks?.muted = value;
  }

  static Future<CashHandheldApp> pair(
    WidgetTester t,
    CashRegister register, {
    FixedClock? clock,
    AppLanguage? language,
  }) async {
    final uhr = clock ?? FixedClock(DateTime(2026, 12, 1, 17));
    late final CashHandheldApp app;
    final overrides = await _pairedOverrides(
      t,
      register,
      language: language,
      clock: uhr,
      extra: [
        handheldPaymentsProvider.overrideWith((ref) {
          final client = AskSwitch(ref.watch(handheldClientProvider))
            ..muted = app._muted;
          app.asks = client;
          final payments = HandheldPayments(
            client: client,
            store: ref.watch(handheldPaymentRepositoryProvider),
            now: ref.watch(clockProvider).now,
          );
          ref.onDispose(payments.dispose);
          return payments;
        }),
      ],
    );
    app = CashHandheldApp._(t, register, overrides, uhr);
    return app;
  }

  /// Schreibt eine Zahlung in die Tabelle des Handgeräts, bevor die App
  /// startet; mit [state] und [answer] wie nach einer Antwort der Kassa.
  Future<void> seed(
    HandheldPaymentRecord record, {
    HandheldPaymentState state = HandheldPaymentState.sent,
    Map<String, dynamic>? answer,
  }) async {
    final c = ProviderContainer(overrides: overrides);
    try {
      final store = c.read(handheldPaymentRepositoryProvider);
      await handheldRun(t, store.insert(record));
      if (state != HandheldPaymentState.sent || answer != null) {
        await handheldRun(
          t,
          store.setState(record.receiptId, state, answer: answer),
        );
      }
    } finally {
      c.dispose();
    }
  }

  /// Startet die App; danach steht die PIN, verbunden.
  Future<void> start({
    Size size = const Size(360, 640),
    Brightness brightness = Brightness.light,
    double textScale = 1.0,
  }) async {
    await pumpApp(
      t,
      const KassaApp(),
      overrides: overrides,
      size: size,
      brightness: brightness,
      textScale: textScale,
    );
    await t.pump();
    await t.pump();
    await handheldUntil(t, find.byKey(const Key('handheld-pin')));
    for (var i = 0; i < 200; i++) {
      if (cashContainer(t).read(clientStateProvider).phase ==
          LinkPhase.online) {
        break;
      }
      await handheldTick(t);
    }
    expect(cashContainer(t).read(clientStateProvider).phase, LinkPhase.online);
    await t.pumpAndSettle();
  }

  /// PIN eingeben; danach stehen die Tische.
  Future<void> login([String pin = '1111']) async {
    await enterHandheldPin(t, pin);
    await handheldUntil(t, find.byKey(const Key('handheld-tables')));
  }

  /// Die App endet (ihre Datenbank bleibt).
  Future<void> end() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 10));
  }
}

/// Der Container der App am Handgerät.
ProviderContainer cashContainer(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(KassaApp)));

/// Beendet App und Kassa, damit kein Zeitgeber übrig bleibt.
Future<void> endCashApp(WidgetTester t, CashRegister register) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 10));
  await handheldRun(t, register.stop());
}
