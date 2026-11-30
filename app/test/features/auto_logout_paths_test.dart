// Stufe 4a, Task 11 (Spec 5.4): "Nach jeder Bestellung abmelden", die Wege,
// die `auto_logout_test.dart` nicht zeigt. Der Schalter ist an. Abgemeldet
// wird nur, wenn die Bestellung ganz bezahlt ist (auch mit Karte) oder die
// Kassa von "Nächste Rechnung" zur Übersicht geht, weil die Bestellung sich
// nicht mehr öffnen lässt, und nie, wenn sie gesperrt ist. Eine abgelehnte
// Karte, die Zwischenrechnung, "Tisch wechseln" und eine Übergabe melden nie
// ab.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/login/pin_screen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

bool _loggedIn(WidgetTester t) => containerOf(t).read(sessionProvider) != null;

void _expectStillIn(WidgetTester t) {
  expect(find.byType(PinScreen), findsNothing);
  expect(_loggedIn(t), isTrue);
}

void _expectLoggedOut(WidgetTester t) {
  expect(find.byType(PinScreen), findsOneWidget);
  expect(_loggedIn(t), isFalse);
}

/// Restaurant mit Bondrucker, Schalter an, Anna angemeldet, Tisch 5 von Anna
/// offen (24,70 €).
Future<void> _pump(WidgetTester t) async {
  await pumpRestaurant(t);
  await setUpPrinter(t);
  await setSettings(t, (s) => s.copyWith(logoutAfterOrder: true));
  await tisch5(ordersOf(t), staff: await staffOf(t));
  await t.pumpAndSettle();
}

/// Tisch 5 öffnen, "Zahlen", "Alles".
Future<void> _payAll(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  expect(_key('order-pay-header'), findsOneWidget);
}

/// Tisch 5 öffnen, "Zahlen", "Getrennt": eine Cola bar; danach steht
/// "Nächste Rechnung" da.
Future<void> _payOneColaSplit(WidgetTester t) async {
  final order = (await ordersOf(t).find(tisch5Id))!;
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-split');
  await _tap(t, 'split-table-${lineOfItem(order, 'cola').id}');
  await _tap(t, 'split-continue');
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  expect(_key('next-bill'), findsOneWidget);
  _expectStillIn(t);
}

void main() {
  testWidgets('ganz mit Karte bezahlt: nach dem Schließen des Bons steht die '
      'PIN-Eingabe', (t) async {
    await _pump(t);
    await _payAll(t);
    await _tap(t, 'pay-card');
    expect(terminalOf(t).payments.single.amountCents, 2470);
    expect(await receiptCount(t), 1);
    expect(_key('order-done'), findsOneWidget);
    // Der Bon steht noch da: noch keine Abmeldung.
    _expectStillIn(t);

    await _tap(t, 'order-done');
    _expectLoggedOut(t);
    expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.closed);
    expect(await receiptCount(t), 1);
  });

  testWidgets('"Nächste Rechnung", aber die Bestellung lässt sich nicht mehr '
      'öffnen (inzwischen beendet): die PIN-Eingabe steht', (t) async {
    await _pump(t);
    await _payOneColaSplit(t);
    // Inzwischen ist der Rest storniert: die Bestellung ist zu Ende.
    final anna = await staffOf(t);
    await ordersOf(t).cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: anna,
      kitchenOn: false,
    );
    expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.closed);

    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsNothing);
    _expectLoggedOut(t);
  });

  testWidgets('"Nächste Rechnung", aber die Bestellung ist gesperrt: keine '
      'PIN-Eingabe', (t) async {
    await _pump(t);
    await _payOneColaSplit(t);
    // Inzwischen läuft eine Kartenzahlung an dieser Bestellung.
    await containerOf(t).read(databaseProvider).customStatement(
      "UPDATE orders SET locked_by_payment_id = 'karte-1' "
      "WHERE id = '$tisch5Id'",
    );

    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsNothing);
    _expectStillIn(t);
    expect(_key('tables-screen'), findsOneWidget);
  });

  testWidgets('Karte abgelehnt: keine PIN-Eingabe, die Zahl-Ansicht bleibt', (
    t,
  ) async {
    await _pump(t);
    terminalOf(t).next = const CardFailed(CardFailure.declined);
    await _payAll(t);
    await _tap(t, 'pay-card');
    expect(await receiptCount(t), 0);
    expect(_key('order-pay-header'), findsOneWidget);
    expect(_key('pay-card'), findsOneWidget);
    _expectStillIn(t);
    expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.open);
  });

  testWidgets('"Zwischenrechnung": keine PIN-Eingabe', (t) async {
    await _pump(t);
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-interim');
    expect(printerOf(t).log, isNotEmpty);
    // Gedruckt ist die Zwischenrechnung: die Bestellung vermerkt es.
    expect(
      await queryRows(
        t,
        "SELECT interim_current FROM orders WHERE id = '$tisch5Id'",
      ),
      [
        {'interim_current': 1},
      ],
    );
    _expectStillIn(t);
    await _tap(t, 'back-to-tables');
    expect(_key('tables-screen'), findsOneWidget);
    _expectStillIn(t);
  });

  testWidgets('"Tisch wechseln": keine PIN-Eingabe', (t) async {
    await _pump(t);
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    await _tap(t, 'move-table-8');
    _expectStillIn(t);
    expect((await ordersOf(t).find(tisch5Id))!.number, 8);
    await _tap(t, 'back-to-tables');
    expect(_key('tables-screen'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('table-tile-8'),
        matching: find.textContaining('€'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('table-tile-5'),
        matching: find.textContaining('€'),
      ),
      findsNothing,
    );
    _expectStillIn(t);
  });

  testWidgets('Übergabe an den Chef: keine PIN-Eingabe', (t) async {
    await _pump(t);
    final chef = await staffOf(t, '4711');
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-to-${chef.id}');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('hand-over-toast'), findsOneWidget);
    _expectStillIn(t);
    expect((await ordersOf(t).find(tisch5Id))!.ownerId, chef.id);
    await _tap(t, 'undo');
    _expectStillIn(t);
  });

  group('"Sofort kassieren": "Nächster Kunde"', () {
    /// Sofort kassieren, eine Cola, bar passend; danach steht der
    /// Fertig-Bildschirm da und die Person ist noch angemeldet.
    Future<void> instantCash(WidgetTester t, {required bool tables}) async {
      if (tables) await _tap(t, 'instant-sale');
      await tapItem(t, 'cola');
      await t.pumpAndSettle();
      await _tap(t, 'pay-cash');
      await _tap(t, 'finish-sale');
      expect(_key('next-customer'), findsOneWidget);
      _expectStillIn(t);
    }

    testWidgets('Restaurant, Schalter an: "Nächster Kunde" meldet ab', (
      t,
    ) async {
      await _pump(t);
      await instantCash(t, tables: true);
      await _tap(t, 'next-customer');
      _expectLoggedOut(t);
    });

    testWidgets('Restaurant, Schalter aus: "Nächster Kunde" bleibt '
        'angemeldet', (t) async {
      await _pump(t);
      await setSettings(t, (s) => s.copyWith(logoutAfterOrder: false));
      await instantCash(t, tables: true);
      await _tap(t, 'next-customer');
      _expectStillIn(t);
    });

    testWidgets('Imbiss, Schalter an: "Nächster Kunde" bleibt angemeldet', (
      t,
    ) async {
      await pumpKassa(t);
      await setSettings(
        t,
        (s) => s.copyWith(
          registerKind: RegisterKind.imbiss,
          logoutAfterOrder: true,
        ),
      );
      await instantCash(t, tables: false);
      await _tap(t, 'next-customer');
      _expectStillIn(t);
    });
  });
}
