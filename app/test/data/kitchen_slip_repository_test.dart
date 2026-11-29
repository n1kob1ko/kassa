import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/order.dart';

import '../support/orders.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late KitchenSlipRepository slips;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    slips = KitchenSlipRepository(shop.db, shop.clock);
  });
  tearDown(() => shop.close());

  test('watchMissing: pending und failed, ältester zuerst; printed und hidden '
      'fehlen', () async {
    final o = await tisch5(orders);
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 1));
    await orders.cancel(
      tisch5Id,
      lineId: o.lines.first.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: shop.anna,
      kitchenOn: true,
    );
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 1));
    await orders.moveToTable(tisch5Id, 8, staff: shop.anna, kitchenOn: true);

    var missing = await slips.watchMissing(tisch5Id).first;
    expect(
      [for (final s in missing) s.kind],
      [
        KitchenSlipKind.round,
        KitchenSlipKind.round,
        KitchenSlipKind.cancel,
        KitchenSlipKind.move,
      ],
    );
    expect([for (final s in missing) s.eventSeq], [2, 3, 4, 5]);
    expect(missing.every((s) => s.state == KitchenSlipState.pending), isTrue);
    expect(missing.every((s) => s.orderId == tisch5Id), isTrue);

    await slips.setState(missing[0].id, KitchenSlipState.printed);
    await slips.setState(missing[1].id, KitchenSlipState.failed);
    await slips.setState(missing[2].id, KitchenSlipState.hidden);
    missing = await slips.watchMissing(tisch5Id).first;
    expect(
      [for (final s in missing) (s.kind, s.state)],
      [
        (KitchenSlipKind.round, KitchenSlipState.failed),
        (KitchenSlipKind.move, KitchenSlipState.pending),
      ],
    );
    expect(await slips.watchMissing('andere').first, isEmpty);

    // Der Strom meldet jede Änderung.
    final next = slips.watchMissing(tisch5Id).skip(1).first;
    await slips.setState(missing[1].id, KitchenSlipState.printed);
    expect([for (final s in await next) s.kind], [KitchenSlipKind.round]);
  });

  test('setState schreibt den Zustand und die Zeit; find liefert ihn, '
      'unbekannt null', () async {
    final o = await tisch5(orders);
    final id = (await slips.watchMissing(o.id).first).first.id;
    final created = (await slips.find(id))!;
    expect(created.state, KitchenSlipState.pending);
    expect(created.createdAt, shop.clock.now());
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 3));
    await slips.setState(id, KitchenSlipState.failed);
    final failed = (await slips.find(id))!;
    expect(failed.state, KitchenSlipState.failed);
    expect(failed.createdAt, created.createdAt);
    final row = await (shop.db.select(
      shop.db.kitchenSlipRows,
    )..where((t) => t.id.equals(id))).getSingle();
    expect(row.updatedAt, shop.clock.now());
    expect(await slips.find('gibt-es-nicht'), isNull);
  });

  test(
    'forOrder: alle Zettel der Bestellung nach Eintrag, in jedem Zustand',
    () async {
      await tisch5(orders);
      await orders.moveToTable(tisch5Id, 8, staff: shop.anna, kitchenOn: true);
      final all = await slips.forOrder(tisch5Id);
      expect([for (final s in all) s.eventSeq], [2, 3, 4]);
      await slips.setState(all[0].id, KitchenSlipState.printed);
      await slips.setState(all[1].id, KitchenSlipState.hidden);
      final after = await slips.forOrder(tisch5Id);
      expect(
        [for (final s in after) s.state],
        [
          KitchenSlipState.printed,
          KitchenSlipState.hidden,
          KitchenSlipState.pending,
        ],
      );
      expect(await slips.forOrder('gibt-es-nicht'), isEmpty);
    },
  );

  test('watchAllMissing: pending und failed aller Bestellungen; printed und '
      'hidden fehlen; meldet jede Änderung', () async {
    await tisch5(orders);
    await tableOrder(orders, number: 7);
    var missing = await slips.watchAllMissing().first;
    expect(
      {for (final s in missing) s.orderId},
      {tisch5Id, 'bestellung-tisch-7'},
    );
    expect(missing, hasLength(3));
    expect(missing.every((s) => s.state == KitchenSlipState.pending), isTrue);

    await slips.setState(missing[0].id, KitchenSlipState.failed);
    await slips.setState(missing[1].id, KitchenSlipState.printed);
    final next = slips.watchAllMissing().skip(1).first;
    await slips.setState(missing[2].id, KitchenSlipState.hidden);
    missing = await next;
    expect([for (final s in missing) s.state], [KitchenSlipState.failed]);
  });
}
