// Ein Abend mit zwei Handgeräten und der Kassa, alle drei mit ihren echten
// Bildschirmen in einem Test (Stufe 4b-1, Task 16, Spec 6 Punkt 6, 7).
// Links die Kassa (Tablet quer), rechts Anna und Ben (Telefone hochkant),
// jede App mit eigener Datenbank; dazwischen die Zentrale des Tests über
// Leitungen im Speicher. Jeder Schritt ist ein Tipp; geprüft wird, was die
// Leute sehen (Tisch, Person, Betrag, Zeichen), dazu der Stand jedes
// Handgeräts gegen die Datenbank der Kassa und am Ende der Tagesabschluss
// gegen die Bons.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/login/pin_screen.dart' show PinCard;
import 'package:kassa/features/orders/tables_screen.dart' show TableTileMark;
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart';

const _kassa = Key('pane-kassa');
const _anna = Key('pane-anna');
const _ben = Key('pane-ben');
const _hands = [_anna, _ben];

String _who(Key pane) => switch (pane) {
  _kassa => 'Kassa',
  _anna => 'Handgerät Anna',
  _ => 'Handgerät Ben',
};

Finder _on(Key pane, Finder f) =>
    find.descendant(of: find.byKey(pane), matching: f);

Finder _k(Key pane, String key) => _on(pane, find.byKey(Key(key)));

/// Die Uhren laufen ein Stück, dann ruht jede Bewegung.
Future<void> _settle(WidgetTester t, [int ticks = 6]) async {
  for (var i = 0; i < ticks; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

/// Lässt die Uhren laufen, bis [check] gilt.
Future<void> _until(
  WidgetTester t,
  bool Function() check, {
  required String what,
  int steps = 300,
}) async {
  for (var i = 0; i < steps && !check(); i++) {
    await handheldTick(t);
  }
  expect(check(), isTrue, reason: 'kam nicht: $what');
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Key pane, String key) async {
  final f = _k(pane, key);
  expect(f, findsOneWidget, reason: '$key an ${_who(pane)}');
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await _settle(t);
}

ProviderContainer _c(WidgetTester t, Key pane) =>
    ProviderScope.containerOf(t.element(find.byKey(pane)));

/// Tippt die Ziffern einer PIN an dem Gerät [pane].
Future<void> _pin(WidgetTester t, Key pane, String pin) async {
  for (final d in pin.split('')) {
    await t.tap(_k(pane, 'key-$d'), warnIfMissed: false);
    await t.pump();
  }
}

/// Meldet [pin] am Handgerät [pane] an: die Tische stehen.
Future<void> _loginHandheld(WidgetTester t, Key pane, String pin) async {
  await _until(
    t,
    () => _c(t, pane).read(clientStateProvider).phase == LinkPhase.online &&
        _k(pane, 'handheld-pin').evaluate().isNotEmpty,
    what: '${_who(pane)} verbunden',
  );
  await _pin(t, pane, pin);
  await _until(
    t,
    () => _k(pane, 'handheld-tables').evaluate().isNotEmpty,
    what: '${_who(pane)} angemeldet',
  );
}

/// Der Chef meldet sich an der Kassa an: die Tischübersicht steht.
Future<void> _loginRegister(WidgetTester t) async {
  await _until(
    t,
    () => _on(_kassa, find.byType(PinCard)).evaluate().isNotEmpty,
    what: 'PIN an der Kassa',
  );
  await _pin(t, _kassa, chefPin);
  await _until(
    t,
    () => _k(_kassa, 'tables-screen').evaluate().isNotEmpty,
    what: 'Tische an der Kassa',
  );
}

/// Wählt am Handgerät die Kategorie von [itemId] und tippt den Artikel.
Future<void> _item(WidgetTester t, Key pane, String itemId) async {
  final cat = demo.catalog.item(itemId).categoryId;
  await _tap(t, pane, 'hh-cat-$cat');
  await _tap(t, pane, 'hh-item-$itemId');
}

/// Wartet, bis am Handgerät [pane] keine Taste mehr "Wird gesendet …" zeigt.
Future<void> _untilSent(WidgetTester t, Key pane) async {
  await t.pump();
  await _until(
    t,
    () => _on(pane, find.text('Wird gesendet …')).evaluate().isEmpty,
    what: 'Antwort an ${_who(pane)}',
  );
  await _settle(t, 10);
}

/// "Bestellen" am Handgerät: danach die Tische mit "Tisch n: bestellt.".
Future<void> _place(WidgetTester t, Key pane, int table) async {
  await _tap(t, pane, 'hh-place');
  await _untilSent(t, pane);
  await _until(
    t,
    () => _k(pane, 'handheld-tables').evaluate().isNotEmpty,
    what: 'Tische nach "Bestellen"',
  );
  expect(_on(pane, find.text('Tisch $table: bestellt.')), findsOneWidget);
}

/// Was der Kellner an der Kachel von Tisch [n] liest: Person, Betrag und
/// Zeichen (frei: leer).
Future<List<String>> _tileView(WidgetTester t, Key pane, int n) async {
  final key = pane == _kassa ? 'table-tile-$n' : 'hh-table-$n';
  final tile = _k(pane, key);
  expect(tile, findsOneWidget, reason: 'Tisch $n an ${_who(pane)}');
  await t.ensureVisible(tile);
  await t.pump();
  final texts = [
    for (final e in find
        .descendant(of: tile, matching: find.byType(Text))
        .evaluate())
      (e.widget as Text).data ?? '',
  ];
  final marks = [
    for (final e in find
        .descendant(of: tile, matching: find.byType(TableTileMark))
        .evaluate())
      (e.widget as TableTileMark).label,
  ];
  return [
    for (final s in texts)
      if (s.contains('€') || ['Anna', 'Ben', 'Chef'].contains(s)) s,
    for (final m in marks) 'Zeichen: $m',
  ]..sort();
}

/// Die offenen Tische an der Kassa (aus ihrer Datenbank).
Future<Map<int, Order>> _openTables(WidgetTester t, RegisterUnderTest r) async => {
  for (final o in await handheldRun(t, r.orders.openForHandhelds()))
    if (o.kind == OrderKind.table) o.number: o,
};

/// Nach einem Schritt: Jedes Handgerät hat den Stand der Datenbank der
/// Kassa (auch Runden und Gänge), und an allen drei Bildschirmen zeigt
/// jeder Tisch dieselbe Person, denselben Betrag und dieselben Zeichen wie
/// die Datenbank. Die Handgeräte stehen dazu auf den Tischen.
Future<void> _sameEverywhere(
  WidgetTester t,
  RegisterUnderTest r,
  String step, {
  List<Key> hands = _hands,
}) async {
  await handheldRun(t, r.untilPrinted());
  final want = jsonEncode(await handheldRun(t, r.freshContent()));
  for (final pane in hands) {
    for (var i = 0; i < 300; i++) {
      final m = _c(t, pane).read(mirrorProvider);
      if (m != null && jsonEncode(content(m)) == want) break;
      await handheldTick(t);
    }
    final m = _c(t, pane).read(mirrorProvider)!;
    expect(
      jsonEncode(content(m)),
      want,
      reason: '$step: Stand an ${_who(pane)}',
    );
  }
  await _settle(t);
  final open = await _openTables(t, r);
  final rounds = {
    for (final o in open.values) o.number: o.rounds.length,
  };
  for (final pane in hands) {
    final m = _c(t, pane).read(mirrorProvider)!;
    expect(
      {
        for (final o in m.orders)
          if (o.kind == OrderKind.table) o.number: o.rounds.length,
      },
      rounds,
      reason: '$step: Runden an ${_who(pane)}',
    );
  }
  for (var n = 1; n <= 12; n++) {
    final o = open[n];
    final register = await _tileView(t, _kassa, n);
    if (o == null) {
      expect(register, isEmpty, reason: '$step: Tisch $n frei an der Kassa');
    } else {
      expect(
        register,
        containsAll([o.ownerName, formatEuro(o.openCents)]),
        reason: '$step: Tisch $n an der Kassa',
      );
    }
    for (final pane in hands) {
      expect(
        await _tileView(t, pane, n),
        register,
        reason: '$step: Tisch $n an ${_who(pane)} wie an der Kassa',
      );
    }
  }
}

/// An der Kassa: die offene Bestellung "Zahlen", "Alles", bar passend,
/// "Fertig"; zurück in der Tischübersicht.
Future<void> _payAtRegister(WidgetTester t) async {
  await _tap(t, _kassa, 'pay-order');
  await _tap(t, _kassa, 'pay-all');
  await _tap(t, _kassa, 'pay-cash');
  await _tap(t, _kassa, 'finish-sale');
  await _tap(t, _kassa, 'order-done');
  expect(_k(_kassa, 'tables-screen'), findsOneWidget);
}

/// Tippt Ziffern (und Komma) an der Kassa.
Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_k(_kassa, d == ',' ? 'key-comma' : 'key-$d'));
    await t.pump();
  }
  await t.pumpAndSettle();
}

/// Der Chef schließt an der Kassa den Tag ab: Wechselgeld 0, das Soll
/// gezählt, 0 in der Lade.
Future<void> _closeDay(WidgetTester t) async {
  await _tap(t, _kassa, 'tab-Abschluss');
  if (_k(_kassa, 'set-float').evaluate().isNotEmpty) {
    await _keys(t, '0');
    await _tap(t, _kassa, 'set-float');
  }
  final expected = t.widget<Text>(_k(_kassa, 'expected-cash')).data!;
  await _keys(t, expected.replaceAll(RegExp(r'[^0-9,]'), ''));
  await _tap(t, _kassa, 'count-next');
  await _keys(t, '0');
  await _tap(t, _kassa, 'close-day');
  expect(_on(_kassa, find.text('Der Tag ist abgeschlossen.')), findsOneWidget);
}

/// Der Tagesabschluss der Kassa gegen ihre Bons: Anzahl, Umsatz und Bargeld
/// wie die Summe der Bons in der Datenbank; jede Bestellung [orderIds] ist
/// zu, und ihre Bons ergeben genau ihre Zeilen.
Future<void> _expectCloseMatchesReceipts(
  WidgetTester t,
  RegisterUnderTest r,
  List<String> orderIds,
) async {
  final day = (await handheldRun(
    t,
    r.container.read(dayRepositoryProvider).lastClosedSummary(),
  ))!;
  final receipts = await handheldRun(
    t,
    r.db.customSelect(
      "SELECT id, order_id, total_cents FROM receipts WHERE kind = 'sale' "
      'ORDER BY number',
    ).get(),
  );
  expect(receipts, hasLength(orderIds.length));
  final total = receipts.fold<int>(
    0,
    (s, row) => s + row.read<int>('total_cents'),
  );
  expect(day.receiptCount, receipts.length);
  expect(day.revenueCents, total);
  expect(day.cashRevenueCents, total);
  expect(day.expectedCashCents, total);
  expect(day.openOrderCount, 0);
  expect(day.day.isOpen, isFalse);
  for (final id in orderIds) {
    final o = (await handheldRun(t, r.orders.find(id)))!;
    expect(o.state, OrderState.closed, reason: id);
    final ordered = o.lines.fold<int>(
      0,
      (s, l) =>
          s + (l.orderedQuantity - l.cancelledQuantity) * l.unitTotalCents,
    );
    final billed = receipts
        .where((row) => row.read<String?>('order_id') == id)
        .fold<int>(0, (s, row) => s + row.read<int>('total_cents'));
    expect(billed, ordered, reason: 'Bons von $id');
  }
}

/// Tippt an der Kassa einen Artikel (die Kategorie zuerst).
Future<void> _registerItem(WidgetTester t, String itemId) async {
  final cat = demo.catalog.item(itemId).categoryId;
  await _tap(t, _kassa, 'cat-$cat');
  await _tap(t, _kassa, 'item-$itemId');
}

/// "Neu" an der Kassa: Artikel und Menge.
Map<String, int> _registerNew(WidgetTester t) => {
  for (final l in _c(t, _kassa).read(cartProvider).lines)
    l.item.id: l.quantity,
};

/// "Neu" am Handgerät [pane] an Tisch [n]: Artikel und Menge.
Map<String, int> _handheldNew(WidgetTester t, Key pane, int n) => {
  for (final l
      in _c(t, pane).read(handheldDraftsProvider).drafts.value['table:$n']?.cart
              .lines ??
          const [])
    l.item.id: l.quantity,
};

void main() {
  testWidgets(
    'zwei Handgeräte und die Kassa mit ihren echten Bildschirmen in einem '
    'Test: Anna bestellt Tisch 5 am Handgerät, der Chef sieht ihn an der '
    'Kassa und kassiert; Ben bestellt Tisch 6, ruft Gang 2 ab, wechselt an '
    'Tisch 8, übergibt an Anna; nach jedem Schritt zeigen alle drei '
    'Bildschirme denselben Stand; am Ende stimmt der Tagesabschluss mit den '
    'Bons',
    (t) async {
      final r = await startRegisterWithScreens(t);
      final panes = [
        registerPane(r),
        await handheldPane(t, r, key: _anna),
        await handheldPane(t, r, key: _ben),
      ];
      await pumpDevices(t, panes);
      await _loginRegister(t);
      await _loginHandheld(t, _anna, annaPin);
      await _loginHandheld(t, _ben, benPin);
      await _sameEverywhere(t, r, 'Beginn');

      // Anna bestellt an Tisch 5.
      await _tap(t, _anna, 'hh-table-5');
      await _item(t, _anna, 'teigtaschen');
      await _item(t, _anna, 'cola');
      await _item(t, _anna, 'cola');
      await _place(t, _anna, 5);
      await _sameEverywhere(t, r, 'Anna bestellt Tisch 5');
      final t5 = (await _openTables(t, r))[5]!;
      expect(t5.ownerName, 'Anna');
      expect(t5.rounds, hasLength(1));

      // Der Chef sieht Tisch 5 an der Kassa und kassiert bar.
      await _tap(t, _kassa, 'table-tile-5');
      expect(_on(_kassa, find.textContaining('Tisch 5')), findsWidgets);
      expect(_on(_kassa, find.text('Teigtaschen')), findsWidgets);
      await _payAtRegister(t);
      await _sameEverywhere(t, r, 'Chef kassiert Tisch 5');
      expect(
        (await handheldRun(t, r.orders.find(t5.id)))!.state,
        OrderState.closed,
      );

      // Ben bestellt an Tisch 6: Teigtaschen im 1. Gang, Pommes im 2.
      await _tap(t, _ben, 'hh-table-6');
      await _item(t, _ben, 'teigtaschen');
      await _tap(t, _ben, 'hh-new-open');
      await _tap(t, _ben, 'hh-next-course');
      await _tap(t, _ben, 'hh-new-close');
      await _item(t, _ben, 'pommes');
      await _place(t, _ben, 6);
      await _sameEverywhere(t, r, 'Ben bestellt Tisch 6');
      expect(
        await _tileView(t, _kassa, 6),
        contains(startsWith('Zeichen: ')),
        reason: 'Gang 2 wartet',
      );

      // Ben ruft Gang 2 ab.
      await _tap(t, _ben, 'hh-table-6');
      await _tap(t, _ben, 'hh-tab-ordered');
      await _tap(t, _ben, 'hh-call-course');
      await _untilSent(t, _ben);
      await _tap(t, _ben, 'handheld-order-back');
      await _sameEverywhere(t, r, 'Ben ruft Gang 2 ab');
      expect((await _openTables(t, r))[6]!.courseCalled, 2);

      // Ben wechselt an Tisch 8.
      await _tap(t, _ben, 'hh-table-6');
      await _tap(t, _ben, 'hh-more');
      await _tap(t, _ben, 'hh-more-move');
      await _tap(t, _ben, 'hh-move-8');
      await _untilSent(t, _ben);
      expect(_on(_ben, find.text('Tisch 8 · Ben')), findsOneWidget);
      await _tap(t, _ben, 'handheld-order-back');
      await _sameEverywhere(t, r, 'Ben wechselt an Tisch 8');
      expect((await _openTables(t, r)).keys, [8]);

      // Ben übergibt Tisch 8 an Anna.
      await _tap(t, _ben, 'hh-table-8');
      await _tap(t, _ben, 'hh-more');
      await _tap(t, _ben, 'hh-more-hand-over');
      await _tap(t, _ben, 'hand-over-to-${r.anna.id}');
      await _untilSent(t, _ben);
      expect(_on(_ben, find.text('Tisch 8 gehört jetzt Anna.')), findsOneWidget);
      if (_k(_ben, 'handheld-order').evaluate().isNotEmpty) {
        await _tap(t, _ben, 'handheld-order-back');
      }
      // "Rückgängig" geht nach sieben Sekunden weg.
      await t.pump(const Duration(seconds: 8));
      await _sameEverywhere(t, r, 'Ben übergibt an Anna');
      final t8 = (await _openTables(t, r))[8]!;
      expect(t8.ownerName, 'Anna');

      // Der Chef kassiert Tisch 8 und schließt den Tag ab.
      await _tap(t, _kassa, 'table-tile-8');
      await _payAtRegister(t);
      await _sameEverywhere(t, r, 'Chef kassiert Tisch 8');
      await _closeDay(t);
      await _expectCloseMatchesReceipts(t, r, [t5.id, t8.id]);

      expect(_c(t, _anna).read(handheldDraftsProvider).drafts.value, isEmpty);
      expect(_c(t, _ben).read(handheldDraftsProvider).drafts.value, isEmpty);
      expect(t.takeException(), isNull);
      await endDevices(t, r, panes);
    },
  );

  testWidgets(
    'Anna hat Tisch 5 am Handgerät offen, der Chef hat ihn an der Kassa '
    'offen: beide bestellen; zwei Runden, "Neu" des anderen bleibt je '
    'unberührt',
    (t) async {
      final r = await startRegisterWithScreens(t);
      final panes = [registerPane(r), await handheldPane(t, r, key: _anna)];
      await pumpDevices(t, panes);
      await _loginRegister(t);
      await _loginHandheld(t, _anna, annaPin);

      // Beide öffnen den freien Tisch 5 und legen etwas in "Neu".
      await _tap(t, _anna, 'hh-table-5');
      await _item(t, _anna, 'teigtaschen');
      await _tap(t, _kassa, 'table-tile-5');
      await _registerItem(t, 'cola');
      await _registerItem(t, 'cola');
      expect(_registerNew(t), {'cola': 2});

      // Anna bestellt zuerst: die Kassa zeigt ihre Runde unter "Bestellt",
      // ihr eigenes "Neu" bleibt.
      await _place(t, _anna, 5);
      await handheldRun(t, r.untilPrinted());
      await _settle(t, 10);
      expect(_on(_kassa, find.text('Teigtaschen')), findsWidgets);
      expect(_registerNew(t), {'cola': 2}, reason: '"Neu" an der Kassa');

      // Anna öffnet Tisch 5 wieder und legt Edamame in "Neu".
      await _tap(t, _anna, 'hh-table-5');
      await _item(t, _anna, 'edamame');
      expect(_handheldNew(t, _anna, 5), {'edamame': 1});

      // Der Chef bestellt: die zweite Runde hängt an derselben Bestellung.
      await _tap(t, _kassa, 'place-order');
      expect(_k(_kassa, 'tables-screen'), findsOneWidget);
      await handheldRun(t, r.untilPrinted());
      await _settle(t, 10);
      expect(_handheldNew(t, _anna, 5), {'edamame': 1}, reason: '"Neu" am Handgerät');
      expect(_on(_anna, find.text('1 Artikel')), findsOneWidget);

      final open = await _openTables(t, r);
      expect(open.keys, [5]);
      final o = open[5]!;
      // Der Entwurf der Kassa hat Tisch 5 schon vor Annas Runde besetzt:
      // zuständig ist, wer ihn dort geöffnet hat (Spec 5.5).
      expect(o.ownerName, 'Chef');
      expect(o.rounds, hasLength(2));
      expect(
        [for (final round in o.rounds) {
          for (final l in round.lines) l.snapshot.itemId: l.orderedQuantity,
        }],
        [
          {'teigtaschen': 1},
          {'cola': 2},
        ],
      );
      expect(
        (await handheldRun(t, r.db.select(r.db.kitchenSlipRows).get()))
            .where((s) => s.orderId == o.id)
            .map((s) => s.eventSeq)
            .toSet(),
        hasLength(2),
        reason: 'ein Küchenbon je Runde',
      );

      // Anna sieht die zweite Runde unter "Bestellt"; ihr "Neu" bleibt.
      await _tap(t, _anna, 'hh-tab-ordered');
      expect(_on(_anna, find.text('Cola 0,33 l')), findsOneWidget);
      expect(_handheldNew(t, _anna, 5), {'edamame': 1});
      await _tap(t, _anna, 'handheld-order-back');
      await _sameEverywhere(t, r, 'zwei Runden', hands: const [_anna]);
      expect(t.takeException(), isNull);
      await endDevices(t, r, panes);
    },
  );
}
