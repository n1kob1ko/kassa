// Stufe 4a: Abrechnung je Person (Spec 5.5). Gerechnet mit demselben
// Zählwerk wie der Tagesabschluss; ein Storno zählt bei der Person des
// alten Bons.

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settlement_repository.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/staff_settlement.dart';

import '../support/orders.dart';
import '../support/sales.dart';
import '../support/voucher_deposit_day.dart';

void main() {
  late TestShop shop;
  late SettlementRepository settlements;
  late Staff ben;

  setUp(() async {
    shop = await TestShop.open();
    settlements = SettlementRepository(shop.db);
    ben = await shop.staffRepo.create(
      name: 'Ben',
      pin: '3333',
      role: StaffRole.staff,
    );
  });
  tearDown(() => shop.close());

  /// Die Zahlen einer Abrechnung ohne Id, in der Reihenfolge der Felder.
  (String, int, int, int, int, int, int, int, int, int, int) figures(
    StaffSettlement s,
  ) => (
    s.staffName,
    s.receiptCount,
    s.cashCents,
    s.cardCents,
    s.voucherCents,
    s.totalCents,
    s.cardTipCents,
    s.voidCount,
    s.voidedCents,
    s.openCount,
    s.openCents,
  );

  Future<Map<String, StaffSettlement>> byId() async => {
    for (final s in await settlements.today()) s.staffId: s,
  };

  /// Die Summe aller Personen ist der Tagesabschluss.
  Future<void> sumIsDayClose() async {
    final all = await settlements.today();
    final s = (await shop.days.summary())!;
    int sum(int Function(StaffSettlement) f) => all.fold(0, (a, x) => a + f(x));
    expect(
      (
        sum((x) => x.receiptCount),
        sum((x) => x.cashCents),
        sum((x) => x.cardCents),
        sum((x) => x.voucherCents),
        sum((x) => x.cardTipCents),
        sum((x) => x.voidCount),
        sum((x) => x.voidedCents),
      ),
      (
        s.receiptCount,
        s.cashRevenueCents,
        s.cardRevenueCents,
        s.voucherPaidCents,
        s.cardTipCents,
        s.voidCount,
        s.voidedCents,
      ),
    );
  }

  test('Anna: zwei Bons bar, einer Karte mit Trinkgeld, einer gemischt: '
      'Zahlen je Zahlungsart', () async {
    await shop.sell('a'); // 18,20 bar
    await shop.sell('b'); // 18,20 bar
    await shop.sellCard('c', tipCents: 120); // 9,65 Karte, 1,20 Trinkgeld
    await shop.sellCard('d', cart: cart, cashPartCents: 500); // 5,00 + 13,20
    await shop.receipts.finalizeCashSale(
      saleId: 'e',
      cart: cartCard,
      givenCents: 1000,
      staff: shop.chef,
    );

    final all = await settlements.today();
    expect([for (final s in all) s.staffId], [shop.anna.id, shop.chef.id]);
    expect(figures(all[0]), ('Anna', 4, 4140, 2285, 0, 6425, 120, 0, 0, 0, 0));
    expect(figures(all[1]), ('Chef', 1, 965, 0, 0, 965, 0, 0, 0, 0, 0));
    expect(
      figures(await settlements.of(shop.anna.id, name: 'Anna')),
      figures(all[0]),
    );
    await sumIsDayClose();
  });

  test('Chef storniert Annas Bon: es zieht bei Anna ab, voidCount 1 bei '
      'Anna, beim Chef nichts', () async {
    await shop.sell('a');
    await shop.sellCard('b', tipCents: 50);
    await shop.receipts.finalizeCashSale(
      saleId: 'c',
      cart: cartCard,
      givenCents: 1000,
      staff: shop.chef,
    );
    await shop.receipts.voidReceipt('a', staff: shop.chef);

    final s = await byId();
    // Der Storno-Bon trägt den Chef; der Name bleibt der aus Annas Bons.
    expect(figures(s[shop.anna.id]!), (
      'Anna',
      1,
      0,
      965,
      0,
      965,
      50,
      1,
      1820,
      0,
      0,
    ));
    expect(figures(s[shop.chef.id]!), (
      'Chef',
      1,
      965,
      0,
      0,
      965,
      0,
      0,
      0,
      0,
      0,
    ));
    await sumIsDayClose();
  });

  test('Storno heute für einen Bon von gestern zählt heute bei der Person '
      'des alten Bons', () async {
    await shop.sell('a');
    await shop.sellCard('k', tipCents: 30);
    await shop.days.close(
      countedCents: 1820,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );
    shop.clock.value = shop.clock.value.add(const Duration(days: 1));
    expect(await settlements.today(), isEmpty);

    await shop.receipts.finalizeCashSale(
      saleId: 'b',
      cart: cartCard,
      givenCents: 1000,
      staff: shop.chef,
    );
    await shop.receipts.voidReceipt('a', staff: shop.chef);
    await shop.receipts.voidReceipt('k', staff: shop.chef);

    final s = await byId();
    expect(s.keys, unorderedEquals([shop.anna.id, shop.chef.id]));
    expect(figures(s[shop.anna.id]!), (
      'Anna',
      -2,
      -1820,
      -965,
      0,
      -2785,
      -30,
      2,
      2785,
      0,
      0,
    ));
    expect(figures(s[shop.chef.id]!), (
      'Chef',
      1,
      965,
      0,
      0,
      965,
      0,
      0,
      0,
      0,
      0,
    ));
    await sumIsDayClose();
  });

  test('Gutschein verkauft bar, Gutschein eingelöst, Pfand zurück bar: wie '
      'im Tagesabschluss', () async {
    await shop.sell('a');
    // B: Gutschein 25,00 bar, C: 9,65 mit dem Gutschein, D: -0,75 bar.
    await sellVoucherAndPayout(shop.receipts, ben);

    final s = await byId();
    expect(figures(s[shop.anna.id]!), (
      'Anna',
      1,
      1820,
      0,
      0,
      1820,
      0,
      0,
      0,
      0,
      0,
    ));
    expect(figures(s[ben.id]!), ('Ben', 3, 2425, 0, 965, 3390, 0, 0, 0, 0, 0));
    final day = (await shop.days.summary())!;
    expect((day.cashRevenueCents, day.voucherPaidCents), (4245, 965));
    await sumIsDayClose();
  });

  test('offene Tische: Anzahl und Summe nach owner, nicht nach '
      'opened_by', () async {
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    await tableOrder(orders, number: 1, staff: shop.anna);
    await tableOrder(orders, number: 2, staff: shop.anna);
    await tableOrder(orders, number: 3, staff: shop.anna);
    await tableOrder(orders, number: 4, staff: shop.chef);
    await orders.handOver('bestellung-tisch-2', to: ben, by: shop.chef);
    await orders.handOver('bestellung-tisch-3', to: shop.chef, by: shop.chef);
    await shop.sell('a');

    final s = await byId();
    expect(figures(s[shop.anna.id]!), (
      'Anna',
      1,
      1820,
      0,
      0,
      1820,
      0,
      0,
      0,
      1,
      965,
    ));
    expect(figures(s[shop.chef.id]!), (
      'Chef',
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      2,
      1930,
    ));
    expect(figures(s[ben.id]!), ('Ben', 0, 0, 0, 0, 0, 0, 0, 0, 1, 965));
    final day = (await shop.days.summary())!;
    expect(
      (
        s.values.fold(0, (a, x) => a + x.openCount),
        s.values.fold(0, (a, x) => a + x.openCents),
      ),
      (day.openOrderCount, day.openOrderCents),
    );
  });

  test('Person ohne Bons, aber mit offenem Tisch steht in today()', () async {
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    await shop.sell('a');
    await tableOrder(orders, number: 7, staff: ben);

    final all = await settlements.today();
    expect([for (final s in all) s.staffName], ['Anna', 'Ben']);
    expect(figures(all[1]), ('Ben', 0, 0, 0, 0, 0, 0, 0, 0, 1, 965));
    expect(figures(await settlements.of(ben.id, name: 'Ben')), figures(all[1]));
  });

  test('kein offener Tag: today() ist leer, of() lauter Nullen', () async {
    expect(await settlements.today(), isEmpty);
    expect(figures(await settlements.of(shop.anna.id, name: 'Anna')), (
      'Anna',
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ));
    final none = await settlements.of(shop.anna.id, name: 'Anna');
    expect(none.staffId, shop.anna.id);

    // Nach dem Abschluss ebenso.
    await shop.sell('a');
    await shop.days.close(
      countedCents: 1820,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );
    expect(await settlements.today(), isEmpty);
    expect(figures(await settlements.of(shop.anna.id, name: 'Anna')), (
      'Anna',
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ));

    // Ein offener Tag, an dem die Person nichts hat.
    await shop.receipts.finalizeCashSale(
      saleId: 'b',
      cart: cartCard,
      givenCents: 1000,
      staff: shop.chef,
    );
    expect(figures(await settlements.of(ben.id, name: 'Ben')), (
      'Ben',
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ));
  });

  test('nach dem Abschluss: of() hat die offenen Tische der Person, alles '
      'Geld 0; today() bleibt leer', () async {
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    await shop.sell('a');
    await tableOrder(orders, number: 7, staff: shop.anna);
    await shop.days.close(
      countedCents: 1820,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );

    expect(await settlements.today(), isEmpty);
    expect(figures(await settlements.of(shop.anna.id, name: 'Anna')), (
      'Anna',
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      1,
      965,
    ));
    expect(figures(await settlements.of(ben.id, name: 'Ben')), (
      'Ben',
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ));
  });

  test('der Bon hinter einem Storno fehlt: der Storno zählt bei der Person, '
      'die storniert hat', () async {
    await shop.sell('a');
    final dayId = await shop.dayId();
    // Zwei Storno-Bons über 5,00 € bar vom Chef: einer zeigt auf keinen Bon,
    // einer auf einen Bon, den es in der Datenbank nicht gibt.
    Future<void> insertVoid(String id, int number, String? voids) async {
      await shop.db
          .into(shop.db.receiptRows)
          .insert(
            ReceiptRowsCompanion.insert(
              id: id,
              number: number,
              createdAt: shop.clock.now(),
              staffId: shop.chef.id,
              staffName: shop.chef.name,
              businessDayId: Value(dayId),
              kind: ReceiptKind.voided.name,
              voidsReceiptId: Value(voids),
              goodsCents: -500,
              depositCents: 0,
              totalCents: -500,
            ),
          );
      await shop.db
          .into(shop.db.paymentRows)
          .insert(
            PaymentRowsCompanion.insert(
              receiptId: id,
              kind: PaymentKind.cash.name,
              amountCents: -500,
              givenCents: 0,
              changeCents: 0,
            ),
          );
    }

    await insertVoid('s1', 101, null);
    await shop.db.customStatement('PRAGMA foreign_keys = OFF');
    await insertVoid('s2', 102, 'gibt-es-nicht');
    await shop.db.customStatement('PRAGMA foreign_keys = ON');

    final s = await byId();
    expect(figures(s[shop.anna.id]!), (
      'Anna',
      1,
      1820,
      0,
      0,
      1820,
      0,
      0,
      0,
      0,
      0,
    ));
    expect(figures(s[shop.chef.id]!), (
      'Chef',
      -2,
      -1000,
      0,
      0,
      -1000,
      0,
      2,
      1000,
      0,
      0,
    ));
    await sumIsDayClose();
  });

  test('eine gelöschte Person mit Bons steht weiter mit ihrem Namen '
      'da', () async {
    await shop.sell('a');
    await shop.sellCard('b', tipCents: 80);
    // Die Verwaltung löscht Anna; der Abgleich nimmt ihre Zeile weg.
    await (shop.db.delete(
      shop.db.staffRows,
    )..where((t) => t.id.equals(shop.anna.id))).go();
    expect([
      for (final s in await shop.staffRepo.all()) s.id,
    ], isNot(contains(shop.anna.id)));
    await shop.receipts.voidReceipt('a', staff: shop.chef);

    final all = await settlements.today();
    expect([for (final s in all) s.staffId], [shop.anna.id]);
    expect(figures(all.single), ('Anna', 1, 0, 965, 0, 965, 80, 1, 1820, 0, 0));
    await sumIsDayClose();
  });
}
