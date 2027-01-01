// Setzt die Einkaufsliste des Lagers (1.23.0) zu Druckzeilen fester Breite.
// Immer deutsch (wie die Allergenliste), kein Bon: keine Nummer, keine
// Signatur, die Lade öffnet nicht. Reines Dart.

import 'print_builder.dart';
import 'print_document.dart';
import 'stock.dart';

/// Eine Menge auf Deutsch: "12 Stk.", "3,25 kg", "120 g".
String stockAmountDe(int milli, StockUnit unit) {
  final t = stockAmountText(milli, unit);
  final symbol = switch (t.symbol) {
    StockSymbol.piece => 'Stk.',
    StockSymbol.kg => 'kg',
    StockSymbol.g => 'g',
    StockSymbol.liter => 'l',
    StockSymbol.ml => 'ml',
  };
  return '${t.number} $symbol';
}

/// Die Liste für Papier mit [columns] Zeichen: Name des Betriebs,
/// "Einkaufsliste", Datum, je Ware auf der Liste "Nachkaufen" links der Name,
/// rechts die Menge zum Kaufen (mit Gebinde "2 x 24 Stk."), darunter
/// eingerückt der Bestand. Ohne Ware: "Alles da.". Am Ende der Schnitt.
List<PrintOp> layoutShoppingList(
  List<StockLevel> levels, {
  required String businessName,
  required DateTime printedAt,
  required int columns,
}) {
  final b = PrintBuilder(columns);
  if (businessName.isNotEmpty) b.centered(businessName, bold: true);
  b.centered('Einkaufsliste', bold: true);
  b.centered('Stand: ${dateText(printedAt)}');
  b.rule();
  final due = [
    for (final l in levels)
      if (l.onShoppingList) l,
  ];
  if (due.isEmpty) b.text('Alles da.');
  for (final l in due) {
    final unit = l.item.unit;
    final buy = l.buyMilli;
    final packs = l.packsToBuy;
    final amount = buy == null
        ? '?'
        : packs != null
        ? '$packs x ${stockAmountDe(l.item.packMilli!, unit)}'
        : stockAmountDe(buy, unit);
    b.row(l.item.name, amount, bold: true);
    b.text('    Bestand: ${stockAmountDe(l.milli, unit)}');
  }
  b.ops
    ..add(const PrintFeed(3))
    ..add(const PrintCut());
  return b.ops;
}
