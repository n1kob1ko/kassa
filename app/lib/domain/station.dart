// Stationen der Küche (Stufe 3a): wohin der Zettel einer Zeile geht.
// Reine Regeln ohne Datenbank; welche Stationen es gibt und was sie drucken,
// steht in den Einstellungen (`data/station_settings.dart`).

/// Die Küche: die Station, die es immer gibt und der alles gehört, was keine
/// andere Station und kein "Kein Zettel" trägt.
const kitchenStation = 'kitchen';

/// Höchstens so viele Stationen, mit der Küche (also die Küche und drei
/// weitere).
const maxStations = 4;

/// Die Schlüssel der weiteren Stationen, die man anlegen kann.
const stationKeys = [
  'bar',
  'schank',
  'grill',
  'pizza',
  'sushi',
  'cold',
  'dessert',
  'kitchen2',
];

/// Ob [key] die Küche oder eine der weiteren Stationen ist.
bool isStationKey(String key) =>
    key == kitchenStation || stationKeys.contains(key);

/// Die Reihenfolge der Zettel eines Eintrags: die Küche zuerst, dann die
/// übrigen Stationen nach Schlüssel.
int compareStations(String a, String b) {
  if (a == b) return 0;
  if (a == kitchenStation) return -1;
  if (b == kitchenStation) return 1;
  return a.compareTo(b);
}

/// Wer druckt, und welche Kategorie zu welcher Station gehört.
class StationRouting {
  const StationRouting({
    required this.printing,
    this.categoryStations = const {},
    this.skipCategories = const {},
  });

  /// Das Verhalten von 1.13.0: nur die Küche, an oder aus.
  factory StationRouting.legacy({
    required bool kitchenOn,
    required Set<String> skipCategories,
  }) => StationRouting(
    printing: kitchenOn ? const {kitchenStation} : const {},
    skipCategories: skipCategories,
  );

  /// Die Stationen, die gerade drucken.
  final Set<String> printing;

  /// Kategorie → weitere Station.
  final Map<String, String> categoryStations;

  /// Die Kategorien mit "Kein Zettel".
  final Set<String> skipCategories;

  /// Die Station der Kategorie nach Spec 5.4, ohne Rücksicht darauf, ob sie
  /// druckt: ein Eintrag in [categoryStations], sonst leer bei "Kein Zettel",
  /// sonst die Küche.
  String assigned(String categoryId) =>
      categoryStations[categoryId] ??
      (skipCategories.contains(categoryId) ? '' : kitchenStation);

  /// Die Station, zu der eine neue Zeile gehört: [assigned], wenn diese
  /// Station druckt, sonst leer. Reservierte Artikel (freier Betrag, Pfand
  /// zurück, Gutschein) gehören nie zu einer Station.
  String stationOf(String categoryId, {bool reserved = false}) {
    if (reserved) return '';
    final station = assigned(categoryId);
    return printing.contains(station) ? station : '';
  }
}
