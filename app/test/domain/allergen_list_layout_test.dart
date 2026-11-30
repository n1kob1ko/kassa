// Die gedruckte Allergenliste (Stufe 3b, Task 10, Spec 5.3): immer deutsch,
// kein Bon, 48 und 32 Spalten.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/allergen.dart';
import 'package:kassa/domain/allergen_list_layout.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/print_document.dart';

final _at = DateTime(2026, 11, 30, 12, 15);

Item _item(
  String id,
  String name,
  String category, {
  Set<String>? allergens,
  bool inSale = true,
}) => Item(
  id: id,
  name: name,
  priceCents: 500,
  categoryId: category,
  taxRate: TaxRate.reduced1,
  inSale: inSale,
  position: 0,
  allergens: allergens,
);

Catalog _catalog({List<Item>? items}) => Catalog(
  business: const BusinessInfo(
    name: 'Beispiel-Gasthaus',
    addressLines: ['Hauptstraße 1', '1010 Wien'],
  ),
  categories: const [
    Category(id: 'essen', name: 'Essen', position: 0),
    Category(id: 'trinken', name: 'Getränke', position: 1),
    Category(id: 'leer', name: 'Nichts da', position: 2),
  ],
  items:
      items ??
      [
        _item('huhn', 'Huhn Bowl', 'essen', allergens: {'N', 'A', 'F'}),
        _item('teig', 'Teigtaschen', 'essen'),
        _item('cola', 'Cola', 'trinken', allergens: {}),
        _item('alt', 'Alter Auflauf', 'essen', inSale: false),
      ],
  templates: const [],
);

List<String> _lines(List<PrintOp> ops) => [
  for (final o in ops)
    if (o is PrintText) o.text,
];

String _row(String left, String right, int columns) =>
    left + ' ' * (columns - left.length - right.length) + right;

void main() {
  test('Kopf: Betrieb, Stand, Überschrift wörtlich, 14 Zeilen Legende in der '
      'Reihenfolge A bis R', () {
    final lines = _lines(
      layoutAllergenList(_catalog(), printedAt: _at, columns: 48),
    );
    expect(lines.sublist(0, 3), [
      'Beispiel-Gasthaus',
      'Stand: 30.11.2026',
      'Allergeninformation gemäß Codex-Empfehlung',
    ]);
    final legend = [
      for (final l in allergenLetters) '$l  ${allergenNamesDe[l]}',
    ];
    final start = lines.indexOf(legend.first);
    expect(start, greaterThan(2));
    expect(lines.sublist(start, start + 14), legend);
    expect(legend.first, 'A  Glutenhaltiges Getreide');
    expect(legend.last, 'R  Weichtiere');
    // Keine Adresse, keine UID: nur der Name des Betriebs.
    expect(lines.join('\n'), isNot(contains('Hauptstraße')));
  });

  test('Huhn Bowl "A, F, N", Cola "keine", Teigtaschen "nicht erfasst", je '
      'unter ihrer Kategorie', () {
    for (final columns in [48, 32]) {
      final lines = _lines(
        layoutAllergenList(_catalog(), printedAt: _at, columns: columns),
      );
      final essen = lines.indexOf('Essen');
      final trinken = lines.indexOf('Getränke');
      expect(essen, greaterThan(0), reason: '$columns');
      expect(trinken, greaterThan(essen), reason: '$columns');
      expect(lines.sublist(essen + 1, trinken).where((l) => !l.startsWith('-')), [
        _row('Huhn Bowl', 'A, F, N', columns),
        _row('Teigtaschen', 'nicht erfasst', columns),
      ], reason: '$columns');
      expect(lines[trinken + 1], _row('Cola', 'keine', columns));
    }
  });

  test('ein Artikel nicht im Verkauf und ein stillgelegter stehen nicht da; '
      'eine Kategorie ohne Artikel auch nicht', () {
    final text = _lines(
      layoutAllergenList(_catalog(), printedAt: _at, columns: 48),
    ).join('\n');
    expect(text, isNot(contains('Alter Auflauf')));
    expect(text, isNot(contains('Nichts da')));
    // Eine Kategorie, deren Artikel alle nicht im Verkauf sind, auch nicht.
    final only = _lines(
      layoutAllergenList(
        _catalog(items: [_item('alt', 'Alter Auflauf', 'essen', inSale: false)]),
        printedAt: _at,
        columns: 48,
      ),
    ).join('\n');
    expect(only, isNot(contains('Essen')));
    // Stillgelegte Artikel kommen gar nicht erst in den Katalog.
  });

  test('ein Name mit 60 Zeichen bricht um, keine Zeile ist länger als die '
      'Spalten, die Buchstaben stehen ganz da', () {
    final name = 'Große gemischte Vorspeisenplatte nach Art des Hauses mit Brot'
        .substring(0, 60);
    expect(name.length, 60);
    for (final columns in [48, 32]) {
      final ops = layoutAllergenList(
        _catalog(
          items: [
            _item('lang', name, 'essen', allergens: {'A', 'F', 'N'}),
            _item('alles', name, 'essen', allergens: {...allergenLetters}),
          ],
        ),
        printedAt: _at,
        columns: columns,
      );
      final lines = _lines(ops);
      for (final l in lines) {
        expect(l.length, lessThanOrEqualTo(columns), reason: '$columns: $l');
      }
      expect(lines.where((l) => l.endsWith('A, F, N')), hasLength(1));
      // Alle 14 Buchstaben stehen da, auch wenn sie in eine Zeile nicht
      // neben den Namen passen.
      final all = lines.join(' ');
      expect(
        RegExp(r'A, B, C, D, E, F, G, H, L, M, N, O, P, R').hasMatch(
          all.replaceAll(RegExp(r'\s+'), ' '),
        ),
        isTrue,
        reason: '$columns',
      );
    }
  });

  test('kein PrintQr, kein PrintDrawerKick, genau ein PrintCut am Ende', () {
    for (final columns in [48, 32]) {
      final ops = layoutAllergenList(
        _catalog(),
        printedAt: _at,
        columns: columns,
      );
      expect(ops.whereType<PrintQr>(), isEmpty);
      expect(ops.whereType<PrintDrawerKick>(), isEmpty);
      expect(ops.whereType<PrintCut>(), hasLength(1));
      expect(ops.last, isA<PrintCut>());
    }
  });
}
