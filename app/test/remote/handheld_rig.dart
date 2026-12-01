// Helfer für die Tests des Handgeräts (Stufe 4b-1, Task 7): eine echte
// Kassa mit Datenbank im Speicher, Runner, Publisher und Zentrale, dazu ein
// Netz im Speicher (MemoryFrameChannel), das sich trennen, stumm schalten
// und umziehen lässt. Keine Erwartungen.

import 'dart:async';
import 'dart:io' show SocketException;
import 'dart:typed_data';

import 'package:kassa/core/clock.dart';
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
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
import 'package:kassa/remote/secure_link.dart';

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
