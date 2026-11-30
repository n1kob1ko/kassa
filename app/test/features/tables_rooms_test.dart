// Die Übersicht "Tische" mit Räumen und "Tisch wechseln" nach Räumen
// (Stufe 3b Task 4, Spec 5.1). Ohne Räume bleibt alles wie in 1.14.0.

import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/features/orders/move_table_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/rooms.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant mit Lokal (1 bis 12) und Gastgarten (20 bis 27).
Future<void> _pumpRooms(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  double textScale = 1.0,
}) async {
  await pumpRestaurant(t, size: size, textScale: textScale);
  await setRooms(t, beispielRoomsOhnePlan());
}

/// Ob die Kachel [later] im Raster nach [earlier] steht (links nach rechts).
bool _after(WidgetTester t, String later, String earlier) {
  final a = t.getRect(_key(earlier));
  final b = t.getRect(_key(later));
  return b.top > a.top + 0.5 || (b.top > a.top - 0.5 && b.left > a.left);
}

Future<void> _printed(WidgetTester t, String orderId) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(orderId)) {
    await slips.setState(s.id, KitchenSlipState.printed);
  }
}

void main() {
  testWidgets('ohne Räume: keine room-tabs; Kacheln table-tile-1 bis -12 wie '
      'bisher', (t) async {
    await pumpRestaurant(t);
    expect(_key('room-tabs'), findsNothing);
    for (var n = 1; n <= 12; n++) {
      expect(_key('table-tile-$n'), findsOneWidget, reason: 'Tisch $n');
    }
    expect(_key('table-tile-13'), findsNothing);
  });

  testWidgets('Lokal und Gastgarten: room-tabs mit zwei Tasten; Lokal ist '
      'gewählt und zeigt table-tile-1 bis -12, nicht -20', (t) async {
    final semantics = t.ensureSemantics();
    await _pumpRooms(t);
    expect(_key('room-tabs'), findsOneWidget);
    expect(_key('room-tab-lokal'), findsOneWidget);
    expect(_key('room-tab-gastgarten'), findsOneWidget);
    for (final k in ['room-tab-lokal', 'room-tab-gastgarten']) {
      expect(t.getSize(_key(k)).height, greaterThanOrEqualTo(56), reason: k);
    }
    expect(
      t.getSemantics(_key('room-tab-lokal')).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    expect(
      t.getSemantics(_key('room-tab-gastgarten')).flagsCollection.isSelected,
      Tristate.isFalse,
    );
    for (var n = 1; n <= 12; n++) {
      expect(_key('table-tile-$n'), findsOneWidget, reason: 'Tisch $n');
    }
    expect(_key('table-tile-13'), findsNothing);
    expect(_key('table-tile-20'), findsNothing);
    // Die Tasten stehen unter den beiden Tasten oben und über den Kacheln.
    expect(
      t.getRect(_key('room-tabs')).top,
      greaterThanOrEqualTo(t.getRect(_key('instant-sale')).bottom),
    );
    expect(
      t.getRect(_key('room-tabs')).bottom,
      lessThanOrEqualTo(t.getRect(_key('table-tile-1')).top),
    );
    semantics.dispose();
  });

  testWidgets('Tipp auf room-tab-gastgarten: table-tile-20 bis -27, nicht -1; '
      'Tipp auf table-tile-21 öffnet eine neue Bestellung an Tisch 21', (
    t,
  ) async {
    await _pumpRooms(t);
    await _tap(t, 'room-tab-gastgarten');
    for (var n = 20; n <= 27; n++) {
      expect(_key('table-tile-$n'), findsOneWidget, reason: 'Tisch $n');
    }
    expect(_key('table-tile-1'), findsNothing);
    expect(_key('table-tile-28'), findsNothing);
    await _tap(t, 'table-tile-21');
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-header')), 'Tisch 21');
  });

  testWidgets('zwei Tische im Gastgarten besetzt: die Taste zeigt 2 und liest '
      'sich "Gastgarten, 2 Tische besetzt"', (t) async {
    final semantics = t.ensureSemantics();
    await _pumpRooms(t);
    await tableOrder(ordersOf(t), number: 21);
    await tableOrder(ordersOf(t), number: 22);
    await t.pumpAndSettle();
    final tab = _key('room-tab-gastgarten');
    expect(
      find.descendant(of: tab, matching: find.text('2')),
      findsOneWidget,
    );
    expect(
      t.getSemantics(tab).label,
      'Gastgarten, 2 Tische besetzt',
    );
    // Im Lokal ist nichts besetzt: nur der Name.
    expect(t.getSemantics(_key('room-tab-lokal')).label, 'Lokal');
    semantics.dispose();
  });

  testWidgets('ein Tisch im Gastgarten besetzt: "Gastgarten, 1 Tisch besetzt"', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await _pumpRooms(t);
    await tableOrder(ordersOf(t), number: 21);
    await t.pumpAndSettle();
    expect(
      t.getSemantics(_key('room-tab-gastgarten')).label,
      'Gastgarten, 1 Tisch besetzt',
    );
    semantics.dispose();
  });

  testWidgets('die Kachel Theke 1 steht in jedem Raum am Ende', (t) async {
    await _pumpRooms(t);
    await draftOrder(t, orderId: 'theke-1', kind: OrderKind.counter, number: 1);
    await t.pumpAndSettle();
    expect(_key('counter-tile-1'), findsOneWidget);
    expect(_after(t, 'counter-tile-1', 'table-tile-12'), isTrue);
    await _tap(t, 'room-tab-gastgarten');
    expect(_key('counter-tile-1'), findsOneWidget);
    expect(_after(t, 'counter-tile-1', 'table-tile-27'), isTrue);
  });

  testWidgets('offene Bestellung an Tisch 15 (gehört zu keinem Raum): steht im '
      'Lokal nach Tisch 12 und öffnet sich', (t) async {
    await _pumpRooms(t);
    await tableOrder(ordersOf(t), number: 15);
    await t.pumpAndSettle();
    expect(_key('table-tile-15'), findsOneWidget);
    expect(_after(t, 'table-tile-15', 'table-tile-12'), isTrue);
    await _tap(t, 'room-tab-gastgarten');
    expect(_key('table-tile-15'), findsNothing);
    await _tap(t, 'room-tab-lokal');
    await _tap(t, 'table-tile-15');
    expect(textOf(t, const Key('order-header')), 'Tisch 15');
  });

  testWidgets('nur ein Raum: keine room-tab-Taste', (t) async {
    await pumpRestaurant(t);
    await setRooms(t, [beispielRoomsOhnePlan().first]);
    expect(_key('room-tab-lokal'), findsNothing);
    expect(_key('room-tabs'), findsNothing);
    for (var n = 1; n <= 12; n++) {
      expect(_key('table-tile-$n'), findsOneWidget, reason: 'Tisch $n');
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('der gewählte Raum bleibt nach dem Öffnen und Schließen einer '
      'Bestellung; nach einem Neustart ist es der erste', (t) async {
    await _pumpRooms(t);
    await _tap(t, 'room-tab-gastgarten');
    await _tap(t, 'table-tile-21');
    expect(_key('order-panel'), findsOneWidget);
    await _tap(t, 'back-to-tables');
    expect(_key('table-tile-20'), findsOneWidget);
    expect(_key('table-tile-1'), findsNothing);

    await pumpKassa(t, sameDatabase: true);
    expect(_key('table-tile-1'), findsOneWidget);
    expect(_key('table-tile-20'), findsNothing);
  });

  testWidgets('der gewählte Raum wird entfernt: die Übersicht zeigt den '
      'ersten Raum', (t) async {
    await _pumpRooms(t);
    await _tap(t, 'room-tab-gastgarten');
    expect(_key('table-tile-20'), findsOneWidget);
    await setRooms(t, [
      const Room(key: 'bar', first: 30, count: 4),
      beispielRoomsOhnePlan().first,
    ]);
    expect(_key('room-tab-bar'), findsOneWidget);
    expect(_key('table-tile-30'), findsOneWidget);
    expect(_key('table-tile-20'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('"Küchenbon fehlt" für Tisch 21 steht da, während das Lokal '
      'gewählt ist', (t) async {
    await _pumpRooms(t);
    final order = await tableOrder(ordersOf(t), number: 21);
    final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
    for (final s in await slips.forOrder(order.id)) {
      await slips.setState(s.id, KitchenSlipState.failed);
    }
    await t.pumpAndSettle();
    // Die Kachel steht im Gastgarten, der Hinweis oben im Lokal.
    expect(_key('table-tile-21'), findsNothing);
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('kitchen-missing'),
        matching: find.textContaining('Tisch 21'),
      ),
      findsOneWidget,
    );
    // Im Gastgarten zeigt die Kachel das Zeichen, der Hinweis oben fällt weg.
    await _tap(t, 'room-tab-gastgarten');
    expect(
      find.descendant(
        of: _key('table-tile-21'),
        matching: find.text('Küchenbon fehlt'),
      ),
      findsOneWidget,
    );
    expect(_key('kitchen-missing'), findsNothing);
  });

  testWidgets('Imbiss mit offenen Bestellungen (onlyOpen): keine room-tabs, '
      'alle offenen Kacheln', (t) async {
    await pumpRestaurant(t);
    await setRooms(t, beispielRoomsOhnePlan());
    await tableOrder(ordersOf(t), number: 21);
    await tableOrder(ordersOf(t), number: 3);
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.imbiss),
    );
    await t.pumpAndSettle();
    // Der Imbiss zeigt die Übersicht der offenen Bestellungen über die Taste.
    await _tap(t, 'open-orders-open');
    expect(_key('open-orders-screen'), findsOneWidget);
    expect(_key('room-tabs'), findsNothing);
    expect(_key('table-tile-3'), findsOneWidget);
    expect(_key('table-tile-21'), findsOneWidget);
    expect(_key('table-tile-1'), findsNothing);
  });

  testWidgets('sechs Räume auf 1024 x 600 mit Schrift 1,3, Arabisch: kein Name '
      'abgeschnitten, jede Taste mindestens 56 dp', (t) async {
    await pumpRestaurant(t, size: const Size(1024, 600), textScale: 1.3);
    await setSettings(
      t,
      (s) => s.copyWith(
        language: AppLanguage.ar,
        rooms: const [
          Room(key: 'lokal', first: 1, count: 8),
          Room(key: 'gastgarten', first: 9, count: 8),
          Room(key: 'wintergarten', first: 17, count: 8),
          Room(key: 'nebenraum', first: 25, count: 8),
          Room(key: 'terrasse', first: 33, count: 8),
          Room(key: 'stueberl', first: 41, count: 8),
        ],
      ),
    );
    expect(t.takeException(), isNull);
    final tabs = t.getRect(_key('room-tabs'));
    for (final k in [
      'lokal',
      'gastgarten',
      'wintergarten',
      'nebenraum',
      'terrasse',
      'stueberl',
    ]) {
      final tab = _key('room-tab-$k');
      expect(tab, findsOneWidget, reason: k);
      final rect = t.getRect(tab);
      expect(rect.height, greaterThanOrEqualTo(56), reason: k);
      expect(rect.left, greaterThanOrEqualTo(tabs.left - 0.5), reason: k);
      expect(rect.right, lessThanOrEqualTo(tabs.right + 0.5), reason: k);
      final text = find.descendant(of: tab, matching: find.byType(RichText));
      for (final e in text.evaluate()) {
        final box = e.renderObject! as RenderParagraph;
        expect(box.didExceedMaxLines, isFalse, reason: k);
        expect(box.text.toPlainText(), isNotEmpty);
        expect(
          box.getMinIntrinsicHeight(box.size.width),
          lessThanOrEqualTo(box.size.height + 0.5),
          reason: '$k abgeschnitten',
        );
      }
    }
  });

  Future<void> openMove(WidgetTester t, {int table = 5}) async {
    await tableOrder(ordersOf(t), number: table);
    await _printed(t, 'bestellung-tisch-$table');
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-$table');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-sheet'), findsOneWidget);
  }

  testWidgets('Tisch wechseln ohne Räume: move-table-1 bis -12 ohne den '
      'eigenen Tisch, keine move-room-Überschrift', (t) async {
    await pumpRestaurant(t);
    await tableOrder(ordersOf(t), number: 5);
    await _printed(t, 'bestellung-tisch-5');
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-5'), findsNothing);
    for (final n in [1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12]) {
      expect(_key('move-table-$n'), findsOneWidget, reason: 'Tisch $n');
    }
    expect(find.byWidgetPredicate(
      (w) => w.key.toString().contains('move-room-'),
    ), findsNothing);
  });

  testWidgets('Tisch wechseln mit Räumen: Überschriften lokal und gastgarten, '
      'darunter die freien Tische; Tipp auf move-table-21 setzt um', (
    t,
  ) async {
    await _pumpRooms(t);
    await openMove(t);
    expect(_key('move-room-lokal'), findsOneWidget);
    expect(_key('move-room-gastgarten'), findsOneWidget);
    expect(find.descendant(of: _key('move-room-lokal'), matching: find.text('Lokal')), findsOneWidget);
    expect(find.descendant(of: _key('move-room-gastgarten'), matching: find.text('Gastgarten')), findsOneWidget);
    expect(_key('move-table-5'), findsNothing);
    expect(_key('move-table-4'), findsOneWidget);
    expect(_key('move-table-27'), findsOneWidget);
    expect(
      t.getRect(_key('move-room-lokal')).top,
      lessThan(t.getRect(_key('move-table-1')).top),
    );
    expect(
      t.getRect(_key('move-room-gastgarten')).top,
      greaterThan(t.getRect(_key('move-table-12')).top),
    );
    expect(
      t.getRect(_key('move-room-gastgarten')).bottom,
      lessThanOrEqualTo(t.getRect(_key('move-table-20')).top),
    );
    await _tap(t, 'move-table-21');
    expect(_key('move-table-sheet'), findsNothing);
    expect(textOf(t, const Key('order-header')), 'Tisch 21');
  });

  testWidgets('Tisch wechseln: Gastgarten ganz besetzt → keine Überschrift '
      'gastgarten', (t) async {
    await _pumpRooms(t);
    for (var n = 20; n <= 27; n++) {
      await tableOrder(ordersOf(t), number: n);
    }
    await openMove(t);
    expect(_key('move-room-lokal'), findsOneWidget);
    expect(_key('move-room-gastgarten'), findsNothing);
    expect(_key('move-table-20'), findsNothing);
  });

  testWidgets('Tisch wechseln: kein freier Tisch in allen Räumen → '
      'move-table-none', (t) async {
    await pumpRestaurant(t, tables: 2);
    await setRooms(t, const [
      Room(key: 'lokal', first: 1, count: 2),
      Room(key: 'gastgarten', first: 20, count: 1),
    ]);
    await tableOrder(ordersOf(t), number: 2);
    await tableOrder(ordersOf(t), number: 1);
    await tableOrder(ordersOf(t), number: 20);
    await _printed(t, 'bestellung-tisch-2');
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-2');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-move');
    expect(_key('move-table-none'), findsOneWidget);
    expect(_key('move-room-lokal'), findsNothing);
  });

  testWidgets('Imbiss mit früher gespeicherten Räumen: "Tisch wechseln" zeigt '
      'keine Raumüberschrift und dieselben Tische wie ohne Räume', (t) async {
    await pumpApp(
      t,
      MoveTableSheet(onChoose: (_) {}, onBack: () {}),
      overrides: await memoryOverrides(),
    );
    Set<String> shown() => {
      for (final e in find.byWidgetPredicate(
        (w) => w.key.toString().contains('move-table-'),
      ).evaluate())
        e.widget.key.toString(),
    };
    Future<void> kind(RegisterKind k, List<Room> rooms) async {
      final repo = ProviderScope.containerOf(
        t.element(find.byType(MoveTableSheet)),
      ).read(settingsRepositoryProvider);
      await repo.save(
        (await repo.current()).copyWith(
          registerKind: k,
          tableCount: 12,
          rooms: rooms,
        ),
      );
      await t.pumpAndSettle();
    }

    await kind(RegisterKind.imbiss, const []);
    final without = shown();
    expect(without, contains("[<'move-table-1'>]"));
    expect(without, contains("[<'move-table-12'>]"));
    await kind(RegisterKind.imbiss, beispielRoomsOhnePlan());
    expect(find.byWidgetPredicate(
      (w) => w.key.toString().contains('move-room-'),
    ), findsNothing);
    expect(shown(), without);
    expect(_key('move-table-21'), findsNothing);
    // Im Restaurant dieselben Räume: Überschriften da.
    await kind(RegisterKind.restaurant, beispielRoomsOhnePlan());
    expect(_key('move-room-lokal'), findsOneWidget);
    expect(_key('move-table-21'), findsOneWidget);
  });
}
