import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/allergen.dart';

void main() {
  test('encode: null → null, {} → "", {G, A, C} → "A,C,G"', () {
    expect(encodeAllergens(null), isNull);
    expect(encodeAllergens(const {}), '');
    expect(encodeAllergens(const {'G', 'A', 'C'}), 'A,C,G');
    expect(encodeAllergens(const {'R', 'L', 'H'}), 'H,L,R');
  });

  test('decode: null → null, "" → {}, "A,C,G" → {A, C, G}, "A,X,g" → '
      '{A}', () {
    expect(decodeAllergens(null), isNull);
    expect(decodeAllergens(''), isEmpty);
    expect(decodeAllergens(''), isNotNull);
    expect(decodeAllergens('A,C,G'), {'A', 'C', 'G'});
    expect(decodeAllergens('A,X,g'), {'A'});
    // Nur Leerzeichen zählen als leer; Text ohne einen bekannten Buchstaben
    // ist nicht erfasst, nie "keine".
    expect(decodeAllergens(' '), isNotNull);
    expect(decodeAllergens(' '), isEmpty);
    expect(decodeAllergens('X'), isNull);
    expect(decodeAllergens('X,Y'), isNull);
    expect(decodeAllergens('A,X'), {'A'});
    expect(decodeAllergens(',,'), isNull);
    // Hin und zurück bleibt jeder Zustand.
    for (final s in const <Set<String>?>[
      null,
      {},
      {'A'},
      {'A', 'F', 'N'},
    ]) {
      expect(decodeAllergens(encodeAllergens(s)), s, reason: '$s');
    }
  });

  test('es sind 14 Buchstaben und zu jedem ein deutscher Name', () {
    expect(allergenLetters, hasLength(14));
    expect(allergenLetters.join(), 'ABCDEFGHLMNOPR');
    expect(allergenNamesDe.keys.toList(), allergenLetters);
    for (final l in allergenLetters) {
      expect(allergenNamesDe[l], isNotEmpty, reason: l);
    }
    expect(allergenNamesDe['G'], 'Milch oder Laktose');
  });

  test('sortiert und als Text', () {
    expect(sortedAllergens(const {'N', 'A', 'F', 'X'}), ['A', 'F', 'N']);
    expect(allergenLettersText(const {'G', 'C', 'A'}), 'A, C, G');
    expect(allergenLettersText(const {}), '');
  });
}
