// "2. Gang abrufen" in der Bestellung, "2. Gang wartet" an der Kachel und der
// Eintrag im Protokoll (Spec 5.2, Abrufen und Zeigen).

import 'package:flutter_riverpod/misc.dart' show Override;

import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/orders/course_call.dart';
import 'package:kassa/features/orders/tables_screen.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show queryRows, setUpPrinter;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/station_rig.dart';
import '../support/stations.dart';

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

  /// Wie oft der Zettel "ABRUF" kam.
  int get fired => tickets.where((t) => t.banner == 'ABRUF').length;
}

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Finder _tile(int n) => _key('table-tile-$n');

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _openTable(WidgetTester t, int n) async {
  await t.tap(_tile(n));
  await t.pumpAndSettle();
}

/// Restaurant mit 12 Tischen, Küchenbon am Bondrucker (falsche Küche), Gänge
/// [courses] an oder aus.
Future<_Kitchen> _pump(
  WidgetTester t, {
  bool courses = true,
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  List<Override> extra = const [],
}) async {
  final k = _Kitchen();
  await pumpRestaurant(
    t,
    size: size,
    brightness: brightness,
    extra: [kitchenServiceProvider.overrideWithValue(k), ...extra],
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      coursesEnabled: courses,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
  return k;
}

/// Setzt jeden Zettel auf [state] ("gedruckt": der Rundenzettel ist da).
Future<void> _allSlips(WidgetTester t, KitchenSlipState state) async {
  final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await repo.forOrder(tisch5GaengeId)) {
    await repo.setState(s.id, state);
  }
  await t.pumpAndSettle();
}

/// Tisch 5: Cola sofort, Huhn Bowl im 2. Gang; der Rundenzettel ist gedruckt.
Future<Order> _withCourse2(WidgetTester t) async {
  final o = await placeWithCourses(ordersOf(t), staff: await staffOf(t));
  await _allSlips(t, KitchenSlipState.printed);
  return o;
}

/// Tisch 5: Cola sofort, Teigtaschen im 2. Gang, Huhn Bowl im 3. Gang.
Future<Order> _withCourses2And3(WidgetTester t) async {
  final placed = await ordersOf(t).placeRound(
    orderId: tisch5GaengeId,
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-gaenge-runde-1',
    lines: const Cart.empty()
        .add(cola)
        .nextCourse(1)
        .add(teigtaschen)
        .nextCourse(1)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: await staffOf(t),
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  await _allSlips(t, KitchenSlipState.printed);
  return placed.order;
}

Future<int> _count(WidgetTester t, String sql) async =>
    (await queryRows(t, sql)).single['c']! as int;

Future<int> _calledEvents(WidgetTester t) => _count(
  t,
  "SELECT COUNT(*) AS c FROM order_events WHERE kind = 'course_called'",
);

Future<int> _courseSlips(WidgetTester t) =>
    _count(t, "SELECT COUNT(*) AS c FROM kitchen_slips WHERE kind = 'course'");

bool _callOn(WidgetTester t) =>
    t.widget<Pressable>(_key('call-course')).onTap != null;

Future<void> _payAll(WidgetTester t, Order o) async {
  final bill = billOf(o);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-${o.id}',
        cart: bill,
        givenCents: bill.totalCents,
        staff: await staffOf(t),
      );
  await t.pumpAndSettle();
}

/// Reihenfolge auf dem Bildschirm: erst die Zeile (oben), dann links nach
/// rechts (im Arabischen spiegelt es; hier nur Deutsch).
bool _before(WidgetTester t, Finder a, Finder b) {
  final pa = t.getTopLeft(a);
  final pb = t.getTopLeft(b);
  return pa.dy < pb.dy || (pa.dy == pb.dy && pa.dx < pb.dx);
}

/// Tisch 5 mit allen fünf Zeichen: Kartenzahlung offen, Küchenbon fehlt,
/// 2. Gang wartet, Nicht bestellt, Zwischenrechnung.
Future<Order> _fiveMarks(WidgetTester t) async {
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  final o = await placeWithCourses(orders, staff: anna);
  final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await repo.forOrder(tisch5GaengeId)) {
    await repo.setState(s.id, KitchenSlipState.failed);
  }
  await orders.recordInterim(tisch5GaengeId, staff: anna);
  await orders.saveDraft(
    orderId: tisch5GaengeId,
    kind: OrderKind.table,
    number: 5,
    draft: const Cart.empty().add(cola),
    staff: anna,
  );
  await orders.lockForPayment(
    cart: billOf(o, {'cola': 1}),
    paymentId: 'zahlung-5',
  );
  await t.pumpAndSettle();
  return o;
}

void main() {
  testWidgets('Tisch 5 mit Gängen: Taste "2. Gang abrufen" über "Zahlen"; Tipp '
      'druckt ABRUF in der Küche, nichts an der Bar; Marke "wartet" weg, '
      '"2. Gang" bleibt', (t) async {
    final rig = StationRig();
    await pumpRestaurant(t, extra: rig.overrides);
    await setSettings(t, (s) => rig.settings(s).copyWith(coursesEnabled: true));
    final o = await _withCourse2(t);
    await _openTable(t, 5);

    final call = _key('call-course');
    expect(call, findsOneWidget);
    expect(_in(call, '2. Gang abrufen'), findsOneWidget);
    expect(t.getSize(call).height, greaterThanOrEqualTo(56));
    // Ganze Breite der Spalte: von der großen Taste bis "Mehr".
    expect(t.getTopLeft(call).dx, t.getTopLeft(_key('pay-order')).dx);
    expect(t.getTopRight(call).dx, t.getTopRight(_key('order-more')).dx);
    expect(
      t.getBottomLeft(call).dy,
      lessThan(t.getTopLeft(_key('pay-order')).dy),
    );
    final bowl = lineOfItem(o, 'huhn-bowl');
    expect(_key('line-waiting-${bowl.id}'), findsOneWidget);

    // Liegt etwas in "Neu", bleibt "Bestellen" die große Taste; "Abrufen"
    // steht darüber und geht.
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    expect(_key('place-order'), findsOneWidget);
    expect(_key('pay-order'), findsNothing);
    expect(
      t.getBottomLeft(call).dy,
      lessThan(t.getTopLeft(_key('place-order')).dy),
    );
    expect(_callOn(t), isTrue);

    final before = rig.rendered.length;
    await _tap(t, 'call-course');
    expect(rig.rendered.length - before, 1);
    expect(rig.rendered.last.banner, 'ABRUF');
    expect(rig.rendered.last.title, 'KÜCHE');
    expect(rig.kitchen.log, isNotEmpty);
    expect(rig.bar.log, isEmpty);
    expect(rig.receipt.log, isEmpty);
    expect(call, findsNothing);
    expect(_key('line-waiting-${bowl.id}'), findsNothing);
    expect(_in(_key('line-course-${bowl.id}'), '2. Gang'), findsOneWidget);
    expect(await _calledEvents(t), 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('zwei schnelle Tipps: ein Eintrag course_called, ein Zettel', (
    t,
  ) async {
    final k = await _pump(t);
    await _withCourses2And3(t);
    await _openTable(t, 5);
    await t.tap(_key('call-course'));
    await t.tap(_key('call-course'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(await _calledEvents(t), 1);
    expect(await _courseSlips(t), 1);
    expect(k.fired, 1);
    expect((await ordersOf(t).find(tisch5GaengeId))!.courseCalled, 2);
  });

  testWidgets('Gänge 2 und 3: nach dem ersten Abruf heißt die Taste "3. Gang '
      'abrufen"', (t) async {
    final k = await _pump(t);
    await _withCourses2And3(t);
    await _openTable(t, 5);
    expect(_in(_key('call-course'), '2. Gang abrufen'), findsOneWidget);
    await t.tap(_key('call-course'));
    // Sofort, noch ohne auf die Datenbank zu warten: die Taste zeigt den
    // nächsten Gang und nimmt solange keinen Tipp.
    await t.pump();
    expect(_in(_key('call-course'), '3. Gang abrufen'), findsOneWidget);
    await t.pumpAndSettle();
    expect(_in(_key('call-course'), '3. Gang abrufen'), findsOneWidget);
    expect(_callOn(t), isTrue);
    expect(find.text('2. Gang abrufen'), findsNothing);
    await _tap(t, 'call-course');
    expect(_key('call-course'), findsNothing);
    expect(k.fired, 2);
    expect((await ordersOf(t).find(tisch5GaengeId))!.courseCalled, 3);
  });

  testWidgets('Küchendrucker aus beim Abruf: "Küchenbon fehlt"; "Drucken" '
      'druckt den Zettel ABRUF einmal', (t) async {
    final k = await _pump(t);
    await _withCourse2(t);
    k.next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _openTable(t, 5);
    await _tap(t, 'call-course');
    expect(k.fired, 1);
    expect(_key('kitchen-missing'), findsOneWidget);
    await _tap(t, 'back-to-tables');
    expect(_in(_tile(5), 'Küchenbon fehlt'), findsOneWidget);

    k.next = const PrintOutcome.ok();
    await _openTable(t, 5);
    await _tap(t, 'kitchen-missing-print');
    expect(k.fired, 2);
    expect(k.tickets.last.banner, 'ABRUF');
    expect(_key('kitchen-missing'), findsNothing);
    final slips = await containerOf(t)
        .read(kitchenSlipRepositoryProvider)
        .forOrder(tisch5GaengeId);
    expect(
      [
        for (final s in slips.where((s) => s.kind == KitchenSlipKind.course))
          s.state,
      ],
      [KitchenSlipState.printed],
    );
  });

  testWidgets('Schalter "Gänge" nach dem Bestellen ausgeschaltet (über die '
      'Datenbank): Taste steht trotzdem da', (t) async {
    await _pump(t);
    await _withCourse2(t);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: false));
    await _openTable(t, 5);
    expect(_key('next-course'), findsNothing);
    expect(_key('call-course'), findsOneWidget);
    expect(_in(_key('call-course'), '2. Gang abrufen'), findsOneWidget);
    await _tap(t, 'call-course');
    expect(_key('call-course'), findsNothing);
    expect((await ordersOf(t).find(tisch5GaengeId))!.courseCalled, 2);
  });

  testWidgets('Kachel zeigt "2. Gang wartet" nach "Küchenbon fehlt"; zwölf '
      'Tische auf 1024 x 600 ohne Rollen mit allen fünf Zeichen an einer '
      'Kachel', (t) async {
    await _pump(t);
    await _fiveMarks(t);
    // Roomy: alle fünf Zeichen, in der Reihenfolge der Spec.
    final marks = [
      'Kartenzahlung offen',
      'Küchenbon fehlt',
      '2. Gang wartet',
      'Nicht bestellt',
      'Zwischenrechnung',
    ];
    for (final m in marks) {
      expect(_in(_tile(5), m), findsOneWidget, reason: m);
    }
    for (var i = 1; i < marks.length; i++) {
      expect(
        _before(t, _in(_tile(5), marks[i - 1]), _in(_tile(5), marks[i])),
        isTrue,
        reason: '${marks[i - 1]} vor ${marks[i]}',
      );
    }
    expect(_key('tile-waiting-$tisch5GaengeId'), findsOneWidget);

    // 1024 x 600: zwölf Tische ohne Rollen; die Kachel kürzt von hinten.
    await _pump(t, size: const Size(1024, 600));
    await _fiveMarks(t);
    final screen = t.getRect(find.byType(TablesScreen));
    for (var n = 1; n <= 12; n++) {
      final tile = t.getRect(_tile(n));
      expect(tile.bottom, lessThanOrEqualTo(screen.bottom), reason: 'Tisch $n');
    }
    for (final m in marks.take(3)) {
      expect(_in(_tile(5), m), findsOneWidget, reason: m);
    }
    expect(_in(_tile(5), 'Nicht bestellt'), findsNothing);
    expect(_in(_tile(5), 'Zwischenrechnung'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('alles bezahlt, Gang 2 wartet: Kachel 0,00 € und "2. Gang '
      'wartet"; Tipp öffnet; Abruf → Übersicht, Tisch 5 frei', (t) async {
    await _pump(t);
    final o = await _withCourse2(t);
    await _payAll(t, o);
    expect(_in(_tile(5), '0,00 €'), findsOneWidget);
    expect(_in(_tile(5), '2. Gang wartet'), findsOneWidget);
    await _openTable(t, 5);
    expect(_key('order-header'), findsOneWidget);
    expect(_key('tables-screen'), findsNothing);
    expect(_in(_key('call-course'), '2. Gang abrufen'), findsOneWidget);
    await _tap(t, 'call-course');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('order-header'), findsNothing);
    expect(await ordersOf(t).watchOpen().first, isEmpty);
    expect((await ordersOf(t).find(tisch5GaengeId))!.state, OrderState.closed);
    expect(_in(_tile(5), '2. Gang wartet'), findsNothing);
  });

  testWidgets('gesperrte Bestellung (unklare Kartenzahlung): Taste gesperrt', (
    t,
  ) async {
    await _pump(t);
    final o = await _withCourse2(t);
    await ordersOf(t)
        .lockForPayment(cart: billOf(o, {'cola': 1}), paymentId: 'zahlung-1');
    final locked = (await ordersOf(t).find(tisch5GaengeId))!;
    expect(locked.isLocked, isTrue);
    final db = containerOf(t).read(databaseProvider);
    // Die Bestellung am Bildschirm verlässt eine gesperrte Bestellung von
    // selbst; die Taste für sich wird darum mit der gesperrten Bestellung
    // gebaut.
    await t.pumpWidget(const SizedBox());
    await pumpApp(
      t,
      CourseCallButton(order: locked),
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    await t.pumpAndSettle();
    expect(_key('call-course'), findsOneWidget);
    expect(_in(_key('call-course'), '2. Gang abrufen'), findsOneWidget);
    expect(_callOn(t), isFalse);
    await t.tap(_key('call-course'));
    await t.pumpAndSettle();
    expect(_key('call-course-failed'), findsNothing);
    final events = await db
        .customSelect(
          "SELECT COUNT(*) AS c FROM order_events WHERE kind = 'course_called'",
        )
        .getSingle();
    expect(events.data['c'], 0);
  });

  testWidgets('Speicherfehler: Satz steht da, kein Eintrag, Taste geht '
      'wieder', (t) async {
    final k = await _pump(t);
    await _withCourse2(t);
    final db = containerOf(t).read(databaseProvider);
    await db.customStatement(
      'CREATE TRIGGER nicht_speichern BEFORE INSERT ON order_events '
      "WHEN NEW.kind = 'course_called' "
      "BEGIN SELECT RAISE(ABORT, 'nein'); END",
    );
    await _openTable(t, 5);
    await _tap(t, 'call-course');
    expect(_key('call-course-failed'), findsOneWidget);
    expect(
      find.text('Der Abruf wurde nicht gespeichert. Bitte noch einmal.'),
      findsOneWidget,
    );
    expect(
      t.getTopLeft(_key('call-course-failed')).dy,
      greaterThan(t.getBottomLeft(_key('call-course')).dy - 1),
    );
    expect(_in(_key('call-course'), '2. Gang abrufen'), findsOneWidget);
    expect(_callOn(t), isTrue);
    expect(await _calledEvents(t), 0);
    expect(k.fired, 0);
    expect((await ordersOf(t).find(tisch5GaengeId))!.courseCalled, 1);

    await db.customStatement('DROP TRIGGER nicht_speichern');
    await _tap(t, 'call-course');
    expect(_key('call-course-failed'), findsNothing);
    expect(_key('call-course'), findsNothing);
    expect(await _calledEvents(t), 1);
    expect(k.fired, 1);
  });

  testWidgets('Reiter "Bestellungen": "2. Gang abgerufen" mit Zeit und '
      'Person', (t) async {
    await _pump(t);
    await _withCourse2(t);
    await ordersOf(t)
        .callCourse(tisch5GaengeId, staff: await staffOf(t), kitchenOn: false);
    await t.pumpAndSettle();
    final seq = (await ordersOf(t).events(tisch5GaengeId))
        .firstWhere((e) => e.kind == OrderEventKind.courseCalled)
        .seq;
    await _tap(t, 'tab-Bons');
    await _tap(t, 'bons-tab-orders');
    await _tap(t, 'order-row-$tisch5GaengeId');
    final entry = _key('order-log-entry-$seq');
    expect(_in(entry, '2. Gang abgerufen'), findsOneWidget);
    expect(
      t.widget<Text>(_key('log-course-called-$seq')).data,
      '2. Gang abgerufen',
    );
    expect(_in(entry, '18:42'), findsOneWidget);
    expect(_in(entry, 'Anna'), findsOneWidget);
    expect(find.text('Anderer Eintrag'), findsNothing);
  });

  testWidgets('Bildschirmleser: Taste sagt "2. Gang abrufen", Kachel sagt '
      '"2. Gang wartet"', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t);
    await _withCourse2(t);
    // Die Kachel ist eine Taste, ihr Text nennt den wartenden Gang.
    expect(
      t.getSemantics(_tile(5)).getSemanticsData().flagsCollection.isButton,
      isTrue,
    );
    expect(
      t.getSemantics(_in(_tile(5), '2. Gang wartet')).label,
      contains('2. Gang wartet'),
    );
    await _openTable(t, 5);
    final call = t.getSemantics(_key('call-course')).getSemanticsData();
    expect(call.flagsCollection.isButton, isTrue);
    expect(call.flagsCollection.isEnabled, Tristate.isTrue);
    expect(
      t.getSemantics(_in(_key('call-course'), '2. Gang abrufen')).label,
      contains('2. Gang abrufen'),
    );
    handle.dispose();
  });
}
