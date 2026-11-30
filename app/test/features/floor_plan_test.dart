// Der Tischplan in der Übersicht "Tische" (Stufe 3b Task 5, Spec 5.2): ein
// Raum, in dem ein Tisch einen Platz hat, zeigt das Raster statt der
// Kacheln; die Tische ohne Platz und die Theken stehen darunter.

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/orders/floor_plan.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/rooms.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(String key, Finder matching) =>
    find.descendant(of: _key(key), matching: matching);

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant mit Lokal (1 bis 12, Plan für 1 bis 4) und Gastgarten (20 bis
/// 27, ohne Plan).
Future<void> _pumpPlan(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
}) async {
  await pumpRestaurant(t, size: size, textScale: textScale);
  await setSettings(
    t,
    (s) => s.copyWith(rooms: beispielRooms(), language: language),
  );
}

/// Alle Zettel von [orderId] auf [state].
Future<void> _slips(
  WidgetTester t,
  String orderId,
  KitchenSlipState state,
) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(orderId)) {
    await slips.setState(s.id, state);
  }
}

/// Eine Bestellung an Tisch [number] mit einem Artikel zu [cents].
Future<Order> _orderOf(WidgetTester t, int number, int cents) async {
  final placed = await ordersOf(t).placeRound(
    orderId: 'bestellung-tisch-$number',
    kind: OrderKind.table,
    number: number,
    roundId: 'tisch-$number-runde-1',
    lines: Cart.empty().add(
      cola.copyWith(priceCents: cents, depositCents: 0),
    ),
    staff: orderStaff,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  await _slips(t, placed.order.id, KitchenSlipState.printed);
  await t.pumpAndSettle();
  return placed.order;
}

void main() {
  testWidgets('Lokal hat einen Plan: floor-plan ist da, table-tile-1 nicht; '
      'Gastgarten ohne Plan zeigt table-tile-20', (t) async {
    await _pumpPlan(t);
    expect(_key('floor-plan'), findsOneWidget);
    expect(_key('table-tile-1'), findsNothing);
    await _tap(t, 'room-tab-gastgarten');
    expect(_key('floor-plan'), findsNothing);
    expect(_key('table-tile-20'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('jeder Tisch des Lokals ist genau einmal da: 1 bis 4 als '
      'plan-table, 5 bis 12 als plan-rest', (t) async {
    await _pumpPlan(t);
    for (var n = 1; n <= 12; n++) {
      final inPlan = n <= 4;
      expect(_key('plan-table-$n'), inPlan ? findsOneWidget : findsNothing);
      expect(_key('plan-rest-$n'), inPlan ? findsNothing : findsOneWidget);
      expect(_key('table-tile-$n'), findsNothing);
    }
    expect(_key('plan-table-13'), findsNothing);
    expect(_key('plan-rest-13'), findsNothing);
    for (var n = 5; n <= 12; n++) {
      expect(_in('plan-rest', _key('plan-rest-$n')), findsOneWidget);
    }
  });

  testWidgets('Tisch 3 (quer) ist doppelt so breit wie Tisch 1, Tisch 4 '
      '(hoch) doppelt so hoch; keine zwei Tische überlappen', (t) async {
    await _pumpPlan(t);
    final rects = {
      for (var n = 1; n <= 4; n++) n: t.getRect(_key('plan-table-$n')),
    };
    final one = rects[1]!;
    expect(one.width, moreOrLessEquals(one.height, epsilon: 0.01));
    expect(rects[2]!.size, one.size);
    expect(rects[3]!.width, moreOrLessEquals(one.width * 2, epsilon: 0.01));
    expect(rects[3]!.height, moreOrLessEquals(one.height, epsilon: 0.01));
    expect(rects[4]!.width, moreOrLessEquals(one.width, epsilon: 0.01));
    expect(rects[4]!.height, moreOrLessEquals(one.height * 2, epsilon: 0.01));
    // Tisch 2 liegt zwei Felder rechts von Tisch 1, Tisch 4 zwei darunter.
    expect(rects[2]!.left - one.left, moreOrLessEquals(one.width * 2));
    expect(rects[4]!.top - one.top, moreOrLessEquals(one.height * 2));
    for (var a = 1; a <= 4; a++) {
      for (var b = a + 1; b <= 4; b++) {
        final overlap = rects[a]!
            .deflate(0.5)
            .intersect(rects[b]!.deflate(0.5));
        expect(
          overlap.width > 0 && overlap.height > 0,
          isFalse,
          reason: 'Tisch $a und Tisch $b',
        );
      }
    }
  });

  testWidgets('Tipp auf plan-table-2 (frei) öffnet eine neue Bestellung an '
      'Tisch 2; auf plan-rest-7 an Tisch 7', (t) async {
    await _pumpPlan(t);
    await _tap(t, 'plan-table-2');
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 2');
    await _tap(t, 'back-to-tables');
    await _tap(t, 'plan-rest-7');
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 7');
  });

  testWidgets('Tisch 1 besetzt mit 21,55 €: zeigt Nummer und Betrag, liest '
      'sich wie die Kachel; Tipp öffnet die Bestellung', (t) async {
    final semantics = t.ensureSemantics();
    await _pumpPlan(t);
    await _orderOf(t, 1, 2155);
    expect(_in('plan-table-1', find.text('1')), findsOneWidget);
    expect(_in('plan-table-1', find.text('21,55 €')), findsOneWidget);
    // Derselbe Satz wie die Kachel: Name, Betrag, seit wann, wer.
    expect(
      t.getSemantics(_key('plan-table-1')).label,
      'Tisch 1\n21,55 €\nseit 18:42\nKellner',
    );
    // Ein freier Tisch liest sich wie die freie Kachel: nur der Name.
    expect(t.getSemantics(_key('plan-table-2')).label, 'Tisch 2');
    expect(t.getSemantics(_key('plan-rest-5')).label, 'Tisch 5');
    // Die Kachel im Gastgarten liest sich nach demselben Baustein.
    await _orderOf(t, 21, 2155);
    await _tap(t, 'room-tab-gastgarten');
    expect(
      t.getSemantics(_key('table-tile-21')).label,
      'Tisch 21\n21,55 €\nseit 18:42\nKellner',
    );
    await _tap(t, 'room-tab-lokal');
    await _tap(t, 'plan-table-1');
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 1');
    semantics.dispose();
  });

  testWidgets('Tisch 1 mit Kartenzahlung offen: Schloss, kein Tipp', (t) async {
    await _pumpPlan(t);
    final order = await _orderOf(t, 1, 2155);
    await ordersOf(t).lockForPayment(cart: billOf(order), paymentId: 'z-1');
    await t.pumpAndSettle();
    expect(_in('plan-table-1', _key('plan-mark-locked')), findsOneWidget);
    expect(_in('plan-table-1', find.byIcon(LucideIcons.lock)), findsOneWidget);
    await t.tap(_key('plan-table-1'));
    await t.pumpAndSettle();
    expect(_key('order-panel'), findsNothing);
    expect(_key('floor-plan'), findsOneWidget);
  });

  testWidgets('Küchenbon fehlt und Gang wartet: Warnzeichen und Uhr, kein '
      'drittes Zeichen', (t) async {
    await _pumpPlan(t);
    final placed = await ordersOf(t).placeRound(
      orderId: 'bestellung-tisch-1',
      kind: OrderKind.table,
      number: 1,
      roundId: 'tisch-1-runde-1',
      lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    await _slips(t, placed.order.id, KitchenSlipState.failed);
    // Dazu ein Entwurf: "noch nicht bestellt" wäre das dritte Zeichen.
    await ordersOf(t).saveDraft(
      orderId: placed.order.id,
      kind: OrderKind.table,
      number: 1,
      draft: const Cart.empty().add(cola),
      staff: orderStaff,
    );
    await t.pumpAndSettle();
    expect(_in('plan-table-1', _key('plan-mark-kitchen')), findsOneWidget);
    expect(
      _in('plan-table-1', find.byIcon(LucideIcons.triangleAlert)),
      findsOneWidget,
    );
    expect(_in('plan-table-1', _key('plan-mark-waiting')), findsOneWidget);
    expect(_in('plan-table-1', find.byIcon(LucideIcons.clock)), findsOneWidget);
    expect(_in('plan-table-1', _key('plan-mark-draft')), findsNothing);
    expect(_in('plan-table-1', _key('plan-mark-locked')), findsNothing);
    expect(
      _in(
        'plan-table-1',
        find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('plan-mark-'),
        ),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('noch nicht bestellt: Punkt', (t) async {
    await _pumpPlan(t);
    await draftOrder(t, orderId: 'tisch-2', kind: OrderKind.table, number: 2);
    expect(_in('plan-table-2', _key('plan-mark-draft')), findsOneWidget);
    // Nichts bestellt: kein Betrag ("0,00 €" läse sich wie "nichts offen").
    expect(_in('plan-table-2', find.text('0,00 €')), findsNothing);
    expect(_in('plan-table-2', find.text('2')), findsOneWidget);
  });

  testWidgets('Betrag 1.234,50 € auf einem Feld von 48 dp: kein Überlauf, '
      'Text nicht abgeschnitten', (t) async {
    // Der Plan allein auf 576 x 288 dp: jedes Feld genau 48 dp.
    await pumpApp(
      t,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 576,
          height: 288,
          child: FloorPlan(
            room: beispielRooms().first,
            tables: {
              1: PlanTable(
                number: 1,
                name: 'Tisch 1',
                order: OrderSummary(
                  id: 'o1',
                  kind: OrderKind.table,
                  number: 1,
                  openedAt: DateTime(2026, 11, 17, 18, 42),
                  openedByName: 'Kellner',
                  openCents: 123450,
                  hasDraft: false,
                  kitchenMissing: false,
                  interimCurrent: false,
                  locked: false,
                ),
                onTap: () {},
                semantics: 'Tisch 1',
              ),
              for (final n in [2, 3, 4])
                n: PlanTable(
                  number: n,
                  name: 'Tisch $n',
                  onTap: () {},
                  semantics: 'Tisch $n',
                ),
            },
            rest: const [],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(_key('plan-rest'), findsNothing);
    final table = t.getRect(_key('plan-table-1'));
    expect(table.width, moreOrLessEquals(48, epsilon: 0.01));
    final amount = _in('plan-table-1', find.text('1.234,50 €'));
    expect(amount, findsOneWidget);
    expect(
      find.ancestor(of: amount, matching: find.byType(FittedBox)),
      findsWidgets,
    );
    final box = t.renderObject<RenderParagraph>(
      find.descendant(of: amount, matching: find.byType(RichText)),
    );
    expect(box.didExceedMaxLines, isFalse);
    expect(
      box.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(box.size.width + 0.5),
    );
    final shown = t.getRect(amount);
    expect(table.inflate(0.5).contains(shown.topLeft), isTrue);
    expect(table.inflate(0.5).contains(shown.bottomRight), isTrue);
  });

  testWidgets('Schrift 0,8 auf einer Fläche für Felder von 40 dp: jedes Feld '
      'und jeder Tisch mindestens 48 dp', (t) async {
    await pumpApp(
      t,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 480,
          height: 240,
          child: FloorPlan(
            room: beispielRooms().first,
            tables: {
              for (final n in [1, 2, 3, 4])
                n: PlanTable(
                  number: n,
                  name: 'Tisch $n',
                  onTap: () {},
                  semantics: 'Tisch $n',
                ),
            },
            rest: const [],
          ),
        ),
      ),
      textScale: 0.8,
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final one = t.getRect(_key('plan-table-1'));
    // Feld: Tisch 1 ist ein Feld, Tisch 2 liegt zwei Felder weiter.
    expect(one.width, greaterThanOrEqualTo(48));
    expect(one.height, greaterThanOrEqualTo(48));
    expect(
      t.getRect(_key('plan-table-2')).left - one.left,
      greaterThanOrEqualTo(96),
    );
    for (var n = 1; n <= 4; n++) {
      final r = t.getRect(_key('plan-table-$n'));
      expect(r.width, greaterThanOrEqualTo(48), reason: 'Tisch $n');
      expect(r.height, greaterThanOrEqualTo(48), reason: 'Tisch $n');
    }
  });

  testWidgets('1024 x 600 mit Schrift 1,3: jedes Feld mindestens 48 dp, der '
      'Plan rollt, plan-rest bleibt sichtbar', (t) async {
    await _pumpPlan(t, size: const Size(1024, 600), textScale: 1.3);
    expect(t.takeException(), isNull);
    for (var n = 1; n <= 4; n++) {
      final r = t.getRect(_key('plan-table-$n'));
      expect(r.width, greaterThanOrEqualTo(48), reason: 'Tisch $n');
      expect(r.height, greaterThanOrEqualTo(48), reason: 'Tisch $n');
    }
    final scrollables = find.descendant(
      of: _key('floor-plan'),
      matching: find.byType(Scrollable),
    );
    final extents = [
      for (final e in scrollables.evaluate())
        (e as StatefulElement).state is ScrollableState
            ? (e.state as ScrollableState).position.maxScrollExtent
            : 0.0,
    ];
    expect(extents.any((x) => x > 0), isTrue, reason: '$extents');
    final screen = Offset.zero & const Size(1024, 600);
    final rest = t.getRect(_key('plan-rest'));
    expect(screen.contains(rest.topLeft), isTrue);
    expect(screen.contains(rest.bottomRight - const Offset(1, 1)), isTrue);
    // Das Raster rollt, die Reihe darunter bleibt stehen.
    final before = t.getRect(_key('plan-rest-5'));
    await t.drag(_key('plan-table-1'), const Offset(0, -200));
    await t.pumpAndSettle();
    expect(t.getRect(_key('plan-rest-5')), before);
    for (var n = 5; n <= 12; n++) {
      expect(
        t.getSize(_key('plan-rest-$n')).height,
        greaterThanOrEqualTo(48),
        reason: 'Tisch $n',
      );
    }
  });

  testWidgets('viele Hinweise "Küchenbon fehlt" über dem Plan auf 1024 x 600 '
      'mit Schrift 1,3: kein Überlauf, jeder Tisch bleibt erreichbar', (
    t,
  ) async {
    await _pumpPlan(t, size: const Size(1024, 600), textScale: 1.3);
    // Fünf Tische im Gastgarten mit gescheitertem Zettel: fünf Hinweise
    // oben, während das Lokal gewählt ist.
    for (var n = 20; n <= 24; n++) {
      final o = await tableOrder(ordersOf(t), number: n);
      await _slips(t, o.id, KitchenSlipState.failed);
    }
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(_key('floor-plan'), findsOneWidget);
    await _tap(t, 'plan-rest-12');
    expect(textOf(t, const Key('order-header')), 'Tisch 12');
  });

  testWidgets('Arabisch: Tisch 1 auf (0,0) liegt links von Tisch 2 auf (2,0); '
      'die Reihe darunter läuft von rechts', (t) async {
    await _pumpPlan(t, language: AppLanguage.ar);
    expect(t.takeException(), isNull);
    final one = t.getRect(_key('plan-table-1'));
    final two = t.getRect(_key('plan-table-2'));
    expect(one.right, lessThanOrEqualTo(two.left));
    expect(t.getRect(_key('plan-table-4')).left, moreOrLessEquals(one.left));
    expect(
      t.getRect(_key('plan-rest-6')).right,
      lessThanOrEqualTo(t.getRect(_key('plan-rest-5')).left),
    );
  });

  testWidgets('besetzter Tisch 15 ohne Raum und Theke 1 stehen in plan-rest '
      'des Lokals', (t) async {
    await _pumpPlan(t);
    await _orderOf(t, 15, 940);
    await draftOrder(t, orderId: 'theke-1', kind: OrderKind.counter, number: 1);
    expect(_in('plan-rest', _key('plan-rest-15')), findsOneWidget);
    expect(_in('plan-rest', _key('counter-tile-1')), findsOneWidget);
    expect(_key('table-tile-15'), findsNothing);
    // In dieser Reihenfolge: Tische ohne Platz, fremde Nummern, Theke.
    final twelve = t.getRect(_key('plan-rest-12'));
    final fifteen = t.getRect(_key('plan-rest-15'));
    final counter = t.getRect(_key('counter-tile-1'));
    bool after(Rect b, Rect a) =>
        b.top > a.top + 0.5 || (b.top > a.top - 0.5 && b.left > a.left);
    expect(after(fifteen, twelve), isTrue);
    expect(after(counter, fifteen), isTrue);
    await _tap(t, 'plan-rest-15');
    expect(textOf(t, const Key('order-header')), 'Tisch 15');
  });

  testWidgets('ein Platz für Tisch 30 im JSON des Lokals (von Hand): Lesen '
      'wirft nicht, Tisch 30 taucht nicht auf', (t) async {
    await _pumpPlan(t);
    final db = containerOf(t).read(databaseProvider);
    await db.customUpdate(
      'UPDATE settings SET rooms = ?',
      variables: [
        Variable<String>(
          '[{"key":"lokal","first":1,"count":12,"plan":{'
          '"1":{"x":0,"y":0,"shape":"square"},'
          '"30":{"x":6,"y":3,"shape":"square"}}},'
          '{"key":"gastgarten","first":20,"count":8,"plan":{}}]',
        ),
      ],
      updates: {db.settingsRows},
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(_key('floor-plan'), findsOneWidget);
    expect(_key('plan-table-1'), findsOneWidget);
    expect(_key('plan-table-30'), findsNothing);
    expect(_key('plan-rest-30'), findsNothing);
    expect(_key('plan-rest-2'), findsOneWidget);
  });
}
