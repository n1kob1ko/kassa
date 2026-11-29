// Der Name einer Station in der Bediensprache, für Hinweise und Tasten.
// (Der Zettel der Station trägt ihren Namen in der Sprache der Station, siehe
// `kitchen_texts.dart`.)

import '../domain/station.dart';
import '../l10n/generated/l10n.dart';

/// "Küche", "Bar", "Kalte Küche" … für die Station [key] in der Bediensprache.
/// Ein unbekannter Schlüssel steht unverändert da.
String stationName(L10n l, String key) => switch (key) {
  kitchenStation => l.stationKitchen,
  'bar' => l.stationBar,
  'schank' => l.stationSchank,
  'grill' => l.stationGrill,
  'pizza' => l.stationPizza,
  'sushi' => l.stationSushi,
  'cold' => l.stationCold,
  'dessert' => l.stationDessert,
  'kitchen2' => l.stationKitchen2,
  _ => key,
};

/// Die Namen von [keys], nach dem Namen geordnet und durch Komma getrennt:
/// "Bar, Küche".
String stationNames(L10n l, Iterable<String> keys) =>
    ([for (final k in keys) stationName(l, k)]..sort()).join(', ');
