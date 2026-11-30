// Die gedruckte Abrechnung (Stufe 4a, Task 10, Spec 5.5): immer deutsch, kein
// Beleg, 32 und 42 Spalten.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/business_info.dart';
import 'package:kassa/domain/print_document.dart';
import 'package:kassa/domain/settlement_layout.dart';
import 'package:kassa/domain/staff_settlement.dart';

final _at = DateTime(2026, 11, 30, 21, 5);

const _business = BusinessInfo(
  name: 'Beispiel-Gasthaus',
  addressLines: ['Hauptstraße 1', '1010 Wien'],
);

const _full = StaffSettlement(
  staffId: 'anna',
  staffName: 'Anna',
  receiptCount: 5,
  cashCents: 12340,
  cardCents: 4500,
  voucherCents: 800,
  cardTipCents: 320,
  voidCount: 2,
  voidedCents: 1860,
  openCount: 3,
  openCents: 8450,
);

const _plain = StaffSettlement(
  staffId: 'anna',
  staffName: 'Anna',
  receiptCount: 1,
  cashCents: 1000,
  cardTipCents: 0,
);

List<PrintOp> _layout(
  StaffSettlement s, {
  bool tipPayoutCash = false,
  int columns = 42,
}) => layoutSettlement(
  s,
  business: _business,
  dayLabel: 'Mo, 30.11.2026',
  printedAt: _at,
  tipPayoutCash: tipPayoutCash,
  columns: columns,
);

List<String> _lines(List<PrintOp> ops) => [
  for (final o in ops)
    if (o is PrintText) o.text,
];

String _row(String left, String right, int columns) =>
    left + ' ' * (columns - left.length - right.length) + right;

void main() {
  for (final columns in [32, 42]) {
    test('Zeilen in der Reihenfolge der Spec, Beträge rechtsbündig bei '
        '$columns Spalten', () {
      final ops = _layout(_full, columns: columns);
      final lines = _lines(ops);
      for (final line in lines) {
        expect(line.length, lessThanOrEqualTo(columns), reason: line);
      }
      final at = [
        for (final key in [
          'Beispiel-Gasthaus',
          'ABRECHNUNG',
          'Anna',
          'Geschäftstag: Mo, 30.11.2026',
          'Gedruckt: 30.11.2026 21:05',
          _row('Bons', '5', columns),
          _row('Bar', '123,40', columns),
          _row('Karte', '45,00', columns),
          _row('Gutschein', '8,00', columns),
          _row('Zusammen', '176,40', columns),
          _row('Trinkgeld über Karte', '3,20', columns),
        ])
          lines.indexWhere((l) => l.trim() == key.trim()),
      ];
      expect(at, everyElement(greaterThanOrEqualTo(0)), reason: '$lines');
      expect([...at]..sort(), at, reason: 'Reihenfolge');
      final voided = lines.indexWhere((l) => l.startsWith('Storniert'));
      final open = lines.indexWhere((l) => l.startsWith('Noch offen'));
      final due = lines.indexWhere((l) => l.startsWith('Bar abzugeben'));
      expect(voided, greaterThan(at.last));
      expect(open, greaterThan(voided));
      expect(due, greaterThan(open));
      expect(lines[voided], contains('2 Bons'));
      expect(lines[voided], endsWith('18,60'));
      expect(lines[voided].length, columns);
      expect(lines[open], contains('3 Tische'));
      expect(lines[open], endsWith('84,50'));
      expect(lines[open].length, columns);
      expect(lines[due], _row('Bar abzugeben', '123,40', columns));
    });
  }

  test('"Bar abzugeben" ist hervorgehoben: fett und höher', () {
    final due = _layout(_full).whereType<PrintText>().singleWhere(
      (o) => o.text.startsWith('Bar abzugeben'),
    );
    expect(due.bold, isTrue);
    expect(due.size, PrintSize.doubleHeight);
  });

  test('ohne Storno und ohne offene Tische fehlen die zwei Zeilen; "Kein '
      'Beleg." steht am Ende', () {
    final ops = _layout(_plain);
    final lines = _lines(ops);
    expect(lines.where((l) => l.startsWith('Storniert')), isEmpty);
    expect(lines.where((l) => l.startsWith('Noch offen')), isEmpty);
    final last = ops.whereType<PrintText>().last;
    expect(last.text, 'Kein Beleg.');
    expect(ops.last, isA<PrintCut>());
    expect(ops.whereType<PrintQr>(), isEmpty);
    expect(ops.whereType<PrintDrawerKick>(), isEmpty);
  });

  test('tipPayoutCash an: "Bar abzugeben" zeigt Bar minus Trinkgeld', () {
    const s = StaffSettlement(
      staffId: 'anna',
      staffName: 'Anna',
      cashCents: 12340,
      cardTipCents: 320,
    );
    expect(
      _lines(_layout(s)).where((l) => l.startsWith('Bar abzugeben')),
      [_row('Bar abzugeben', '123,40', 42)],
    );
    final on = _lines(_layout(s, tipPayoutCash: true));
    expect(
      on.where((l) => l.startsWith('Bar abzugeben')),
      [_row('Bar abzugeben', '120,20', 42)],
    );
    expect(on.where((l) => l.contains('bekommt noch')), isEmpty);
  });

  test('Trinkgeld höher als Bar: 0,00 und der Satz mit dem Namen', () {
    const s = StaffSettlement(
      staffId: 'anna',
      staffName: 'Anna',
      cashCents: 100,
      cardTipCents: 420,
    );
    final lines = _lines(_layout(s, tipPayoutCash: true));
    final due = lines.indexWhere((l) => l.startsWith('Bar abzugeben'));
    expect(lines[due], _row('Bar abzugeben', '0,00', 42));
    expect(lines.skip(due + 1).join(' '), contains('Anna bekommt noch 3,20'));
    expect(lines.skip(due + 1).join(' '), contains('Trinkgeld.'));
    // Aus: der Satz fehlt.
    expect(
      _lines(_layout(s)).where((l) => l.contains('bekommt noch')),
      isEmpty,
    );
  });

  test('ein langer Name bricht um, keine Zeile ist zu lang', () {
    const s = StaffSettlement(
      staffId: 'x',
      staffName: 'Maximiliane Wolkenstein-Rodenegg',
      receiptCount: 1,
    );
    for (final line in _lines(_layout(s, columns: 32))) {
      expect(line.length, lessThanOrEqualTo(32), reason: line);
    }
  });
}
