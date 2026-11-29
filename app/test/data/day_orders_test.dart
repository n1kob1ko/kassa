// Tagesabschluss mit offenen Bestellungen (Task 15): Zahl und Summe der
// offenen Bestellungen, was vor der Rechnung storniert wurde, und dass keine
// Summe des Tages sich ändert.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/day.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/period_report.dart';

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

  Future<void> close() =>
      shop.days.close(countedCents: 0, leftInDrawerCents: 0, staff: shop.chef);

  /// Die Zahlen des Tages, die mit Geld zu tun haben.
  List<Object> money(DaySummary s) => [
    s.receiptCount,
    s.cashReceiptCount,
    s.cardReceiptCount,
    s.revenueCents,
    s.cashRevenueCents,
    s.cardRevenueCents,
    s.depositCents,
    for (final t in s.taxLines) (t.rate, t.grossCents, t.netCents, t.taxCents),
    s.expectedCashCents,
  ];

  test('offener Tag mit Tisch 5 offen und 1 Cola storniert: openOrderCount 1, '
      'openOrderCents 21,55, cancelledBefore 1 Stück 3,15', () async {
    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    final s = (await shop.days.summary())!;
    expect(s.openOrderCount, 1);
    expect(s.openOrderCents, 2155);
    expect(s.cancelledBeforeUnits, 1);
    expect(s.cancelledBeforeCents, 315);
  });

  test('close hält Zahl und Summe fest; danach bezahlt: der beendete Tag '
      'zeigt weiter 1 und 21,55', () async {
    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    final dayId = await shop.dayId();
    await close();
    final row = await (shop.db.select(
      shop.db.businessDayRows,
    )..where((t) => t.id.equals(dayId))).getSingle();
    expect((row.openOrderCount, row.openOrderCents), (1, 2155));

    // Am nächsten Tag bezahlt: der neue Tag hat den Bon, der alte behält
    // seine Zahlen.
    shop.clock.value = shop.clock.value.add(const Duration(days: 1));
    final now = (await orders.find(tisch5Id))!;
    await shop.receipts.finalizeCashSale(
      saleId: 'b1',
      cart: billOf(now),
      givenCents: 2155,
      staff: shop.anna,
    );
    expect((await orders.find(tisch5Id))!.state, OrderState.closed);
    final closed = (await shop.days.lastClosedSummary())!;
    expect(closed.day.id, dayId);
    expect(closed.openOrderCount, 1);
    expect(closed.openOrderCents, 2155);
    expect(closed.cancelledBeforeUnits, 1);
    expect(closed.cancelledBeforeCents, 315);
    expect(closed.revenueCents, 0);

    final today = (await shop.days.summary())!;
    expect(today.openOrderCount, 0);
    expect(today.openOrderCents, 0);
    expect(today.revenueCents, 2155);
  });

  test('Umsatz, Bar, Karte, Steuer und Soll in der Lade sind mit und ohne '
      'offene Bestellung gleich', () async {
    await shop.days.setOpeningFloat(15000);
    await shop.sell('s1');
    await shop.sellCard('k1');
    final without = money((await shop.days.summary())!);

    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    final withOrder = (await shop.days.summary())!;
    expect(withOrder.openOrderCount, 1);
    expect(money(withOrder), without);

    await close();
    final closed = (await shop.days.lastClosedSummary())!;
    expect(money(closed), without);
    expect(closed.day.expectedCents, withOrder.expectedCashCents);
  });

  test('Storno nach dem Abschluss zählt zum neuen Tag', () async {
    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    final first = await shop.dayId();
    await close();
    // Kurz nach dem Abschluss, noch am selben Kalendertag: der Eintrag
    // gehört zum Tag, den er öffnet, nicht zu dem nach der Uhr.
    shop.clock.value = shop.clock.value.add(const Duration(minutes: 5));
    await cancelOne(orders, o, 'teigtaschen');
    final second = await shop.dayId();
    expect(second, isNot(first));

    final old = (await shop.days.lastClosedSummary())!;
    expect(old.day.id, first);
    expect((old.cancelledBeforeUnits, old.cancelledBeforeCents), (1, 315));
    final now = (await shop.days.summary())!;
    expect((now.cancelledBeforeUnits, now.cancelledBeforeCents), (1, 650));
    expect((now.openOrderCount, now.openOrderCents), (1, 1505));
  });

  test('Tag ohne Bestellungen: alle vier Zahlen 0', () async {
    await shop.sell('s1');
    for (final s in [
      (await shop.days.summary())!,
      await () async {
        await close();
        return (await shop.days.lastClosedSummary())!;
      }(),
    ]) {
      expect(
        [
          s.openOrderCount,
          s.openOrderCents,
          s.cancelledBeforeUnits,
          s.cancelledBeforeCents,
        ],
        [0, 0, 0, 0],
      );
    }
  });

  test('Monatsabrechnung rechnet cancelledBefore über die Kassentage, die im '
      'Monat begannen; die Summen bleiben', () async {
    shop.clock.value = DateTime(2026, 10, 31, 18);
    await shop.sell('s1');
    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    // Der Kassentag begann im Oktober; der Storno nach Mitternacht zählt zu
    // ihm, also zum Oktober.
    shop.clock.value = DateTime(2026, 11, 1, 0, 30);
    await cancelOne(orders, o, 'teigtaschen');
    await close();
    shop.clock.value = DateTime(2026, 11, 17, 11);
    final october = MonthRange(YearMonth(2026, 10), YearMonth(2026, 10));
    final r = await shop.periods.report(october);
    expect(r.cancelledBefore, (units: 2, cents: 965));
    expect(r.revenueCents, 1820);
  });

  test('ein Tag aus 1.12.0 ohne gespeicherte Zahlen: 0', () async {
    await shop.insertDay(
      'alt',
      DateTime(2026, 11, 16, 9),
      closedAt: DateTime(2026, 11, 16, 21),
    );
    final s = (await shop.days.lastClosedSummary())!;
    expect(s.day.id, 'alt');
    expect((s.openOrderCount, s.openOrderCents), (0, 0));
  });
}
