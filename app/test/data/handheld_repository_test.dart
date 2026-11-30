import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/device_role.dart';

/// Eine Kennung aus 32 Hex-Zeichen, aus [n].
String hid(int n) => n.toRadixString(16).padLeft(32, '0');

void main() {
  late KassaDatabase db;
  late FixedClock clock;
  late HandheldRepository repo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = KassaDatabase(NativeDatabase.memory());
    clock = FixedClock(DateTime(2026, 11, 30, 18));
    repo = HandheldRepository(db, clock);
  });
  tearDown(() => db.close());

  void later(Duration d) => clock.value = clock.value.add(d);
  DateTime inMinutes(int m) => clock.value.add(Duration(minutes: m));

  group('Rolle des Geräts', () {
    test('DeviceRole.fromWire: unbekannt und null sind register', () {
      expect(DeviceRole.fromWire('register'), DeviceRole.register);
      expect(DeviceRole.fromWire('handheld'), DeviceRole.handheld);
      expect(DeviceRole.fromWire(null), DeviceRole.register);
      expect(DeviceRole.fromWire(''), DeviceRole.register);
      expect(DeviceRole.fromWire('Handheld'), DeviceRole.register);
      expect(DeviceRole.fromWire('kassa'), DeviceRole.register);
      expect(DeviceRole.register.wire, 'register');
      expect(DeviceRole.handheld.wire, 'handheld');
    });

    test('becomeHandheld setzt Rolle, Name, Adresse, Nummer; watchDeviceRole '
        'meldet es; handheldLink liest es', () async {
      final settings = SettingsRepository(db);
      expect(await settings.deviceRole(), DeviceRole.register);
      expect(await settings.handheldLink(), isNull);
      final seen = <DeviceRole>[];
      final sub = settings.watchDeviceRole().listen(seen.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(seen, [DeviceRole.register]);

      await settings.becomeHandheld(
        registerName: 'Kassa 1',
        registerAddress: '192.0.2.10',
        number: 3,
      );
      await pumpEventQueue();
      expect(seen, [DeviceRole.register, DeviceRole.handheld]);
      expect(await settings.deviceRole(), DeviceRole.handheld);
      expect(await settings.handheldLink(), (
        name: 'Kassa 1',
        address: '192.0.2.10',
        number: 3,
      ));

      // Eine neue Adresse; Name und Nummer bleiben.
      await settings.setRegisterAddress('192.0.2.11');
      expect(await settings.handheldLink(), (
        name: 'Kassa 1',
        address: '192.0.2.11',
        number: 3,
      ));

      // Speichern der Einstellungen lässt die Rolle stehen.
      await settings.save(
        (await settings.current()).copyWith(tableCount: 20),
      );
      await pumpEventQueue();
      expect(await settings.deviceRole(), DeviceRole.handheld);
      expect((await settings.handheldLink())!.number, 3);
      expect(seen, [DeviceRole.register, DeviceRole.handheld]);
      expect(
        (await db
                .customSelect(
                  'SELECT device_role, register_name, register_address, '
                  'handheld_number FROM settings',
                )
                .getSingle())
            .data,
        {
          'device_role': 'handheld',
          'register_name': 'Kassa 1',
          'register_address': '192.0.2.11',
          'handheld_number': 3,
        },
      );
    });

    test('eine unbekannte Rolle in der Datenbank liest sich als '
        'register', () async {
      final settings = SettingsRepository(db);
      await settings.becomeHandheld(
        registerName: 'Kassa 1',
        registerAddress: '192.0.2.10',
        number: 1,
      );
      await db.customStatement("UPDATE settings SET device_role = 'xyz'");
      expect(await settings.deviceRole(), DeviceRole.register);
      expect(await settings.handheldLink(), isNull);
    });
  });

  test('createPending zählt 1, 2, 3; nach purge einer entfernten 2 ist die '
      'nächste wieder 2', () async {
    final a = await repo.createPending(id: hid(1), expiresAt: inMinutes(5));
    final b = await repo.createPending(id: hid(2), expiresAt: inMinutes(5));
    final c = await repo.createPending(id: hid(3), expiresAt: inMinutes(5));
    expect([a.number, b.number, c.number], [1, 2, 3]);
    expect(a.id, hid(1));
    expect(a.createdAt, clock.value);
    expect(a.expiresAt, inMinutes(5));
    expect(a.installId, isNull);
    expect(a.isPaired, isFalse);
    expect(a.connectedSince, isNull);
    expect(a.lastSeenAt, isNull);
    expect(a.removedAt, isNull);
    expect((await repo.find(hid(2)))!.number, 2);
    expect(await repo.find(hid(9)), isNull);

    // Entfernt zählt noch: die nächste ist 4.
    expect(await repo.bind(hid(2), installId: 'install-b'), isTrue);
    await repo.remove(hid(2));
    expect(
      (await repo.createPending(id: hid(4), expiresAt: inMinutes(60))).number,
      4,
    );
    // Nach einer Minute und purge ist die 2 frei, die abgelaufenen 1 und 3
    // auch.
    later(const Duration(minutes: 1, seconds: 1));
    expect((await repo.purge())..sort(), [hid(2)]);
    expect(
      (await repo.createPending(id: hid(5), expiresAt: inMinutes(60))).number,
      2,
    );
    later(const Duration(minutes: 5));
    expect((await repo.purge())..sort(), [hid(1), hid(3)]);
    expect(
      (await repo.createPending(id: hid(6), expiresAt: inMinutes(5))).number,
      1,
    );
  });

  test('bind: erste Installation bindet und setzt connected_since; dieselbe '
      'noch einmal true; eine andere false; abgelaufen false; entfernt '
      'false', () async {
    await repo.createPending(id: hid(1), expiresAt: inMinutes(5));
    later(const Duration(minutes: 1));
    final boundAt = clock.value;
    expect(await repo.bind(hid(1), installId: 'install-a'), isTrue);
    var h = (await repo.find(hid(1)))!;
    expect(h.installId, 'install-a');
    expect(h.connectedSince, boundAt);
    expect(h.isPaired, isTrue);

    // Dieselbe Installation noch einmal, auch nach dem Ablauf: true, nichts
    // ändert sich.
    later(const Duration(minutes: 10));
    expect(await repo.bind(hid(1), installId: 'install-a'), isTrue);
    final again = (await repo.find(hid(1)))!;
    expect(
      (again.installId, again.connectedSince, again.lastSeenAt, again.number),
      (h.installId, h.connectedSince, h.lastSeenAt, h.number),
    );

    // Eine andere Installation: false, nichts ändert sich.
    expect(await repo.bind(hid(1), installId: 'install-b'), isFalse);
    h = (await repo.find(hid(1)))!;
    expect((h.installId, h.connectedSince), ('install-a', boundAt));

    // Fehlt: false.
    expect(await repo.bind(hid(7), installId: 'install-a'), isFalse);

    // Abgelaufen: false, und nichts ist gebunden.
    await repo.createPending(id: hid(2), expiresAt: inMinutes(5));
    later(const Duration(minutes: 5));
    expect(await repo.bind(hid(2), installId: 'install-c'), isFalse);
    expect((await repo.find(hid(2)))!.installId, isNull);
    expect((await repo.find(hid(2)))!.isPaired, isFalse);

    // Entfernt: false, auch mit derselben Installation.
    await repo.createPending(id: hid(3), expiresAt: inMinutes(5));
    await repo.remove(hid(3));
    expect(await repo.bind(hid(3), installId: 'install-d'), isFalse);
    expect((await repo.find(hid(3)))!.installId, isNull);
    await repo.remove(hid(1));
    expect(await repo.bind(hid(1), installId: 'install-a'), isFalse);
  });

  test('touch setzt zuletzt gesehen; watchPaired und watchLiveCount', () async {
    final paired = <List<int>>[];
    final live = <int>[];
    final s1 = repo.watchPaired().listen(
      (l) => paired.add([for (final h in l) h.number]),
    );
    final s2 = repo.watchLiveCount().listen(live.add);
    addTearDown(s1.cancel);
    addTearDown(s2.cancel);
    await pumpEventQueue();
    expect(paired.last, isEmpty);
    expect(live.last, 0);

    await repo.createPending(id: hid(1), expiresAt: inMinutes(5));
    await repo.createPending(id: hid(2), expiresAt: inMinutes(5));
    await repo.createPending(id: hid(3), expiresAt: inMinutes(1));
    await pumpEventQueue();
    expect(paired.last, isEmpty);
    expect(live.last, 3);

    await repo.bind(hid(2), installId: 'b');
    await repo.bind(hid(1), installId: 'a');
    await pumpEventQueue();
    expect(paired.last, [1, 2]);

    later(const Duration(minutes: 2));
    await repo.touch(hid(2));
    expect((await repo.find(hid(2)))!.lastSeenAt, clock.value);
    await pumpEventQueue();
    // Die 3 ist abgelaufen.
    expect(live.last, 2);

    await repo.remove(hid(1));
    await pumpEventQueue();
    expect(paired.last, [2]);
    expect(live.last, 1);
  });

  test('watchLiveCount meldet den Ablauf einer Frist von selbst, ohne '
      'Änderung an der Tabelle: 1, dann 0; der Zeitgeber endet ohne '
      'Zuhörer', () {
    fakeAsync((async) {
      final live = <int>[];
      final deadline = inMinutes(5);
      final ready = repo.createPending(id: hid(1), expiresAt: deadline);
      async.flushMicrotasks();
      async.elapse(Duration.zero);
      expect(ready, completes);
      final sub = repo.watchLiveCount().listen(live.add);
      async.elapse(const Duration(seconds: 1));
      expect(live, [1]);

      // Kurz vor dem Ablauf: noch 1.
      clock.value = clock.value.add(const Duration(minutes: 4, seconds: 58));
      async.elapse(const Duration(minutes: 4, seconds: 58));
      expect(live, [1]);

      // Die Frist ist um; die Tabelle ändert sich nicht.
      clock.value = clock.value.add(const Duration(seconds: 2));
      async.elapse(const Duration(seconds: 2));
      expect(clock.value.isBefore(deadline), isFalse);
      expect(live, [1, 0]);

      unawaited(sub.cancel());
      async.elapse(const Duration(seconds: 1));
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('remove und restore; purge löscht entfernte erst nach einer Minute '
      'und abgelaufene wartende sofort', () async {
    await repo.createPending(id: hid(1), expiresAt: inMinutes(60));
    await repo.bind(hid(1), installId: 'a');
    await repo.createPending(id: hid(2), expiresAt: inMinutes(1));

    final removedAt = clock.value;
    await repo.remove(hid(1));
    expect((await repo.find(hid(1)))!.removedAt, removedAt);
    await repo.restore(hid(1));
    final restored = (await repo.find(hid(1)))!;
    expect(restored.removedAt, isNull);
    expect((restored.installId, restored.isPaired), ('a', true));

    await repo.remove(hid(1));
    expect(await repo.purge(), isEmpty);
    later(const Duration(minutes: 1));
    // Die 2 ist jetzt abgelaufen; die 1 ist genau eine Minute entfernt.
    expect(await repo.purge(), [hid(2)]);
    expect(await repo.find(hid(2)), isNull);
    expect(await repo.find(hid(1)), isNotNull);
    later(const Duration(seconds: 1));
    expect(await repo.purge(), [hid(1)]);
    expect(await repo.find(hid(1)), isNull);

    // Gekoppelte, nicht entfernte bleiben, auch nach dem Ablauf.
    await repo.createPending(id: hid(3), expiresAt: inMinutes(1));
    await repo.bind(hid(3), installId: 'c');
    later(const Duration(hours: 1));
    expect(await repo.purge(), isEmpty);
    expect(await repo.find(hid(3)), isNotNull);
  });

  test('saveAnswer und answerOf; dieselbe Nummer ein zweites Mal wirft; '
      'pruneCommands löscht nur Ältere', () async {
    expect(await repo.answerOf('auftrag-1'), isNull);
    await repo.saveAnswer(
      commandId: 'auftrag-1',
      handheldId: hid(1),
      staffId: 'anna',
      kind: 'order',
      answerJson: '{"ok":true}',
    );
    expect(await repo.answerOf('auftrag-1'), '{"ok":true}');
    await expectLater(
      repo.saveAnswer(
        commandId: 'auftrag-1',
        handheldId: hid(1),
        staffId: 'anna',
        kind: 'order',
        answerJson: '{"ok":false}',
      ),
      throwsA(anything),
    );
    expect(await repo.answerOf('auftrag-1'), '{"ok":true}');

    final cut = clock.value.add(const Duration(hours: 1));
    later(const Duration(hours: 1));
    await repo.saveAnswer(
      commandId: 'auftrag-2',
      handheldId: hid(1),
      staffId: 'chef',
      kind: 'callCourse',
      answerJson: '{}',
    );
    later(const Duration(hours: 1));
    await repo.saveAnswer(
      commandId: 'auftrag-3',
      handheldId: hid(2),
      staffId: 'anna',
      kind: 'order',
      answerJson: '{}',
    );
    // Nur der vor [cut]; der genau zu [cut] bleibt.
    expect(await repo.pruneCommands(before: cut), 1);
    expect(await repo.answerOf('auftrag-1'), isNull);
    expect(await repo.answerOf('auftrag-2'), '{}');
    expect(await repo.answerOf('auftrag-3'), '{}');
    expect(await repo.pruneCommands(before: cut), 0);
    expect(
      (await db
              .customSelect(
                'SELECT id, handheld_id, staff_id, kind FROM '
                'handheld_commands ORDER BY id',
              )
              .get())
          .map((r) => r.data),
      [
        {
          'id': 'auftrag-2',
          'handheld_id': hid(1),
          'staff_id': 'chef',
          'kind': 'callCourse',
        },
        {
          'id': 'auftrag-3',
          'handheld_id': hid(2),
          'staff_id': 'anna',
          'kind': 'order',
        },
      ],
    );
  });
}
