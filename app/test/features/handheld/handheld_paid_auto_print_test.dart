// Stufe 4b-2a, Fixwelle (Spec 11.3 Punkt 17, 11.10 Punkt 47): Bei "Digital,
// Druck auf Wunsch" verlangt das Handgerät nach fünf Sekunden ohne Code
// einmal den Druck, mit `auto`. "Kein Internet. Der Bon wird an der Kassa
// gedruckt." steht nur, wenn die Kassa darauf `ok` sagt; geht der Auftrag
// nicht hinaus oder sagt sie ab, steht "Bitte den Bon an der Kassa
// drucken." (und kein "Bon drucken", das einen zweiten Zettel machen
// könnte). Gegen eine echte Kassa (handheld_cash_rig.dart).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/remote/command.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart' show handheldRun, handheldTick,
    handheldUntil;
import 'handheld_cash_rig.dart';

Finder _key(String k) => find.byKey(Key(k));

Finder _in(String key, String text) => find.descendant(
  of: _key(key),
  matching: find.text(text),
  matchRoot: true,
);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pump();
}

Future<void> _ticks(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await handheldTick(t);
  }
}

/// Kassa ("Digital, Druck auf Wunsch", Bondrucker) mit Tisch 5 (zwei Gemüse
/// Bowl, 18,40 €); das Handgerät bezahlt mit 20 € und steht auf "Bezahlt".
Future<CashRegister> _paid(WidgetTester t) async {
  final register = await startCashRegister(
    t,
    mode: ReceiptMode.digitalOnRequest,
    printer: true,
  );
  await handheldRun(
    t,
    register.placeAtRegister(
      orderId: 'tisch-5',
      number: 5,
      lines: const Cart.empty()
          .add(
            demo.catalog.item('gemuese-bowl'),
            options: [demo.normal, demo.reis],
            lineId: 'bowl',
          )
          .setQuantity('bowl', 2),
    ),
  );
  await startCashHandheld(t, register);
  await t.tap(_key('hh-table-5'));
  await _settle(t);
  await t.tap(_key('hh-pay'));
  await _settle(t);
  await t.tap(_key('hh-pay-all'));
  await _settle(t);
  await t.tap(_key('hh-cash-suggest-2000'));
  await t.pump();
  await t.tap(_key('hh-cash-done'));
  await handheldUntil(t, _key('hh-paid'));
  await t.pump();
  expect(_key('hh-paid-qr-wait'), findsOneWidget);
  return register;
}

void main() {
  testWidgets(
    'der Code kommt nicht: PrintReceipt mit auto; "Kein Internet. Der Bon '
    'wird an der Kassa gedruckt." nach dem ok der Kassa',
    (t) async {
      final register = await _paid(t);
      await handheldUntil(t, _key('hh-paid-printing'), steps: 200);
      await t.pump();
      final prints = register.runner.of<PrintReceipt>();
      expect(prints, hasLength(1));
      expect(prints.single.auto, isTrue);
      expect(
        _in(
          'hh-paid-printing',
          'Kein Internet. Der Bon wird an der Kassa gedruckt.',
        ),
        findsOneWidget,
      );
      expect(_key('hh-paid-message'), findsNothing);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'die Kassa sagt zum Druck von selbst ab: "Bitte den Bon an der Kassa '
    'drucken.", kein "wird gedruckt", kein "Bon drucken"',
    (t) async {
      final register = await _paid(t);
      register.runner.answerOnce(
        'printReceipt',
        const RemoteAnswer.refused(Refusal.notAllowed),
      );
      await handheldUntil(t, _key('hh-paid-message'), steps: 200);
      await t.pump();
      expect(register.runner.of<PrintReceipt>(), hasLength(1));
      expect(
        _in('hh-paid-message', 'Bitte den Bon an der Kassa drucken.'),
        findsOneWidget,
      );
      expect(_key('hh-paid-printing'), findsNothing);
      expect(_key('hh-paid-print'), findsNothing);
      expect(_key('hh-paid-qr-wait'), findsNothing);
      expect(_in('hh-paid-done', 'Fertig'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'die Verbindung reißt vor den fünf Sekunden: kein "wird gedruckt", '
    'sondern "Bitte den Bon an der Kassa drucken."',
    (t) async {
      final register = await _paid(t);
      await _ticks(t, 20);
      register.cut();
      await handheldUntil(t, _key('hh-paid-message'), steps: 600);
      await t.pump();
      expect(
        _in('hh-paid-message', 'Bitte den Bon an der Kassa drucken.'),
        findsOneWidget,
      );
      expect(_key('hh-paid-printing'), findsNothing);
      expect(_key('hh-paid-print'), findsNothing);
      expect(register.runner.of<PrintReceipt>(), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );
}
