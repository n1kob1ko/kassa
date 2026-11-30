// Stufe 3b, Task 13 (Spec 7): ein ganzer Abend im Restaurant mit Räumen,
// Plan, Bar als Station und Gängen, über die echten Bildschirme. Lokal (Tisch
// 1 bis 12) hat einen Plan, der Gastgarten (Tisch 20 bis 27) nicht. Jeder
// Schritt ist ein Tipp auf eine Taste; nur das Prüfen liest die Datenbank.
// Zweiter Test: derselbe Ablauf "Bon, Küchenzettel, Entwurf, Protokoll" wie
// in `stufe_3b_off_test.dart`, jetzt mit zwei Räumen und Plan: dieselben
// Ausdrucke und Einträge.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/course_states.dart';
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/rooms.dart';
import '../support/station_rig.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _tapFinder(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Die erste Zeile mit einem Schlüssel, der mit [prefix] beginnt und [text]
/// enthält.
Finder _row(String prefix, String text) => find
    .ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith(prefix);
      }),
    )
    .first;

/// Tippt die Artikel an; `'-'` ist die Taste "Nächster Gang".
Future<void> _add(WidgetTester t, List<String> steps) async {
  for (final s in steps) {
    if (s == '-') {
      await _tap(t, 'next-course');
    } else {
      await tapItem(t, s);
      await t.pumpAndSettle();
    }
  }
}

/// Öffnet den Tisch mit dem Schlüssel [tile], tippt [steps] und "Bestellen":
/// zurück in der Übersicht.
Future<void> _order(WidgetTester t, String tile, List<String> steps) async {
  await _tap(t, tile);
  await _add(t, steps);
  await _tap(t, 'place-order');
  expect(_key('tables-screen'), findsOneWidget, reason: 'nach Bestellen');
}

/// Die Bestellung an Tisch [number], wie die Datenbank sie hält.
Future<Order> _orderAt(WidgetTester t, int number) async {
  final id = (await queryRows(
    t,
    "SELECT id FROM orders WHERE number = $number AND kind = 'table'",
  )).single['id']! as String;
  return (await ordersOf(t).find(id))!;
}

/// Räume, Stationen und Gänge: Restaurant mit Lokal (Plan) und Gastgarten.
Future<StationRig> _pumpEvening(WidgetTester t) async {
  final rig = StationRig();
  await pumpChefRooms(t, extra: rig.overrides);
  await setSettings(t, (s) => rig.settings(s).copyWith(coursesEnabled: true));
  return rig;
}

/// Jeder Text aus der Datenbank, in dem ein Raum stehen könnte: Bons,
/// Zeilen, Protokoll, Zettel, Liste "noch zu senden".
Future<List<String>> _textsOfEverything(WidgetTester t) async {
  final out = <String>[];
  for (final table in [
    'receipts',
    'receipt_lines',
    'receipt_line_options',
    'order_events',
    'orders',
    'order_lines',
    'kitchen_slips',
    'outbox',
  ]) {
    for (final r in await queryRows(t, 'SELECT * FROM $table')) {
      out.add('$table: ${jsonEncode(r, toEncodable: (o) => '$o')}');
    }
  }
  return out;
}

void main() {
  testWidgets('ein Abend mit Räumen und Plan: Tisch 3 im Plan, Tisch 21 im '
      'Gastgarten, Tisch wechseln von 21 auf 5, langer Tipp zeigt Allergene, '
      'getrennt zahlen, Tagesabschluss. Am Ende: jeder Bon nennt "Tisch N" '
      'ohne Raum; Summe des Tages = Summe der Bons; Protokoll und "noch zu '
      'senden" ohne Raum', (t) async {
    final rig = await _pumpEvening(t);
    await containerOf(t)
        .read(catalogRepositoryProvider)
        .setItemAllergens('huhn-bowl', {'A', 'N', 'F'});
    await t.pumpAndSettle();

    // Das Lokal ist gewählt und zeigt den Plan.
    expect(_key('room-tabs'), findsOneWidget);
    expect(_key('floor-plan'), findsOneWidget);
    expect(_key('plan-table-3'), findsOneWidget);
    expect(_key('table-tile-21'), findsNothing);

    // Tisch 3 im Plan: Cola ×2, Teigtaschen.
    await _order(t, 'plan-table-3', ['cola', 'cola', 'teigtaschen']);
    expect(
      _in(_key('plan-table-3'), formatEuro(2 * 315 + 650)),
      findsOneWidget,
    );
    expect([for (final k in rig.rendered) k.orderName], everyElement('Tisch 3'));

    // Gastgarten: Tisch 21, Limonade sofort, Pommes im 2. Gang.
    await _tap(t, 'room-tab-gastgarten');
    expect(_key('floor-plan'), findsNothing);
    await _order(t, 'table-tile-21', ['limonade', '-', 'pommes']);
    expect(_in(_key('table-tile-21'), '2. Gang wartet'), findsOneWidget);
    expect(
      t.getSemantics(_key('room-tab-gastgarten')).label,
      'Gastgarten, 1 Tisch besetzt',
    );

    // Tisch wechseln von 21 auf 5: das Blatt ist nach Räumen gegliedert, die
    // besetzten Tische (3, 21) fehlen.
    await _tap(t, 'table-tile-21');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsOneWidget);
    expect(_key('move-room-lokal'), findsOneWidget);
    expect(_key('move-room-gastgarten'), findsOneWidget);
    expect(_key('move-table-3'), findsNothing);
    expect(_key('move-table-21'), findsNothing);
    expect(_key('move-table-22'), findsOneWidget);
    final moved = rig.rendered.where((k) => k.kind == KitchenTicketKind.moved);
    expect(moved, isEmpty);
    await _tap(t, 'move-table-5');
    await _tap(t, 'back-to-tables');
    // Tisch 5 steht im Lokal ohne Platz im Plan; der Tisch 21 ist wieder frei.
    expect(_key('table-tile-21'), findsOneWidget);
    expect(_in(_key('table-tile-21'), '2. Gang wartet'), findsNothing);
    await _tap(t, 'room-tab-lokal');
    expect(_key('plan-rest-5'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('plan-rest-5'),
        matching: _key('plan-mark-waiting'),
      ),
      findsOneWidget,
    );
    expect(
      [
        for (final k in rig.rendered.where((k) => k.kind == KitchenTicketKind.moved))
          (k.title, k.orderName, k.note),
      ],
      [
        ('KÜCHE', 'Tisch 5', 'Tisch 21 ist jetzt Tisch 5'),
        ('BAR', 'Tisch 5', 'Tisch 21 ist jetzt Tisch 5'),
      ],
    );
    final five = await _orderAt(t, 5);
    expect(
      (await ordersOf(t).events(five.id)).last.details,
      containsPair('fromName', 'Tisch 21'),
    );

    // Langer Tipp auf Huhn Bowl in der Bestellung an Tisch 5: das Blatt
    // zeigt die Allergene A, F, N; die Cola ohne Angabe zeigt "nicht erfasst".
    await _tap(t, 'plan-rest-5');
    await t.tap(_key('cat-${catalog.item('huhn-bowl').categoryId}'));
    await t.pump();
    await t.longPress(_key('item-huhn-bowl'));
    await t.pumpAndSettle();
    expect(_key('sold-out-sheet'), findsOneWidget);
    expect(_key('sold-out-allergens'), findsOneWidget);
    for (final l in ['A', 'F', 'N']) {
      expect(_key('sold-out-allergens-$l'), findsOneWidget, reason: l);
    }
    expect(_key('sold-out-allergens-G'), findsNothing);
    expect(_key('sold-out-allergens-unknown'), findsNothing);
    await t.tapAt(const Offset(4, 4));
    await t.pumpAndSettle();
    expect(_key('sold-out-sheet'), findsNothing);
    await t.tap(_key('cat-${catalog.item('cola').categoryId}'));
    await t.pump();
    await t.longPress(_key('item-cola'));
    await t.pumpAndSettle();
    expect(_key('sold-out-allergens-unknown'), findsOneWidget);
    await t.tapAt(const Offset(4, 4));
    await t.pumpAndSettle();
    await _tap(t, 'back-to-tables');

    // Tisch 5: Abruf, dann alles bar.
    await _tap(t, 'plan-rest-5');
    await _tap(t, 'call-course');
    expect(_key('call-course'), findsNothing);
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'order-done');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('plan-rest-5'), findsOneWidget);

    // Tisch 3 getrennt: erst eine Cola, dann der Rest, beide bar.
    await _tap(t, 'plan-table-3');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-split');
    expect(_key('split-screen'), findsOneWidget);
    await _tapFinder(t, _row('split-table-', 'Cola 0,33 l'));
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsOneWidget);
    await _tap(t, 'split-take-all');
    await _tap(t, 'split-continue');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'order-done');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('plan-table-3'), '0,00 €'), findsNothing);
    expect(
      t.getSemantics(_key('room-tab-gastgarten')).label,
      'Gastgarten',
    );

    // --- Prüfen: die Bons ---------------------------------------------------
    final orders = ordersOf(t);
    final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
    final receipts = await queryRows(
      t,
      "SELECT order_name, total_cents FROM receipts WHERE kind = 'sale' "
      'ORDER BY number',
    );
    expect([for (final r in receipts) r['order_name']], [
      'Tisch 5',
      'Tisch 3',
      'Tisch 3',
    ]);
    final all = [
      for (final r in await queryRows(t, 'SELECT id FROM orders ORDER BY rowid'))
        (await orders.find(r['id']! as String))!,
    ];
    expect(all.map((o) => o.number).toSet(), {3, 5});
    for (final o in all) {
      expect(o.state, OrderState.closed, reason: o.id);
      for (final s in await slips.forOrder(o.id)) {
        expect(s.state, KitchenSlipState.printed, reason: '${o.id} ${s.id}');
      }
      final (db, replay) = await courseStatesOf(orders, o.id);
      expect(replay, db, reason: 'replayOrder ${o.id}');
    }
    // Kein Raum auf den Zetteln, im Protokoll, auf den Bons und in der Liste
    // "noch zu senden".
    final roomWords = RegExp('lokal|gastgarten', caseSensitive: false);
    for (final text in await _textsOfEverything(t)) {
      expect(roomWords.hasMatch(text), isFalse, reason: text);
    }
    for (final k in rig.rendered) {
      expect(
        roomWords.hasMatch('${k.orderName} ${k.note} ${k.banner} ${k.title}'),
        isFalse,
      );
      expect(k.orderName, matches(RegExp(r'^Tisch \d+$')));
    }
    expect(
      await queryRows(t, "SELECT id FROM outbox WHERE kind = 'receipt'"),
      hasLength(3),
    );
    expect(t.takeException(), isNull);

    // --- Der Tagesabschluss -------------------------------------------------
    await _tap(t, 'tab-Abschluss');
    expect(_key('close-open-orders'), findsNothing);
    int price(String id) =>
        catalog.item(id).priceCents + catalog.item(id).depositCents;
    final expectedTotal =
        2 * price('cola') +
        price('teigtaschen') +
        price('limonade') +
        price('pommes');
    final total = [
      for (final r in receipts) r['total_cents']! as int,
    ].fold(0, (a, b) => a + b);
    expect(total, expectedTotal, reason: 'Summe des Tages = Summe der Bons');
    expect(textOf(t, const Key('income-total')), formatEuro(total));
    await tapKeys(t, '0');
    await _tap(t, 'set-float');
    final expected = textOf(t, const Key('expected-cash'));
    final digits = expected.replaceAll(RegExp(r'[^0-9,]'), '');
    await tapKeys(t, digits.split('').join(' '));
    await _tap(t, 'count-next');
    await tapKeys(t, '0');
    await _tap(t, 'close-day');
    expect(find.text('Der Tag ist abgeschlossen.'), findsOneWidget);
    expect(
      await queryRows(
        t,
        'SELECT id FROM orders WHERE locked_by_payment_id IS NOT NULL',
      ),
      isEmpty,
    );
    // Auch nach dem Abschluss steht kein Raum in den Bons.
    for (final text in await _textsOfEverything(t)) {
      expect(roomWords.hasMatch(text), isFalse, reason: text);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('mit zwei Räumen und Plan: Bestellen, Storno, Tisch wechseln '
      'über die Bildschirme: Zettel, Entwurf und Protokoll wie ohne Räume '
      '(wie in `stufe_3b_off_test.dart`), der Bon nennt "Tisch 8"', (t) async {
    final kitchenPrinter = FakePrinter();
    final tickets = <KitchenTicket>[];
    await pumpChefRooms(
      t,
      extra: [
        kitchenPrinterProvider.overrideWithValue(kitchenPrinter),
        kitchenImageRendererProvider.overrideWithValue((
          ticket, {
          required widthDots,
        }) async {
          tickets.add(ticket);
          return MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));
        }),
      ],
    );
    await setSettings(
      t,
      (s) => s.copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.168.0.50',
        kitchenMode: KitchenMode.kitchenPrinter,
        kitchenPrinterKind: PrinterKind.network,
        kitchenPrinterAddress: '192.168.0.60',
      ),
    );

    // Bestellen an Tisch 5 (im Lokal, nicht im Plan): Cola und Bowl.
    await _tap(t, 'plan-rest-5');
    await tapItem(t, 'cola');
    await tapItem(t, 'huhn-bowl');
    await t.pumpAndSettle();
    await t.tap(_key('opt-${xxl.id}'));
    await t.pump();
    await t.tap(_key('opt-${nudeln.id}'));
    await t.pump();
    await _tap(t, 'add-to-cart');
    // Der Entwurf: Zeilen mit Kennung, Artikel, Menge und Optionen, kein
    // Gang, keine Station, kein Raum.
    expect(
      jsonDecode(
        (await queryRows(t, 'SELECT draft_json FROM orders'))
                .single['draft_json']!
            as String,
      ),
      {
        'lines': [
          {
            'lineId': isA<String>(),
            'itemId': 'cola',
            'quantity': 1,
            'optionIds': <String>[],
          },
          {
            'lineId': isA<String>(),
            'itemId': 'huhn-bowl',
            'quantity': 1,
            'optionIds': [xxl.id, nudeln.id],
          },
        ],
      },
    );
    await _tap(t, 'place-order');
    expect(kitchenPrinter.rasters, hasLength(1));
    final order = (await ordersOf(t).forBons()).single;
    final cola = lineOfItem(order, 'cola');
    final bowl = lineOfItem(order, 'huhn-bowl');

    // Storno der Cola.
    await _tap(t, 'plan-rest-5');
    await _tap(t, 'ordered-line-${cola.id}');
    await _tap(t, 'cancel-reason-wrongEntry');
    await _tap(t, 'cancel-confirm');

    // Tisch wechseln: von 5 auf 8, beide im Lokal.
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-room-lokal'), findsOneWidget);
    await _tap(t, 'move-table-8');

    expect(kitchenPrinter.rasters, hasLength(3));
    expect(printerOf(t).rasters, isEmpty);
    expect([for (final k in tickets) k.title], ['KÜCHE', 'KÜCHE', 'KÜCHE']);
    expect(
      [for (final k in tickets) k.kind],
      [
        KitchenTicketKind.order,
        KitchenTicketKind.voided,
        KitchenTicketKind.moved,
      ],
    );
    expect(
      [for (final k in tickets) k.orderName],
      ['Tisch 5', 'Tisch 5', 'Tisch 8'],
    );
    expect([for (final k in tickets) k.banner], [null, 'STORNO', null]);
    expect(tickets[2].note, 'Tisch 5 ist jetzt Tisch 8');
    expect(_linesOf(tickets[0]), [
      '1 Cola 0,33 l',
      '1 Huhn Bowl [XXL, Nudeln]',
    ]);
    expect(_linesOf(tickets[1]), ['1 Cola 0,33 l']);
    for (final k in tickets) {
      expect(k.language, AppLanguage.de);
      expect(k.number, isNull);
      expect([for (final l in k.lines) l.heading], everyElement(isNull));
      expect([for (final l in k.lines) l.info], everyElement(isNull));
    }

    final events = await ordersOf(t).events(order.id);
    expect(
      [for (final e in events) e.kind],
      [
        OrderEventKind.opened,
        OrderEventKind.round,
        OrderEventKind.lineCancelled,
        OrderEventKind.moved,
      ],
    );
    expect(events[0].details, {
      'kind': 'table',
      'number': 5,
      'name': 'Tisch 5',
    });
    expect(events[1].details, {
      'round': 1,
      'roundId': isA<String>(),
      'lines': [
        {
          'lineId': cola.id,
          'itemId': 'cola',
          'name': 'Cola 0,33 l',
          'quantity': 1,
          'unitPriceCents': 290,
          'unitDepositCents': 25,
          'taxPercent': 20,
          'options': <String>[],
          'forKitchen': true,
        },
        {
          'lineId': bowl.id,
          'itemId': 'huhn-bowl',
          'name': 'Huhn Bowl',
          'quantity': 1,
          'unitPriceCents': 1190,
          'unitDepositCents': 0,
          'taxPercent': 10,
          'options': ['XXL', 'Nudeln'],
          'forKitchen': true,
        },
      ],
    });
    expect(events[2].details, {
      'lineId': cola.id,
      'name': 'Cola 0,33 l',
      'quantity': 1,
      'reason': 'wrong_entry',
      'cents': 315,
    });
    expect(events[3].details, {
      'fromKind': 'table',
      'fromNumber': 5,
      'toKind': 'table',
      'toNumber': 8,
      'fromName': 'Tisch 5',
      'toName': 'Tisch 8',
    });

    // Zahlen: der Bon nennt "Tisch 8", ohne Raum.
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'order-done');
    expect(
      (await queryRows(t, "SELECT order_name FROM receipts WHERE kind = 'sale'"))
          .single['order_name'],
      'Tisch 8',
    );
    expect(t.takeException(), isNull);
  });
}

/// Menge, Name und Optionen der Zeilen eines Zettels, als Text.
List<String> _linesOf(KitchenTicket t) => [
  for (final l in t.lines)
    '${l.quantity} ${l.name}'
        '${l.options.isEmpty ? '' : ' [${l.options.join(', ')}]'}',
];
