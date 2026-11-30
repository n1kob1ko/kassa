// Die Texte der Allergene in der Bediensprache, für das Detail, das Blatt
// und die Liste unter "Artikel".

import '../domain/allergen.dart';
import '../l10n/generated/l10n.dart';

/// Der Name des Allergens [letter] ("A" bis "R") in der Bediensprache. Ein
/// unbekannter Buchstabe steht unverändert da.
String allergenName(L10n l, String letter) => switch (letter) {
  'A' => l.allergenNameA,
  'B' => l.allergenNameB,
  'C' => l.allergenNameC,
  'D' => l.allergenNameD,
  'E' => l.allergenNameE,
  'F' => l.allergenNameF,
  'G' => l.allergenNameG,
  'H' => l.allergenNameH,
  'L' => l.allergenNameL,
  'M' => l.allergenNameM,
  'N' => l.allergenNameN,
  'O' => l.allergenNameO,
  'P' => l.allergenNameP,
  'R' => l.allergenNameR,
  _ => letter,
};

/// Der Stand eines Artikels als Text: "Nicht erfasst" (null), "Keine" (leere
/// Menge) oder die Buchstaben ("A, C, G"). Wer die Buchstaben zeigt, stellt
/// sie von links nach rechts (`Ltr`), auch auf Arabisch.
String allergenStateText(L10n l, Set<String>? allergens) => switch (allergens) {
  null => l.allergenNotRecorded,
  final set when set.isEmpty => l.allergenNone,
  final set => allergenLettersText(set),
};
