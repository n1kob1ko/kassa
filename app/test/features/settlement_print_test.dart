// Stufe 4a, Task 10: "Drucken" im Blatt "Abrechnung" (Spec 5.5). Der Ausdruck
// ist kein Beleg, immer deutsch, wird nicht signiert und nirgends gespeichert.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/escpos.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/settlement_layout.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/cash_pump.dart' show queryRows;
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _cash(WidgetTester t, String id, Staff staff) async {
  final cart = const Cart.empty().add(cola);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: id,
        cart: cart,
        givenCents: cart.totalCents,
        staff: staff,
      );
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

/// Anna ist angemeldet, hat zwei Bons und einen offenen Tisch; der Bondrucker
/// ist eingerichtet; das Blatt "Meine Abrechnung" ist offen.
Future<void> _openSheet(
  WidgetTester t, {
  bool printer = true,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
}) async {
  await pumpRestaurant(t, size: size, textScale: textScale);
  if (printer) await setUpPrinter(t);
  final anna = await staffOf(t);
  await _cash(t, 'a1', anna);
  await _cash(t, 'a2', anna);
  await ordersOf(t).placeRound(
    orderId: 'bestellung-table-4',
    kind: OrderKind.table,
    number: 4,
    roundId: 'runde-4',
    lines: const Cart.empty().add(cola),
    staff: anna,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
  await t.tap(_key('tab-Bons'));
  await t.pumpAndSettle();
  await _tap(t, 'bons-my-settlement');
}

void main() {
  testWidgets('"Drucken" schickt genau layoutSettlement an den Drucker; danach '
      '"Abrechnung gedruckt."', (t) async {
    await _openSheet(t);
    final before = await _counts(t);
    expect(_key('settlement-print'), findsOneWidget);
    expect(
      find.descendant(of: _key('settlement-print'), matching: find.text('Drucken')),
      findsOneWidget,
    );
    expect(t.getSize(_key('settlement-print')).height, greaterThanOrEqualTo(56));
    // "Bar abzugeben" bleibt sichtbar neben der Taste.
    expect(_key('settlement-cash-due-amount'), findsOneWidget);

    await t.tap(_key('settlement-print'));
    await t.pumpAndSettle();

    final c = containerOf(t);
    final settings = await c.read(settingsRepositoryProvider).current();
    final catalog = await c.read(catalogRepositoryProvider).current();
    final anna = await staffOf(t);
    final data = await c
        .read(settlementRepositoryProvider)
        .of(anna.id, name: anna.name);
    final day = c.read(openDayStreamProvider).value!;
    final expected = encodeEscPos(
      layoutSettlement(
        data,
        business: catalog!.business,
        dayLabel: 'Dienstag, 17.11.2026',
        printedAt: c.read(clockProvider).now(),
        tipPayoutCash: false,
        columns: settings.printerColumns,
      ),
      columns: settings.printerColumns,
    );
    expect(day.openedAt.day, 17);
    final p = printerOf(t);
    expect(p.log, ['raster']);
    expect(p.printed, isEmpty);
    expect(p.drawerOpened, 0);
    expect(p.rasters.single, expected);
    expect(find.text('Abrechnung gedruckt.'), findsOneWidget);
    expect(_key('settlement-printed-toast'), findsOneWidget);
    expect(_key('settlement-print-failed'), findsNothing);
    expect(await _counts(t), before);
    expect(t.takeException(), isNull);
  });

  testWidgets('Druck scheitert: Hinweis, keine Meldung; noch ein Tipp druckt',
      (t) async {
    await _openSheet(t);
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
    await t.tap(_key('settlement-print'));
    await t.pumpAndSettle();
    expect(_key('settlement-print-failed'), findsOneWidget);
    expect(
      t.widget<Text>(_key('settlement-print-failed')).data,
      'Drucker nicht bereit. Das Papier ist leer.',
    );
    expect(_key('settlement-printed-toast'), findsNothing);
    expect(find.text('Abrechnung gedruckt.'), findsNothing);

    printerOf(t).next = const PrintOutcome.ok();
    await t.tap(_key('settlement-print'));
    await t.pumpAndSettle();
    expect(printerOf(t).log, ['raster', 'raster']);
    expect(_key('settlement-print-failed'), findsNothing);
    expect(_key('settlement-printed-toast'), findsOneWidget);
  });

  testWidgets('zwei schnelle Tipps drucken einmal', (t) async {
    await _openSheet(t);
    final hold = printerOf(t).hold = Completer<void>();
    await t.tap(_key('settlement-print'));
    await t.pump();
    await t.tap(_key('settlement-print'));
    await t.pump();
    hold.complete();
    await t.pumpAndSettle();
    expect(printerOf(t).log, ['raster']);
  });

  testWidgets('ohne Bondrucker keine Taste', (t) async {
    await _openSheet(t, printer: false);
    expect(
      (await containerOf(t).read(settingsRepositoryProvider).current())
          .printerKind,
      PrinterKind.none,
    );
    expect(_key('settlement-sheet'), findsOneWidget);
    expect(_key('settlement-print'), findsNothing);
    expect(_key('settlement-cash-due-amount'), findsOneWidget);
  });

  testWidgets('Sprache Englisch: gedruckt wird Deutsch', (t) async {
    await _openSheet(t);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.en));
    await t.tap(_key('settlement-print'));
    await t.pumpAndSettle();
    expect(find.text('Settlement printed.'), findsOneWidget);
    final text = String.fromCharCodes(printerOf(t).rasters.single);
    expect(text, contains('ABRECHNUNG'));
    expect(text, contains('Bar abzugeben'));
    expect(text, contains('Kein Beleg.'));
    expect(text, isNot(contains('Cash to hand in')));
  });

  testWidgets('nach dem Druck gibt es keinen neuen Bon und keinen Eintrag in '
      '"noch zu senden"', (t) async {
    await _openSheet(t);
    final before = await _counts(t);
    await t.tap(_key('settlement-print'));
    await t.pumpAndSettle();
    expect(await _counts(t), before);
    final bons = await queryRows(t, 'SELECT COUNT(*) AS c FROM receipts');
    expect(bons.single['c'], 2);
    // Auch unter "Bons" steht nichts Neues.
    await t.tap(_key('settlement-back'));
    await t.pumpAndSettle();
    expect(printerOf(t).printed, isEmpty);
  });

  testWidgets('solange die Zahlen laden, ist die Taste gesperrt', (t) async {
    await _openSheet(t);
    // Das Blatt noch einmal öffnen, aber nicht abwarten.
    await t.tap(_key('settlement-back'));
    await t.pumpAndSettle();
    await t.tap(_key('bons-my-settlement'));
    await t.pump();
    expect(_key('settlement-loading'), findsOneWidget);
    expect(t.widget<Pressable>(_key('settlement-print')).onTap, isNull);
    await t.pumpAndSettle();
    expect(_key('settlement-loading'), findsNothing);
    expect(t.widget<Pressable>(_key('settlement-print')).onTap, isNotNull);
    await t.tap(_key('settlement-print'));
    await t.pumpAndSettle();
    expect(printerOf(t).log, ['raster']);
  });

  testWidgets('1024 x 600 bei Schrift 1,3: "Bar abzugeben" und "Drucken" sind '
      'ganz im Bild und decken sich nicht; der Hinweis bei Scheitern auch', (
    t,
  ) async {
    await _openSheet(t, size: const Size(1024, 600), textScale: 1.3);
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
    await t.tap(_key('settlement-print'));
    await t.pumpAndSettle();
    final screen = Offset.zero & const Size(1024, 600);
    final due = t.getRect(_key('settlement-cash-due-amount'));
    final button = t.getRect(_key('settlement-print'));
    final hint = t.getRect(_key('settlement-print-failed'));
    for (final r in [due, button, hint]) {
      expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), true);
    }
    expect(due.overlaps(button), isFalse);
    expect(hint.overlaps(button), isFalse);
    expect(t.getSize(_key('settlement-scroll')).height, greaterThan(100));
    expect(t.takeException(), isNull);
  });
}
