// Setzt die Abrechnung einer Person (Stufe 4a, Spec 5.5) zu Druckzeilen fester
// Breite. Immer deutsch, auch wenn die Kassa eine andere Sprache spricht. Die
// Abrechnung ist kein Beleg: keine Nummer, keine Signatur, kein QR-Code, die
// Lade öffnet nicht. Reines Dart, ohne Flutter und ohne Datenbank. Sie rechnet
// nichts selbst: die Zahlen kommen fertig aus [StaffSettlement].

import 'business_info.dart';
import 'print_builder.dart';
import 'print_document.dart';
import 'report_layout.dart' show bonsText;
import 'staff_settlement.dart';

/// "1 Tisch", "3 Tische".
String _tablesText(int n) => n == 1 ? '1 Tisch' : '$n Tische';

/// Die Abrechnung für Papier mit [columns] Zeichen je Zeile: Betrieb,
/// "ABRECHNUNG", der Name, der Geschäftstag ([dayLabel], schon als Text) und
/// "Gedruckt: TT.MM.JJJJ hh:mm"; dann die Zeilen in der Reihenfolge der Spec
/// (Bons, Bar, Karte, Gutschein, Zusammen, Trinkgeld über Karte, "Storniert"
/// und "Noch offen" nur, wenn es sie gibt) und "Bar abzugeben" hervorgehoben.
/// Ist das Trinkgeld höher als Bar, steht darunter, was der Person noch
/// zusteht. Am Ende "Kein Beleg.".
List<PrintOp> layoutSettlement(
  StaffSettlement s, {
  required BusinessInfo business,
  required String dayLabel,
  required DateTime printedAt,
  required bool tipPayoutCash,
  required int columns,
}) {
  final b = PrintBuilder(columns);
  b.businessHead(business);
  b.blank();
  b.text('ABRECHNUNG', align: PrintAlign.center, bold: true);
  b.centered(s.staffName, bold: true);
  b.centered('Geschäftstag: $dayLabel');
  b.centered('Gedruckt: ${dateTimeText(printedAt)}');
  b.blank();
  b.row('Bons', '${s.receiptCount}');
  b.row('Bar', amount(s.cashCents));
  b.row('Karte', amount(s.cardCents));
  b.row('Gutschein', amount(s.voucherCents));
  b.row('Zusammen', amount(s.totalCents), bold: true);
  b.row('Trinkgeld über Karte', amount(s.cardTipCents));
  if (s.voidCount > 0) {
    b.row('Storniert (${bonsText(s.voidCount)})', amount(s.voidedCents));
  }
  if (s.openCount > 0) {
    b.row('Noch offen (${_tablesText(s.openCount)})', amount(s.openCents));
  }
  b.rule();
  b.row(
    'Bar abzugeben',
    amount(settlementCashDue(s, tipPayoutCash: tipPayoutCash)),
    bold: true,
    size: PrintSize.doubleHeight,
  );
  final owed = settlementTipStillOwed(s, tipPayoutCash: tipPayoutCash);
  if (owed > 0) {
    b.indented('${s.staffName} bekommt noch ${amount(owed)} € Trinkgeld.');
  }
  b.rule();
  b.centered('Kein Beleg.');
  b.ops
    ..add(const PrintFeed(3))
    ..add(const PrintCut());
  return b.ops;
}
