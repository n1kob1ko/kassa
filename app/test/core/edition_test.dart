import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/edition.dart';

void main() {
  test('KASSA_EDITION: leer und Unbekanntes ist all', () {
    expect(AppEdition.parse(''), AppEdition.all);
    expect(AppEdition.parse('handel'), AppEdition.all);
    expect(AppEdition.parse('imbiss'), AppEdition.imbiss);
    expect(AppEdition.parse(' Gastro '), AppEdition.gastro);
  });

  test('nur die Imbisskasse hat Lager, nur Gastro startet auf Restaurant', () {
    expect(AppEdition.imbiss.hasStock, isTrue);
    expect(AppEdition.gastro.hasStock, isFalse);
    expect(AppEdition.all.hasStock, isFalse);
    expect(AppEdition.imbiss.imbissOnly, isTrue);
    expect(AppEdition.all.imbissOnly, isFalse);
    expect(AppEdition.gastro.startsAsRestaurant, isTrue);
    expect(AppEdition.imbiss.startsAsRestaurant, isFalse);
  });

  test('ohne Angabe beim Bauen ist die Ausgabe all', () {
    expect(buildEdition, AppEdition.all);
  });
}
