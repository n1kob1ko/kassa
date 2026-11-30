// Stufe 4a, Task 7 (Spec 5.4): "Nach jeder Bestellung abmelden". Nach
// gelungenem "Bestellen" und nach ganz bezahlter Bestellung zeigt die Kassa
// die PIN-Eingabe; in jedem anderen Moment bleibt die Person angemeldet.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/login/pin_screen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Bestellungen, deren "Bestellen" scheitert, wenn [fail] gesetzt ist.
class _FailingOrders extends OrderRepository {
  _FailingOrders(super.db, super.clock, super.days);

  bool fail = false;

  @override
  Future<({Order order, int round, KitchenSlip? slip})> placeRound({
    required String orderId,
    required OrderKind kind,
    required int number,
    required String roundId,
    required Cart lines,
    required Staff staff,
    required bool kitchenOn,
    required Set<String> kitchenSkipCategories,
  }) {
    if (fail) throw StateError('Speichern scheitert');
    return super.placeRound(
      orderId: orderId,
      kind: kind,
      number: number,
      roundId: roundId,
      lines: lines,
      staff: staff,
      kitchenOn: kitchenOn,
      kitchenSkipCategories: kitchenSkipCategories,
    );
  }
}

/// Restaurant mit 12 Tischen, Küchenbon am Bondrucker, Anna angemeldet;
/// [logout] ist der Schalter "Nach jeder Bestellung abmelden".
Future<FakeKitchenService> _pump(
  WidgetTester t, {
  bool logout = true,
  RegisterKind kind = RegisterKind.restaurant,
  bool withTable5 = false,
}) async {
  final kitchen = FakeKitchenService();
  final List<Override> extra = [
    kitchenServiceProvider.overrideWithValue(kitchen),
    orderRepositoryProvider.overrideWith(
      (ref) => _FailingOrders(
        ref.watch(databaseProvider),
        ref.watch(clockProvider),
        ref.watch(dayRepositoryProvider),
      ),
    ),
  ];
  await pumpRestaurant(t, extra: extra);
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: kind,
      kitchenMode: KitchenMode.receiptPrinter,
      logoutAfterOrder: logout,
    ),
  );
  if (withTable5) {
    await tisch5(ordersOf(t), staff: await staffOf(t));
    await t.pumpAndSettle();
  }
  return kitchen;
}

bool _loggedIn(WidgetTester t) => containerOf(t).read(sessionProvider) != null;

/// Tisch 5 öffnen und Teigtaschen bonieren, noch nicht "Bestellen".
Future<void> _fillTable5(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await tapItem(t, 'teigtaschen');
  await t.pumpAndSettle();
}

/// Tisch 5 (offen 24,70 €) öffnen, "Zahlen", "Alles".
Future<void> _payAll(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  expect(_key('order-pay-header'), findsOneWidget);
}

void main() {
  testWidgets('Schalter aus: nach "Bestellen" bleibt Anna angemeldet '
      '(wie 1.15.0)', (t) async {
    await _pump(t, logout: false);
    await _fillTable5(t);
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    expect(find.byType(PinScreen), findsNothing);
    expect(_loggedIn(t), isTrue);
  });

  testWidgets('Schalter an: nach "Bestellen" steht die PIN-Eingabe; die '
      'Runde ist gespeichert, der Küchenbon gedruckt', (t) async {
    final kitchen = await _pump(t);
    await _fillTable5(t);
    await _tap(t, 'place-order');
    expect(find.byType(PinScreen), findsOneWidget);
    expect(_loggedIn(t), isFalse);
    expect(_key('place-order-failed'), findsNothing);
    final rounds = await queryRows(t, 'SELECT * FROM order_lines');
    expect(rounds, hasLength(1));
    expect(kitchen.calls.where((c) => c.startsWith('ticket:')), hasLength(1));
  });

  testWidgets('an: Küchenbon scheitert: die PIN-Eingabe steht trotzdem; '
      'nach der Anmeldung zeigt die Übersicht "Küchenbon fehlt"', (t) async {
    final kitchen = await _pump(t);
    kitchen.next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _fillTable5(t);
    await _tap(t, 'place-order');
    expect(find.byType(PinScreen), findsOneWidget);

    await typePin(t, '1234');
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('table-tile-5'), 'Küchenbon fehlt'), findsOneWidget);
  });

  testWidgets('an: placeRound wirft: keine PIN-Eingabe, "Neu" ist noch da', (
    t,
  ) async {
    await _pump(t);
    (containerOf(t).read(orderRepositoryProvider) as _FailingOrders).fail =
        true;
    await _fillTable5(t);
    await _tap(t, 'place-order');
    expect(find.byType(PinScreen), findsNothing);
    expect(_loggedIn(t), isTrue);
    expect(_key('place-order-failed'), findsOneWidget);
    expect(_in(_key('new-lines'), 'Teigtaschen'), findsOneWidget);
  });

  testWidgets('an: zurück ohne "Bestellen": keine PIN-Eingabe', (t) async {
    await _pump(t);
    await _fillTable5(t);
    await _tap(t, 'back-to-tables');
    expect(_key('tables-screen'), findsOneWidget);
    expect(find.byType(PinScreen), findsNothing);
    expect(_loggedIn(t), isTrue);
  });

  testWidgets('an: ganz bezahlt: nach dem Schließen des Rückgelds steht die '
      'PIN-Eingabe', (t) async {
    await _pump(t, withTable5: true);
    await _payAll(t);
    await _tap(t, 'pay-cash');
    await _tap(t, 'given-3000');
    await _tap(t, 'finish-sale');
    // Das Rückgeld steht noch da: noch keine Abmeldung.
    expect(_key('change-done'), findsOneWidget);
    expect(find.byType(PinScreen), findsNothing);
    expect(_loggedIn(t), isTrue);

    await _tap(t, 'order-done');
    expect(find.byType(PinScreen), findsOneWidget);
    expect(_loggedIn(t), isFalse);
    expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.closed);
  });

  testWidgets('an: zum Teil bezahlt und zurück in die Bestellung: keine '
      'PIN-Eingabe', (t) async {
    await _pump(t, withTable5: true);
    final order = (await ordersOf(t).find(tisch5Id))!;
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    await _tap(t, 'split-table-${lineOfItem(order, 'cola').id}');
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(_key('next-bill'), findsOneWidget);
    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsOneWidget);
    expect(find.byType(PinScreen), findsNothing);
    await _tap(t, 'split-back');
    expect(find.byType(PinScreen), findsNothing);
    expect(_loggedIn(t), isTrue);
    expect(_key('order-panel'), findsOneWidget);
  });

  testWidgets('an: Kartenzahlung unklar: keine PIN-Eingabe', (t) async {
    await _pump(t, withTable5: true);
    terminalOf(t).next = const CardUnknown();
    await _payAll(t);
    await _tap(t, 'pay-card');
    expect(_key('unclear-card'), findsOneWidget);
    expect(find.byType(PinScreen), findsNothing);
    expect(_loggedIn(t), isTrue);
  });

  testWidgets('an: nach der Anmeldung des Chefs steht die Tischübersicht, '
      'nicht Annas Bestellung', (t) async {
    await _pump(t);
    await _fillTable5(t);
    await _tap(t, 'place-order');
    expect(find.byType(PinScreen), findsOneWidget);

    await typePin(t, '4711');
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('order-panel'), findsNothing);
    expect(_key('order-header'), findsNothing);
  });

  testWidgets('an, aber Imbiss: nie abgemeldet', (t) async {
    await _pump(t, kind: RegisterKind.imbiss);
    await tapItem(t, 'cola');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(await receiptCount(t), 1);
    await _tap(t, 'next-customer');
    expect(find.byType(PinScreen), findsNothing);
    expect(_loggedIn(t), isTrue);
  });
}
