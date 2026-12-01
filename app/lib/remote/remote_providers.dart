// Stufe 4b-1: die Provider des Handgeräts (Client, Stand der Kassa, "Neu")
// und unten die der Kassa (Zentrale, Lauscher, Schlüssel).
//
// Eine Kassa (Rolle register) liest keinen Provider des Handgeräts: Es
// entsteht dort kein Client, kein Sucher und kein Zeitgeber. Auch am
// Handgerät startet der Client erst, wenn die Rolle in der Datenbank
// "Handgerät" ist.
//
// Ohne Handgerät nichts anders: Die Zentrale, ihr Publisher und ihr Runner
// entstehen an der Kassa erst, wenn es bei "Restaurant" eine Zeile in
// `handhelds` gibt (oder das Blatt "Handgerät verbinden" einen Code anlegt).
// Erst dann lauscht die Kassa im WLAN, und erst mit einem verbundenen
// Handgerät bleibt ihr Bildschirm an.

import 'dart:async';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/app_info.dart' as info;
import '../core/app_language.dart' show RegisterKind;
import '../data/providers.dart';
import '../devices/screen_on.dart';
import '../domain/device_role.dart';
import '../features/close/settlement_print.dart' show settlementPrintProvider;
import '../features/handheld/handheld_drafts.dart';
import '../features/handheld/handheld_payments.dart';
import '../features/kassa/sale_service.dart';
import '../features/orders/interim_print.dart';
import '../features/orders/order_kitchen.dart';
import 'client.dart';
import 'command_runner.dart';
import 'finder.dart';
import 'frame_channel.dart';
import 'handheld_keys.dart';
import 'hub.dart';
import 'hub_listener.dart';
import 'mirror.dart';
import 'mirror_publisher.dart';
import 'mirror_wire.dart' show menuStampOf;
import 'secure_link.dart';

/// So lange darf ein Verbinden mit der Kassa (TCP) dauern.
const dialTimeout = Duration(milliseconds: 1500);

/// Das eigene Gerät im geschützten Speicher.
final identityStoreProvider = Provider<IdentityStore>(
  (ref) => const SecureIdentityStore(),
);

/// Verbindet mit der Kassa an [handheldPort] (höchstens [dialTimeout]).
final dialProvider = Provider<Future<FrameChannel> Function(String address)>(
  (ref) => (address) async {
    final socket = await Socket.connect(
      address,
      handheldPort,
      timeout: dialTimeout,
    );
    return SocketFrameChannel(socket);
  },
);

/// Die Version dieser App, wie das Handgerät sie der Kassa nennt.
final remoteAppVersionProvider = Provider<String>((ref) => info.appVersion);

/// Sucht die Kassa im WLAN, wenn die gemerkte Adresse nicht antwortet.
final registerFinderProvider = Provider<RegisterFinder>(
  (ref) => LanRegisterFinder(),
);

/// Die Kassa dieses Handgeräts aus den Einstellungen (Name, Adresse,
/// Nummer); null an einer Kassa.
final handheldLinkProvider =
    FutureProvider<({String name, String address, int number})?>((ref) {
      // Neu lesen, wenn sich die Rolle ändert.
      ref.watch(deviceRoleProvider);
      return ref.watch(settingsRepositoryProvider).handheldLink();
    });

/// Eine Meldung der Kassa an dieses Handgerät (`notice`), etwa
/// `interimFailed`: die Zwischenrechnung der Bestellung [orderId] wurde
/// nicht gedruckt.
typedef HandheldNotice = ({String kind, String orderId});

/// Die Meldungen der Kassa an dieses Handgerät, in der Reihenfolge.
final handheldNoticesProvider = Provider<StreamController<HandheldNotice>>((
  ref,
) {
  final notices = StreamController<HandheldNotice>.broadcast();
  ref.onDispose(notices.close);
  return notices;
});

/// Der Client. Er startet mit der gemerkten Adresse, sobald die Rolle
/// Handgerät ist; vorher (und an einer Kassa) ist er nur angelegt und tut
/// nichts.
final Provider<HandheldClient> handheldClientProvider = Provider((ref) {
  final settings = ref.watch(settingsRepositoryProvider);
  final notices = ref.watch(handheldNoticesProvider);
  final client = HandheldClient(
    dial: ref.watch(dialProvider),
    identities: ref.watch(identityStoreProvider),
    finder: ref.watch(registerFinderProvider),
    appVersion: ref.watch(remoteAppVersionProvider),
    onAddress: settings.setRegisterAddress,
    onNotice: (kind, orderId) {
      if (!notices.isClosed) notices.add((kind: kind, orderId: orderId));
    },
  );
  var disposed = false;
  ref.onDispose(() {
    disposed = true;
    unawaited(client.stop());
  });
  final handheld = ref.watch(
    deviceRoleProvider.select((r) => r.value == DeviceRole.handheld),
  );
  if (handheld) {
    unawaited(() async {
      String? last;
      try {
        last = (await settings.handheldLink())?.address;
      } on Object {
        // Ohne gemerkte Adresse sucht der Client selbst.
      }
      if (disposed) return;
      // "Neu" liest seine Entwürfe vor dem Start. Über den Container: "Neu"
      // hängt vom Client ab, und ref.read meldet das im Debug-Modus als
      // Kreis. Scheitert das Lesen, meldet tryLoad den Fehler, und "Neu"
      // lädt beim nächsten Verbinden noch einmal; bis dahin nimmt "Neu"
      // nichts an, damit keine gespeicherte Zeile überschrieben wird.
      await ref.container.read(handheldDraftsProvider).tryLoad();
      if (disposed) return;
      // Ebenso die Zahlungen (Stufe 4b-2a): Bis sie geladen sind, sendet
      // "Bar abschließen" nichts; eine Zahlung im Zweifel klärt sich nach
      // dem Verbinden über `ask`.
      await ref.container.read(handheldPaymentsProvider).tryLoad();
      if (disposed) return;
      client.start(lastAddress: last);
    }());
  }
  return client;
});

/// Der Zustand des Clients, neu bei jeder Änderung.
final clientStateProvider = Provider<ClientState>((ref) {
  final client = ref.watch(handheldClientProvider);
  void changed() => ref.invalidateSelf();
  client.state.addListener(changed);
  ref.onDispose(() => client.state.removeListener(changed));
  return client.state.value;
});

/// Der Stand der Kassa; null, bis er das erste Mal da ist.
final mirrorProvider = Provider<RegisterMirror?>(
  (ref) => ref.watch(clientStateProvider.select((s) => s.mirror)),
);

/// "Neu" je Platz am Handgerät.
final Provider<HandheldDrafts> handheldDraftsProvider = Provider((ref) {
  final drafts = HandheldDrafts(
    repo: ref.watch(handheldDraftRepositoryProvider),
    client: ref.watch(handheldClientProvider),
    uuid: const Uuid(),
    clock: ref.watch(clockProvider),
  );
  ref.onDispose(drafts.dispose);
  return drafts;
});

/// Die bar kassierten Zahlungen dieses Handgeräts bis "Fertig" (Stufe
/// 4b-2a). Wie "Neu" hängt es am Client: Nach "Neu scannen" entsteht es mit
/// dem neuen Client neu und liest seine Einträge aus der Datenbank; gesendet
/// wird dabei nichts.
final Provider<HandheldPayments> handheldPaymentsProvider = Provider((ref) {
  final payments = HandheldPayments(
    client: ref.watch(handheldClientProvider),
    store: ref.watch(handheldPaymentRepositoryProvider),
    now: ref.watch(clockProvider).now,
  );
  ref.onDispose(payments.dispose);
  return payments;
});

// --- An der Kassa ---

/// Die Schlüssel der Handgeräte im geschützten Speicher.
final handheldKeysProvider = Provider<HandheldKeys>(
  (ref) => const SecureHandheldKeys(),
);

/// Der Zufall der Zentrale für Kennungen und Schlüssel. null:
/// `Random.secure()` (so an der Kassa); nur Bild-Tests setzen einen festen.
final hubRandomProvider = Provider<Random?>((ref) => null);

/// Die Anschlüsse der Zentrale: TCP für die Verbindungen, UDP für die
/// Suche. Tests nehmen 0 (irgendein freier).
final hubPortsProvider = Provider<({int tcp, int udp})>(
  (ref) => (tcp: handheldPort, udp: finderPort),
);

/// Die eigenen IPv4-Adressen im WLAN (ohne 127.0.0.1), höchstens drei.
final ownAddressesProvider = Provider<Future<List<String>> Function()>(
  (ref) => () async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      return [
        for (final i in interfaces)
          for (final a in i.addresses)
            if (!a.isLoopback && !a.isLinkLocal) a.address,
      ].take(3).toList();
    } on Object {
      return const [];
    }
  },
);

/// Wie viele Handgeräte nicht entfernt sind (gekoppelt oder mit einem
/// gültigen Code). Wird nur bei "Restaurant" an der Kassa gelesen.
final handheldLiveCountProvider = StreamProvider.autoDispose<int>(
  (ref) => ref.watch(handheldRepositoryProvider).watchLiveCount(),
);

/// Ob die Kassa ihre Zentrale braucht: Rolle Kassa, "Restaurant" und
/// mindestens ein Handgerät (oder ein gültiger Code). Sonst entsteht keine
/// Zentrale, und nichts lauscht.
final handheldsWantedProvider = Provider.autoDispose<bool>((ref) {
  final register = ref.watch(
    deviceRoleProvider.select((r) => r.value == DeviceRole.register),
  );
  if (!register) return false;
  final restaurant = ref.watch(
    settingsStreamProvider.select(
      (s) => s.value?.registerKind == RegisterKind.restaurant,
    ),
  );
  if (!restaurant) return false;
  return ref.watch(handheldLiveCountProvider.select((c) => (c.value ?? 0) > 0));
});

/// Wahr, solange an der Kassa im Abschluss die Lade gezählt wird (Schritt 1
/// "Geldlade zählen" oder Schritt 2 "In der Lade lassen" steht da). Dann
/// bucht der Runner keine Zahlung eines Handgeräts (Spec 5.3 "Absagen"): So
/// ändert sich das Soll nicht, während der Chef zählt. Der Abschluss meldet
/// das Blatt an und ab, wenn es in den Baum kommt und ihn verlässt, auf
/// welchem Weg auch immer.
final drawerCountingProvider = NotifierProvider<DrawerCounting, bool>(
  DrawerCounting.new,
);

class DrawerCounting extends Notifier<bool> {
  /// Wie viele Blätter zum Zählen gerade stehen (eines; gezählt, damit ein
  /// neues und ein altes im selben Bild sich nicht stören).
  int _open = 0;

  @override
  bool build() => false;

  /// Ein Blatt zum Zählen steht da. Ist die Kassa schon zu, tut es nichts.
  void opened() {
    if (!ref.mounted) return;
    _open++;
    state = true;
  }

  /// Ein Blatt zum Zählen ist weg. Ist die Kassa schon zu, tut es nichts.
  void closed() {
    if (!ref.mounted) return;
    if (_open > 0) _open--;
    state = _open > 0;
  }
}

/// Die Zentrale, die gerade läuft, für den Runner (der sie nicht selbst
/// lesen kann: sie hängt von ihm ab).
class _HubSlot {
  HandheldHub? hub;
}

final _hubSlotProvider = Provider.autoDispose<_HubSlot>((ref) => _HubSlot());

/// Führt die Aufträge der Handgeräte aus. Küchenbons und Zwischenrechnungen
/// drucken im Hintergrund, ohne dass ein Bildschirm der Kassa offen ist.
final Provider<CommandRunner> commandRunnerProvider = Provider.autoDispose((
  ref,
) {
  final kitchen = ref.watch(orderKitchenProvider);
  final interim = ref.watch(interimPrintProvider);
  final hubSlot = ref.watch(_hubSlotProvider);
  // Stufe 4b-2a: Bar kassieren mit denselben Bons (Signatur, Journal) und
  // demselben Dienst für Druck und Beleg wie an der Kassa.
  final sales = ref.watch(saleServiceProvider);
  final outbox = ref.watch(outboxRepositoryProvider);
  final settlementPrint = ref.watch(settlementPrintProvider);
  var disposed = false;
  ref.onDispose(() => disposed = true);
  return CommandRunner(
    db: ref.watch(databaseProvider),
    orders: ref.watch(orderRepositoryProvider),
    settings: ref.watch(settingsRepositoryProvider),
    catalog: ref.watch(catalogRepositoryProvider),
    soldOut: ref.watch(soldOutRepositoryProvider),
    staff: ref.watch(staffRepositoryProvider),
    slips: ref.watch(kitchenSlipRepositoryProvider),
    handhelds: ref.watch(handheldRepositoryProvider),
    clock: ref.watch(clockProvider),
    // Dieselbe Quelle wie der Publisher: der Stempel der gelesenen Karte.
    menuStamp: menuStampOf,
    printKitchen: (orderId, seq) => unawaited(kitchen.printEvent(orderId, seq)),
    // Läuft der Druck dieses Zettels schon, druckt OrderKitchen ihn nicht
    // noch einmal.
    printSlip: (slipId) => unawaited(kitchen.printSlip(slipId)),
    printInterim: (orderId, staff, handheldId) => unawaited(() async {
      var ok = false;
      try {
        ok = (await interim.print(orderId, staff: staff)).ok;
      } on InterimNotRecordedException {
        // Gedruckt ist sie: für das Handgerät kein Fehler.
        ok = true;
      } on Object {
        ok = false;
      }
      if (!ok && !disposed) hubSlot.hub?.interimFailed(handheldId, orderId);
    }()),
    receipts: ref.watch(receiptRepositoryProvider),
    receiptPlan: (receipt) async {
      final plan = await sales.remoteReceiptPlan(receipt);
      return {
        'mode': plan.mode.name,
        'printing': plan.printing,
        'printer': plan.printer,
      };
    },
    outputRemoteSale: sales.outputRemoteSale,
    printRemote: (receipt) => unawaited(sales.printRemote(receipt)),
    // Von selbst verlangt (der Code kam nicht): kein zweiter Zettel, wenn
    // die Wache den Bon schon gedruckt hat.
    printRemoteAuto: (receipt) =>
        unawaited(sales.printRemote(receipt, unlessDelivered: true)),
    remoteShown: (receiptId) => unawaited(sales.remoteShown(receiptId)),
    // Dieselbe Abfrage wie receiptSentProvider, einmal gelesen.
    receiptSent: (receiptId) => outbox.isSent(kind: 'receipt', ref: receiptId),
    // Gelesen bei jedem Auftrag payCash, in der Warteschlange des Runners.
    countingDrawer: () => ref.read(drawerCountingProvider),
    settlements: ref.watch(settlementRepositoryProvider),
    // Derselbe Ausdruck wie "Drucken" im Blatt "Abrechnung" der Kassa.
    printSettlement: (staff) => unawaited(settlementPrint.printFor(staff)),
  );
});

/// Der Stand für die Handgeräte. "Küchenbon fehlt" kennt die Zettel, die
/// gerade drucken (printingSlipsProvider).
final mirrorPublisherProvider = Provider.autoDispose<MirrorPublisher>((ref) {
  final printing = ValueNotifier<Set<String>>(ref.read(printingSlipsProvider));
  ref.listen(printingSlipsProvider, (_, next) => printing.value = next);
  final publisher = MirrorPublisher(
    catalog: ref.watch(catalogRepositoryProvider),
    translations: ref.watch(translationRepositoryProvider),
    staff: ref.watch(staffRepositoryProvider),
    settings: ref.watch(settingsRepositoryProvider),
    soldOut: ref.watch(soldOutRepositoryProvider),
    orders: ref.watch(orderRepositoryProvider),
    slips: ref.watch(kitchenSlipRepositoryProvider),
    clock: ref.watch(clockProvider),
    printing: printing,
  );
  ref.onDispose(() {
    // close nimmt den Zuhörer von printing sofort weg.
    unawaited(publisher.close());
    printing.dispose();
  });
  return publisher;
});

/// Die Zeit der Zentrale, die nicht springt (Stille, Fristen, PIN-Pause,
/// gesehene Begrüßungen, Grenze der Suche): eine [Stopwatch], einmal
/// gestartet, unabhängig von der Uhr der Kassa.
final hubElapsedProvider = Provider<Duration Function()>((ref) {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
});

/// Die Zentrale. Sie lebt, solange jemand sie hält (der Lauscher, die Karte
/// "Handgeräte" oder das Blatt mit dem Code), und schließt danach.
final Provider<HandheldHub> handheldHubProvider = Provider.autoDispose((ref) {
  final catalog = ref.watch(catalogRepositoryProvider);
  final hub = HandheldHub(
    handhelds: ref.watch(handheldRepositoryProvider),
    keys: ref.watch(handheldKeysProvider),
    staff: ref.watch(staffRepositoryProvider),
    runner: ref.watch(commandRunnerProvider),
    publisher: ref.watch(mirrorPublisherProvider),
    businessName: () async => (await catalog.current())?.businessName ?? '',
    clock: ref.watch(clockProvider),
    appVersion: ref.watch(remoteAppVersionProvider),
    random: ref.watch(hubRandomProvider),
    elapsed: ref.watch(hubElapsedProvider),
  );
  final slot = ref.watch(_hubSlotProvider)..hub = hub;
  ref.onDispose(() {
    if (identical(slot.hub, hub)) slot.hub = null;
    unawaited(hub.close());
  });
  return hub;
});

/// Die Liste der Handgeräte für die Karte "Handgeräte"; leer ohne Zentrale
/// (dann entsteht auch keine).
final handheldPresenceProvider = Provider.autoDispose<List<HubPresence>>((ref) {
  if (!ref.watch(handheldsWantedProvider)) return const [];
  final hub = ref.watch(handheldHubProvider);
  void changed() => ref.invalidateSelf();
  hub.presence.addListener(changed);
  ref.onDispose(() => hub.presence.removeListener(changed));
  return hub.presence.value;
});

/// Meldet, wenn die App aus dem Hintergrund zurückkommt.
final appResumedProvider = Provider.autoDispose<Stream<void>>((ref) {
  final out = StreamController<void>.broadcast();
  final listener = AppLifecycleListener(onResume: () => out.add(null));
  ref.onDispose(() {
    listener.dispose();
    unawaited(out.close());
  });
  return out.stream;
});

/// Was an der Kassa lauscht: TCP (die Zentrale) und UDP (die Suche). Eines
/// davon kann fehlen, wenn sein Anschluss belegt war.
class HubListening {
  HubListening({this.listener, this.responder})
    : failed = ValueNotifier(listener == null || responder == null);

  final HubListener? listener;

  /// Nach dem Hintergrund neu gebunden.
  FinderResponder? responder;

  /// Wahr, solange TCP oder UDP zuletzt nicht gebunden werden konnte
  /// (Spec 4b-2 5.8 Punkt 4); nach dem Hintergrund neu gesetzt.
  final ValueNotifier<bool> failed;

  bool _disposed = false;

  /// [dispose] lief: [failed] nimmt keinen Zuhörer mehr.
  bool get isDisposed => _disposed;

  /// Entsorgt [failed]; ein zweiter Aufruf tut nichts.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    failed.dispose();
  }
}

/// Lauscht (TCP und UDP), solange die Rolle Kassa ist, die Art "Restaurant"
/// und handhelds.watchLiveCount() über 0. Sonst ist nichts offen (Wert
/// null). Bei AppLifecycleState.resumed: ensureAlive. Solange mindestens ein
/// Handgerät verbunden ist, bleibt der Bildschirm an (ScreenOn).
final hubListeningProvider = FutureProvider.autoDispose<HubListening?>((
  ref,
) async {
  if (!ref.watch(handheldsWantedProvider)) return null;
  final hub = ref.watch(handheldHubProvider);
  final ports = ref.watch(hubPortsProvider);
  final screen = ref.watch(screenOnProvider);
  final handhelds = ref.watch(handheldRepositoryProvider);
  final keys = ref.watch(handheldKeysProvider);
  final resumed = ref.watch(appResumedProvider);
  final elapsed = ref.watch(hubElapsedProvider);

  // Bildschirm an, solange ein Handgerät verbunden ist.
  var screenOn = false;
  void followScreen() {
    final any = hub.presence.value.any((p) => p.connected);
    if (any == screenOn) return;
    screenOn = any;
    unawaited(screen.set(any));
  }

  hub.presence.addListener(followScreen);
  followScreen();

  var disposed = false;
  HubListener? listener;
  HubListening? result;
  FinderResponder? responder;
  StreamSubscription<void>? resumes;
  ref.onDispose(() {
    disposed = true;
    hub.presence.removeListener(followScreen);
    if (screenOn) unawaited(screen.set(false));
    unawaited(resumes?.cancel());
    unawaited(listener?.close());
    unawaited((result?.responder ?? responder)?.close());
    result?.dispose();
  });

  // Die Suche antwortet nur gekoppelten, nicht entfernten Geräten.
  Future<Uint8List?> lookup(String id) async {
    final row = await handhelds.find(id);
    if (row == null || !row.isPaired || row.removedAt != null) return null;
    return keys.keyOf(id);
  }

  Future<FinderResponder?> bindResponder(int tcpPort) async {
    try {
      return await FinderResponder.bind(
        lookup: lookup,
        tcpPort: tcpPort,
        port: ports.udp,
        elapsed: elapsed,
      );
    } on Object {
      return null;
    }
  }

  try {
    listener = await HubListener.bind(hub, port: ports.tcp);
  } on Object {
    listener = null;
  }
  if (disposed) {
    await listener?.close();
    return null;
  }
  responder = await bindResponder(listener?.port ?? ports.tcp);
  if (disposed) {
    await listener?.close();
    await responder?.close();
    return null;
  }

  final out = result = HubListening(listener: listener, responder: responder);
  resumes = resumed.listen((_) async {
    if (disposed) return;
    final l = listener;
    if (l == null) {
      // Der Anschluss war belegt: noch einmal von vorn.
      ref.invalidateSelf();
      return;
    }
    try {
      await l.ensureAlive();
    } on Object {
      if (!disposed) ref.invalidateSelf();
      return;
    }
    // Auch die Suche neu: Android kann den UDP-Anschluss im Hintergrund
    // geschlossen haben.
    final old = out.responder;
    out.responder = null;
    await old?.close();
    if (disposed) return;
    final fresh = await bindResponder(l.port);
    if (disposed) {
      await fresh?.close();
      return;
    }
    out.responder = fresh;
    if (!out.isDisposed) out.failed.value = fresh == null;
  });
  return out;
});

/// Wahr, solange die Kassa im WLAN nicht lauschen kann: `HubListener.bind`
/// (TCP) oder die Suche (UDP) ist zuletzt gescheitert, meist weil der
/// Anschluss belegt ist. Ohne Handgerät (nichts lauscht) immer falsch. Die
/// Karte "Handgeräte" zeigt dann eine Zeile mit "Noch einmal versuchen"
/// ([HubListenError.retry], [retryHubListen]).
final hubListenErrorProvider =
    NotifierProvider.autoDispose<HubListenError, bool>(HubListenError.new);

class HubListenError extends Notifier<bool> {
  @override
  bool build() {
    final listening = ref.watch(hubListeningProvider).value;
    if (listening == null) return false;
    final failed = listening.failed;
    // Während neu gebunden wird, kann noch der alte, entsorgte Stand da sein:
    // sein letzter Wert gilt, bis der neue kommt.
    if (listening.isDisposed) return failed.value;
    void changed() => state = failed.value;
    failed.addListener(changed);
    ref.onDispose(() => failed.removeListener(changed));
    return failed.value;
  }

  /// Bindet TCP und UDP noch einmal von vorn.
  void retry() => ref.invalidate(hubListeningProvider);
}

/// "Noch einmal versuchen" in der Karte "Handgeräte".
void retryHubListen(WidgetRef ref) =>
    ref.read(hubListenErrorProvider.notifier).retry();
