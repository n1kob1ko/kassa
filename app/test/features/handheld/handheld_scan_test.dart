// Erster Start als Handgerät (Stufe 4b-1, Task 10, Spec 5.1, 5.2): die
// vierte Taste am ersten Bildschirm, Scannen des Codes der Kassa, Verbinden
// mit der echten Zentrale (Leitungen im Speicher) und die Wurzel
// HandheldHome. Die Kamera ist eine Attrappe.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/app_sync_providers.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/device_role.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/handheld/handheld_home.dart';
import 'package:kassa/features/handheld/handheld_scan_screen.dart';
import 'package:kassa/features/handheld/link_status.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/pairing_code.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';
import 'package:kassa/rksv/rksv_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';
import '../../support/remote_harness.dart';

const _hint =
    'Den Code an der Kassa scannen: Einstellungen, Handgeräte, '
    'Handgerät verbinden.';
const _expired =
    'Der Code gilt nicht mehr. An der Kassa einen neuen Code zeigen.';
const _unreachable = 'Die Kassa ist in diesem WLAN nicht erreichbar.';
const _denied = 'Die Kassa darf die Kamera nicht verwenden.';

ProviderContainer _container(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(KassaApp)));

Future<void> _openScan(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('setup-handheld')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('setup-handheld')));
  await t.pumpAndSettle();
  expect(find.byType(HandheldScanScreen), findsOneWidget);
}

/// Alle Texte aller Tabellen der Datenbank des Handgeräts, hintereinander.
Future<String> _allText(ProviderContainer c) async {
  final db = c.read(databaseProvider);
  final tables = await db
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
      .get();
  final out = StringBuffer();
  for (final row in tables) {
    final name = row.read<String>('name');
    for (final r in await db.customSelect('SELECT * FROM "$name"').get()) {
      out.writeln(r.data.values.join('|'));
    }
  }
  return out.toString();
}

Future<int> _count(ProviderContainer c, String table) async {
  final r = await c
      .read(databaseProvider)
      .customSelect('SELECT COUNT(*) AS n FROM $table')
      .getSingle();
  return r.read<int>('n');
}

/// Ein Code der Kassa mit anderen Adressen.
PairingCode _withAddresses(PairingCode code, List<String> addresses) =>
    PairingCode(
      addresses: addresses,
      port: code.port,
      deviceId: code.deviceId,
      key: code.key,
      number: code.number,
      businessName: code.businessName,
      appVersion: code.appVersion,
    );

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  testWidgets(
    'der erste Bildschirm hat die Taste setup-handheld; die drei alten Wege '
    'gehen wie bisher',
    (t) async {
      final register = await startRegister(t);
      await startHandheldApp(
        t,
        register,
        camera: FakeCamera(),
        ids: MemoryIdentityStore(),
        size: const Size(1280, 800),
      );
      await t.pumpAndSettle();
      expect(find.text('Kassa einrichten'), findsOneWidget);
      for (final key in [
        'setup-pair',
        'setup-file',
        'setup-demo',
        'setup-handheld',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      expect(find.text('Als Handgerät verbinden'), findsOneWidget);
      // Die Taste öffnet das Scannen, "Zurück" führt zurück.
      await _openScan(t);
      await t.tap(find.byKey(const Key('handheld-scan-back')));
      await t.pumpAndSettle();
      expect(find.text('Kassa einrichten'), findsOneWidget);
      // Die alten Wege: Beispieldaten führen zur Chef-PIN.
      await t.tap(find.text('Mit Beispieldaten starten'));
      await t.pumpAndSettle();
      expect(find.text('Chef-PIN festlegen'), findsOneWidget);
      expect(
        await _container(t).read(settingsRepositoryProvider).deviceRole(),
        DeviceRole.register,
      );
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  for (final scale in [1.0, 1.3]) {
    testWidgets(
      '360 x 640 hochkant, Schrift $scale: kein Überlauf, jede der vier '
      'Tasten ist erreichbar (rollen)',
      (t) async {
        final register = await startRegister(t);
        await startHandheldApp(
          t,
          register,
          camera: FakeCamera(),
          ids: MemoryIdentityStore(),
          textScale: scale,
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        for (final key in [
          'setup-pair',
          'setup-file',
          'setup-demo',
          'setup-handheld',
        ]) {
          final f = find.byKey(Key(key));
          await t.ensureVisible(f);
          await t.pumpAndSettle();
          expect(f.hitTestable(), findsOneWidget, reason: key);
          final box = t.getRect(f);
          expect(box.left, greaterThanOrEqualTo(0), reason: key);
          expect(box.right, lessThanOrEqualTo(360), reason: key);
          expect(box.height, greaterThanOrEqualTo(48), reason: key);
        }
        expect(t.takeException(), isNull);
        // Auch das Scannen passt.
        await _openScan(t);
        expect(find.text(_hint), findsOneWidget);
        expect(t.takeException(), isNull);
        await endHandheldApp(t, register);
      },
    );
  }

  testWidgets(
    'scannen eines gültigen Codes: "Verbunden mit YICHI. Dieses Gerät ist '
    'Handgerät 2.", die Rolle ist Handgerät, der Schlüssel liegt im '
    'geschützten Speicher und nicht in der Datenbank, danach steht '
    'handheld-pin',
    (t) async {
      final register = await startRegister(t);
      final hub = register.ensureHub();
      // Handgerät 1 wartet an der Kassa noch; dieses Gerät wird Nummer 2.
      await newPairing(t, hub);
      final code = await newPairing(t, hub);
      expect(code.number, 2);
      final camera = FakeCamera();
      final ids = MemoryIdentityStore();
      await startHandheldApp(t, register, camera: camera, ids: ids);
      await t.pumpAndSettle();
      await _openScan(t);
      expect(find.text(_hint), findsOneWidget);
      expect(find.byKey(const Key('fake-camera')), findsOneWidget);

      camera.read(code.encode());
      await handheldUntil(t, find.byKey(const Key('handheld-paired')));
      expect(
        find.text('Verbunden mit YICHI. Dieses Gerät ist Handgerät 2.'),
        findsOneWidget,
      );
      final c = _container(t);
      expect(
        await c.read(settingsRepositoryProvider).deviceRole(),
        DeviceRole.handheld,
      );
      final link = await c.read(settingsRepositoryProvider).handheldLink();
      expect(link?.name, 'YICHI');
      expect(link?.address, harnessAddress);
      expect(link?.number, 2);

      // Kennung, Schlüssel und Installation im geschützten Speicher.
      final identity = await ids.read();
      expect(identity, isNotNull);
      expect(identity!.deviceId, code.deviceId);
      expect(identity.key, code.key);
      expect(identity.installId, matches(RegExp(r'^[0-9a-f]{32}$')));
      // Der Schlüssel steht in keiner Form in der Datenbank.
      final all = await _allText(c);
      for (final form in [
        base64.encode(code.key),
        base64Url.encode(code.key).replaceAll('=', ''),
        _hex(code.key),
        code.encode(),
      ]) {
        expect(all.contains(form), isFalse);
      }

      // Drei Sekunden "Verbunden mit …", dann HandheldHome.
      await t.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('handheld-paired')), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1100));
      await t.pumpAndSettle();
      expect(find.byType(HandheldScanScreen), findsNothing);
      expect(find.byType(HandheldHome), findsOneWidget);
      await handheldUntil(t, find.byKey(const Key('handheld-pin')));
      expect(
        find.descendant(
          of: find.byType(LinkStatus),
          matching: find.text('Verbunden mit YICHI'),
        ),
        findsOneWidget,
      );
      expect(find.text('Kassa einrichten'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'ein fremder QR-Code ändert nichts; ein abgelaufener Code zeigt "Der Code '
    'gilt nicht mehr …" und scan-again; keine Adresse erreichbar zeigt "… '
    'nicht erreichbar."; andere Version nennt die Version',
    (t) async {
      final register = await startRegister(t);
      final hub = register.ensureHub();
      final camera = FakeCamera();
      var version = harnessApp;
      Completer<void>? gate;
      await startHandheldApp(
        t,
        register,
        camera: camera,
        ids: MemoryIdentityStore(),
        version: () => version,
        dialGate: () => gate ?? (Completer<void>()..complete()),
      );
      await t.pumpAndSettle();
      await _openScan(t);
      final c = _container(t);

      // Fremde Codes: nichts geschieht, niemand klopft an.
      for (final text in [
        'https://example.com/menu',
        'KASSAHG1.',
        'KASSAHG1.bm90IGpzb24',
        '',
      ]) {
        camera.read(text);
        await t.pump(const Duration(milliseconds: 200));
        expect(find.text(_hint), findsOneWidget);
        expect(find.text('Verbinde …'), findsNothing);
      }
      expect(register.dials, 0);

      // Während "Verbinde …" nimmt das Scannen keinen weiteren Code an.
      gate = Completer<void>();
      final unreachable = _withAddresses(
        await newPairing(t, hub),
        ['192.0.2.41', '192.0.2.42'],
      );
      camera.read(unreachable.encode());
      await t.pump();
      expect(find.text('Verbinde …'), findsOneWidget);
      camera.read(unreachable.encode());
      camera.read(
        _withAddresses(unreachable, ['192.0.2.43']).encode(),
      );
      gate.complete();
      gate = null;
      await handheldUntil(t, find.text(_unreachable));
      // Zwei Adressen, jede einmal; der zweite und dritte Code zählten nicht.
      expect(register.dials, 2);
      expect(find.byKey(const Key('scan-again')), findsOneWidget);
      expect(find.text('Noch einmal scannen'), findsOneWidget);
      expect(
        await c.read(settingsRepositoryProvider).deviceRole(),
        DeviceRole.register,
      );
      await t.tap(find.byKey(const Key('scan-again')));
      await t.pumpAndSettle();
      expect(find.text(_hint), findsOneWidget);

      // Abgelaufen: die Kassa schließt ohne Antwort.
      final old = await newPairing(t, hub);
      register.clock.value = register.clock.value.add(
        pairingValid + const Duration(seconds: 1),
      );
      camera.read(old.encode());
      await handheldUntil(t, find.text(_expired));
      expect(find.byKey(const Key('scan-again')), findsOneWidget);
      await t.tap(find.byKey(const Key('scan-again')));
      await t.pumpAndSettle();

      // Andere Version: der Satz nennt die Version der Kassa.
      version = '1.16.0';
      c.invalidate(remoteAppVersionProvider);
      final fresh = await newPairing(t, hub);
      camera.read(fresh.encode());
      await handheldUntil(
        t,
        find.text('Dieses Handgerät braucht Version $harnessApp.'),
      );
      expect(find.byKey(const Key('scan-again')), findsOneWidget);
      expect(
        await c.read(settingsRepositoryProvider).deviceRole(),
        DeviceRole.register,
      );
      expect(await c.read(identityStoreProvider).read(), isNull);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'die zweite Adresse des Codes nimmt an: verbunden, und diese Adresse ist '
    'gemerkt',
    (t) async {
      final register = await startRegister(t);
      final code = _withAddresses(
        await newPairing(t, register.ensureHub()),
        ['192.0.2.41', harnessAddress],
      );
      final camera = FakeCamera();
      await startHandheldApp(t, register, camera: camera, ids: MemoryIdentityStore());
      await t.pumpAndSettle();
      await _openScan(t);
      camera.read(code.encode());
      await handheldUntil(t, find.byKey(const Key('handheld-paired')));
      expect(
        find.text('Verbunden mit YICHI. Dieses Gerät ist Handgerät 1.'),
        findsOneWidget,
      );
      final link = await _container(
        t,
      ).read(settingsRepositoryProvider).handheldLink();
      expect(link?.address, harnessAddress);
      await t.pump(const Duration(seconds: 3));
      await handheldUntil(t, find.byKey(const Key('handheld-pin')));
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Kamera nicht erlaubt: der Satz und "Noch einmal"; "Zurück" geht zum '
    'ersten Bildschirm, die Rolle bleibt Kassa',
    (t) async {
      final register = await startRegister(t);
      final camera = FakeCamera();
      await startHandheldApp(t, register, camera: camera, ids: MemoryIdentityStore());
      await t.pumpAndSettle();
      await _openScan(t);
      final before = camera.builds;
      camera.deny();
      await t.pumpAndSettle();
      expect(find.text(_denied), findsOneWidget);
      expect(find.byKey(const Key('fake-camera')), findsNothing);
      expect(find.text('Noch einmal'), findsOneWidget);
      await t.tap(find.byKey(const Key('camera-retry')));
      await t.pumpAndSettle();
      expect(find.text(_denied), findsNothing);
      expect(find.byKey(const Key('fake-camera')), findsOneWidget);
      expect(camera.builds, greaterThan(before));
      camera.deny();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('handheld-scan-back')));
      await t.pumpAndSettle();
      expect(find.byType(HandheldScanScreen), findsNothing);
      expect(find.text('Kassa einrichten'), findsOneWidget);
      expect(
        await _container(t).read(settingsRepositoryProvider).deviceRole(),
        DeviceRole.register,
      );
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  /// Ein Gerät, das schon Handgerät 1 von YICHI ist.
  Future<MemoryIdentityStore> pairedBefore(
    WidgetTester t,
    RegisterUnderTest register,
  ) async {
    final code = await newPairing(t, register.ensureHub());
    final ids = MemoryIdentityStore();
    await ids.write(
      DeviceIdentity(
        deviceId: code.deviceId,
        key: code.key,
        installId: 'a1' * 16,
      ),
    );
    return ids;
  }

  Future<void> becomeHandheld(ProviderContainer c) => c
      .read(settingsRepositoryProvider)
      .becomeHandheld(
        registerName: 'YICHI',
        registerAddress: harnessAddress,
        number: 1,
      );

  testWidgets(
    'Neustart als Handgerät: HandheldHome steht ohne den ersten Bildschirm, '
    'LinkStatus zeigt erst "Verbinde …", dann "Verbunden mit YICHI"',
    (t) async {
      final register = await startRegister(t);
      final ids = await pairedBefore(t, register);
      var gate = Completer<void>();
      await startHandheldApp(
        t,
        register,
        camera: FakeCamera(),
        ids: ids,
        dialGate: () => gate,
        prepare: becomeHandheld,
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(HandheldHome), findsOneWidget);
      expect(find.text('Kassa einrichten'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(LinkStatus),
          matching: find.text('Verbinde …'),
        ),
        findsOneWidget,
      );
      gate.complete();
      gate = Completer<void>()..complete();
      await handheldUntil(
        t,
        find.descendant(
          of: find.byType(LinkStatus),
          matching: find.text('Verbunden mit YICHI'),
        ),
      );
      expect(find.byKey(const Key('handheld-pin')), findsOneWidget);
      expect(find.text('Kassa einrichten'), findsNothing);
      // Bricht die Verbindung ab: "Keine Verbindung zur Kassa".
      register.reachable = false;
      register.halt();
      await handheldUntil(
        t,
        find.descendant(
          of: find.byType(LinkStatus),
          matching: find.text('Keine Verbindung zur Kassa'),
        ),
      );
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('eine Kassa (Rolle register) sieht nach dem Start nie '
      'HandheldHome', (t) async {
    // Eingerichtete Kassa mit Speisekarte und Chef.
    await pumpApp(
      t,
      const KassaApp(),
      overrides: await memoryOverrides(seeded: true),
    );
    for (var i = 0; i < 20; i++) {
      expect(find.byType(HandheldHome), findsNothing);
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
    expect(find.byType(HandheldHome), findsNothing);
    expect(find.text('PIN eingeben'), findsOneWidget);
    final c = _container(t);
    // Kein Client, kein Sucher, kein Zeitgeber des Handgeräts.
    expect(c.read(handheldClientProvider.exists), isFalse);
    expect(c.read(registerFinderProvider.exists), isFalse);
    expect(c.read(handheldDraftsProvider.exists), isFalse);
    expect(c.read(clientStateProvider.exists), isFalse);
  });

  testWidgets('eine frische Kassa sieht nach dem Start nie HandheldHome', (
    t,
  ) async {
    await pumpApp(
      t,
      const KassaApp(),
      overrides: await memoryOverrides(seeded: false),
    );
    for (var i = 0; i < 20; i++) {
      expect(find.byType(HandheldHome), findsNothing);
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
    expect(find.text('Kassa einrichten'), findsOneWidget);
    expect(_container(t).read(handheldClientProvider.exists), isFalse);
  });

  testWidgets(
    'ein Handgerät startet keinen Abgleich mit dem Server, keine Signatur '
    'und keine Zentrale, und es schreibt keine Bestellung, keinen Bon und '
    'keinen Tag in seine Datenbank',
    (t) async {
      final register = await startRegister(t);
      final ids = await pairedBefore(t, register);
      await startHandheldApp(
        t,
        register,
        camera: FakeCamera(),
        ids: ids,
        prepare: becomeHandheld,
      );
      await handheldUntil(t, find.byKey(const Key('handheld-pin')));
      await t.pump(const Duration(seconds: 3));
      final c = _container(t);
      expect(c.read(syncServiceProvider.exists), isFalse);
      expect(c.read(rksvServiceProvider.exists), isFalse);
      expect(c.read(rksvJournalProvider.exists), isFalse);
      expect(c.read(handheldRepositoryProvider.exists), isFalse);
      for (final table in [
        'orders',
        'receipts',
        'business_days',
        'handhelds',
        'handheld_commands',
        'kitchen_slips',
        'rksv_entries',
      ]) {
        expect(await _count(c, table), 0, reason: table);
      }
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  test('adopt übernimmt die Person der Kassa; null meldet ab', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    const anna = Staff(id: 'a', name: 'Anna', role: StaffRole.staff);
    c.read(sessionProvider.notifier).adopt(anna);
    expect(c.read(sessionProvider), anna);
    c.read(sessionProvider.notifier).adopt(null);
    expect(c.read(sessionProvider), isNull);
  });
}
