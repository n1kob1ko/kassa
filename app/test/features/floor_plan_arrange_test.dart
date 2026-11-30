// "Anordnen" (Stufe 3b Task 6, Spec 5.2): der Chef setzt die Tische eines
// Raums mit zwei Tipps in den Plan (Tisch antippen, dann den Platz). Jede
// Änderung ist sofort gespeichert.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/room_settings.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart';
import '../support/orders.dart';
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

/// Ob die Taste [key] tippbar ist.
bool _enabled(WidgetTester t, String key) =>
    t.widget<Pressable>(_in(key, find.byType(Pressable))).onTap != null;

/// Der gespeicherte Plan des Raums [roomKey].
Future<Map<int, TablePlace>> _saved(WidgetTester t, String roomKey) async =>
    (await containerOf(t).read(settingsRepositoryProvider).current())
        .room(roomKey)!
        .plan;

/// Chef im Restaurant mit [beispielRooms], Anordnen im Raum [roomKey].
Future<void> _arrange(
  WidgetTester t, {
  String roomKey = 'lokal',
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  List<Room>? rooms,
}) async {
  await pumpChefRooms(t, size: size, textScale: textScale, rooms: rooms);
  if (roomKey != 'lokal') await _tap(t, 'room-tab-$roomKey');
  await _tap(t, 'plan-arrange');
  expect(_key('plan-arrange-view'), findsOneWidget);
}

/// Alle Ziele im Raster.
Finder get _cells => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('plan-cell-'),
);

/// Zählt, wie oft ein Platz gespeichert wird.
class _CountingSettings extends SettingsRepository {
  _CountingSettings(super.db);

  int placed = 0;

  @override
  Future<bool> placeTable(String roomKey, int table, TablePlace? place) {
    placed++;
    return super.placeTable(roomKey, table, place);
  }
}

void main() {
  testWidgets('Mitarbeiter sieht plan-arrange nicht; Chef schon; ohne Räume '
      'und im Imbiss niemand', (t) async {
    // Anna ist keine Chefin.
    await pumpRestaurant(t);
    await setRooms(t, beispielRooms());
    expect(_key('room-tabs'), findsOneWidget);
    expect(_key('plan-arrange'), findsNothing);

    await pumpChefRooms(t);
    expect(_in('room-tabs', _key('plan-arrange')), findsOneWidget);
    // Rechts in der Reihe, nach den Räumen.
    expect(
      t.getRect(_key('plan-arrange')).left,
      greaterThan(t.getRect(_key('room-tab-gastgarten')).right),
    );

    // Bei nur einem Raum steht die Taste allein in der Reihe.
    await pumpChefRooms(t, rooms: [beispielRooms().first]);
    expect(_in('room-tabs', _key('plan-arrange')), findsOneWidget);
    expect(_key('room-tab-lokal'), findsNothing);

    // Ohne Räume: keine Reihe, keine Taste.
    await pumpChefRooms(t, rooms: const []);
    expect(_key('room-tabs'), findsNothing);
    expect(_key('plan-arrange'), findsNothing);

    // Im Imbiss mit offenen Bestellungen (onlyOpen) auch nicht.
    await pumpChefRooms(t);
    await tableOrder(ordersOf(t), number: 3);
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.imbiss),
    );
    await t.pumpAndSettle();
    await _tap(t, 'open-orders-open');
    expect(_key('open-orders-screen'), findsOneWidget);
    expect(_key('plan-arrange'), findsNothing);
  });

  testWidgets('Gastgarten ohne Plan: Anordnen zeigt das leere Raster und alle '
      'acht Tische in der Reihe', (t) async {
    await _arrange(t, roomKey: 'gastgarten');
    expect(
      find.text('Tisch antippen, dann den Platz antippen.'),
      findsOneWidget,
    );
    expect(_key('plan-arrange-done'), findsOneWidget);
    expect(_key('plan-arrange-grid'), findsOneWidget);
    for (var n = 20; n <= 27; n++) {
      expect(_key('plan-table-$n'), findsNothing);
      expect(_key('plan-rest-$n'), findsOneWidget);
      expect(_key('table-tile-$n'), findsNothing);
    }
    // Nichts gewählt: keine Ziele.
    expect(_cells, findsNothing);
    // Die anderen Tasten der Übersicht sind weg.
    expect(_key('instant-sale'), findsNothing);
    expect(_key('new-counter-order'), findsNothing);
    expect(_key('room-tabs'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Tisch 20 antippen, Feld (3,2) antippen: Tisch 20 liegt als '
      'Quadrat auf (3,2), ist gespeichert und nicht mehr in der Reihe', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await _arrange(t, roomKey: 'gastgarten');
    await _tap(t, 'plan-rest-20');
    expect(t.getSemantics(_key('plan-rest-20')).label, 'Tisch 20\ngewählt');
    expect(t.getSemantics(_key('plan-rest-21')).label, 'Tisch 21');
    // Jedes Feld ist frei, also ein Ziel.
    expect(_cells, findsNWidgets(planColumns * planRows));
    expect(_key('plan-cell-3-2'), findsOneWidget);
    // Für einen Tisch ohne Platz sind Formen und "Aus dem Plan nehmen"
    // gesperrt.
    for (final k in [
      'plan-shape-square',
      'plan-shape-round',
      'plan-shape-wide',
      'plan-shape-tall',
      'plan-take-out',
    ]) {
      expect(_enabled(t, k), isFalse, reason: k);
    }
    await _tap(t, 'plan-cell-3-2');
    expect(_key('plan-table-20'), findsOneWidget);
    expect(_key('plan-rest-20'), findsNothing);
    expect((await _saved(t, 'gastgarten'))[20], const TablePlace(x: 3, y: 2));
    // Auf dem Feld (3,2): dieselbe Fläche wie das Ziel daneben, eins links.
    final table = t.getRect(_key('plan-table-20'));
    final left = t.getRect(_key('plan-cell-2-2'));
    expect(table.width, moreOrLessEquals(left.width));
    expect(table.left - left.left, moreOrLessEquals(left.width));
    expect(table.top, moreOrLessEquals(left.top));
    // Er bleibt gewählt; jetzt geht jede Form und "Aus dem Plan nehmen".
    expect(t.getSemantics(_key('plan-table-20')).label, 'Tisch 20\ngewählt');
    expect(_enabled(t, 'plan-take-out'), isTrue);
    expect(_enabled(t, 'plan-shape-wide'), isTrue);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('danach plan-shape-wide: Tisch 20 belegt (3,2) und (4,2)', (
    t,
  ) async {
    await _arrange(t, roomKey: 'gastgarten');
    await _tap(t, 'plan-rest-20');
    await _tap(t, 'plan-cell-3-2');
    final square = t.getRect(_key('plan-table-20'));
    await _tap(t, 'plan-shape-wide');
    expect(
      (await _saved(t, 'gastgarten'))[20],
      const TablePlace(x: 3, y: 2, shape: TableShape.wide),
    );
    final wide = t.getRect(_key('plan-table-20'));
    expect(wide.width, moreOrLessEquals(square.width * 2, epsilon: 0.01));
    expect(wide.height, moreOrLessEquals(square.height, epsilon: 0.01));
    expect(wide.topLeft, square.topLeft);
    // Tisch 21 in die Ecke rechts unten: quer und hoch passen dort nicht.
    await _tap(t, 'plan-rest-21');
    // Das Feld (4,2) gehört jetzt Tisch 20: kein Ziel für Tisch 21.
    expect(_key('plan-cell-4-2'), findsNothing);
    await _tap(t, 'plan-cell-11-5');
    expect((await _saved(t, 'gastgarten'))[21], const TablePlace(x: 11, y: 5));
    expect(_enabled(t, 'plan-shape-square'), isTrue);
    expect(_enabled(t, 'plan-shape-round'), isTrue);
    expect(_enabled(t, 'plan-shape-wide'), isFalse);
    expect(_enabled(t, 'plan-shape-tall'), isFalse);
    await t.tap(_key('plan-shape-tall'));
    await t.pumpAndSettle();
    expect((await _saved(t, 'gastgarten'))[21], const TablePlace(x: 11, y: 5));
  });

  testWidgets('Tisch 1 im Lokal gewählt: plan-shape-tall geht (Feld (0,1) '
      'frei); Tisch 4 hoch auf (0,2) verschoben auf (0,1): geht nicht, "Hier '
      'ist kein Platz."', (t) async {
    await _arrange(t);
    await _tap(t, 'plan-table-1');
    expect(_enabled(t, 'plan-shape-tall'), isTrue);
    await _tap(t, 'plan-shape-tall');
    expect(
      (await _saved(t, 'lokal'))[1],
      const TablePlace(x: 0, y: 0, shape: TableShape.tall),
    );
    // Tisch 4 (hoch auf (0,2)) nach (0,1): das Feld gehört jetzt Tisch 1,
    // es ist kein Ziel.
    await _tap(t, 'plan-table-4');
    expect(_key('plan-cell-0-1'), findsNothing);
    // Hoch auf (0,5) ragte er unten aus dem Raster: kein Platz.
    expect(_key('plan-no-space'), findsNothing);
    await _tap(t, 'plan-cell-0-5');
    expect(_key('plan-no-space'), findsOneWidget);
    expect(find.text('Hier ist kein Platz.'), findsOneWidget);
    expect(
      (await _saved(t, 'lokal'))[4],
      const TablePlace(x: 0, y: 2, shape: TableShape.tall),
    );
    // Nach einer kurzen Weile steht wieder der Satz oben.
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(_key('plan-no-space'), findsNothing);
    expect(
      find.text('Tisch antippen, dann den Platz antippen.'),
      findsOneWidget,
    );
  });

  testWidgets('scheitert placeTable (Tisch 1 ist inzwischen hoch), bleibt '
      'Tisch 4 auf (0,2) und plan-no-space steht da', (t) async {
    await _arrange(t);
    await _tap(t, 'plan-table-4');
    final before = t.getRect(_key('plan-table-4'));
    expect(_key('plan-cell-0-1'), findsOneWidget);
    // Inzwischen wird Tisch 1 hoch, die Ansicht hat es noch nicht gezeigt.
    await containerOf(t)
        .read(settingsRepositoryProvider)
        .placeTable(
          'lokal',
          1,
          const TablePlace(x: 0, y: 0, shape: TableShape.tall),
        );
    await t.tap(_key('plan-cell-0-1'));
    await t.pumpAndSettle();
    expect(_key('plan-no-space'), findsOneWidget);
    expect(
      (await _saved(t, 'lokal'))[4],
      const TablePlace(x: 0, y: 2, shape: TableShape.tall),
    );
    expect(t.getRect(_key('plan-table-4')), before);
    expect(t.takeException(), isNull);
  });

  testWidgets('Tisch 2 (rund auf (2,0)) gewählt: plan-shape-wide geht ((3,0) '
      'frei); Tisch 3 quer auf (11,0): kein Platz, Tisch 3 bleibt auf (4,0)', (
    t,
  ) async {
    await _arrange(t);
    await _tap(t, 'plan-table-2');
    expect(_enabled(t, 'plan-shape-wide'), isTrue);
    await _tap(t, 'plan-shape-wide');
    expect(
      (await _saved(t, 'lokal'))[2],
      const TablePlace(x: 2, y: 0, shape: TableShape.wide),
    );
    await _tap(t, 'plan-table-3');
    final before = t.getRect(_key('plan-table-3'));
    await _tap(t, 'plan-cell-11-0');
    expect(_key('plan-no-space'), findsOneWidget);
    expect(
      (await _saved(t, 'lokal'))[3],
      const TablePlace(x: 4, y: 0, shape: TableShape.wide),
    );
    expect(t.getRect(_key('plan-table-3')), before);
  });

  testWidgets('plan-take-out: Tisch 3 steht wieder in der Reihe; ist es der '
      'letzte Platz, zeigt der Raum nach "Fertig" wieder Kacheln', (t) async {
    await _arrange(t);
    await _tap(t, 'plan-table-3');
    await _tap(t, 'plan-take-out');
    expect(_key('plan-table-3'), findsNothing);
    expect(_key('plan-rest-3'), findsOneWidget);
    expect((await _saved(t, 'lokal')).containsKey(3), isFalse);
    // Tisch 3 bleibt gewählt, hat aber keinen Platz mehr.
    expect(_enabled(t, 'plan-take-out'), isFalse);

    // Gastgarten: ein Tisch in den Plan und wieder heraus.
    await _tap(t, 'plan-arrange-done');
    await _tap(t, 'room-tab-gastgarten');
    await _tap(t, 'plan-arrange');
    await _tap(t, 'plan-rest-20');
    await _tap(t, 'plan-cell-0-0');
    await _tap(t, 'plan-take-out');
    expect((await _saved(t, 'gastgarten')), isEmpty);
    await _tap(t, 'plan-arrange-done');
    expect(_key('floor-plan'), findsNothing);
    expect(_key('table-tile-20'), findsOneWidget);
  });

  testWidgets('Tipp auf einen besetzten Tisch beim Anordnen öffnet keine '
      'Bestellung und wählt ihn', (t) async {
    final semantics = t.ensureSemantics();
    await pumpChefRooms(t);
    await tableOrder(ordersOf(t), number: 2);
    await tableOrder(ordersOf(t), number: 5);
    await t.pumpAndSettle();
    await _tap(t, 'plan-arrange');
    await _tap(t, 'plan-table-2');
    expect(_key('order-panel'), findsNothing);
    expect(_key('plan-arrange-view'), findsOneWidget);
    expect(t.getSemantics(_key('plan-table-2')).label, 'Tisch 2\ngewählt');
    // Besetzte Tische lassen sich anordnen; Tisch 2 bleibt rund.
    await _tap(t, 'plan-cell-7-4');
    expect(
      (await _saved(t, 'lokal'))[2],
      const TablePlace(x: 7, y: 4, shape: TableShape.round),
    );
    await _tap(t, 'plan-rest-5');
    expect(_key('order-panel'), findsNothing);
    expect(t.getSemantics(_key('plan-rest-5')).label, 'Tisch 5\ngewählt');
    // Theken stehen beim Anordnen nicht da.
    expect(_key('counter-tile-1'), findsNothing);
    semantics.dispose();
  });

  testWidgets('"Fertig" und der Zurück-Knopf verlassen das Anordnen; der Plan '
      'zeigt den neuen Stand', (t) async {
    await _arrange(t);
    await _tap(t, 'plan-table-1');
    await _tap(t, 'plan-cell-6-3');
    await _tap(t, 'plan-arrange-done');
    expect(_key('plan-arrange-view'), findsNothing);
    expect(_key('floor-plan'), findsOneWidget);
    expect(_key('instant-sale'), findsOneWidget);
    // Tisch 1 liegt jetzt vier Felder rechts von Tisch 2 (2,0) und drei
    // darunter.
    final one = t.getRect(_key('plan-table-1'));
    final two = t.getRect(_key('plan-table-2'));
    expect(one.left - two.left, moreOrLessEquals(two.width * 4));
    expect(one.top - two.top, moreOrLessEquals(two.height * 3));

    await _tap(t, 'plan-arrange');
    await _tap(t, 'plan-table-2');
    await _tap(t, 'plan-cell-9-5');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_key('plan-arrange-view'), findsNothing);
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('floor-plan'), findsOneWidget);
    expect(
      (await _saved(t, 'lokal'))[2],
      const TablePlace(x: 9, y: 5, shape: TableShape.round),
    );
    // Ein Tipp öffnet wieder die Bestellung.
    await _tap(t, 'plan-table-2');
    expect(_key('order-panel'), findsOneWidget);
  });

  testWidgets('zwei schnelle Tipps auf dasselbe Feld setzen den Tisch einmal '
      'und werfen nicht', (t) async {
    late _CountingSettings counting;
    await pumpChefRooms(
      t,
      extra: [
        settingsRepositoryProvider.overrideWith(
          (ref) => counting = _CountingSettings(ref.watch(databaseProvider)),
        ),
      ],
    );
    await _tap(t, 'room-tab-gastgarten');
    await _tap(t, 'plan-arrange');
    await _tap(t, 'plan-rest-20');
    final before = counting.placed;
    // Ohne ein Bild dazwischen.
    await t.tap(_key('plan-cell-3-2'));
    await t.tap(_key('plan-cell-3-2'));
    await t.pumpAndSettle();
    expect(counting.placed - before, 1);
    expect((await _saved(t, 'gastgarten'))[20], const TablePlace(x: 3, y: 2));
    expect(_key('plan-table-20'), findsOneWidget);
    expect(_key('plan-no-space'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('nach jedem Schritt ist jeder Tisch des Raums genau einmal da '
      '(Raster oder Reihe)', (t) async {
    await _arrange(t);
    final random = math.Random(36);
    const shapes = [
      'plan-shape-square',
      'plan-shape-round',
      'plan-shape-wide',
      'plan-shape-tall',
      'plan-take-out',
    ];
    for (var step = 0; step < 60; step++) {
      switch (random.nextInt(3)) {
        case 0:
          final n = 1 + random.nextInt(12);
          final inPlan = _key('plan-table-$n').evaluate().isNotEmpty;
          final k = inPlan ? 'plan-table-$n' : 'plan-rest-$n';
          await t.ensureVisible(_key(k));
          await t.pumpAndSettle();
          // Auf dem gewählten Tisch liegen die Ziele seiner Felder.
          await t.tap(_key(k), warnIfMissed: false);
          await t.pumpAndSettle();
        case 1:
          final cells = _cells.evaluate().toList();
          if (cells.isNotEmpty) {
            final cell = cells[random.nextInt(cells.length)].widget.key!;
            await t.tap(find.byKey(cell));
            await t.pumpAndSettle();
          }
        default:
          final k = shapes[random.nextInt(shapes.length)];
          await t.tap(_key(k));
          await t.pumpAndSettle();
      }
      for (var n = 1; n <= 12; n++) {
        final inPlan = _key('plan-table-$n').evaluate().length;
        final inRow = _key('plan-rest-$n').evaluate().length;
        expect(inPlan + inRow, 1, reason: 'Schritt $step, Tisch $n');
      }
      expect(t.takeException(), isNull, reason: 'Schritt $step');
    }
    // Was zu sehen ist, ist gespeichert.
    final saved = await _saved(t, 'lokal');
    for (var n = 1; n <= 12; n++) {
      expect(
        _key('plan-table-$n').evaluate().isNotEmpty,
        saved.containsKey(n),
        reason: 'Tisch $n',
      );
    }
  });

  testWidgets('1024 x 600 mit Schrift 1,3: alle Tasten mindestens 48 dp, '
      '"Fertig" und die Formen sichtbar', (t) async {
    await _arrange(t, size: const Size(1024, 600), textScale: 1.3);
    await _tap(t, 'plan-table-3');
    expect(t.takeException(), isNull);
    final pressables = find.descendant(
      of: _key('plan-arrange-view'),
      matching: find.byType(Pressable),
    );
    expect(pressables, findsWidgets);
    for (final e in pressables.evaluate()) {
      final size = (e.renderObject! as RenderBox).size;
      expect(size.width, greaterThanOrEqualTo(48), reason: '${e.widget.key}');
      expect(size.height, greaterThanOrEqualTo(48), reason: '${e.widget.key}');
    }
    const screen = Rect.fromLTWH(0, 0, 1024, 600);
    for (final k in [
      'plan-arrange-done',
      'plan-shape-square',
      'plan-shape-round',
      'plan-shape-wide',
      'plan-shape-tall',
      'plan-take-out',
    ]) {
      final r = t.getRect(_key(k));
      expect(screen.contains(r.topLeft), isTrue, reason: k);
      expect(
        screen.contains(r.bottomRight - const Offset(1, 1)),
        isTrue,
        reason: k,
      );
    }
  });
}
