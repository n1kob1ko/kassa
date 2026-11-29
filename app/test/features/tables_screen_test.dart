// Die Übersicht "Tische" im Restaurant (Task 9): Kacheln je Tisch und je
// Bestellung an der Theke, ihre Zeichen, "Sofort kassieren" mit der Taste
// "Tische" und was einen Neustart übersteht.

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/feature_access.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kassa_screen.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:kassa/features/orders/tables_screen.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show queryRows;
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _tile(int n) => find.byKey(Key('table-tile-$n'));

Finder _in(Finder tile, String text) =>
    find.descendant(of: tile, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Alle Zettel von Tisch 5 auf [state].
Future<List<KitchenSlip>> _slipsTo(
  WidgetTester t,
  KitchenSlipState state,
) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  final all = await slips.forOrder(tisch5Id);
  for (final s in all) {
    await slips.setState(s.id, state);
  }
  await t.pumpAndSettle();
  return all;
}

/// Kein Fehler, kein Text ragt aus seinem Rahmen, keiner ist abgeschnitten
/// (Auslassungspunkte dürfen kürzen).
void _expectClean(WidgetTester t, String where) {
  final error = t.takeException();
  expect(error, isNull, reason: '$where: $error');
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.size.isEmpty) continue;
    final text = box.text.toPlainText();
    final parent = box.parent;
    if (parent is RenderBox && parent.hasSize) {
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final outer = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        Offset.zero & parent.size,
      );
      expect(
        outer.inflate(0.5).contains(rect.topLeft) &&
            outer.inflate(0.5).contains(rect.bottomRight),
        isTrue,
        reason: '$where: "$text" ragt aus seinem Rahmen',
      );
    }
    if (box.overflow == TextOverflow.ellipsis) continue;
    expect(
      box.didExceedMaxLines ||
          box.getMinIntrinsicHeight(box.size.width) > box.size.height + 0.5,
      isFalse,
      reason: '$where: "$text" ist abgeschnitten',
    );
  }
}

void main() {
  testWidgets('Restaurant mit 12 Tischen: 12 Kacheln, zwei Tasten oben; '
      'Imbiss: KassaScreen wie heute, kein tables-screen', (t) async {
    await pumpKassa(t);
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(find.byKey(const Key('tables-screen')), findsNothing);
    expect(find.byKey(const Key('back-to-tables')), findsNothing);

    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
    );
    expect(find.byKey(const Key('tables-screen')), findsOneWidget);
    expect(find.byType(KassaScreen), findsNothing);
    for (var n = 1; n <= 12; n++) {
      expect(_tile(n), findsOneWidget, reason: 'Tisch $n');
      expect(_in(_tile(n), 'Tisch $n'), findsOneWidget);
    }
    expect(_tile(13), findsNothing);
    for (final key in ['instant-sale', 'new-counter-order']) {
      expect(find.byKey(Key(key)), findsOneWidget);
      expect(
        t.getSize(find.byKey(Key(key))).height,
        greaterThanOrEqualTo(56),
        reason: key,
      );
    }
    // Beide Tasten stehen über dem Raster.
    expect(
      t.getRect(find.byKey(const Key('instant-sale'))).bottom,
      lessThan(t.getRect(_tile(1)).top),
    );
    expect(find.text('Sofort kassieren'), findsOneWidget);
    expect(find.text('Neue Bestellung Theke'), findsOneWidget);

    // Weniger Tische: weniger Kacheln.
    await setSettings(t, (s) => s.copyWith(tableCount: 3));
    expect(_tile(3), findsOneWidget);
    expect(_tile(4), findsNothing);

    // Im Sofort-Bon auf Imbiss gestellt: die Kassa von heute. Zurück auf
    // Restaurant: die Übersicht.
    await _tap(t, 'instant-sale');
    expect(find.byKey(const Key('back-to-tables')), findsOneWidget);
    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(find.byKey(const Key('back-to-tables')), findsNothing);
    expect(find.byKey(const Key('tables-screen')), findsNothing);
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant),
    );
    expect(find.byKey(const Key('tables-screen')), findsOneWidget);
    expect(find.byType(KassaScreen), findsNothing);
  });

  testWidgets('Tisch 5 besetzt: 24,70, "seit 18:42", "Anna"; frei: nur der '
      'Name', (t) async {
    await pumpRestaurant(t);
    await tisch5(ordersOf(t), staff: await staffOf(t));
    await t.pumpAndSettle();

    expect(_in(_tile(5), 'Tisch 5'), findsOneWidget);
    expect(_in(_tile(5), '24,70 €'), findsOneWidget);
    expect(_in(_tile(5), 'seit 18:42'), findsOneWidget);
    expect(_in(_tile(5), 'Anna'), findsOneWidget);
    // Der Betrag steht in Tabellenziffern.
    final amount = t.widget<Text>(_in(_tile(5), '24,70 €'));
    expect(
      (amount.style ?? const TextStyle()).fontFeatures ??
          DefaultTextStyle.of(t.element(_in(_tile(5), '24,70 €')))
              .style
              .fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );

    for (final n in [1, 4, 12]) {
      final texts = find.descendant(of: _tile(n), matching: find.byType(Text));
      expect(texts, findsOneWidget, reason: 'Tisch $n');
      expect(t.widget<Text>(texts).data, 'Tisch $n');
    }
  });

  testWidgets('Zeichen: Entwurf → "Nicht bestellt"; Zettel failed → '
      '"Küchenbon fehlt"; nach recordInterim → "Zwischenrechnung"', (t) async {
    await pumpRestaurant(t);
    await draftOrder(t, orderId: 'tisch-2', kind: OrderKind.table, number: 2);
    expect(_in(_tile(2), 'Nicht bestellt'), findsOneWidget);
    expect(_in(_tile(2), 'Küchenbon fehlt'), findsNothing);
    expect(_in(_tile(2), 'Zwischenrechnung'), findsNothing);

    final orders = ordersOf(t);
    final anna = await staffOf(t);
    await tisch5(orders, staff: anna);
    await t.pumpAndSettle();
    final slips = await _slipsTo(t, KitchenSlipState.printed);
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsNothing);
    expect(_in(_tile(5), 'Nicht bestellt'), findsNothing);

    final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
    await repo.setState(slips.last.id, KitchenSlipState.failed);
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsOneWidget);

    // Wartet der Zettel und druckt gerade: kein Hinweis. Druckt er nicht
    // (nach einem Neustart): der Hinweis.
    await repo.setState(slips.last.id, KitchenSlipState.pending);
    containerOf(t).read(printingSlipsProvider.notifier).begin(slips.last.id);
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsNothing);
    containerOf(t).read(printingSlipsProvider.notifier).end(slips.last.id);
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsOneWidget);
    await repo.setState(slips.last.id, KitchenSlipState.hidden);
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsNothing);

    await orders.recordInterim(tisch5Id, staff: anna);
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Zwischenrechnung'), findsOneWidget);
    expect(_in(_tile(2), 'Zwischenrechnung'), findsNothing);
  });

  testWidgets('nur ein Entwurf: keine Summe, nur Name, "seit", Person und '
      '"Nicht bestellt"; mit Runde und Entwurf: die offene Summe', (t) async {
    await pumpRestaurant(t);
    await draftOrder(t, orderId: 'tisch-2', kind: OrderKind.table, number: 2);
    final texts = [
      for (final e
          in find
              .descendant(of: _tile(2), matching: find.byType(Text))
              .evaluate())
        (e.widget as Text).data,
    ];
    expect(texts, ['Tisch 2', 'seit 18:42', 'Anna', 'Nicht bestellt']);
    expect(_in(_tile(2), '0,00 €'), findsNothing);

    final orders = ordersOf(t);
    final anna = await staffOf(t);
    await tisch5(orders, staff: anna);
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty().add(cola),
      staff: anna,
    );
    await t.pumpAndSettle();
    expect(_in(_tile(5), '24,70 €'), findsOneWidget);
    expect(_in(_tile(5), 'Nicht bestellt'), findsOneWidget);
  });

  testWidgets('1024 x 600, Schrift 1,0, 12 Tische: alle Kacheln ohne '
      'Scrollen im Bild; freie Kacheln nicht höher als eine Reihe', (t) async {
    await pumpRestaurant(t, size: const Size(1024, 600));
    final orders = ordersOf(t);
    final anna = await staffOf(t);
    // Die höchste Kachel: drei Zeichen.
    await tisch5(orders, staff: anna);
    await orders.recordInterim(tisch5Id, staff: anna);
    await orders.saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: const Cart.empty().add(cola),
      staff: anna,
    );
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsOneWidget);
    final screen = t.getRect(find.byType(TablesScreen));
    for (var n = 1; n <= 12; n++) {
      final tile = t.getRect(_tile(n));
      expect(tile.bottom, lessThanOrEqualTo(screen.bottom), reason: 'Tisch $n');
      expect(tile.top, greaterThanOrEqualTo(screen.top), reason: 'Tisch $n');
      expect(tile.height, greaterThanOrEqualTo(48), reason: 'Tisch $n');
    }
    // Eine Reihe ohne besetzte Kachel bleibt so niedrig wie möglich.
    expect(t.getSize(_tile(12)).height, lessThanOrEqualTo(120));
    _expectClean(t, '1024 x 600');
  });

  testWidgets('Art auf Imbiss während der Bon für eine Bestellung steht, '
      'dann zurück auf Restaurant: Übersicht, Ziel "Sofort"', (t) async {
    await pumpRestaurant(t);
    containerOf(t)
        .read(cartProvider.notifier)
        .editOrder(
          orderId: 'tisch-3',
          kind: OrderKind.table,
          number: 3,
          draft: const Cart.empty(),
        );
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());

    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(find.byType(KassaScreen), findsOneWidget);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    expect(await draftOf(t), isNotNull);
    expect(await ordersOf(t).openCount(), 0);

    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant),
    );
    expect(find.byKey(const Key('tables-screen')), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    expect(
      find.descendant(
        of: find.byKey(const Key('instant-sale-count')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Theke 1 und Theke 2 stehen nach den Tischen', (t) async {
    await pumpRestaurant(t);
    await draftOrder(t, orderId: 'theke-2', kind: OrderKind.counter, number: 2);
    await draftOrder(t, orderId: 'theke-1', kind: OrderKind.counter, number: 1);
    final one = find.byKey(const Key('counter-tile-1'));
    final two = find.byKey(const Key('counter-tile-2'));
    expect(_in(one, 'Theke 1'), findsOneWidget);
    expect(_in(two, 'Theke 2'), findsOneWidget);
    // In Leserichtung: nach Tisch 12, Theke 1 vor Theke 2.
    bool after(Rect a, Rect b) =>
        a.top > b.top + 1 || ((a.top - b.top).abs() <= 1 && a.left > b.left);
    expect(after(t.getRect(one), t.getRect(_tile(12))), isTrue);
    expect(after(t.getRect(two), t.getRect(one)), isTrue);
  });

  testWidgets('Sofort kassieren: Kassa von heute mit Taste "Tische"; Bon bar '
      'bezahlen geht wie heute; "Tische" führt zurück', (t) async {
    await pumpRestaurant(t);
    await _tap(t, 'instant-sale');
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(find.byKey(const Key('tables-screen')), findsNothing);
    expect(find.byKey(const Key('back-to-tables')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('back-to-tables')),
        matching: find.text('Tische'),
      ),
      findsOneWidget,
    );
    expect(
      t.getSize(find.byKey(const Key('back-to-tables'))).height,
      greaterThanOrEqualTo(48),
    );

    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    expect(find.byKey(const Key('next-customer')), findsOneWidget);
    expect(
      await queryRows(t, 'SELECT kind, amount_cents FROM payments'),
      hasLength(1),
    );
    expect(await draftOf(t), isNull);
    await _tap(t, 'next-customer');
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(find.byKey(const Key('back-to-tables')), findsOneWidget);
    expect(cartOf(t).isEmpty, isTrue);

    await _tap(t, 'back-to-tables');
    expect(find.byKey(const Key('tables-screen')), findsOneWidget);
    expect(find.byType(KassaScreen), findsNothing);
    // Ein Verkauf unter "Sofort kassieren" legt keine Bestellung an.
    expect(await ordersOf(t).openCount(), 0);
  });

  testWidgets('halber Sofort-Bon: zurück zur Übersicht, wieder hinein: die '
      'Zeilen stehen da; die Taste zeigt "2"', (t) async {
    await pumpRestaurant(t);
    final count = find.byKey(const Key('instant-sale-count'));
    expect(count, findsNothing);
    await _tap(t, 'instant-sale');
    await tapItem(t, 'cola');
    await tapItem(t, 'cola');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'back-to-tables');

    expect(
      find.descendant(
        of: find.byKey(const Key('instant-sale')),
        matching: count,
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: count, matching: find.text('2')), findsOne);
    expect(await draftOf(t), isNotNull);

    await _tap(t, 'instant-sale');
    expect(
      [for (final l in cartOf(t).lines) (l.item.id, l.quantity)],
      [('cola', 2), ('teigtaschen', 1)],
    );
  });

  testWidgets('gesperrte Bestellung: Kachel zeigt "Kartenzahlung offen", Tipp '
      'öffnet nichts', (t) async {
    final opened = <Object>[];
    await pumpApp(
      t,
      TablesScreen(
        onInstant: () => opened.add('instant'),
        onOpenTable: (n) => opened.add('table $n'),
        onOpenOrder: (id) => opened.add('order $id'),
        onNewCounter: () => opened.add('counter'),
      ),
      overrides: await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
    );
    await t.pumpAndSettle();
    final container = ProviderScope.containerOf(
      t.element(find.byType(TablesScreen)),
    );
    final orders = container.read(orderRepositoryProvider);
    final anna = (await container
        .read(staffRepositoryProvider)
        .findByPin('1234'))!;
    final order = await tisch5(orders, staff: anna);
    await orders.saveDraft(
      orderId: 'theke-1',
      kind: OrderKind.counter,
      number: 1,
      draft: const Cart.empty().add(cola),
      staff: anna,
    );
    await t.pumpAndSettle();

    await t.tap(_tile(4));
    await t.tap(_tile(5));
    await t.tap(find.byKey(const Key('counter-tile-1')));
    await t.tap(find.byKey(const Key('new-counter-order')));
    await t.tap(find.byKey(const Key('instant-sale')));
    await t.pumpAndSettle();
    expect(opened, [
      'table 4',
      'order $tisch5Id',
      'order theke-1',
      'counter',
      'instant',
    ]);

    opened.clear();
    await orders.lockForPayment(cart: billOf(order), paymentId: 'zahlung-1');
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Kartenzahlung offen'), findsOneWidget);
    expect(_in(_tile(5), '24,70 €'), findsOneWidget);
    await t.tap(_tile(5));
    await t.pumpAndSettle();
    expect(opened, isEmpty);

    await orders.unlockByPayment('zahlung-1');
    await t.pumpAndSettle();
    expect(_in(_tile(5), 'Kartenzahlung offen'), findsNothing);
    await t.tap(_tile(5));
    expect(opened, ['order $tisch5Id']);
  });

  testWidgets('Neustart (Widget neu aufbauen): die Übersicht steht da wie '
      'vorher', (t) async {
    await pumpRestaurant(t);
    await tisch5(ordersOf(t), staff: await staffOf(t));
    await draftOrder(t, orderId: 'theke-1', kind: OrderKind.counter, number: 1);
    await _tap(t, 'instant-sale');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();

    await pumpKassa(t, sameDatabase: true);
    expect(find.byKey(const Key('tables-screen')), findsOneWidget);
    expect(_in(_tile(5), '24,70 €'), findsOneWidget);
    expect(_in(_tile(5), 'seit 18:42'), findsOneWidget);
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsOneWidget);
    expect(
      _in(find.byKey(const Key('counter-tile-1')), 'Nicht bestellt'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('instant-sale-count')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('System-Zurück in der Übersicht und im Sofort-Bon tut nichts, '
      'wie heute an der Kassa', (t) async {
    await pumpRestaurant(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tables-screen')), findsOneWidget);
    await _tap(t, 'instant-sale');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('back-to-tables')), findsOneWidget);
  });

  testWidgets('alle fünf Sprachen, große Schrift, 1024 x 600: kein Überlauf; '
      'jede Kachel mindestens 48 dp', (t) async {
    for (final language in AppLanguage.values) {
      await pumpRestaurant(
        t,
        size: const Size(1024, 600),
        textScale: KassaTokens.maxTextScale,
      );
      final orders = ordersOf(t);
      final anna = await staffOf(t);
      await tisch5(orders, staff: anna);
      await orders.recordInterim(tisch5Id, staff: anna);
      await orders.saveDraft(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        draft: const Cart.empty().add(cola),
        staff: anna,
      );
      final locked = await tableOrder(orders, number: 7, staff: anna);
      await orders.lockForPayment(cart: billOf(locked), paymentId: 'z-7');
      for (final n in [1, 2]) {
        await orders.saveDraft(
          orderId: 'theke-$n',
          kind: OrderKind.counter,
          number: n,
          draft: const Cart.empty().add(cola),
          staff: anna,
        );
      }
      final repo = containerOf(t).read(settingsRepositoryProvider);
      await repo.save((await repo.current()).copyWith(language: language));
      await t.pumpAndSettle();

      final at = language.name;
      _expectClean(t, '$at Übersicht');
      final tiles = [
        for (var n = 1; n <= 12; n++) _tile(n),
        find.byKey(const Key('counter-tile-1')),
        find.byKey(const Key('counter-tile-2')),
      ];
      for (final tile in tiles) {
        await t.ensureVisible(tile);
        await t.pumpAndSettle();
        final size = t.getSize(tile);
        expect(size.height, greaterThanOrEqualTo(48), reason: '$at $tile');
        expect(size.width, greaterThanOrEqualTo(48), reason: '$at $tile');
        _expectClean(t, '$at $tile');
      }
      await t.ensureVisible(find.byKey(const Key('instant-sale')));
      await t.pumpAndSettle();
      await _tap(t, 'instant-sale');
      await tapItem(t, 'cola');
      await t.pumpAndSettle();
      _expectClean(t, '$at Sofort-Bon');
      expect(
        t.getSize(find.byKey(const Key('back-to-tables'))).height,
        greaterThanOrEqualTo(48),
      );
      // Mit einer Taste im Kopf ("Freier Betrag", dann "Mehr") daneben.
      await repo.save(
        (await repo.current()).copyWith(openAmountAccess: FeatureAccess.all),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('open-amount-button')), findsOneWidget);
      _expectClean(t, '$at Sofort-Bon mit Freier Betrag');
      await repo.save((await repo.current()).copyWith(voucherEnabled: true));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('more-button')), findsOneWidget);
      _expectClean(t, '$at Sofort-Bon mit Mehr');
    }
  });
}
