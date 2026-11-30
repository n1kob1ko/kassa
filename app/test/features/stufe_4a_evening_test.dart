// Stufe 4a, Task 11 (Spec 5): ganze Abläufe über die echten Bildschirme. Ein
// Abend mit zwei Personen (Anna, Chef): Tische öffnen, übergeben,
// "Rückgängig", kassieren, stornieren, beide Abrechnungen, und am Ende ist die
// Summe der Personen gleich dem Tagesabschluss. Dann derselbe Abend mit
// "Nur wer zuständig ist" und "Nach jeder Bestellung abmelden", und der
// Tagesabschluss mit offenen Tischen von Anna.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff_settlement.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/login/pin_screen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(String row, String text) =>
    find.descendant(of: _key(row), matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

const _annaPin = '1234';
const _chefPin = '4711';

/// Meldet die Person mit [pin] an: über den Knopf mit dem Namen und die
/// PIN-Eingabe, wie an der Kassa. Ist sie schon angemeldet, tut es nichts;
/// steht die PIN-Eingabe schon da (nach "Abmelden"), tippt es nur die PIN.
Future<void> _as(WidgetTester t, String pin) async {
  final want = pin == _chefPin ? 'Chef' : 'Anna';
  final me = containerOf(t).read(sessionProvider);
  if (me?.name == want) return;
  if (me != null) await _tap(t, 'staff');
  expect(find.byType(PinScreen), findsOneWidget);
  await typePin(t, pin);
  await t.pumpAndSettle();
  expect(containerOf(t).read(sessionProvider)?.name, want);
  if (_key('tab-Kassa').evaluate().isNotEmpty) await _tap(t, 'tab-Kassa');
}

/// Nach "Bestellen" und nach ganz bezahlt: mit dem Schalter steht die
/// PIN-Eingabe, ohne ihn bleibt die Person angemeldet.
void _expectLogoutState(WidgetTester t, {required bool strict}) {
  expect(
    find.byType(PinScreen),
    strict ? findsOneWidget : findsNothing,
    reason: strict ? 'abgemeldet' : 'angemeldet',
  );
  expect(
    containerOf(t).read(sessionProvider) == null,
    strict,
    reason: 'Sitzung',
  );
}

/// Der angemeldete Mensch öffnet Tisch [n] und boniert [items]: danach steht
/// die Übersicht (oder die PIN-Eingabe).
Future<void> _open(
  WidgetTester t,
  int n,
  List<String> items, {
  required bool strict,
}) async {
  await _tap(t, 'table-tile-$n');
  for (final id in items) {
    await tapItem(t, id);
    await t.pumpAndSettle();
  }
  await _tap(t, 'place-order');
  _expectLogoutState(t, strict: strict);
}

/// Tisch [n] ganz bar bezahlen; danach "Fertig" (Rückgeld schließen).
Future<void> _payCash(
  WidgetTester t,
  int n, {
  required bool strict,
}) async {
  await _tap(t, 'table-tile-$n');
  await _tap(t, 'pay-order');
  if (_key('pay-all').evaluate().isNotEmpty) await _tap(t, 'pay-all');
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  // Das Rückgeld steht noch da: noch keine Abmeldung.
  expect(find.byType(PinScreen), findsNothing);
  await _tap(t, 'order-done');
  _expectLogoutState(t, strict: strict);
}

/// Tisch [n] ganz mit Karte bezahlen, das Trinkgeld macht die Zahlung auf
/// 10,00 €.
Future<void> _payCard(
  WidgetTester t,
  int n, {
  required bool strict,
}) async {
  await _tap(t, 'table-tile-$n');
  await _tap(t, 'pay-order');
  if (_key('pay-all').evaluate().isNotEmpty) await _tap(t, 'pay-all');
  await _tap(t, 'pay-card');
  await _tap(t, 'tip-pays-1000');
  await _tap(t, 'tip-go');
  expect(find.byType(PinScreen), findsNothing);
  await _tap(t, 'order-done');
  _expectLogoutState(t, strict: strict);
}

/// Tisch [n] über "Mehr" an [toPin] übergeben; danach steht die Übersicht,
/// die Meldung und "Rückgängig", und nie die PIN-Eingabe.
Future<void> _handOver(WidgetTester t, int n, String toPin) async {
  final to = await staffOf(t, toPin);
  await _tap(t, 'table-tile-$n');
  await _tap(t, 'order-more');
  await _tap(t, 'order-more-hand-over');
  await _tap(t, 'hand-over-to-${to.id}');
  expect(_key('tables-screen'), findsOneWidget);
  expect(_key('hand-over-toast'), findsOneWidget);
  expect(find.byType(PinScreen), findsNothing);
}

/// Die Kennung der Bestellung an Tisch [n]; die Kassa vergibt sie selbst.
Future<String> _idOfTable(WidgetTester t, int n) async =>
    (await queryRows(
          t,
          "SELECT id FROM orders WHERE number = $n AND kind = 'table'",
        ))
        .single['id']!
        as String;

Future<String> _ownerOf(WidgetTester t, int n) async =>
    (await ordersOf(t).find(await _idOfTable(t, n)))!.ownerName;

/// Der Bon der Bestellung an Tisch [n] (die Nummer des Bons).
Future<int> _receiptOfTable(WidgetTester t, int n) async =>
    (await queryRows(
          t,
          'SELECT r.number AS number FROM receipts r JOIN orders o '
          "ON o.id = r.order_id WHERE o.number = $n AND o.kind = 'table' "
          "AND r.kind = 'sale'",
        ))
        .single['number']!
        as int;

/// Die Zeilen eines Blatts "Abrechnung" lesen, wie sie am Bildschirm stehen.
void _expectSheet(
  WidgetTester t,
  StaffSettlement s, {
  required bool voidedRow,
  required bool openRow,
}) {
  expect(_in('settlement-receipts', '${s.receiptCount}'), findsOneWidget);
  expect(_in('settlement-cash', formatEuro(s.cashCents)), findsOneWidget);
  expect(_in('settlement-card', formatEuro(s.cardCents)), findsOneWidget);
  expect(_in('settlement-voucher', formatEuro(s.voucherCents)), findsOneWidget);
  expect(_in('settlement-total', formatEuro(s.totalCents)), findsOneWidget);
  expect(_in('settlement-tip', formatEuro(s.cardTipCents)), findsOneWidget);
  expect(
    _key('settlement-voided'),
    voidedRow ? findsOneWidget : findsNothing,
  );
  if (voidedRow) {
    expect(
      _in('settlement-voided', formatEuro(s.voidedCents)),
      findsOneWidget,
    );
  }
  expect(_key('settlement-open'), openRow ? findsOneWidget : findsNothing);
  expect(
    textOf(t, const Key('settlement-cash-due-amount')),
    formatEuro(settlementCashDue(s, tipPayoutCash: false)),
  );
}

/// Der ganze Abend. [strict]: "Nur wer zuständig ist" und "Nach jeder
/// Bestellung abmelden". Anna: Tisch 3 (Cola, Teigtaschen), Tisch 7 (Cola,
/// Teigtaschen), Tisch 9 (Cola). Chef: Tisch 5 (Teigtaschen).
Future<void> _evening(WidgetTester t, {required bool strict}) async {
  await pumpRestaurant(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      cardTipEnabled: true,
      tableAccess: strict ? TableAccess.own : TableAccess.all,
      logoutAfterOrder: strict,
    ),
  );
  final anna = await staffOf(t, _annaPin);
  final chef = await staffOf(t, _chefPin);

  // Anna und Chef öffnen Tische.
  await _open(t, 3, ['cola', 'teigtaschen'], strict: strict);
  await _as(t, _annaPin);
  await _open(t, 7, ['cola', 'teigtaschen'], strict: strict);
  await _as(t, _annaPin);
  await _open(t, 9, ['cola'], strict: strict);
  await _as(t, _chefPin);
  await _open(t, 5, ['teigtaschen'], strict: strict);
  await _as(t, _annaPin);
  expect(_key('tables-filter'), findsOneWidget);

  // Anna übergibt Tisch 3 an den Chef, "Rückgängig", wieder an den Chef.
  await _handOver(t, 3, _chefPin);
  expect(await _ownerOf(t, 3), 'Chef');
  await _tap(t, 'undo');
  expect(await _ownerOf(t, 3), 'Anna');
  expect(_key('hand-over-toast'), findsNothing);
  await _handOver(t, 3, _chefPin);
  expect(await _ownerOf(t, 3), 'Chef');
  final events = await ordersOf(t).events(await _idOfTable(t, 3));
  expect(
    events.where((e) => e.kind == OrderEventKind.handedOver),
    hasLength(3),
  );
  expect(events.map((e) => e.seq), [
    for (var i = 1; i <= events.length; i++) i,
  ]);

  if (strict) {
    // Der Tisch gehört jetzt dem Chef: Anna kommt nicht hinein.
    await _tap(t, 'table-tile-3');
    expect(_key('tables-not-yours'), findsOneWidget);
    expect(_key('tables-screen'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
  }

  // Anna kassiert Tisch 7 mit Karte (Trinkgeld 0,35 €) und Tisch 9 bar.
  await _payCard(t, 7, strict: strict);
  await _as(t, _annaPin);
  await _payCash(t, 9, strict: strict);

  // Chef kassiert Tisch 3 bar.
  await _as(t, _chefPin);
  await _payCash(t, 3, strict: strict);
  expect(await _receiptOfTable(t, 7), 1);
  expect(await _receiptOfTable(t, 9), 2);
  expect(await _receiptOfTable(t, 3), 3);

  // Chef storniert Annas Bon (Tisch 9, Nr. 2).
  await _as(t, _chefPin);
  await _tap(t, 'tab-Bons');
  await _tap(t, 'receipt-2');
  await _tap(t, 'void-receipt');
  await _tap(t, 'confirm-void');
  expect(find.textContaining('Storniert von Chef'), findsOneWidget);

  // Annas Abrechnung, wie Anna sie sieht.
  await _tap(t, 'tab-Kassa');
  await _as(t, _annaPin);
  await _tap(t, 'tab-Bons');
  await _tap(t, 'bons-my-settlement');
  final settlements = await containerOf(t)
      .read(settlementRepositoryProvider)
      .today();
  final annaSettlement = settlements.singleWhere((s) => s.staffId == anna.id);
  final chefSettlement = settlements.singleWhere((s) => s.staffId == chef.id);
  _expectSheet(t, annaSettlement, voidedRow: true, openRow: true);
  // Das Storno zieht bei Anna ab, nicht beim Chef: Bar 0, Karte 9,65 €.
  expect(annaSettlement.receiptCount, 1);
  expect(annaSettlement.cashCents, 0);
  expect(annaSettlement.cardCents, 650 + 315);
  expect(annaSettlement.cardTipCents, 35);
  expect(annaSettlement.voidCount, 1);
  expect(annaSettlement.voidedCents, 315);
  // Das Storno öffnet Tisch 9 wieder (Annas Tisch, Cola offen).
  expect(annaSettlement.openCount, 1);
  expect(annaSettlement.openCents, 315);
  expect(find.textContaining('Chef ·'), findsNothing);
  await _tap(t, 'settlement-back');

  // Chefs Abrechnung (er sieht beide im Abschluss).
  await _as(t, _chefPin);
  await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
  await _tap(t, 'tab-Abschluss');
  expect(_key('close-staff-card'), findsOneWidget);
  await _tap(t, 'close-staff-${chef.id}');
  _expectSheet(t, chefSettlement, voidedRow: false, openRow: true);
  expect(chefSettlement.cashCents, 315 + 650);
  expect(chefSettlement.receiptCount, 1);
  expect(chefSettlement.openCount, 1);
  expect(chefSettlement.openCents, 650);
  await _tap(t, 'settlement-back');
  await _tap(t, 'close-staff-${anna.id}');
  _expectSheet(t, annaSettlement, voidedRow: true, openRow: true);
  await _tap(t, 'settlement-back');

  // Summe aller Personen = Tagesabschluss.
  final day = (await containerOf(t).read(dayRepositoryProvider).summary())!;
  int sum(int Function(StaffSettlement s) f) => settlements.fold(0, (a, s) => a + f(s));
  expect(sum((s) => s.receiptCount), day.receiptCount);
  expect(sum((s) => s.cashCents), day.cashRevenueCents);
  expect(sum((s) => s.cardCents), day.cardRevenueCents);
  expect(sum((s) => s.voucherCents), day.voucherPaidCents);
  expect(sum((s) => s.cardTipCents), day.cardTipCents);
  expect(sum((s) => s.voidCount), day.voidCount);
  expect(sum((s) => s.voidedCents), day.voidedCents);
  expect(day.cashRevenueCents, 315 + 650);
  expect(day.cardRevenueCents, 650 + 315);
  expect(day.receiptCount, 2);
  expect(day.openOrderCount, 2);
  expect(sum((s) => s.openCount), day.openOrderCount);
  expect(sum((s) => s.openCents), day.openOrderCents);
  // Die Zahlen des Abschlusses am Bildschirm sind dieselben.
  expect(
    textOf(t, const Key('expected-cash')),
    formatEuro(15000 + day.cashRevenueCents),
  );
  expect(t.takeException(), isNull);
}

void main() {
  testWidgets('ein Abend: Anna und Chef öffnen Tische, Anna übergibt Tisch 3, '
      'Rückgängig, übergibt wieder, Chef kassiert Tisch 3 bar, Anna kassiert '
      'Tisch 7 mit Karte und Trinkgeld, Chef storniert Annas Bon; beide '
      'Abrechnungen; Summe = Tagesabschluss', (t) async {
    await _evening(t, strict: false);
  });

  testWidgets('derselbe Abend mit "Nur wer zuständig ist" und "Nach jeder '
      'Bestellung abmelden"', (t) async {
    await _evening(t, strict: true);
  });

  testWidgets('Tagesabschluss mit Tischen von Anna offen: der vorhandene '
      'Hinweis steht, "Mitarbeiter heute" zeigt Annas offene Tische', (
    t,
  ) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t, _annaPin);
    final chef = await staffOf(t, _chefPin);
    await _open(t, 3, ['cola', 'teigtaschen'], strict: false);
    await _open(t, 4, ['cola'], strict: false);
    await _as(t, _chefPin);
    await _open(t, 5, ['cola'], strict: false);
    await _payCash(t, 5, strict: false);
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await _tap(t, 'tab-Abschluss');

    // Der Hinweis aus Stufe 2: zwei Bestellungen bleiben offen.
    expect(
      textOf(t, const Key('close-open-orders-hint')),
      '2 Bestellungen bleiben offen und stehen morgen wieder da.',
    );
    expect(
      find.descendant(
        of: _key('close-open-orders'),
        matching: find.text(formatEuro(315 + 650 + 315)),
      ),
      findsOneWidget,
    );
    // "Mitarbeiter heute": Anna hat nur offene Tische, keinen Bon.
    expect(_key('close-staff-card'), findsOneWidget);
    expect(_key('close-staff-${anna.id}'), findsOneWidget);
    await _tap(t, 'close-staff-${anna.id}');
    expect(_in('settlement-open', '2 Tische'), findsOneWidget);
    expect(
      _in('settlement-open', formatEuro(315 + 650 + 315)),
      findsOneWidget,
    );
    expect(_in('settlement-receipts', '0'), findsOneWidget);
    expect(_in('settlement-cash', formatEuro(0)), findsOneWidget);
    await _tap(t, 'settlement-back');

    // Die Summe der Personen ist der Tagesabschluss (nur der Chef kassierte).
    final settlements = await containerOf(t)
        .read(settlementRepositoryProvider)
        .today();
    final day = (await containerOf(t).read(dayRepositoryProvider).summary())!;
    expect(
      settlements.fold<int>(0, (a, s) => a + s.cashCents),
      day.cashRevenueCents,
    );
    expect(settlements.singleWhere((s) => s.staffId == chef.id).openCount, 0);
    expect(day.openOrderCount, 2);
    expect(t.takeException(), isNull);

    // Abschließen geht; die Tische bleiben Annas.
    await tapKeys(t, '1 5 3 , 1 5');
    await _tap(t, 'count-next');
    await tapKeys(t, '1 5 0');
    await _tap(t, 'close-day');
    expect(_key('to-kassa'), findsOneWidget);
    expect(await _ownerOf(t, 3), 'Anna');
    expect(await _ownerOf(t, 4), 'Anna');
    for (final n in [3, 4]) {
      final o = await ordersOf(t).find(await _idOfTable(t, n));
      expect(o!.state, OrderState.open, reason: 'Tisch $n');
    }
  });
}
