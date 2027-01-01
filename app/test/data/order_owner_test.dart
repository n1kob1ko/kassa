// Stufe 4a: Wem eine Bestellung gehört (Spec 5.1), der neue Eintrag
// `handed_over` im Protokoll (5.7) und die drei neuen Einstellungen.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/table_access.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late OrderRepository orders;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
  });
  tearDown(() => shop.close());

  test('neue Bestellung: owner ist, wer öffnet; OrderSummary und Order '
      'tragen ihn', () async {
    await tableOrder(orders, number: 3, staff: shop.anna);
    await orders.saveDraft(
      orderId: 'theke-1',
      kind: OrderKind.counter,
      number: 1,
      draft: const Cart.empty().add(cola),
      staff: shop.chef,
    );
    // Wer später bestellt, ändert nichts daran.
    await orders.placeRound(
      orderId: 'bestellung-tisch-3',
      kind: OrderKind.table,
      number: 3,
      roundId: 'tisch-3-runde-2',
      lines: const Cart.empty().add(cola),
      staff: shop.chef,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );

    final rows = await shop.db
        .customSelect(
          'SELECT id, owner_id, owner_name, opened_by_id, opened_by_name '
          'FROM orders ORDER BY id',
        )
        .get();
    expect(
      [for (final r in rows) r.data],
      [
        {
          'id': 'bestellung-tisch-3',
          'owner_id': shop.anna.id,
          'owner_name': 'Anna',
          'opened_by_id': shop.anna.id,
          'opened_by_name': 'Anna',
        },
        {
          'id': 'theke-1',
          'owner_id': shop.chef.id,
          'owner_name': 'Chef',
          'opened_by_id': shop.chef.id,
          'opened_by_name': 'Chef',
        },
      ],
    );

    final t3 = (await orders.find('bestellung-tisch-3'))!;
    expect((t3.ownerId, t3.ownerName), (shop.anna.id, 'Anna'));
    final theke = (await orders.find('theke-1'))!;
    expect((theke.ownerId, theke.ownerName), (shop.chef.id, 'Chef'));

    final summaries = {for (final s in await orders.watchOpen().first) s.id: s};
    expect(
      (
        summaries['bestellung-tisch-3']!.ownerId,
        summaries['bestellung-tisch-3']!.ownerName,
      ),
      (shop.anna.id, 'Anna'),
    );
    expect(
      (summaries['theke-1']!.ownerId, summaries['theke-1']!.ownerName),
      (shop.chef.id, 'Chef'),
    );
  });

  test('eine Zeile ohne owner (vor dem Schritt 13 geschrieben) liest sich '
      'als die Person, die geöffnet hat', () async {
    await tableOrder(orders, number: 4, staff: shop.anna);
    await shop.db.customStatement(
      'UPDATE orders SET owner_id = NULL, owner_name = NULL',
    );
    final o = (await orders.find('bestellung-tisch-4'))!;
    expect((o.ownerId, o.ownerName), (shop.anna.id, 'Anna'));
    final s = (await orders.watchOpen().first).single;
    expect((s.ownerId, s.ownerName), (shop.anna.id, 'Anna'));
  });

  test('Konstruktoren: ohne owner gilt, wer geöffnet hat (Order) und leer '
      'mit dem Namen, der geöffnet hat (OrderSummary)', () {
    final o = Order(
      id: 'o',
      kind: OrderKind.table,
      number: 1,
      state: OrderState.open,
      openedAt: DateTime(2026, 11, 30),
      openedById: 'anna',
      openedByName: 'Anna',
      lines: const [],
    );
    expect((o.ownerId, o.ownerName), ('anna', 'Anna'));
    final s = OrderSummary(
      id: 'o',
      kind: OrderKind.table,
      number: 1,
      openedAt: DateTime(2026, 11, 30),
      openedByName: 'Anna',
      openCents: 0,
      hasDraft: false,
      kitchenMissing: false,
      interimCurrent: false,
      locked: false,
    );
    expect((s.ownerId, s.ownerName), ('', 'Anna'));
  });

  test(
    'replayOrder mit handed_over: Stand gleich wie ohne den Eintrag',
    () async {
      final order = await tisch5(orders, staff: shop.anna);
      await cancelOne(orders, order, 'cola', staff: shop.anna);
      final events = await orders.events(tisch5Id);
      expect(OrderEventKind.fromWire('handed_over'), OrderEventKind.handedOver);
      expect(OrderEventKind.handedOver.wire, 'handed_over');

      final without = replayOrder(events);
      // Zwei Übergaben mitten im Protokoll, die zweite zurück.
      OrderEvent handed(int seq, String from, String to) => OrderEvent(
        orderId: tisch5Id,
        seq: seq,
        at: DateTime(2026, 11, 17, 12),
        businessDayId: events.first.businessDayId,
        staffId: shop.chef.id,
        staffName: 'Chef',
        kind: OrderEventKind.handedOver,
        details: {'fromId': from, 'fromName': from, 'toId': to, 'toName': to},
      );
      OrderEvent shifted(OrderEvent e, int by) => OrderEvent(
        orderId: e.orderId,
        seq: e.seq + by,
        at: e.at,
        businessDayId: e.businessDayId,
        staffId: e.staffId,
        staffName: e.staffName,
        kind: e.kind,
        details: e.details,
      );
      final withHandOver = [
        ...events.take(2),
        handed(3, 'anna', 'chef'),
        for (final e in events.skip(2)) shifted(e, 1),
        handed(events.length + 2, 'chef', 'anna'),
      ];
      final replayed = replayOrder(withHandOver);
      expect(replayed.kind, without.kind);
      expect(replayed.number, without.number);
      expect(replayed.state, without.state);
      expect(replayed.interimCount, without.interimCount);
      expect(replayed.courseCalled, without.courseCalled);
      expect(
        [
          for (final l in replayed.lines)
            (l.lineId, l.ordered, l.cancelled, l.paid, l.station, l.course),
        ],
        [
          for (final l in without.lines)
            (l.lineId, l.ordered, l.cancelled, l.paid, l.station, l.course),
        ],
      );
      // Auch eine Übergabe ohne Einzelheiten ändert nichts und wirft nicht.
      final bare = [
        ...events,
        OrderEvent(
          orderId: tisch5Id,
          seq: events.length + 1,
          at: DateTime(2026, 11, 17, 12),
          businessDayId: events.first.businessDayId,
          staffId: shop.chef.id,
          staffName: 'Chef',
          kind: OrderEventKind.handedOver,
          details: const {},
        ),
      ];
      expect(replayOrder(bare).lines.length, without.lines.length);
    },
  );

  test('RegisterSettings: die drei Felder überleben Speichern und Neustart; '
      'copyWith lässt sie stehen', () async {
    const fresh = RegisterSettings();
    expect(
      (fresh.tableAccess, fresh.logoutAfterOrder, fresh.tipPayoutCash),
      (TableAccess.all, false, false),
    );
    final repo = SettingsRepository(shop.db);
    final before = await repo.current();
    expect(
      (before.tableAccess, before.logoutAfterOrder, before.tipPayoutCash),
      (TableAccess.all, false, false),
    );

    await repo.save(
      before.copyWith(
        tableAccess: TableAccess.own,
        logoutAfterOrder: true,
        tipPayoutCash: true,
      ),
    );
    final saved = await repo.current();
    expect(
      (saved.tableAccess, saved.logoutAfterOrder, saved.tipPayoutCash),
      (TableAccess.own, true, true),
    );
    final row =
        (await shop.db
                .customSelect(
                  'SELECT table_access, logout_after_order, tip_payout_cash '
                  'FROM settings',
                )
                .getSingle())
            .data;
    expect(row, {
      'table_access': 'own',
      'logout_after_order': 1,
      'tip_payout_cash': 1,
    });

    // copyWith mit anderen Feldern, withoutPrinter und withoutKitchenPrinter
    // lassen sie stehen.
    final other = saved.copyWith(tableCount: 20, coursesEnabled: true);
    expect(
      (other.tableAccess, other.logoutAfterOrder, other.tipPayoutCash),
      (TableAccess.own, true, true),
    );
    for (final s in [saved.withoutPrinter(), saved.withoutKitchenPrinter()]) {
      expect(
        (s.tableAccess, s.logoutAfterOrder, s.tipPayoutCash),
        (TableAccess.own, true, true),
      );
    }
    await repo.save(other);

    // Ein unbekannter Wert in der Spalte liest sich als all.
    await shop.db.customStatement("UPDATE settings SET table_access = 'xyz'");
    expect((await repo.current()).tableAccess, TableAccess.all);
    await shop.db.customStatement("UPDATE settings SET table_access = 'own'");

    // Neustart: dieselbe Datei, neu geöffnet.
    final dir = await Directory.systemTemp.createTemp('kassa_owner');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/kassa.sqlite');
    final first = KassaDatabase(NativeDatabase(file));
    await SettingsRepository(first).save(
      const RegisterSettings().copyWith(
        tableAccess: TableAccess.own,
        logoutAfterOrder: true,
        tipPayoutCash: true,
      ),
    );
    await first.close();
    final second = KassaDatabase(NativeDatabase(file));
    addTearDown(second.close);
    final reopened = await SettingsRepository(second).current();
    expect(
      (reopened.tableAccess, reopened.logoutAfterOrder, reopened.tipPayoutCash),
      (TableAccess.own, true, true),
    );
  });
}
