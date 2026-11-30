// Stufe 4a: "Bar abzugeben" und was der Person an Trinkgeld noch zusteht
// (Spec 5.5).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/staff_settlement.dart';

void main() {
  StaffSettlement anna({required int cash, required int tip}) =>
      StaffSettlement(
        staffId: 'anna',
        staffName: 'Anna',
        receiptCount: 3,
        cashCents: cash,
        cardCents: 1500,
        voucherCents: 700,
        cardTipCents: tip,
      );

  test('settlementCashDue: aus = Bar; an = Bar minus Trinkgeld; nie unter 0, '
      'dann settlementTipStillOwed = der Rest', () {
    final s = anna(cash: 4000, tip: 320);
    expect(s.totalCents, 4000 + 1500 + 700);
    expect(settlementCashDue(s, tipPayoutCash: false), 4000);
    expect(settlementTipStillOwed(s, tipPayoutCash: false), 0);
    expect(settlementCashDue(s, tipPayoutCash: true), 3680);
    expect(settlementTipStillOwed(s, tipPayoutCash: true), 0);

    // Gleich viel: nichts abzugeben, nichts offen.
    final even = anna(cash: 320, tip: 320);
    expect(settlementCashDue(even, tipPayoutCash: true), 0);
    expect(settlementTipStillOwed(even, tipPayoutCash: true), 0);

    // Trinkgeld höher als Bar: 0 abzugeben, der Rest steht ihr noch zu.
    final more = anna(cash: 100, tip: 420);
    expect(settlementCashDue(more, tipPayoutCash: false), 100);
    expect(settlementTipStillOwed(more, tipPayoutCash: false), 0);
    expect(settlementCashDue(more, tipPayoutCash: true), 0);
    expect(settlementTipStillOwed(more, tipPayoutCash: true), 320);

    // Ohne Trinkgeld ändert der Schalter nichts.
    final none = anna(cash: 2500, tip: 0);
    expect(settlementCashDue(none, tipPayoutCash: true), 2500);
    expect(settlementTipStillOwed(none, tipPayoutCash: true), 0);
  });

  test('Bar unter 0 (nur Pfand bar ausbezahlt): nichts abzugeben, es steht '
      'nie mehr zu als das Trinkgeld', () {
    final noTip = anna(cash: -75, tip: 0);
    expect(settlementCashDue(noTip, tipPayoutCash: false), 0);
    expect(settlementTipStillOwed(noTip, tipPayoutCash: false), 0);
    expect(settlementCashDue(noTip, tipPayoutCash: true), 0);
    expect(settlementTipStillOwed(noTip, tipPayoutCash: true), 0);

    final tip = anna(cash: -75, tip: 320);
    expect(settlementCashDue(tip, tipPayoutCash: false), 0);
    expect(settlementTipStillOwed(tip, tipPayoutCash: false), 0);
    expect(settlementCashDue(tip, tipPayoutCash: true), 0);
    expect(settlementTipStillOwed(tip, tipPayoutCash: true), 320);
  });

  test('ohne Zahlen: lauter Nullen', () {
    const s = StaffSettlement(staffId: 'ben', staffName: 'Ben');
    expect(
      (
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
      ),
      (0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    );
    expect(settlementCashDue(s, tipPayoutCash: true), 0);
    expect(settlementTipStillOwed(s, tipPayoutCash: true), 0);
  });
}
