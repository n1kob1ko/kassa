// Stufe 2, Task 19 (Spec 7 "Absturz"): Die Kassa stürzt an einer gesetzten
// Stelle ab. Die Datenbank bleibt, die App (ProviderContainer, Widgets) wird
// neu aufgebaut. Danach ist entweder alles geschrieben oder nichts, und die
// Küche druckt nie von selbst ein zweites Mal.
//
// Wie ein Absturz nachgestellt wird:
// - Mitten in einem Schritt, der in einer Transaktion schreibt (Abschließen,
//   Tischwechsel, Storno): ein Trigger nur für diesen Test (`TEMP TRIGGER`,
//   lebt nicht in der Datei) bricht genau vor dem Schreiben einer Tabelle ab.
//   Ein echter Absturz an dieser Stelle hinterlässt dasselbe: die offene
//   Transaktion kommt nie an.
// - Zwischen zwei Schritten (Runde gespeichert, Druck noch nicht fertig;
//   Terminal gefragt, Antwort noch nicht da): der nächste Schritt hängt, und
//   die App wird abgebaut.

import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:material_ui/material_ui.dart';

import '../data/order_payment_test.dart' show statesOf;
import '../support/cash_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

/// Die Tabellen, deren Inhalt ein Absturz nicht halb ändern darf.
const _tables = [
  'orders',
  'order_lines',
  'order_events',
  'order_payments',
  'kitchen_slips',
  'receipts',
  'receipt_lines',
  'payments',
  'pending_card_payments',
  'outbox',
  'business_days',
];

/// Der ganze Inhalt von [_tables].
Future<Map<String, List<Map<String, Object?>>>> _snapshot(
  KassaDatabase db,
) async => {
  for (final t in _tables)
    t: [
      for (final r
          in await db.customSelect('SELECT * FROM $t ORDER BY rowid').get())
        r.data,
    ],
};

/// Der ganze Inhalt jeder Tabelle der Datenbank, Zeile für Zeile in der
/// Reihenfolge, in der sie stehen (nicht nur die von [_tables]).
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

/// Setzt den Absturz: vor [when] bricht die Datenbank ab.
Future<void> _crashAt(KassaDatabase db, String when) => db.customStatement(
  'CREATE TEMP TRIGGER absturz $when BEGIN '
  "SELECT RAISE(ABORT, 'Absturz'); END",
);

/// Der Fehler des gesetzten Absturzes (kein anderer).
final _crashed = throwsA(
  predicate((Object e) => e.toString().contains('Absturz'), 'der Absturz'),
);

/// Nimmt den Absturz wieder weg (die App kommt neu herauf).
Future<void> _noCrash(KassaDatabase db) =>
    db.customStatement('DROP TRIGGER IF EXISTS temp.absturz');

/// Die Stellen innerhalb des Abschließens eines Bons aus einer Bestellung,
/// in der Reihenfolge, in der die Kassa schreibt.
const _finishPoints = {
  'vor dem Bon': 'BEFORE INSERT ON receipts',
  'nach dem Kopf des Bons, vor seinen Zahlungen': 'BEFORE INSERT ON payments',
  'nach dem Bon, vor dem Vermerk': 'BEFORE INSERT ON order_payments',
  'nach dem Vermerk, vor dem Protokoll':
      "BEFORE INSERT ON order_events WHEN NEW.kind = 'paid'",
  'nach dem Protokoll, vor dem Ende der Bestellung':
      "BEFORE INSERT ON order_events WHEN NEW.kind = 'closed'",
};

/// Die Stellen innerhalb eines Tischwechsels.
const _movePoints = {
  'vor dem Verschieben': 'BEFORE UPDATE ON orders',
  'vor dem Protokoll': "BEFORE INSERT ON order_events WHEN NEW.kind = 'moved'",
  'vor dem Zettel für die Küche': 'BEFORE INSERT ON kitchen_slips',
};

/// Die Stellen innerhalb eines Stornos vor der Rechnung.
const _cancelPoints = {
  'vor der Menge': 'BEFORE UPDATE ON order_lines',
  'vor dem Protokoll':
      "BEFORE INSERT ON order_events WHEN NEW.kind = 'line_cancelled'",
  'vor dem Zettel für die Küche': 'BEFORE INSERT ON kitchen_slips',
  'vor dem Ende der Bestellung':
      "BEFORE INSERT ON order_events WHEN NEW.kind = 'closed'",
};

void main() {
  group('ohne Bildschirm', () {
    late TestShop shop;
    late FakePrinter printer;
    late FakeKitchenService kitchen;
    late FakeCardTerminal terminal;
    ProviderContainer? app;

    /// Die App kommt (neu) herauf, auf derselben Datenbank.
    ProviderContainer start() {
      app?.dispose();
      printer = FakePrinter();
      kitchen = FakeKitchenService();
      terminal = FakeCardTerminal();
      return app = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(shop.db),
          clockProvider.overrideWithValue(shop.clock),
          receiptPrinterProvider.overrideWithValue(printer),
          kitchenServiceProvider.overrideWithValue(kitchen),
          cardTerminalProvider.overrideWithValue(terminal),
        ],
      );
    }

    setUp(() async {
      shop = await TestShop.open();
      final c = start();
      final settings = c.read(settingsRepositoryProvider);
      await settings.save(
        (await settings.current()).copyWith(
          registerKind: RegisterKind.restaurant,
          printerKind: PrinterKind.network,
          printerAddress: '192.168.0.50',
          kitchenMode: KitchenMode.receiptPrinter,
        ),
      );
    });
    tearDown(() async {
      app?.dispose();
      app = null;
      await shop.close();
    });

    OrderRepository orders() => app!.read(orderRepositoryProvider);

    Future<Order> stored() async => (await orders().find(tisch5Id))!;

    Future<void> expectReplay() async {
      final (db, replay) = await statesOf(orders(), tisch5Id);
      expect(replay, db);
    }

    for (final MapEntry(key: where, value: point) in _finishPoints.entries) {
      test('Absturz beim Abschließen bar ($where): nach dem Neustart nichts; '
          'noch einmal: alles', () async {
        final o = await tisch5(orders());
        final before = await _snapshot(shop.db);
        await _crashAt(shop.db, point);
        await expectLater(
          app!
              .read(saleServiceProvider)
              .completeCash(
                saleId: 'bon-tisch-5',
                cart: billOf(o),
                givenCents: 3000,
                staff: shop.anna,
              ),
          _crashed,
        );
        // Neustart.
        await _noCrash(shop.db);
        start();
        expect(await _snapshot(shop.db), before);
        await expectReplay();
        expect(printer.log, isEmpty);

        // Dieselbe Rechnung noch einmal: Bon, Vermerk, Protokoll, Ende.
        final done = await app!
            .read(saleServiceProvider)
            .completeCash(
              saleId: 'bon-tisch-5',
              cart: billOf(await stored()),
              givenCents: 3000,
              staff: shop.anna,
            );
        expect(done.receipt.number, 1);
        expect(done.receipt.orderId, tisch5Id);
        final now = await stored();
        expect(now.state, OrderState.closed);
        expect([for (final l in now.lines) l.paidQuantity], [2, 1, 1]);
        expect(
          await shop.db
              .customSelect(
                'SELECT receipt_id, SUM(quantity) AS q FROM order_payments '
                'GROUP BY receipt_id',
              )
              .map((r) => r.data)
              .get(),
          [
            {'receipt_id': 'bon-tisch-5', 'q': 4},
          ],
        );
        final paid = (await orders().events(tisch5Id))
            .where((e) => e.kind == OrderEventKind.paid)
            .toList();
        expect(paid.single.details['receiptId'], 'bon-tisch-5');
        await expectReplay();
      });
    }

    for (final MapEntry(key: where, value: point) in _finishPoints.entries) {
      test('Absturz beim Abschließen nach "Karte bezahlt" ($where): nach dem '
          'Neustart kein Bon, Zahlung unklar, Bestellung gesperrt; '
          '"Bezahlt": alles', () async {
        final o = await tisch5(orders());
        await _crashAt(shop.db, point);
        final outcome = await app!
            .read(saleServiceProvider)
            .payByCard(paymentId: 'karte-1', cart: billOf(o), staff: shop.anna);
        expect(outcome, isA<CardSaleUnclear>());
        expect(terminal.payments.single.amountCents, 2470);
        // Neustart.
        await _noCrash(shop.db);
        start();
        expect(await shop.count('receipts'), 0);
        expect(await shop.count('order_payments'), 0);
        final pending = await app!
            .read(cardPaymentRepositoryProvider)
            .pending();
        expect(
          [for (final p in pending) (p.id, p.orderId)],
          [('karte-1', tisch5Id)],
        );
        expect((await stored()).lockedByPaymentId, 'karte-1');
        expect(
          [for (final l in (await stored()).lines) l.paidQuantity],
          [0, 0, 0],
        );
        await expectReplay();

        final catalog = (await app!.read(catalogRepositoryProvider).current())!;
        final done = await app!
            .read(saleServiceProvider)
            .confirmUnclear(pending.single, catalog: catalog);
        expect(done.receipt.cardPayment, isNotNull);
        expect(done.receipt.orderId, tisch5Id);
        final now = await stored();
        expect(now.state, OrderState.closed);
        expect(now.lockedByPaymentId, isNull);
        expect(await app!.read(cardPaymentRepositoryProvider).pending(), []);
        expect(await shop.count('receipts'), 1);
        await expectReplay();
      });
    }

    for (final MapEntry(key: where, value: point) in _movePoints.entries) {
      test('Absturz mitten im Tischwechsel ($where): nach dem Neustart steht '
          'alles an Tisch 5; noch einmal: Tisch 8 und ein Zettel', () async {
        await tisch5(orders());
        final before = await _snapshot(shop.db);
        await _crashAt(shop.db, point);
        await expectLater(
          orders().moveToTable(tisch5Id, 8, staff: shop.anna, kitchenOn: true),
          _crashed,
        );
        await _noCrash(shop.db);
        start();
        expect(await _snapshot(shop.db), before);
        expect((await stored()).number, 5);
        await expectReplay();

        final moved = await orders().moveToTable(
          tisch5Id,
          8,
          staff: shop.anna,
          kitchenOn: true,
        );
        expect(moved.order.number, 8);
        expect(moved.slip?.kind, KitchenSlipKind.move);
        await expectReplay();
        // Nichts druckt von selbst.
        expect(kitchen.calls, isEmpty);
      });
    }

    for (final MapEntry(key: where, value: point) in _cancelPoints.entries) {
      for (final all in [false, true]) {
        final what = all ? '"Alles Offene stornieren"' : 'Storno einer Zeile';
        test('Absturz mitten in $what ($where): nach dem Neustart nichts '
            'storniert; noch einmal: alles', () async {
          // Eine Bestellung mit nur einer Zeile für die Küche, damit auch das
          // Storno einer Zeile die Bestellung beendet.
          final placed = await orders().placeRound(
            orderId: tisch5Id,
            kind: OrderKind.table,
            number: 5,
            roundId: 'r1',
            lines: const Cart.empty().add(teigtaschen),
            staff: shop.anna,
            kitchenOn: true,
            kitchenSkipCategories: const {},
          );
          final line = placed.order.lines.single;
          final before = await _snapshot(shop.db);
          await _crashAt(shop.db, point);
          Future<({Order order, KitchenSlip? slip})> run() => all
              ? orders().cancelAllOpen(
                  tisch5Id,
                  reason: CancelReason.notPaid,
                  staff: shop.anna,
                  kitchenOn: true,
                )
              : orders().cancel(
                  tisch5Id,
                  lineId: line.id,
                  quantity: 1,
                  reason: CancelReason.wrongEntry,
                  staff: shop.anna,
                  kitchenOn: true,
                );
          await expectLater(run(), _crashed);
          await _noCrash(shop.db);
          start();
          expect(await _snapshot(shop.db), before);
          expect((await stored()).state, OrderState.open);
          await expectReplay();

          final done = await run();
          expect(done.order.state, OrderState.closed);
          expect(done.order.lines.single.cancelledQuantity, 1);
          expect(done.slip?.kind, KitchenSlipKind.cancel);
          await expectReplay();
          expect(kitchen.calls, isEmpty);
        });
      }
    }
  });

  group('mit Bildschirm', () {
    testWidgets('Absturz nach "Runde gespeichert", vor dem Druck: nach dem '
        'Neustart "Küchenbon fehlt", nichts gedruckt, Runde da; "Drucken" '
        'druckt genau einmal', (t) async {
      final base = await _base();
      // Erster Lauf: der Druck kommt nie dran.
      await pumpKassa(
        t,
        overrides: [
          ...base,
          orderKitchenProvider.overrideWith(_NeverPrints.new),
          kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
        ],
      );
      await _restaurant(t);
      await _tap(t, 'table-tile-5');
      await tapItem(t, 'teigtaschen');
      await t.pumpAndSettle();
      await _tap(t, 'place-order');
      expect(find.byKey(const Key('tables-screen')), findsOneWidget);
      final slips = await queryRows(t, 'SELECT kind, state FROM kitchen_slips');
      expect(slips, [
        {'kind': 'round', 'state': 'pending'},
      ]);

      // Neustart mit einer Küche, die druckt.
      final kitchen = FakeKitchenService();
      await pumpKassa(
        t,
        overrides: [...base, kitchenServiceProvider.overrideWithValue(kitchen)],
      );
      expect(find.byKey(const Key('tables-screen')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('table-tile-5')),
          matching: find.text('Küchenbon fehlt'),
        ),
        findsOneWidget,
      );
      expect(kitchen.calls, isEmpty);
      final id = (await queryRows(t, 'SELECT id FROM orders')).single['id']!;
      final order = (await ordersOf(t).find(id as String))!;
      expect(order.rounds, hasLength(1));
      expect(
        [for (final l in order.lines) (l.snapshot.itemId, l.orderedQuantity)],
        [('teigtaschen', 1)],
      );

      await _tap(t, 'table-tile-5');
      expect(find.byKey(const Key('kitchen-missing')), findsOneWidget);
      expect(kitchen.calls, isEmpty);
      await _tap(t, 'kitchen-missing-print');
      expect(kitchen.calls, ['ticket:Tisch 5']);
      expect(find.byKey(const Key('kitchen-missing')), findsNothing);
      expect(await queryRows(t, 'SELECT state FROM kitchen_slips'), [
        {'state': 'printed'},
      ]);
      // Noch ein Neustart: nichts druckt von selbst.
      final again = FakeKitchenService();
      await pumpKassa(
        t,
        overrides: [...base, kitchenServiceProvider.overrideWithValue(again)],
      );
      await t.pumpAndSettle();
      expect(again.calls, isEmpty);
    });

    for (final answer in ['unclear-paid', 'unclear-not-paid']) {
      final how = answer == 'unclear-paid' ? 'bestätigen' : 'verwerfen';
      testWidgets('Absturz nach dem Aufruf des Terminals: nach dem Neustart '
          'unklare Zahlung, Bestellung gesperrt (auch nach einem zweiten '
          'Neustart); $how wie in Task 6', (t) async {
        final terminal = FakeCardTerminal();
        final base = await _base(terminal: terminal);
        final c = ProviderContainer(overrides: base);
        late Cart bill;
        try {
          final orders = c.read(orderRepositoryProvider);
          final anna = (await c
              .read(staffRepositoryProvider)
              .findByPin('1234'))!;
          final o = await tisch5(orders, staff: anna);
          bill = billOf(o);
          terminal.hang = Completer<CardPaymentResult>();
          unawaited(
            c
                .read(saleServiceProvider)
                .payByCard(paymentId: 'karte-1', cart: bill, staff: anna),
          );
          for (var i = 0; i < 100 && terminal.payments.isEmpty; i++) {
            await t.pump();
          }
          expect(terminal.payments.single.amountCents, 2470);
        } finally {
          // Absturz: die Antwort des Terminals kommt nie an.
          c.dispose();
        }
        terminal.hang = null;

        for (var start = 0; start < 2; start++) {
          await pumpKassa(t, overrides: base);
          await t.pumpAndSettle();
          expect(find.byKey(const Key('unclear-card')), findsOneWidget);
          expect(textOf(t, const Key('unclear-order')), 'Tisch 5');
          final order = (await ordersOf(t).find(tisch5Id))!;
          expect(order.lockedByPaymentId, 'karte-1');
          expect(await receiptCount(t), 0);
          await expectLater(
            ordersOf(t).placeRound(
              orderId: tisch5Id,
              kind: OrderKind.table,
              number: 5,
              roundId: 'nachboniert',
              lines: const Cart.empty().add(cola),
              staff: orderStaff,
              kitchenOn: false,
              kitchenSkipCategories: const {},
            ),
            throwsA(isA<OrderLockedException>()),
          );
        }

        await _tap(t, answer);
        await _tap(t, 'unclear-confirm');
        expect(find.byKey(const Key('unclear-card')), findsNothing);
        final order = (await ordersOf(t).find(tisch5Id))!;
        expect(order.lockedByPaymentId, isNull);
        expect(
          await containerOf(t).read(cardPaymentRepositoryProvider).pending(),
          isEmpty,
        );
        final (db, replay) = await statesOf(ordersOf(t), tisch5Id);
        expect(replay, db);
        if (answer == 'unclear-paid') {
          expect(await receiptCount(t), 1);
          expect(order.state, OrderState.closed);
          expect(
            await queryRows(t, 'SELECT order_id, total_cents FROM receipts'),
            [
              {'order_id': tisch5Id, 'total_cents': 2470},
            ],
          );
        } else {
          expect(await receiptCount(t), 0);
          expect(order.state, OrderState.open);
          expect(order.openLines, hasLength(3));
          // Der Sofort-Bon bekommt nichts.
          expect(await draftOf(t), isNull);
          // Wieder frei: neu kassieren geht.
          await _tap(t, 'table-tile-5');
          await _tap(t, 'pay-order');
          await _tap(t, 'pay-all');
          await _tap(t, 'pay-cash');
          await _tap(t, 'finish-sale');
          expect(await receiptCount(t), 1);
          expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.closed);
        }
        // Der Terminal wurde nur einmal gefragt.
        expect(terminal.payments.map((p) => p.paymentId), ['karte-1']);
      });
    }

    testWidgets('Absturz bei Karte: alle Tabellen vor und nach dem Neustart '
        'gleich, auch order_events und outbox Zeile für Zeile', (t) async {
      final terminal = FakeCardTerminal();
      final base = await _base(terminal: terminal);
      final c = ProviderContainer(overrides: base);
      final db = c.read(databaseProvider);
      late Map<String, List<Map<String, Object?>>> before;
      try {
        final anna = (await c.read(staffRepositoryProvider).findByPin('1234'))!;
        final o = await tisch5(c.read(orderRepositoryProvider), staff: anna);
        terminal.hang = Completer<CardPaymentResult>();
        unawaited(
          c
              .read(saleServiceProvider)
              .payByCard(paymentId: 'karte-1', cart: billOf(o), staff: anna),
        );
        for (var i = 0; i < 100 && terminal.payments.isEmpty; i++) {
          await t.pump();
        }
        expect(terminal.payments.single.amountCents, 2470);
        before = await _snapshotAll(db);
      } finally {
        // Absturz: die Antwort des Terminals kommt nie an.
        c.dispose();
      }
      terminal.hang = null;

      // Der Vergleich ist nicht leer: Protokoll, offene Zahlung und die
      // Sperre der Bestellung stehen in der Datenbank.
      expect(before.keys, containsAll(['order_events', 'outbox']));
      expect(before['order_events'], isNotEmpty);
      expect(before['outbox'], isNotEmpty);
      expect(before['pending_card_payments'], hasLength(1));
      expect(
        [for (final r in before['orders']!) r['locked_by_payment_id']],
        ['karte-1'],
      );

      // Zwei Neustarts: die Kassa liest nur, sie schreibt nichts.
      for (var start = 0; start < 2; start++) {
        await pumpKassa(t, overrides: base);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('unclear-card')), findsOneWidget);
        final after = await _snapshotAll(db);
        expect(after.keys, before.keys, reason: 'Neustart ${start + 1}');
        for (final table in before.keys) {
          expect(
            after[table],
            before[table],
            reason: 'Neustart ${start + 1}: Tabelle $table',
          );
        }
      }
    });
  });
}

/// Datenbank im Speicher mit Uhr am Abend; Restaurant, Drucker und Küche am
/// Bondrucker schreibt [_restaurant] (oder der Test vor dem Start).
Future<List<Override>> _base({FakeCardTerminal? terminal}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final base = await memoryOverrides(
    clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
    terminal: terminal,
  );
  final c = ProviderContainer(overrides: base);
  try {
    final settings = c.read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(
        registerKind: RegisterKind.restaurant,
        tableCount: 12,
        printerKind: PrinterKind.network,
        printerAddress: '192.168.0.50',
        kitchenMode: KitchenMode.receiptPrinter,
      ),
    );
  } finally {
    c.dispose();
  }
  return base;
}

/// Wartet, bis die Kassa die Übersicht der Tische zeigt.
Future<void> _restaurant(WidgetTester t) async {
  await t.pumpAndSettle();
  expect(find.byKey(const Key('tables-screen')), findsOneWidget);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Die Küche einer Bestellung, deren Druck nie drankommt: die Kassa stürzt
/// zwischen "Runde gespeichert" und dem Druck ab.
class _NeverPrints extends OrderKitchen {
  _NeverPrints(super.ref);

  @override
  Future<PrintOutcome?> printSlip(String slipId) =>
      Completer<PrintOutcome?>().future;
}
