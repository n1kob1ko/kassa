// Testaufbau für Kassa und Handgeräte im Ganzen (Stufe 4b-1, Task 8, Spec
// 7): eine echte Kassa (Datenbank im Speicher oder in einer Datei, die
// Provider der App, Küchenbons über OrderKitchen, Zahlungen über
// SaleService) und Handgeräte mit echtem HandheldClient und HandheldDrafts,
// jedes mit seiner eigenen Datenbank. Dazwischen nur Leitungen im Speicher
// (MemoryFrameChannel), kein Socket. Keine Erwartungen.
//
// Die Zentrale entsteht wie an der echten Kassa erst, wenn es ein
// Handgerät gibt: beim ersten Koppeln oder beim Start mit einer Zeile in
// `handhelds`.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode, RegisterKind;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/data/handheld_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer_discovery.dart'
    show printerDiscoveryProvider;
import 'package:kassa/devices/qr_scanner.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/menu_dictionary.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/interim_print.dart';
import 'package:kassa/features/login/pin_screen.dart' show PinCard;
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
import 'package:kassa/remote/mirror_wire.dart' show menuStampOf;
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';
import 'package:material_ui/material_ui.dart' hide ValueNotifier;
import 'package:uuid/uuid.dart';

import '../remote/handheld_rig.dart' show content, until;
import 'demo_fixtures.dart' as demo;
import 'fake_devices.dart';
import 'pump.dart';
import 'station_rig.dart';

export '../remote/handheld_rig.dart' show content, until;

/// Die Version der App an Kassa und Handgerät.
const harnessApp = '1.17.0';

/// Die Adresse der Kassa im Netz des Tests (nur ein Name).
const harnessAddress = '192.0.2.30';

/// Die PINs der Personen der Kassa im Test (offensichtliche Muster).
const annaPin = '1111';
const chefPin = '2222';
const benPin = '3333';

/// Die Fristen eines Handgeräts im Test (statt 2 s, 5 s, 5 s, 2 s, 10 s
/// und 2 s).
class HarnessTiming {
  const HarnessTiming({
    this.ping = const Duration(milliseconds: 100),
    this.silence = const Duration(milliseconds: 1500),
    this.answer = const Duration(seconds: 2),
    this.retry = const Duration(milliseconds: 100),
    this.searchEvery = const Duration(milliseconds: 300),
    this.askAgain = const Duration(milliseconds: 200),
  });

  final Duration ping, silence, answer, retry, searchEvery, askAgain;
}

/// Die Küchenbons gehen an einen [FakeKitchenService] (`ticket:<Name>` je
/// Zettel der Küche, `ticket:<Name>:<Station>` je Zettel einer weiteren
/// Station); im Auftrag heißt dieser Teil "FakeKitchenPrinter".
typedef FakeKitchenPrinter = FakeKitchenService;

/// Ein [HandheldRepository], das in der Transaktion des Runners vor dem
/// Speichern der Antwort [beforeSaveAnswer] ruft (einmal).
class HookedHandhelds extends HandheldRepository {
  HookedHandhelds(super.db, super.clock);

  Future<void> Function()? beforeSaveAnswer;

  @override
  Future<void> saveAnswer({
    required String commandId,
    required String handheldId,
    required String staffId,
    required String kind,
    required String answerJson,
  }) async {
    final hook = beforeSaveAnswer;
    if (hook != null) {
      beforeSaveAnswer = null;
      await hook();
    }
    return super.saveAnswer(
      commandId: commandId,
      handheldId: handheldId,
      staffId: staffId,
      kind: kind,
      answerJson: answerJson,
    );
  }
}

/// Der Runner der Kassa im Test: nach jedem Auftrag (Transaktion fertig,
/// Antwort noch nicht gesendet) einmal [afterRun], wenn gesetzt.
class HarnessRunner extends CommandRunner {
  HarnessRunner({
    required super.db,
    required super.orders,
    required super.settings,
    required super.catalog,
    required super.soldOut,
    required super.staff,
    required super.slips,
    required super.handhelds,
    required super.clock,
    required super.menuStamp,
    required super.printKitchen,
    required super.printSlip,
    required super.printInterim,
  });

  Future<void> Function(String commandId, RemoteAnswer answer)? afterRun;

  /// Vor dem nächsten Auftrag (bevor er ausgeführt wird) einmal, wenn
  /// gesetzt: zum Beispiel ändert die Kassa gerade dann die Speisekarte
  /// (Stufe 4b-1, Task 13).
  Future<void> Function()? beforeRun;

  /// Jeder Auftrag, der hier ankam (Nummern, in der Reihenfolge).
  final runs = <String>[];

  /// Wenn gesetzt: die Kassa antwortet auf den nächsten Auftrag einmal so,
  /// ohne ihn auszuführen (etwa eine Ablehnung, Stufe 4b-1, Task 14).
  RemoteAnswer? answerNext;

  @override
  Future<RemoteAnswer> run(
    String commandId,
    RemoteCommand command, {
    required String handheldId,
    required Staff staff,
  }) async {
    runs.add(commandId);
    final fixed = answerNext;
    if (fixed != null) {
      answerNext = null;
      return fixed;
    }
    final before = beforeRun;
    if (before != null) {
      beforeRun = null;
      await before();
    }
    final answer = await super.run(
      commandId,
      command,
      handheldId: handheldId,
      staff: staff,
    );
    final hook = afterRun;
    if (hook != null) {
      afterRun = null;
      await hook(commandId, answer);
    }
    return answer;
  }
}

/// Der Publisher der Kassa im Test: zählt die Ströme aus [open] (in der
/// Reihenfolge der Verbindungen) und kann die nächste Änderung eines Stroms
/// über die größte erlaubte Nachricht aufblasen.
class HarnessPublisher extends MirrorPublisher {
  HarnessPublisher({
    required super.catalog,
    required super.translations,
    required super.staff,
    required super.settings,
    required super.soldOut,
    required super.orders,
    required super.slips,
    required super.clock,
    super.printing,
  });

  /// Wie viele Ströme [open] schon gab.
  int opened = 0;
  final _inflate = <int>{};

  /// Die nächste Änderung im Strom Nummer [feed] (ab 0) bekommt ein
  /// Wörterbuch mit über [maxFrameBytes] Bytes.
  void inflateNext(int feed) => _inflate.add(feed);

  @override
  Future<({RegisterMirror mirror, Stream<MirrorChange> changes})>
  open() async {
    final o = await super.open();
    final no = opened++;
    return (
      mirror: o.mirror,
      changes: o.changes.map((c) => _inflate.remove(no) ? _huge(c) : c),
    );
  }

  static MirrorChange _huge(MirrorChange c) => MirrorChange(
    seq: c.seq,
    at: c.at,
    catalog: c.catalog,
    menuStamp: c.menuStamp,
    dictionary: MenuDictionary({
      for (var i = 0; i < 5000; i++)
        'Gericht $i': {'en': 'x' * 900},
    }),
    staff: c.staff,
    config: c.config,
    soldOut: c.soldOut,
    missingSlips: c.missingSlips,
    ordersPut: c.ordersPut,
    ordersDrop: c.ordersDrop,
  );
}

/// Die Kassa im Test.
class RegisterUnderTest {
  RegisterUnderTest._(
    this.file,
    this.clock,
    this.keys,
    this.printer, {
    this.screens = false,
  });

  /// true: [container] trägt auch die echten Bildschirme der Kassa
  /// ([registerPane], Stufe 4b-1, Task 16). Die App lauscht dann nicht
  /// selbst; die Zentrale ist die des Tests.
  final bool screens;

  /// Die Datenbank in einer Datei; null: im Speicher.
  final File? file;
  final FixedClock clock;

  /// Der geschützte Speicher der Kassa (übersteht einen Neustart).
  final MemoryHandheldKeys keys;

  /// Die Küchenbons (übersteht einen Neustart, zählt weiter).
  final FakeKitchenPrinter printer;
  final terminal = FakeCardTerminal();
  final receiptPrinter = FakePrinter();

  late KassaDatabase db;
  late ProviderContainer container;
  late OrderRepository orders;
  late SettingsRepository settings;
  late KitchenSlipRepository slips;
  late HookedHandhelds handhelds;
  late OrderKitchen kitchen;
  late Staff anna, ben, chef;

  /// Die Zettel, die gerade drucken (der Inhalt von printingSlipsProvider).
  late ValueNotifier<Set<String>> printing;

  HandheldHub? _hub;
  late HarnessPublisher publisher;
  late HarnessRunner runner;

  /// Zwischenrechnungen, die ein Handgerät drucken ließ.
  final interims = <String>[];

  /// true: eine Zwischenrechnung druckt wie an der echten Kassa am
  /// Bondrucker ([receiptPrinter]) über InterimPrint, mit Eintrag im
  /// Protokoll; scheitert der Druck, meldet die Zentrale dem Handgerät
  /// `interimFailed` (Stufe 4b-1, Task 14). Vorgabe false: sie wird nur in
  /// [interims] gemerkt.
  bool printInterims = false;

  /// false: keine Verbindung kommt an (Neustart, Absturz).
  bool reachable = true;

  /// Die Adresse der Kassa im Netz; ein Test kann sie ändern (der Router
  /// vergibt eine neue, Stufe 4b-1, Task 15).
  String address = harnessAddress;

  /// Jede Leitung zur Kassa: (Handgerät, Kassa).
  final links = <(MemoryFrameChannel, MemoryFrameChannel)>[];

  /// Wie oft ein Handgerät anklopfte.
  int dials = 0;
  bool _down = false;

  /// Startet die Kassa: Restaurant, Küche und Bar drucken, Gänge an. Eine
  /// neue Datenbank bekommt den Beispiel-Imbiss und Anna (1111), Ben (3333)
  /// und den Chef (2222).
  static Future<RegisterUnderTest> start({
    File? file,
    bool screens = false,
  }) async {
    final r = RegisterUnderTest._(
      file,
      FixedClock(DateTime(2026, 11, 17, 18)),
      MemoryHandheldKeys(),
      FakeKitchenPrinter(),
      screens: screens,
    );
    await r._open();
    return r;
  }

  HandheldHub get hub => _hub ?? (throw StateError('Keine Zentrale'));

  /// Ob die Zentrale läuft.
  bool get hubStarted => _hub != null;

  Future<void> _open() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    _down = false;
    db = KassaDatabase(
      file == null ? NativeDatabase.memory() : NativeDatabase(file!),
    );
    final stations = StationRig();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        kitchenServiceProvider.overrideWithValue(printer),
        receiptPrinterProvider.overrideWithValue(receiptPrinter),
        cardTerminalProvider.overrideWithValue(terminal),
        if (screens) ..._screenOverrides(),
      ],
    );
    orders = container.read(orderRepositoryProvider);
    settings = container.read(settingsRepositoryProvider);
    slips = container.read(kitchenSlipRepositoryProvider);
    kitchen = container.read(orderKitchenProvider);
    handhelds = HookedHandhelds(db, clock);
    printing = ValueNotifier(container.read(printingSlipsProvider));
    container.listen(
      printingSlipsProvider,
      (_, next) => printing.value = next,
      fireImmediately: true,
    );
    final staffRepo = container.read(staffRepositoryProvider);
    if ((await staffRepo.all()).isEmpty) {
      await container.read(catalogRepositoryProvider).importCatalog(
        demo.catalog,
      );
      await staffRepo.create(name: 'Anna', pin: annaPin, role: StaffRole.staff);
      await staffRepo.create(name: 'Ben', pin: benPin, role: StaffRole.staff);
      await staffRepo.create(name: 'Chef', pin: chefPin, role: StaffRole.chef);
      await settings.save(
        stations
            .settings(await settings.current())
            .copyWith(
              registerKind: RegisterKind.restaurant,
              kitchenMode: KitchenMode.kitchenPrinter,
              coursesEnabled: true,
              tableCount: 12,
            ),
      );
    }
    final people = await staffRepo.all();
    Staff named(String n) => people.firstWhere((p) => p.name == n);
    anna = named('Anna');
    ben = named('Ben');
    chef = named('Chef');
    // Wie an der Kassa: ohne Handgerät keine Zentrale.
    if ((await handhelds.watchPaired().first).isNotEmpty) ensureHub();
  }

  /// Was die Bildschirme der Kassa im Test zusätzlich brauchen: keine
  /// Sockets (die Zentrale des Tests statt einer eigenen, kein Lauschen,
  /// keine Druckersuche) und Internet.
  List<Override> _screenOverrides() => [
    hubListeningProvider.overrideWith((ref) async => null),
    handheldHubProvider.overrideWith((ref) => ensureHub()),
    printerDiscoveryProvider.overrideWithValue(FakeDiscovery()),
    internetProvider.overrideWith((ref) => Stream.value(true)),
  ];

  /// Startet Publisher, Runner und Zentrale (einmal).
  HandheldHub ensureHub() {
    final existing = _hub;
    if (existing != null) return existing;
    publisher = HarnessPublisher(
      catalog: container.read(catalogRepositoryProvider),
      translations: container.read(translationRepositoryProvider),
      staff: container.read(staffRepositoryProvider),
      settings: settings,
      soldOut: container.read(soldOutRepositoryProvider),
      orders: orders,
      slips: slips,
      clock: clock,
      printing: printing,
    );
    runner = HarnessRunner(
      db: db,
      orders: orders,
      settings: settings,
      catalog: container.read(catalogRepositoryProvider),
      soldOut: container.read(soldOutRepositoryProvider),
      staff: container.read(staffRepositoryProvider),
      slips: slips,
      handhelds: handhelds,
      clock: clock,
      // Dieselbe Quelle wie der Publisher: der Stempel der gelesenen Karte.
      menuStamp: menuStampOf,
      printKitchen: (orderId, seq) =>
          unawaited(kitchen.printEvent(orderId, seq)),
      printSlip: (slipId) => unawaited(kitchen.printSlip(slipId)),
      printInterim: (orderId, staff, handheldId) {
        interims.add(orderId);
        if (printInterims) {
          unawaited(_printInterim(orderId, staff, handheldId));
        }
      },
    );
    return _hub = HandheldHub(
      handhelds: handhelds,
      keys: keys,
      staff: container.read(staffRepositoryProvider),
      runner: runner,
      publisher: publisher,
      businessName: () async => 'YICHI',
      clock: clock,
      appVersion: harnessApp,
    );
  }

  /// Wie der Runner der echten Kassa (commandRunnerProvider): drucken,
  /// bei einem Fehler `interimFailed` an das Handgerät.
  Future<void> _printInterim(
    String orderId,
    Staff staff,
    String handheldId,
  ) async {
    var ok = false;
    try {
      ok = (await container
              .read(interimPrintProvider)
              .print(orderId, staff: staff))
          .ok;
    } on InterimNotRecordedException {
      ok = true;
    } on Object {
      ok = false;
    }
    if (!ok) _hub?.interimFailed(handheldId, orderId);
  }

  /// Ein Handgerät klopft an: eine neue Leitung zur Zentrale.
  Future<(MemoryFrameChannel, MemoryFrameChannel)> connect(String to) async {
    dials++;
    final hub = _hub;
    if (!reachable || _down || hub == null || to != address) {
      throw SocketException('nicht erreichbar: $to');
    }
    // Jede Nachricht in einem eigenen Ereignis, wie zwischen zwei Geräten.
    final (hand, reg) = MemoryFrameChannel.pair(separateEvents: true);
    links.add((hand, reg));
    unawaited(hub.attach(reg));
    return (hand, reg);
  }

  SaleService get sales => container.read(saleServiceProvider);

  /// Der Stand, wie ein neuer Publisher ihn jetzt aus der Datenbank liest
  /// (ohne Nummer und Zeit).
  Future<Map<String, dynamic>> freshContent() async {
    final p = MirrorPublisher(
      catalog: container.read(catalogRepositoryProvider),
      translations: container.read(translationRepositoryProvider),
      staff: container.read(staffRepositoryProvider),
      settings: settings,
      soldOut: container.read(soldOutRepositoryProvider),
      orders: orders,
      slips: slips,
      clock: clock,
      printing: printing,
    );
    try {
      return content(await p.current());
    } finally {
      await p.close();
    }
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
    final s = await settings.current();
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
    if (slip != null) unawaited(kitchen.printEvent(slip.orderId, slip.eventSeq));
    return placed.order;
  }

  /// Wartet, bis kein Küchenbon mehr wartet oder druckt.
  Future<void> untilPrinted({Duration limit = const Duration(seconds: 10)}) =>
      _poll(() async {
        if (printing.value.isNotEmpty) return false;
        final rows = await db.select(db.kitchenSlipRows).get();
        return rows.every((r) => r.state != KitchenSlipState.pending.name);
      }, limit, 'Küchenbons gedruckt');

  /// Absturz: ab sofort geht kein Byte mehr hinaus, keine Verbindung kommt
  /// an; Zentrale, Publisher, Provider und Datenbank enden ohne weiteres
  /// Schreiben (die Zentrale schließt als Erste: sie merkt sich danach nichts
  /// mehr in `handhelds`).
  Future<void> crash() => _closing = _crash();

  Future<void> _crash() async {
    halt();
    final hub = _hub, publisher = hub == null ? null : this.publisher;
    final container = this.container, db = this.db;
    _hub = null;
    await hub?.close();
    await publisher?.close();
    container.dispose();
    await db.close();
  }

  /// Ein Absturz oder ein Ende, das noch läuft.
  Future<void>? _closing;

  /// Der erste Teil von [crash], ohne zu warten: keine Leitung trägt mehr
  /// etwas, keine neue kommt an. Für einen Absturz mitten in einer
  /// Transaktion (dort darf nichts auf die Datenbank warten).
  void halt() {
    _down = true;
    for (final (hand, reg) in links) {
      reg.onSend = (_) => null;
      hand.onSend = (_) => null;
      reg.cut();
    }
    links.clear();
  }

  /// Startet die Kassa nach [crash] oder [stop] neu (dieselbe Datei,
  /// dieselben Schlüssel).
  Future<void> restart() async {
    await _closing;
    _closing = null;
    await _open();
  }

  /// Ordentlich beenden (nach einem Absturz: nur warten, bis er fertig ist).
  Future<void> stop() async {
    final closing = _closing;
    if (closing != null) return closing;
    _down = true;
    final hub = _hub;
    _hub = null;
    await hub?.close();
    if (hub != null) await publisher.close();
    for (final (_, reg) in links) {
      reg.cut();
    }
    links.clear();
    container.dispose();
    await db.close();
    _closing = Future.value();
  }
}

/// Ein Client, der jeden Auftrag und jede Nachfrage mitschreibt.
class RecordingClient extends HandheldClient {
  RecordingClient({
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

  /// Gesendete Aufträge (Nummer, Auftrag).
  final sent = <(String, RemoteCommand)>[];

  /// Antworten, die ankamen: direkt oder über ask (bekannt mit Antwort).
  final answers = <String, RemoteAnswer>{};

  @override
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command) async {
    if (state.value.phase == LinkPhase.online) sent.add((commandId, command));
    final a = await super.send(commandId, command);
    if (a != null) answers[commandId] = a;
    return a;
  }

  @override
  Future<({bool known, RemoteAnswer? answer})?> ask(String commandId) async {
    final r = await super.ask(commandId);
    final a = r?.answer;
    if (r != null && r.known && a != null) answers[commandId] = a;
    return r;
  }
}

class _HarnessFinder implements RegisterFinder {
  _HarnessFinder(this.register);

  final RegisterUnderTest register;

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

/// Ein Handgerät im Test: echter Client und echtes "Neu" auf eigener
/// Datenbank im Speicher.
class HandheldUnderTest {
  HandheldUnderTest._(this.register, this.identities, this.number);

  final RegisterUnderTest register;
  final MemoryIdentityStore identities;

  /// Die Nummer des Geräts an der Kassa.
  final int number;
  late final RecordingClient client;
  late final HandheldDrafts drafts;
  late final KassaDatabase db;
  late final HandheldDraftRepository repo;

  /// Die jetzige Leitung (Ende des Handgeräts, Ende der Kassa).
  MemoryFrameChannel? wire;
  MemoryFrameChannel? _registerEnd;

  /// Koppelt ein neues Gerät, startet es, wartet bis online und meldet die
  /// Person mit [pin] an.
  static Future<HandheldUnderTest> pair(
    RegisterUnderTest register, {
    required String pin,
    HarnessTiming timing = const HarnessTiming(),
  }) async {
    final hub = register.ensureHub();
    final code = await hub.startPairing(
      addresses: [register.address],
      port: handheldPort,
    );
    final ids = MemoryIdentityStore();
    await ids.write(
      DeviceIdentity(
        deviceId: code.deviceId,
        key: code.key,
        installId: _install(code.number),
      ),
    );
    final h = HandheldUnderTest._(register, ids, code.number);
    h.db = KassaDatabase(NativeDatabase.memory());
    h.repo = HandheldDraftRepository(h.db, FixedClock(DateTime(2026, 11, 17)));
    h.client = RecordingClient(
      dial: h._dial,
      identities: ids,
      finder: _HarnessFinder(register),
      appVersion: harnessApp,
      onAddress: (_) async {},
      ping: timing.ping,
      silence: timing.silence,
      answer: timing.answer,
      retry: timing.retry,
      searchEvery: timing.searchEvery,
    );
    h.drafts = HandheldDrafts(
      repo: h.repo,
      client: h.client,
      uuid: const Uuid(),
      askAgain: timing.askAgain,
    );
    await h.drafts.load();
    h.client.start(lastAddress: register.address);
    await h.untilOnline();
    final login = await h.client.login(pin);
    if (login is! LoginOk) throw StateError('Anmeldung: $login');
    return h;
  }

  static String _install(int n) => n.toRadixString(16).padLeft(2, '0') * 16;

  Future<FrameChannel> _dial(String to) async {
    final (hand, reg) = await register.connect(to);
    wire = hand;
    _registerEnd = reg;
    return hand;
  }

  ClientState get state => client.state.value;
  RegisterMirror? get mirror => state.mirror;
  bool get online => state.phase == LinkPhase.online;

  /// Die Leitung reißt ab (beide Enden zu).
  void cutWire() => wire?.cut();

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

  /// Wartet, bis kein Platz mehr in Zweifel ist.
  Future<void> untilNoDoubt({Duration limit = const Duration(seconds: 10)}) =>
      until(
        () => drafts.drafts.value.values.every((d) => !d.inDoubt),
        limit: limit,
        what: 'Handgerät $number ohne Zweifel',
      );

  /// Legt [lines] unter "Neu" an [place] (zu dem, was dort liegt).
  Future<void> add(String place, Cart Function(Cart) lines) =>
      drafts.update(place, lines);

  /// Ein Auftrag außer "Bestellen", mit neuer Nummer.
  Future<RemoteAnswer?> send(RemoteCommand command) =>
      client.send(const Uuid().v4(), command);

  Future<void> close() async {
    drafts.dispose();
    await client.stop();
    await db.close();
  }
}

/// true, wenn der Stand des Handgeräts gleich dem der Datenbank der Kassa
/// ist (als JSON verglichen, ohne seq und at).
Future<bool> sameState(RegisterUnderTest r, HandheldUnderTest h) async {
  final m = h.mirror;
  if (m == null) return false;
  return jsonEncode(content(m)) == jsonEncode(await r.freshContent());
}

/// Wartet, bis jedes Gerät von [hands] den Stand der Kassa hat.
Future<void> untilSameState(
  RegisterUnderTest r,
  List<HandheldUnderTest> hands, {
  Duration limit = const Duration(seconds: 10),
}) => _poll(() async {
  for (final h in hands) {
    if (!await sameState(r, h)) return false;
  }
  return true;
}, limit, 'derselbe Stand an allen Geräten');

Future<void> _poll(
  Future<bool> Function() check,
  Duration limit,
  String what,
) async {
  final end = DateTime.now().add(limit);
  while (!await check()) {
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('Wartet vergeblich: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

// --- Das Handgerät als App (Stufe 4b-1, Task 10) ---

/// Die Kamera im Test: Tests rufen [onCode] und [onDenied] selbst.
class FakeCamera {
  void Function(String text)? _onCode;
  VoidCallback? _onDenied;

  /// Wie oft das Bild der Kamera neu gebaut wurde.
  int builds = 0;

  Widget build({
    required void Function(String text) onCode,
    required VoidCallback onDenied,
  }) {
    builds++;
    _onCode = onCode;
    _onDenied = onDenied;
    return const ColoredBox(
      key: Key('fake-camera'),
      color: Color(0xFF26343A),
      child: SizedBox.expand(),
    );
  }

  /// Die Kamera liest [text].
  void read(String text) => _onCode!(text);

  /// Die Kamera ist nicht erlaubt.
  void deny() => _onDenied!();
}

/// Der Sucher eines Handgeräts in der App: findet [register], wenn sie
/// erreichbar ist.
class HarnessAppFinder implements RegisterFinder {
  HarnessAppFinder(this.register);

  final RegisterUnderTest register;

  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async {
    if (register.reachable && !register._down) return register.address;
    return null;
  }
}

/// Die Provider eines Handgeräts in der App an [register]: Kamera,
/// geschützter Speicher, Leitungen im Speicher, Sucher. [version] ist die
/// Version der App am Handgerät (Standard [harnessApp]); [dialGate] lässt
/// jedes Anklopfen warten, solange es nicht erfüllt ist.
List<Override> handheldAppOverrides({
  required RegisterUnderTest register,
  required FakeCamera camera,
  required IdentityStore identities,
  String Function()? version,
  Completer<void> Function()? dialGate,
}) => [
  qrScanBuilderProvider.overrideWithValue(camera.build),
  identityStoreProvider.overrideWithValue(identities),
  dialProvider.overrideWithValue((address) async {
    final gate = dialGate?.call();
    if (gate != null) await gate.future;
    final (hand, _) = await register.connect(address);
    return hand;
  }),
  registerFinderProvider.overrideWithValue(HarnessAppFinder(register)),
  remoteAppVersionProvider.overrideWith((ref) => version?.call() ?? harnessApp),
];

// --- Widget-Tests mit Kassa und Handgerät als App ---

/// 50 ms auf der Uhr des Tests und ein kurzes Stück echte Zeit: Die Ströme
/// der Datenbanken (drift) melden sich nur in echter Zeit.
Future<void> handheldTick(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 50));
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
}

/// Wartet auf [work] und lässt dabei beide Uhren laufen (siehe [handheldTick]).
Future<T> handheldRun<T>(WidgetTester t, Future<T> work) async {
  var done = false;
  late T value;
  Object? error;
  work.then(
    (v) {
      value = v;
      done = true;
    },
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  for (var i = 0; i < 400 && !done; i++) {
    await handheldTick(t);
  }
  if (error != null) throw error!;
  if (!done) throw StateError('Die Kassa im Test antwortet nicht.');
  return value;
}

/// Ein neuer Code an der Kassa.
Future<PairingCode> newPairing(WidgetTester t, HandheldHub hub) => handheldRun(
  t,
  hub.startPairing(addresses: [harnessAddress], port: handheldPort),
);

/// Die Kassa im Test. Sie startet und endet in echter Zeit (ihre
/// Datenbank liest dabei Dateien des Tests).
Future<RegisterUnderTest> startRegister(WidgetTester t) async =>
    (await t.runAsync(RegisterUnderTest.start))!;

/// Lässt die Uhren in Schritten zu 50 ms laufen, bis [finder] etwas findet.
Future<void> handheldUntil(WidgetTester t, Finder finder, {int steps = 200}) async {
  for (var i = 0; i < steps; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await handheldTick(t);
  }
  expect(finder, findsWidgets, reason: 'kam nicht');
}

/// Startet die App an einer frischen Installation (oder mit [prepare] an
/// ihrer Datenbank) neben der Kassa [register].
Future<void> startHandheldApp(
  WidgetTester t,
  RegisterUnderTest register, {
  required FakeCamera camera,
  required MemoryIdentityStore ids,
  Size size = const Size(360, 640),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  String Function()? version,
  Completer<void> Function()? dialGate,
  Future<void> Function(ProviderContainer c)? prepare,
  List<Override> extraOverrides = const [],
}) async {
  final overrides = [
    ...await memoryOverrides(seeded: false),
    ...handheldAppOverrides(
      register: register,
      camera: camera,
      identities: ids,
      version: version,
      dialGate: dialGate,
    ),
    ...extraOverrides,
  ];
  if (prepare != null) {
    final c = ProviderContainer(overrides: overrides);
    await prepare(c);
    c.dispose();
  }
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
}

/// Beendet App und Kassa, damit kein Zeitgeber übrig bleibt.
Future<void> endHandheldApp(WidgetTester t, RegisterUnderTest register) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 10));
  await handheldRun(t, register.stop());
}

// --- Das Handgerät mit Anmeldung und Tischen (Stufe 4b-1, Task 12) ---

/// Der Container der App im Test.
ProviderContainer handheldContainer(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(KassaApp)));

/// Ein Gerät, das schon Handgerät von YICHI ist: seine Identität und Nummer.
Future<({MemoryIdentityStore ids, int number})> pairedIdentity(
  WidgetTester t,
  RegisterUnderTest register,
) async {
  final code = await newPairing(t, register.ensureHub());
  final ids = MemoryIdentityStore();
  await ids.write(
    DeviceIdentity(
      deviceId: code.deviceId,
      key: code.key,
      installId: 'b2' * 16,
    ),
  );
  return (ids: ids, number: code.number);
}

/// Startet die App als gekoppeltes Handgerät an [register] und wartet, bis
/// die PIN-Eingabe mit Verbindung steht. [prepare] läuft danach an der
/// Datenbank des Handgeräts (zum Beispiel die Sprache).
Future<void> startPairedHandheld(
  WidgetTester t,
  RegisterUnderTest register, {
  Size size = const Size(360, 640),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  Future<void> Function(ProviderContainer c)? prepare,
  List<Override> extraOverrides = const [],
  FakeCamera? camera,
}) async {
  final paired = await pairedIdentity(t, register);
  await startHandheldApp(
    t,
    register,
    camera: camera ?? FakeCamera(),
    ids: paired.ids,
    size: size,
    brightness: brightness,
    textScale: textScale,
    extraOverrides: extraOverrides,
    prepare: (c) async {
      await c
          .read(settingsRepositoryProvider)
          .becomeHandheld(
            registerName: 'YICHI',
            registerAddress: harnessAddress,
            number: paired.number,
          );
      await prepare?.call(c);
    },
  );
  await handheldUntil(t, find.byKey(const Key('handheld-pin')));
  // Verbunden (in jeder Sprache).
  for (var i = 0; i < 200; i++) {
    if (handheldContainer(t).read(clientStateProvider).phase ==
        LinkPhase.online) {
      break;
    }
    await handheldTick(t);
  }
  expect(
    handheldContainer(t).read(clientStateProvider).phase,
    LinkPhase.online,
  );
  await t.pumpAndSettle();
}

/// Tippt [pin] am Handgerät und wartet, bis die Kassa geantwortet hat (die
/// Punkte sind wieder leer, oder die Tische stehen).
Future<void> enterHandheldPin(WidgetTester t, String pin) async {
  for (final d in pin.split('')) {
    await t.tap(find.byKey(Key('key-$d')), warnIfMissed: false);
    await t.pump();
  }
  for (var i = 0; i < 200; i++) {
    if (find.byKey(const Key('handheld-tables')).evaluate().isNotEmpty) return;
    final card = find.byType(PinCard);
    if (card.evaluate().isNotEmpty && t.widget<PinCard>(card).filled == 0) {
      return;
    }
    await handheldTick(t);
  }
  fail('Die Kassa antwortet nicht auf die PIN.');
}

/// Startet die App als Handgerät und meldet die Person mit [pin] an.
Future<void> startLoggedInHandheld(
  WidgetTester t,
  RegisterUnderTest register, {
  String pin = annaPin,
  Size size = const Size(360, 640),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  Future<void> Function(ProviderContainer c)? prepare,
  List<Override> extraOverrides = const [],
  FakeCamera? camera,
}) async {
  await startPairedHandheld(
    t,
    register,
    size: size,
    brightness: brightness,
    textScale: textScale,
    prepare: prepare,
    extraOverrides: extraOverrides,
    camera: camera,
  );
  await enterHandheldPin(t, pin);
  await handheldUntil(t, find.byKey(const Key('handheld-tables')));
}

// --- Kassa und Handgeräte nebeneinander (Stufe 4b-1, Task 16) ---

/// Ein Gerät in einem Test mit mehreren Geräten: seine App mit eigenem
/// Container und eigener Größe. [key] liegt an der App ([KassaApp]); Finder
/// eines Geräts suchen unter ihm.
class DevicePane {
  const DevicePane({
    required this.key,
    required this.container,
    required this.size,
  });

  final Key key;
  final ProviderContainer container;
  final Size size;
}

/// Die Kassa mit ihren echten Bildschirmen (Tablet quer); [register] muss
/// mit `screens: true` gestartet sein.
DevicePane registerPane(
  RegisterUnderTest register, {
  Key key = const Key('pane-kassa'),
  Size size = const Size(1280, 800),
}) {
  if (!register.screens) {
    throw StateError('Die Kassa braucht RegisterUnderTest.start(screens: true).');
  }
  return DevicePane(key: key, container: register.container, size: size);
}

/// Die Kassa im Test mit ihren Bildschirmen (siehe [startRegister]).
Future<RegisterUnderTest> startRegisterWithScreens(WidgetTester t) async =>
    (await t.runAsync(() => RegisterUnderTest.start(screens: true)))!;

/// Ein neues Handgerät als App an [register]: gekoppelt (eigene Nummer und
/// Identität), Rolle Handgerät, Datenbank im Speicher. Der Container endet
/// mit [endDevices].
Future<DevicePane> handheldPane(
  WidgetTester t,
  RegisterUnderTest register, {
  required Key key,
  Size size = const Size(360, 640),
  Future<void> Function(ProviderContainer c)? prepare,
}) async {
  final code = await newPairing(t, register.ensureHub());
  final ids = MemoryIdentityStore();
  await ids.write(
    DeviceIdentity(
      deviceId: code.deviceId,
      key: code.key,
      installId: HandheldUnderTest._install(code.number),
    ),
  );
  final c = ProviderContainer(
    overrides: [
      ...await memoryOverrides(seeded: false),
      ...handheldAppOverrides(
        register: register,
        camera: FakeCamera(),
        identities: ids,
      ),
    ],
  );
  await c
      .read(settingsRepositoryProvider)
      .becomeHandheld(
        registerName: 'YICHI',
        registerAddress: harnessAddress,
        number: code.number,
      );
  await prepare?.call(c);
  return DevicePane(key: key, container: c, size: size);
}

/// Baut [panes] nebeneinander (von links), jedes Gerät in seiner Größe mit
/// seiner eigenen App. Schriften, Textskala und Helligkeit gelten für alle.
Future<void> pumpDevices(
  WidgetTester t,
  List<DevicePane> panes, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) async {
  await t.runAsync(loadBundledFonts);
  var width = 0.0, height = 0.0;
  for (final p in panes) {
    width += p.size.width;
    if (p.size.height > height) height = p.size.height;
  }
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1.0;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    t.platformDispatcher.clearTextScaleFactorTestValue();
    t.platformDispatcher.clearPlatformBrightnessTestValue();
  });
  await t.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in panes)
            SizedBox.fromSize(
              size: p.size,
              // Jede App sieht nur ihre eigene Fläche.
              child: Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(size: p.size),
                  child: UncontrolledProviderScope(
                    container: p.container,
                    child: KassaApp(key: p.key),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
  await t.pump();
  await t.pump();
}

/// Beendet die Apps von [panes], ihre Container (außer dem der Kassa) und
/// die Kassa, damit kein Zeitgeber übrig bleibt.
Future<void> endDevices(
  WidgetTester t,
  RegisterUnderTest register,
  List<DevicePane> panes,
) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 10));
  for (final p in panes) {
    if (!identical(p.container, register.container)) p.container.dispose();
  }
  await t.pump(const Duration(milliseconds: 10));
  await handheldRun(t, register.stop());
}
