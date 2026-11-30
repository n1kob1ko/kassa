// Stufe 3a, Task 16 (Spec 7 "Absturz"): Die Kassa stürzt an einer gesetzten
// Stelle ab, mit zwei Stationen und mit einem Abruf. Die Datenbank bleibt, die
// App wird neu aufgebaut. Danach ist entweder alles geschrieben oder nichts,
// und nichts druckt von selbst ein zweites Mal.
//
// Wie ein Absturz nachgestellt wird (wie in `order_crash_test.dart`):
// - Zwischen zwei Schritten (Runde oder Abruf gespeichert, Druck noch nicht
//   fertig): der Druck hängt, und die App wird abgebaut.
// - Mitten in einem Schritt, der in einer Transaktion schreibt (Abschluss des
//   Tages): ein Trigger nur für diesen Test (`TEMP TRIGGER`) bricht genau vor
//   dem Schreiben einer Tabelle ab. Ein echter Absturz an dieser Stelle
//   hinterlässt dasselbe: die offene Transaktion kommt nie an.

import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/sold_out_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/course_states.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';
import '../support/station_rig.dart';
import '../support/stations.dart';

Finder _key(String key) => find.byKey(Key(key));

/// Nach dem Neustart steht die Übersicht der Tische da; die Kachel von Tisch
/// 5 sagt nicht mehr "Küchenbon fehlt…".
void _expectTileWithoutMissing(WidgetTester t) {
  expect(_key('tables-screen'), findsOneWidget);
  expect(_key('table-tile-5'), findsOneWidget);
  expect(
    find.descendant(
      of: _key('table-tile-5'),
      matching: find.textContaining('Küchenbon fehlt'),
    ),
    findsNothing,
  );
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Datenbank im Speicher mit Uhr am Abend; Restaurant mit Küche und Bar (jede
/// mit eigenem Drucker) und Gängen.
Future<List<Override>> _base() async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final base = await memoryOverrides(
    clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
  );
  final c = ProviderContainer(overrides: base);
  try {
    final settings = c.read(settingsRepositoryProvider);
    await settings.save(
      StationRig()
          .settings(await settings.current())
          .copyWith(
            registerKind: RegisterKind.restaurant,
            tableCount: 12,
            coursesEnabled: true,
          ),
    );
  } finally {
    c.dispose();
  }
  return base;
}

/// Die Küche einer Bestellung, deren Druck nie drankommt: die Kassa stürzt
/// zwischen "gespeichert" und dem Druck ab.
class _NeverPrints extends OrderKitchen {
  _NeverPrints(super.ref);

  @override
  Future<PrintOutcome?> printSlip(String slipId) =>
      Completer<PrintOutcome?>().future;
}

Future<List<Map<String, Object?>>> _slips(WidgetTester t) => queryRows(
  t,
  'SELECT kind, station, state FROM kitchen_slips ORDER BY rowid',
);

/// Alle Zeilen aller Tabellen, in der Reihenfolge, in der sie stehen.
Future<Map<String, List<Map<String, Object?>>>> _snapshotAll(
  KassaDatabase db,
) async {
  final names = [
    for (final r
        in await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name NOT LIKE 'sqlite_%' ORDER BY name",
            )
            .get())
      r.read<String>('name'),
  ];
  return {
    for (final t in names)
      t: [
        for (final r
            in await db.customSelect('SELECT * FROM "$t" ORDER BY rowid').get())
          r.data,
      ],
  };
}

void main() {
  testWidgets('Absturz nach "Runde gespeichert" vor dem Druck, zwei '
      'Stationen: nach dem Neustart zwei Hinweise, nichts druckt von selbst; '
      '"Drucken" je Zettel genau einmal', (t) async {
    final base = await _base();
    // Erster Lauf: der Druck kommt nie dran.
    final first = StationRig();
    await pumpKassa(
      t,
      overrides: [
        ...base,
        ...first.overrides,
        orderKitchenProvider.overrideWith(_NeverPrints.new),
      ],
    );
    await _tap(t, 'table-tile-5');
    await tapItem(t, 'cola');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    expect(await _slips(t), [
      {'kind': 'round', 'station': 'kitchen', 'state': 'pending'},
      {'kind': 'round', 'station': 'bar', 'state': 'pending'},
    ]);
    expect(first.kitchen.log, isEmpty);
    expect(first.bar.log, isEmpty);

    // Neustart mit Druckern, die drucken.
    final rig = StationRig();
    await pumpKassa(t, overrides: [...base, ...rig.overrides]);
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    // Die Kachel nennt beide Stationen.
    expect(
      find.descendant(
        of: _key('table-tile-5'),
        matching: find.text('Küchenbon fehlt: Bar, Küche'),
      ),
      findsOneWidget,
    );
    expect(rig.kitchen.log, isEmpty);
    expect(rig.bar.log, isEmpty);
    expect(rig.receipt.log, isEmpty);
    expect(await _slips(t), [
      {'kind': 'round', 'station': 'kitchen', 'state': 'pending'},
      {'kind': 'round', 'station': 'bar', 'state': 'pending'},
    ]);
    final id = (await queryRows(t, 'SELECT id FROM orders')).single['id']!;
    final order = (await ordersOf(t).find(id as String))!;
    expect(order.rounds, hasLength(1));
    expect(
      [for (final l in order.lines) (l.snapshot.itemId, l.station)],
      [('cola', 'bar'), ('teigtaschen', 'kitchen')],
    );

    // In der Bestellung stehen zwei Hinweise nacheinander, je Station einer;
    // "Drucken" druckt jeweils genau diesen Zettel, einmal.
    await _tap(t, 'table-tile-5');
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('kitchen-missing'),
        matching: find.text('Küchenbon fehlt: Küche'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('kitchen-missing'),
        matching: find.text('Weitere Küchenbons nicht gedruckt: 1'),
      ),
      findsOneWidget,
    );
    expect(rig.kitchen.log, isEmpty);
    expect(rig.bar.log, isEmpty);
    await _tap(t, 'kitchen-missing-print');
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, isEmpty);
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('kitchen-missing'),
        matching: find.text('Küchenbon fehlt: Bar'),
      ),
      findsOneWidget,
    );
    await _tap(t, 'kitchen-missing-print');
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));
    expect(_key('kitchen-missing'), findsNothing);
    expect(rig.titles, ['KÜCHE', 'BAR']);
    expect(rig.linesOf('KÜCHE'), ['Teigtaschen']);
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);
    expect(await _slips(t), [
      {'kind': 'round', 'station': 'kitchen', 'state': 'printed'},
      {'kind': 'round', 'station': 'bar', 'state': 'printed'},
    ]);

    // Noch ein Neustart: nichts druckt von selbst.
    final again = StationRig();
    await pumpKassa(t, overrides: [...base, ...again.overrides]);
    await t.pumpAndSettle();
    _expectTileWithoutMissing(t);
    expect(again.kitchen.log, isEmpty);
    expect(again.bar.log, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('Absturz nach callCourse vor dem Druck: Hinweis für den Zettel '
      'ABRUF; Gang ist abgerufen; "Drucken" druckt ihn einmal', (t) async {
    final base = await _base();
    final first = StationRig();
    await pumpKassa(
      t,
      overrides: [
        ...base,
        ...first.overrides,
        orderKitchenProvider.overrideWith(_NeverPrints.new),
      ],
    );
    // Tisch 5: Cola sofort, Huhn Bowl im 2. Gang; die Zettel der Runde sind
    // gedruckt.
    final staff = await staffOf(t);
    final placed = await placeWithCourses(ordersOf(t), staff: staff);
    final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
    for (final s in await slips.forOrder(placed.id)) {
      await slips.setState(s.id, KitchenSlipState.printed);
    }
    await t.pumpAndSettle();
    expect(placed.hasWaiting, isTrue);

    // Abruf: gespeichert, der Druck kommt nie dran.
    await _tap(t, 'table-tile-5');
    await _tap(t, 'call-course');
    expect(first.kitchen.log, isEmpty);
    expect(first.bar.log, isEmpty);
    expect(await _slips(t), [
      {'kind': 'round', 'station': 'kitchen', 'state': 'printed'},
      {'kind': 'round', 'station': 'bar', 'state': 'printed'},
      {'kind': 'course', 'station': 'kitchen', 'state': 'pending'},
    ]);
    final before = await _snapshotAll(containerOf(t).read(databaseProvider));

    // Neustart: der Gang ist abgerufen, der Zettel ABRUF fehlt, nichts druckt.
    final rig = StationRig();
    await pumpKassa(t, overrides: [...base, ...rig.overrides]);
    await t.pumpAndSettle();
    expect(
      await _snapshotAll(containerOf(t).read(databaseProvider)),
      before,
      reason: 'die Kassa liest nur, sie schreibt nichts',
    );
    final order = (await ordersOf(t).find(tisch5GaengeId))!;
    expect(order.courseCalled, 2);
    expect(order.hasWaiting, isFalse);
    expect(
      find.descendant(
        of: _key('table-tile-5'),
        matching: find.text('Küchenbon fehlt: Küche'),
      ),
      findsOneWidget,
    );
    await _tap(t, 'table-tile-5');
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(rig.kitchen.log, isEmpty);
    expect(rig.bar.log, isEmpty);
    final (db, replay) = await courseStatesOf(ordersOf(t), tisch5GaengeId);
    expect(replay, db);

    await _tap(t, 'kitchen-missing-print');
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, isEmpty);
    expect(rig.rendered.single.kind, KitchenTicketKind.call);
    expect(rig.rendered.single.banner, 'ABRUF');
    expect(rig.rendered.single.title, 'KÜCHE');
    expect(rig.linesOf('KÜCHE'), ['Huhn Bowl']);
    expect(_key('kitchen-missing'), findsNothing);
    expect((await _slips(t)).last, {
      'kind': 'course',
      'station': 'kitchen',
      'state': 'printed',
    });
    expect(
      (await queryRows(
        t,
        "SELECT COUNT(*) AS c FROM order_events WHERE kind = 'course_called'",
      )).single['c'],
      1,
    );

    // Noch ein Neustart: nichts druckt von selbst.
    final again = StationRig();
    await pumpKassa(t, overrides: [...base, ...again.overrides]);
    await t.pumpAndSettle();
    _expectTileWithoutMissing(t);
    expect(again.kitchen.log, isEmpty);
    expect(again.bar.log, isEmpty);
    expect(t.takeException(), isNull);
  });

  group('Absturz mitten im Tagesabschluss: Sperren und Tag passen zusammen', () {
    late TestShop shop;
    late SoldOutRepository soldOut;

    setUp(() async {
      shop = await TestShop.open();
      soldOut = SoldOutRepository(shop.db, shop.clock);
    });
    tearDown(() => shop.close());

    /// Die Stellen innerhalb des Abschlusses, in der Reihenfolge, in der die
    /// Kassa schreibt.
    const points = {
      'vor dem Schreiben des Tages': 'BEFORE UPDATE ON business_days',
      'nach dem Tag, vor dem Leeren der Sperren':
          'BEFORE DELETE ON sold_out_items',
    };

    for (final MapEntry(key: where, value: point) in points.entries) {
      test('$where: nach dem Neustart ist der Tag offen und die Sperren '
          'stehen noch; noch einmal: beides geschieht zusammen', () async {
        await shop.days.openOrCreateDay();
        await shop.days.setOpeningFloat(15000);
        await soldOut.mark('cola', staff: shop.anna);
        await soldOut.mark('pommes', staff: shop.anna);
        await shop.db.customStatement(
          'CREATE TEMP TRIGGER absturz $point BEGIN '
          "SELECT RAISE(ABORT, 'Absturz'); END",
        );
        final before = await _snapshotAll(shop.db);

        await expectLater(
          shop.days.close(
            countedCents: 15000,
            leftInDrawerCents: 15000,
            staff: shop.chef,
          ),
          throwsA(
            predicate((Object e) => e.toString().contains('Absturz')),
          ),
        );
        // Neustart: neue Repositories auf derselben Datenbank, der Absturz ist
        // vorbei.
        await shop.db.customStatement('DROP TRIGGER IF EXISTS temp.absturz');
        final days = DayRepository(shop.db, shop.clock);
        final sold = SoldOutRepository(shop.db, shop.clock);
        expect(await _snapshotAll(shop.db), before);
        expect(await days.openDay(), isNotNull, reason: 'der Tag ist offen');
        expect(await sold.countInCatalog(), 2, reason: 'die Sperren stehen');

        final closed = await days.close(
          countedCents: 15000,
          leftInDrawerCents: 15000,
          staff: shop.chef,
        );
        expect(closed.closedAt, isNotNull);
        expect(await days.openDay(), isNull);
        expect(await sold.countInCatalog(), 0);
        expect(
          await shop.db.customSelect('SELECT item_id FROM sold_out_items').get(),
          isEmpty,
        );
        expect(
          (await shop.db
                  .customSelect(
                    'SELECT COUNT(*) AS c FROM business_days '
                    'WHERE closed_at IS NOT NULL',
                  )
                  .getSingle())
              .read<int>('c'),
          1,
        );
      });
    }
  });
}
