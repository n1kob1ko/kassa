// Lager der Imbisskasse (1.23.0): Waren, Bestand, Nachkaufen. Reines Dart.
// Mengen sind ganze Tausendstel der Einheit (1 Stück = 1000, 120 g = 120 bei
// der Einheit kg, 330 ml = 330 bei Liter). Siehe
// docs/superpowers/specs/2027-01-01-imbiss-gastro-lager-design.md.

import '../core/money.dart' show groupThousands;

enum StockUnit {
  piece,
  kg,
  liter;

  /// Unbekanntes ergibt Stück.
  static StockUnit fromWire(String s) =>
      values.where((u) => u.name == s).firstOrNull ?? piece;

  /// Rezeptmengen gibt man bei kg und Liter in g und ml ein.
  bool get recipeInThousandths => this != piece;
}

/// Wie eine Bewegung entstand.
enum StockMoveKind {
  sale,
  void_,
  delivery,
  count,
  waste;

  String get wire => this == void_ ? 'void' : name;

  static StockMoveKind fromWire(String s) =>
      s == 'void' ? void_ : values.firstWhere((k) => k.name == s);
}

/// Wem ein Rezept gehört: einem Artikel oder einer Option einer Auswahl.
enum RecipeOwner { item, option }

class StockItem {
  const StockItem({
    required this.id,
    required this.name,
    required this.unit,
    this.minMilli,
    this.targetMilli,
    this.packMilli,
    required this.position,
  });

  final String id;
  final String name;
  final StockUnit unit;

  /// Mindestbestand; bei diesem Bestand oder darunter steht die Ware auf der
  /// Liste "Nachkaufen". `null`: erst, wenn sie leer ist.
  final int? minMilli;

  /// "Auffüllen bis".
  final int? targetMilli;

  /// Gebinde, z. B. Kiste à 24 (24000).
  final int? packMilli;
  final int position;
}

enum StockStatus { empty, low, ok }

/// Eine Ware mit ihrem Bestand.
class StockLevel {
  const StockLevel({
    required this.item,
    required this.milli,
    this.hasMoves = false,
  });

  final StockItem item;
  final int milli;

  /// Ob es schon eine Bewegung gibt (dann bleibt die Einheit fest).
  final bool hasMoves;

  StockStatus get status {
    if (milli <= 0) return StockStatus.empty;
    final min = item.minMilli;
    if (min != null && milli <= min) return StockStatus.low;
    return StockStatus.ok;
  }

  bool get onShoppingList => status != StockStatus.ok;

  /// Wie viel zu kaufen ist: bis "Auffüllen bis", ohne es bis zum Doppelten
  /// des Mindestbestands, ohne beides ein Gebinde; mit Gebinde aufgerundet
  /// auf ganze Gebinde. `null`, wenn nichts zu kaufen ist oder keine Menge
  /// bekannt ist.
  int? get buyMilli {
    if (!onShoppingList) return null;
    final pack = item.packMilli;
    final min = item.minMilli;
    final goal = item.targetMilli ?? (min == null ? null : 2 * min) ?? pack;
    if (goal == null) return null;
    final need = goal - milli;
    if (need <= 0) return pack;
    if (pack == null || pack <= 0) return need;
    return ((need + pack - 1) ~/ pack) * pack;
  }

  /// Ganze Gebinde in [buyMilli]; `null` ohne Gebinde.
  int? get packsToBuy {
    final buy = buyMilli;
    final pack = item.packMilli;
    if (buy == null || pack == null || pack <= 0) return null;
    return buy ~/ pack;
  }
}

/// Das Zeichen hinter einer Menge. Nur "Stück" hängt an der Sprache.
enum StockSymbol { piece, kg, g, liter, ml }

/// Eine Menge zum Anzeigen: Zahl (mit Komma und Tausenderpunkt) und Zeichen.
class StockAmountText {
  const StockAmountText(this.number, this.symbol);

  final String number;
  final StockSymbol symbol;
}

/// [milli] in der Einheit [unit]: Stück immer in Stück; kg und Liter ab 1 in
/// kg und l, darunter in g und ml.
StockAmountText stockAmountText(int milli, StockUnit unit) {
  final sign = milli < 0 ? '−' : '';
  final abs = milli.abs();
  switch (unit) {
    case StockUnit.piece:
      return StockAmountText('$sign${_decimal(abs)}', StockSymbol.piece);
    case StockUnit.kg:
      return abs >= 1000
          ? StockAmountText('$sign${_decimal(abs)}', StockSymbol.kg)
          : StockAmountText('$sign$abs', StockSymbol.g);
    case StockUnit.liter:
      return abs >= 1000
          ? StockAmountText('$sign${_decimal(abs)}', StockSymbol.liter)
          : StockAmountText('$sign$abs', StockSymbol.ml);
  }
}

/// Tausendstel als Zahl mit Komma, ohne Nullen am Ende: 3250 → "3,25".
String _decimal(int milli) {
  final whole = groupThousands(milli ~/ 1000);
  var rest = (milli % 1000).toString().padLeft(3, '0');
  while (rest.endsWith('0')) {
    rest = rest.substring(0, rest.length - 1);
  }
  return rest.isEmpty ? whole : '$whole,$rest';
}

/// Eingabe einer Menge über das Zahlenfeld. [QuantityInput.inUnit]: in der
/// Einheit mit Komma und bis zu drei Stellen (3,25 kg). [QuantityInput.
/// inThousandths]: ganze Tausendstel ohne Komma (120 g). Unveränderlich.
class QuantityInput {
  const QuantityInput.inUnit({this.text = ''}) : decimals = 3;
  const QuantityInput.inThousandths({this.text = ''}) : decimals = 0;
  const QuantityInput._(this.text, this.decimals);

  final String text;
  final int decimals;

  static const maxIntDigits = 6;
  static final _digit = RegExp(r'^[0-9]$');

  bool get isEmpty => text.isEmpty;

  QuantityInput tap(String key) {
    if (key == 'back') {
      return text.isEmpty ? this : _copy(text.substring(0, text.length - 1));
    }
    if (key == ',') {
      if (decimals == 0 || text.contains(',')) return this;
      return _copy(text.isEmpty ? '0,' : '$text,');
    }
    if (!_digit.hasMatch(key)) return this;
    if (text == '0') return _copy(key);
    final comma = text.indexOf(',');
    if (comma >= 0) {
      if (text.length - comma - 1 >= decimals) return this;
    } else if (text.length >= maxIntDigits) {
      return this;
    }
    return _copy('$text$key');
  }

  /// Die Menge in Tausendsteln; leer ergibt 0.
  int get milli {
    if (text.isEmpty) return 0;
    if (decimals == 0) return int.parse(text);
    final comma = text.indexOf(',');
    final whole = comma < 0 ? text : text.substring(0, comma);
    final dec = comma < 0 ? '' : text.substring(comma + 1);
    return int.parse(whole.isEmpty ? '0' : whole) * 1000 +
        int.parse(dec.padRight(3, '0'));
  }

  QuantityInput _copy(String t) => QuantityInput._(t, decimals);
}
