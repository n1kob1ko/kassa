// Ausverkauft (Stufe 3a, Task 10): das SoldOutRepository und der Tagesabschluss.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/sold_out_repository.dart';
import 'package:kassa/domain/staff.dart';

import '../support/sales.dart';

void main() {
  late TestShop shop;
  late SoldOutRepository soldOut;
  late Staff anna;

  setUp(() async {
    shop = await TestShop.open();
    soldOut = SoldOutRepository(shop.db, shop.clock);
    anna = shop.anna;
  });
  tearDown(() => shop.close());

  Future<List<Map<String, Object?>>> rows() async => [
    for (final r
        in await shop.db
            .customSelect(
              'SELECT item_id, staff_id, staff_name FROM sold_out_items '
              'ORDER BY item_id',
            )
            .get())
      r.data,
  ];

  test('mark zweimal: eine Zeile; clear; watch meldet jede Änderung', () async {
    final seen = <Set<String>>[];
    final sub = soldOut.watch().listen(seen.add);
    await pumpEventQueue();
    expect(seen.last, isEmpty);

    await soldOut.mark('cola', staff: anna);
    await pumpEventQueue();
    expect(seen.last, {'cola'});

    // Schon gesperrt: nichts (auch die Person und die Zeit bleiben).
    shop.clock.value = DateTime(2026, 11, 17, 12);
    await soldOut.mark('cola', staff: shop.chef);
    await pumpEventQueue();
    expect(await rows(), [
      {'item_id': 'cola', 'staff_id': anna.id, 'staff_name': 'Anna'},
    ]);

    await soldOut.mark('pommes', staff: shop.chef);
    await pumpEventQueue();
    expect(seen.last, {'cola', 'pommes'});

    await soldOut.clear('cola');
    await pumpEventQueue();
    expect(seen.last, {'pommes'});

    // Freigeben, was nicht gesperrt ist: kein Fehler.
    await soldOut.clear('cola');
    await pumpEventQueue();
    expect(seen.last, {'pommes'});
    await sub.cancel();
  });

  test('Tagesabschluss leert die Sperren', () async {
    await shop.sell('s1');
    await soldOut.mark('cola', staff: anna);
    await soldOut.mark('pommes', staff: anna);
    expect(await rows(), hasLength(2));

    await shop.days.close(
      countedCents: 0,
      leftInDrawerCents: 0,
      staff: shop.chef,
    );

    expect(await rows(), isEmpty);
    expect(await shop.days.openDay(), isNull);
    expect(await soldOut.watch().first, isEmpty);
  });

  test('Abschluss scheitert in der Transaktion (Fehler erzwungen): '
      'Tag offen und Sperren noch da', () async {
    await shop.sell('s1');
    await soldOut.mark('cola', staff: anna);
    // Das Leeren der Sperren wirft: der ganze Abschluss muss zurückgehen.
    await shop.db.customStatement(
      'CREATE TRIGGER sold_out_fail BEFORE DELETE ON sold_out_items '
      "BEGIN SELECT RAISE(ABORT, 'Absturz beim Leeren'); END",
    );

    await expectLater(
      shop.days.close(countedCents: 0, leftInDrawerCents: 0, staff: shop.chef),
      throwsA(anything),
    );

    final day = await shop.days.openDay();
    expect(day, isNotNull);
    expect(day!.isOpen, isTrue);
    expect(await rows(), hasLength(1));
    expect(await soldOut.watch().first, {'cola'});
  });

  test('countInCatalog zählt keinen Artikel, den es in der Speisekarte '
      'nicht mehr gibt', () async {
    await soldOut.mark('cola', staff: anna);
    await soldOut.mark('pommes', staff: anna);
    await soldOut.mark('gibt-es-nicht-mehr', staff: anna);
    expect(await soldOut.countInCatalog(), 2);
    // Die Sperre selbst bleibt stehen, nur die Zahl lässt ihn aus.
    expect(await soldOut.watch().first, hasLength(3));

    await soldOut.clear('cola');
    expect(await soldOut.countInCatalog(), 1);
  });

  test('Neustart (Datenbank neu geöffnet) behält die Sperre', () async {
    final dir = Directory.systemTemp.createTempSync('kassa_sold_out_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/kassa.sqlite');

    final first = KassaDatabase(NativeDatabase(file));
    await SoldOutRepository(first, shop.clock).mark('cola', staff: anna);
    await first.close();

    final second = KassaDatabase(NativeDatabase(file));
    addTearDown(second.close);
    final again = SoldOutRepository(second, shop.clock);
    expect(await again.watch().first, {'cola'});
  });
}
