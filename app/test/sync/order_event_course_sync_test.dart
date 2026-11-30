// Stufe 3a, Task 15: Tisch 5 mit Gängen geht als Protokoll zum Server:
// Runde mit Station und Gang je Zeile, `course_called`, eine Runde nach dem
// Abruf. Gegenstück am Server: `push_order_event.ts`; es prüft sich an
// `shared/fixtures/sync/order_events_courses.json` (`push_order_event_course
// .test.ts`).
//
// Die Datei entsteht aus dem, was das Tablet wirklich sendet. Neu erzeugen:
//   cd app && ~/flutter/bin/flutter test \
//     test/sync/order_event_course_sync_test.dart \
//     --dart-define=WRITE_ORDER_EVENTS_COURSES=true
// Dann `git diff shared/fixtures/sync/order_events_courses.json` ansehen.
//
// Der zweite Fall aus dem Auftrag ("ohne Stationen und Gänge ist die Sendung
// genau `order_events.json` aus 1.13.0") entfällt hier: ihn prüft schon
// `test/sync/push_wire_orders_test.dart`, Test "Einträge opened, round,
// line_cancelled, paid, closed in der Form aus
// shared/fixtures/sync/order_events.json" (Einstellungen ohne weitere Station,
// Gänge aus, Vergleich Eintrag für Eintrag, Reihenfolge der Schlüssel
// eingeschlossen).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/outbox_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/sync/push_wire.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart' show lineOfItem;
import '../support/sales.dart' show TestShop;
import '../support/stations.dart';

const _path = '../shared/fixtures/sync/order_events_courses.json';
const _write = bool.fromEnvironment('WRITE_ORDER_EVENTS_COURSES');

void main() {
  late TestShop shop;

  setUp(() async => shop = await TestShop.open());
  tearDown(() => shop.close());

  test('Tisch 5 mit Gängen und Abruf: die gesendeten Einträge sind genau '
      'order_events_courses.json', () async {
    const orderId = '9d4c7a21-5e8b-4f36-a1c2-6b0e3d7f9a58';
    const dayId = '7c1e0d34-2a5b-4c86-8d19-0f3e6b9a7d21';
    const lineIdBase = '9d4c7a21-0000-4000-8000-0000000000a';
    final orders = OrderRepository(shop.db, shop.clock, shop.days);
    // Die Getränke kommen von der Bar, die Gänge sind an.
    await SettingsRepository(shop.db).save(
      withBar(
        const RegisterSettings(),
        categories: {cola.categoryId},
      ).copyWith(coursesEnabled: true),
    );
    shop.clock.value = DateTime.utc(2026, 11, 28, 18);
    // Runde 1: Cola sofort (Bar), Huhn Bowl im 2. Gang (Küche, wartet).
    await placeWithCourses(
      orders,
      staff: shop.anna,
      orderId: orderId,
      roundId: '9d4c7a21-0000-4000-8000-0000000000b1',
    );
    // Der 2. Gang wird abgerufen.
    shop.clock.value = DateTime.utc(2026, 11, 28, 18, 40);
    final called = await orders.callCourse(
      orderId,
      staff: shop.anna,
      kitchenOn: true,
    );
    expect(called.course, 2);
    // Runde 2 nach dem Abruf: nichts wartet.
    shop.clock.value = DateTime.utc(2026, 11, 28, 18, 55);
    await orders.placeRound(
      orderId: orderId,
      kind: OrderKind.table,
      number: 5,
      roundId: '9d4c7a21-0000-4000-8000-0000000000b2',
      lines: const Cart.empty().add(teigtaschen),
      staff: shop.anna,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );

    // Die Kennungen der Zeilen, der Kellnerin und des Tages vergibt die
    // Kassa selbst: sie werden auf die der Datei abgebildet.
    final order = (await orders.find(orderId))!;
    final replace = {
      lineOfItem(order, 'cola').id: '${lineIdBase}1',
      lineOfItem(order, 'huhn-bowl').id: '${lineIdBase}2',
      lineOfItem(order, 'teigtaschen').id: '${lineIdBase}3',
      shop.anna.id: 'staff-anna',
      (await shop.days.openOrCreateDay()).id: dayId,
    };
    final queued = [
      for (final e in await OutboxRepository(shop.db).nextBatch())
        if (e.kind == 'order_event') e,
    ];
    final payloads = PushPayloads(shop.db);
    final sent = <Map<String, Object?>>[];
    for (var i = 0; i < queued.length; i++) {
      final built = await payloads.build(
        OutboxEntry(
          id: 201 + i,
          kind: queued[i].kind,
          ref: queued[i].ref,
          rev: queued[i].rev,
        ),
      );
      var json = jsonEncode(built);
      for (final e in replace.entries) {
        json = json.replaceAll(e.key, e.value);
      }
      sent.add((jsonDecode(json) as Map).cast<String, Object?>());
    }
    final actual = {
      'deviceId': '0b8f6a52-3c1d-4e7a-9f21-5d6c8a1e4b90',
      'entries': sent,
    };
    expect(
      [for (final e in sent) e['event']],
      ['opened', 'round', 'course_called', 'round'],
    );

    if (_write) {
      File(_path).writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(actual)}\n',
      );
    }
    final expected = jsonDecode(File(_path).readAsStringSync());
    // Mit Reihenfolge der Schlüssel: gleiche Werte, gleiche Arten der Zahlen.
    expect(jsonEncode(actual), jsonEncode(expected));
  });
}
