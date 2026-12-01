// Stufe 4b-2a, Task 13 (Spec 5.1): "Meine Abrechnung" am Handgerät, gegen
// eine echte Kassa (handheld_cash_rig.dart). Ein Tipp auf den eigenen Namen
// im Kopf der Tische (`hh-me`) öffnet sie; die Zahlen rechnet die Kassa
// (`GetSettlement`), "Drucken" druckt an ihrem Bondrucker
// (`PrintSettlement`).

import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/staff_settlement.dart';
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart' show handheldRun, handheldTick,
    handheldUntil;
import '../../support/sales.dart' show cartCard;
import 'handheld_cash_rig.dart';

Finder _key(String k) => find.byKey(Key(k));

Finder _in(String key, String text) => find.descendant(
  of: _key(key),
  matching: find.text(text),
  matchRoot: true,
);

/// Ob die Taste [key] einen Tipp nimmt.
bool _enabled(WidgetTester t, String key) =>
    t.widget<PrimaryButton>(_key(key)).onPressed != null;

/// Die Deckkraft, mit der [key] steht (die nächste [AnimatedOpacity]
/// darüber; ohne eine: 1).
double _opacity(WidgetTester t, String key) {
  final f = find.ancestor(
    of: _key(key),
    matching: find.byType(AnimatedOpacity),
  );
  if (f.evaluate().isEmpty) return 1;
  return t.widget<AnimatedOpacity>(f.first).opacity;
}

/// Zwei Gemüse Bowl mit Reis zu 9,20 €: 18,40 €.
Cart _twoBowls() => const Cart.empty()
    .add(
      demo.catalog.item('gemuese-bowl'),
      options: [demo.normal, demo.reis],
      lineId: 'bowl',
    )
    .setQuantity('bowl', 2);

final _cola = const Cart.empty().add(demo.cola);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pump();
}

/// Ein Barverkauf einer Cola an der Kassa für [staff].
Future<void> _sellCash(
  WidgetTester t,
  CashRegister r,
  String id,
  Staff staff,
) => handheldRun(
  t,
  r.container
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: id,
        cart: _cola,
        givenCents: _cola.totalCents,
        staff: staff,
      ),
);

/// Ein Kartenverkauf an der Kassa für [staff] mit [tipCents] Trinkgeld.
Future<void> _sellCard(
  WidgetTester t,
  CashRegister r,
  String id,
  Staff staff, {
  required int tipCents,
}) => handheldRun(
  t,
  r.container
      .read(receiptRepositoryProvider)
      .finalizeCardSale(
        saleId: id,
        cart: cartCard,
        staff: staff,
        provider: 'sumup',
        txCode: 'TX-$id',
        cardScheme: 'VISA',
        cardLast4: '4242',
        tipCents: tipCents,
      ),
);

/// Die Abrechnung, wie die Kassa sie für [staff] rechnet.
Future<StaffSettlement> _of(WidgetTester t, CashRegister r, Staff staff) =>
    handheldRun(
      t,
      r.container
          .read(settlementRepositoryProvider)
          .of(staff.id, name: staff.name),
    );

/// Kassa mit Tisch 5 (Anna, 18,40 €), an der Kassa für Anna eine Cola bar
/// und eine Karte mit 1,20 € Trinkgeld, für Ben eine Cola bar; das
/// angemeldete Handgerät (Anna) bei den Tischen.
Future<CashRegister> _start(
  WidgetTester t, {
  bool printer = true,
  bool tipPayout = false,
}) async {
  final register = await startCashRegister(t, printer: printer);
  await handheldRun(
    t,
    register.placeAtRegister(orderId: 'tisch-5', number: 5, lines: _twoBowls()),
  );
  await _sellCash(t, register, 'a1', register.anna);
  await _sellCard(t, register, 'a2', register.anna, tipCents: 120);
  await _sellCash(t, register, 'b1', register.ben);
  if (tipPayout) {
    final settings = register.container.read(settingsRepositoryProvider);
    await handheldRun(
      t,
      settings.current().then(
        (s) => settings.save(s.copyWith(tipPayoutCash: true)),
      ),
    );
  }
  await startCashHandheld(t, register);
  return register;
}

/// "hh-me", bis die Zahlen stehen.
Future<void> _openSettlement(WidgetTester t) async {
  await t.tap(_key('hh-me'));
  await handheldUntil(t, _key('hh-settlement-cash'));
  await t.pump();
}

/// Die Zeilen der Abrechnung stehen wie die Zahlen [s] der Kassa.
void _expectRows(StaffSettlement s) {
  expect(_in('hh-settlement-receipts', 'Bons'), findsOneWidget);
  expect(_in('hh-settlement-receipts', '${s.receiptCount}'), findsOneWidget);
  expect(_in('hh-settlement-cash', 'Bar'), findsOneWidget);
  expect(_in('hh-settlement-cash', formatEuro(s.cashCents)), findsOneWidget);
  expect(_in('hh-settlement-card', 'Karte'), findsOneWidget);
  expect(_in('hh-settlement-card', formatEuro(s.cardCents)), findsOneWidget);
  expect(_in('hh-settlement-voucher', 'Gutschein'), findsOneWidget);
  expect(
    _in('hh-settlement-voucher', formatEuro(s.voucherCents)),
    findsOneWidget,
  );
  expect(_in('hh-settlement-total', 'Zusammen'), findsOneWidget);
  expect(_in('hh-settlement-total', formatEuro(s.totalCents)), findsOneWidget);
  expect(_in('hh-settlement-tip', 'Trinkgeld über Karte'), findsOneWidget);
  expect(_in('hh-settlement-tip', formatEuro(s.cardTipCents)), findsOneWidget);
}

void main() {
  testWidgets(
    'hh-me öffnet die Abrechnung: zuerst das Skelett, dann die Zahlen der '
    'Kassa für Anna; "Bar abzugeben" ist Bar minus Trinkgeld, wenn die '
    'Einstellung gilt',
    (t) async {
      final register = await _start(t, tipPayout: true);
      expect(_in('hh-me', 'Anna'), findsOneWidget);
      expect(_key('hh-logout'), findsOneWidget);

      // Die Kassa hält die Antwort an: das Skelett steht.
      final hold = Completer<void>();
      register.runner.afterRun = (_, _) => hold.future;
      await t.tap(_key('hh-me'));
      await _settle(t);
      expect(_key('hh-settlement'), findsOneWidget);
      expect(_key('handheld-tables'), findsNothing);
      expect(_key('hh-settlement-loading'), findsOneWidget);
      expect(_key('hh-settlement-cash-due-loading'), findsOneWidget);
      expect(_key('hh-settlement-cash'), findsNothing);
      expect(_in('hh-settlement-title', 'Meine Abrechnung'), findsOneWidget);
      expect(register.runner.of<GetSettlement>(), hasLength(1));

      hold.complete();
      await handheldUntil(t, _key('hh-settlement-cash'));
      await t.pump();
      expect(_key('hh-settlement-loading'), findsNothing);
      final s = await _of(t, register, register.anna);
      // Bens Cola zählt nicht: zwei Bons, Bar eine Cola.
      expect(s.receiptCount, 2);
      expect(s.cashCents, _cola.totalCents);
      expect(s.cardTipCents, 120);
      _expectRows(s);
      expect(_in('hh-settlement-who', 'Anna'), findsOneWidget);
      // Keine Stornos: die Zeile fehlt. Tisch 5 ist offen.
      expect(_key('hh-settlement-voided'), findsNothing);
      expect(_in('hh-settlement-open', 'Noch offen'), findsOneWidget);
      expect(_in('hh-settlement-open', '1 Tisch'), findsOneWidget);
      expect(_in('hh-settlement-open', '18,40 €'), findsOneWidget);
      // Bar abzugeben: Bar minus Trinkgeld.
      expect(_in('hh-settlement-cash-due', 'Bar abzugeben'), findsOneWidget);
      expect(
        _in('hh-settlement-cash-due', formatEuro(_cola.totalCents - 120)),
        findsOneWidget,
      );
      expect(_key('hh-settlement-tip-owed'), findsNothing);
      expect(_in('hh-settlement-reload', 'Neu laden'), findsOneWidget);
      expect(_in('hh-settlement-print', 'Drucken'), findsOneWidget);
      expect(register.runner.of<GetSettlement>(), hasLength(1));

      // Zurück zu den Tischen; an der Kassa mehr Trinkgeld als Bar und ein
      // Storno: beim nächsten Öffnen steht "Du bekommst noch …" und
      // "Bar abzugeben" ist 0,00 €.
      await t.tap(_key('hh-settlement-back'));
      await _settle(t);
      expect(_key('handheld-tables'), findsOneWidget);
      expect(_key('hh-settlement'), findsNothing);
      await _sellCard(t, register, 'a3', register.anna, tipCents: 2000);
      await _sellCash(t, register, 'a4', register.anna);
      await handheldRun(
        t,
        register.container
            .read(receiptRepositoryProvider)
            .voidReceipt('a4', staff: register.chef),
      );
      await _openSettlement(t);
      final more = await _of(t, register, register.anna);
      expect(more.voidCount, 1);
      _expectRows(more);
      expect(_in('hh-settlement-voided', 'Storniert'), findsOneWidget);
      expect(
        _in('hh-settlement-voided', formatEuro(more.voidedCents)),
        findsOneWidget,
      );
      expect(_in('hh-settlement-cash-due', '0,00 €'), findsOneWidget);
      final owed = settlementTipStillOwed(more, tipPayoutCash: true);
      expect(owed, greaterThan(0));
      expect(
        _in(
          'hh-settlement-tip-owed',
          'Du bekommst noch ${formatEuro(owed)} Trinkgeld.',
        ),
        findsOneWidget,
      );
      expect(register.runner.of<GetSettlement>(), hasLength(2));
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'Anna kassiert Tisch 5 bar und öffnet die Abrechnung wieder: Bons und '
    'Bar sind gestiegen; "Neu laden" holt neue Zahlen',
    (t) async {
      final register = await _start(t);
      await _openSettlement(t);
      final before = await _of(t, register, register.anna);
      _expectRows(before);
      // Ohne die Einstellung ist "Bar abzugeben" Bar.
      expect(
        _in('hh-settlement-cash-due', formatEuro(before.cashCents)),
        findsOneWidget,
      );
      await t.tap(_key('hh-settlement-back'));
      await _settle(t);

      // Tisch 5 bar mit 20 €.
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
      await t.tap(_key('hh-paid-done'));
      await handheldUntil(t, _key('handheld-tables'));
      await _settle(t);

      await _openSettlement(t);
      final after = await _of(t, register, register.anna);
      expect(after.receiptCount, before.receiptCount + 1);
      // Bar steigt um die Summe, nicht um Gegeben.
      expect(after.cashCents, before.cashCents + 1840);
      _expectRows(after);
      expect(_key('hh-settlement-open'), findsNothing);

      // An der Kassa noch eine Cola für Anna: "Neu laden" holt sie.
      await _sellCash(t, register, 'a5', register.anna);
      final asked = register.runner.of<GetSettlement>().length;
      await t.tap(_key('hh-settlement-reload'));
      await handheldUntil(
        t,
        _in('hh-settlement-receipts', '${after.receiptCount + 1}'),
      );
      await t.pump();
      final last = await _of(t, register, register.anna);
      _expectRows(last);
      expect(register.runner.of<GetSettlement>(), hasLength(asked + 1));
      expect(register.runner.of<PrintSettlement>(), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    '"Drucken": ein printSettlement, der Satz steht da; ohne Drucker der '
    'Satz dazu',
    (t) async {
      var register = await _start(t);
      await _openSettlement(t);
      final rasters = register.receiptPrinter.log
          .where((e) => e == 'raster')
          .length;
      await t.tap(_key('hh-settlement-print'));
      await t.pump();
      // Ein zweiter Tipp, solange der Auftrag unterwegs ist: nichts.
      await t.tap(_key('hh-settlement-print'), warnIfMissed: false);
      await handheldUntil(t, _key('hh-settlement-printing'));
      await _settle(t);
      expect(
        _in(
          'hh-settlement-printing',
          'Die Abrechnung wird an der Kassa gedruckt.',
        ),
        findsOneWidget,
      );
      expect(register.runner.of<PrintSettlement>(), hasLength(1));
      expect(
        register.receiptPrinter.log.where((e) => e == 'raster').length,
        rasters + 1,
      );
      expect(_key('hh-settlement-print-failed'), findsNothing);
      await endCashApp(t, register);

      register = await _start(t, printer: false);
      await _openSettlement(t);
      await t.tap(_key('hh-settlement-print'));
      await handheldUntil(t, _key('hh-settlement-print-failed'));
      await t.pump();
      expect(
        _in(
          'hh-settlement-print-failed',
          'An der Kassa ist kein Bondrucker eingerichtet.',
        ),
        findsOneWidget,
      );
      expect(_key('hh-settlement-printing'), findsNothing);
      expect(register.runner.of<PrintSettlement>(), hasLength(1));
      expect(register.receiptPrinter.log, isNot(contains('raster')));
      // Die Zahlen stehen weiter.
      expect(_key('hh-settlement-cash'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'ohne Verbindung: gesperrt; keine Antwort: der Satz und "Neu laden"',
    (t) async {
      final register = await _start(t);

      // Der Auftrag geht verloren: die Kassa kennt ihn nicht.
      register.links.last.$1.dropNext(1);
      await t.tap(_key('hh-me'));
      await handheldUntil(t, _key('hh-settlement-failed'), steps: 400);
      await t.pump();
      expect(
        _in('hh-settlement-failed', 'Keine Antwort von der Kassa.'),
        findsOneWidget,
      );
      expect(_key('hh-settlement-cash'), findsNothing);
      expect(_key('hh-settlement-loading'), findsNothing);
      expect(
        cashContainer(t).read(clientStateProvider).phase,
        LinkPhase.online,
      );
      expect(_enabled(t, 'hh-settlement-reload'), isTrue);
      // Nie von selbst noch einmal.
      final runs = register.runner.of<GetSettlement>().length;
      for (var i = 0; i < 100; i++) {
        await handheldTick(t);
      }
      expect(register.runner.of<GetSettlement>(), hasLength(runs));
      await t.tap(_key('hh-settlement-reload'));
      await handheldUntil(t, _key('hh-settlement-cash'));
      await t.pump();
      expect(_key('hh-settlement-failed'), findsNothing);
      _expectRows(await _of(t, register, register.anna));

      // Mit Verbindung stehen die Zahlen in voller Stärke.
      expect(_opacity(t, 'hh-settlement-rows'), 1);
      expect(_opacity(t, 'hh-settlement-cash-due-amount'), 1);

      // Die Verbindung reißt: beide Tasten gesperrt, die Zahlen bleiben,
      // blass (sie können alt sein).
      register.cut();
      for (var i = 0; i < 400; i++) {
        if (!_enabled(t, 'hh-settlement-reload')) break;
        await handheldTick(t);
      }
      expect(_enabled(t, 'hh-settlement-reload'), isFalse);
      expect(_enabled(t, 'hh-settlement-print'), isFalse);
      expect(_key('hh-settlement-cash'), findsOneWidget);
      expect(_opacity(t, 'hh-settlement-rows'), lessThan(1));
      expect(_opacity(t, 'hh-settlement-cash-due-amount'), lessThan(1));
      final sent = register.runner.of<GetSettlement>().length;
      await t.tap(_key('hh-settlement-reload'), warnIfMissed: false);
      await t.tap(_key('hh-settlement-print'), warnIfMissed: false);
      await _settle(t);

      // Auch die Tische: ohne Verbindung geöffnet bleibt das Skelett.
      await t.tap(_key('hh-settlement-back'));
      await _settle(t);
      await t.tap(_key('hh-me'));
      await _settle(t);
      expect(_key('hh-settlement-loading'), findsOneWidget);
      expect(_enabled(t, 'hh-settlement-reload'), isFalse);
      expect(_enabled(t, 'hh-settlement-print'), isFalse);

      // Die Verbindung kommt wieder: die Zahlen kommen von selbst, die
      // Tasten nehmen Tipps; gedruckt wurde nichts.
      register.reachable = true;
      await handheldUntil(t, _key('hh-settlement-cash'), steps: 600);
      await _settle(t);
      expect(_enabled(t, 'hh-settlement-reload'), isTrue);
      expect(_enabled(t, 'hh-settlement-print'), isTrue);
      expect(_opacity(t, 'hh-settlement-rows'), 1);
      expect(_opacity(t, 'hh-settlement-cash-due-amount'), 1);
      expect(register.runner.of<GetSettlement>(), hasLength(sent + 1));
      expect(register.runner.of<PrintSettlement>(), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );

  testWidgets(
    'hh-me und hh-logout sind bei 360 dp Breite, Schrift 1,3 und einem '
    'langen Namen beide ganz sichtbar und mindestens 56 dp hoch',
    (t) async {
      final register = await startCashRegister(t);
      await handheldRun(
        t,
        register.container
            .read(staffRepositoryProvider)
            .create(
              name: 'Maximiliane Obermayr-Hinterberger',
              pin: '4444',
              role: StaffRole.staff,
            ),
      );
      await startCashHandheld(t, register, textScale: 1.3, pin: '4444');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final screen = t.getRect(find.byType(Scaffold).first);
      expect(screen.width, 360);
      final me = t.getRect(_key('hh-me'));
      final logout = t.getRect(_key('hh-logout'));
      for (final (name, r) in [('hh-me', me), ('hh-logout', logout)]) {
        expect(r.height, greaterThanOrEqualTo(56), reason: name);
        expect(r.left, greaterThanOrEqualTo(screen.left), reason: name);
        expect(r.right, lessThanOrEqualTo(screen.right), reason: name);
        expect(r.top, greaterThanOrEqualTo(screen.top), reason: name);
      }
      expect(me.right, lessThanOrEqualTo(logout.left));
      // "Abmelden" steht ganz da; der Name endet mit "…".
      expect(_in('hh-logout', 'Abmelden'), findsOneWidget);
      final name = t.renderObject<RenderParagraph>(
        find.descendant(
          of: _key('hh-me'),
          matching: find.text('Maximiliane Obermayr-Hinterberger'),
        ),
      );
      expect(name.didExceedMaxLines, isTrue);
      final word = t.renderObject<RenderParagraph>(
        find.descendant(of: _key('hh-logout'), matching: find.text('Abmelden')),
      );
      expect(word.didExceedMaxLines, isFalse);
      // Der Tipp öffnet die Abrechnung dieser Person.
      await _openSettlement(t);
      expect(
        _in('hh-settlement-who', 'Maximiliane Obermayr-Hinterberger'),
        findsOneWidget,
      );
      // Auch dort: beide Tasten ganz im Bild, mindestens 56 dp hoch.
      for (final k in [
        'hh-settlement-back',
        'hh-settlement-reload',
        'hh-settlement-print',
      ]) {
        final r = t.getRect(_key(k));
        expect(r.height, greaterThanOrEqualTo(56), reason: k);
        expect(r.left, greaterThanOrEqualTo(screen.left), reason: k);
        expect(r.right, lessThanOrEqualTo(screen.right), reason: k);
        expect(r.bottom, lessThanOrEqualTo(screen.bottom), reason: k);
      }
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );
}
