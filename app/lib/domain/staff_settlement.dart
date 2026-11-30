// Abrechnung je Person für den offenen Geschäftstag (Stufe 4a, Spec 5.5).
// Reines Dart.

/// Was eine Person heute kassiert hat und was bei ihr noch offen ist. Die
/// Zahlen kommen aus demselben Zählwerk wie der Tagesabschluss; Stornos sind
/// schon abgezogen.
class StaffSettlement {
  const StaffSettlement({
    required this.staffId,
    required this.staffName,
    this.receiptCount = 0,
    this.cashCents = 0,
    this.cardCents = 0,
    this.voucherCents = 0,
    this.cardTipCents = 0,
    this.voidCount = 0,
    this.voidedCents = 0,
    this.openCount = 0,
    this.openCents = 0,
  });

  final String staffId;
  final String staffName;

  /// Verkaufs-Bons minus Storno-Bons (`ReceiptTally.count`).
  final int receiptCount;

  /// Bar und Karte ohne Trinkgeld, Gutschein-Zahlungen
  /// (`ReceiptTally.cashCents`, `cardCents`, `voucherPaidCents`).
  final int cashCents;
  final int cardCents;
  final int voucherCents;

  /// Bar plus Karte plus Gutschein.
  int get totalCents => cashCents + cardCents + voucherCents;

  /// Trinkgeld über Karte, wie im Tagesabschluss je Person (`tipsByStaff`).
  final int cardTipCents;

  /// Anzahl der Stornos ihrer Bons und deren Summe (positiv), nur zur
  /// Auskunft: oben ist das schon abgezogen.
  final int voidCount;
  final int voidedCents;

  /// Ihre offenen Bestellungen (nach der zuständigen Person) und deren
  /// offener Betrag.
  final int openCount;
  final int openCents;
}

/// Bar, oder Bar minus Trinkgeld über Karte (bei [tipPayoutCash]), nie unter 0.
int settlementCashDue(StaffSettlement s, {required bool tipPayoutCash}) {
  if (!tipPayoutCash) return s.cashCents;
  final due = s.cashCents - s.cardTipCents;
  return due < 0 ? 0 : due;
}

/// Was der Person noch zusteht, wenn das Trinkgeld höher ist als Bar; sonst 0.
int settlementTipStillOwed(StaffSettlement s, {required bool tipPayoutCash}) {
  if (!tipPayoutCash) return 0;
  final owed = s.cardTipCents - s.cashCents;
  return owed > 0 ? owed : 0;
}
