// "Mehr" am Handgerät (Stufe 4b-1, Task 14, Spec 5.3, 5.5): Tisch wechseln,
// Tisch übergeben mit "Rückgängig" und Zwischenrechnung drucken, gegen eine
// echte Kassa mit Zentrale (Leitungen im Speicher). Jede Regel prüft die
// Kassa; das Handgerät zeigt nur ihre Antwort.

import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/settings_repository.dart' show PrinterKind;
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/handheld/handheld_order_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart';

Finder _key(String k) => find.byKey(Key(k));

/// Eine Runde an Tisch [number] an der Kassa (zwei Teigtaschen).
Future<void> _round(
  WidgetTester t,
  RegisterUnderTest r,
  int number, {
  String? orderId,
  String roundId = 'runde-1',
}) => handheldRun(
  t,
  r.placeAtRegister(
    orderId: orderId ?? 'tisch-$number',
    kind: OrderKind.table,
    number: number,
    roundId: roundId,
    lines: const Cart.empty().add(demo.teigtaschen).add(demo.teigtaschen),
    staff: r.anna,
  ),
).then((_) => handheldRun(t, r.untilPrinted()));

Future<Order> _order(WidgetTester t, RegisterUnderTest r, [String id = 'tisch-5']) async =>
    (await handheldRun<Order?>(t, r.orders.find(id)))!;

/// Öffnet Tisch [n] und "Mehr".
Future<void> _openMore(WidgetTester t, {int n = 5}) async {
  await t.tap(_key('hh-table-$n'));
  await t.pumpAndSettle();
  await t.tap(_key('hh-more'));
  await t.pumpAndSettle();
  expect(_key('hh-more-sheet'), findsOneWidget);
}

/// Wartet, bis keine Taste mehr "Wird gesendet …" zeigt.
Future<void> _untilSent(WidgetTester t) async {
  await t.pump();
  for (var i = 0; i < 400; i++) {
    if (find.text('Wird gesendet …').evaluate().isEmpty) break;
    await handheldTick(t);
  }
  expect(find.text('Wird gesendet …'), findsNothing);
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

/// Zählt das kurze Brummen (`HapticFeedback.vibrate`) bis zum Ende des
/// Tests.
int Function() _countBuzz(WidgetTester t) {
  var buzz = 0;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate' && call.arguments == null) {
        buzz++;
      }
      return null;
    },
  );
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return () => buzz;
}

String _title(WidgetTester t) =>
    t.widget<Text>(_key('hh-order-title')).data!;

void main() {
  testWidgets('ohne bestellte Zeilen gibt es "Mehr" nicht', (t) async {
    final register = await startRegister(t);
    await startLoggedInHandheld(t, register);
    await t.tap(_key('hh-table-5'));
    await t.pumpAndSettle();
    expect(_key('handheld-order'), findsOneWidget);
    expect(_key('hh-more'), findsNothing);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });

  testWidgets(
    '"Tisch wechseln" an freien Tisch 7: der Kopf zeigt Tisch 7; ein eben '
    'besetzter Tisch: "Tisch 9 ist besetzt."',
    (t) async {
      final register = await startRegister(t);
      await _round(t, register, 5);
      await _round(t, register, 3);
      await startLoggedInHandheld(t, register);
      await _openMore(t);
      expect(t.getRect(_key('hh-more')).height, greaterThanOrEqualTo(56));
      await t.tap(_key('hh-more-move'));
      await t.pumpAndSettle();
      // Nur freie Tische: 3 und 5 sind besetzt.
      expect(_key('hh-move-3'), findsNothing);
      expect(_key('hh-move-5'), findsNothing);
      expect(_key('hh-move-7'), findsOneWidget);
      expect(t.getRect(_key('hh-move-7')).height, greaterThanOrEqualTo(56));
      final runs = register.runner.runs.length;
      await t.tap(_key('hh-move-7'));
      await t.pump();
      await t.tap(_key('hh-move-7'), warnIfMissed: false);
      await _untilSent(t);
      expect(register.runner.runs.length, runs + 1);
      expect((await _order(t, register)).number, 7);
      expect(_key('hh-more-sheet'), findsNothing);
      expect(_title(t), 'Tisch 7 · Anna');
      // "Neu" gehört jetzt zu Tisch 7.
      expect(
        t.widget<HandheldOrderScreen>(_key('handheld-order')).target.place,
        'table:7',
      );

      // Tisch 9 wird an der Kassa besetzt, genau während des Auftrags.
      await t.tap(_key('hh-more'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-more-move'));
      await t.pumpAndSettle();
      register.runner.beforeRun = () async {
        await register.placeAtRegister(
          orderId: 'tisch-9',
          kind: OrderKind.table,
          number: 9,
          roundId: 'runde-9',
          lines: const Cart.empty().add(demo.teigtaschen),
          staff: register.ben,
        );
      };
      await t.tap(_key('hh-move-9'));
      await _untilSent(t);
      expect(find.text('Tisch 9 ist besetzt.'), findsOneWidget);
      expect((await _order(t, register)).number, 7);
      expect(_title(t), 'Tisch 7 · Anna');
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Tisch übergeben" an Ben: "Tisch 5 gehört jetzt Ben."; "Rückgängig" '
    'gibt zurück; bei "Nur wer zuständig ist" geht Anna danach zu den '
    'Tischen',
    (t) async {
      final register = await startRegister(t);
      await _round(t, register, 5);
      await startLoggedInHandheld(t, register);
      await _openMore(t);
      await t.tap(_key('hh-more-hand-over'));
      await t.pumpAndSettle();
      // Die anderen Personen, nicht Anna.
      expect(_key('hand-over-to-${register.anna.id}'), findsNothing);
      expect(_key('hand-over-to-${register.chef.id}'), findsOneWidget);
      expect(
        t.getRect(_key('hand-over-to-${register.ben.id}')).height,
        greaterThanOrEqualTo(56),
      );
      await t.tap(_key('hand-over-to-${register.ben.id}'));
      await _untilSent(t);
      expect((await _order(t, register)).ownerName, 'Ben');
      expect(find.text('Tisch 5 gehört jetzt Ben.'), findsOneWidget);
      expect(t.getRect(_key('undo')).height, greaterThanOrEqualTo(56));
      expect(_key('handheld-order'), findsOneWidget);
      await handheldUntil(t, find.text('Tisch 5 · Ben'));

      final runs = register.runner.runs.length;
      await t.tap(_key('undo'));
      await _untilSent(t);
      expect(register.runner.runs.length, runs + 1);
      expect((await _order(t, register)).ownerName, 'Anna');
      expect(find.text('Tisch 5 gehört jetzt Ben.'), findsNothing);
      await handheldUntil(t, find.text('Tisch 5 · Anna'));

      // "Nur wer zuständig ist": nach dem Übergeben gehört der Tisch nicht
      // mehr Anna; das Handgerät geht zu den Tischen, "Rückgängig" bleibt.
      await handheldRun(t, () async {
        await register.settings.save(
          (await register.settings.current()).copyWith(
            tableAccess: TableAccess.own,
          ),
        );
      }());
      for (var i = 0; i < 10; i++) {
        await handheldTick(t);
      }
      await t.tap(_key('hh-more'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-more-hand-over'));
      await t.pumpAndSettle();
      await t.tap(_key('hand-over-to-${register.ben.id}'));
      await _untilSent(t);
      await handheldUntil(t, _key('handheld-tables'));
      await t.pumpAndSettle();
      expect(_key('handheld-order'), findsNothing);
      expect(find.text('Tisch 5 gehört jetzt Ben.'), findsOneWidget);
      await t.tap(_key('undo'));
      await _untilSent(t);
      expect((await _order(t, register)).ownerName, 'Anna');

      // Nach sieben Sekunden ist der Hinweis weg.
      await t.tap(_key('hh-table-5'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-more'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-more-hand-over'));
      await t.pumpAndSettle();
      await t.tap(_key('hand-over-to-${register.ben.id}'));
      await _untilSent(t);
      await handheldUntil(t, _key('handheld-tables'));
      await t.pump(const Duration(seconds: 7));
      await t.pumpAndSettle();
      expect(find.text('Tisch 5 gehört jetzt Ben.'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Zwischenrechnung drucken": der Satz; an der Kassa druckt der '
    'Bondrucker (Attrappe) und der Eintrag steht; scheitert der Druck: der '
    'zweite Satz und ein Brummen; ohne Bondrucker: der dritte Satz',
    (t) async {
      final buzz = _countBuzz(t);
      final register = await startRegister(t);
      register.printInterims = true;
      await _round(t, register, 5);
      await startLoggedInHandheld(t, register);
      await _openMore(t);
      expect(
        t.getRect(_key('hh-more-interim')).height,
        greaterThanOrEqualTo(56),
      );
      await t.tap(_key('hh-more-interim'));
      await t.pump();
      await t.tap(_key('hh-more-interim'), warnIfMissed: false);
      await _untilSent(t);
      expect(
        find.text('Zwischenrechnung für Tisch 5 wird an der Kassa gedruckt.'),
        findsOneWidget,
      );
      await handheldRun(
        t,
        Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      expect(register.receiptPrinter.log.where((e) => e == 'raster'), hasLength(1));
      final events = await handheldRun(t, register.orders.events('tisch-5'));
      final interim = events.where(
        (e) => e.kind == OrderEventKind.interimPrinted,
      );
      expect(interim, hasLength(1));
      expect(interim.single.staffName, 'Anna');
      expect(buzz(), 0);

      // Der Drucker scheitert: die Kassa meldet es, das Handgerät brummt.
      register.receiptPrinter.next = const PrintOutcome.failed(
        PrintProblem.paperOut,
      );
      await t.tap(_key('hh-more'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-more-interim'));
      await _untilSent(t);
      await handheldUntil(
        t,
        find.text('Zwischenrechnung für Tisch 5 wurde nicht gedruckt.'),
      );
      expect(buzz(), 1);
      await t.pump(const Duration(seconds: 8));
      await t.pumpAndSettle();

      // Ohne Bondrucker.
      await handheldRun(t, () async {
        await register.settings.save(
          (await register.settings.current()).copyWith(
            printerKind: PrinterKind.none,
          ),
        );
      }());
      await t.tap(_key('hh-more'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-more-interim'));
      await _untilSent(t);
      expect(
        find.text('An der Kassa ist kein Bondrucker eingerichtet.'),
        findsOneWidget,
      );
      expect(buzz(), 1);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('"Mehr" bei Kartenzahlung offen: gesperrt; mit "Neu" nicht '
      'leer: Zwischenrechnung und Tisch wechseln gesperrt mit "Zuerst '
      'bestellen."', (t) async {
    final register = await startRegister(t);
    await _round(t, register, 5);
    await startLoggedInHandheld(t, register);
    await t.tap(_key('hh-table-5'));
    await t.pumpAndSettle();
    await t.tap(_key('hh-cat-snacks'));
    await t.pump();
    await t.tap(_key('hh-item-teigtaschen'));
    await t.pump();
    await t.tap(_key('hh-more'));
    await t.pumpAndSettle();
    expect(find.text('Zuerst bestellen.'), findsWidgets);
    final runs = register.runner.runs.length;
    await t.tap(_key('hh-more-interim'), warnIfMissed: false);
    await t.tap(_key('hh-more-move'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(_key('hh-move-7'), findsNothing);
    for (var i = 0; i < 10; i++) {
      await handheldTick(t);
    }
    expect(register.runner.runs.length, runs);
    // Übergeben geht auch mit "Neu".
    await t.tap(_key('hh-more-hand-over'));
    await t.pumpAndSettle();
    expect(_key('hand-over-to-${register.ben.id}'), findsOneWidget);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });
}
