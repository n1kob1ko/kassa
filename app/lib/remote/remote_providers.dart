// Stufe 4b-1: die Provider des Handgeräts. Sie hängen den Client, den
// Stand der Kassa und "Neu" in die App.
//
// Eine Kassa (Rolle register) liest keinen dieser Provider: Es entsteht
// dort kein Client, kein Sucher und kein Zeitgeber. Auch am Handgerät
// startet der Client erst, wenn die Rolle in der Datenbank "Handgerät" ist.

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/app_info.dart' as info;
import '../data/providers.dart';
import '../domain/device_role.dart';
import '../features/handheld/handheld_drafts.dart';
import 'client.dart';
import 'finder.dart';
import 'frame_channel.dart';
import 'handheld_keys.dart';
import 'mirror.dart';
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

/// Der Client. Er startet mit der gemerkten Adresse, sobald die Rolle
/// Handgerät ist; vorher (und an einer Kassa) ist er nur angelegt und tut
/// nichts.
final Provider<HandheldClient> handheldClientProvider = Provider((ref) {
  final settings = ref.watch(settingsRepositoryProvider);
  final client = HandheldClient(
    dial: ref.watch(dialProvider),
    identities: ref.watch(identityStoreProvider),
    finder: ref.watch(registerFinderProvider),
    appVersion: ref.watch(remoteAppVersionProvider),
    onAddress: settings.setRegisterAddress,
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
      try {
        // "Neu" liest seine Entwürfe vor dem Start (HandheldDrafts.load).
        await ref.read(handheldDraftsProvider).load();
      } on Object {
        // Die Entwürfe kommen dann mit dem nächsten Stand.
      }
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
  );
  ref.onDispose(drafts.dispose);
  return drafts;
});
