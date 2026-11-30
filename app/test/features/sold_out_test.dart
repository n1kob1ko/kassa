// Ausverkauft (Stufe 3a, Task 10, Spec 5.3): ein langer Tipp auf eine
// Artikeltaste sperrt den Artikel für heute; die Sperre zeigt sich an der
// Kachel, in "Artikel", beim Storno und im Abschluss.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/sold_out_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/ui/app_toggle.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/close_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

SoldOutRepository _soldOut(WidgetTester t) =>
    containerOf(t).read(soldOutRepositoryProvider);

/// Die gesperrten Artikel, wie die Datenbank sie hält.
Future<Set<String>> _blocked(WidgetTester t) async => {
  for (final r in await queryRows(t, 'SELECT item_id FROM sold_out_items'))
    r['item_id']! as String,
};

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Wählt die Kategorie des Artikels und hält die Taste gedrückt.
Future<void> _longPress(WidgetTester t, String id) async {
  await t.tap(_key('cat-${catalog.item(id).categoryId}'));
  await t.pump();
  await t.longPress(_key('item-$id'));
  await t.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester t) async {
  await t.tapAt(const Offset(4, 4));
  await t.pumpAndSettle();
}

Finder _label(String id) => _key('sold-out-label-$id');

/// Die Kachel zeigt "Ausverkauft" und ist wie "Nicht im Verkauf" abgeblendet.
void _expectSoldOutTile(WidgetTester t, String id) {
  final tile = _key('item-$id');
  expect(
    find.descendant(of: tile, matching: find.text('Ausverkauft')),
    findsOneWidget,
  );
  expect(_label(id), findsOneWidget);
  final opacity = t.widget<Opacity>(
    find.descendant(of: tile, matching: find.byType(Opacity)).first,
  );
  expect(opacity.opacity, KassaTokens.disabledOpacity);
}

void _expectNormalTile(WidgetTester t, String id) {
  final tile = _key('item-$id');
  expect(
    find.descendant(of: tile, matching: find.text('Ausverkauft')),
    findsNothing,
  );
  expect(_label(id), findsNothing);
  expect(
    find.descendant(of: tile, matching: find.byType(Opacity)),
    findsNothing,
  );
}

bool _toggleOn(WidgetTester t, String key) =>
    t.widget<AppToggle>(_key(key)).value;

/// Schreibt die Sperre erst, wenn [gate] offen ist: die Datenbank ist gerade
/// beschäftigt.
class _SlowSoldOut extends SoldOutRepository {
  _SlowSoldOut(super.db, super.clock, this.gate);

  final Completer<void> gate;

  @override
  Future<void> mark(String itemId, {required Staff staff}) async {
    await gate.future;
    return super.mark(itemId, staff: staff);
  }
}

Future<Order> _tisch(WidgetTester t, int n) =>
    tableOrder(ordersOf(t), number: n);

/// Die Kassa als Restaurant mit Tisch [n] (Cola und Teigtaschen bestellt),
/// der Tisch ist geöffnet.
Future<Order> _openTable(WidgetTester t, int n) async {
  await pumpRestaurant(t);
  final order = await _tisch(t, n);
  await t.pumpAndSettle();
  await _tap(t, 'table-tile-$n');
  return order;
}

void main() {
  testWidgets('langer Tipp auf Bowl → Blatt → "Heute ausverkauft": Kachel grau '
      'mit "Ausverkauft", Tipp boniert nichts', (t) async {
    await pumpKassa(t);
    await _longPress(t, 'huhn-bowl');
    expect(_key('sold-out-sheet'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('sold-out-sheet'),
        matching: find.text('Huhn Bowl'),
      ),
      findsOneWidget,
    );
    expect(_key('sold-out-clear'), findsNothing);
    expect(
      find.descendant(
        of: _key('sold-out-mark'),
        matching: find.text('Heute ausverkauft'),
      ),
      findsOneWidget,
    );

    await _tap(t, 'sold-out-mark');
    expect(_key('sold-out-sheet'), findsNothing);
    expect(await _blocked(t), {'huhn-bowl'});
    _expectSoldOutTile(t, 'huhn-bowl');
    // Die anderen Kacheln bleiben, wie sie sind.
    _expectNormalTile(t, 'tofu-bowl');
    // Der Name sitzt auf der gesperrten Kachel wie auf der daneben.
    Offset nameInTile(String id, String name) {
      final tile = _key('item-$id');
      return t.getTopLeft(
            find.descendant(of: tile, matching: find.text(name)),
          ) -
          t.getTopLeft(tile);
    }

    expect(
      nameInTile('huhn-bowl', 'Huhn Bowl'),
      nameInTile('tofu-bowl', 'Tofu Bowl'),
    );

    // Ein Tipp boniert nichts: auch das Zusammenstellen öffnet sich nicht.
    await t.tap(_key('item-huhn-bowl'));
    await t.pumpAndSettle();
    expect(cartOf(t).lines, isEmpty);
    expect(_key('builder-huhn-bowl'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Blatt daneben geschlossen, während die Sperre schreibt: die '
      'Kassa bleibt da, die Sperre gilt', (t) async {
    final gate = Completer<void>();
    await pumpKassa(
      t,
      overrides: [
        ...await memoryOverrides(),
        soldOutRepositoryProvider.overrideWith(
          (ref) => _SlowSoldOut(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            gate,
          ),
        ),
      ],
    );
    await _longPress(t, 'cola');
    expect(_key('sold-out-sheet'), findsOneWidget);
    await t.tap(_key('sold-out-mark'));
    await t.pump();
    // Nichts geschieht sichtbar: die Person tippt daneben.
    await _closeSheet(t);
    expect(_key('sold-out-sheet'), findsNothing);
    expect(_key('item-cola'), findsOneWidget);

    // Jetzt ist die Datenbank fertig.
    gate.complete();
    await t.pumpAndSettle();
    expect(_key('item-cola'), findsOneWidget, reason: 'Kassa noch da');
    expect(_key('item-grid'), findsOneWidget);
    expect(await _blocked(t), {'cola'});
    _expectSoldOutTile(t, 'cola');
    expect(t.takeException(), isNull);
  });

  testWidgets('langer Tipp boniert nicht; kurzer Tipp boniert wie bisher', (
    t,
  ) async {
    await pumpKassa(t);
    await _longPress(t, 'cola');
    expect(_key('sold-out-sheet'), findsOneWidget);
    expect(cartOf(t).lines, isEmpty);
    await _closeSheet(t);
    expect(_key('sold-out-sheet'), findsNothing);
    expect(cartOf(t).lines, isEmpty);
    expect(await _blocked(t), isEmpty);

    // Der kurze Tipp: sofort, ohne das Blatt.
    await t.tap(_key('item-cola'));
    await t.pump();
    expect(cartOf(t).lines.single.quantity, 1);
    expect(_key('sold-out-sheet'), findsNothing);
  });

  testWidgets('gesperrte Bowl: langer Tipp → "Wieder da": Kachel wie vorher', (
    t,
  ) async {
    await pumpKassa(t);
    await t.tap(_key('cat-bowls'));
    await t.pumpAndSettle();
    final before = t.getSize(_key('item-huhn-bowl'));
    await _longPress(t, 'huhn-bowl');
    await _tap(t, 'sold-out-mark');
    _expectSoldOutTile(t, 'huhn-bowl');

    await _longPress(t, 'huhn-bowl');
    expect(_key('sold-out-mark'), findsNothing);
    expect(
      find.descendant(
        of: _key('sold-out-clear'),
        matching: find.text('Wieder da'),
      ),
      findsOneWidget,
    );
    await _tap(t, 'sold-out-clear');
    expect(_key('sold-out-sheet'), findsNothing);
    expect(await _blocked(t), isEmpty);
    _expectNormalTile(t, 'huhn-bowl');
    expect(
      find.descendant(
        of: _key('item-huhn-bowl'),
        matching: find.text(formatEuro(huhnBowl.priceCents)),
      ),
      findsOneWidget,
    );
    expect(t.getSize(_key('item-huhn-bowl')), before);

    // Wieder da: ein Tipp öffnet das Zusammenstellen.
    await t.tap(_key('item-huhn-bowl'));
    await t.pumpAndSettle();
    expect(_key('builder-huhn-bowl'), findsOneWidget);
  });

  testWidgets('Bowl ist Favorit: auch dort grau', (t) async {
    await pumpKassa(t);
    await containerOf(t)
        .read(catalogRepositoryProvider)
        .updateItem('huhn-bowl', favorite: true);
    await t.pumpAndSettle();
    await _tap(t, 'cat-favorites');
    expect(_key('item-huhn-bowl'), findsOneWidget);

    await t.longPress(_key('item-huhn-bowl'));
    await t.pumpAndSettle();
    await _tap(t, 'sold-out-mark');
    _expectSoldOutTile(t, 'huhn-bowl');
    await t.tap(_key('item-huhn-bowl'));
    await t.pumpAndSettle();
    expect(cartOf(t).lines, isEmpty);

    // Und in der eigenen Kategorie genauso.
    await _tap(t, 'cat-bowls');
    _expectSoldOutTile(t, 'huhn-bowl');
  });

  testWidgets('Bowl liegt schon im Bon und ist an Tisch 5 bestellt: beides '
      'bleibt; Bon lässt sich bezahlen', (t) async {
    await pumpKassa(t);
    final orders = ordersOf(t);
    await orders.placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'tisch-5-runde-1',
      lines: const Cart.empty().add(huhnBowl, options: [xxl, nudeln]),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    // Im Bon: eine Bowl mit Auswahl.
    await t.tap(_key('item-huhn-bowl'));
    await t.pump();
    await t.tap(_key('opt-bowl/1/0'));
    await t.tap(_key('opt-bowl/0/1'));
    await t.pump();
    await t.tap(_key('add-to-cart'));
    await t.pumpAndSettle();
    expect(cartOf(t).lines.single.item.id, 'huhn-bowl');

    await _longPress(t, 'huhn-bowl');
    await _tap(t, 'sold-out-mark');
    _expectSoldOutTile(t, 'huhn-bowl');

    // Der Bon behält die Zeile, die Bestellung auch.
    expect(cartOf(t).lines.single.item.id, 'huhn-bowl');
    expect(cartOf(t).lines.single.quantity, 1);
    final stored = (await orders.find(tisch5Id))!;
    expect(stored.lines.single.snapshot.itemId, 'huhn-bowl');
    expect(stored.lines.single.openQuantity, 1);
    expect(stored.state, OrderState.open);

    // Der Bon lässt sich bezahlen.
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(_key('next-customer'), findsOneWidget);
    expect(await queryRows(t, 'SELECT COUNT(*) AS n FROM receipts'), [
      {'n': 1},
    ]);
    expect(t.takeException(), isNull);
  });

  testWidgets('Mitarbeiter (kein Chef) darf sperren und freigeben', (t) async {
    await pumpKassa(t);
    final staff = containerOf(t).read(sessionProvider)!;
    expect(staff.isChef, isFalse);

    await _longPress(t, 'cola');
    await _tap(t, 'sold-out-mark');
    expect(await _blocked(t), {'cola'});
    expect(await queryRows(t, 'SELECT staff_name FROM sold_out_items'), [
      {'staff_name': staff.name},
    ]);

    await _longPress(t, 'cola');
    await _tap(t, 'sold-out-clear');
    expect(await _blocked(t), isEmpty);
    _expectNormalTile(t, 'cola');
  });

  testWidgets('"Artikel": Zeile zeigt "Ausverkauft"; Schalter im Detail gibt '
      'frei', (t) async {
    await pumpItems(t, category: 'getraenke');
    expect(_key('sold-out-row-cola'), findsNothing);
    await _soldOut(t)
        .mark('cola', staff: containerOf(t).read(sessionProvider)!);
    await t.pumpAndSettle();
    expect(_key('sold-out-row-cola'), findsOneWidget);
    expect(
      find.descendant(of: _key('row-cola'), matching: find.text('Ausverkauft')),
      findsOneWidget,
    );
    expect(_key('sold-out-row-eistee'), findsNothing);

    await t.tap(_key('row-cola'));
    await t.pumpAndSettle();
    expect(_toggleOn(t, 'sold-out-detail-toggle'), isTrue);
    expect(
      find.descendant(
        of: _key('sold-out-detail-toggle'),
        matching: find.text('Heute ausverkauft'),
      ),
      findsOneWidget,
    );

    await _tap(t, 'sold-out-detail-toggle');
    expect(_toggleOn(t, 'sold-out-detail-toggle'), isFalse);
    expect(await _blocked(t), isEmpty);
    expect(_key('sold-out-row-cola'), findsNothing);

    // Und wieder an.
    await _tap(t, 'sold-out-detail-toggle');
    expect(_toggleOn(t, 'sold-out-detail-toggle'), isTrue);
    expect(await _blocked(t), {'cola'});
    expect(_key('sold-out-row-cola'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Storno mit Grund "Ist aus": Schalter an → Bowl gesperrt; '
      'Schalter aus → nicht; anderer Grund: kein Schalter; freier Betrag: '
      'kein Schalter', (t) async {
    await pumpRestaurant(t);
    final orders = ordersOf(t);
    final order = await tisch5(orders);
    // Tisch 6: ein freier Betrag und eine Cola.
    final free = await orders.placeRound(
      orderId: 'bestellung-tisch-6',
      kind: OrderKind.table,
      number: 6,
      roundId: 'tisch-6-runde-1',
      lines: const Cart.empty()
          .addOpenAmount(amountCents: 500, rate: openAmountRates.first)
          .add(cola),
      staff: orderStaff,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');

    Future<void> openLine(Order o, String itemId) async {
      final f = _key('ordered-line-${lineOfItem(o, itemId).id}');
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    // Anderer Grund: kein Schalter.
    await openLine(order, 'huhn-bowl');
    expect(_key('cancel-sold-out-toggle'), findsNothing);
    await _tap(t, 'cancel-reason-complaint');
    expect(_key('cancel-sold-out-toggle'), findsNothing);
    // "Ist aus": der Schalter steht darunter, schon an.
    await _tap(t, 'cancel-reason-soldOut');
    expect(_key('cancel-sold-out-toggle'), findsOneWidget);
    expect(_toggleOn(t, 'cancel-sold-out-toggle'), isTrue);
    expect(
      find.descendant(
        of: _key('cancel-sold-out-toggle'),
        matching: find.text('Für heute sperren'),
      ),
      findsOneWidget,
    );
    // Wieder ein anderer Grund: weg.
    await _tap(t, 'cancel-reason-wrongEntry');
    expect(_key('cancel-sold-out-toggle'), findsNothing);
    await _tap(t, 'cancel-reason-soldOut');
    expect(_toggleOn(t, 'cancel-sold-out-toggle'), isTrue);

    // Gesperrt wird erst mit "Stornieren".
    expect(await _blocked(t), isEmpty);
    await _tap(t, 'cancel-confirm');
    expect(_key('cancel-sheet'), findsNothing);
    expect(await _blocked(t), {'huhn-bowl'});
    final stored = (await orders.find(tisch5Id))!;
    expect(lineOfItem(stored, 'huhn-bowl').cancelledQuantity, 1);

    // Schalter aus: der Storno gilt, gesperrt wird nichts.
    await openLine(order, 'teigtaschen');
    await _tap(t, 'cancel-reason-soldOut');
    await _tap(t, 'cancel-sold-out-toggle');
    expect(_toggleOn(t, 'cancel-sold-out-toggle'), isFalse);
    await _tap(t, 'cancel-confirm');
    expect(
      lineOfItem(
        (await orders.find(tisch5Id))!,
        'teigtaschen',
      ).cancelledQuantity,
      1,
    );
    expect(await _blocked(t), {'huhn-bowl'});

    // Freier Betrag: kein Schalter.
    await _tap(t, 'back-to-tables');
    await _tap(t, 'table-tile-6');
    final freeLine = free.order.lines.firstWhere(
      (l) => isOpenAmountItemId(l.snapshot.itemId),
    );
    final f = _key('ordered-line-${freeLine.id}');
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
    await _tap(t, 'cancel-reason-soldOut');
    expect(_key('cancel-sold-out-toggle'), findsNothing);
    await _tap(t, 'cancel-confirm');
    expect(await _blocked(t), {'huhn-bowl'});
    expect(t.takeException(), isNull);
  });

  // R27: Spec 5.3 nennt den Schalter nur für eine bestellte Zeile. Wer einen
  // ganzen Tisch mit "Ist aus" storniert, sperrt nichts.
  testWidgets('Storno "Alles Offene stornieren" mit "Ist aus": kein Schalter, '
      'kein Artikel gesperrt', (t) async {
    await pumpRestaurant(t);
    final orders = ordersOf(t);
    await orders.placeRound(
      orderId: 'bestellung-tisch-7',
      kind: OrderKind.table,
      number: 7,
      roundId: 'tisch-7-runde-1',
      lines: const Cart.empty()
          .addOpenAmount(amountCents: 500, rate: openAmountRates.first)
          .add(cola)
          .add(teigtaschen)
          .add(leitungswasser),
      staff: orderStaff,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-7');
    final order = (await orders.find('bestellung-tisch-7'))!;
    final f = _key('ordered-line-${lineOfItem(order, 'cola').id}');
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
    await _tap(t, 'cancel-all-open');
    // Vorgabe "Nicht bezahlt": kein Schalter.
    expect(_key('cancel-sold-out-toggle'), findsNothing);
    await _tap(t, 'cancel-reason-soldOut');
    expect(_key('cancel-sold-out-toggle'), findsNothing);
    await _tap(t, 'cancel-all-confirm');
    expect(_key('cancel-sheet'), findsNothing);
    final stored = (await orders.find('bestellung-tisch-7'))!;
    for (final id in ['cola', 'teigtaschen', 'leitungswasser']) {
      expect(lineOfItem(stored, id).cancelledQuantity, 1, reason: id);
    }
    expect(await _blocked(t), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('Abschluss: Satz mit "2"; nach dem Abschließen ist nichts mehr '
      'gesperrt', (t) async {
    await pumpCloseReady(t);
    final staff = containerOf(t).read(sessionProvider)!;
    await tapKeys(t, '1 6 8 , 2 0');
    await _tap(t, 'count-next');
    expect(_key('close-sold-out-hint'), findsNothing);

    await _soldOut(t).mark('cola', staff: staff);
    await _soldOut(t).mark('pommes', staff: staff);
    await t.pumpAndSettle();
    expect(
      textOf(t, const Key('close-sold-out-hint')),
      '2 Artikel sind heute ausverkauft und morgen wieder da.',
    );
    await _soldOut(t).clear('pommes');
    await t.pumpAndSettle();
    expect(
      textOf(t, const Key('close-sold-out-hint')),
      '1 Artikel ist heute ausverkauft und morgen wieder da.',
    );
    await _soldOut(t).mark('pommes', staff: staff);
    await t.pumpAndSettle();

    await tapKeys(t, '1 5 0');
    await _tap(t, 'close-day');
    expect(await _blocked(t), isEmpty);
    expect(_key('close-sold-out-hint'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('gesperrter Artikel in der Speisekarte gelöscht: kein Fehler, '
      'Satz zählt ihn nicht', (t) async {
    await pumpCloseReady(t);
    final staff = containerOf(t).read(sessionProvider)!;
    await _soldOut(t).mark('cola', staff: staff);
    await _soldOut(t).mark('pommes', staff: staff);
    await containerOf(t)
        .read(databaseProvider)
        .customStatement("DELETE FROM items WHERE id = 'pommes'");
    await t.pumpAndSettle();
    await tapKeys(t, '1 6 8 , 2 0');
    await _tap(t, 'count-next');
    expect(
      textOf(t, const Key('close-sold-out-hint')),
      '1 Artikel ist heute ausverkauft und morgen wieder da.',
    );
    // Die Kassa kommt mit der Sperre ohne Artikel zurecht.
    await _tap(t, 'tab-Kassa');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('item-grid')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Restaurant, in einer Bestellung: gesperrter Artikel lässt sich '
      'nicht nachbonieren', (t) async {
    await _openTable(t, 5);
    final staff = containerOf(t).read(sessionProvider)!;
    await _soldOut(t).mark('cola', staff: staff);
    await t.pumpAndSettle();
    expect(_key('order-panel'), findsOneWidget);

    await t.tap(_key('cat-getraenke'));
    await t.pumpAndSettle();
    _expectSoldOutTile(t, 'cola');
    await t.tap(_key('item-cola'));
    await t.pumpAndSettle();
    expect(cartOf(t).lines, isEmpty);

    // Ein anderes Getränk geht weiter.
    await t.tap(_key('item-eistee'));
    await t.pumpAndSettle();
    expect(cartOf(t).lines.single.item.id, 'eistee');

    // Auch in der Bestellung gibt der lange Tipp das Blatt.
    await t.longPress(_key('item-cola'));
    await t.pumpAndSettle();
    expect(_key('sold-out-clear'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Blatt: Tasten mindestens 64 dp, Arabisch, 1024 x 600, '
      'Bildschirmleser sagt "Ausverkauft" an der Kachel', (t) async {
    final semantics = t.ensureSemantics();
    await pumpKassa(t, size: const Size(1024, 600));

    await _longPress(t, 'cola');
    expect(t.getSize(_key('sold-out-mark')).height, greaterThanOrEqualTo(64));
    expect(t.getSize(_key('sold-out-mark')).width, greaterThanOrEqualTo(64));
    await _tap(t, 'sold-out-mark');
    expect(t.getSemantics(_key('item-cola')).label, contains('Ausverkauft'));
    expect(t.getSemantics(_key('item-cola')).label, isNot(contains('€')));

    await _longPress(t, 'cola');
    expect(t.getSize(_key('sold-out-clear')).height, greaterThanOrEqualTo(64));
    await _closeSheet(t);

    // Arabisch: von rechts nach links, dieselben Schlüssel, nichts ragt raus.
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    expect(Directionality.of(t.element(_key('item-cola'))), TextDirection.rtl);
    expect(
      find.descendant(of: _key('item-cola'), matching: find.text('نفد')),
      findsOneWidget,
    );
    await t.longPress(_key('item-cola'));
    await t.pumpAndSettle();
    expect(_key('sold-out-clear'), findsOneWidget);
    expect(t.getSize(_key('sold-out-clear')).height, greaterThanOrEqualTo(64));
    expect(
      Directionality.of(t.element(_key('sold-out-clear'))),
      TextDirection.rtl,
    );
    await _tap(t, 'sold-out-clear');
    expect(await _blocked(t), isEmpty);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Storno mit "Ist aus": scheitert das Sperren, bleibt der Storno '
      'gültig und ein Hinweis sagt, dass der Artikel nicht gesperrt ist', (
    t,
  ) async {
    await pumpRestaurant(t);
    final orders = ordersOf(t);
    final order = await tisch5(orders);
    await t.pumpAndSettle();
    await containerOf(t)
        .read(databaseProvider)
        .customStatement(
          'CREATE TRIGGER sold_out_fail BEFORE INSERT ON sold_out_items '
          "BEGIN SELECT RAISE(ABORT, 'Platte voll'); END",
        );
    await _tap(t, 'table-tile-5');
    final f = _key('ordered-line-${lineOfItem(order, 'huhn-bowl').id}');
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
    await _tap(t, 'cancel-reason-soldOut');
    expect(_toggleOn(t, 'cancel-sold-out-toggle'), isTrue);
    await _tap(t, 'cancel-confirm');

    // Der Storno ist gespeichert, das Blatt zu, der Artikel nicht gesperrt.
    expect(_key('cancel-sheet'), findsNothing);
    expect(
      lineOfItem((await orders.find(tisch5Id))!, 'huhn-bowl').cancelledQuantity,
      1,
    );
    expect(await _blocked(t), isEmpty);
    expect(_key('sold-out-lock-failed'), findsOneWidget);
    expect(
      find.text('Storniert. Der Artikel ist nicht gesperrt.'),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Mit Bildern: gesperrte Kachel zeigt "Ausverkauft", Tipp boniert '
      'nichts, langer Tipp öffnet das Blatt', (t) async {
    await pumpKassa(t);
    await t.tap(_key('segment-Mit Bildern'));
    await t.pumpAndSettle();
    await t.tap(_key('cat-getraenke'));
    await t.pumpAndSettle();
    await _soldOut(t)
        .mark('cola', staff: containerOf(t).read(sessionProvider)!);
    await t.pumpAndSettle();
    expect(_label('cola'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('item-cola'),
        matching: find.text('Ausverkauft'),
      ),
      findsOneWidget,
    );

    await t.tap(_key('item-cola'));
    await t.pumpAndSettle();
    expect(cartOf(t).lines, isEmpty);
    expect(_key('sold-out-sheet'), findsNothing);

    await t.longPress(_key('item-cola'));
    await t.pumpAndSettle();
    expect(_key('sold-out-clear'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
