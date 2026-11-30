// Stufe 3a, Task 14: ein Test aus der Liste "Bald beheben" von Stufe 2 (Punkt
// 17), der an der Datenbank hängt: der Tagesabschluss im Imbiss mit einer
// Bestellung, die ein Storno wieder geöffnet hat.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/order.dart';

import '../support/orders.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
  });
  tearDown(() => shop.close());

  test('Imbiss im Abschluss: Tag mit einer offenen Bestellung aus einem Storno '
      'zählt sie mit Betrag (nicht trivial wahr)', () async {
    // Die Kassa steht auf Imbiss.
    final settings = SettingsRepository(shop.db);
    await settings.save(
      (await settings.current()).copyWith(registerKind: RegisterKind.imbiss),
    );
    expect((await settings.current()).registerKind, RegisterKind.imbiss);

    // Eine Bestellung (Cola, Cola, Huhn Bowl, Teigtaschen = 24,70 €), eine Cola
    // davon bar bezahlt: noch 21,55 € offen.
    final order = await tisch5(orders);
    final bon = await shop.receipts.finalizeCashSale(
      saleId: 'bon-cola',
      cart: billOf(order, {'cola': 1}),
      givenCents: 315,
      staff: shop.anna,
    );
    final partly = (await shop.days.summary())!;
    expect((partly.openOrderCount, partly.openOrderCents), (1, 2155));
    expect(partly.revenueCents, 315);

    // Der Bon wird im Imbiss storniert: alle vier Stück stehen wieder offen.
    await shop.receipts.voidReceipt(bon.id, staff: shop.anna);
    final reopened = (await orders.find(tisch5Id))!;
    expect(reopened.state, OrderState.open);
    expect(reopened.openLines.fold(0, (s, l) => s + l.openQuantity), 4);
    expect(reopened.openCents, 2470);

    final day = (await shop.days.summary())!;
    expect((day.openOrderCount, day.openOrderCents), (1, 2470));
    // Kein Geld des Tages zählt die Bestellung.
    expect(day.revenueCents, 0);

    // Der Abschluss hält beides fest und behält es.
    await shop.days.close(
      countedCents: 0,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );
    final closed = (await shop.days.lastClosedSummary())!;
    expect((closed.openOrderCount, closed.openOrderCents), (1, 2470));
    expect(closed.revenueCents, 0);
    expect((await orders.find(tisch5Id))!.state, OrderState.open);

    // Der nächste Tag zählt sie wieder.
    shop.clock.value = shop.clock.value.add(const Duration(days: 1));
    await shop.sell('morgen');
    final next = (await shop.days.summary())!;
    expect((next.openOrderCount, next.openOrderCents), (1, 2470));
  });
}
