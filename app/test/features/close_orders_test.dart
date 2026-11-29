// Abschluss und Monat am Bildschirm mit offenen Bestellungen und dem, was
// vor der Rechnung storniert wurde (Task 15). Im Imbiss bleibt alles wie in
// 1.12.0.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart';
import '../support/kassa_pump.dart';
import '../support/month_pump.dart';
import '../support/orders.dart';
import '../support/overview_pump.dart' show clockOf;
import '../support/pump.dart';

const _openOrders = Key('close-open-orders');
const _hint = Key('close-open-orders-hint');
const _cancelled = Key('close-cancelled-before');
const _monthCancelled = Key('month-cancelled-before');

Finder _in(Key row, String text) =>
    find.descendant(of: find.byKey(row), matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Abschluss zeigt "Offene Bestellungen 1 · 21,55" und den Satz; '
      'Abschließen geht; morgen steht Tisch 5 in der Übersicht', (t) async {
    await pumpRestaurant(t);
    await containerOf(t).read(sessionProvider.notifier).login('4711');
    await t.pump();
    final orders = ordersOf(t);
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    await openClose(t);

    expect(_in(_openOrders, 'Offene Bestellungen'), findsOneWidget);
    expect(_in(_openOrders, '1'), findsOneWidget);
    expect(_in(_openOrders, '21,55 €'), findsOneWidget);
    expect(_in(_cancelled, 'Vor der Rechnung storniert'), findsOneWidget);
    expect(_in(_cancelled, '1'), findsOneWidget);
    expect(_in(_cancelled, '3,15 €'), findsOneWidget);
    expect(
      textOf(t, _hint),
      '1 Bestellung bleibt offen und steht morgen wieder da.',
    );
    // Keine Summe des Tages zählt die Bestellung.
    expect(textOf(t, const Key('income-total')), '0,00 €');
    expect(textOf(t, const Key('expected-cash')), '150,00 €');

    // Abschließen geht.
    await tapKeys(t, '1 5 0');
    await _tap(t, 'count-next');
    await tapKeys(t, '1 5 0');
    await _tap(t, 'close-day');
    expect(find.byKey(const Key('to-kassa')), findsOneWidget);
    // Der beendete Tag zeigt die Zahlen von beim Abschließen, ohne den Satz.
    expect(_in(_openOrders, '21,55 €'), findsOneWidget);
    expect(_in(_cancelled, '3,15 €'), findsOneWidget);
    expect(find.byKey(_hint), findsNothing);

    // Morgen: Tisch 5 steht in der Übersicht, mit dem offenen Betrag.
    clockOf(t).value = DateTime(2026, 11, 18, 10);
    await _tap(t, 'to-kassa');
    final tile = find.byKey(const Key('table-tile-5'));
    expect(tile, findsOneWidget);
    expect(
      find.descendant(of: tile, matching: find.text('21,55 €')),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Satz in der Mehrzahl: 3 Bestellungen', (t) async {
    await pumpRestaurant(t);
    await containerOf(t).read(sessionProvider.notifier).login('4711');
    await t.pump();
    final orders = ordersOf(t);
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    for (final n in [1, 2, 3]) {
      await tableOrder(orders, number: n);
    }
    await openClose(t);
    expect(_in(_openOrders, '3'), findsOneWidget);
    expect(
      textOf(t, _hint),
      '3 Bestellungen bleiben offen und stehen morgen wieder da.',
    );
    // Nichts storniert: die Zeile gibt es nicht.
    expect(find.byKey(_cancelled), findsNothing);
  });

  testWidgets('Monat zeigt "Vor der Rechnung storniert"', (t) async {
    await pumpMonth(t, openMonth: false);
    // Am 2.10. abends: Tisch 5 bestellt, 1 Cola vor der Rechnung storniert,
    // der Tag abgeschlossen.
    final clock = clockOf(t);
    clock.value = DateTime(2026, 10, 2, 19);
    final orders = ordersOf(t);
    final o = await tisch5(orders);
    await cancelOne(orders, o, 'cola');
    await containerOf(t)
        .read(dayRepositoryProvider)
        .close(
          countedCents: 0,
          leftInDrawerCents: 0,
          staff: containerOf(t).read(sessionProvider)!,
        );
    clock.value = DateTime(2026, 11, 17, 11);
    await tapKey(t, 'segment-Monat');

    expect(_in(_monthCancelled, 'Vor der Rechnung storniert'), findsOneWidget);
    expect(_in(_monthCancelled, '1'), findsOneWidget);
    expect(_in(_monthCancelled, '3,15 €'), findsOneWidget);
    // Der Umsatz des Monats bleibt.
    expect(textOf(t, const Key('income-total')), '54,60 €');

    // September: nichts storniert, keine Zeile.
    await tapKey(t, 'month-9');
    expect(textOf(t, const Key('income-total')), '18,20 €');
    expect(find.byKey(_monthCancelled), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Imbiss: kein neuer Schlüssel im Abschluss und im Monat', (
    t,
  ) async {
    await pumpMonth(t, openMonth: false);
    for (final k in [_openOrders, _hint, _cancelled, _monthCancelled]) {
      expect(find.byKey(k), findsNothing, reason: 'Tag: $k');
    }
    await tapKey(t, 'segment-Monat');
    expect(textOf(t, const Key('income-total')), '54,60 €');
    for (final k in [_openOrders, _hint, _cancelled, _monthCancelled]) {
      expect(find.byKey(k), findsNothing, reason: 'Monat: $k');
    }
  });
}
