// Setzt die Allergenliste (Stufe 3b, Spec 5.3) zu Druckzeilen fester Breite.
// Immer deutsch, auch wenn die Kassa eine andere Sprache spricht. Die Liste
// ist kein Bon: keine Nummer, keine Signatur, kein QR-Code, die Lade
// öffnet nicht. Reines Dart, ohne Flutter und ohne Datenbank.

import 'allergen.dart';
import 'catalog.dart';
import 'print_builder.dart';
import 'print_document.dart';

const String _heading = 'Allergeninformation gemäß Codex-Empfehlung';

/// Einrückung der Folgezeilen.
const String _indent = '    ';

/// Die Liste für Papier mit [columns] Zeichen je Zeile: Name des Betriebs,
/// "Stand: TT.MM.JJJJ" ([printedAt]), die Überschrift, die Legende der 14
/// Buchstaben und je Kategorie ihr Name mit den Artikeln darunter. Neben
/// jedem Artikel stehen rechts seine Buchstaben ("A, F, N"), "keine" oder
/// "nicht erfasst". Aufgeführt sind nur Artikel im Verkauf (je Kategorie in
/// der Reihenfolge der Speisekarte); eine Kategorie ohne solche Artikel
/// fehlt. Am Ende der Schnitt.
List<PrintOp> layoutAllergenList(
  Catalog catalog, {
  required DateTime printedAt,
  required int columns,
}) {
  final b = PrintBuilder(columns);
  b.centered(catalog.business.name, bold: true);
  b.centered('Stand: ${dateText(printedAt)}');
  b.blank();
  b.centered(_heading, bold: true);
  b.rule();
  for (final letter in allergenLetters) {
    final lines = wrapText(
      printable('$letter  ${allergenNamesDe[letter]}'),
      columns,
      columns - _indent.length,
    );
    b.text(lines.first);
    for (final line in lines.skip(1)) {
      b.text(_indent + line);
    }
  }
  for (final category in catalog.categories) {
    final items = [
      for (final i in catalog.items)
        if (i.categoryId == category.id && i.inSale) i,
    ];
    if (items.isEmpty) continue;
    b.rule();
    for (final line in wrapText(printable(category.name), columns, columns)) {
      b.text(line, bold: true);
    }
    for (final item in items) {
      _itemRow(b, item);
    }
  }
  b.ops
    ..add(const PrintFeed(3))
    ..add(const PrintCut());
  return b.ops;
}

/// Eine Zeile: links der Name, rechts der Stand. Der Name bricht um, die
/// Buchstaben bleiben ganz. Sind es so viele Buchstaben, dass fast nichts
/// neben dem Namen Platz hat, stehen sie eingerückt unter dem Namen.
void _itemRow(PrintBuilder b, Item item) {
  final state = switch (item.allergens) {
    null => 'nicht erfasst',
    final set when set.isEmpty => 'keine',
    final set => allergenLettersText(set),
  };
  final room = b.columns - state.length - 1;
  if (room >= 16) return b.row(item.name, state);
  final name = wrapText(
    printable(item.name),
    b.columns,
    b.columns - _indent.length,
  );
  b.text(name.first);
  for (final line in name.skip(1)) {
    b.text(_indent + line);
  }
  for (final line in wrapText(
    state,
    b.columns - _indent.length,
    b.columns - _indent.length,
  )) {
    b.text(_indent + line);
  }
}
