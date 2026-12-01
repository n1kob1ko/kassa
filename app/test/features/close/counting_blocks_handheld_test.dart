// Stufe 4b-2a, Task 7: Solange an der Kassa die Lade gezählt wird (Schritt 1
// "Geldlade zählen" und Schritt 2 "In der Lade lassen" im Abschluss), bucht
// die Kassa keine Zahlung eines Handgeräts (Spec 5.3 "Absagen"): So ändert
// sich das Soll nicht, während der Chef zählt. Verschwindet das Blatt, auf
// welchem Weg auch immer, nimmt die Kassa wieder an.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/close/count_cash_sheet.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/cash_pump.dart' show queryRows;
import '../../support/close_pump.dart';
import '../../support/kassa_pump.dart';
import '../../support/orders.dart';
import '../../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

bool _counting(WidgetTester t) => containerOf(t).read(drawerCountingProvider);

Future<int> _receipts(WidgetTester t) async =>
    (await queryRows(t, 'SELECT COUNT(*) AS c FROM receipts')).single['c']!
        as int;

/// Restaurant, der Chef ist angemeldet, Wechselgeld 150,00 €; Anna hat
/// Tisch 5 offen. Gibt Anna und den Runner der Kassa zurück.
Future<(Staff, CommandRunner)> _setUp(WidgetTester t) async {
  await pumpRestaurant(t);
  final anna = await staffOf(t);
  final c = containerOf(t);
  await c.read(sessionProvider.notifier).login('4711');
  await t.pump();
  await c.read(dayRepositoryProvider).setOpeningFloat(15000);
  await tableOrder(ordersOf(t), number: 5, staff: anna);
  await t.pumpAndSettle();
  c.listen(commandRunnerProvider, (_, _) {});
  return (anna, c.read(commandRunnerProvider));
}

/// Anna kassiert Tisch 5 vom Handgerät bar, alles Offene, passend.
Future<RemoteAnswer> _pay(
  WidgetTester t,
  CommandRunner runner,
  Staff anna,
  String id,
) async {
  final order = (await ordersOf(t).find('bestellung-tisch-5'))!;
  final answer = await runner.run(
    id,
    PayCash(
      orderId: order.id,
      units: [
        for (final l in order.openLines)
          PayUnit(lineId: l.id, quantity: l.openQuantity),
      ],
      givenCents: order.openCents,
      expectDueCents: order.openCents,
      receiptId: 'hh-$id',
    ),
    handheldId: 'h1',
    staff: anna,
  );
  await t.pumpAndSettle();
  return answer;
}

void main() {
  testWidgets('Abschluss an der Kassa, "Kassa zählen" geöffnet: '
      'drawerCountingProvider ist wahr, ein payCash bekommt counting und '
      'bucht nichts; Blatt geschlossen: falsch, derselbe Tisch lässt sich '
      'kassieren', (t) async {
    final (anna, runner) = await _setUp(t);
    expect(_counting(t), isFalse);

    await openClose(t);
    expect(find.byType(CountCashSheet), findsOneWidget);
    expect(_counting(t), isTrue);
    final refused = await _pay(t, runner, anna, 'zahlung-1');
    expect(refused.refusal, Refusal.counting);
    expect(await _receipts(t), 0);
    final order = (await ordersOf(t).find('bestellung-tisch-5'))!;
    expect(order.state, OrderState.open);
    expect(order.hasOpen, isTrue);
    // Lesen geht weiter.
    final settlement = await runner.run(
      'abrechnung-1',
      const GetSettlement(),
      handheldId: 'h1',
      staff: anna,
    );
    expect(settlement.ok, isTrue, reason: '$settlement');

    // Schritt 2 gehört zum Zählen: das Soll bleibt, bis abgeschlossen ist.
    await tapKeys(t, '1 5 0');
    await _tap(t, 'count-next');
    expect(find.byType(LeaveInDrawerSheet), findsOneWidget);
    expect(_counting(t), isTrue);
    expect((await _pay(t, runner, anna, 'zahlung-2')).refusal, Refusal.counting);
    // "Zurück" führt zu Schritt 1: weiter gesperrt.
    await _tap(t, 'count-back');
    expect(find.byType(CountCashSheet), findsOneWidget);
    expect(_counting(t), isTrue);
    expect(await _receipts(t), 0);

    // Eine Bargeld-Bewegung statt des Zählens: das Blatt ist zu.
    await _tap(t, 'cash-in');
    expect(find.byType(CountCashSheet), findsNothing);
    expect(_counting(t), isFalse);
    final paid = await _pay(t, runner, anna, 'zahlung-3');
    expect(paid.ok, isTrue, reason: '$paid');
    expect(await _receipts(t), 1);

    // Wieder zählen: wieder gesperrt; der Tag abgeschlossen: wieder frei.
    await _tap(t, 'close-movement');
    expect(find.byType(CountCashSheet), findsOneWidget);
    expect(_counting(t), isTrue);
    await tapKeys(t, '1 5 0');
    await _tap(t, 'count-next');
    await tapKeys(t, '1 5 0');
    await _tap(t, 'close-day');
    expect(find.byType(LeaveInDrawerSheet), findsNothing);
    expect(_counting(t), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('das Blatt verschwindet, weil der Bildschirm wechselt: der '
      'Provider ist wieder falsch', (t) async {
    final (anna, runner) = await _setUp(t);
    await openClose(t);
    expect(_counting(t), isTrue);

    // Ein anderer Bereich.
    await _tap(t, 'tab-Kassa');
    expect(find.byType(CountCashSheet), findsNothing);
    expect(_counting(t), isFalse);

    // Zurück im Abschluss, in Schritt 2; dann "Monat".
    await openClose(t);
    expect(_counting(t), isTrue);
    await tapKeys(t, '1 5 0');
    await _tap(t, 'count-next');
    expect(_counting(t), isTrue);
    await t.tap(find.text('Monat'));
    await t.pumpAndSettle();
    expect(find.byType(LeaveInDrawerSheet), findsNothing);
    expect(_counting(t), isFalse);
    await t.tap(find.text('Tag'));
    await t.pumpAndSettle();
    expect(_counting(t), isTrue);

    // Abmelden: der Bildschirm der PIN statt des Abschlusses.
    containerOf(t).read(sessionProvider.notifier).logout();
    await t.pumpAndSettle();
    expect(find.byType(CountCashSheet), findsNothing);
    expect(_counting(t), isFalse);
    final paid = await _pay(t, runner, anna, 'zahlung-1');
    expect(paid.ok, isTrue, reason: '$paid');
    expect(t.takeException(), isNull);
  });
}
