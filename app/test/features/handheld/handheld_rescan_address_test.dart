// Stufe 4b-1, Schlussprüfung (M4): "Neu scannen" nimmt die Adresse aus dem
// neuen Code. Die Kassa steht jetzt an einer anderen Adresse, und die Suche
// im WLAN (UDP) findet nichts: Das Handgerät verbindet sich trotzdem, über
// die Adresse aus dem Code. "Neu" bleibt, und nichts wird von selbst
// gesendet. Gegen eine echte Kassa mit Zentrale (Leitungen im Speicher).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/qr_scanner.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart'
    show DeviceIdentity, handheldPort;
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';
import '../../support/remote_harness.dart';

const _removed = 'Dieses Handgerät ist an der Kassa nicht mehr angemeldet.';
const _placed5 = 'Tisch 5: bestellt.';

/// Die neue Adresse der Kassa (nur ein Name).
const _newAddress = '192.0.2.31';

/// Die Suche im WLAN findet nie etwas (das WLAN lässt sie nicht durch).
class _NoFinder implements RegisterFinder {
  int calls = 0;

  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async {
    calls++;
    return null;
  }
}

Finder _key(String k) => find.byKey(Key(k));

ProviderContainer _c(WidgetTester t) => handheldContainer(t);

Map<String, HandheldDraft> _drafts(WidgetTester t) =>
    _c(t).read(handheldDraftsProvider).drafts.value;

LinkPhase _phase(WidgetTester t) => _c(t).read(clientStateProvider).phase;

int _newAt(WidgetTester t, String place) =>
    _drafts(t)[place]?.cart.lines.fold<int>(0, (s, l) => s + l.quantity) ?? 0;

Future<void> _until(
  WidgetTester t,
  bool Function() check, {
  int steps = 200,
  String what = 'kam nicht',
}) async {
  for (var i = 0; i < steps && !check(); i++) {
    await handheldTick(t);
  }
  expect(check(), isTrue, reason: what);
  await t.pump();
}

void main() {
  testWidgets(
    '"Neu scannen" mit dem Code einer Kassa an anderer Adresse, die Suche '
    'findet nichts: verbunden über die Adresse aus dem Code; "Neu" an Tisch 5 '
    'ist noch da, nichts geht von selbst',
    (t) async {
      final register = await startRegister(t);
      final camera = FakeCamera();
      final finder = _NoFinder();
      final paired = await pairedIdentity(t, register);
      final dialed = <String>[];
      final overrides = [
        ...await memoryOverrides(seeded: false),
        qrScanBuilderProvider.overrideWithValue(camera.build),
        identityStoreProvider.overrideWithValue(paired.ids),
        dialProvider.overrideWithValue((address) async {
          dialed.add(address);
          final (hand, _) = await register.connect(address);
          return hand;
        }),
        registerFinderProvider.overrideWithValue(finder),
        remoteAppVersionProvider.overrideWith((ref) => harnessApp),
      ];
      final prep = ProviderContainer(overrides: overrides);
      await prep
          .read(settingsRepositoryProvider)
          .becomeHandheld(
            registerName: 'YICHI',
            registerAddress: harnessAddress,
            number: paired.number,
          );
      prep.dispose();
      await pumpApp(
        t,
        const KassaApp(),
        overrides: overrides,
        size: const Size(360, 640),
      );
      await t.pump();
      await handheldUntil(t, _key('handheld-pin'));
      await _until(t, () => _phase(t) == LinkPhase.online);
      await t.pumpAndSettle();
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));

      // "Neu" an Tisch 5: eine Portion Teigtaschen.
      await t.tap(_key('hh-table-5'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-cat-snacks'));
      await t.pump();
      await t.ensureVisible(_key('hh-item-teigtaschen'));
      await t.pump();
      await t.tap(_key('hh-item-teigtaschen'), warnIfMissed: false);
      await t.pump();
      await t.tap(_key('handheld-order-back'));
      await t.pumpAndSettle();
      expect(_newAt(t, 'table:5'), 1);
      final runs = register.runner.runs.length;

      // An der Kassa entfernt; die Kassa bekommt danach eine neue Adresse.
      final old = await handheldRun(
        t,
        _c(t).read(identityStoreProvider).read(),
      );
      await handheldRun(t, register.hub.remove(old!.deviceId));
      await handheldUntil(t, find.text(_removed));
      await t.pumpAndSettle();
      register.address = _newAddress;
      final code = await handheldRun(
        t,
        register.hub.startPairing(addresses: [_newAddress], port: handheldPort),
      );

      await t.tap(_key('hh-rescan'));
      await t.pumpAndSettle();
      await handheldUntil(t, _key('fake-camera'));
      camera.read(code.encode());
      await handheldUntil(t, _key('handheld-paired'));
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      await _until(
        t,
        () => _phase(t) == LinkPhase.online,
        what: 'verbunden über die Adresse aus dem Code',
      );
      // Einmal beim Koppeln (der Bildschirm zum Scannen), dann der Client.
      expect(dialed.where((a) => a == _newAddress).length, greaterThan(1));
      await handheldUntil(t, _key('handheld-pin'), steps: 100);
      final now = await handheldRun(
        t,
        _c(t).read(identityStoreProvider).read(),
      );
      expect(now!.deviceId, code.deviceId);
      expect(_newAt(t, 'table:5'), 1);
      expect(_drafts(t)['table:5']!.inDoubt, isFalse);

      await t.pumpAndSettle();
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      expect(
        find.descendant(of: _key('hh-new-5'), matching: find.text('1')),
        findsOneWidget,
      );
      // Nichts ging von selbst an die Kassa.
      for (var i = 0; i < 20; i++) {
        await handheldTick(t);
      }
      expect(register.runner.runs.length, runs);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Neu scannen" im Zweifel: der Zweifel bleibt, der Auftrag geht nicht '
    'noch einmal; die Nachfrage klärt "Tisch 5: bestellt." genau einmal',
    (t) async {
      final register = await startRegister(t);
      final camera = FakeCamera();
      await startLoggedInHandheld(t, register, camera: camera);
      await t.tap(_key('hh-table-5'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-cat-snacks'));
      await t.pump();
      await t.ensureVisible(_key('hh-item-teigtaschen'));
      await t.pump();
      await t.tap(_key('hh-item-teigtaschen'), warnIfMissed: false);
      await t.pump();
      final runs = register.runner.runs.length;
      // Die Runde kommt an, die Antwort nicht; die Kassa ist weg.
      register.runner.afterRun = (_, _) async {
        register.reachable = false;
        final (hand, reg) = register.links.last;
        reg.onSend = (_) => null;
        hand.cut();
      };
      await t.tap(_key('hh-place'));
      await t.pump();
      await _until(
        t,
        () => _drafts(t)['table:5']?.inDoubt == true &&
            _phase(t) != LinkPhase.online,
        what: 'in Zweifel ohne Verbindung',
      );
      expect(register.runner.runs.length, runs + 1);

      // Währenddessen entfernt der Chef das Gerät; es kommt wieder und ist
      // ausgesperrt (noch in Zweifel).
      final old = await handheldRun(
        t,
        _c(t).read(identityStoreProvider).read(),
      );
      await handheldRun(t, register.hub.remove(old!.deviceId));
      register.reachable = true;
      await handheldUntil(t, find.text(_removed), steps: 300);
      await t.pumpAndSettle();
      expect(_drafts(t)['table:5']!.inDoubt, isTrue);

      final code = await newPairing(t, register.hub);
      await t.tap(_key('hh-rescan'));
      await t.pumpAndSettle();
      await handheldUntil(t, _key('fake-camera'));
      camera.read(code.encode());
      await handheldUntil(t, _key('handheld-paired'));
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      await handheldUntil(t, _key('handheld-pin'), steps: 100);
      await _until(t, () => _phase(t) == LinkPhase.online);
      await t.pumpAndSettle();
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, _key('handheld-tables'));
      await handheldUntil(t, find.text(_placed5), steps: 300);
      expect(find.text(_placed5), findsOneWidget);
      expect(_drafts(t).containsKey('table:5'), isFalse);
      for (var i = 0; i < 20; i++) {
        await handheldTick(t);
      }
      expect(register.runner.runs.length, runs + 1);
      final open = await handheldRun(t, register.orders.openForHandhelds());
      final at5 = open
          .where((o) => o.kind == OrderKind.table && o.number == 5)
          .single;
      expect(at5.rounds, hasLength(1));
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );
}
