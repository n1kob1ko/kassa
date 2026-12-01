// Helfer für die Tests des Handgeräts (Stufe 4b-1, Task 7): eine echte
// Kassa mit Datenbank im Speicher, Runner, Publisher und Zentrale, dazu ein
// Netz im Speicher (MemoryFrameChannel), das sich trennen, stumm schalten
// und umziehen lässt. Keine Erwartungen.

import 'dart:async';
import 'dart:convert' show jsonEncode;
import 'dart:io' show File, SocketException;
import 'dart:typed_data';

import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode, RegisterKind;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart' show KitchenSlipState;
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart' show PrinterKind;
import 'package:kassa/data/settlement_repository.dart';
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/hub.dart';
import 'package:kassa/remote/mirror.dart';
import 'package:kassa/remote/mirror_publisher.dart';
import 'package:kassa/remote/mirror_wire.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';
import 'package:uuid/uuid.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/fake_devices.dart';
import '../support/remote_harness.dart' show HookedHandhelds;
import 'runner_rig.dart';

const rigApp = '1.17.0';
const rigInstall = 'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3';

/// Adressen im Netz des Tests (nur Namen; nichts geht hinaus).
const rigAddress = '192.0.2.20';
const rigOtherAddress = '192.0.2.21';

/// Kurze Fristen für den Client im Test (statt 2 s, 5 s, 5 s, 2 s, 10 s).
const rigPing = Duration(milliseconds: 100);
const rigSilence = Duration(milliseconds: 500);
const rigAnswer = Duration(milliseconds: 500);
const rigRetry = Duration(milliseconds: 100);
const rigSearchEvery = Duration(milliseconds: 300);

/// Abstand, in dem HandheldDrafts im Test wieder fragt (statt 2 s).
const rigAskAgain = Duration(milliseconds: 200);

/// Ein Runner, der jeden Aufruf zählt und auf [gate] warten kann.
class SpyRunner extends CommandRunner {
  SpyRunner(RunnerRig r)
    : super(
        db: r.shop.db,
        orders: r.orders,
        settings: r.settings,
        catalog: r.shop.catalogRepo,
        soldOut: r.soldOut,
        staff: r.shop.staffRepo,
        slips: r.slips,
        handhelds: r.handhelds,
        clock: r.shop.clock,
        menuStamp: menuStampOf,
        printKitchen: (_, _) {},
        printSlip: (_) {},
        printInterim: (_, _, _) {},
      );

  /// Jeder Auftrag, den die Zentrale ausführen ließ (Nummern).
  final runs = <String>[];

  /// Ist es gesetzt, wartet der nächste Auftrag darauf, bevor er läuft.
  Completer<void>? gate;

  @override
  Future<RemoteAnswer> run(
    String commandId,
    RemoteCommand command, {
    required String handheldId,
    required Staff staff,
  }) async {
    runs.add(commandId);
    final g = gate;
    if (g != null) {
      gate = null;
      await g.future;
    }
    return super.run(
      commandId,
      command,
      handheldId: handheldId,
      staff: staff,
    );
  }
}

/// Ein Publisher, der auf Wunsch die nächste Änderung an die Handgeräte
/// verschluckt (eine Lücke in `seq`).
class GapPublisher extends MirrorPublisher {
  GapPublisher({
    required super.catalog,
    required super.translations,
    required super.staff,
    required super.settings,
    required super.soldOut,
    required super.orders,
    required super.slips,
    required super.clock,
  });

  bool dropNext = false;

  @override
  Future<({RegisterMirror mirror, Stream<MirrorChange> changes})>
  open() async {
    final o = await super.open();
    return (
      mirror: o.mirror,
      changes: o.changes.where((_) {
        if (!dropNext) return true;
        dropNext = false;
        return false;
      }),
    );
  }
}

/// Der Finder im Test: nennt die Adresse der Kassa, wenn sie erreichbar ist.
class FakeFinder implements RegisterFinder {
  FakeFinder(this.rig);

  final HandheldRig rig;
  int calls = 0;

  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async {
    calls++;
    if (rig.reachable) return rig.address;
    // Eine Suche ohne Ergebnis dauert (echt bis zu zehn Sekunden).
    await Future<void>.delayed(rig.searchTime);
    return null;
  }
}

/// Eine Kassa im Speicher und das Netz dazwischen.
class HandheldRig {
  HandheldRig._(this.r, this.keys, this.runner);

  final RunnerRig r;
  final MemoryHandheldKeys keys;
  final SpyRunner runner;
  late GapPublisher publisher;

  /// Die Version der App an der Kassa.
  String hubApp = rigApp;

  /// So lange dauert im [FakeFinder] eine Suche ohne Ergebnis.
  Duration searchTime = const Duration(milliseconds: 200);

  /// true: ein Verbinden kommt nie zurück.
  bool hangDial = false;
  late HandheldHub hub;

  /// Wo die Kassa gerade im Netz steht.
  String address = rigAddress;

  /// false: keine Adresse nimmt an.
  bool reachable = true;

  /// Jede Verbindung, die das Handgerät aufgebaut hat: (Handgerät, Kassa).
  final links = <(MemoryFrameChannel, MemoryFrameChannel)>[];
  final dials = <String>[];

  static Future<HandheldRig> open() async {
    final r = await RunnerRig.open();
    final rig = HandheldRig._(r, MemoryHandheldKeys(), SpyRunner(r));
    rig.startHub();
    return rig;
  }

  FixedClock get clock => r.shop.clock;

  /// Startet Publisher und Zentrale (nach [HandheldHub.close] neu).
  void startHub() {
    publisher = GapPublisher(
      catalog: r.shop.catalogRepo,
      translations: TranslationRepository(r.shop.db),
      staff: r.shop.staffRepo,
      settings: r.settings,
      soldOut: r.soldOut,
      orders: r.orders,
      slips: r.slips,
      clock: r.shop.clock,
    );
    hub = HandheldHub(
      handhelds: r.handhelds,
      keys: keys,
      staff: r.shop.staffRepo,
      runner: runner,
      publisher: publisher,
      businessName: () async => 'YICHI',
      clock: r.shop.clock,
      appVersion: hubApp,
    );
  }

  /// Die Kassa startet neu: neue Zentrale und neuer Publisher, dieselbe
  /// Datenbank und dieselben Schlüssel.
  Future<void> restartHub() async {
    // Während des Neustarts nimmt die Adresse nicht an.
    reachable = false;
    await hub.close();
    await publisher.close();
    startHub();
    reachable = true;
  }

  /// Startet einen Client und wartet, bis er online ist.
  Future<HandheldClient> online(
    MemoryIdentityStore identities, {
    List<String>? addresses,
    List<(String, String)>? notices,
  }) async {
    final c = client(identities, addresses: addresses, notices: notices);
    c.start(lastAddress: address);
    await untilPhase(c, LinkPhase.online);
    return c;
  }

  /// Ein Auftrag "Bestellen" mit [qty] Cola an Tisch [table], mit dem
  /// Stempel des Stands, den [c] gerade hält.
  PlaceRound round(HandheldClient c, int table, {int qty = 1}) => PlaceRound(
    place: RemotePlace.table(table),
    lines: [
      RemoteLine(
        lineId: 'zeile-$table-${_line++}',
        itemId: 'cola',
        quantity: qty,
      ),
    ],
    menuStamp: c.state.value.mirror!.menuStamp,
  );

  int _line = 0;

  /// Die offene Bestellung an Tisch [table] an der Kassa (null: keine).
  Future<Order?> orderAt(int table) async =>
      (await r.orders.openForHandhelds())
          .where((o) => o.kind == OrderKind.table && o.number == table)
          .firstOrNull;

  /// Ein neues Gerät, als Identität für den [MemoryIdentityStore].
  Future<(PairingCode, MemoryIdentityStore)> pair() async {
    final code = await hub.startPairing(
      addresses: [rigAddress],
      port: handheldPort,
    );
    final store = MemoryIdentityStore();
    await store.write(
      DeviceIdentity(
        deviceId: code.deviceId,
        key: code.key,
        installId: rigInstall,
      ),
    );
    return (code, store);
  }

  /// Der Weg zum Verbinden für den Client.
  Future<FrameChannel> dial(String to) async {
    dials.add(to);
    if (hangDial) return Completer<FrameChannel>().future;
    if (!reachable || to != address) {
      throw SocketException('nicht erreichbar: $to');
    }
    final (hand, reg) = MemoryFrameChannel.pair();
    links.add((hand, reg));
    unawaited(hub.attach(reg));
    return hand;
  }

  /// Die Leitung wird stumm (nichts kommt mehr an, in keiner Richtung), und
  /// keine Adresse nimmt mehr an.
  void blackout() {
    reachable = false;
    for (final (hand, reg) in links) {
      hand.onSend = (_) => null;
      reg.onSend = (_) => null;
    }
  }

  /// Die Kassa schickt ab jetzt nichts mehr auf der jetzigen Leitung.
  void muteRegister() => links.last.$2.onSend = (_) => null;

  /// Das Handgerät schickt ab jetzt nichts mehr auf der jetzigen Leitung.
  void muteHandheld() => links.last.$1.onSend = (_) => null;

  HandheldClient client(
    MemoryIdentityStore identities, {
    RegisterFinder? finder,
    List<String>? addresses,
    List<(String, String)>? notices,
    String appVersion = rigApp,
  }) => HandheldClient(
    dial: dial,
    identities: identities,
    finder: finder ?? FakeFinder(this),
    appVersion: appVersion,
    onAddress: (a) async => addresses?.add(a),
    onNotice: (k, id) => notices?.add((k, id)),
    ping: rigPing,
    silence: rigSilence,
    answer: rigAnswer,
    retry: rigRetry,
    searchEvery: rigSearchEvery,
  );

  /// Der Stand, wie ein neuer Publisher ihn jetzt aus der Datenbank liest
  /// (ohne Nummer und Zeit).
  Future<Map<String, dynamic>> freshContent() async {
    final p = MirrorPublisher(
      catalog: r.shop.catalogRepo,
      translations: TranslationRepository(r.shop.db),
      staff: r.shop.staffRepo,
      settings: r.settings,
      soldOut: r.soldOut,
      orders: r.orders,
      slips: r.slips,
      clock: r.shop.clock,
    );
    final m = await p.current();
    await p.close();
    return content(m);
  }

  /// Der Schlüssel eines gekoppelten, nicht entfernten Geräts (wie ihn der
  /// FinderResponder an der Kassa bekommt).
  Future<Uint8List?> finderKey(String deviceId) async {
    final row = await r.handhelds.find(deviceId);
    if (row == null || !row.isPaired || row.removedAt != null) return null;
    return keys.keyOf(deviceId);
  }

  Future<Catalog> catalog() async => (await r.shop.catalogRepo.current())!;

  Future<void> close() async {
    await hub.close();
    await publisher.close();
    await r.close();
  }
}

/// Die Abschnitte von [m] ohne Nummer und Zeit.
Map<String, dynamic> content(RegisterMirror m) => m.toJson()
  ..remove('seq')
  ..remove('at');

/// Wartet, bis [check] gilt (höchstens [limit]); wirft sonst.
Future<void> until(
  bool Function() check, {
  Duration limit = const Duration(seconds: 5),
  String? what,
}) async {
  final end = DateTime.now().add(limit);
  while (!check()) {
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('Wartet vergeblich${what == null ? '' : ': $what'}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Wartet, bis [client] die Phase [phase] hat.
Future<void> untilPhase(HandheldClient client, LinkPhase phase) => until(
  () => client.state.value.phase == phase,
  what: 'Phase $phase, jetzt ${client.state.value.phase}',
);

/// Etwas länger, als der Publisher für eine Änderung braucht.
Future<void> settle([int ms = 300]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

// Stufe 4b-2a, Task 8: eine Kassa, die bar kassiert, und ein Client, der
// jeden Auftrag zählt.

/// Wie [SpyRunner], führt aber jeden Auftrag mit [RunnerRig.payRunner] aus
/// (der bar kassiert) und fragt dort auch nach (`known`): eine
/// Warteschlange, wie an der echten Kassa.
class PaySpyRunner extends SpyRunner {
  PaySpyRunner(this.rig) : super(rig);

  final RunnerRig rig;

  @override
  Future<RemoteAnswer> run(
    String commandId,
    RemoteCommand command, {
    required String handheldId,
    required Staff staff,
  }) async {
    runs.add(commandId);
    final g = gate;
    if (g != null) {
      gate = null;
      await g.future;
    }
    return rig.payRunner.run(
      commandId,
      command,
      handheldId: handheldId,
      staff: staff,
    );
  }

  @override
  Future<RemoteAnswer?> known(String commandId) =>
      rig.payRunner.known(commandId);
}

/// Ein Client, der jeden Aufruf von `send` mitschreibt, auch ohne
/// Verbindung (Nummer, Auftrag).
class CountingClient extends HandheldClient {
  CountingClient({
    required super.dial,
    required super.identities,
    required super.finder,
    required super.appVersion,
    required super.onAddress,
    super.ping,
    super.silence,
    super.answer,
    super.retry,
    super.searchEvery,
  });

  final sends = <(String, RemoteCommand)>[];

  @override
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command) {
    sends.add((commandId, command));
    return super.send(commandId, command);
  }

  /// Wie oft ein `payCash` mit der Kennung des Bons [receiptId] gesendet
  /// wurde.
  int paySends(String receiptId) => sends
      .where((s) => s.$2 is PayCash && (s.$2 as PayCash).receiptId == receiptId)
      .length;

  /// Alle gesendeten `payCash`.
  List<PayCash> get pays => [
    for (final s in sends)
      if (s.$2 is PayCash) s.$2 as PayCash,
  ];
}

extension PayingRig on HandheldRig {
  /// Ein [CountingClient] mit den kurzen Fristen des Tests ([silence]:
  /// statt [rigSilence]).
  CountingClient countingClient(
    MemoryIdentityStore identities, {
    Duration? silence,
  }) =>
      CountingClient(
        dial: dial,
        identities: identities,
        finder: FakeFinder(this),
        appVersion: rigApp,
        onAddress: (_) async {},
        ping: rigPing,
        silence: silence ?? rigSilence,
        answer: rigAnswer,
        retry: rigRetry,
        searchEvery: rigSearchEvery,
      );

  /// Wie [HandheldRig.online], mit einem [CountingClient].
  Future<CountingClient> countingOnline(
    MemoryIdentityStore identities, {
    Duration? silence,
  }) async {
    final c = countingClient(identities, silence: silence);
    c.start(lastAddress: address);
    await untilPhase(c, LinkPhase.online);
    return c;
  }

  /// Wie viele Bons die Kassa geschrieben hat.
  Future<int> receiptCount() async {
    final row = await r.shop.db
        .customSelect('SELECT COUNT(*) AS n FROM receipts')
        .getSingle();
    return row.read<int>('n');
  }
}

/// Eine Kassa im Speicher, die bar kassiert ([PaySpyRunner]).
Future<HandheldRig> openPayingRig() async {
  final r = await RunnerRig.open();
  final rig = HandheldRig._(r, MemoryHandheldKeys(), PaySpyRunner(r));
  rig.startHub();
  return rig;
}

// Stufe 4b-2a, Task 9: Kassa und Handgeräte als drei Programme, die bar
// kassieren. Die Kassa hat die Verdrahtung der App (commandRunnerProvider:
// Bons über ReceiptRepository mit SaleService, Beleg, Lade zählen, Meine
// Abrechnung; mirrorPublisherProvider); die Zentrale ist die echte
// HandheldHub, ihr Runner reicht jeden Auftrag an den Runner der App weiter
// (mit Haken für den Test). Jedes Handgerät hat seine eigene Datenbank,
// einen echten HandheldClient, HandheldDrafts und HandheldPayments.
// Dazwischen Leitungen im Speicher, jede Nachricht in einem eigenen
// Ereignis. Keine Erwartungen.

/// Die Fristen eines Handgeräts im Test mit Kassieren (statt 2 s, 5 s, 5 s,
/// 2 s, 10 s und 2 s).
const payPing = Duration(milliseconds: 100);
const paySilence = Duration(milliseconds: 1500);
const payAnswer = Duration(milliseconds: 1500);
const payRetry = Duration(milliseconds: 100);
const paySearchEvery = Duration(milliseconds: 300);
const payAskAgain = Duration(milliseconds: 200);

/// Die PINs im Test (offensichtliche Muster).
const payAnnaPin = '1111';
const payBenPin = '3333';
const payChefPin = '2222';

/// Der Runner der Zentrale im Test: reicht jeden Auftrag und jede Nachfrage
/// an [inner] weiter (den Runner der App, eine Warteschlange). Dazu: ein
/// Tor vor dem nächsten `payCash` ([holdNextPay]) und ein Haken nach einem
/// Auftrag ([afterRun]: Transaktion fertig, Antwort noch nicht gesendet).
class RelayRunner extends CommandRunner {
  RelayRunner(ProviderContainer c, this.inner)
    : super(
        db: c.read(databaseProvider),
        orders: c.read(orderRepositoryProvider),
        settings: c.read(settingsRepositoryProvider),
        catalog: c.read(catalogRepositoryProvider),
        soldOut: c.read(soldOutRepositoryProvider),
        staff: c.read(staffRepositoryProvider),
        slips: c.read(kitchenSlipRepositoryProvider),
        handhelds: c.read(handheldRepositoryProvider),
        clock: c.read(clockProvider),
        menuStamp: menuStampOf,
        printKitchen: (_, _) {},
        printSlip: (_) {},
        printInterim: (_, _, _) {},
      );

  /// Der Runner der App (commandRunnerProvider).
  final CommandRunner inner;

  /// Jeder Auftrag, der hier ankam (Nummern, in der Reihenfolge).
  final runs = <String>[];

  /// Einmal, wenn gesetzt: nach dem nächsten Auftrag, bevor seine Antwort
  /// zur Zentrale geht.
  Future<void> Function(String commandId, RemoteAnswer answer)? afterRun;

  ({Completer<void> reached, Completer<void> open})? _payGate;

  /// Das nächste `payCash` wartet vor der Warteschlange, bis das Ergebnis
  /// erfüllt ist; [reached] erfüllt sich, sobald es dort steht.
  ({Future<void> reached, void Function() release}) holdNextPay() {
    final gate = (reached: Completer<void>(), open: Completer<void>());
    _payGate = gate;
    return (
      reached: gate.reached.future,
      release: () {
        if (!gate.open.isCompleted) gate.open.complete();
      },
    );
  }

  @override
  Future<RemoteAnswer> run(
    String commandId,
    RemoteCommand command, {
    required String handheldId,
    required Staff staff,
  }) async {
    runs.add(commandId);
    final gate = _payGate;
    if (command is PayCash && gate != null) {
      _payGate = null;
      gate.reached.complete();
      await gate.open.future;
    }
    final answer = await inner.run(
      commandId,
      command,
      handheldId: handheldId,
      staff: staff,
    );
    // Ohne await bis zur Antwort an die Zentrale: Was dieser Haken auf die
    // Leitung legt, trifft die Antwort dieses Auftrags.
    answerHooks.remove(commandId)?.call(answer);
    final hook = afterRun;
    if (hook != null) {
      afterRun = null;
      await hook(commandId, answer);
    }
    return answer;
  }

  /// Je Nummer eines Auftrags einmal: läuft mit seiner Antwort, gleich bevor
  /// sie zur Zentrale zurückgeht (siehe [PayHandheld.dropNextPayAnswer]).
  final answerHooks = <String, void Function(RemoteAnswer answer)>{};

  @override
  Future<RemoteAnswer?> known(String commandId) => inner.known(commandId);
}

/// Die Kassa im Test, die bar kassiert (siehe oben).
///
/// Zwilling von `RegisterUnderTest` in test/support/remote_harness.dart;
/// Änderungen an der Mechanik (Leitungen, Absturz, Neustart) an beiden
/// Stellen.
class PayRegister {
  PayRegister._(this.file);

  /// Die Datenbank in einer Datei; null: im Speicher.
  final File? file;
  final clock = FixedClock(DateTime(2026, 12, 1, 17));

  /// Übersteht einen Neustart.
  final keys = MemoryHandheldKeys();
  final kitchenPrinter = FakeKitchenService();
  final receiptPrinter = FakePrinter();
  final terminal = FakeCardTerminal();

  late KassaDatabase db;
  late ProviderContainer container;
  late HookedHandhelds handhelds;
  late RelayRunner runner;
  late Staff anna, ben, chef;
  HandheldHub? _hub;
  final _keep = <ProviderSubscription<Object?>>[];

  /// Wie oft der Runner der App neu entstand, während die Zentrale lief
  /// (die Zentrale der App entstünde dann mit ihm neu).
  int runnerRebuilds = 0;

  /// false: keine Verbindung kommt an.
  bool reachable = true;
  bool _down = false;
  final address = rigAddress;

  /// Jede Leitung: (Handgerät, Kassa).
  final links = <(MemoryFrameChannel, MemoryFrameChannel)>[];
  Future<void>? _closing;

  /// Startet die Kassa: Restaurant, Küche druckt, Bondrucker (Lade an).
  /// Eine neue Datenbank bekommt den Beispiel-Imbiss und Anna (1111), Ben
  /// (3333) und den Chef (2222).
  static Future<PayRegister> start({File? file}) async {
    final r = PayRegister._(file);
    await r._open();
    return r;
  }

  Future<void> _open() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    _down = false;
    db = KassaDatabase(
      file == null ? NativeDatabase.memory() : NativeDatabase(file!),
    );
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
      ],
    );
    final staffRepo = container.read(staffRepositoryProvider);
    final settings = container.read(settingsRepositoryProvider);
    if ((await staffRepo.all()).isEmpty) {
      await container.read(catalogRepositoryProvider).importCatalog(
        demo.catalog,
      );
      await staffRepo.create(
        name: 'Anna',
        pin: payAnnaPin,
        role: StaffRole.staff,
      );
      await staffRepo.create(name: 'Ben', pin: payBenPin, role: StaffRole.staff);
      await staffRepo.create(
        name: 'Chef',
        pin: payChefPin,
        role: StaffRole.chef,
      );
      await settings.save(
        (await settings.current()).copyWith(
          registerKind: RegisterKind.restaurant,
          kitchenMode: KitchenMode.kitchenPrinter,
          printerKind: PrinterKind.network,
          printerAddress: '192.0.2.50',
          printerName: 'Kassendrucker',
          cashDrawerEnabled: true,
          tableCount: 12,
        ),
      );
    }
    final people = await staffRepo.all();
    Staff named(String n) => people.firstWhere((p) => p.name == n);
    anna = named('Anna');
    ben = named('Ben');
    chef = named('Chef');
    _startHub();
  }

  void _startHub() {
    runnerRebuilds = 0;
    final runnerSub = container.listen<CommandRunner>(
      commandRunnerProvider,
      (_, _) => runnerRebuilds++,
    );
    final publisherSub = container.listen<MirrorPublisher>(
      mirrorPublisherProvider,
      (_, _) {},
    );
    _keep
      ..clear()
      ..addAll([runnerSub, publisherSub]);
    runner = RelayRunner(container, runnerSub.read());
    final catalog = container.read(catalogRepositoryProvider);
    _hub = HandheldHub(
      handhelds: handhelds,
      keys: keys,
      staff: container.read(staffRepositoryProvider),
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
  SaleService get sales => container.read(saleServiceProvider);
  SettlementRepository get settlements =>
      container.read(settlementRepositoryProvider);
  DayRepository get days => container.read(dayRepositoryProvider);

  /// Ein Handgerät klopft an.
  Future<(MemoryFrameChannel, MemoryFrameChannel)> connect(String to) async {
    final hub = _hub;
    if (!reachable || _down || hub == null || to != address) {
      throw SocketException('nicht erreichbar: $to');
    }
    final (hand, reg) = MemoryFrameChannel.pair(separateEvents: true);
    links.add((hand, reg));
    unawaited(hub.attach(reg));
    return (hand, reg);
  }

  /// Eine Runde an der Kassa, mit Küchenbon wie am Bildschirm.
  Future<Order> placeAtRegister({
    required String orderId,
    required OrderKind kind,
    required int number,
    required String roundId,
    required Cart lines,
    Staff? staff,
  }) async {
    final s = await container.read(settingsRepositoryProvider).current();
    final placed = await orders.placeRound(
      orderId: orderId,
      kind: kind,
      number: number,
      roundId: roundId,
      lines: lines,
      staff: staff ?? chef,
      kitchenOn: s.kitchenMode != KitchenMode.off,
      kitchenSkipCategories: s.kitchenSkipCategories,
    );
    final slip = placed.slip;
    if (slip != null) {
      unawaited(
        container.read(orderKitchenProvider).printEvent(
          slip.orderId,
          slip.eventSeq,
        ),
      );
    }
    return placed.order;
  }

  /// Der Stand, wie ein neuer Publisher ihn jetzt aus der Datenbank liest
  /// (ohne Nummer und Zeit).
  Future<Map<String, dynamic>> freshContent() async {
    final printing = ValueNotifier<Set<String>>(
      container.read(printingSlipsProvider),
    );
    final p = MirrorPublisher(
      catalog: container.read(catalogRepositoryProvider),
      translations: container.read(translationRepositoryProvider),
      staff: container.read(staffRepositoryProvider),
      settings: container.read(settingsRepositoryProvider),
      soldOut: container.read(soldOutRepositoryProvider),
      orders: orders,
      slips: container.read(kitchenSlipRepositoryProvider),
      clock: clock,
      printing: printing,
    );
    try {
      return content(await p.current());
    } finally {
      await p.close();
      printing.dispose();
    }
  }

  /// Alle Bons (Verkauf und Storno), nach Nummer.
  Future<List<ReceiptRow>> receiptRows() =>
      (db.select(db.receiptRows)
            ..orderBy([(t) => OrderingTerm.asc(t.number)]))
          .get();

  /// Die gemerkte Antwort auf den Auftrag [commandId] (null: keine).
  Future<String?> storedAnswer(String commandId) =>
      handhelds.answerOf(commandId);

  /// Wartet, bis kein Küchenbon mehr wartet oder druckt.
  Future<void> untilKitchenPrinted({
    Duration limit = const Duration(seconds: 10),
  }) => pollUntil(() async {
    if (container.read(printingSlipsProvider).isNotEmpty) return false;
    final rows = await db.select(db.kitchenSlipRows).get();
    return rows.every((r) => r.state != KitchenSlipState.pending.name);
  }, limit: limit, what: 'Küchenbons gedruckt');

  /// Der erste Teil eines Absturzes, ohne zu warten: keine Leitung trägt
  /// mehr etwas, keine neue kommt an.
  void halt() {
    _down = true;
    for (final (hand, reg) in links) {
      reg.onSend = (_) => null;
      hand.onSend = (_) => null;
      reg.cut();
    }
    links.clear();
  }

  /// Absturz: kein Byte geht mehr hinaus; Zentrale, Provider und Datenbank
  /// enden ohne weiteres Schreiben.
  Future<void> crash() => _closing = _end(crashed: true);

  Future<void> _end({required bool crashed}) async {
    if (crashed) halt();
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

  /// Startet nach [crash] neu (dieselbe Datei, dieselben Schlüssel).
  Future<void> restart() async {
    await _closing;
    _closing = null;
    await _open();
  }

  /// Ordentlich beenden (nach einem Absturz: warten, bis er fertig ist).
  Future<void> stop() async {
    final closing = _closing;
    if (closing != null) return closing;
    await (_closing = _end(crashed: false));
  }
}

/// Zwilling von `_HarnessFinder` in test/support/remote_harness.dart;
/// Änderungen an der Mechanik an beiden Stellen.
class _PayFinder implements RegisterFinder {
  _PayFinder(this.register);

  final PayRegister register;

  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async {
    if (register.reachable && !register._down) return register.address;
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return null;
  }
}

/// Wie eine Störung eine Zahlung wirklich traf (siehe [PayHandheld.payHits]).
enum PayHit {
  /// Der Auftrag `payCash` selbst ging auf der Leitung verloren.
  commandLost,

  /// Die Kassa hat ihn ausgeführt, ihre Antwort ging verloren.
  answerLost,

  /// Beim Senden war keine Leitung da (abgerissen oder offline).
  wireDown,
}

/// Ein [CountingClient], der vor jedem `send` [beforeSend] ruft, gleich
/// bevor der Auftrag auf die Leitung geht (ohne await dazwischen).
class PayCountingClient extends CountingClient {
  PayCountingClient({
    required super.dial,
    required super.identities,
    required super.finder,
    required super.appVersion,
    required super.onAddress,
    super.ping,
    super.silence,
    super.answer,
    super.retry,
    super.searchEvery,
  });

  void Function(String commandId, RemoteCommand command)? beforeSend;

  @override
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command) {
    beforeSend?.call(commandId, command);
    return super.send(commandId, command);
  }
}

/// Ein Handgerät im Test, das bestellt und bar kassiert.
///
/// Zwilling von `HandheldUnderTest` in test/support/remote_harness.dart (dazu
/// HandheldPayments); Änderungen an der Mechanik (Koppeln, Leitungen,
/// Störungen) an beiden Stellen.
class PayHandheld {
  PayHandheld._(this.register, this.identities, this.number, this.pin);

  final PayRegister register;
  final MemoryIdentityStore identities;

  /// Die Nummer des Geräts an der Kassa.
  final int number;
  final String pin;

  /// Die Uhr des Handgeräts.
  final clock = FixedClock(DateTime(2026, 12, 1, 17));
  late final PayCountingClient client;
  late final HandheldDrafts drafts;
  late HandheldPayments payments;
  late final KassaDatabase db;
  late final HandheldPaymentRepository store;

  /// Jede Zahlung, die [payments] je gemeldet hat (auch frühere Dienste):
  /// über die Antwort ([pay]) oder über [HandheldPayments.resolved].
  final outcomes = <String, List<HandheldPayment>>{};
  StreamSubscription<HandheldPayment>? _heard;

  MemoryFrameChannel? wire;
  MemoryFrameChannel? _registerEnd;

  /// Leitungen, die [cutWire] getrennt hat.
  final _cutWires = <MemoryFrameChannel>{};

  /// Je Kennung des Bons: wie eine Störung die Zahlung beim ersten Senden
  /// wirklich traf. Keine Zeile: nicht getroffen.
  final payHits = <String, PayHit>{};

  /// Bei [PayHit.answerLost]: ob die verlorene Antwort `ok` war.
  final lostAnswerOk = <String, bool>{};
  final _payFirstSent = <String>{};
  bool _dropPayCommand = false, _dropPayAnswer = false;

  /// Das nächste `payCash` geht auf der Leitung verloren (die nächste
  /// Nachricht ist genau dieser Auftrag).
  void dropNextPayCommand() => _dropPayCommand = true;

  /// Die Antwort auf das nächste `payCash` geht verloren: Die Kassa führt
  /// ihn aus, die nächste Nachricht der Kassa auf seiner Leitung (seine
  /// Antwort, oder davor eine, deren Lücke die Leitung beim Gerät beendet)
  /// verschwindet.
  void dropNextPayAnswer() => _dropPayAnswer = true;

  /// Hebt [dropNextPayCommand] und [dropNextPayAnswer] auf, wenn sie nicht
  /// trafen.
  void disarmPayFaults() => _dropPayCommand = _dropPayAnswer = false;

  void _beforeSend(String commandId, RemoteCommand command) {
    if (command is! PayCash) return;
    final id = command.receiptId;
    // Nur das erste Senden (ein wiederholter Auftrag zählt nicht).
    if (!_payFirstSent.add(id)) return;
    final w = wire;
    if (state.phase != LinkPhase.online || w == null || _cutWires.contains(w)) {
      payHits[id] = PayHit.wireDown;
      return;
    }
    if (_dropPayCommand) {
      _dropPayCommand = false;
      w.dropNext(1);
      payHits[id] = PayHit.commandLost;
    } else if (_dropPayAnswer) {
      _dropPayAnswer = false;
      final end = _registerEnd;
      register.runner.answerHooks[commandId] = (answer) {
        end?.dropNext(1);
        payHits[id] = PayHit.answerLost;
        lostAnswerOk[id] = answer.ok;
      };
    }
  }

  /// Koppelt ein neues Gerät, startet es, wartet bis online und meldet die
  /// Person mit [pin] an.
  static Future<PayHandheld> pair(
    PayRegister register, {
    required String pin,
    Duration answer = payAnswer,
  }) async {
    final code = await register.hub.startPairing(
      addresses: [register.address],
      port: handheldPort,
    );
    final ids = MemoryIdentityStore();
    await ids.write(
      DeviceIdentity(
        deviceId: code.deviceId,
        key: code.key,
        installId: code.number.toRadixString(16).padLeft(2, '0') * 16,
      ),
    );
    final h = PayHandheld._(register, ids, code.number, pin);
    h.db = KassaDatabase(NativeDatabase.memory());
    h.store = HandheldPaymentRepository(h.db);
    h.client = PayCountingClient(
      dial: h._dial,
      identities: ids,
      finder: _PayFinder(register),
      appVersion: rigApp,
      onAddress: (_) async {},
      ping: payPing,
      silence: paySilence,
      answer: answer,
      retry: payRetry,
      searchEvery: paySearchEvery,
    );
    h.client.beforeSend = h._beforeSend;
    h.drafts = HandheldDrafts(
      repo: HandheldDraftRepository(h.db, h.clock),
      client: h.client,
      uuid: const Uuid(),
      askAgain: payAskAgain,
      clock: h.clock,
    );
    await h.drafts.load();
    h._startPayments();
    await h.payments.tryLoad();
    h.client.start(lastAddress: register.address);
    await h.untilOnline();
    await h.login();
    return h;
  }

  void _startPayments() {
    payments = HandheldPayments(
      client: client,
      store: store,
      now: clock.now,
      askEvery: payAskAgain,
    );
    _heard = payments.resolved.listen(_note);
  }

  void _note(HandheldPayment p) => (outcomes[p.receiptId] ??= []).add(p);

  /// Die App am Handgerät startet neu: ein neuer Dienst für die Zahlungen
  /// liest seine Einträge aus derselben Datenbank (gesendet wird nichts).
  Future<void> restartPayments() async {
    await _heard?.cancel();
    payments.dispose();
    _startPayments();
    await payments.tryLoad();
  }

  /// Meldet die Person an (nach einem Neustart der Kassa nötig).
  Future<void> login() async {
    final login = await client.login(pin);
    if (login is! LoginOk) throw StateError('Anmeldung: $login');
  }

  Future<FrameChannel> _dial(String to) async {
    final (hand, reg) = await register.connect(to);
    wire = hand;
    _registerEnd = reg;
    return hand;
  }

  ClientState get state => client.state.value;
  RegisterMirror? get mirror => state.mirror;
  bool get online => state.phase == LinkPhase.online;
  Staff? get staff => state.staff;

  /// Die Leitung reißt ab (beide Enden zu).
  void cutWire() {
    final w = wire;
    if (w == null) return;
    _cutWires.add(w);
    w.cut();
  }

  /// Die nächsten [n] Nachrichten der Kassa an dieses Gerät gehen verloren.
  void dropAnswers(int n) => _registerEnd?.dropNext(n);

  /// Die nächsten [n] Nachrichten dieses Geräts an die Kassa gehen verloren.
  void dropCommands(int n) => wire?.dropNext(n);

  Future<void> untilOnline({Duration limit = const Duration(seconds: 10)}) =>
      until(
        () => online,
        limit: limit,
        what: 'Handgerät $number online, jetzt ${state.phase}',
      );

  /// Wartet, bis weder ein "Neu" noch eine Zahlung im Zweifel ist.
  Future<void> untilNoDoubt({Duration limit = const Duration(seconds: 10)}) =>
      until(
        () =>
            drafts.drafts.value.values.every((d) => !d.inDoubt) &&
            payments.open.value.every(
              (p) => p.state != HandheldPaymentState.sent,
            ),
        limit: limit,
        what: 'Handgerät $number ohne Zweifel',
      );

  /// Die offene Bestellung am Tisch [table] im Stand (null: keine).
  Order? tableOrder(int table) => mirror?.orders
      .where((o) => o.kind == OrderKind.table && o.number == table)
      .firstOrNull;

  /// Wartet, bis der Stand die Bestellung [orderId] mit [check] zeigt.
  Future<Order> untilOrder(
    String orderId, {
    bool Function(Order o)? check,
  }) async {
    Order? found() => mirror?.orders.where((o) => o.id == orderId).firstOrNull;
    await until(() {
      final o = found();
      return o != null && (check?.call(o) ?? true);
    }, what: 'Bestellung $orderId am Handgerät $number');
    return found()!;
  }

  /// "Neu" an [place] mit [build], dann "Bestellen".
  Future<PlaceOutcome> order(
    String place,
    RemotePlace target,
    Cart Function(Cart c, Catalog k) build,
  ) async {
    await drafts.update(place, (c) => build(c, mirror!.catalog));
    return drafts.place(place, target);
  }

  /// "Bar abschließen" für [units] von [order] (ohne: alles Offene), mit der
  /// Summe, die das Handgerät dafür anzeigt, und [givenCents] (ohne: die
  /// Summe und [extraCents] dazu).
  Future<PayOutcome> pay(
    Order order, {
    List<({OrderLine line, int quantity})>? units,
    int? givenCents,
    int extraCents = 0,
  }) async {
    final take =
        units ??
        [
          for (final l in order.openLines)
            (line: l, quantity: l.openQuantity),
        ];
    final due = shownDueCents(order, take);
    final out = await payments.payCash(
      order: order,
      units: [
        for (final u in take) (lineId: u.line.id, quantity: u.quantity),
      ],
      dueCents: due,
      givenCents: givenCents ?? due + extraCents,
      staffId: staff?.id ?? '',
    );
    switch (out) {
      case PayDone(:final payment):
        _note(payment);
      case PayNoAnswer(:final payment):
        _note(payment);
      case PayRefused() || PayBlocked():
        break;
    }
    return out;
  }

  /// Ein Auftrag außer Bestellen und Zahlen, mit neuer Nummer.
  Future<RemoteAnswer?> send(RemoteCommand command) =>
      client.send(const Uuid().v4(), command);

  Future<void> close() async {
    await _heard?.cancel();
    payments.dispose();
    drafts.dispose();
    await client.stop();
    await db.close();
  }
}

/// Die Summe, die ein Handgerät für [units] von [order] anzeigt: gerechnet
/// wie an der Kassa ([Cart.forOrder], in der Reihenfolge der Bestellung).
int shownDueCents(Order order, List<({OrderLine line, int quantity})> units) {
  final place = {for (final (i, l) in order.openLines.indexed) l.id: i};
  final sorted = [...units]
    ..sort((a, b) => place[a.line.id]!.compareTo(place[b.line.id]!));
  return Cart.forOrder(
    CartOrderRef(orderId: order.id, name: order.nameDe),
    sorted,
  ).pricing.dueCents;
}

/// true, wenn der Stand von [h] gleich dem der Datenbank der Kassa ist.
///
/// Zwilling von `sameState` in test/support/remote_harness.dart; Änderungen
/// an der Mechanik an beiden Stellen.
Future<bool> paySameState(PayRegister r, PayHandheld h) async {
  final m = h.mirror;
  if (m == null) return false;
  return jsonEncode(content(m)) == jsonEncode(await r.freshContent());
}

/// Wartet, bis jedes Gerät von [hands] den Stand der Kassa hat.
///
/// Zwilling von `untilSameState` in test/support/remote_harness.dart;
/// Änderungen an der Mechanik an beiden Stellen.
Future<void> untilPaySameState(
  PayRegister r,
  List<PayHandheld> hands, {
  Duration limit = const Duration(seconds: 10),
}) => pollUntil(() async {
  for (final h in hands) {
    if (!await paySameState(r, h)) return false;
  }
  return true;
}, limit: limit, what: 'derselbe Stand an allen Geräten');

/// Wartet, bis [check] wahr liefert (höchstens [limit]); wirft sonst.
///
/// Zwilling von `_poll` in test/support/remote_harness.dart; Änderungen an
/// der Mechanik an beiden Stellen.
Future<void> pollUntil(
  Future<bool> Function() check, {
  Duration limit = const Duration(seconds: 10),
  String what = '',
}) async {
  final end = DateTime.now().add(limit);
  while (!await check()) {
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('Wartet vergeblich: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
