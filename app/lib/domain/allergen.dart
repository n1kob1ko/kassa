// Allergene (Stufe 3b, Spec 5.3, 5.5): die 14 Buchstaben der
// Allergeninformationsverordnung und wie die Kassa sie am Artikel speichert.
// Reines Dart, ohne Flutter und ohne Datenbank.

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
/// `''` ist keine; unbekannte Buchstaben fallen weg.
Set<String>? decodeAllergens(String? stored) {
  if (stored == null) return null;
  final parts = {for (final p in stored.split(',')) p.trim()};
  return {
    for (final l in allergenLetters)
      if (parts.contains(l)) l,
  };
}

/// Die Buchstaben zum Lesen: `'A, C, G'`.
String allergenLettersText(Set<String> letters) =>
    sortedAllergens(letters).join(', ');
