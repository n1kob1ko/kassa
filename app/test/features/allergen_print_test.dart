// "Allergenliste drucken" unter "Artikel" (Stufe 3b, Task 10, Spec 5.3): ein
// Tipp druckt die Liste am Bondrucker, immer deutsch, kein Bon.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/fake_devices.dart';
import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _record(WidgetTester t) async {
  final repo = containerOf(t).read(catalogRepositoryProvider);
  await repo.setItemAllergens('cola', {'G'});
  await repo.setItemAllergens('huhn-bowl', {'A', 'F', 'N'});
  await t.pumpAndSettle();
}

Future<Map<String, int>> _counts(WidgetTester t) async {
  final counts = <String, int>{};
  for (final table in [
    'receipts',
    'rksv_entries',
    'order_events',
    'outbox',
  ]) {
    final rows = await queryRows(t, 'SELECT COUNT(*) AS c FROM $table');
    counts[table] = rows.single['c']! as int;
  }
  return counts;
}

String _printed(FakePrinter p) =>
    latin1.decode(p.rasters.single, allowInvalid: true);

void main() {
  testWidgets('nirgends etwas erfasst: keine Taste allergen-print', (t) async {
    await pumpItems(t);
    expect(_key('allergen-print'), findsNothing);
    expect(_key('allergen-print-failed'), findsNothing);
  });

  testWidgets('erfasst: Tipp druckt einen Auftrag (FakePrinter: raster), kein '
      'Bon, keine Lade, kein Eintrag im Protokoll', (t) async {
    await pumpItems(t);
    await _record(t);
    final before = await _counts(t);
    expect(_key('allergen-print'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('allergen-print'),
        matching: find.text('Allergenliste drucken'),
      ),
      findsOneWidget,
    );
    final size = t.getSize(_key('allergen-print'));
    expect(size.height, greaterThanOrEqualTo(48));
    await t.tap(_key('allergen-print'));
    await t.pumpAndSettle();
    final p = printerOf(t);
    expect(p.log, ['raster']);
    expect(p.printed, isEmpty);
    expect(p.drawerOpened, 0);
    final text = _printed(p);
    expect(text, contains('Beispiel-Imbiss'));
    expect(text, contains('Allergeninformation gem'));
    expect(text, contains('Glutenhaltiges Getreide'));
    expect(text, contains('A, F, N'));
    expect(text, contains('nicht erfasst'));
    expect(await _counts(t), before);
    expect(_key('allergen-print-failed'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Drucker meldet Papier leer: Satz steht da, Taste wieder frei', (
    t,
  ) async {
    await pumpItems(t);
    await _record(t);
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
    await t.tap(_key('allergen-print'));
    await t.pumpAndSettle();
    expect(_key('allergen-print-failed'), findsOneWidget);
    expect(
      t.widget<Text>(_key('allergen-print-failed')).data,
      'Drucker nicht bereit. Das Papier ist leer.',
    );
    // Wieder frei: ein zweiter Tipp druckt noch einmal, der Satz geht.
    printerOf(t).next = const PrintOutcome.ok();
    await t.tap(_key('allergen-print'));
    await t.pumpAndSettle();
    expect(printerOf(t).log, ['raster', 'raster']);
    expect(_key('allergen-print-failed'), findsNothing);
  });

  testWidgets('zwei schnelle Tipps drucken einmal', (t) async {
    await pumpItems(t);
    await _record(t);
    final hold = printerOf(t).hold = Completer<void>();
    await t.tap(_key('allergen-print'));
    await t.pump();
    await t.tap(_key('allergen-print'));
    await t.pump();
    hold.complete();
    await t.pumpAndSettle();
    expect(printerOf(t).log, ['raster']);
  });

  testWidgets('Sprache Englisch: gedruckt wird Deutsch', (t) async {
    await pumpItems(t);
    await _record(t);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.en));
    expect(
      find.descendant(
        of: _key('allergen-print'),
        matching: find.text('Print allergen list'),
      ),
      findsOneWidget,
    );
    await t.tap(_key('allergen-print'));
    await t.pumpAndSettle();
    final text = _printed(printerOf(t));
    expect(text, contains('Glutenhaltiges Getreide'));
    expect(text, contains('nicht erfasst'));
    expect(text, isNot(contains('Cereals')));
    expect(text, isNot(contains('not recorded')));
  });

  testWidgets('nach dem Druck steht kurz "Allergenliste gedruckt."; nach einem '
      'gescheiterten Druck nicht', (t) async {
    await pumpItems(t);
    await _record(t);
    expect(_key('allergen-printed-toast'), findsNothing);
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
    await t.tap(_key('allergen-print'));
    await t.pumpAndSettle();
    expect(_key('allergen-print-failed'), findsOneWidget);
    expect(_key('allergen-printed-toast'), findsNothing);
    expect(find.text('Allergenliste gedruckt.'), findsNothing);
    printerOf(t).next = const PrintOutcome.ok();
    await t.tap(_key('allergen-print'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(_key('allergen-printed-toast'), findsOneWidget);
    expect(find.text('Allergenliste gedruckt.'), findsOneWidget);
    expect(_key('allergen-print-failed'), findsNothing);
    // Er geht von selbst wieder weg.
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
    expect(_key('allergen-printed-toast'), findsNothing);
  });
}
