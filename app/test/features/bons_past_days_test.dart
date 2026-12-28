import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bons_pump.dart';
import '../support/close_pump.dart';
import '../support/kassa_pump.dart';
import '../support/overview_pump.dart';
import '../support/pump.dart';

// Bereich Bons, "Tag wählen": die Bons eines früheren, abgeschlossenen Tages
// ansehen und nachdrucken. Storno und Küchenbon gibt es dort nicht.

Future<void> _tap(WidgetTester t, Key key) async {
  await t.ensureVisible(find.byKey(key));
  await t.tap(find.byKey(key));
  await t.pumpAndSettle();
}

Future<String> _closeViaRepo(WidgetTester t, FixedClock clock) async {
  final c = containerOf(t);
  final days = c.read(dayRepositoryProvider);
  final summary = (await days.summary())!;
  await days.close(
    countedCents: summary.expectedCashCents,
    leftInDrawerCents: summary.expectedCashCents,
    staff: c.read(sessionProvider)!,
  );
  clock.value = clock.value.add(const Duration(days: 1));
  return summary.day.id;
}

/// Montag 21.12.: zwei Bons, abgeschlossen. Dienstag 22.12. (heute): ein
/// Bon. Antwort: die Bons von Montag und der von heute.
Future<(String, List<Receipt>, Receipt)> _setUp(
  WidgetTester t, {
  bool printer = true,
}) async {
  final clock = FixedClock(DateTime(2026, 12, 21, 11));
  await pumpClose(
    t,
    sales: 0,
    floatCents: 15000,
    openArea: false,
    clock: clock,
  );
  if (printer) await setUpPrinter(t);
  final monday = [
    await sellCash(t, cart: bowlCart()),
    await sellCash(t, cart: bowlCart()),
  ];
  final mondayId = await _closeViaRepo(t, clock);
  final today = await sellCash(t, cart: bowlCart());
  await t.tap(find.byKey(const Key('tab-Bons')));
  await t.pumpAndSettle();
  return (mondayId, monday, today);
}

void main() {
  testWidgets('heute: der Tag ist eine Taste, die Liste zeigt heute', (
    t,
  ) async {
    final (_, monday, today) = await _setUp(t);
    expect(find.byKey(const Key('bons-day-choose')), findsOneWidget);
    expect(find.text('Heute, Dienstag 22. Dezember'), findsOneWidget);
    expect(find.byKey(Key('receipt-${today.number}')), findsOneWidget);
    expect(find.byKey(Key('receipt-${monday.first.number}')), findsNothing);
  });

  testWidgets('einen früheren Tag wählen: seine Bons, nachdrucken, kein '
      'Storno', (t) async {
    final (mondayId, monday, today) = await _setUp(t);
    await _tap(t, const Key('bons-day-choose'));
    expect(find.text('Tag wählen'), findsOneWidget);
    expect(find.byKey(const Key('bons-day-today')), findsOneWidget);
    await _tap(t, Key('past-day-$mondayId'));
    expect(find.text('Montag 21. Dezember'), findsOneWidget);
    for (final r in monday) {
      expect(find.byKey(Key('receipt-${r.number}')), findsOneWidget);
    }
    expect(find.byKey(Key('receipt-${today.number}')), findsNothing);
    await openReceipt(t, monday.first.number);
    expect(find.byKey(const Key('void-receipt')), findsNothing);
    expect(find.byKey(const Key('print-kitchen')), findsNothing);
    await _tap(t, const Key('print-receipt'));
    expect(printerOf(t).log, hasLength(1));
  });

  testWidgets('zurück auf Heute: wieder die Bons von heute mit Storno', (
    t,
  ) async {
    final (mondayId, monday, today) = await _setUp(t);
    await _tap(t, const Key('bons-day-choose'));
    await _tap(t, Key('past-day-$mondayId'));
    await _tap(t, const Key('bons-day-choose'));
    await _tap(t, const Key('bons-day-today'));
    expect(find.text('Heute, Dienstag 22. Dezember'), findsOneWidget);
    expect(find.byKey(Key('receipt-${monday.first.number}')), findsNothing);
    await openReceipt(t, today.number);
    expect(find.byKey(const Key('void-receipt')), findsOneWidget);
  });

  testWidgets('Blatt ohne Wahl geschlossen: alles bleibt', (t) async {
    final (_, _, today) = await _setUp(t);
    await _tap(t, const Key('bons-day-choose'));
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    expect(find.text('Tag wählen'), findsNothing);
    expect(find.byKey(Key('receipt-${today.number}')), findsOneWidget);
  });

  testWidgets('noch kein abgeschlossener Tag: im Blatt nur Heute', (t) async {
    await pumpBonsWithSales(t, 1);
    await _tap(t, const Key('bons-day-choose'));
    expect(find.byKey(const Key('bons-day-today')), findsOneWidget);
    expect(find.byKey(const Key('bons-day-more')), findsNothing);
  });
}
