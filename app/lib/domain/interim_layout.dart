// Setzt die Zwischenrechnung einer Bestellung (Spec 5.7) zu Druckzeilen
// fester Breite. Immer deutsch, auch wenn die Kassa eine andere Sprache
// spricht (wie der Kundenbon). Reines Dart, ohne Flutter und ohne
// Datenbank.

import 'business_info.dart';
import 'order.dart';
import 'order_line_snapshot.dart';
import 'print_builder.dart';
import 'print_document.dart';

/// Steht groß oben und unten: der Zettel ist kein Beleg. Passt er nicht in
/// eine Zeile, steht jeder Satz in seiner eigenen.
const List<String> _title = ['Zwischenrechnung.', 'Keine Rechnung.'];

String _optionText(OrderOptionSnapshot o) {
  if (o.surchargeCents == 0) return o.name;
  final sign = o.surchargeCents > 0 ? '+' : '';
  return '${o.name} ($sign${amount(o.surchargeCents)})';
}

/// Die Zwischenrechnung von [order] für Papier mit [columns] Zeichen je
/// Zeile: Kopf des Betriebs, groß "Zwischenrechnung. Keine Rechnung.", der
/// Name der Bestellung ("Tisch 5"), [printedAt], alle offenen Zeilen mit
/// Menge, Optionen und Betrag (ohne Pfand, wie am Bon), das Pfand, die Summe
/// (offene Stück, vor Rabatt) und unten noch einmal groß der Titel.
///
/// Keine Bon-Nummer, kein QR-Code, keine Signatur, keine Steuer, keine
/// Kassen-ID, keine UID und kein Schlusstext des Bons.
List<PrintOp> layoutInterimBill(
  Order order, {
  required BusinessInfo business,
  required int columns,
  required DateTime printedAt,
}) {
  final b = PrintBuilder(columns);
  void big(String s) {
    for (final line in wrapText(printable(s), columns, columns)) {
      b.text(
        line,
        align: PrintAlign.center,
        bold: true,
        size: PrintSize.doubleHeight,
      );
    }
  }

  void title() {
    final whole = _title.join(' ');
    if (whole.length <= columns) return big(whole);
    _title.forEach(big);
  }

  // 1. Kopf
  b.businessHead(business);
  b.rule();
  title();
  b.blank();
  big(order.nameDe);
  b.centered(dateTimeText(printedAt));
  b.rule();

  // 2. Offene Zeilen
  for (final line in order.openLines) {
    final quantity = line.openQuantity;
    final s = line.snapshot;
    final info = s.info;
    final label = info == null || info.isEmpty ? s.name : '${s.name} $info';
    b.row('$quantity x $label', amount(line.openGoodsCents));
    if (quantity > 1) b.indented('je ${amount(line.unitPriceCents)}');
    for (final o in s.options) {
      b.indented(_optionText(o));
    }
  }

  // 3. Pfand und Summe
  b.rule();
  final deposit = order.openDepositCents;
  if (deposit != 0) b.row('Pfand', amount(deposit));
  b.row(
    'SUMME EUR',
    amount(order.openCents),
    bold: true,
    size: PrintSize.doubleHeight,
  );
  b.rule();

  // 4. Noch einmal der Titel, dann das Ende
  title();
  b.ops
    ..add(const PrintFeed(3))
    ..add(const PrintCut());
  return b.ops;
}
