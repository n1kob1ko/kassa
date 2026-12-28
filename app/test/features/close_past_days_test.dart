import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/features/close/past_days_view.dart' show pastDaysPage;
import 'package:kassa/features/login/session.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bons_pump.dart';
import '../support/close_pump.dart';
import '../support/kassa_pump.dart';
import '../support/overview_pump.dart';
import '../support/pump.dart';

// "Frühere Tage" im Bereich Abschluss: jeden abgeschlossenen Tag wählen und
// seinen Bericht am Bondrucker noch einmal drucken, auch wenn heute schon
// wieder ein Tag offen ist.

const _segment = Key('segment-Frühere Tage');
const _printKey = Key('print-past-day');
const _resultKey = Key('past-day-print-result');

Future<void> _tap(WidgetTester t, Key key) async {
  await t.ensureVisible(find.byKey(key));
  await t.tap(find.byKey(key));
  await t.pumpAndSettle();
}

/// Schließt den offenen Tag über das Repository (der Chef zählt das Soll)
/// und stellt die Uhr einen Tag weiter. Antwort: die Id des Tages.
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

/// Zwei abgeschlossene Tage (ein und zwei Verkäufe) und heute ein offener
/// Tag mit einem Verkauf. Antwort: Ids der Tage, der ältere zuerst.
Future<List<String>> _twoClosedAndToday(
  WidgetTester t, {
  bool printer = true,
}) async {
  final clock = FixedClock(DateTime(2026, 12, 21, 11));
  await pumpClose(t, floatCents: 15000, openArea: false, clock: clock);
  if (printer) await setUpPrinter(t);
  final first = await _closeViaRepo(t, clock);
  await sellCash(t, cart: bowlCart());
  await sellCash(t, cart: bowlCart());
  final second = await _closeViaRepo(t, clock);
  await sellCash(t, cart: bowlCart()); // heute: neuer Tag offen
  await openClose(t);
  return [first, second];
}

void main() {
  testWidgets('der Umschalter hat Tag, Frühere Tage und Monat', (t) async {
    await _twoClosedAndToday(t);
    expect(find.byKey(const Key('segment-Tag')), findsOneWidget);
    expect(find.byKey(_segment), findsOneWidget);
    expect(find.byKey(const Key('segment-Monat')), findsOneWidget);
    // Heute ist offen: im Tag gibt es keine Taste "Bericht drucken".
    expect(find.byKey(const Key('print-day-report')), findsNothing);
  });

  testWidgets(
    'heute offen: der zuletzt abgeschlossene Tag ist gewählt und druckt',
    (t) async {
      final ids = await _twoClosedAndToday(t);
      await _tap(t, _segment);
      expect(find.byKey(Key('past-day-${ids[1]}')), findsOneWidget);
      expect(find.byKey(Key('past-day-${ids[0]}')), findsOneWidget);
      // Links die Zahlen des gewählten Tages (zwei Verkäufe zu 18,20 €).
      expect(find.text('Dienstag, 22. Dezember'), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(Key('past-day-total-${ids[1]}'))).data,
        formatEuro(3640),
      );
      expect(
        t.widget<Text>(find.byKey(Key('past-day-total-${ids[0]}'))).data,
        formatEuro(1820),
      );
      await _tap(t, _printKey);
      expect(printerOf(t).log, ['day-report:${ids[1]}']);
      expect(find.text('Bericht gedruckt.'), findsOneWidget);
    },
  );

  testWidgets('einen älteren Tag wählen und drucken', (t) async {
    final ids = await _twoClosedAndToday(t);
    await _tap(t, _segment);
    await _tap(t, Key('past-day-${ids[0]}'));
    expect(find.text('Montag, 21. Dezember'), findsOneWidget);
    await _tap(t, _printKey);
    expect(printerOf(t).log, ['day-report:${ids[0]}']);
    // Ein anderer Tag gewählt: die Meldung gehört zum alten und geht weg.
    await _tap(t, Key('past-day-${ids[1]}'));
    expect(find.byKey(_resultKey), findsNothing);
  });

  testWidgets('derselbe Bericht wie beim Abschluss', (t) async {
    final ids = await _twoClosedAndToday(t);
    final repo = containerOf(t).read(dayRepositoryProvider);
    final s = (await repo.closedSummary(ids[0]))!;
    expect(s.cashRevenueCents, 1820);
    expect(s.cashReceiptCount, 1);
    expect(s.day.closedAt, isNotNull);
  });

  testWidgets('Drucker nicht bereit: Meldung, danach geht es', (t) async {
    final ids = await _twoClosedAndToday(t);
    await _tap(t, _segment);
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _tap(t, _printKey);
    expect(
      find.text(const PrintOutcome.failed(PrintProblem.unreachable).message),
      findsOneWidget,
    );
    printerOf(t).next = const PrintOutcome.ok();
    await _tap(t, _printKey);
    expect(printerOf(t).log, ['day-report:${ids[1]}', 'day-report:${ids[1]}']);
    expect(find.text('Bericht gedruckt.'), findsOneWidget);
  });

  testWidgets('während des Drucks gesperrt, doppelt getippt: ein Druck', (
    t,
  ) async {
    await _twoClosedAndToday(t);
    await _tap(t, _segment);
    final hold = Completer<void>();
    printerOf(t).hold = hold;
    await t.ensureVisible(find.byKey(_printKey));
    await t.tap(find.byKey(_printKey));
    await t.tap(find.byKey(_printKey));
    await t.pump();
    expect(printerOf(t).log, hasLength(1));
    expect(t.widget<PrimaryButton>(find.byKey(_printKey)).onPressed, isNull);
    hold.complete();
    await t.pumpAndSettle();
    expect(find.text('Bericht gedruckt.'), findsOneWidget);
  });

  testWidgets('ohne Drucker: Hinweis, Taste gesperrt, kein Druck', (t) async {
    await _twoClosedAndToday(t, printer: false);
    await _tap(t, _segment);
    expect(find.text('Kein Drucker eingerichtet.'), findsOneWidget);
    expect(t.widget<PrimaryButton>(find.byKey(_printKey)).onPressed, isNull);
    expect(printerOf(t).log, isEmpty);
  });

  testWidgets('noch kein abgeschlossener Tag: Hinweis, keine Taste', (t) async {
    await pumpClose(t, floatCents: 15000);
    await _tap(t, _segment);
    expect(
      find.text('Es gibt noch keinen abgeschlossenen Tag.'),
      findsOneWidget,
    );
    expect(find.byKey(_printKey), findsNothing);
  });

  testWidgets('mehr als eine Seite: "Ältere Tage zeigen" holt die älteren', (
    t,
  ) async {
    final clock = FixedClock(DateTime(2026, 10, 1, 11));
    await pumpClose(t, floatCents: 15000, openArea: false, clock: clock);
    final ids = <String>[];
    for (var i = 0; i <= pastDaysPage; i++) {
      if (i > 0) await sellCash(t, cart: bowlCart());
      ids.add(await _closeViaRepo(t, clock));
    }
    await openClose(t);
    await _tap(t, _segment);
    expect(find.byKey(Key('past-day-${ids.last}')), findsOneWidget);
    expect(find.byKey(Key('past-day-${ids.first}')), findsNothing);
    await _tap(t, const Key('past-days-more'));
    expect(find.byKey(Key('past-day-${ids.first}')), findsOneWidget);
    expect(find.byKey(const Key('past-days-more')), findsNothing);
    await _tap(t, Key('past-day-${ids.first}'));
    expect(find.text('Donnerstag, 1. Oktober'), findsOneWidget);
  });

  testWidgets('Tag, Frühere Tage, Tag: der offene Tag ist wieder da', (
    t,
  ) async {
    await _twoClosedAndToday(t);
    await _tap(t, _segment);
    await _tap(t, const Key('segment-Tag'));
    expect(find.byKey(const Key('count-next')), findsOneWidget);
    expect(find.byKey(const Key('past-days-scroll')), findsNothing);
  });
}
