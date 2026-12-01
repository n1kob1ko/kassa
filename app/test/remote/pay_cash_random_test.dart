// Stufe 4b-2a, Task 5: tausend Schritte nach festem Zufall. Drei Handgeräte
// und die Kassa bestellen, stornieren und kassieren, alles und getrennt,
// manchmal im selben Augenblick, mit wiederholten Aufträgen (Spec 5.3, 5.4,
// Review Focus 2).

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart';
import 'runner_rig.dart';

const _seed = 52819;

void main() {
  test('Zufall: bestellen, stornieren, kassieren alles und getrennt von drei '
      'Handgeräten und der Kassa, mit wiederholten Aufträgen: kein Stück '
      'zweimal bezahlt, keines fehlt, Summe aller Bons = Summe aller '
      'bestellten, nicht stornierten Stück; Belegnummern lückenlos', () async {
    final rig = await RunnerRig.open();
    addTearDown(rig.close);
    final db = rig.shop.db;
    final random = Random(_seed);
    final devices = <(String, Staff)>[
      ('h1', rig.ben),
      ('h2', rig.anna),
      ('h3', rig.chef),
    ];
    final items = ['cola', 'teigtaschen', 'leitungswasser'];
    final refusals = <Refusal?, int>{};
    // Je Bon vom Handgerät: die Summe, die das Handgerät erwartete.
    final remoteBons = <String, int>{};
    final registerBons = <String>{};
    var lineNo = 0, bonNo = 0, commandNo = 0, raced = 0, remoteWon = 0;
    // Bestellungen, wie ein Handgerät sie vor einer Weile gesehen hat.
    final stale = <Order>[];

    RemoteLine line() {
      final bowl = random.nextInt(5) == 0;
      return RemoteLine(
        lineId: 'z${lineNo++}',
        itemId: bowl ? 'huhn-bowl' : items[random.nextInt(items.length)],
        quantity: 1 + random.nextInt(3),
        optionIds: bowl ? [normal.id, reis.id] : const [],
      );
    }

    Future<Order?> anyOpen() async {
      final open = await rig.orders.watchOpen().first;
      if (open.isEmpty) return null;
      return rig.orders.find(open[random.nextInt(open.length)].id);
    }

    /// Alles Offene oder ein zufälliger Teil davon.
    List<({OrderLine line, int quantity})> pick(Order order) {
      final open = order.openLines;
      if (open.isEmpty || random.nextBool()) {
        return [for (final l in open) (line: l, quantity: l.openQuantity)];
      }
      final chosen = <({OrderLine line, int quantity})>[];
      for (final l in open) {
        if (random.nextInt(3) == 0) continue;
        chosen.add((line: l, quantity: 1 + random.nextInt(l.openQuantity)));
      }
      return chosen.isEmpty
          ? [(line: open.first, quantity: 1)]
          : chosen;
    }

    int dueOf(List<({OrderLine line, int quantity})> units) =>
        units.fold(0, (s, u) => s + u.line.unitTotalCents * u.quantity);

    Future<RemoteAnswer> run(
      String id,
      RemoteCommand c,
      (String, Staff) device,
    ) async {
      final a = await rig.payRunner.run(
        id,
        c,
        handheldId: device.$1,
        staff: device.$2,
      );
      expect(a.refusal, isNot(Refusal.failed), reason: '$id $c');
      refusals[a.refusal] = (refusals[a.refusal] ?? 0) + 1;
      return a;
    }

    /// Ein Auftrag "bar kassieren" für [order] (vielleicht veraltet), mit
    /// [all] für alles Offene.
    PayCash? payCommand(Order order, {bool all = false}) {
      final units = all
          ? [for (final l in order.openLines) (line: l, quantity: l.openQuantity)]
          : pick(order);
      if (units.isEmpty) return null;
      final due = dueOf(units);
      final given = random.nextInt(10) == 0
          ? max(0, due - 1)
          : due + random.nextInt(3) * 500;
      return PayCash(
        orderId: order.id,
        units: [
          for (final u in units)
            PayUnit(lineId: u.line.id, quantity: u.quantity),
        ],
        givenCents: given,
        expectDueCents: max(1, due),
        receiptId: 'hb-${bonNo++}',
      );
    }

    void checkPaid(PayCash c, RemoteAnswer a) {
      if (!a.ok) return;
      expect(a.data['receiptId'], c.receiptId);
      expect(a.data['totalCents'], c.expectDueCents);
      expect(a.data['givenCents'], c.givenCents);
      expect(a.data['changeCents'], c.givenCents - c.expectDueCents);
      final known = remoteBons[c.receiptId];
      expect(known == null || known == c.expectDueCents, isTrue);
      remoteBons[c.receiptId] = c.expectDueCents;
    }

    /// Die Kassa kassiert [units] selbst; false, wenn die Stück nicht mehr
    /// offen sind.
    Future<bool> registerPays(
      Order order,
      List<({OrderLine line, int quantity})> units,
    ) async {
      final id = 'kb-${bonNo++}';
      final cart = Cart.forOrder(
        CartOrderRef(orderId: order.id, name: order.nameDe),
        units,
      );
      try {
        await rig.shop.receipts.finalizeCashSale(
          saleId: id,
          cart: cart,
          givenCents: cart.pricing.dueCents,
          staff: rig.anna,
        );
        registerBons.add(id);
        return true;
      } on OrderPaymentConflictException {
        return false;
      }
    }

    for (var i = 0; i < 1000; i++) {
      // Ab und zu zählt der Chef die Lade.
      rig.counting = i % 100 >= 95;
      final device = devices[random.nextInt(devices.length)];
      final order = await anyOpen();
      if (order != null && random.nextInt(4) == 0) stale.add(order);
      final kind = order == null ? 0 : random.nextInt(10);
      final id = 'auftrag-${commandNo++}';
      switch (kind) {
        case 0 || 1 || 2:
          final place = order != null && random.nextBool()
              ? RemotePlace.order(order.id)
              : RemotePlace.table(1 + random.nextInt(6));
          await run(
            id,
            PlaceRound(
              place: place,
              lines: [for (var n = random.nextInt(3) + 1; n > 0; n--) line()],
              menuStamp: rig.stamp,
            ),
            device,
          );
        case 3:
          final l = order!.lines[random.nextInt(order.lines.length)];
          await run(
            id,
            CancelLine(
              orderId: order.id,
              lineId: l.id,
              quantity: 1 + random.nextInt(2),
              reason: CancelReason.wrongEntry,
            ),
            device,
          );
        case 4 || 5 || 6:
          // Ein Handgerät kassiert, manchmal nach einem veralteten Stand.
          final seen = stale.isNotEmpty && random.nextInt(3) == 0
              ? stale.removeAt(random.nextInt(stale.length))
              : order!;
          final c = payCommand(seen);
          if (c == null) break;
          final first = await run(id, c, device);
          checkPaid(c, first);
          if (random.nextInt(3) == 0) {
            // Dieselbe Nummer noch einmal: dieselbe Antwort.
            expect(await run(id, c, device), first, reason: id);
          }
          if (first.ok && random.nextInt(3) == 0) {
            // Nach einem Neustart: neue Nummer, dieselbe Kennung des Bons.
            final again = await run('auftrag-${commandNo++}', c, device);
            expect(again.ok, isTrue, reason: id);
            expect(again.data['receiptId'], c.receiptId);
            expect(again.data['number'], first.data['number']);
          }
        case 7:
          await registerPays(order!, pick(order));
        case 8:
          // Kassa und Handgerät im selben Augenblick für dieselben Stück
          // (alles Offene).
          final units = [
            for (final l in order!.openLines)
              (line: l, quantity: l.openQuantity),
          ];
          if (units.isEmpty) break;
          final c = PayCash(
            orderId: order.id,
            units: [
              for (final u in units)
                PayUnit(lineId: u.line.id, quantity: u.quantity),
            ],
            givenCents: dueOf(units),
            expectDueCents: max(1, dueOf(units)),
            receiptId: 'hb-${bonNo++}',
          );
          // Die Kassa beginnt ein paar Runden der Ereignisschleife später
          // (ohne echte Zeit): mal gewinnt sie, mal das Handgerät.
          final late = random.nextInt(4);
          final both = await Future.wait<Object>([
            run(id, c, device),
            () async {
              for (var k = 0; k < late; k++) {
                await Future<void>(() {});
              }
              return registerPays(order, units);
            }(),
          ]);
          final remote = both[0] as RemoteAnswer, register = both[1] as bool;
          checkPaid(c, remote);
          if (dueOf(units) > 0 && !rig.counting) {
            // Genau einer bucht.
            expect(
              remote.ok != register,
              isTrue,
              reason: '$id $c ${remote.refusal} $register',
            );
            raced++;
            if (remote.ok) remoteWon++;
          }
        default:
          // Zwei Handgeräte für dieselben Stück (alles Offene),
          // hintereinander.
          final c = payCommand(order!, all: true);
          if (c == null) break;
          final other = devices[(devices.indexOf(device) + 1) % 3];
          final a = await run(id, c, device);
          checkPaid(c, a);
          final second = PayCash(
            orderId: c.orderId,
            units: c.units,
            givenCents: c.givenCents,
            expectDueCents: c.expectDueCents,
            receiptId: 'hb-${bonNo++}',
          );
          final b = await run('auftrag-${commandNo++}', second, other);
          if (a.ok) expect(b.ok, isFalse, reason: '$id $c');
          checkPaid(second, b);
      }
    }
    rig.counting = false;

    // Es kam wirklich vieles vor.
    expect(remoteBons.length, greaterThan(100));
    expect(registerBons.length, greaterThan(20));
    expect(raced, greaterThan(20));
    expect(remoteWon, greaterThan(5));
    expect(raced - remoteWon, greaterThan(5));
    for (final r in [
      Refusal.changed,
      Refusal.tooLittle,
      Refusal.payAtRegister,
      Refusal.counting,
      Refusal.closed,
    ]) {
      expect(refusals[r], greaterThan(0), reason: '$r');
    }

    // Zum Schluss kassiert die Kassa alles, was noch offen ist.
    for (final s in await rig.orders.watchOpen().first) {
      final o = (await rig.orders.find(s.id))!;
      final open = [
        for (final l in o.openLines) (line: l, quantity: l.openQuantity),
      ];
      if (open.isNotEmpty) expect(await registerPays(o, open), isTrue);
    }

    // Jeder Bon genau einmal, jeder Bon vom Handgerät einmal ausgegeben.
    final ids = {
      for (final r in await db.customSelect('SELECT id FROM receipts').get())
        r.read<String>('id'),
    };
    expect(ids, {...remoteBons.keys, ...registerBons});
    expect(
      [for (final r in rig.remoteSales) r.id]..sort(),
      remoteBons.keys.toList()..sort(),
    );
    for (final e in remoteBons.entries) {
      expect((await rig.shop.receipts.byId(e.key)).totalCents, e.value);
    }

    // Belegnummern lückenlos.
    final numbers = [
      for (final r in await db
          .customSelect('SELECT number FROM receipts ORDER BY number')
          .get())
        r.read<int>('number'),
    ];
    expect(numbers, [for (var n = 1; n <= numbers.length; n++) n]);

    // Kein Stück zweimal bezahlt, keines fehlt.
    final paidByLine = <String, int>{};
    for (final r in await db
        .customSelect(
          'SELECT order_line_id, SUM(quantity) AS q FROM order_payments '
          'GROUP BY order_line_id',
        )
        .get()) {
      paidByLine[r.read<String>('order_line_id')] = r.read<int>('q');
    }
    var expectedCents = 0;
    for (final row in await db.select(db.orderRows).get()) {
      final o = (await rig.orders.find(row.id))!;
      for (final l in o.lines) {
        final due = l.orderedQuantity - l.cancelledQuantity;
        expect(l.paidQuantity, due, reason: l.id);
        expect(paidByLine[l.id] ?? 0, due, reason: l.id);
        expectedCents += due * l.unitTotalCents;
      }
      if (o.hasRounds) expect(o.state, OrderState.closed, reason: o.id);
    }
    final total = (await db
            .customSelect('SELECT SUM(total_cents) AS s FROM receipts')
            .getSingle())
        .read<int>('s');
    expect(total, expectedCents);
  });
}
