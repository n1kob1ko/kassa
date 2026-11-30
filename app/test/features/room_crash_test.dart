// Stufe 3b, Task 13 (Spec 7 "Räume", "Plan"): Neustart und Absturz.
//
// - Neustart: Räume, Plan und der Stand von "Anordnen" (jede Änderung ist
//   sofort gespeichert) sind danach da; der gewählte Raum ist wieder der
//   erste.
// - Absturz zwischen zwei Schritten beim Anordnen: jeder Schritt `placeTable`
//   ist eine Transaktion auf der Zeile der Einstellungen. Das Schließen der
//   Datenbank zwischen zwei Aufrufen und ein Schreiben, das scheitert (ein
//   Trigger nur für diesen Test, `TEMP TRIGGER`), lassen einen lesbaren Plan
//   zurück: jeder Tisch einmal im Plan oder darunter, kein Feld doppelt.

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/room_settings.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/room.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart';
import '../support/rooms.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Der gespeicherte Stand der Räume.
Future<List<Room>> _saved(WidgetTester t) async =>
    (await containerOf(t).read(settingsRepositoryProvider).current()).rooms;

/// Jeder Tisch jedes Raums ist genau einmal im Plan oder darunter, kein Feld
/// ist doppelt belegt, alle Felder liegen im Raster.
void _expectReadable(List<Room> rooms, {String reason = ''}) {
  expect(rooms, isNotEmpty, reason: reason);
  for (final r in rooms) {
    final unplaced = r.unplaced.toSet();
    for (final n in r.tables) {
      expect(
        r.plan.containsKey(n) != unplaced.contains(n),
        isTrue,
        reason: '$reason: Tisch $n in ${r.key}',
      );
    }
    final cells = <(int, int)>{};
    for (final e in r.plan.entries) {
      expect(r.contains(e.key), isTrue, reason: '$reason: ${e.key}');
      expect(e.value.insideGrid, isTrue, reason: '$reason: ${e.key}');
      for (final c in e.value.cells) {
        expect(cells.add(c), isTrue, reason: '$reason: Feld $c doppelt');
      }
    }
  }
}

void main() {
  testWidgets('Neustart: Räume, Plan und jede Änderung beim Anordnen sind '
      'da; gewählt ist wieder der erste Raum; "Anordnen" ist zu', (t) async {
    await pumpChefRooms(t);
    // Im Gastgarten anordnen: zwei Tische, dann der Neustart mitten im
    // Anordnen (ohne "Fertig").
    await _tap(t, 'room-tab-gastgarten');
    await _tap(t, 'plan-arrange');
    await _tap(t, 'plan-rest-20');
    await _tap(t, 'plan-cell-3-2');
    await _tap(t, 'plan-rest-21');
    await _tap(t, 'plan-cell-5-2');
    await _tap(t, 'plan-shape-wide');
    expect(_key('plan-arrange-view'), findsOneWidget);
    final expected = [
      beispielRooms()[0],
      beispielRooms()[1].copyWith(
        plan: const {
          20: TablePlace(x: 3, y: 2),
          21: TablePlace(x: 5, y: 2, shape: TableShape.wide),
        },
      ),
    ];
    expect(await _saved(t), expected);

    await pumpKassa(t, sameDatabase: true, pin: '4711');
    expect(_key('tables-screen'), findsOneWidget);
    expect(await _saved(t), expected);
    // Der erste Raum ist gewählt, und "Anordnen" ist zu.
    expect(containerOf(t).read(selectedRoomProvider), isNull);
    expect(_key('plan-arrange-view'), findsNothing);
    expect(_key('room-tabs'), findsOneWidget);
    expect(_key('floor-plan'), findsOneWidget);
    expect(_key('plan-table-3'), findsOneWidget);
    expect(_key('plan-table-20'), findsNothing);
    // Der Plan des Gastgartens steht da, wie er war.
    await _tap(t, 'room-tab-gastgarten');
    expect(_key('plan-table-20'), findsOneWidget);
    expect(_key('plan-table-21'), findsOneWidget);
    expect(_key('plan-rest-22'), findsOneWidget);
    expect(t.getSize(_key('plan-table-21')).width,
        greaterThan(t.getSize(_key('plan-table-20')).width * 1.9));
    expect(t.takeException(), isNull);
  });

  group('Absturz zwischen zwei Schritten beim Anordnen', () {
    late Directory dir;
    late File file;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      dir = Directory.systemTemp.createTempSync('kassa_room_crash');
      file = File('${dir.path}/kassa.sqlite');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<KassaDatabase> open() async => KassaDatabase(NativeDatabase(file));

    Future<String> raw(KassaDatabase db) async => (await db
            .customSelect('SELECT rooms FROM settings')
            .getSingle())
        .read<String>('rooms');

    test('die Datenbank geht zwischen zwei placeTable zu: nach dem Öffnen '
        'steht der Plan nach dem ersten Schritt da und ist lesbar', () async {
      var db = await open();
      var repo = SettingsRepository(db);
      await saveRooms(repo, beispielRoomsOhnePlan());
      expect(
        await repo.placeTable('gastgarten', 20, const TablePlace(x: 0, y: 0)),
        isTrue,
      );
      expect(
        await repo.placeTable('gastgarten', 21, const TablePlace(x: 1, y: 0)),
        isTrue,
      );
      // Absturz vor dem dritten Schritt.
      await db.close();

      db = await open();
      repo = SettingsRepository(db);
      var rooms = (await repo.current()).rooms;
      _expectReadable(rooms, reason: 'nach dem Neustart');
      expect(rooms[1].plan, {
        20: const TablePlace(x: 0, y: 0),
        21: const TablePlace(x: 1, y: 0),
      });
      expect(rooms[1].unplaced, [for (var n = 22; n <= 27; n++) n]);
      // Es geht weiter: der dritte Schritt und "Aus dem Plan nehmen".
      expect(
        await repo.placeTable('gastgarten', 22, const TablePlace(x: 2, y: 0)),
        isTrue,
      );
      expect(
        await repo.placeTable('gastgarten', 20, null),
        isTrue,
      );
      await db.close();

      db = await open();
      rooms = (await SettingsRepository(db).current()).rooms;
      _expectReadable(rooms, reason: 'nach dem zweiten Neustart');
      expect(rooms[1].plan.keys.toSet(), {21, 22});
      expect(rooms[0], beispielRoomsOhnePlan()[0]);
      await db.close();
    });

    test('ein Schreiben scheitert zwischen zwei Schritten: nichts ist halb '
        'geschrieben; nach dem Öffnen ist der Plan der des ersten Schritts',
        () async {
      var db = await open();
      var repo = SettingsRepository(db);
      await saveRooms(repo, beispielRoomsOhnePlan());
      expect(
        await repo.placeTable('gastgarten', 20, const TablePlace(x: 0, y: 0)),
        isTrue,
      );
      final before = await raw(db);
      for (final on in ['INSERT', 'UPDATE']) {
        await db.customStatement(
          'CREATE TEMP TRIGGER absturz_$on BEFORE $on ON settings BEGIN '
          "SELECT RAISE(ABORT, 'Absturz'); END",
        );
      }
      await expectLater(
        repo.placeTable('gastgarten', 21, const TablePlace(x: 1, y: 0)),
        throwsA(anything),
      );
      await expectLater(repo.placeTable('lokal', 1, null), throwsA(anything));
      expect(await raw(db), before);
      await db.close();

      db = await open();
      repo = SettingsRepository(db);
      expect(await raw(db), before);
      final rooms = (await repo.current()).rooms;
      _expectReadable(rooms, reason: 'nach dem Absturz');
      expect(rooms[1].plan, {20: const TablePlace(x: 0, y: 0)});
      // Und der Schritt, der scheiterte, geht jetzt.
      expect(
        await repo.placeTable('gastgarten', 21, const TablePlace(x: 1, y: 0)),
        isTrue,
      );
      _expectReadable((await repo.current()).rooms);
      await db.close();
    });

    test('ein abgerissener Text in der Spalte der Räume wirft beim Lesen nie: '
        'jeder Anfang des Textes ergibt eine lesbare Liste', () async {
      final text = encodeRooms([
        for (final r in beispielRooms()) r,
      ]);
      expect(decodeRooms(text), beispielRooms());
      final db = await open();
      final repo = SettingsRepository(db);
      await saveRooms(repo, beispielRooms());
      for (var n = 0; n < text.length; n++) {
        final part = text.substring(0, n);
        final rooms = decodeRooms(part);
        for (final r in rooms) {
          _expectReadable([r], reason: 'Anfang mit $n Zeichen');
        }
        await db.customStatement('UPDATE settings SET rooms = ?', [part]);
        final s = await repo.current();
        expect(s.rooms, rooms, reason: 'Anfang mit $n Zeichen');
        expect(s.tableLayout.tables, isNotEmpty);
      }
      await db.close();
    });
  });
}
