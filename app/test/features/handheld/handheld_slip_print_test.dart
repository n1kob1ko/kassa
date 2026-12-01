// "Drucken" bei "Küchenbon fehlt" am Handgerät (Stufe 4b-1, Task 14,
// Nachbesserung): der Auftrag PrintSlip geht wie jeder Auftrag, der kein
// "Bestellen" ist, über sendOnce. Einmal gesendet, die Taste gesperrt,
// solange er unterwegs ist; eine Ablehnung zeigt ihren Satz; ohne Antwort
// fragt es einmal nach und sagt sonst "Keine Antwort von der Kassa.".

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart';

Finder _key(String k) => find.byKey(Key(k));

final _print = find.descendant(
  of: _key('hh-slip-missing'),
  matching: _key('hh-slip-print'),
);

/// Tisch 5: Teigtaschen an die Küche, der Druck scheitert: "Küchenbon
/// fehlt: Tisch 5" mit "Drucken".
Future<RegisterUnderTest> _slipMissing(WidgetTester t) async {
  final register = await startRegister(t);
  await startLoggedInHandheld(t, register);
  await t.pumpAndSettle();
  register.printer.next = const PrintOutcome.failed(PrintProblem.timeout);
  await handheldRun(
    t,
    register.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-5',
      lines: const Cart.empty().add(demo.teigtaschen),
      staff: register.chef,
    ),
  );
  await handheldUntil(t, _key('hh-slip-missing'));
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
  expect(_print, findsOneWidget);
  return register;
}

/// Wartet, bis "Drucken" nicht mehr "Wird gesendet …" zeigt.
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
  await t.pump();
}

void main() {
  testWidgets('zweimal schnell "Drucken": genau ein Auftrag; während des '
      'Sendens "Wird gesendet …" und kein Tipp; danach druckt die Kassa', (
    t,
  ) async {
    final register = await _slipMissing(t);
    final runs = register.runner.runs.length;
    // Die Kassa hält den Auftrag an.
    final hold = Completer<void>();
    register.runner.beforeRun = () => hold.future;
    register.printer.next = const PrintOutcome.ok();

    await t.tap(_print);
    await t.pump();
    await t.tap(_print, warnIfMissed: false);
    await t.pump();
    for (var i = 0; i < 20; i++) {
      await handheldTick(t);
    }
    expect(
      find.descendant(of: _print, matching: find.text('Wird gesendet …')),
      findsOneWidget,
    );
    // Noch ein Tipp während des Sendens: nichts.
    await t.tap(_print, warnIfMissed: false);
    await t.pump();
    for (var i = 0; i < 20; i++) {
      await handheldTick(t);
    }
    expect(register.runner.runs.length, runs + 1);

    hold.complete();
    for (var i = 0; i < 200; i++) {
      if (_key('hh-slip-missing').evaluate().isEmpty) break;
      await handheldTick(t);
    }
    expect(_key('hh-slip-missing'), findsNothing);
    expect(register.runner.runs.length, runs + 1);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });

  testWidgets('eine Ablehnung der Kassa zeigt ihren Satz', (t) async {
    final register = await _slipMissing(t);
    register.runner.answerNext = const RemoteAnswer.refused(
      Refusal.noPrinter,
    );
    await t.tap(_print);
    await _untilSent(t);
    expect(
      find.text('An der Kassa ist kein Bondrucker eingerichtet.'),
      findsOneWidget,
    );
    // Die Taste nimmt wieder Tipps.
    expect(find.text('Drucken'), findsOneWidget);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });

  testWidgets('die Antwort geht verloren: die Nachfrage bringt sie; der '
      'Auftrag geht verloren: "Keine Antwort von der Kassa.", nie noch '
      'einmal gesendet', (t) async {
    final register = await _slipMissing(t);

    // Der Auftrag geht verloren: die Kassa kennt ihn nicht.
    var runs = register.runner.runs.length;
    register.links.last.$1.dropNext(1);
    await t.tap(_print);
    await _untilSent(t);
    expect(
      find.text('Keine Antwort von der Kassa. Der Stand zeigt, was gilt.'),
      findsOneWidget,
    );
    expect(
      handheldContainer(t).read(clientStateProvider).phase,
      LinkPhase.online,
    );
    for (var i = 0; i < 200; i++) {
      await handheldTick(t);
    }
    expect(register.runner.runs.length, runs);
    expect(_key('hh-slip-missing'), findsOneWidget);

    // Der Auftrag kommt an, die Antwort geht verloren: die Nachfrage bringt
    // sie, kein Satz.
    await t.pumpAndSettle();
    runs = register.runner.runs.length;
    register.printer.next = const PrintOutcome.ok();
    register.links.last.$2.dropNext(1);
    await t.tap(_print);
    await _untilSent(t);
    for (var i = 0; i < 200; i++) {
      if (_key('hh-slip-missing').evaluate().isEmpty) break;
      await handheldTick(t);
    }
    expect(_key('hh-slip-missing'), findsNothing);
    expect(register.runner.runs.length, runs + 1);
    expect(find.textContaining('Keine Antwort'), findsNothing);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });
}
