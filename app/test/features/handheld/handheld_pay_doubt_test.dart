// Stufe 4b-2a, Task 12 (Spec 5.2): eine Zahlung im Zweifel am Handgerät.
// Über den Tischen steht je festgehaltener Zahlung eine Zeile, bis sie
// geklärt und bestätigt ist; an der Bestellung mit einer Zahlung im Zweifel
// sind "Zahlen", "Bestellen" und "Neu" gesperrt; andere Tische gehen. Gegen
// eine echte Kassa, die bar kassiert (handheld_cash_rig.dart); das
// Handgerät ist die ganze App und kann neu starten.

import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show ReceiptMode;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart'
    show enterHandheldPin, handheldRun, handheldTick, handheldUntil;
import 'handheld_cash_rig.dart';

const _sent5 =
    'Tisch 5: Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa '
    'antwortet.';
const _doubt =
    'Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet.';
const _paid5 = 'Tisch 5: bezahlt. Rückgeld 1,60 €';
const _notPaid5 =
    'Tisch 5 ist noch nicht bezahlt. Bitte noch einmal abschließen.';
const _check5 = 'Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist.';

Finder _key(String k) => find.byKey(Key(k));

Finder _in(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching, matchRoot: true);

/// Jede Zeile zu einer Zahlung über den Tischen.
final _anyLine = find.byWidgetPredicate((w) {
  final k = w.key;
  return k is ValueKey<String> &&
      k.value.startsWith('hh-pay-line-') &&
      !const {
        'hh-pay-line-show',
        'hh-pay-line-ok',
        'hh-pay-line-more',
      }.contains(k.value);
});

bool _enabled(WidgetTester t, String key) =>
    t.widget<PrimaryButton>(_key(key)).onPressed != null;

/// Zwei Gemüse Bowl mit Reis zu 9,20 €: 18,40 €.
Cart _twoBowls() => const Cart.empty()
    .add(
      demo.catalog.item('gemuese-bowl'),
      options: [demo.normal, demo.reis],
      lineId: 'bowl',
    )
    .setQuantity('bowl', 2);

List<HandheldPayment> _open(WidgetTester t) =>
    cashContainer(t).read(handheldPaymentsProvider).open.value;

LinkPhase _phase(WidgetTester t) =>
    cashContainer(t).read(clientStateProvider).phase;

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pump();
}

Future<void> _until(
  WidgetTester t,
  bool Function() check, {
  int steps = 400,
  String what = 'kam nicht',
}) async {
  for (var i = 0; i < steps && !check(); i++) {
    await handheldTick(t);
  }
  expect(check(), isTrue, reason: what);
  await t.pump();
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

/// Kassa mit Tisch 5 und Tisch 6 (Anna, je zwei Bowls, 18,40 €) und das
/// Handgerät, gekoppelt, noch nicht gestartet.
Future<(CashRegister, CashHandheldApp)> _pair(
  WidgetTester t, {
  FixedClock? clock,
  ReceiptMode mode = ReceiptMode.alwaysPrint,
}) async {
  final register = await startCashRegister(t, mode: mode);
  for (final n in [5, 6]) {
    await handheldRun(
      t,
      register.placeAtRegister(
        orderId: 'tisch-$n',
        number: n,
        lines: _twoBowls(),
      ),
    );
  }
  final app = await CashHandheldApp.pair(t, register, clock: clock);
  return (register, app);
}

/// Wie [_pair], gestartet, Anna angemeldet: die Tische.
Future<(CashRegister, CashHandheldApp)> _start(
  WidgetTester t, {
  FixedClock? clock,
  ReceiptMode mode = ReceiptMode.alwaysPrint,
}) async {
  final (register, app) = await _pair(t, clock: clock, mode: mode);
  await app.start();
  await app.login();
  return (register, app);
}

/// Tisch [n], "Zahlen", "Alles", "20": "Bar" mit 18,40 €.
Future<void> _toCash(WidgetTester t, int n) async {
  await t.tap(_key('hh-table-$n'));
  await _settle(t);
  expect(_key('handheld-order'), findsOneWidget);
  expect(_enabled(t, 'hh-pay'), isTrue);
  await t.tap(_key('hh-pay'));
  await _settle(t);
  await t.tap(_key('hh-pay-all'));
  await _settle(t);
  expect(_key('hh-cash'), findsOneWidget);
  await t.tap(_key('hh-cash-suggest-2000'));
  await t.pump();
}

/// Tisch [n], "Zahlen", "Getrennt", eine Bowl, "Weiter": "Bar" mit 9,20 €
/// ("Passend"). Danach ist an der Bestellung noch eine Bowl offen.
Future<void> _toCashOneBowl(WidgetTester t, CashRegister r, int n) async {
  final order = (await handheldRun(t, r.orders.find('tisch-$n')))!;
  final bowl = order.lines
      .firstWhere((l) => l.snapshot.itemId == 'gemuese-bowl')
      .id;
  await t.tap(_key('hh-table-$n'));
  await _settle(t);
  await t.tap(_key('hh-pay'));
  await _settle(t);
  await t.tap(_key('hh-pay-split'));
  await _settle(t);
  await t.tap(_key('hh-split-line-$bowl'));
  await t.pump();
  await t.tap(_key('hh-split-next'));
  await _settle(t);
  expect(_key('hh-cash'), findsOneWidget);
  await t.tap(_key('hh-cash-exact'));
  await t.pump();
}

/// In "Neu" an [place] liegt schon etwas (etwa von vorher): "Bestellen" ist
/// gesperrt, mit dem Satz [message], und ein Tipp schickt nichts. Danach ist
/// "Neu" wieder leer.
Future<void> _expectPlaceLocked(
  WidgetTester t,
  CashRegister register,
  String place,
  String message,
) async {
  final drafts = cashContainer(t).read(handheldDraftsProvider);
  await handheldRun(t, drafts.update(place, (c) => c.add(demo.teigtaschen)));
  await _settle(t);
  expect(_key('hh-place'), findsOneWidget);
  expect(_enabled(t, 'hh-place'), isFalse);
  expect(_in(_key('hh-order-message'), find.text(message)), findsOneWidget);
  final runs = register.runner.commands.length;
  await t.tap(_key('hh-place'), warnIfMissed: false);
  await _settle(t);
  expect(register.runner.commands.length, runs);
  await handheldRun(t, drafts.update(place, (_) => const Cart.empty()));
  await _settle(t);
}

/// "Neu" an [place] nimmt keinen Tipp auf die Karte.
Future<void> _expectNewLocked(WidgetTester t, String place) async {
  final drafts = cashContainer(t).read(handheldDraftsProvider);
  await t.tap(_key('hh-cat-${demo.teigtaschen.categoryId}'));
  await t.pump();
  await t.ensureVisible(_key('hh-item-${demo.teigtaschen.id}'));
  await t.pump();
  await t.tap(_key('hh-item-${demo.teigtaschen.id}'), warnIfMissed: false);
  await _settle(t);
  expect(drafts.drafts.value[place]?.cart.isEmpty ?? true, isTrue);
}

/// "Abschließen"; die Kassa bucht, aber ihre Antwort geht verloren (die
/// Kassa schickt auf den Leitungen von jetzt nichts mehr). Danach stehen
/// die Tische, und die Verbindung steht wieder.
Future<void> _finishAnswerLost(WidgetTester t, CashRegister register) async {
  register.runner.afterRun = (_, _) async {
    for (final (_, reg) in register.links) {
      reg.onSend = (_) => null;
    }
  };
  await t.tap(_key('hh-cash-done'));
  await handheldUntil(t, _key('handheld-tables'), steps: 400);
  await _until(t, () => _phase(t) == LinkPhase.online, what: 'online');
}

/// "Abschließen"; die Kassa bucht, die Antwort geht verloren, und die Kassa
/// ist danach nicht erreichbar. Danach stehen die Tische, ohne Verbindung.
Future<void> _finishAndCut(WidgetTester t, CashRegister register) async {
  register.runner.afterRun = (_, _) async => register.cut();
  await t.tap(_key('hh-cash-done'));
  await handheldUntil(t, _key('handheld-tables'), steps: 400);
  await t.pump();
}

/// "Abschließen"; der Auftrag kommt nie bei der Kassa an.
Future<void> _finishLost(WidgetTester t, CashRegister register) async {
  register.links.last.$1.dropNext(1);
  await t.tap(_key('hh-cash-done'));
  await handheldUntil(t, _key('handheld-tables'), steps: 400);
  await t.pump();
}

/// Die Zeile der einzigen Zahlung.
Finder _line(WidgetTester t) =>
    _key('hh-pay-line-${_open(t).single.receiptId}');

/// "Bezahlt" bis "Fertig" für eine Zahlung, die gleich gebucht ist.
Future<void> _payTable(WidgetTester t, int n) async {
  await _toCash(t, n);
  await t.tap(_key('hh-cash-done'));
  await handheldUntil(t, _key('hh-paid'), steps: 400);
  await t.pump();
  await t.tap(_key('hh-paid-done'));
  await _settle(t);
  expect(_key('handheld-tables'), findsOneWidget);
}

HandheldPaymentRecord _record(
  CashRegister register,
  int table,
  int minute, {
  String? orderId,
}) => HandheldPaymentRecord(
  receiptId: 'bon-$table',
  commandId: 'auftrag-$table',
  orderId: orderId ?? 'tisch-$table',
  orderKind: OrderKind.table,
  orderNumber: table,
  units: const [(lineId: 'bowl', quantity: 2)],
  dueCents: 1840,
  givenCents: 2000,
  staffId: register.anna.id,
  sentAt: DateTime(2026, 12, 1, 16, minute),
  state: HandheldPaymentState.sent,
);

Map<String, dynamic> _paidAnswer(int number) => {
  'number': number,
  'totalCents': 1840,
  'givenCents': 2000,
  'changeCents': 160,
  'mode': 'alwaysPrint',
  'printing': true,
  'printer': true,
  'orderOpen': false,
};

/// Abmelden, dann mit [pin] anmelden: die Tische.
Future<void> _switchTo(WidgetTester t, String pin) async {
  await t.tap(_key('hh-logout'));
  await handheldUntil(t, _key('handheld-pin'));
  await t.pumpAndSettle();
  await enterHandheldPin(t, pin);
  await handheldUntil(t, _key('handheld-tables'));
  await t.pump();
}

/// Tisch 5 öffnen: "Zahlen" geht, kein Satz; "Neu" nimmt einen Tipp, und
/// "Bestellen" geht; danach ist "Neu" wieder leer und die Tische stehen.
Future<void> _expectTable5Free(WidgetTester t) async {
  await t.tap(_key('hh-table-5'));
  await _settle(t);
  expect(_key('handheld-order'), findsOneWidget);
  expect(_enabled(t, 'hh-pay'), isTrue);
  expect(_key('hh-order-message'), findsNothing);
  final drafts = cashContainer(t).read(handheldDraftsProvider);
  await t.tap(_key('hh-cat-${demo.teigtaschen.categoryId}'));
  await t.pump();
  await t.ensureVisible(_key('hh-item-${demo.teigtaschen.id}'));
  await t.pump();
  await t.tap(_key('hh-item-${demo.teigtaschen.id}'), warnIfMissed: false);
  await _settle(t);
  expect(drafts.drafts.value['table:5']?.cart.isEmpty, isFalse);
  expect(_enabled(t, 'hh-place'), isTrue);
  await handheldRun(t, drafts.update('table:5', (_) => const Cart.empty()));
  await t.tap(_key('handheld-order-back'));
  await _settle(t);
}

void main() {
  testWidgets(
    '"Bar abschließen", die Antwort geht verloren: Tische mit der Zeile zum '
    'Zweifel; Tisch 5 nimmt weder hh-pay noch hh-place; Tisch 6 lässt sich '
    'kassieren',
    (t) async {
      final (register, app) = await _start(t);
      // Die Nachfrage bleibt ohne Antwort: Die Zahlung bleibt im Zweifel,
      // während die Verbindung steht.
      app.muted = true;
      // Eine von zwei Bowls: Die Bestellung bleibt offen.
      await _toCashOneBowl(t, register, 5);
      await _finishAnswerLost(t, register);
      expect(await handheldRun(t, register.sales()), hasLength(1));

      // Über den Tischen: die Zeile zum Zweifel, ohne Taste.
      expect(_open(t).single.state, HandheldPaymentState.sent);
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);
      expect(_in(_line(t), _key('hh-pay-line-show')), findsNothing);
      expect(_in(_line(t), _key('hh-pay-line-ok')), findsNothing);
      expect(_anyLine, findsOneWidget);

      // Tisch 5: "Zahlen" gesperrt, mit dem Satz zum Zweifel.
      await t.tap(_key('hh-table-5'));
      await _settle(t);
      expect(_key('handheld-order'), findsOneWidget);
      expect(_key('hh-pay'), findsOneWidget);
      expect(_enabled(t, 'hh-pay'), isFalse);
      expect(_in(_key('hh-order-message'), find.text(_doubt)), findsOneWidget);
      await t.tap(_key('hh-pay'), warnIfMissed: false);
      await _settle(t);
      expect(_key('hh-pay-choice'), findsNothing);
      expect(_key('hh-cash'), findsNothing);

      // "Neu" nimmt keinen Tipp, "Bestellen" ist gesperrt.
      await _expectNewLocked(t, 'table:5');
      await _expectPlaceLocked(t, register, 'table:5', _doubt);
      await t.tap(_key('handheld-order-back'));
      await _settle(t);

      // Tisch 6 lässt sich kassieren.
      await _payTable(t, 6);
      expect(await handheldRun(t, register.sales()), hasLength(2));
      expect(register.runner.of<PayCash>(), hasLength(2));
      // Die Zeile zu Tisch 5 steht weiter da.
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'die Verbindung kommt wieder, gebucht: die Zeile wird "Tisch 5: '
    'bezahlt. Rückgeld 1,60 €", es brummt einmal; "Beleg zeigen" öffnet '
    'hh-paid; "Fertig" entfernt die Zeile',
    (t) async {
      final (register, _) = await _start(t);
      final buzz = _countBuzz(t);
      await _toCash(t, 5);
      await _finishAndCut(t, register);
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);
      expect(buzz(), 0);

      register.reachable = true;
      await handheldUntil(t, find.text(_paid5), steps: 600);
      expect(_open(t).single.state, HandheldPaymentState.paid);
      expect(_in(_line(t), find.text(_paid5)), findsOneWidget);
      expect(_in(_line(t), _key('hh-pay-line-show')), findsOneWidget);
      expect(find.text('Beleg zeigen'), findsOneWidget);
      expect(buzz(), 1);
      await _settle(t);
      expect(buzz(), 1);

      await t.tap(_in(_line(t), _key('hh-pay-line-show')));
      await _settle(t);
      expect(_key('hh-paid'), findsOneWidget);
      expect(
        _in(_key('hh-paid-change'), find.text('1,60 €')),
        findsOneWidget,
      );
      await t.tap(_key('hh-paid-done'));
      await _settle(t);
      expect(_key('handheld-tables'), findsOneWidget);
      expect(_anyLine, findsNothing);
      expect(_open(t), isEmpty);
      expect(await handheldRun(t, register.sales()), hasLength(1));
      expect(register.runner.of<PayCash>(), hasLength(1));
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'nicht gebucht: "Tisch 5 ist noch nicht bezahlt. …"; "Verstanden" '
    'entfernt die Zeile; der Tisch lässt sich wieder kassieren und bucht '
    'einmal',
    (t) async {
      final (register, _) = await _start(t);
      await _toCash(t, 5);
      await _finishLost(t, register);
      await handheldUntil(t, find.text(_notPaid5), steps: 600);
      expect(_open(t).single.state, HandheldPaymentState.notPaid);
      expect(_in(_line(t), find.text(_notPaid5)), findsOneWidget);
      expect(_in(_line(t), _key('hh-pay-line-ok')), findsOneWidget);
      expect(find.text('Verstanden'), findsOneWidget);
      expect(await handheldRun(t, register.sales()), isEmpty);
      expect(register.runner.of<PayCash>(), isEmpty);

      await t.tap(_in(_line(t), _key('hh-pay-line-ok')));
      await _settle(t);
      expect(_anyLine, findsNothing);
      expect(_open(t), isEmpty);

      await _payTable(t, 5);
      expect(await handheldRun(t, register.sales()), hasLength(1));
      expect(register.runner.of<PayCash>(), hasLength(1));
      expect(_anyLine, findsNothing);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'Neustart der App im Zweifel: nach PIN und Verbinden steht die Zeile da '
    'und klärt sich',
    (t) async {
      final (register, app) = await _start(t);
      await _toCash(t, 5);
      await _finishAndCut(t, register);
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);

      await app.end();
      register.reachable = true;
      // Erst bleibt die Nachfrage ohne Antwort: So steht die Zeile nach dem
      // Anmelden noch im Zweifel da.
      app.muted = true;
      await app.start();
      await app.login();
      expect(_open(t).single.state, HandheldPaymentState.sent);
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);

      app.muted = false;
      await handheldUntil(t, find.text(_paid5), steps: 600);
      expect(_in(_line(t), find.text(_paid5)), findsOneWidget);
      await t.tap(_in(_line(t), _key('hh-pay-line-show')));
      await _settle(t);
      expect(
        _in(_key('hh-paid-change'), find.text('1,60 €')),
        findsOneWidget,
      );
      await t.tap(_key('hh-paid-done'));
      await _settle(t);
      expect(_anyLine, findsNothing);
      expect(await handheldRun(t, register.sales()), hasLength(1));
      expect(register.runner.of<PayCash>(), hasLength(1));
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'älter als sechs Stunden und der Kassa unbekannt: "Bitte an der Kassa '
    'nachsehen, ob Tisch 5 bezahlt ist."',
    (t) async {
      final clock = FixedClock(DateTime(2026, 12, 1, 17));
      final (register, app) = await _start(t, clock: clock);
      app.muted = true;
      await _toCash(t, 5);
      await _finishLost(t, register);
      await _until(t, () => _phase(t) == LinkPhase.online, what: 'online');
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);

      clock.value = clock.value.add(const Duration(hours: 7));
      app.muted = false;
      await handheldUntil(t, find.text(_check5), steps: 600);
      expect(_open(t).single.state, HandheldPaymentState.check);
      expect(_in(_line(t), find.text(_check5)), findsOneWidget);
      expect(_in(_line(t), _key('hh-pay-line-ok')), findsOneWidget);
      expect(find.text(_notPaid5), findsNothing);

      // Bis "Verstanden" ist Tisch 5 gesperrt (kein doppeltes Zahlen).
      await t.tap(_key('hh-table-5'));
      await _settle(t);
      expect(_enabled(t, 'hh-pay'), isFalse);
      expect(
        _in(_key('hh-order-message'), find.text(_check5)),
        findsOneWidget,
      );
      await t.tap(_key('handheld-order-back'));
      await _settle(t);

      await t.tap(_in(_line(t), _key('hh-pay-line-ok')));
      await _settle(t);
      expect(_anyLine, findsNothing);
      await t.tap(_key('hh-table-5'));
      await _settle(t);
      expect(_enabled(t, 'hh-pay'), isTrue);
      expect(await handheldRun(t, register.sales()), isEmpty);
      expect(register.runner.of<PayCash>(), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'Anna hat eine Zahlung im Zweifel und meldet sich ab; Ben meldet sich '
    'an: Ben sieht die Zeile nicht, Tisch 5 ist für ihn trotzdem gesperrt; '
    'Anna meldet sich wieder an: die Zeile steht da',
    (t) async {
      final (register, app) = await _start(t);
      app.muted = true;
      await _toCash(t, 5);
      await _finishAnswerLost(t, register);
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);

      await t.tap(_key('hh-logout'));
      await handheldUntil(t, _key('handheld-pin'));
      await t.pumpAndSettle();
      await enterHandheldPin(t, '3333');
      await handheldUntil(t, _key('handheld-tables'));
      await t.pump();
      expect(find.text('Ben'), findsWidgets);
      expect(_anyLine, findsNothing);
      expect(_open(t), hasLength(1));

      // Die Kassa hat Tisch 5 ganz gebucht: Er sieht frei aus. Ben kann an
      // ihm trotzdem nichts bestellen, solange die Zahlung im Zweifel ist.
      expect(
        (await handheldRun(t, register.orders.find('tisch-5')))!.hasOpen,
        isFalse,
      );
      await t.tap(_key('hh-table-5'));
      await _settle(t);
      expect(_key('handheld-order'), findsOneWidget);
      expect(_key('hh-pay'), findsNothing);
      await _expectNewLocked(t, 'table:5');
      await _expectPlaceLocked(t, register, 'table:5', _doubt);
      await t.tap(_key('handheld-order-back'));
      await _settle(t);

      await t.tap(_key('hh-logout'));
      await handheldUntil(t, _key('handheld-pin'));
      await t.pumpAndSettle();
      await app.login();
      await t.pump();
      expect(_in(_line(t), find.text(_sent5)), findsOneWidget);
      expect(_anyLine, findsOneWidget);
      expect(await handheldRun(t, register.sales()), hasLength(1));
      expect(register.runner.of<PayCash>(), hasLength(1));
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'fünf festgehaltene Zahlungen: drei Zeilen und "+ 2 weitere"; die '
    'Kacheln der Tische bleiben erreichbar (360 x 640, Schrift 1,3)',
    (t) async {
      final (register, app) = await _pair(t);
      // Fünf gebuchte Zahlungen, die älteste zuerst (Tisch 1 bis 5).
      for (var n = 1; n <= 5; n++) {
        await app.seed(
          _record(register, n, n),
          state: HandheldPaymentState.paid,
          answer: _paidAnswer(1040 + n),
        );
      }
      await app.start(textScale: 1.3);
      await app.login();
      expect(_open(t), hasLength(5));
      expect(_anyLine, findsNWidgets(3));
      for (final n in [1, 2, 3]) {
        expect(_key('hh-pay-line-bon-$n'), findsOneWidget, reason: '$n');
        expect(
          _in(
            _key('hh-pay-line-bon-$n'),
            find.text('Tisch $n: bezahlt. Rückgeld 1,60 €'),
          ),
          findsOneWidget,
        );
      }
      expect(_key('hh-pay-line-bon-4'), findsNothing);
      expect(_key('hh-pay-line-bon-5'), findsNothing);
      expect(
        _in(_key('hh-pay-line-more'), find.text('+ 2 weitere')),
        findsOneWidget,
      );
      // Die älteste steht oben.
      expect(
        t.getTopLeft(_key('hh-pay-line-bon-1')).dy,
        lessThan(t.getTopLeft(_key('hh-pay-line-bon-2')).dy),
      );
      for (final k in ['hh-pay-line-more', 'hh-pay-line-show']) {
        final size = t.getSize(_key(k).first);
        expect(size.height, greaterThanOrEqualTo(56), reason: k);
        expect(size.width, greaterThanOrEqualTo(56), reason: k);
      }
      expect(t.takeException(), isNull);

      // Die Kacheln bleiben erreichbar: die erste und die letzte.
      for (final n in [1, 12]) {
        await t.ensureVisible(_key('hh-table-$n'));
        await t.pumpAndSettle();
        final r = t.getRect(_key('hh-table-$n'));
        expect(r.top, greaterThanOrEqualTo(0), reason: 'Tisch $n bei $r');
        expect(r.bottom, lessThanOrEqualTo(640), reason: 'Tisch $n bei $r');
      }
      await t.tap(_key('hh-table-12'));
      await _settle(t);
      expect(_key('handheld-order'), findsOneWidget);
      await t.tap(_key('handheld-order-back'));
      await _settle(t);

      // "+ 2 weitere" zeigt alle fünf.
      await t.ensureVisible(_key('hh-pay-line-more'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-pay-line-more'));
      await t.pumpAndSettle();
      expect(_anyLine, findsNWidgets(5));
      expect(_key('hh-pay-line-more'), findsNothing);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'ab dem ersten Tipp auf "Abschließen" ist die Bestellung gesperrt; ist '
    'die Zahlung festgehalten, haben es die Zuhörer gehört',
    (t) async {
      final (register, _) = await _start(t);
      final payments = cashContainer(t).read(handheldPaymentsProvider);
      var heard = 0;
      void listener() => heard++;
      payments.open.addListener(listener);
      addTearDown(() => payments.open.removeListener(listener));
      await _toCash(t, 5);
      final gate = register.runner.holdNextPay();
      expect(payments.inDoubt('tisch-5'), isFalse);
      await t.tap(_key('hh-cash-done'));
      // Vom ersten Tipp an gesperrt.
      expect(payments.inDoubt('tisch-5'), isTrue);
      // Der Auftrag ist bei der Kassa, die Antwort steht aus: festgehalten,
      // gesperrt, und die Zuhörer haben es gehört.
      await handheldRun(t, gate.reached);
      expect(payments.inDoubt('tisch-5'), isTrue);
      expect(_open(t).single.state, HandheldPaymentState.sent);
      expect(heard, greaterThan(0));
      gate.release();
      await handheldUntil(t, _key('hh-paid'), steps: 400);
      expect(payments.inDoubt('tisch-5'), isFalse);
      await t.tap(_key('hh-paid-done'));
      await _settle(t);
      expect(_open(t), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'eine alte Zahlung von Anna (check) an Tisch 5: Ben ist dort nicht '
    'gesperrt; Anna ist an dieser Bestellung gesperrt, bis "Verstanden"',
    (t) async {
      final (register, app) = await _pair(t);
      await app.seed(
        _record(register, 5, 1),
        state: HandheldPaymentState.check,
      );
      await app.start();
      await app.login('3333');
      expect(_anyLine, findsNothing);
      await _expectTable5Free(t);

      await _switchTo(t, '1111');
      expect(_in(_line(t), find.text(_check5)), findsOneWidget);
      await t.tap(_key('hh-table-5'));
      await _settle(t);
      expect(_enabled(t, 'hh-pay'), isFalse);
      expect(
        _in(_key('hh-order-message'), find.text(_check5)),
        findsOneWidget,
      );
      await _expectNewLocked(t, 'table:5');
      await _expectPlaceLocked(t, register, 'table:5', _check5);
      await t.tap(_key('handheld-order-back'));
      await _settle(t);
      await t.tap(_in(_line(t), _key('hh-pay-line-ok')));
      await _settle(t);
      expect(_anyLine, findsNothing);
      await _expectTable5Free(t);
      expect(register.runner.of<PayCash>(), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'neue Gäste an Tisch 5: eine alte Zahlung von Anna (check) zu einer '
    'früheren Bestellung sperrt Tisch 5 weder für Ben noch für Anna',
    (t) async {
      final (register, app) = await _pair(t);
      await app.seed(
        _record(register, 5, 1, orderId: 'frueher-5'),
        state: HandheldPaymentState.check,
      );
      await app.start();
      await app.login('3333');
      expect(_anyLine, findsNothing);
      await _expectTable5Free(t);

      await _switchTo(t, '1111');
      // Die Zeile steht da, bis Anna "Verstanden" tippt, sperrt aber nicht.
      expect(_in(_line(t), find.text(_check5)), findsOneWidget);
      await _expectTable5Free(t);
      expect(_in(_line(t), find.text(_check5)), findsOneWidget);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    '"Digital, Druck auf Wunsch", kein Internet, "Beleg zeigen" später: '
    'nach 5 s schickt das Handgerät kein printReceipt; "Bon drucken" geht',
    (t) async {
      final (register, _) = await _start(
        t,
        mode: ReceiptMode.digitalOnRequest,
      );
      await _toCash(t, 5);
      await _finishAndCut(t, register);
      register.reachable = true;
      await handheldUntil(t, find.text(_paid5), steps: 600);

      await t.tap(_in(_line(t), _key('hh-pay-line-show')));
      await _settle(t);
      expect(_key('hh-paid'), findsOneWidget);
      // Der Server hat den Bon nicht: kein Code, auch nach zehn Sekunden.
      for (var i = 0; i < 200; i++) {
        await handheldTick(t);
      }
      await t.pump();
      expect(_key('hh-paid-qr'), findsNothing);
      expect(register.runner.of<ReceiptReady>(), isNotEmpty);
      expect(register.runner.of<PrintReceipt>(), isEmpty);
      expect(
        find.text('Kein Internet. Der Bon wird an der Kassa gedruckt.'),
        findsNothing,
      );

      expect(_key('hh-paid-print'), findsOneWidget);
      await t.tap(_key('hh-paid-print'));
      await _settle(t);
      final bon = (await handheldRun(t, register.sales())).single;
      expect(register.runner.of<PrintReceipt>(), hasLength(1));
      expect(register.runner.of<PrintReceipt>().single.receiptId, bon.id);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );
}
