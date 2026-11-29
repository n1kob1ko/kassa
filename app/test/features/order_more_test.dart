// "Mehr" in der Bestellung (Task 14, Spec 5.7 und 5.8): "Zwischenrechnung"
// am Bondrucker und "Tisch wechseln".

import 'dart:async';
import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

/// Eine falsche Küche, die sich jeden Zettel merkt.
class _Kitchen extends FakeKitchenService {
  final tickets = <KitchenTicket>[];

  @override
  Future<PrintOutcome> printTicket(
    KitchenTicket ticket,
    RegisterSettings settings,
  ) {
    tickets.add(ticket);
    return super.printTicket(ticket, settings);
  }
}

/// Der Eintrag ins Protokoll nach dem Druck scheitert.
class _NoInterimLog extends OrderRepository {
  _NoInterimLog(super.db, super.clock, super.days);

  @override
  Future<Order> recordInterim(String orderId, {required Staff staff}) async =>
      throw StateError('Datenbank voll');
}

/// Restaurant mit [tables] Tischen, Küchenbon am Bondrucker, mit oder ohne
/// Bondrucker ([printer]).
Future<_Kitchen> _pump(
  WidgetTester t, {
  int tables = 12,
  bool printer = true,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
  bool failingLog = false,
}) async {
  final k = _Kitchen();
  await pumpRestaurant(
    t,
    tables: tables,
    size: size,
    textScale: textScale,
    extra: [
      kitchenServiceProvider.overrideWithValue(k),
      if (failingLog)
        orderRepositoryProvider.overrideWith(
          (ref) => _NoInterimLog(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          ),
        ),
    ],
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      kitchenMode: KitchenMode.receiptPrinter,
      language: language,
      printerKind: printer ? PrinterKind.network : PrinterKind.none,
      printerAddress: printer ? '192.168.0.50' : null,
    ),
  );
  return k;
}

/// Tisch 5 (offen 24,70 €), alle Zettel gedruckt.
Future<Order> _tisch5(WidgetTester t, _Kitchen kitchen) async {
  final order = await tisch5(ordersOf(t), staff: await staffOf(t));
  await _slipsPrinted(t, order.id);
  kitchen.tickets.clear();
  await t.pumpAndSettle();
  return order;
}

Future<void> _slipsPrinted(WidgetTester t, String orderId) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(orderId)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
}

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _open(WidgetTester t, String tile) async {
  await t.tap(_key(tile));
  await t.pumpAndSettle();
}

Future<List<OrderEvent>> _interims(WidgetTester t, String id) async => [
  for (final e in await ordersOf(t).events(id))
    if (e.kind == OrderEventKind.interimPrinted) e,
];

/// Die Rasterdaten der Zwischenrechnungen als Text (die Bytes enthalten die
/// Zeilen in Klartext).
List<String> _printedTexts(WidgetTester t) => [
  for (final r in printerOf(t).rasters) latin1.decode(r, allowInvalid: true),
];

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
  testWidgets('"Mehr" zeigt Zwischenrechnung und Tisch wechseln; ohne '
      'Bondrucker fehlt Zwischenrechnung', (t) async {
    final kitchen = await _pump(t);
    await _tisch5(t, kitchen);
    await _open(t, 'table-tile-5');
    expect(_key('pay-order'), findsOneWidget);
    expect(_in(_key('order-more'), 'Mehr'), findsOneWidget);
    expect(t.getSize(_key('order-more')).height, greaterThanOrEqualTo(48));
    // Neben der großen Taste, in derselben Reihe.
    final more = t.getRect(_key('order-more'));
    final pay = t.getRect(_key('pay-order'));
    expect(more.center.dy, moreOrLessEquals(pay.center.dy, epsilon: 1));
    expect(more.left, greaterThan(pay.right));

    await _tap(t, 'order-more');
    expect(_key('order-more-sheet'), findsOneWidget);
    expect(_in(_key('order-more-interim'), 'Zwischenrechnung'), findsOne);
    expect(_in(_key('order-more-move'), 'Tisch wechseln'), findsOne);
    // Genau die zwei Einträge der Spec.
    expect(_key('cancel-all-open'), findsNothing);
    for (final k in [
      'order-more-interim',
      'order-more-move',
      'order-more-back',
    ]) {
      expect(t.getSize(_key(k)).height, greaterThanOrEqualTo(48), reason: k);
    }
    expect(find.text('Zuerst bestellen.'), findsNothing);
    await _tap(t, 'order-more-back');
    expect(_key('order-more-sheet'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);

    // Ohne Bondrucker: nur "Tisch wechseln".
    await setSettings(
      t,
      (s) => s.copyWith(printerKind: PrinterKind.none, printerAddress: null),
    );
    await _tap(t, 'order-more');
    expect(_key('order-more-interim'), findsNothing);
    expect(_key('order-more-move'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Zwischenrechnung druckt am Bondrucker, Eintrag interim_printed '
      'mit 24,70, Kachel "Zwischenrechnung"; nachbonieren nimmt das Zeichen '
      'weg', (t) async {
    final kitchen = await _pump(t);
    await _tisch5(t, kitchen);
    await _open(t, 'table-tile-5');
    await _tap(t, 'order-more');

    // Ein zweiter Tipp während des Drucks tut nichts.
    final hold = printerOf(t).hold = Completer<void>();
    await t.tap(_key('order-more-interim'));
    await t.pump();
    expect(
      textOf(t, const Key('interim-print-state')),
      'Zwischenrechnung wird gedruckt …',
    );
    await t.tap(_key('order-more-interim'));
    await t.pump();
    hold.complete();
    printerOf(t).hold = null;
    await t.pumpAndSettle();

    expect(printerOf(t).log.where((e) => e == 'raster'), hasLength(1));
    final paper = _printedTexts(t).single;
    expect('Zwischenrechnung. Keine Rechnung.'.allMatches(paper), hasLength(2));
    expect(paper, contains('Tisch 5'));
    expect(paper, contains('24,70'));
    // Kein Bon, keine Lade.
    expect(printerOf(t).printed, isEmpty);
    expect(printerOf(t).drawerOpened, 0);

    final logged = await _interims(t, tisch5Id);
    expect(logged, hasLength(1));
    expect(logged.single.details['totalCents'], 2470);
    expect(logged.single.staffName, 'Anna');
    // Zurück in der Bestellung.
    expect(_key('order-more-sheet'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    expect(find.text('Zwischenrechnung gedruckt.'), findsOneWidget);

    await _tap(t, 'back-to-tables');
    expect(_in(_key('table-tile-5'), 'Zwischenrechnung'), findsOneWidget);

    // Nachbonieren: das Zeichen ist weg.
    await _open(t, 'table-tile-5');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('table-tile-5'), 'Zwischenrechnung'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Druck scheitert: kein Eintrag, kein Zeichen', (t) async {
    final kitchen = await _pump(t);
    await _tisch5(t, kitchen);
    await _open(t, 'table-tile-5');
    await _tap(t, 'order-more');
    printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
    await _tap(t, 'order-more-interim');

    expect(_key('order-more-sheet'), findsOneWidget);
    expect(
      textOf(t, const Key('interim-print-state')),
      'Drucker nicht bereit. Das Papier ist leer.',
    );
    expect(await _interims(t, tisch5Id), isEmpty);
    expect((await ordersOf(t).find(tisch5Id))!.interimCurrent, isFalse);
    await _tap(t, 'order-more-back');
    await _tap(t, 'back-to-tables');
    expect(_in(_key('table-tile-5'), 'Zwischenrechnung'), findsNothing);

    // Noch einmal, jetzt mit Papier.
    await _open(t, 'table-tile-5');
    await _tap(t, 'order-more');
    expect(_key('interim-print-state'), findsNothing);
    printerOf(t).next = const PrintOutcome.ok();
    await _tap(t, 'order-more-interim');
    expect(await _interims(t, tisch5Id), hasLength(1));
    expect(_key('order-more-sheet'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('gedruckt, aber der Eintrag ins Protokoll scheitert: das Blatt '
      'sagt es, kein Zeichen', (t) async {
    final kitchen = await _pump(t, failingLog: true);
    await _tisch5(t, kitchen);
    await _open(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-interim');

    expect(printerOf(t).log.where((e) => e == 'raster'), hasLength(1));
    expect(_key('order-more-sheet'), findsOneWidget);
    expect(
      textOf(t, const Key('interim-print-state')),
      'Die Zwischenrechnung ist gedruckt, steht aber nicht im Protokoll.',
    );
    await _tap(t, 'order-more-back');
    await _tap(t, 'back-to-tables');
    expect(_in(_key('table-tile-5'), 'Zwischenrechnung'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Tisch wechseln: nur freie Tische; Tipp auf 8: Kopf "Tisch 8", '
      'Kachel 5 frei, Küche druckt "Tisch 5 ist jetzt Tisch 8"', (t) async {
    final kitchen = await _pump(t);
    await _tisch5(t, kitchen);
    await tableOrder(ordersOf(t), number: 3);
    await _slipsPrinted(t, 'bestellung-tisch-3');
    kitchen.tickets.clear();
    await t.pumpAndSettle();
    await _open(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');

    expect(_key('move-table-sheet'), findsOneWidget);
    expect(_key('move-table-5'), findsNothing, reason: 'der eigene Tisch');
    expect(_key('move-table-3'), findsNothing, reason: 'besetzt');
    for (final n in [1, 2, 4, 6, 7, 8, 9, 10, 11, 12]) {
      expect(_key('move-table-$n'), findsOneWidget, reason: 'Tisch $n');
    }
    expect(t.getSize(_key('move-table-8')).height, greaterThanOrEqualTo(48));
    expect(_in(_key('move-table-8'), 'Tisch 8'), findsOneWidget);

    await _tap(t, 'move-table-8');
    expect(_key('move-table-sheet'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 8');
    final stored = (await ordersOf(t).find(tisch5Id))!;
    expect((stored.kind, stored.number), (OrderKind.table, 8));
    expect(kitchen.tickets, hasLength(1));
    expect(kitchen.tickets.single.note, 'Tisch 5 ist jetzt Tisch 8');

    // Zahlen kennt den neuen Namen.
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    expect(textOf(t, const Key('order-pay-header')), 'Tisch 8');
    await _tap(t, 'order-pay-back');
    expect(textOf(t, const Key('order-header')), 'Tisch 8');

    await _tap(t, 'back-to-tables');
    expect(_in(_key('table-tile-8'), '24,70 €'), findsOneWidget);
    expect(_in(_key('table-tile-5'), '24,70 €'), findsNothing);
    // Kachel 5 ist frei: ein Tipp öffnet eine neue, leere Bestellung.
    await _open(t, 'table-tile-5');
    expect(textOf(t, const Key('order-header')), 'Tisch 5');
    expect(_key('ordered-lines'), findsNothing);
    await _tap(t, 'back-to-tables');
    await _open(t, 'table-tile-8');
    expect(textOf(t, const Key('order-header')), 'Tisch 8');
    expect(_key('ordered-lines'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Theke 1 an Tisch 3: geht', (t) async {
    final kitchen = await _pump(t);
    final placed = await ordersOf(t).placeRound(
      orderId: 'theke-1',
      kind: OrderKind.counter,
      number: 1,
      roundId: 'theke-1-runde-1',
      lines: const Cart.empty().add(teigtaschen),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    await _slipsPrinted(t, placed.order.id);
    kitchen.tickets.clear();
    await t.pumpAndSettle();
    await _open(t, 'counter-tile-1');
    expect(textOf(t, const Key('order-header')), 'Theke 1');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    await _tap(t, 'move-table-3');

    expect(textOf(t, const Key('order-header')), 'Tisch 3');
    final stored = (await ordersOf(t).find('theke-1'))!;
    expect((stored.kind, stored.number), (OrderKind.table, 3));
    expect(kitchen.tickets.single.note, 'Theke 1 ist jetzt Tisch 3');
    await _tap(t, 'back-to-tables');
    expect(_key('counter-tile-1'), findsNothing);
    expect(_in(_key('table-tile-3'), 'Theke 1'), findsNothing);
    expect(_key('table-tile-3'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('mit Zeilen in "Neu" ist Tisch wechseln gesperrt', (t) async {
    final kitchen = await _pump(t);
    await _tisch5(t, kitchen);
    await _open(t, 'table-tile-5');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await _tap(t, 'order-more');

    expect(find.text('Zuerst bestellen.'), findsNWidgets(2));
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsNothing);
    await _tap(t, 'order-more-interim');
    expect(printerOf(t).rasters, isEmpty);
    expect(_key('interim-print-state'), findsNothing);
    expect(await _interims(t, tisch5Id), isEmpty);
    final stored = (await ordersOf(t).find(tisch5Id))!;
    expect(stored.number, 5);

    // Ein freier Tisch ohne Zeile: nichts offen.
    await _tap(t, 'order-more-back');
    await _tap(t, 'back-to-tables');
    await _open(t, 'table-tile-9');
    await _tap(t, 'order-more');
    expect(find.text('Nichts offen.'), findsNWidgets(2));
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('kein Tisch frei: "Kein Tisch ist frei."', (t) async {
    final kitchen = await _pump(t, tables: 2);
    await tableOrder(ordersOf(t), number: 1);
    await tableOrder(ordersOf(t), number: 2);
    kitchen.tickets.clear();
    await t.pumpAndSettle();
    await _open(t, 'table-tile-1');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsOneWidget);
    expect(find.text('Kein Tisch ist frei.'), findsOneWidget);
    expect(find.byKey(const Key('move-table-2')), findsNothing);
    await _tap(t, 'move-table-back');
    expect(_key('order-more-sheet'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final language in AppLanguage.values) {
    testWidgets('${language.name}, große Schrift, 1024 x 600: kein Überlauf', (
      t,
    ) async {
      final kitchen = await _pump(
        t,
        size: const Size(1024, 600),
        textScale: 1.3,
        language: language,
      );
      await _tisch5(t, kitchen);
      await _open(t, 'table-tile-5');
      _expectClean(t, '${language.name}: Bestellung');
      final more = t.getRect(_key('order-more'));
      expect(more.bottom, lessThanOrEqualTo(600));
      await _tap(t, 'order-more');
      _expectClean(t, '${language.name}: Mehr');
      printerOf(t).next = const PrintOutcome.failed(PrintProblem.unreachable);
      await _tap(t, 'order-more-interim');
      _expectClean(t, '${language.name}: Druckfehler');
      await _tap(t, 'order-more-move');
      _expectClean(t, '${language.name}: Tisch wechseln');
      await _tap(t, 'move-table-back');
      await _tap(t, 'order-more-back');
      await tapItem(t, 'cola');
      await t.pumpAndSettle();
      await _tap(t, 'order-more');
      _expectClean(t, '${language.name}: gesperrt');
    });
  }
}
