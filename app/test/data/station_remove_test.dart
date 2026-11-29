// Station entfernen (Stufe 3a, Task 3).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode;
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/station.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';
import '../support/stations.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late KitchenSlipRepository slips;
  late SettingsRepository settings;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    slips = KitchenSlipRepository(shop.db, shop.clock);
    settings = SettingsRepository(shop.db);
    await settings.save(
      withBar(
        const RegisterSettings(kitchenMode: KitchenMode.receiptPrinter),
        categories: {cola.categoryId, teigtaschen.categoryId},
      ),
    );
  });
  tearDown(() => shop.close());

  test('offene Bestellung: StationInUse(1), nichts geändert', () async {
    await tisch5(orders);
    await expectLater(
      settings.removeStation('bar'),
      throwsA(isA<StationInUse>().having((e) => e.openOrders, 'openOrders', 1)),
    );
    final s = await settings.current();
    expect([for (final x in s.stations) x.key], ['bar']);
    expect(s.categoryStations, {
      cola.categoryId: 'bar',
      teigtaschen.categoryId: 'bar',
    });
  });

  test('keine offene Bestellung: Station weg, Kategorien ohne Eintrag, '
      'fehlender Zettel der Bar hidden, der der Küche bleibt failed', () async {
    final routing = (await settings.current()).routing;
    final r = await orders.placeRound(
      orderId: 't5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(cola).add(huhnBowl, options: [xxl, nudeln]),
      staff: shop.anna,
      kitchenOn: true,
      kitchenSkipCategories: const {},
      routing: routing,
    );
    await shop.receipts.finalizeCashSale(
      saleId: 'bon-1',
      cart: billOf(r.order),
      givenCents: 10000,
      staff: shop.anna,
    );
    expect((await orders.find('t5'))!.state, OrderState.closed);

    final all = await slips.forEvent('t5', r.slip!.eventSeq);
    final kitchen = all.firstWhere((s) => s.station == kitchenStation);
    final bar = all.firstWhere((s) => s.station == 'bar');
    await slips.setState(kitchen.id, KitchenSlipState.failed);

    await settings.removeStation('bar');

    final s = await settings.current();
    expect(s.stations, isEmpty);
    expect(s.categoryStations, isEmpty);
    expect((await slips.find(bar.id))!.state, KitchenSlipState.hidden);
    expect((await slips.find(kitchen.id))!.state, KitchenSlipState.failed);
  });

  test('eine Station, die es nicht gibt: nichts geschieht', () async {
    await settings.removeStation('grill');
    final s = await settings.current();
    expect([for (final x in s.stations) x.key], ['bar']);
  });
}
