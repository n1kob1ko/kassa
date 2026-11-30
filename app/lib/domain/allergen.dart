// Allergene (Stufe 3b, Spec 5.3, 5.5): die 14 Buchstaben der
// Allergeninformationsverordnung und wie die Kassa sie am Artikel speichert.
// Reines Dart, ohne Flutter und ohne Datenbank.

import 'dart:convert' show jsonEncode;

import 'catalog.dart' show Item;

/// Die Buchstaben in ihrer festen Reihenfolge.
const allergenLetters = [
  'A',
  'B',
  'C',
  'D',
  'E',
  'F',
  'G',
  'H',
  'L',
  'M',
  'N',
  'O',
  'P',
  'R',
];

/// Die deutschen Namen; der Buchstabe steht in jeder Sprache beim Namen.
const allergenNamesDe = {
  'A': 'Glutenhaltiges Getreide',
  'B': 'Krebstiere',
  'C': 'Ei',
  'D': 'Fisch',
  'E': 'Erdnuss',
  'F': 'Soja',
  'G': 'Milch oder Laktose',
  'H': 'Schalenfrüchte',
  'L': 'Sellerie',
  'M': 'Senf',
  'N': 'Sesam',
  'O': 'Sulfite',
  'P': 'Lupinen',
  'R': 'Weichtiere',
};

// Die Allergene eines Artikels: null = nicht erfasst, leere Menge = keine.

/// [letters] in der Reihenfolge von [allergenLetters]; Unbekanntes fällt weg.
List<String> sortedAllergens(Set<String> letters) => [
  for (final l in allergenLetters)
    if (letters.contains(l)) l,
];

/// Der Text für die Datenbank: `null` bleibt `null`, die leere Menge wird
/// `''`, sonst die Buchstaben sortiert mit Komma (`{G, A}` → `'A,G'`).
String? encodeAllergens(Set<String>? letters) =>
    letters == null ? null : sortedAllergens(letters).join(',');

/// Liest den Text aus der Datenbank. Wirft nie: `null` ist nicht erfasst,
/// `''` (auch nur Leerzeichen) ist keine; unbekannte Buchstaben fallen weg.
/// Steht Text da, aber kein einziger bekannter Buchstabe, ist es nicht erfasst
/// (`null`): "keine" kommt nur aus dem leeren Text.
Set<String>? decodeAllergens(String? stored) {
  if (stored == null) return null;
  final parts = {for (final p in stored.split(',')) p.trim()};
  final known = {
    for (final l in allergenLetters)
      if (parts.contains(l)) l,
  };
  if (known.isEmpty && stored.trim().isNotEmpty) return null;
  return known;
}

/// Ist bei irgendeinem Artikel von [items] etwas erfasst (Buchstaben oder
/// "keine")? Nur dann zeigen das Blatt "Ausverkauft" und "Artikel" etwas zu
/// den Allergenen; sonst ist die Kassa wie in 1.14.0.
bool anyAllergensRecorded(Iterable<Item> items) =>
    items.any((i) => i.allergens != null);

/// Die Buchstaben zum Lesen: `'A, C, G'`.
String allergenLettersText(Set<String> letters) =>
    sortedAllergens(letters).join(', ');

/// Der Wert des Schlüssels `allergene` aus der Speisekarten-Datei: ein Text
/// (`"A, C, G"`; Komma, Strichpunkt oder Leerzeichen trennen, klein
/// geschrieben geht) oder eine Liste von Texten, je Eintrag ein Buchstabe.
/// `""`, `"keine"` (ohne Rücksicht auf Groß und Klein) und `[]` ergeben die
/// leere Menge. Wirft [FormatException] mit dem unbekannten Stück als
/// `message`; ein Wert, der weder Text noch Liste ist, und ein Eintrag der
/// Liste, der kein Text ist, gelten selbst als Stück (als JSON).
Set<String> parseAllergenInput(Object raw) {
  final List<String> pieces;
  if (raw is String) {
    final text = raw.trim();
    if (text.toLowerCase() == 'keine') return {};
    pieces = [
      for (final p in text.split(RegExp(r'[,;\s]+')))
        if (p.isNotEmpty) p,
    ];
  } else if (raw is List) {
    pieces = [
      for (final p in raw)
        if (p is String)
          p.trim()
        else
          throw FormatException(jsonEncode(p)),
    ];
  } else {
    throw FormatException(jsonEncode(raw));
  }
  final letters = <String>{};
  for (final p in pieces) {
    final letter = p.toUpperCase();
    if (!allergenLetters.contains(letter)) throw FormatException(p);
    letters.add(letter);
  }
  return letters;
}
