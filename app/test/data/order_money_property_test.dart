import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/discount.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/voucher.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

/// Ein gültiger Bon aus einer Bestellung, wie der Test ihn bezahlt hat.
typedef _Paid = ({String orderId, Map<String, int> units});

void main() {
  test('zufällig: Runden, Stornos, getrennte Zahlungen (bar, Karte, Gutschein, '
      'mit Rabatt), Stornos von Bons in beliebiger Reihenfolge', () async {
    final shop = await TestShop.open();
    addTearDown(shop.close);
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    final rnd = Random(20261129);

    final vouchers = <Voucher>[
      for (var i = 0; i < 30; i++)
        await sellVoucher(shop, 200 + rnd.nextInt(19) * 100),
    ];
    final allOrders = <String>[];
    final valid = <String, _Paid>{};
    var created = 0;
    var step = 0;
    var pays = 0, voids = 0, cancels = 0, reopenedCount = 0, tableTaken = 0;

    Cart randomRound() {
      var c = const Cart.empty();
      final n = 1 + rnd.nextInt(3);
      for (var i = 0; i < n; i++) {
        final q = 1 + rnd.nextInt(3);
        for (var k = 0; k < q; k++) {
          c = switch (rnd.nextInt(4)) {
            0 => c.add(cola),
            1 => c.add(teigtaschen),
            2 => c.add(
              huhnBowl,
              options: [
                rnd.nextBool() ? xxl : normal,
                rnd.nextBool() ? reis : nudeln,
              ],
            ),
            _ => c.add(leitungswasser),
          };
        }
      }
      return c;
    }

    Future<List<Map<String, Object?>>> rows(String sql) async => [
      for (final r in await shop.db.customSelect(sql).get()) r.data,
    ];

    Future<void> check(String orderId) async {
      final why = 'Schritt $step, Bestellung $orderId';
      final o = (await orders.find(orderId))!;
      final payments = {
        for (final r in await rows(
          'SELECT order_line_id, SUM(quantity) AS q FROM order_payments '
          "WHERE order_id = '$orderId' GROUP BY order_line_id",
        ))
          r['order_line_id'] as String: r['q'] as int,
      };
      final onValid = <String, int>{};
      for (final p in valid.values) {
        if (p.orderId != orderId) continue;
        for (final e in p.units.entries) {
          onValid[e.key] = (onValid[e.key] ?? 0) + e.value;
        }
      }
      var orderedCents = 0, openCents = 0, cancelledCents = 0;
      for (final l in o.lines) {
        expect(
          l.orderedQuantity,
          l.paidQuantity + l.cancelledQuantity + l.openQuantity,
          reason: why,
        );
        expect(l.openQuantity, greaterThanOrEqualTo(0), reason: why);
        expect(l.paidQuantity, payments[l.id] ?? 0, reason: why);
        expect(l.paidQuantity, onValid[l.id] ?? 0, reason: why);
        orderedCents += l.orderedQuantity * l.unitTotalCents;
        openCents += l.openCents;
        cancelledCents += l.cancelledCents;
      }
      final onReceipts =
          (await rows(
                'SELECT COALESCE(SUM(l.quantity * (l.unit_price_cents + '
                'l.unit_deposit_cents)), 0) AS c FROM receipt_lines l '
                'JOIN receipts r ON r.id = l.receipt_id '
                "WHERE r.order_id = '$orderId' AND r.kind = 'sale' "
                'AND NOT EXISTS (SELECT 1 FROM receipts v '
                'WHERE v.voids_receipt_id = r.id)',
              )).single['c']
              as int;
      expect(
        onReceipts + openCents + cancelledCents,
        orderedCents,
        reason: why,
      );
      final r = replayOrder(await orders.events(orderId));
      expect(
        (r.kind, r.number, r.state),
        (o.kind, o.number, o.state),
        reason: why,
      );
      final byId = {for (final l in r.lines) l.lineId: l};
      expect(byId.keys.toSet(), {for (final l in o.lines) l.id}, reason: why);
      for (final l in o.lines) {
        final x = byId[l.id]!;
        expect(
          (x.ordered, x.cancelled, x.paid),
          (l.orderedQuantity, l.cancelledQuantity, l.paidQuantity),
          reason: why,
        );
      }
      if (o.state == OrderState.closed) {
        expect(o.hasOpen, isFalse, reason: why);
      }
    }

    Future<void> newOrder() async {
      final id = 'o${created++}';
      final table = 1 + rnd.nextInt(4);
      final taken = (await orders.watchOpen().first).any(
        (s) => s.kind == OrderKind.table && s.number == table,
      );
      final kind = taken ? OrderKind.counter : OrderKind.table;
      final number = taken ? await orders.nextCounterNumber() : table;
      await orders.placeRound(
        orderId: id,
        kind: kind,
        number: number,
        roundId: '$id-r0',
        lines: randomRound(),
        staff: orderStaff,
        kitchenOn: rnd.nextBool(),
        kitchenSkipCategories: const {},
      );
      allOrders.add(id);
      await check(id);
    }

    Future<Order?> randomOpen() async {
      final open = await orders.watchOpen().first;
      if (open.isEmpty) return null;
      return orders.find(open[rnd.nextInt(open.length)].id);
    }

    Future<void> pay(Order o) async {
      // Je offene Zeile zufällig viele Stück (gleiche Artikel stehen in
      // mehreren Zeilen, darum nicht über billOf).
      final picked = <({OrderLine line, int quantity})>[];
      for (final l in o.openLines) {
        final q = rnd.nextInt(l.openQuantity + 1);
        if (q > 0) picked.add((line: l, quantity: q));
      }
      if (picked.isEmpty) {
        final l = o.openLines.first;
        picked.add((line: l, quantity: l.openQuantity));
      }
      var cart = Cart.forOrder(
        CartOrderRef(orderId: o.id, name: o.nameDe),
        picked,
      );
      if (rnd.nextInt(10) < 3) {
        cart = cart.setReceiptDiscount(
          Discount.percent(5 + rnd.nextInt(20), DiscountReason.regular),
        );
      }
      if (rnd.nextInt(10) < 2) {
        cart = cart.setLineDiscount(
          cart.lines.first.lineId,
          const Discount.amount(50, DiscountReason.complaint),
        );
      }
      if (rnd.nextInt(10) < 3) {
        final usable = [
          for (final v in vouchers)
            if ((await shop.vouchers.byId(v.id))!.balanceCents > 0)
              (await shop.vouchers.byId(v.id))!,
        ];
        if (usable.isNotEmpty) {
          cart = cart.applyVoucher(applied(usable[rnd.nextInt(usable.length)]));
        }
      }
      final saleId = 's$step';
      final pricing = cart.pricing;
      final Receipt r;
      if (pricing.dueCents == 0 && pricing.voucherUses.isNotEmpty) {
        r = await shop.receipts.finalizeVoucherSale(
          saleId: saleId,
          cart: cart,
          staff: shop.anna,
        );
      } else if (pricing.dueCents == 0 || rnd.nextBool()) {
        r = await shop.receipts.finalizeCashSale(
          saleId: saleId,
          cart: cart,
          givenCents: pricing.dueCents + rnd.nextInt(3) * 500,
          staff: shop.anna,
        );
      } else {
        r = await shop.receipts.finalizeCardSale(
          saleId: saleId,
          cart: cart,
          staff: shop.anna,
          provider: 'sumup',
          txCode: 'TX-$saleId',
          cashPartCents: rnd.nextBool() ? rnd.nextInt(pricing.dueCents) : 0,
          tipCents: rnd.nextInt(3) * 50,
        );
      }
      expect(r.orderId, o.id);
      expect(r.orderName, o.nameDe);
      // Jede Zeile des Bons ist genau die Zeile der Bestellung.
      expect(
        [
          for (final l in r.lines)
            (l.itemId, l.name, l.quantity, l.unitPriceCents),
        ],
        [
          for (final p in picked)
            (
              p.line.snapshot.itemId,
              p.line.snapshot.name,
              p.quantity,
              p.line.unitPriceCents,
            ),
        ],
      );
      valid[r.id] = (
        orderId: o.id,
        units: {for (final p in picked) p.line.id: p.quantity},
      );
      pays++;
      await check(o.id);
    }

    Future<void> cancel(Order o) async {
      final open = o.openLines;
      final l = open[rnd.nextInt(open.length)];
      await orders.cancel(
        o.id,
        lineId: l.id,
        quantity: 1 + rnd.nextInt(l.openQuantity),
        reason: CancelReason.values[rnd.nextInt(CancelReason.values.length)],
        staff: orderStaff,
        kitchenOn: rnd.nextBool(),
      );
      cancels++;
      await check(o.id);
    }

    Future<void> voidOne() async {
      final ids = valid.keys.toList();
      final id = ids[rnd.nextInt(ids.length)];
      final paid = valid.remove(id)!;
      final before = (await orders.find(paid.orderId))!;
      final v = await shop.receipts.voidReceipt(id, staff: shop.chef);
      expect(v.orderId, paid.orderId);
      final now = (await orders.find(paid.orderId))!;
      expect(now.state, OrderState.open);
      if (before.state == OrderState.closed) {
        reopenedCount++;
        if (before.kind == OrderKind.table && now.kind == OrderKind.counter) {
          tableTaken++;
        }
      }
      voids++;
      await check(paid.orderId);
    }

    while (created < 300) {
      step++;
      final roll = rnd.nextInt(100);
      final o = roll < 15 ? null : await randomOpen();
      if (o == null) {
        await newOrder();
      } else if (roll < 30) {
        await orders.placeRound(
          orderId: o.id,
          kind: o.kind,
          number: o.number,
          roundId: '${o.id}-s$step',
          lines: randomRound(),
          staff: orderStaff,
          kitchenOn: rnd.nextBool(),
          kitchenSkipCategories: const {},
        );
        await check(o.id);
      } else if (roll < 45) {
        await cancel(o);
      } else if (roll < 85 || valid.isEmpty) {
        await pay(o);
      } else {
        await voidOne();
      }
    }
    for (final id in allOrders) {
      await check(id);
    }
    // Jede Art Schritt kam vor.
    expect(pays, greaterThan(500));
    expect(voids, greaterThan(200));
    expect(cancels, greaterThan(200));
    expect(reopenedCount, greaterThan(100));
    expect(tableTaken, greaterThan(5));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
