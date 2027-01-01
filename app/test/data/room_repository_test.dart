// Räume anlegen, ändern, entfernen und Tische setzen (Stufe 3b, Task 2).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/room_settings.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';

import '../support/orders.dart';
import '../support/rooms.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;
  late SettingsRepository settings;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
    settings = SettingsRepository(shop.db);
    await settings.save(const RegisterSettings());
  });
  tearDown(() => shop.close());

  Future<List<(String, int, int)>> rooms() async => [
    for (final r in (await settings.current()).rooms) (r.key, r.first, r.last),
  ];

  test('addRoom(lokal) bei tableCount 12: Lokal 1..12; addRoom(gastgarten): '
      '13..20; addRoom(lokal) noch einmal: false', () async {
    expect(await settings.addRoom('lokal'), isTrue);
    expect(await rooms(), [('lokal', 1, 12)]);
    expect(await settings.addRoom('gastgarten'), isTrue);
    expect(await rooms(), [('lokal', 1, 12), ('gastgarten', 13, 20)]);
    expect(await settings.addRoom('lokal'), isFalse);
    expect(await rooms(), hasLength(2));
  });

  test('setRoomRange: Gastgarten auf 20..27 geht; Lokal auf 1..25 geht nicht '
      'und ändert nichts', () async {
    await settings.addRoom('lokal');
    await settings.addRoom('gastgarten');
    expect(
      await settings.setRoomRange('gastgarten', first: 20, count: 8),
      isTrue,
    );
    expect(await rooms(), [('lokal', 1, 12), ('gastgarten', 20, 27)]);
    expect(await settings.setRoomRange('lokal', first: 1, count: 25), isFalse);
    expect(await rooms(), [('lokal', 1, 12), ('gastgarten', 20, 27)]);
  });

  test('setRoomRange lässt keinen Tisch mit offener Bestellung fallen '
      '(Tisch 12 offen, Lokal auf 1..11: false)', () async {
    await settings.addRoom('lokal');
    await tableOrder(orders, number: 12);
    expect(await settings.setRoomRange('lokal', first: 1, count: 11), isFalse);
    expect(await rooms(), [('lokal', 1, 12)]);
    expect(await settings.setRoomRange('lokal', first: 2, count: 11), isTrue);
    expect(await rooms(), [('lokal', 2, 12)]);
  });

  test('removeRoom mit zwei offenen Bestellungen im Raum wirft RoomInUse(2) '
      'und ändert nichts', () async {
    await settings.addRoom('lokal');
    await settings.addRoom('gastgarten');
    await tableOrder(orders, number: 14);
    await tableOrder(orders, number: 15);
    await tableOrder(orders, number: 3);
    await expectLater(
      settings.removeRoom('gastgarten'),
      throwsA(isA<RoomInUse>().having((e) => e.open, 'open', 2)),
    );
    expect(await rooms(), [('lokal', 1, 12), ('gastgarten', 13, 20)]);
  });

  test(
    'removeRoom ohne offene Bestellung; unbekannter Raum tut nichts',
    () async {
      await settings.addRoom('lokal');
      await settings.addRoom('gastgarten');
      await settings.removeRoom('bar');
      expect(await rooms(), hasLength(2));
      await settings.removeRoom('gastgarten');
      expect(await rooms(), [('lokal', 1, 12)]);
      expect((await settings.current()).tableCount, 12);
    },
  );

  test(
    'removeRoom des letzten Raums (Lokal 1..15): rooms leer, tableCount 15',
    () async {
      await saveRooms(settings, const [
        Room(key: 'lokal', first: 1, count: 15),
      ]);
      await settings.removeRoom('lokal');
      final s = await settings.current();
      expect(s.rooms, isEmpty);
      expect(s.tableCount, 15);
    },
  );

  test('placeTable: Tisch 5 quer auf (6,0) wird gespeichert; auf (4,0) '
      '(belegt) false; null nimmt ihn heraus', () async {
    await saveRooms(settings, beispielRooms());
    const wide = TablePlace(x: 6, y: 0, shape: TableShape.wide);
    expect(await settings.placeTable('lokal', 5, wide), isTrue);
    expect((await settings.current()).room('lokal')!.plan[5], wide);
    expect(
      await settings.placeTable('lokal', 5, const TablePlace(x: 4, y: 0)),
      isFalse,
    );
    expect((await settings.current()).room('lokal')!.plan[5], wide);
    expect(await settings.placeTable('lokal', 5, null), isTrue);
    expect(
      (await settings.current()).room('lokal')!.plan.containsKey(5),
      isFalse,
    );
    expect(await settings.placeTable('bar', 5, wide), isFalse);
  });

  test('eine offene Bestellung behält Art und Nummer über addRoom, '
      'setRoomRange und removeRoom', () async {
    final order = await tableOrder(orders, number: 5);
    await settings.addRoom('lokal');
    await settings.setRoomRange('lokal', first: 5, count: 3);
    await settings.removeRoom('lokal').then((_) {}, onError: (_) {});
    final again = (await orders.find(order.id))!;
    expect(
      (again.kind, again.number, again.state),
      (OrderKind.table, 5, OrderState.open),
    );
  });
}
