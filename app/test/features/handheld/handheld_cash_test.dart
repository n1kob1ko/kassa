// Stufe 4b-2a, Task 11 (Spec 5.1): "Bar" und "Bezahlt" am Handgerät, gegen
// eine echte Kassa, die bar kassiert (handheld_cash_rig.dart).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:kassa/ui/qr_view.dart';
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

/// Ob die große Taste [key] einen Tipp nimmt.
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

/// Teigtaschen zu 33,40 € (der Preis steht eingefroren an der Zeile).
final _teuer = Item(
  id: demo.teigtaschen.id,
  name: demo.teigtaschen.name,
  priceCents: 3340,
  categoryId: demo.teigtaschen.categoryId,
  taxRate: demo.teigtaschen.taxRate,
  info: demo.teigtaschen.info,
  position: demo.teigtaschen.position,
);

/// Vier Stück, 61,00 €: drei Gemüse Bowl mit Reis und Teigtaschen zu 33,40 €.
Cart _fourPieces() => const Cart.empty()
    .add(
      demo.catalog.item('gemuese-bowl'),
      options: [demo.normal, demo.reis],
      lineId: 'bowl',
    )
    .setQuantity('bowl', 3)
    .add(_teuer);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pump();
}

/// Kassa mit Tisch 5 (Anna) und das angemeldete Handgerät bei den Tischen.
Future<CashRegister> _start(
  WidgetTester t, {
  Cart? lines,
  ReceiptMode mode = ReceiptMode.alwaysPrint,
  bool printer = true,
  bool logoutAfterOrder = false,
  double textScale = 1.0,
  AppLanguage? language,
}) async {
  final register = await startCashRegister(
    t,
    mode: mode,
    printer: printer,
    logoutAfterOrder: logoutAfterOrder,
  );
  await handheldRun(
    t,
    register.placeAtRegister(
      orderId: 'tisch-5',
      number: 5,
      lines: lines ?? _twoBowls(),
    ),
  );
  await startCashHandheld(
    t,
    register,
    textScale: textScale,
    language: language,
  );
  return register;
}

Future<void> _openTable5(WidgetTester t) async {
  await t.tap(_key('hh-table-5'));
  await _settle(t);
  expect(_key('handheld-order'), findsOneWidget);
}

/// Tisch 5, "Zahlen", "Alles": "Bar".
Future<void> _toCash(WidgetTester t) async {
  await _openTable5(t);
  await t.tap(_key('hh-pay'));
  await _settle(t);
  await t.tap(_key('hh-pay-all'));
  await _settle(t);
  expect(_key('hh-cash'), findsOneWidget);
}

/// Tisch 5, "Zahlen", "Getrennt", zwei Bowls, "Weiter": "Bar" mit 18,40 €.
Future<void> _toCashSplit(WidgetTester t, CashRegister r) async {
  final order = (await handheldRun(t, r.orders.find('tisch-5')))!;
  final bowl = order.lines
      .firstWhere((l) => l.snapshot.itemId == 'gemuese-bowl')
      .id;
  await _openTable5(t);
  await t.tap(_key('hh-pay'));
  await _settle(t);
  await t.tap(_key('hh-pay-split'));
  await _settle(t);
  await t.tap(_key('hh-split-line-$bowl'));
  await t.pump();
  await t.tap(_key('hh-split-line-$bowl'));
  await t.pump();
  await t.tap(_key('hh-split-next'));
  await _settle(t);
  expect(_in('hh-cash-due', '18,40 €'), findsOneWidget);
}

/// "20" und "Abschließen", bis "Bezahlt" steht.
Future<void> _payTwenty(WidgetTester t) async {
  await t.tap(_key('hh-cash-suggest-2000'));
  await t.pump();
  await t.tap(_key('hh-cash-done'));
  await handheldUntil(t, _key('hh-paid'));
  await t.pump();
}

List<HandheldPayment> _open(WidgetTester t) =>
    cashContainer(t).read(handheldPaymentsProvider).open.value;

Future<void> _ticks(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await handheldTick(t);
  }
}

void main() {
  testWidgets(
    'Bar: 18,40 € zu zahlen; "Passend" setzt Gegeben 18,40, Rückgeld 0,00; '
    'Vorschlag 20 setzt 20,00 und Rückgeld 1,60; Zahlenfeld 5 0 setzt 50,00',
    (t) async {
      final register = await _start(t);
      await _toCash(t);
      expect(find.text('Tisch 5 · Bar'), findsOneWidget);
      expect(_in('hh-cash-due', '18,40 €'), findsOneWidget);
      expect(_in('hh-cash-exact', 'Passend'), findsOneWidget);
      for (final cents in [2000, 5000, 10000]) {
        expect(_key('hh-cash-suggest-$cents'), findsOneWidget);
      }
      expect(
        _in('hh-cash-card-hint', 'Karte bitte an der Kassa.'),
        findsOneWidget,
      );
      expect(_in('hh-cash-done', 'Abschließen'), findsOneWidget);
      for (final k in [
        for (var d = 0; d <= 9; d++) 'hh-key-$d',
        'hh-key-comma',
        'hh-key-back',
      ]) {
        expect(_key(k), findsOneWidget);
        final size = t.getSize(_key(k));
        expect(size.height, greaterThanOrEqualTo(56), reason: k);
      }

      await t.tap(_key('hh-cash-exact'));
      await t.pump();
      expect(_in('hh-cash-given', '18,40 €'), findsOneWidget);
      expect(_in('hh-cash-change', '0,00 €'), findsOneWidget);
      expect(_enabled(t, 'hh-cash-done'), isTrue);

      await t.tap(_key('hh-cash-suggest-2000'));
      await t.pump();
      expect(_in('hh-cash-given', '20,00 €'), findsOneWidget);
      expect(_in('hh-cash-change', '1,60 €'), findsOneWidget);
      expect(_in('hh-cash-change', 'Rückgeld'), findsOneWidget);

      await t.tap(_key('hh-key-5'));
      await t.pump();
      await t.tap(_key('hh-key-0'));
      await t.pump();
      expect(_in('hh-cash-given', '50,00 €'), findsOneWidget);
      expect(_in('hh-cash-change', '31,60 €'), findsOneWidget);
      expect(_enabled(t, 'hh-cash-done'), isTrue);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets('Gegeben unter dem Betrag: hh-cash-done gesperrt', (t) async {
    final register = await _start(t);
    await _toCash(t);
    expect(_enabled(t, 'hh-cash-done'), isTrue);
    await t.tap(_key('hh-key-1'));
    await t.pump();
    expect(_in('hh-cash-given', '1,00 €'), findsOneWidget);
    expect(_in('hh-cash-change', 'Fehlt noch'), findsOneWidget);
    expect(_in('hh-cash-change', '17,40 €'), findsOneWidget);
    expect(_enabled(t, 'hh-cash-done'), isFalse);
    await t.tap(_key('hh-cash-done'), warnIfMissed: false);
    await _settle(t);
    await t.tap(_key('hh-key-back'));
    await t.pump();
    expect(_in('hh-cash-given', '0,00 €'), findsOneWidget);
    expect(_enabled(t, 'hh-cash-done'), isFalse);
    // 18,39 € fehlt ein Cent.
    for (final k in ['1', '8', 'comma', '3', '9']) {
      await t.tap(_key('hh-key-$k'));
      await t.pump();
    }
    expect(_in('hh-cash-given', '18,39 €'), findsOneWidget);
    expect(_enabled(t, 'hh-cash-done'), isFalse);
    await _settle(t);
    expect(register.runner.of<PayCash>(), isEmpty);
    expect(_key('hh-cash'), findsOneWidget);
    await t.tap(_key('hh-cash-exact'));
    await t.pump();
    expect(_enabled(t, 'hh-cash-done'), isTrue);
    await endCashApp(t, register);
  });

  testWidgets(
    'hh-cash-done: die Taste zeigt "Wird gebucht …" und nimmt keinen zweiten '
    'Tipp; danach hh-paid mit Bon-Nummer, 18,40 € und Rückgeld 1,60 €; an '
    'der Kassa ein Bon mit Gegeben 20,00',
    (t) async {
      final register = await _start(t);
      await _toCash(t);
      final hold = register.runner.holdNextPay();
      await t.tap(_key('hh-cash-suggest-2000'));
      await t.pump();
      await t.tap(_key('hh-cash-done'));
      await t.pump();
      expect(_in('hh-cash-done', 'Wird gebucht …'), findsOneWidget);
      expect(_enabled(t, 'hh-cash-done'), isFalse);
      // Zurück ist während des Wegs gesperrt.
      await t.tap(_key('hh-cash-done'), warnIfMissed: false);
      await t.tap(_key('hh-cash-back'), warnIfMissed: false);
      await t.pump();
      expect(_key('hh-cash'), findsOneWidget);
      await handheldRun(t, hold.reached);
      await t.tap(_key('hh-cash-done'), warnIfMissed: false);
      await t.pump();
      expect(_in('hh-cash-done', 'Wird gebucht …'), findsOneWidget);
      hold.release();
      await handheldUntil(t, _key('hh-paid'));
      await t.pump();

      final sales = await handheldRun(t, register.sales());
      expect(sales, hasLength(1));
      final bon = sales.single;
      expect(bon.totalCents, 1840);
      expect(bon.cashPayment!.givenCents, 2000);
      expect(bon.cashPayment!.changeCents, 160);
      expect(register.runner.of<PayCash>(), hasLength(1));
      expect(
        _in('hh-paid-title', 'Tisch 5 · Bon ${bon.number}'),
        findsOneWidget,
      );
      expect(_in('hh-paid-total', 'Bezahlt'), findsOneWidget);
      expect(_in('hh-paid-total', '18,40 €'), findsOneWidget);
      expect(_in('hh-paid-change', 'Rückgeld'), findsOneWidget);
      expect(_in('hh-paid-change', '1,60 €'), findsOneWidget);
      expect(_in('hh-paid-done', 'Fertig'), findsOneWidget);
      // Das Rückgeld verschwindet nicht von selbst.
      await _ticks(t, 200);
      expect(_in('hh-paid-change', '1,60 €'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets('Passend: hh-paid zeigt Rückgeld 0,00 €', (t) async {
    final register = await _start(t);
    await _toCash(t);
    await t.tap(_key('hh-cash-done'));
    await handheldUntil(t, _key('hh-paid'));
    await t.pump();
    expect(_in('hh-paid-change', '0,00 €'), findsOneWidget);
    final sales = await handheldRun(t, register.sales());
    expect(sales.single.cashPayment!.givenCents, 1840);
    await endCashApp(t, register);
  });

  testWidgets(
    '"Fertig" nach "Alles": Tische mit "Tisch 5: bezahlt.", der Eintrag ist '
    'bestätigt; nach "Getrennt" mit Rest: zurück zu hh-split mit dem Rest',
    (t) async {
      var register = await _start(t);
      await _toCash(t);
      await _payTwenty(t);
      expect(_open(t), hasLength(1));
      await t.tap(_key('hh-paid-done'));
      await handheldUntil(t, _key('handheld-tables'));
      await t.pump();
      expect(_in('hh-paid-toast', 'Tisch 5: bezahlt.'), findsOneWidget);
      expect(_open(t), isEmpty);
      await endCashApp(t, register);

      register = await _start(t, lines: _fourPieces());
      await _toCashSplit(t, register);
      await _payTwenty(t);
      await t.tap(_key('hh-paid-done'));
      await handheldUntil(t, _key('hh-split'));
      await _settle(t);
      expect(_open(t), isEmpty);
      final order = (await handheldRun(t, register.orders.find('tisch-5')))!;
      final open = order.openLines;
      expect(open, hasLength(2));
      for (final line in open) {
        expect(
          _in('hh-split-line-${line.id}', '${line.openQuantity}×'),
          findsOneWidget,
        );
      }
      expect(_key('hh-paid-toast'), findsNothing);
      expect(_key('hh-split-changed'), findsNothing);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    '"Nach jeder Bestellung abmelden": nach "Fertig" ohne Rest die '
    'PIN-Eingabe; mit Rest nicht',
    (t) async {
      var register = await _start(t, logoutAfterOrder: true);
      await _toCash(t);
      await _payTwenty(t);
      await t.tap(_key('hh-paid-done'));
      await handheldUntil(t, _key('handheld-pin'));
      expect(_key('handheld-tables'), findsNothing);
      await endCashApp(t, register);

      register = await _start(t, lines: _fourPieces(), logoutAfterOrder: true);
      await _toCashSplit(t, register);
      await _payTwenty(t);
      await t.tap(_key('hh-paid-done'));
      await handheldUntil(t, _key('hh-split'));
      await _settle(t);
      expect(_key('handheld-pin'), findsNothing);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'Absagen: changed führt zur Bestellung mit "Der Tisch hat sich '
    'geändert."; counting bleibt mit dem Satz zum Tagesabschluss; failed '
    'bleibt, ein zweiter Tipp bucht einmal',
    (t) async {
      final register = await _start(t);
      await _toCash(t);
      register.runner.answerOnce(
        PayCash.wireKind,
        const RemoteAnswer.refused(Refusal.changed),
      );
      await t.tap(_key('hh-cash-done'));
      await handheldUntil(t, _key('handheld-order'));
      await _settle(t);
      await t.pumpAndSettle();
      expect(_key('hh-cash'), findsNothing);
      expect(
        _in('hh-order-message', 'Der Tisch hat sich geändert.'),
        findsOneWidget,
      );

      await t.tap(_key('hh-pay'));
      await _settle(t);
      await t.tap(_key('hh-pay-all'));
      await _settle(t);
      register.runner.answerOnce(
        PayCash.wireKind,
        const RemoteAnswer.refused(Refusal.counting),
      );
      await t.tap(_key('hh-cash-done'));
      await handheldUntil(t, _key('hh-cash-message'));
      expect(
        _in(
          'hh-cash-message',
          'Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.',
        ),
        findsOneWidget,
      );
      expect(_key('hh-cash'), findsOneWidget);
      expect(_enabled(t, 'hh-cash-done'), isTrue);

      register.runner.answerOnce(
        PayCash.wireKind,
        const RemoteAnswer.refused(Refusal.failed),
      );
      await t.tap(_key('hh-cash-done'));
      await handheldUntil(
        t,
        _in(
          'hh-cash-message',
          'Die Kassa konnte das nicht speichern. Bitte noch einmal.',
        ),
      );
      expect(_key('hh-cash'), findsOneWidget);
      expect(_open(t), isEmpty);
      expect(await handheldRun(t, register.sales()), isEmpty);

      await t.tap(_key('hh-cash-done'));
      await handheldUntil(t, _key('hh-paid'));
      await _settle(t);
      expect(await handheldRun(t, register.sales()), hasLength(1));
      expect(register.runner.of<PayCash>(), hasLength(4));
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets('"Immer drucken": hh-paid-printing, kein Code, kein '
      'hh-paid-print', (t) async {
    final register = await _start(t);
    await _toCash(t);
    await _payTwenty(t);
    await _ticks(t, 120);
    expect(
      _in('hh-paid-printing', 'Der Bon wird an der Kassa gedruckt.'),
      findsOneWidget,
    );
    expect(_key('hh-paid-qr'), findsNothing);
    expect(_key('hh-paid-qr-wait'), findsNothing);
    expect(_key('hh-paid-print'), findsNothing);
    expect(register.runner.of<ReceiptReady>(), isEmpty);
    expect(register.runner.of<PrintReceipt>(), isEmpty);
    expect(register.runner.of<ReceiptShown>(), isEmpty);
    await endCashApp(t, register);
  });

  testWidgets(
    '"Digital, Druck auf Wunsch": zuerst hh-paid-qr-wait; der Server hat den '
    'Bon: hh-paid-qr mit der Adresse der Seite; genau ein receiptShown an '
    'die Kassa',
    (t) async {
      final register = await _start(t, mode: ReceiptMode.digitalOnRequest);
      await _toCash(t);
      await _payTwenty(t);
      expect(_key('hh-paid-qr-wait'), findsOneWidget);
      expect(_key('hh-paid-qr'), findsNothing);
      expect(_key('hh-paid-printing'), findsNothing);
      await _ticks(t, 30);
      expect(_key('hh-paid-qr-wait'), findsOneWidget);
      expect(register.runner.of<ReceiptReady>(), isNotEmpty);
      expect(register.runner.of<ReceiptShown>(), isEmpty);

      final bon = (await handheldRun(t, register.sales())).single;
      await handheldRun(t, register.serverHas(bon.id));
      await handheldUntil(t, _key('hh-paid-qr'));
      await t.pump();
      expect(_key('hh-paid-qr-wait'), findsNothing);
      expect(
        t.widget<QrView>(_key('hh-paid-qr')).data,
        '$cashServerUrl/beleg/${bon.publicToken}',
      );
      expect(find.text('Der Gast scannt den Code.'), findsOneWidget);
      expect(_in('hh-paid-print', 'Bon drucken'), findsOneWidget);
      await _ticks(t, 160);
      final shown = register.runner.of<ReceiptShown>();
      expect(shown, hasLength(1));
      expect(shown.single.receiptId, bon.id);
      expect(register.runner.of<PrintReceipt>(), isEmpty);
      expect(_key('hh-paid-printing'), findsNothing);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    '"Digital, Druck auf Wunsch", der Server bekommt den Bon nicht: nach 5 s '
    'genau ein printReceipt und der Satz "Kein Internet. Der Bon wird an der '
    'Kassa gedruckt."',
    (t) async {
      final register = await _start(t, mode: ReceiptMode.digitalOnRequest);
      await _toCash(t);
      await _payTwenty(t);
      expect(_key('hh-paid-qr-wait'), findsOneWidget);
      await _ticks(t, 80);
      expect(register.runner.of<PrintReceipt>(), isEmpty);
      expect(_key('hh-paid-qr-wait'), findsOneWidget);
      await handheldUntil(t, _key('hh-paid-printing'), steps: 60);
      await t.pump();
      expect(
        _in(
          'hh-paid-printing',
          'Kein Internet. Der Bon wird an der Kassa gedruckt.',
        ),
        findsOneWidget,
      );
      expect(_key('hh-paid-qr-wait'), findsNothing);
      expect(_key('hh-paid-qr'), findsNothing);
      expect(_key('hh-paid-print'), findsNothing);
      // Höchstens fünf Sekunden gefragt: gleich und dann jede Sekunde.
      expect(register.runner.of<ReceiptReady>().length, lessThanOrEqualTo(6));
      await _ticks(t, 200);
      final bon = (await handheldRun(t, register.sales())).single;
      final prints = register.runner.of<PrintReceipt>();
      expect(prints, hasLength(1));
      expect(prints.single.receiptId, bon.id);
      expect(register.runner.of<ReceiptShown>(), isEmpty);
      expect(register.receiptPrinter.printed, [bon.id]);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    '"Bon drucken": ein printReceipt; die Taste ist danach gesperrt; '
    'noPrinter zeigt den Satz',
    (t) async {
      var register = await _start(t, mode: ReceiptMode.digitalOnRequest);
      await _toCash(t);
      await _payTwenty(t);
      var bon = (await handheldRun(t, register.sales())).single;
      await handheldRun(t, register.serverHas(bon.id));
      await handheldUntil(t, _key('hh-paid-qr'));
      expect(_enabled(t, 'hh-paid-print'), isTrue);
      await t.tap(_key('hh-paid-print'));
      await t.pump();
      expect(_enabled(t, 'hh-paid-print'), isFalse);
      expect(_in('hh-paid-print', 'Bon wird gedruckt …'), findsOneWidget);
      await t.tap(_key('hh-paid-print'), warnIfMissed: false);
      await _ticks(t, 40);
      await t.tap(_key('hh-paid-print'), warnIfMissed: false);
      await _ticks(t, 40);
      expect(register.runner.of<PrintReceipt>(), hasLength(1));
      expect(register.runner.of<PrintReceipt>().single.receiptId, bon.id);
      expect(_enabled(t, 'hh-paid-print'), isFalse);
      expect(_key('hh-paid-message'), findsNothing);
      expect(register.receiptPrinter.printed, [bon.id]);
      // Auch nach weiteren Bildern: "Code gezeigt" genau einmal.
      expect(register.runner.of<ReceiptShown>(), hasLength(1));
      await endCashApp(t, register);

      register = await _start(t, mode: ReceiptMode.digitalOnRequest);
      await _toCash(t);
      await _payTwenty(t);
      bon = (await handheldRun(t, register.sales())).single;
      await handheldRun(t, register.serverHas(bon.id));
      await handheldUntil(t, _key('hh-paid-qr'));
      register.runner.answerOnce(
        'printReceipt',
        const RemoteAnswer.refused(Refusal.noPrinter),
      );
      await t.tap(_key('hh-paid-print'));
      await handheldUntil(t, _key('hh-paid-message'));
      expect(
        _in(
          'hh-paid-message',
          'An der Kassa ist kein Bondrucker eingerichtet.',
        ),
        findsOneWidget,
      );
      expect(_enabled(t, 'hh-paid-print'), isFalse);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets('ohne Bondrucker und ohne Code: "Kein Bondrucker '
      'eingerichtet."', (t) async {
    final register = await _start(t, printer: false);
    await _toCash(t);
    await _payTwenty(t);
    await _ticks(t, 20);
    expect(
      _in('hh-paid-no-printer', 'Kein Bondrucker eingerichtet.'),
      findsOneWidget,
    );
    expect(_key('hh-paid-print'), findsNothing);
    expect(_key('hh-paid-printing'), findsNothing);
    expect(_key('hh-paid-qr'), findsNothing);
    await endCashApp(t, register);
  });

  testWidgets('hh-paid lässt sich mit "Zurück" nicht verlassen', (t) async {
    final register = await _start(t);
    await _toCash(t);
    await _payTwenty(t);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(_key('hh-paid'), findsOneWidget);
    expect(_open(t), hasLength(1));
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(_key('hh-paid'), findsOneWidget);
    expect(_key('hh-paid-back'), findsNothing);
    expect(t.takeException(), isNull);
    await endCashApp(t, register);
  });

  testWidgets('"Zurück" auf hh-cash führt zur Bestellung', (t) async {
    final register = await _start(t);
    await _toCash(t);
    await t.tap(_key('hh-cash-back'));
    await _settle(t);
    expect(_key('handheld-order'), findsOneWidget);
    await t.tap(_key('hh-pay'));
    await _settle(t);
    await t.tap(_key('hh-pay-all'));
    await _settle(t);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(_key('handheld-order'), findsOneWidget);
    expect(_key('hh-cash'), findsNothing);
    expect(register.runner.of<PayCash>(), isEmpty);
    await endCashApp(t, register);
  });

  testWidgets(
    'ohne Verbindung: hh-cash-done gesperrt mit "Warte auf die Kassa …"; die '
    'Verbindung kommt wieder: frei, nichts wurde gesendet',
    (t) async {
      final register = await _start(t);
      await _toCash(t);
      register.cut();
      await handheldUntil(t, _in('hh-cash-done', 'Warte auf die Kassa …'));
      expect(_enabled(t, 'hh-cash-done'), isFalse);
      await t.tap(_key('hh-cash-done'), warnIfMissed: false);
      await _settle(t);
      expect(_key('hh-cash'), findsOneWidget);
      register.reachable = true;
      await handheldUntil(t, _in('hh-cash-done', 'Abschließen'), steps: 600);
      expect(_enabled(t, 'hh-cash-done'), isTrue);
      expect(register.runner.of<PayCash>(), isEmpty);
      expect(_open(t), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets('keine Antwort: zu den Tischen; gebucht ist genau ein Bon', (
    t,
  ) async {
    final register = await _start(t);
    await _toCash(t);
    register.runner.afterRun = (_, _) async {
      // Die Antwort geht verloren: Die Kassa schickt nichts mehr.
      for (final (_, reg) in register.links) {
        reg.onSend = (_) => null;
      }
    };
    await t.tap(_key('hh-cash-done'));
    await handheldUntil(t, _key('handheld-tables'), steps: 400);
    await t.pumpAndSettle();
    expect(_key('hh-cash'), findsNothing);
    expect(_key('hh-paid'), findsNothing);
    expect(await handheldRun(t, register.sales()), hasLength(1));
    expect(register.runner.of<PayCash>(), hasLength(1));
    await endCashApp(t, register);
  });

  for (final language in [
    AppLanguage.de,
    AppLanguage.en,
    AppLanguage.zh,
    AppLanguage.tr,
    AppLanguage.ar,
  ]) {
    testWidgets(
      '360 x 640, Schrift 1,3, fünf Sprachen: auf hh-cash und hh-paid läuft '
      'nichts über, die Haupttaste ist sichtbar, das Rückgeld steht ganz da '
      '(${language.name})',
      (t) async {
        final register = await _start(
          t,
          textScale: 1.3,
          language: language,
        );
        const screen = Rect.fromLTWH(0, 0, 360, 640);
        void fullyVisible(String key) {
          final r = t.getRect(_key(key));
          expect(
            screen.contains(r.topLeft) &&
                screen.contains(r.bottomRight - const Offset(0.01, 0.01)),
            isTrue,
            reason: '$key liegt bei $r',
          );
        }

        await _toCash(t);
        final rtl = language == AppLanguage.ar;
        expect(
          Directionality.of(t.element(_key('hh-cash-done'))),
          rtl ? TextDirection.rtl : TextDirection.ltr,
        );
        await t.tap(_key('hh-cash-suggest-2000'));
        await t.pump();
        expect(t.takeException(), isNull);
        fullyVisible('hh-cash-done');
        fullyVisible('hh-cash-change');
        fullyVisible('hh-cash-due');
        fullyVisible('hh-cash-given');
        expect(t.getSize(_key('hh-cash-done')).height,
            greaterThanOrEqualTo(56));

        await t.tap(_key('hh-cash-done'));
        await handheldUntil(t, _key('hh-paid'));
        await _settle(t);
        expect(t.takeException(), isNull);
        fullyVisible('hh-paid-done');
        fullyVisible('hh-paid-change');
        fullyVisible('hh-paid-total');
        expect(t.getSize(_key('hh-paid-done')).height,
            greaterThanOrEqualTo(56));
        await endCashApp(t, register);
      },
    );
  }
}
