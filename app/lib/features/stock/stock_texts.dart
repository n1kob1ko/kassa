// Texte des Lagers (1.23.0): Mengen mit Zeichen, Namen der Einheiten.

import 'package:material_ui/material_ui.dart';

import '../../core/money.dart' show groupThousands;
import '../../domain/stock.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';

/// Das Zeichen hinter einer Menge; nur "Stk." hängt an der Sprache.
String stockSymbolText(L10n l, StockSymbol s) => switch (s) {
  StockSymbol.piece => l.stockSymbolPiece,
  StockSymbol.kg => 'kg',
  StockSymbol.g => 'g',
  StockSymbol.liter => 'l',
  StockSymbol.ml => 'ml',
};

/// "12 Stk.", "3,25 kg", "120 g"; in Sprachen von rechts nach links als
/// Block von links nach rechts.
String stockAmount(BuildContext context, int milli, StockUnit unit) {
  final t = stockAmountText(milli, unit);
  return ltrIsolate(
    context,
    '${t.number} ${stockSymbolText(L10n.of(context), t.symbol)}',
  );
}

String stockUnitName(L10n l, StockUnit u) => switch (u) {
  StockUnit.piece => l.stockUnitPiece,
  StockUnit.kg => l.stockUnitKg,
  StockUnit.liter => l.stockUnitLiter,
};

/// Das Zeichen, in dem man eine Menge der Einheit [u] eingibt: in der
/// Einheit (Stk., kg, l) oder bei Rezepten in g und ml.
String stockEntrySymbol(L10n l, StockUnit u, {required bool recipe}) =>
    switch (u) {
      StockUnit.piece => l.stockSymbolPiece,
      StockUnit.kg => recipe ? 'g' : 'kg',
      StockUnit.liter => recipe ? 'ml' : 'l',
    };

/// Eine Rezeptmenge: bei Stück in Stück ("0,5 Stk."), bei kg und Liter immer
/// in g und ml ("1.200 g").
String recipeAmount(BuildContext context, int milli, StockUnit unit) {
  if (unit == StockUnit.piece) return stockAmount(context, milli, unit);
  final symbol = stockEntrySymbol(L10n.of(context), unit, recipe: true);
  return ltrIsolate(context, '${groupThousands(milli)} $symbol');
}

/// Die Menge zum Kaufen: mit Gebinde "2 × 24 Stk. (48 Stk.)", sonst die
/// Menge; leer ohne Menge.
String buyText(BuildContext context, StockLevel level) {
  final buy = level.buyMilli;
  if (buy == null) return '';
  final unit = level.item.unit;
  final packs = level.packsToBuy;
  final total = stockAmount(context, buy, unit);
  if (packs == null) return total;
  final pack = stockAmount(context, level.item.packMilli!, unit);
  return ltrIsolate(context, '$packs × $pack ($total)');
}
