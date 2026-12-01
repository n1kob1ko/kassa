// Stufe 4b-2a, Task 14 (Spec 8): jeder neue Text dieser Stufe (Kassieren
// am Handgerät, die Karte "Handgeräte" und die Absagen der Kassa) steht in
// allen fünf Sprachen, keiner ist leer, und jede Übersetzung hat dieselben
// Platzhalter wie das Deutsche. Die Schlüssel sind die, die seit 1.17.0 in
// `app_de.arb` dazugekommen sind.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';

import '../support/l10n_check.dart' show arbTexts;

/// Die neuen Schlüssel der Stufe 4b-2a, in der Reihenfolge der ARB-Datei.
const _newKeys = [
  'handheldCardListenError',
  'handheldRefusedCounting',
  'handheldPayAtRegister',
  'handheldPayTooLittle',
  'handheldPayOpen',
  'handheldSplitCount',
  'handheldSplitSum',
  'handheldSplitLess',
  'handheldPayBooking',
  'handheldPayWaiting',
  'handheldCardAtRegister',
  'handheldPaidPrinting',
  'handheldPaidOfflinePrinting',
  'handheldPaidScan',
  'handheldPaidTitle',
  'handheldPaidDone',
  'handheldPayInDoubt',
  'handheldPayLineSent',
  'handheldPayLinePaid',
  'handheldPayLineNotPaid',
  'handheldPayLineCheck',
  'handheldPayLineShow',
  'handheldPayLineOk',
  'handheldPayLineMore',
  'handheldSettlementReload',
  'handheldSettlementNoAnswer',
  'handheldSettlementPrinting',
];

/// Alle Einträge einer ARB-Datei, auch die mit Platzhaltern.
Map<String, dynamic> _arb(String code) =>
    jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
        as Map<String, dynamic>;

/// Die Namen der Platzhalter in [text]: `{name}` und `{count, plural, …}`;
/// die Zweige einer Mehrzahl (`=1{…}`, `other{…}`) zählen nicht.
Set<String> _placeholders(String text) => {
  for (final m in RegExp(r'\{(\w+)\s*[,}]').allMatches(text)) m[1]!,
};

/// Die Art des Platzhalters [name] in [text]: `plural`, `select` oder
/// `text` (einfach eingesetzt).
String _kind(String text, String name) {
  final m = RegExp('\\{$name\\s*,\\s*(\\w+)').firstMatch(text);
  return m?[1] ?? 'text';
}

/// Die Sprachen, die eine Zahl ohne Mehrzahl einsetzen dürfen.
const _plainAllowed = {AppLanguage.zh, AppLanguage.tr};

void main() {
  test(
    'jeder neue Schlüssel steht in allen fünf Sprachen, keiner ist leer, '
    'Platzhalter stimmen überein',
    () {
      final de = _arb('de');
      final deTexts = arbTexts('de');
      // Die Liste ist genau, was seit 1.17.0 dazukam: jeder Schlüssel steht
      // im Deutschen, mit Beschreibung und, wenn es Platzhalter gibt, mit
      // ihrer Angabe.
      for (final key in _newKeys) {
        expect(de[key], isA<String>(), reason: 'de: $key');
        final meta = de['@$key'];
        expect(meta, isA<Map<String, dynamic>>(), reason: 'de: @$key');
        expect(
          ((meta as Map<String, dynamic>)['description'] as String?)
                  ?.trim()
                  .isNotEmpty ??
              false,
          isTrue,
          reason: 'de: @$key ohne Beschreibung',
        );
        final declared =
            ((meta['placeholders'] as Map<String, dynamic>?) ?? const {}).keys
                .toSet();
        expect(
          _placeholders(de[key] as String),
          declared,
          reason: 'de: $key nennt andere Platzhalter als @$key',
        );
        if (declared.isEmpty) {
          expect(deTexts[key], de[key], reason: 'de: $key');
        }
      }

      for (final language in AppLanguage.values) {
        final arb = _arb(language.name);
        for (final key in _newKeys) {
          final where = '${language.name}: $key';
          final value = arb[key];
          expect(value, isA<String>(), reason: '$where fehlt');
          final text = value as String;
          expect(text.trim(), isNotEmpty, reason: '$where ist leer');
          final want = _placeholders(de[key] as String);
          expect(_placeholders(text), want, reason: '$where: Platzhalter');
          // Wo das Deutsche eine Mehrzahl hat, hat sie jede Sprache; nur
          // Chinesisch und Türkisch (nach einer Zahl ohne Mehrzahl) dürfen
          // die Zahl einfach einsetzen.
          for (final name in want) {
            if (_kind(de[key] as String, name) != 'plural') continue;
            if (_plainAllowed.contains(language)) continue;
            expect(
              _kind(text, name),
              'plural',
              reason: '$where: {$name} ohne Mehrzahl',
            );
          }
          // Eine Mehrzahl hat den Zweig "other", und kein Zweig ist leer.
          if (want.any((n) => _kind(text, n) == 'plural')) {
            expect(text, contains('other{'), reason: '$where: other');
            expect(text, isNot(contains('{}')), reason: '$where: leerer Zweig');
          }
          // Ohne Platzhalter steht der Text auch in der Liste der Prüfung.
          if (want.isEmpty) {
            expect(
              arbTexts(language.name)[key],
              text,
              reason: '$where: in arbTexts',
            );
          }
        }
      }
    },
  );
}
