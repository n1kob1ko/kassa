// Stufe 4b-2a, Task 10 (Spec 5.1): "Zahlen" im Balken der Bestellung am
// Handgerät, die Wahl "Alles" oder "Getrennt" und der Bildschirm
// "Getrennt", gegen eine echte Kassa mit Zentrale (Leitungen im Speicher).
// "Weiter" führt bis Task 11 zu einem Platzhalter (`hh-cash`), der zeigt,
// welche Stück und welche Summe er bekommen hat.

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/handheld/handheld_home.dart'
    show HandheldCashPlaceholder;
import 'package:kassa/features/handheld/handheld_pay_choice.dart'
    show HandheldPayChoice;
import 'package:kassa/ui/primary_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/orders.dart' show billOf;
import '../../support/remote_harness.dart';

Finder _key(String k) => find.byKey(Key(k));

Finder _in(String key, String text) =>
    find.descendant(of: _key(key), matching: find.text(text));

/// Ob die große Taste [key] einen Tipp nimmt.
bool _enabled(WidgetTester t, String key) =>
    t.widget<PrimaryButton>(_key(key)).onPressed != null;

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

/// Vier Stück, 61,00 €: drei Gemüse Bowl mit Reis zu 9,20 € und eine
/// Portion Teigtaschen zu 33,40 €.
Cart _fourPieces() => const Cart.empty()
    .add(
      demo.catalog.item('gemuese-bowl'),
      options: [demo.normal, demo.reis],
      lineId: 'bowl',
    )
    .setQuantity('bowl', 3)
    .add(_teuer);

/// Tisch 5 gehört Anna, an der Kassa bestellt.
Future<Order> _table5(
  WidgetTester t,
  RegisterUnderTest r, {
  Cart? lines,
}) async {
  final order = await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-5',
      lines: lines ?? _fourPieces(),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
  return order;
}

String _lineOf(Order order, String itemId) =>
    order.lines.firstWhere((l) => l.snapshot.itemId == itemId).id;

Future<void> _open(WidgetTester t, {int n = 5}) async {
  await t.tap(_key('hh-table-$n'));
  await t.pumpAndSettle();
  expect(_key('handheld-order'), findsOneWidget);
}

Future<void> _atRegister(WidgetTester t, Future<void> Function() change) =>
    handheldRun(t, change());

/// Was der Platzhalter für "Bar" bekommen hat.
HandheldCashPlaceholder _cash(WidgetTester t) =>
    t.widget<HandheldCashPlaceholder>(_key('hh-cash'));

/// "Zahlen", dann "Getrennt".
Future<void> _toSplit(WidgetTester t) async {
  await t.tap(_key('hh-pay'));
  await t.pumpAndSettle();
  expect(_key('hh-pay-choice'), findsOneWidget);
  await t.tap(_key('hh-pay-split'));
  await t.pumpAndSettle();
  expect(_key('hh-split'), findsOneWidget);
}

Future<void> _tapLine(WidgetTester t, String lineId) async {
  await t.ensureVisible(_key('hh-split-line-$lineId'));
  await t.pump();
  await t.tap(_key('hh-split-line-$lineId'));
  await t.pump();
}

/// Tisch 5 mit zwölf verschiedenen Zeilen (die erste zweimal).
Cart _twelveLines() {
  var cart = const Cart.empty();
  for (final id in [
    'teigtaschen',
    'fruehlingsrollen',
    'pommes',
    'edamame',
    'mochi',
    'bananenkuchen',
    'cola',
    'limonade',
    'eistee',
  ]) {
    cart = cart.add(demo.catalog.item(id));
  }
  cart = cart.add(demo.catalog.item('teigtaschen'));
  for (final (i, id) in ['gemuese-bowl', 'tofu-bowl', 'huhn-bowl'].indexed) {
    cart = cart.add(
      demo.catalog.item(id),
      options: [demo.normal, i.isEven ? demo.reis : demo.nudeln],
    );
  }
  return cart;
}

void main() {
  testWidgets(
    'Tisch 5, "Neu" leer, vier Stück offen: der Balken zeigt hh-pay und '
    '"Offen 61,00 €"; mit einem Artikel in "Neu" zeigt er wieder hh-place',
    (t) async {
      final register = await startRegister(t);
      await _table5(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t);
      expect(_key('hh-pay'), findsOneWidget);
      expect(_key('hh-place'), findsNothing);
      expect(_in('hh-pay', 'Zahlen'), findsOneWidget);
      expect(_enabled(t, 'hh-pay'), isTrue);
      expect(_in('hh-order-open', 'Offen'), findsOneWidget);
      expect(_in('hh-order-open', '61,00 €'), findsOneWidget);
      expect(_key('hh-order-message'), findsNothing);
      expect(t.getRect(_key('hh-pay')).height, greaterThanOrEqualTo(56));
      expect(t.getRect(_key('hh-pay')).bottom, lessThanOrEqualTo(640));

      // Erst bestellen, dann zahlen.
      await t.tap(_key('hh-cat-snacks'));
      await t.pump();
      await t.tap(_key('hh-item-pommes'));
      await t.pump();
      expect(_key('hh-place'), findsOneWidget);
      expect(_key('hh-pay'), findsNothing);
      expect(_key('hh-order-open'), findsNothing);
      expect(_enabled(t, 'hh-place'), isTrue);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'hh-pay gesperrt mit Satz: Schloss; Summe 0; fremder Tisch bei "Nur wer '
    'zuständig ist"',
    (t) async {
      // Das Schloss: eine Kartenzahlung an der Kassa, während Tisch 5 offen
      // ist.
      var register = await startRegister(t);
      await _table5(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t);
      expect(_enabled(t, 'hh-pay'), isTrue);
      await _atRegister(
        t,
        () => (register.db.update(
          register.db.orderRows,
        )..where((o) => o.id.equals('tisch-5'))).write(
          const OrderRowsCompanion(lockedByPaymentId: Value('zahlung-1')),
        ),
      );
      await handheldUntil(t, _key('hh-order-message'));
      expect(_enabled(t, 'hh-pay'), isFalse);
      expect(
        _in('hh-order-message', 'An Tisch 5 läuft eine Kartenzahlung.'),
        findsOneWidget,
      );
      await t.tap(_key('hh-pay'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(_key('hh-pay-choice'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);

      // Summe 0: nur Leitungswasser.
      register = await startRegister(t);
      await _table5(
        t,
        register,
        lines: const Cart.empty()
            .add(demo.leitungswasser)
            .add(demo.leitungswasser),
      );
      await startLoggedInHandheld(t, register);
      await _open(t);
      expect(_enabled(t, 'hh-pay'), isFalse);
      expect(
        _in('hh-order-message', 'Bitte an der Kassa kassieren.'),
        findsOneWidget,
      );
      expect(_in('hh-order-open', '0,00 €'), findsOneWidget);
      await t.tap(_key('hh-pay'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(_key('hh-pay-choice'), findsNothing);
      expect(_key('hh-cash'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);

      // Fremder Tisch: Die Kassa übergibt Tisch 5 an Ben, während Anna ihn
      // offen hat. Im Bild davor ist "Zahlen" gesperrt und sagt, wem er
      // gehört; dann geht das Handgerät zu den Tischen (wie in 1.17.0).
      register = await startRegister(t);
      await _atRegister(
        t,
        () async => register.settings.save(
          (await register.settings.current()).copyWith(
            tableAccess: TableAccess.own,
          ),
        ),
      );
      await _table5(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t);
      expect(_enabled(t, 'hh-pay'), isTrue);
      final handOver = register.orders.handOver(
        'tisch-5',
        to: register.ben,
        by: register.chef,
      );
      var sawBlocked = false;
      for (var i = 0; i < 300; i++) {
        await handheldTick(t);
        if (_in('hh-order-message', 'Tisch 5 gehört Ben.')
            .evaluate()
            .isNotEmpty) {
          expect(_enabled(t, 'hh-pay'), isFalse);
          sawBlocked = true;
        }
        if (_key('handheld-tables').evaluate().isNotEmpty) break;
      }
      await handheldRun(t, handOver);
      await t.pumpAndSettle();
      expect(sawBlocked, isTrue, reason: '"Zahlen" war nie gesperrt');
      expect(_key('handheld-tables'), findsOneWidget);
      expect(_key('hh-pay-choice'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'hh-pay: "Alles" führt mit allen offenen Stück und 61,00 € zu hh-cash',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t);
      await t.tap(_key('hh-pay'));
      await t.pumpAndSettle();
      expect(_key('hh-pay-choice'), findsOneWidget);
      expect(_in('hh-pay-all', 'Alles'), findsOneWidget);
      expect(_in('hh-pay-all', '61,00 €'), findsOneWidget);
      expect(_in('hh-pay-split', 'Getrennt'), findsOneWidget);

      // "Zurück" führt zur Bestellung.
      await t.tap(_key('hh-pay-back'));
      await t.pumpAndSettle();
      expect(_key('hh-pay-choice'), findsNothing);
      expect(_key('hh-pay'), findsOneWidget);

      await t.tap(_key('hh-pay'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-pay-all'));
      await t.pumpAndSettle();
      expect(_key('hh-cash'), findsOneWidget);
      final cash = _cash(t);
      expect(cash.order.id, 'tisch-5');
      expect(cash.units, [
        (lineId: _lineOf(order, 'gemuese-bowl'), quantity: 3),
        (lineId: _lineOf(order, 'teigtaschen'), quantity: 1),
      ]);
      expect(cash.dueCents, 6100);
      // Bis Task 11: "Zurück" führt wieder zur Bestellung.
      await t.tap(_key('hh-cash-back'));
      await t.pumpAndSettle();
      expect(_key('hh-pay'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('ein einziges offenes Stück: keine Wahl, gleich hh-cash', (
    t,
  ) async {
    final register = await startRegister(t);
    final order = await _table5(
      t,
      register,
      lines: const Cart.empty().add(demo.cola),
    );
    await startLoggedInHandheld(t, register);
    await _open(t);
    expect(_in('hh-order-open', '3,15 €'), findsOneWidget);
    await t.tap(_key('hh-pay'));
    await t.pumpAndSettle();
    expect(_key('hh-pay-choice'), findsNothing);
    expect(_key('hh-cash'), findsOneWidget);
    expect(_cash(t).units, [
      (lineId: _lineOf(order, 'cola'), quantity: 1),
    ]);
    // Mit Pfand, wie die Kassa rechnet.
    expect(_cash(t).dueCents, 315);
    expect(t.takeException(), isNull);
    await endHandheldApp(t, register);
  });

  testWidgets(
    '"Getrennt": zwei Tipps auf eine Zeile mit Menge 3 zeigen "2 von 3"; '
    'hh-split-less nimmt eines zurück; die Summe stimmt; "Weiter" gibt genau '
    'diese Stück weiter',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(t, register);
      final bowl = _lineOf(order, 'gemuese-bowl');
      final teig = _lineOf(order, 'teigtaschen');
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _toSplit(t);
      // Name, Extras und Einzelpreis.
      expect(_in('hh-split-line-$bowl', 'Gemüse Bowl'), findsOneWidget);
      expect(_in('hh-split-line-$bowl', 'Normal, Reis'), findsOneWidget);
      expect(_in('hh-split-line-$bowl', '9,20 €'), findsOneWidget);
      expect(_in('hh-split-line-$teig', '33,40 €'), findsOneWidget);
      expect(_enabled(t, 'hh-split-next'), isFalse);
      expect(_key('hh-split-less-$bowl'), findsNothing);

      await _tapLine(t, bowl);
      expect(_in('hh-split-line-$bowl', '1 von 3'), findsOneWidget);
      await _tapLine(t, bowl);
      expect(_in('hh-split-line-$bowl', '2 von 3'), findsOneWidget);
      expect(_in('hh-split-sum', 'Dieser Bon: 2 Stück'), findsOneWidget);
      expect(_in('hh-split-sum', '18,40 €'), findsOneWidget);
      expect(_enabled(t, 'hh-split-next'), isTrue);

      // Mehr als offen geht nicht.
      await _tapLine(t, bowl);
      await _tapLine(t, bowl);
      expect(_in('hh-split-line-$bowl', '3 von 3'), findsOneWidget);

      await t.tap(_key('hh-split-less-$bowl'));
      await t.pump();
      expect(_in('hh-split-line-$bowl', '2 von 3'), findsOneWidget);
      await _tapLine(t, teig);
      expect(_in('hh-split-line-$teig', '1 von 1'), findsOneWidget);
      expect(_in('hh-split-sum', 'Dieser Bon: 3 Stück'), findsOneWidget);
      expect(_in('hh-split-sum', '51,80 €'), findsOneWidget);
      await t.tap(_key('hh-split-less-$teig'));
      await t.pump();
      expect(_key('hh-split-less-$teig'), findsNothing);
      expect(_in('hh-split-sum', 'Dieser Bon: 2 Stück'), findsOneWidget);
      expect(_in('hh-split-sum', '18,40 €'), findsOneWidget);

      await t.tap(_key('hh-split-next'));
      await t.pumpAndSettle();
      expect(_key('hh-cash'), findsOneWidget);
      expect(_cash(t).units, [(lineId: bowl, quantity: 2)]);
      expect(_cash(t).dueCents, 1840);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Getrennt": eine Auswahl mit Summe 0 sperrt "Weiter" mit "Bitte an der '
    'Kassa kassieren."',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(
        t,
        register,
        lines: const Cart.empty()
            .add(demo.leitungswasser)
            .add(demo.leitungswasser)
            .add(demo.cola),
      );
      final water = _lineOf(order, 'leitungswasser');
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _toSplit(t);
      await _tapLine(t, water);
      expect(_enabled(t, 'hh-split-next'), isFalse);
      expect(
        _in('hh-split-message', 'Bitte an der Kassa kassieren.'),
        findsOneWidget,
      );
      await t.tap(_key('hh-split-next'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(_key('hh-cash'), findsNothing);
      await _tapLine(t, _lineOf(order, 'cola'));
      expect(_enabled(t, 'hh-split-next'), isTrue);
      expect(_key('hh-split-message'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Getrennt": die Kassa storniert währenddessen ein gewähltes Stück: die '
    'Auswahl schrumpft, der Satz steht da, die Summe stimmt',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(t, register);
      final bowl = _lineOf(order, 'gemuese-bowl');
      final teig = _lineOf(order, 'teigtaschen');
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _toSplit(t);
      await _tapLine(t, bowl);
      await _tapLine(t, bowl);
      await _tapLine(t, teig);
      expect(_in('hh-split-sum', 'Dieser Bon: 3 Stück'), findsOneWidget);
      expect(_key('hh-split-changed'), findsNothing);

      await _atRegister(
        t,
        () => register.orders.cancel(
          'tisch-5',
          lineId: bowl,
          quantity: 2,
          reason: CancelReason.wrongEntry,
          staff: register.chef,
          kitchenOn: true,
        ),
      );
      await handheldUntil(t, _in('hh-split-line-$bowl', '1 von 1'));
      await t.pump();
      expect(
        _in('hh-split-changed', 'Der Tisch hat sich geändert.'),
        findsOneWidget,
      );
      expect(_in('hh-split-sum', 'Dieser Bon: 2 Stück'), findsOneWidget);
      expect(_in('hh-split-sum', '42,60 €'), findsOneWidget);

      await t.tap(_key('hh-split-next'));
      await t.pumpAndSettle();
      expect(_cash(t).units, [
        (lineId: bowl, quantity: 1),
        (lineId: teig, quantity: 1),
      ]);
      expect(_cash(t).dueCents, 4260);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'die Bestellung wird währenddessen an der Kassa ganz bezahlt: zurück zu '
    'den Tischen',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _toSplit(t);
      await _tapLine(t, _lineOf(order, 'gemuese-bowl'));
      await _atRegister(
        t,
        () => register.sales.completeCash(
          saleId: 'kassa-tisch-5',
          cart: billOf(order),
          givenCents: 7000,
          staff: register.chef,
        ),
      );
      await handheldUntil(t, _key('handheld-tables'));
      await t.pumpAndSettle();
      expect(_key('hh-split'), findsNothing);
      expect(_key('hh-cash'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'jede Tippfläche auf hh-pay-choice und hh-split ist mindestens 56 dp '
    'hoch; hh-split-next ist bei 12 Zeilen und Schrift 1,3 sichtbar',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(t, register, lines: _twelveLines());
      expect(order.openLines, hasLength(12));
      await startLoggedInHandheld(t, register, textScale: 1.3);
      await _open(t);
      await t.tap(_key('hh-pay'));
      await t.pumpAndSettle();
      for (final k in ['hh-pay-all', 'hh-pay-split', 'hh-pay-back']) {
        final r = t.getRect(_key(k));
        expect(r.height, greaterThanOrEqualTo(56), reason: k);
        expect(r.width, greaterThanOrEqualTo(56), reason: k);
        expect(r.bottom, lessThanOrEqualTo(640), reason: k);
      }
      await t.tap(_key('hh-pay-split'));
      await t.pumpAndSettle();
      expect(_key('hh-split'), findsOneWidget);
      for (final line in order.openLines) {
        await _tapLine(t, line.id);
        for (final k in ['hh-split-line-${line.id}', 'hh-split-less-${line.id}']) {
          expect(t.getRect(_key(k)).height, greaterThanOrEqualTo(56), reason: k);
          expect(t.getRect(_key(k)).width, greaterThanOrEqualTo(56), reason: k);
        }
      }
      for (final k in ['hh-split-back', 'hh-split-next']) {
        final r = t.getRect(_key(k));
        expect(r.height, greaterThanOrEqualTo(56), reason: k);
        expect(r.top, greaterThanOrEqualTo(0), reason: k);
        expect(r.bottom, lessThanOrEqualTo(640), reason: k);
      }
      expect(_key('hh-split-next').hitTestable(), findsOneWidget);
      expect(_enabled(t, 'hh-split-next'), isTrue);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );


  // --- Nachbesserung Runde 1 ---

  testWidgets(
    'Tisch für 0,00 €: unter "Stornieren" und "Mehr" steht kein Satz zum '
    'Zahlen (wie in 1.17.0)',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(
        t,
        register,
        lines: const Cart.empty()
            .add(demo.leitungswasser)
            .add(demo.leitungswasser),
      );
      await startLoggedInHandheld(t, register);
      await _open(t);
      expect(
        _in('hh-order-message', 'Bitte an der Kassa kassieren.'),
        findsOneWidget,
      );
      await t.tap(_key('hh-tab-ordered'));
      await t.pumpAndSettle();
      await t.tap(_key('ordered-line-${_lineOf(order, 'leitungswasser')}'));
      await t.pumpAndSettle();
      expect(_key('hh-cancel-sheet'), findsOneWidget);
      expect(_key('hh-order-message'), findsNothing);
      expect(find.text('Bitte an der Kassa kassieren.'), findsNothing);
      await t.tap(_key('hh-cancel-close'));
      await t.pumpAndSettle();
      expect(_in('hh-order-message', 'Bitte an der Kassa kassieren.'),
          findsOneWidget);

      await t.tap(_key('hh-more'));
      await t.pumpAndSettle();
      expect(_key('hh-more-sheet'), findsOneWidget);
      expect(_key('hh-order-message'), findsNothing);
      expect(find.text('Bitte an der Kassa kassieren.'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'in Zahlen-Stellung gewinnt der Grund der Sperre über einen älteren Satz '
    'einer Absage',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(
        t,
        register,
        lines: const Cart.empty()
            .add(demo.leitungswasser)
            .add(demo.leitungswasser),
      );
      final water = _lineOf(order, 'leitungswasser');
      await startLoggedInHandheld(t, register);
      await _open(t);
      await t.tap(_key('hh-tab-ordered'));
      await t.pumpAndSettle();
      await t.tap(_key('ordered-line-$water'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-cancel-plus'));
      await t.pump();
      await t.ensureVisible(_key('hh-cancel-reason-wrongEntry'));
      await t.tap(_key('hh-cancel-reason-wrongEntry'));
      await t.pump();
      // Während des Auftrags storniert die Kassa selbst ein Wasser: Das
      // Handgerät will zwei stornieren, offen ist nur noch eines.
      register.runner.beforeRun = () async {
        register.runner.beforeRun = null;
        await register.orders.cancel(
          'tisch-5',
          lineId: water,
          quantity: 1,
          reason: CancelReason.wrongEntry,
          staff: register.chef,
          kitchenOn: true,
        );
      };
      await t.ensureVisible(_key('hh-cancel-confirm'));
      await t.tap(_key('hh-cancel-confirm'));
      await t.pump();
      await handheldUntil(t, _key('hh-order-message'));
      await t.pumpAndSettle();
      final refusal = t
          .widget<Text>(
            find.descendant(
              of: _key('hh-order-message'),
              matching: find.byType(Text),
            ),
          )
          .data!;
      expect(refusal, isNot('Bitte an der Kassa kassieren.'));

      await t.tap(_key('hh-cancel-close'));
      await t.pumpAndSettle();
      expect(_key('hh-pay'), findsOneWidget);
      expect(_enabled(t, 'hh-pay'), isFalse);
      expect(
        _in('hh-order-message', 'Bitte an der Kassa kassieren.'),
        findsOneWidget,
      );
      expect(_in('hh-order-message', refusal), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Zurück" und die Zurück-Geste führen aus "Getrennt" und aus der Wahl zur '
    'Bestellung',
    (t) async {
      final register = await startRegister(t);
      await _table5(t, register);
      await startLoggedInHandheld(t, register);
      await _open(t);

      await _toSplit(t);
      await t.tap(_key('hh-split-back'));
      await t.pumpAndSettle();
      expect(_key('hh-split'), findsNothing);
      expect(_key('hh-pay'), findsOneWidget);

      await _toSplit(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(_key('hh-split'), findsNothing);
      expect(_key('hh-pay'), findsOneWidget);
      expect(_key('handheld-order'), findsOneWidget);

      await t.tap(_key('hh-pay'));
      await t.pumpAndSettle();
      expect(_key('hh-pay-choice'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(_key('hh-pay-choice'), findsNothing);
      expect(_key('hh-pay'), findsOneWidget);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Alles" mit einem Bild von vorher, die Kassa hat inzwischen storniert: '
    '"Der Tisch hat sich geändert." statt stillem Nichtstun, kein hh-cash',
    (t) async {
      final register = await startRegister(t);
      final order = await _table5(t, register);
      final bowl = _lineOf(order, 'gemuese-bowl');
      await startLoggedInHandheld(t, register);
      await _open(t);
      await t.tap(_key('hh-pay'));
      await t.pumpAndSettle();
      expect(_key('hh-pay-message'), findsNothing);
      // Der Tipp gehört zum Bild vor der Änderung (er kam an, bevor das
      // nächste Bild stand).
      final staleTap = t.widget<HandheldPayChoice>(_key('hh-pay-choice')).onAll!;
      await _atRegister(
        t,
        () => register.orders.cancel(
          'tisch-5',
          lineId: bowl,
          quantity: 2,
          reason: CancelReason.wrongEntry,
          staff: register.chef,
          kitchenOn: true,
        ),
      );
      await handheldUntil(t, _in('hh-pay-all', '42,60 €'));
      staleTap();
      await t.pumpAndSettle();
      expect(_key('hh-cash'), findsNothing);
      expect(
        _in('hh-pay-message', 'Der Tisch hat sich geändert.'),
        findsOneWidget,
      );
      // Der neue Tipp gilt dem neuen Stand.
      await t.tap(_key('hh-pay-all'));
      await t.pumpAndSettle();
      expect(_cash(t).dueCents, 4260);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Vorlesetext einer Zeile in "Getrennt" nennt "2 von 3", sobald Stück '
    'gewählt sind',
    (t) async {
      final semantics = t.ensureSemantics();
      final register = await startRegister(t);
      final order = await _table5(t, register);
      final bowl = _lineOf(order, 'gemuese-bowl');
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _toSplit(t);
      String label() =>
          t.getSemantics(_key('hh-split-line-$bowl')).getSemanticsData().label;
      expect(label(), contains('Gemüse Bowl'));
      expect(label(), isNot(contains('von 3')));
      await _tapLine(t, bowl);
      await _tapLine(t, bowl);
      expect(label(), contains('2 von 3'));
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
      semantics.dispose();
    },
  );
}
