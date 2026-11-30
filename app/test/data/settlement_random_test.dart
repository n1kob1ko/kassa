// Stufe 4a: Die Abrechnungen aller Personen ergeben zusammen den
// Tagesabschluss (Spec 5.5), an 200 zufälligen Tagen mit Stornos über
// Personen und Tage.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/receipt_repository.dart';
import 'package:kassa/data/settlement_repository.dart';
import 'package:kassa/domain/cart.dart' show isReservedItemId;
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/staff_settlement.dart';

import '../support/random_cart.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;

  setUp(() async => shop = await TestShop.open());
  tearDown(() => shop.close());

  test('Summe aller Personen = Tagesabschluss: count, cashCents, cardCents, '
      'voucherPaidCents, cardTipCents, voidCount, voidedCents', () async {
    final random = Random(20261130);
    final settlements = SettlementRepository(shop.db);
    final ben = await shop.staffRepo.create(
      name: 'Ben',
      pin: '3333',
      role: StaffRole.staff,
    );
    final staff = [shop.anna, shop.chef, ben];
    T pick<T>(List<T> list) => list[random.nextInt(list.length)];

    // Bons, die sich noch stornieren lassen, auch von früheren Tagen.
    final voidable = <Receipt>[];
    final vouchers = <String>[];
    var crossDayVoids = 0, crossStaffVoids = 0, tips = 0, voucherPaid = 0;
    var n = 0;
    for (var day = 0; day < 200; day++) {
      final reason = 'Tag $day';
      final sales = 1 + random.nextInt(4);
      final todayIds = <String>{};
      for (var k = 0; k < sales; k++) {
        final who = pick(staff);
        var c = randomCart(random, withStufe1b: true);
        final all = catalogOf(c);
        await shop.catalogRepo.importCatalog(
          Catalog(
            business: all.business,
            categories: all.categories,
            items: [
              for (final i in all.items)
                if (!isReservedItemId(i.id)) i,
            ],
            templates: all.templates,
          ),
        );
        // Statt der erfundenen Gutscheine echte aus den Verkäufen davor.
        if (c.vouchers.isNotEmpty) {
          final count = c.vouchers.length;
          for (final v in [...c.vouchers]) {
            c = c.removeVoucher(v.voucherId);
          }
          for (final id in ([...vouchers]..shuffle(random)).take(count)) {
            final v = (await shop.vouchers.byId(id))!;
            if (v.balanceCents > 0) c = c.applyVoucher(applied(v));
          }
        }
        final p = c.pricing;
        final id = 'b${n++}';
        final Receipt r;
        if (p.totalCents < 0) {
          r = await shop.receipts.finalizePayout(
            saleId: id,
            cart: c,
            staff: who,
          );
        } else if (p.voucherCents > 0 && p.dueCents == 0) {
          r = await shop.receipts.finalizeVoucherSale(
            saleId: id,
            cart: c,
            staff: who,
          );
        } else if (random.nextInt(3) == 0 && p.dueCents >= 2) {
          final tip = random.nextBool() ? random.nextInt(300) : 0;
          if (tip > 0) tips++;
          r = await shop.receipts.finalizeCardSale(
            saleId: id,
            cart: c,
            staff: who,
            provider: 'sumup',
            cashPartCents: random.nextBool() ? p.dueCents ~/ 2 : 0,
            tipCents: tip,
          );
        } else {
          r = await shop.receipts.finalizeCashSale(
            saleId: id,
            cart: c,
            givenCents: p.dueCents + random.nextInt(500),
            staff: who,
          );
        }
        if (p.voucherCents > 0) voucherPaid++;
        vouchers.addAll([for (final s in r.soldVouchers) s.voucherId]);
        voidable.add(r);
        todayIds.add(r.id);
      }

      // 0 bis 2 Stornos durch irgendwen, auch für Bons früherer Tage.
      for (var k = random.nextInt(3); k > 0 && voidable.isNotEmpty; k--) {
        final r = voidable.removeAt(random.nextInt(voidable.length));
        final who = pick(staff);
        try {
          await shop.receipts.voidReceipt(r.id, staff: who);
        } on VoucherSaleRedeemedException {
          continue;
        }
        if (!todayIds.contains(r.id)) crossDayVoids++;
        if (who.id != r.staffId) crossStaffVoids++;
      }

      final all = await settlements.today();
      final s = (await shop.days.summary())!;
      int sum(int Function(StaffSettlement) f) =>
          all.fold(0, (a, x) => a + f(x));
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
        reason: reason,
      );
      // Jede Person einmal, nach Name; of() gibt dieselben Zahlen.
      expect(
        [for (final x in all) x.staffName],
        [
          for (final x in staff)
            if (all.any((y) => y.staffId == x.id)) x.name,
        ]..sort(),
        reason: reason,
      );
      final one = all[random.nextInt(all.length)];
      final again = await settlements.of(one.staffId, name: '?');
      expect(
        (again.staffName, again.receiptCount, again.cashCents),
        (one.staffName, one.receiptCount, one.cashCents),
        reason: reason,
      );

      await shop.days.close(
        countedCents: max(0, s.expectedCashCents),
        leftInDrawerCents: 0,
        staff: shop.chef,
      );
      shop.clock.value = shop.clock.value.add(const Duration(days: 1));
    }
    // Damit der Test etwas prüft: jede Art kam vor.
    expect(crossDayVoids, greaterThan(10));
    expect(crossStaffVoids, greaterThan(10));
    expect(tips, greaterThan(10));
    expect(voucherPaid, greaterThan(5));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
