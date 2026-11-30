// Stufe 4b-1, Task 2: tausend Aufträge von drei Geräten nach festem Zufall.
// Jeder Auftrag läuft höchstens einmal; eine Wiederholung bekommt dieselbe
// Antwort (Spec 5.5, 7).

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart';
import 'runner_rig.dart';

const _seed = 41721;

void main() {
  test('Zufall (Samen fest, 1000 Aufträge von drei Geräten, jeder dritte '
      'doppelt, jeder zehnte mit altem Stempel): keine Runde doppelt, '
      'replayOrder wirft nie, jede Antwort einer Wiederholung ist gleich der '
      'ersten', () async {
    final rig = await RunnerRig.open();
    addTearDown(rig.close);
    final random = Random(_seed);
    final devices = <(String, Staff)>[
      ('h1', rig.ben),
      ('h2', rig.anna),
      ('h3', rig.chef),
    ];
    final items = ['cola', 'teigtaschen', 'leitungswasser'];
    final placed = <String>{};
    final refusals = <Refusal?, int>{};
    var lineNo = 0;

    RemoteLine line() {
      final bowl = random.nextInt(5) == 0;
      return RemoteLine(
        lineId: 'z${lineNo++}',
        itemId: bowl ? 'huhn-bowl' : items[random.nextInt(items.length)],
        quantity: 1 + random.nextInt(3),
        optionIds: bowl ? [normal.id, reis.id] : const [],
        course: random.nextInt(4) == 0 ? 2 : 0,
      );
    }

    Future<RemoteCommand> next(int i) async {
      final open = (await rig.orders.watchOpen().first);
      final order = open.isEmpty || random.nextInt(3) == 0
          ? null
          : await rig.orders.find(open[random.nextInt(open.length)].id);
      final stamp = i % 10 == 9 ? 'karte-0' : rig.stamp;
      final kind = order == null ? 0 : random.nextInt(8);
      switch (kind) {
        case 0:
        case 1:
        case 2:
          final place = switch (random.nextInt(3)) {
            0 when order != null => RemotePlace.order(order.id),
            1 => const RemotePlace.counterNew(),
            _ => RemotePlace.table(1 + random.nextInt(8)),
          };
          return PlaceRound(
            place: place,
            lines: [for (var n = random.nextInt(3) + 1; n > 0; n--) line()],
            menuStamp: stamp,
          );
        case 3:
          final lines = order!.lines;
          if (lines.isEmpty) return CallCourse(orderId: order.id);
          final l = lines[random.nextInt(lines.length)];
          return CancelLine(
            orderId: order.id,
            lineId: l.id,
            quantity: 1 + random.nextInt(2),
            reason: CancelReason.wrongEntry,
          );
        case 4:
          return CallCourse(orderId: order!.id);
        case 5:
          return MoveTable(orderId: order!.id, table: 1 + random.nextInt(10));
        case 6:
          return HandOverOrder(
            orderId: order!.id,
            toStaffId: devices[random.nextInt(3)].$2.id,
          );
        default:
          return PrintInterim(orderId: order!.id);
      }
    }

    for (var i = 0; i < 1000; i++) {
      final (handheld, staff) = devices[random.nextInt(devices.length)];
      final command = await next(i);
      final id = 'auftrag-$i';
      final first = await rig.runner.run(
        id,
        command,
        handheldId: handheld,
        staff: staff,
      );
      expect(first.refusal, isNot(Refusal.failed), reason: '$id $command');
      refusals[first.refusal] = (refusals[first.refusal] ?? 0) + 1;
      if (command is PlaceRound && first.ok) placed.add(id);
      if (i % 10 == 9 && command is PlaceRound) {
        expect(first.refusal, Refusal.menuChanged);
      }
      if (i % 3 == 0) {
        final kitchenBefore = rig.kitchen.length;
        final again = await rig.runner.run(
          id,
          command,
          handheldId: handheld,
          staff: staff,
        );
        expect(again, first, reason: id);
        expect(rig.kitchen.length, kitchenBefore);
      }
    }

    // Es kam wirklich vieles vor.
    expect(refusals[null], greaterThan(300));
    expect(refusals[Refusal.menuChanged], greaterThan(0));

    final rows = await rig.shop.db.select(rig.shop.db.orderLineRows).get();
    final rounds = <String, Set<(String, int)>>{};
    for (final r in rows) {
      (rounds[r.roundId] ??= {}).add((r.orderId, r.round));
    }
    // Jede Runde gehört zu genau einem Auftrag, an genau einer Stelle.
    expect(rounds.keys.toSet(), placed);
    for (final e in rounds.entries) {
      expect(e.value, hasLength(1), reason: e.key);
    }
    for (final o in await rig.shop.db.select(rig.shop.db.orderRows).get()) {
      final events = await rig.orders.events(o.id);
      expect(() => replayOrder(events), returnsNormally, reason: o.id);
      expect(
        [for (final e in events) e.seq],
        [for (var i = 1; i <= events.length; i++) i],
      );
    }
  });
}
