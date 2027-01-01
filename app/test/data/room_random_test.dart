// Stufe 3b, Task 13 (Spec 7 "Räume", "Plan"): 300 zufällige Schritte aus
// Raum anlegen, Bereich ändern, Raum entfernen, Tisch setzen, Bestellung
// öffnen und schließen. Der Startwert ist fest. Nach jedem Schritt gelten die
// festen Regeln der Stufe; schlägt eine Prüfung fehl, nennt die Meldung
// Startwert, Schritt und Art des Schritts, damit sich der Lauf wiederholen
// lässt (derselbe Startwert ergibt dieselbe Folge).

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/room_settings.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

const _seed = 20261130;
const _steps = 300;

void main() {
  test('300 zufällige Schritte (Startwert $_seed): Bereiche überschneiden '
      'sich nie, alle Nummern 1 bis 99, jede offene Bestellung behält ihre '
      'Nummer und ist in genau einem Raum der Übersicht sichtbar, jeder Tisch '
      'eines Raums ist genau einmal im Plan oder in der Reihe darunter, kein '
      'Feld ist doppelt belegt', () async {
    final shop = await TestShop.open();
    addTearDown(shop.close);
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    final settings = SettingsRepository(shop.db);
    final rnd = Random(_seed);
    var step = 0;
    var what = 'Anfang';
    String where() => 'Startwert $_seed, Schritt $step ($what)';

    // Offene Bestellungen: Kennung → Nummer, wie beim Öffnen.
    final open = <String, int>{};
    var nextOrder = 0;
    final did = <String, int>{};

    Future<List<Room>> rooms() async => (await settings.current()).rooms;

    /// Alles, was nach jedem Schritt gilt.
    Future<void> check() async {
      final why = where();
      final s = await settings.current();
      // Gespeichert ist schon die gesäuberte Liste.
      expect(s.rooms, s.tableLayout.rooms, reason: '$why: nicht gesäubert');
      final layout = s.tableLayout;
      expect(layout.rooms.length, lessThanOrEqualTo(maxRooms), reason: why);
      final seenKeys = <String>{};
      final used = <int>{};
      for (final r in layout.rooms) {
        expect(seenKeys.add(r.key), isTrue, reason: '$why: Name doppelt');
        expect(roomKeys, contains(r.key), reason: why);
        expect(r.count, greaterThanOrEqualTo(1), reason: why);
        expect(r.first, greaterThanOrEqualTo(1), reason: why);
        expect(r.last, lessThanOrEqualTo(99), reason: '$why: ${r.key}');
        for (final n in r.tables) {
          expect(n, inInclusiveRange(1, 99), reason: why);
          expect(
            used.add(n),
            isTrue,
            reason: '$why: Tisch $n liegt in zwei Räumen',
          );
        }
        // Jeder Tisch des Raums ist im Plan oder darunter, nie in beiden,
        // nie in keinem.
        final unplaced = r.unplaced.toSet();
        for (final n in r.tables) {
          expect(
            r.plan.containsKey(n) != unplaced.contains(n),
            isTrue,
            reason: '$why: Tisch $n in ${r.key} nicht genau einmal',
          );
        }
        expect(
          r.plan.length + unplaced.length,
          r.count,
          reason: '$why: ${r.key}',
        );
        for (final n in r.plan.keys) {
          expect(r.contains(n), isTrue, reason: '$why: Platz für Tisch $n');
        }
        // Kein Feld doppelt, alle im Raster.
        final cells = <(int, int)>{};
        for (final e in r.plan.entries) {
          expect(e.value.insideGrid, isTrue, reason: '$why: Tisch ${e.key}');
          for (final c in e.value.cells) {
            expect(
              cells.add(c),
              isTrue,
              reason: '$why: Feld $c in ${r.key} doppelt',
            );
          }
        }
      }
      // Jede offene Bestellung hat ihre Nummer wie beim Öffnen und ist
      // sichtbar.
      final rows = await shop.db
          .customSelect(
            "SELECT id, number FROM orders WHERE kind = 'table' "
            "AND state = 'open'",
          )
          .get();
      final now = {
        for (final r in rows) r.read<String>('id'): r.read<int>('number'),
      };
      expect(now, open, reason: '$why: offene Bestellungen oder Nummern');
      final occupied = open.values.toSet();
      if (layout.hasRooms) {
        for (final n in occupied) {
          final shownIn = [
            for (final r in layout.rooms)
              if (layout.shownIn(r.key, occupied).contains(n)) r.key,
          ];
          expect(
            shownIn,
            hasLength(1),
            reason: '$why: besetzter Tisch $n in $shownIn sichtbar',
          );
        }
      } else {
        expect(
          layout.shownWithoutRooms(occupied),
          containsAll(occupied),
          reason: '$why: besetzter Tisch unsichtbar',
        );
      }
    }

    Future<void> openOne() async {
      what = 'Bestellung öffnen';
      final free = [
        for (var n = 1; n <= 99; n++)
          if (!open.containsValue(n)) n,
      ];
      // Gern in einem Raum, manchmal irgendwo.
      final rs = await rooms();
      var n = free[rnd.nextInt(free.length)];
      if (rs.isNotEmpty && rnd.nextInt(4) != 0) {
        final r = rs[rnd.nextInt(rs.length)];
        final inRoom = [
          for (final t in r.tables)
            if (!open.containsValue(t)) t,
        ];
        if (inRoom.isNotEmpty) n = inRoom[rnd.nextInt(inRoom.length)];
      }
      what = 'Bestellung öffnen (Tisch $n)';
      final id = 'zufall-${nextOrder++}';
      await orders.placeRound(
        orderId: id,
        kind: OrderKind.table,
        number: n,
        roundId: '$id-runde-1',
        lines: const Cart.empty().add(cola),
        staff: orderStaff,
        kitchenOn: false,
        kitchenSkipCategories: const {},
      );
      open[id] = n;
    }

    Future<void> closeOne() async {
      what = 'Bestellung schließen';
      if (open.isEmpty) return openOne();
      final id = open.keys.elementAt(rnd.nextInt(open.length));
      what = 'Bestellung schließen (Tisch ${open[id]})';
      await orders.cancelAllOpen(
        id,
        reason: CancelReason.wrongEntry,
        staff: orderStaff,
        kitchenOn: false,
      );
      open.remove(id);
    }

    Future<void> add() async {
      final key = roomKeys[rnd.nextInt(roomKeys.length)];
      what = 'addRoom($key)';
      final before = await rooms();
      final ok = await settings.addRoom(key);
      final after = await rooms();
      if (ok) {
        expect(after.length, before.length + 1, reason: where());
        expect(after.last.key, key, reason: where());
        expect(after.take(before.length), before, reason: where());
      } else {
        expect(after, before, reason: '${where()}: abgelehnt, aber geändert');
      }
    }

    Future<void> range() async {
      final rs = await rooms();
      final key = rs.isNotEmpty && rnd.nextInt(10) != 0
          ? rs[rnd.nextInt(rs.length)].key
          : roomKeys[rnd.nextInt(roomKeys.length)];
      // Meist ein kleiner Schritt vom jetzigen Bereich, manchmal irgendwo.
      final cur = rs.where((r) => r.key == key).firstOrNull;
      final far = cur == null || rnd.nextInt(5) == 0;
      final first = rnd.nextInt(10) == 0
          ? rnd.nextInt(110)
          : far
          ? 1 + rnd.nextInt(99)
          : (cur.first + rnd.nextInt(7) - 3).clamp(1, 99);
      final count = rnd.nextInt(10) == 0
          ? rnd.nextInt(5)
          : far
          ? 1 + rnd.nextInt(24)
          : (cur.count + rnd.nextInt(7) - 3).clamp(1, 99);
      what = 'setRoomRange($key, first: $first, count: $count)';
      final before = await rooms();
      final ok = await settings.setRoomRange(key, first: first, count: count);
      final after = await rooms();
      if (ok) {
        final r = after.firstWhere((r) => r.key == key);
        expect((r.first, r.count), (first, count), reason: where());
        for (final n in open.values) {
          // Eine besetzte Nummer in einem Raum bleibt in einem Raum.
          final was = before.where((o) => o.contains(n)).map((o) => o.key);
          final now = after.where((o) => o.contains(n)).map((o) => o.key);
          if (was.isNotEmpty) {
            expect(now, was, reason: '${where()}: Tisch $n fiel heraus');
          }
        }
      } else {
        expect(after, before, reason: '${where()}: abgelehnt, aber geändert');
      }
    }

    Future<void> remove() async {
      final rs = await rooms();
      // Gern einen Raum ohne offene Bestellung, damit auch das Entfernen
      // gelingt.
      final free = [
        for (final r in rs)
          if (!open.values.any(r.contains)) r,
      ];
      final pool = free.isNotEmpty && rnd.nextBool() ? free : rs;
      final key = pool.isNotEmpty && rnd.nextInt(10) != 0
          ? pool[rnd.nextInt(pool.length)].key
          : roomKeys[rnd.nextInt(roomKeys.length)];
      what = 'removeRoom($key)';
      final before = await rooms();
      final room = before.where((r) => r.key == key).firstOrNull;
      final busy = room != null && open.values.any(room.contains);
      try {
        await settings.removeRoom(key);
        expect(
          busy,
          isFalse,
          reason: '${where()}: Raum mit offener Bestellung',
        );
        expect((await rooms()).map((r) => r.key), isNot(contains(key)));
      } on RoomInUse catch (e) {
        expect(busy, isTrue, reason: '${where()}: grundlos RoomInUse');
        expect(e.open, open.values.where(room!.contains).length);
        expect(await rooms(), before, reason: '${where()}: geändert');
      }
    }

    Future<void> place() async {
      final rs = await rooms();
      if (rs.isEmpty) return add();
      final r = rs[rnd.nextInt(rs.length)];
      final n = rnd.nextInt(5) == 0
          ? 1 + rnd.nextInt(99)
          : r.tables[rnd.nextInt(r.count)];
      TablePlace? p;
      if (rnd.nextInt(6) != 0) {
        p = TablePlace(
          x: rnd.nextInt(planColumns + 2) - 1,
          y: rnd.nextInt(planRows + 2) - 1,
          shape: TableShape.values[rnd.nextInt(TableShape.values.length)],
        );
      }
      what = 'placeTable(${r.key}, $n, $p)';
      final before = await rooms();
      final ok = await settings.placeTable(r.key, n, p);
      final after = await rooms();
      if (ok) {
        expect(
          after.firstWhere((o) => o.key == r.key).plan[n],
          p,
          reason: where(),
        );
      } else {
        expect(after, before, reason: '${where()}: abgelehnt, aber geändert');
      }
    }

    for (step = 1; step <= _steps; step++) {
      final pick = rnd.nextInt(20);
      final name = switch (pick) {
        < 3 => 'addRoom',
        < 6 => 'setRoomRange',
        < 8 => 'removeRoom',
        < 14 => 'placeTable',
        < 17 => 'open',
        _ => 'close',
      };
      did[name] = (did[name] ?? 0) + 1;
      switch (name) {
        case 'addRoom':
          await add();
        case 'setRoomRange':
          await range();
        case 'removeRoom':
          await remove();
        case 'placeTable':
          await place();
        case 'open':
          await openOne();
        default:
          await closeOne();
      }
      await check();
    }
    // Jede Art von Schritt kam vor.
    expect(did.keys.toSet(), {
      'addRoom',
      'setRoomRange',
      'removeRoom',
      'placeTable',
      'open',
      'close',
    });
  });
}
