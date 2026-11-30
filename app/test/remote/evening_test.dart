// Stufe 4b-1, Task 8: Kassa und Handgeräte im Ganzen (Spec 7). Eine echte
// Kassa (Provider der App, Küchenbons über OrderKitchen, Zahlungen über
// SaleService) und echte Handgeräte (HandheldClient, HandheldDrafts), über
// Leitungen im Speicher. Die Tests warten echt, mit kurzen Fristen.

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode;
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart' show PrinterKind;
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:kassa/remote/mirror_wire.dart' show menuStampOf;

import '../support/demo_fixtures.dart' as demo;
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart' show textOf;
import '../support/remote_harness.dart';

/// Die Bowl (Normal, Reis) aus der Karte des Handgeräts.
Cart bowl(Cart c, Catalog k) {
  final options = [
    for (final t in k.templates)
      for (final g in t.groups)
        for (final o in g.options)
          if (o.id == demo.normal.id || o.id == demo.reis.id) o,
  ];
  return c.add(k.item('huhn-bowl'), options: options);
}

/// "Neu" an Tisch [table] mit [build], dann "Bestellen"; erwartet Placed.
Future<Placed> order(
  HandheldUnderTest h,
  int table,
  Cart Function(Cart c, Catalog k) build,
) async {
  await h.add('table:$table', (c) => build(c, h.mirror!.catalog));
  final out = await h.drafts.place('table:$table', RemotePlace.table(table));
  expect(out, isA<Placed>(), reason: 'Tisch $table: $out');
  return out as Placed;
}

/// Die offene Bestellung an Tisch [table] im Stand von [h].
Order atTable(HandheldUnderTest h, int table) => h.mirror!.orders.firstWhere(
  (o) => o.kind == OrderKind.table && o.number == table,
);

/// Prüft das Protokoll jeder Bestellung der Kassa (Nummern ohne Lücke,
/// replayOrder wirft nicht) und jede Runde: genau ein Zettel je Station,
/// jeder gedruckt, und der Drucker bekam genau so viele Zettel.
Future<void> expectLogAndSlips(RegisterUnderTest r) async {
  final rows = await r.db.select(r.db.orderRows).get();
  var slipCount = 0;
  for (final row in rows) {
    final events = await r.orders.events(row.id);
    expect(
      [for (final e in events) e.seq],
      [for (var i = 1; i <= events.length; i++) i],
      reason: 'Protokoll ${row.id}',
    );
    expect(() => replayOrder(events), returnsNormally, reason: row.id);
    final o = (await r.orders.find(row.id))!;
    for (final e in events.where((e) => e.kind == OrderEventKind.round)) {
      final round = e.details['round'] as int;
      final want = <String>{
        for (final l in o.lines)
          if (l.round == round && l.forKitchen && l.station.isNotEmpty)
            l.station,
      };
      final slips = await r.slips.forEvent(row.id, e.seq);
      expect(
        [for (final s in slips) s.station]..sort(),
        want.toList()..sort(),
        reason: '${o.nameDe} Runde $round: ein Zettel je Station',
      );
    }
    final all = await r.slips.forOrder(row.id);
    for (final s in all) {
      expect(s.state.name, 'printed', reason: '${o.nameDe} ${s.kind.name}');
    }
    slipCount += all.length;
  }
  expect(
    r.printer.calls.where((c) => c.startsWith('ticket:')),
    hasLength(slipCount),
    reason: 'jeder Zettel genau einmal am Drucker',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ein Abend: Anna und Ben mit je einem Handgerät, Chef an der Kassa; '
      'bestellen an acht Tischen, Gang abrufen, stornieren, Tisch wechseln, '
      'übergeben, an der Kassa kassieren. Am Ende zeigen alle drei denselben '
      'Stand; das Protokoll der Kassa hat lückenlose Nummern; jede Runde hat '
      'genau einen Zettel je Station', () async {
    final r = await RegisterUnderTest.start();
    addTearDown(r.stop);
    final anna = await HandheldUnderTest.pair(r, pin: annaPin);
    addTearDown(anna.close);
    final ben = await HandheldUnderTest.pair(r, pin: benPin);
    addTearDown(ben.close);

    // Anna: Tische 1 bis 3; Ben: Tische 4 bis 6.
    final t1 = await order(
      anna,
      1,
      (c, k) => bowl(
        c.add(k.item('cola')).add(k.item('cola')).add(k.item('teigtaschen'))
            .nextCourse(1),
        k,
      ),
    );
    await order(
      anna,
      2,
      (c, k) => c.add(k.item('cola')).add(k.item('teigtaschen')),
    );
    final t3 = await order(
      anna,
      3,
      (c, k) => c.add(k.item('leitungswasser')).add(k.item('teigtaschen')),
    );
    final t4 = await order(ben, 4, (c, k) => bowl(c.add(k.item('cola')), k));
    await order(
      ben,
      5,
      (c, k) => c
          .add(k.item('teigtaschen'))
          .add(k.item('teigtaschen'))
          .add(k.item('cola')),
    );
    final t6 = await order(ben, 6, (c, k) => c.add(k.item('cola')));

    // Der Chef an der Kassa: Tische 7 und 8.
    await r.placeAtRegister(
      orderId: 'kassa-tisch-7',
      kind: OrderKind.table,
      number: 7,
      roundId: 'kassa-7-1',
      lines: const Cart.empty().add(demo.cola).add(demo.teigtaschen),
    );
    await r.placeAtRegister(
      orderId: 'kassa-tisch-8',
      kind: OrderKind.table,
      number: 8,
      roundId: 'kassa-8-1',
      lines: const Cart.empty().add(
        demo.huhnBowl,
        options: [demo.normal, demo.reis],
      ),
    );

    // Anna ruft an Tisch 1 den 2. Gang ab.
    final called = await anna.send(CallCourse(orderId: t1.orderId));
    expect(called?.ok, isTrue, reason: '$called');
    expect(called!.data['course'], 2);

    // Ben: zweite Runde an Tisch 4.
    final t4b = await order(ben, 4, (c, k) => c.add(k.item('teigtaschen')));
    expect(t4b.orderId, t4.orderId);

    // Ben storniert an Tisch 5 eine Teigtasche.
    await untilSameState(r, [ben]);
    final teig5 = atTable(ben, 5).lines.firstWhere(
      (l) => l.snapshot.itemId == 'teigtaschen',
    );
    final cancelled = await ben.send(
      CancelLine(
        orderId: teig5.orderId,
        lineId: teig5.id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
      ),
    );
    expect(cancelled?.ok, isTrue, reason: '$cancelled');

    // Der Chef storniert an der Kassa an Tisch 2 die Cola.
    final o2 = (await r.orders.find(atTable(anna, 2).id))!;
    final c2 = await r.orders.cancel(
      o2.id,
      lineId: lineOfItem(o2, 'cola').id,
      quantity: 1,
      reason: CancelReason.guestDeclined,
      staff: r.chef,
      kitchenOn: true,
    );
    final slip2 = c2.slip;
    if (slip2 != null) {
      unawaited(r.kitchen.printEvent(slip2.orderId, slip2.eventSeq));
    }

    // Anna setzt Tisch 3 an Tisch 9; Ben übergibt Tisch 6 an Anna.
    final moved = await anna.send(MoveTable(orderId: t3.orderId, table: 9));
    expect(moved?.ok, isTrue, reason: '$moved');
    final handed = await ben.send(
      HandOverOrder(orderId: t6.orderId, toStaffId: r.anna.id),
    );
    expect(handed?.ok, isTrue, reason: '$handed');

    // Anna und Ben bestellen fast zugleich an Tisch 8 (Chef): beide Runden
    // hängen sich an dieselbe Bestellung.
    await anna.add('table:8', (c) => c.add(anna.mirror!.catalog.item('cola')));
    await ben.add(
      'table:8',
      (c) => c.add(ben.mirror!.catalog.item('teigtaschen')),
    );
    final both = await Future.wait([
      anna.drafts.place('table:8', const RemotePlace.table(8)),
      ben.drafts.place('table:8', const RemotePlace.table(8)),
    ]);
    for (final p in both) {
      expect(p, isA<Placed>());
      expect((p as Placed).orderId, 'kassa-tisch-8');
    }

    // Anna bestellt an Tisch 6, den sie jetzt hat.
    final t6b = await order(anna, 6, (c, k) => c.add(k.item('teigtaschen')));
    expect(t6b.orderId, t6.orderId);

    // Der Chef kassiert an der Kassa Tisch 1 und Tisch 9 bar.
    await r.untilPrinted();
    for (final (id, sale) in [(t1.orderId, 'abend-1'), (t3.orderId, 'abend-2')]) {
      final o = (await r.orders.find(id))!;
      final done = await r.sales.completeCash(
        saleId: sale,
        cart: billOf(o),
        givenCents: 20000,
        staff: r.chef,
      );
      expect((await done.print).ok, isTrue);
      expect((await r.orders.find(id))!.state, OrderState.closed);
    }

    await r.untilPrinted();
    await untilSameState(r, [anna, ben]);
    expect(anna.mirror!.orders.map((o) => o.id), isNot(contains(t1.orderId)));
    expect(
      {for (final o in ben.mirror!.orders) '${o.kind.wire} ${o.number}'},
      {
        for (final n in [2, 4, 5, 6, 7, 8]) 'table $n',
      },
    );
    expect(anna.drafts.drafts.value, isEmpty);
    expect(ben.drafts.drafts.value, isEmpty);
    expect(atTable(ben, 8).rounds.map((x) => x.number), [1, 2, 3]);
    expect(atTable(anna, 6).ownerId, r.anna.id);
    await expectLogAndSlips(r);
  });

  test('die Kassa kassiert Tisch 3 mit Karte (Schloss), während ein '
      'Handgerät an Tisch 4 bestellt: Der Küchenbon für Tisch 4 druckt, die '
      'Zahlung läuft durch; ein Auftrag an Tisch 3 bekommt locked', () async {
    final r = await RegisterUnderTest.start();
    addTearDown(r.stop);
    final anna = await HandheldUnderTest.pair(r, pin: annaPin);
    addTearDown(anna.close);

    final t3 = await r.placeAtRegister(
      orderId: 'kassa-tisch-3',
      kind: OrderKind.table,
      number: 3,
      roundId: 'kassa-3-1',
      lines: const Cart.empty().add(demo.cola).add(demo.teigtaschen),
    );
    await r.untilPrinted();
    final ticketsBefore = r.printer.calls.length;

    // Das Terminal hängt, bis der Gast die Karte hinhält.
    final card = Completer<CardPaymentResult>();
    r.terminal.hang = card;
    final paying = r.sales.payByCard(
      paymentId: 'karte-tisch-3',
      cart: billOf(t3),
      staff: r.chef,
    );
    await until(
      () => r.terminal.payments.isNotEmpty,
      what: 'das Terminal wird gefragt',
    );
    expect((await r.orders.find(t3.id))!.isLocked, isTrue);

    final t4 = await order(
      anna,
      4,
      (c, k) => bowl(c.add(k.item('cola')), k),
    );
    await r.untilPrinted();
    final tickets = r.printer.calls.skip(ticketsBefore).toList();
    expect(tickets, containsAll(['ticket:Tisch 4', 'ticket:Tisch 4:bar']));
    for (final s in await r.slips.forOrder(t4.orderId)) {
      expect(s.state.name, 'printed');
    }

    // An Tisch 3 geht nichts, solange die Karte läuft.
    await anna.add('table:3', (c) => c.add(anna.mirror!.catalog.item('cola')));
    final refused = await anna.drafts.place(
      'table:3',
      const RemotePlace.table(3),
    );
    expect(refused, isA<Refused>());
    expect((refused as Refused).refusal, Refusal.locked);
    expect(anna.drafts.drafts.value['table:3']!.cart.lines, hasLength(1));
    final line = t3.lines.first;
    final cancel = await anna.send(
      CancelLine(
        orderId: t3.id,
        lineId: line.id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
      ),
    );
    expect(cancel?.refusal, Refusal.locked);

    card.complete(const CardPaid(txCode: 'TX-T3'));
    final outcome = await paying;
    expect(outcome, isA<CardSaleDone>());
    final paid = (await r.orders.find(t3.id))!;
    expect(paid.state, OrderState.closed);
    expect(paid.isLocked, isFalse);
    expect(paid.lines.every((l) => l.openQuantity == 0), isTrue);

    await r.untilPrinted();
    await untilSameState(r, [anna]);
    expect(anna.mirror!.orders.map((o) => o.id), [t4.orderId]);
    await expectLogAndSlips(r);
  });

  test('ohne Handgerät: nach einem Abend an der Kassa allein gibt es keine '
      'Zentrale, keinen Lauscher und keine Zeile in handhelds', () async {
    // Geprüft wird hier die Datenbank: am Ende des Abends und nach einem
    // Neustart an derselben Datei. Den Teil "keine Zentrale, kein Lauscher"
    // kann dieser Test noch nicht ehrlich prüfen, weil die Zentrale in lib/
    // erst in Aufgabe 11 verdrahtet wird; dort wird er am Provider der
    // Zentrale geprüft.
    final dir = await Directory.systemTemp.createTemp('kassa-ohne-handgeraet');
    addTearDown(() => dir.delete(recursive: true));
    final r = await RegisterUnderTest.start(file: File('${dir.path}/kassa.db'));
    addTearDown(r.stop);
    Future<void> noHandheldRows(String when) async {
      for (final table in const [
        'handhelds',
        'handheld_commands',
        'handheld_drafts',
      ]) {
        final rows = await r.db
            .customSelect('SELECT COUNT(*) AS c FROM "$table"')
            .getSingle();
        expect(rows.read<int>('c'), 0, reason: '$table $when');
      }
    }

    final t5 = await r.placeAtRegister(
      orderId: 'kassa-tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'kassa-5-1',
      lines: const Cart.empty()
          .add(demo.cola)
          .add(demo.teigtaschen)
          .nextCourse(1)
          .add(demo.huhnBowl, options: [demo.normal, demo.reis]),
      staff: r.anna,
    );
    await r.untilPrinted();
    final course = await r.orders.callCourse(
      t5.id,
      staff: r.anna,
      kitchenOn: true,
    );
    if (course.slip != null) {
      unawaited(r.kitchen.printEvent(t5.id, course.slip!.eventSeq));
    }
    final t2 = await r.placeAtRegister(
      orderId: 'kassa-tisch-2',
      kind: OrderKind.table,
      number: 2,
      roundId: 'kassa-2-1',
      lines: const Cart.empty().add(demo.cola).add(demo.teigtaschen),
    );
    final c2 = await r.orders.cancel(
      t2.id,
      lineId: lineOfItem(t2, 'teigtaschen').id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: r.chef,
      kitchenOn: true,
    );
    unawaited(r.kitchen.printEvent(t2.id, c2.slip!.eventSeq));
    await r.untilPrinted();
    for (final (id, sale) in [(t5.id, 'allein-1'), (t2.id, 'allein-2')]) {
      final done = await r.sales.completeCash(
        saleId: sale,
        cart: billOf((await r.orders.find(id))!),
        givenCents: 20000,
        staff: r.chef,
      );
      expect((await done.print).ok, isTrue);
    }
    await expectLogAndSlips(r);
    r.clock.value = r.clock.value.add(const Duration(hours: 4));
    final day = await r.container.read(dayRepositoryProvider).summary();
    await r.container
        .read(dayRepositoryProvider)
        .close(
          countedCents: day!.expectedCashCents,
          leftInDrawerCents: 0,
          staff: r.chef,
        );

    // An der Datenbank des Abends, bevor sie geschlossen wird.
    await noHandheldRows('am Abend');

    // Neustart an derselben Datei: der Abend ist noch da, die drei Tabellen
    // sind weiter leer.
    await r.stop();
    await r.restart();
    expect(await r.orders.find(t5.id), isNotNull, reason: 'dieselbe Datei');
    await noHandheldRows('nach dem Neustart');
  });

  test('eine Änderung, die größer wäre als die größte erlaubte Nachricht, '
      'legt die Zentrale nicht lahm: die Verbindung dieses Geräts wird neu '
      'aufgebaut, die anderen Geräte arbeiten weiter', () async {
    final r = await RegisterUnderTest.start();
    addTearDown(r.stop);
    final anna = await HandheldUnderTest.pair(r, pin: annaPin);
    addTearDown(anna.close);
    final ben = await HandheldUnderTest.pair(r, pin: benPin);
    addTearDown(ben.close);
    expect(r.publisher.opened, 2, reason: 'Anna Strom 0, Ben Strom 1');
    final annaWire = anna.wire;
    final benWire = ben.wire;
    final dials = r.dials;

    r.publisher.inflateNext(0);
    await r.placeAtRegister(
      orderId: 'kassa-tisch-7',
      kind: OrderKind.table,
      number: 7,
      roundId: 'kassa-7-1',
      lines: const Cart.empty().add(demo.cola),
    );

    // Anna verbindet neu und hat danach den Stand; Ben bleibt verbunden.
    await until(
      () => !identical(anna.wire, annaWire) && anna.online,
      what: 'Anna verbindet neu',
    );
    await untilSameState(r, [anna, ben]);
    expect(identical(ben.wire, benWire), isTrue, reason: 'Ben bleibt');
    expect(r.dials, dials + 1);
    expect(anna.state.staff?.name, 'Anna', reason: 'resume nach Neuverbinden');

    // Beide arbeiten weiter.
    await order(anna, 2, (c, k) => c.add(k.item('cola')));
    await order(ben, 3, (c, k) => c.add(k.item('teigtaschen')));
    await r.untilPrinted();
    await untilSameState(r, [anna, ben]);
    expect(identical(ben.wire, benWire), isTrue);
  });

  testWidgets('Theke: die Kassa hat "+ Theke" offen und noch nichts '
      'gespeichert, ein Handgerät legt eine Bestellung an der Theke an, '
      'danach der erste Tipp an der Kassa: zwei Bestellungen mit zwei '
      'verschiedenen Thekennummern', (t) async {
    final kitchen = FakeKitchenService();
    await pumpRestaurant(
      t,
      extra: [kitchenServiceProvider.overrideWithValue(kitchen)],
    );
    // Küchenbons über den Kassendrucker.
    await setSettings(
      t,
      (s) => s.copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.0.2.50',
        printerName: 'Kassendrucker',
        kitchenMode: KitchenMode.receiptPrinter,
      ),
    );
    await t.tap(find.byKey(const Key('new-counter-order')));
    await t.pumpAndSettle();
    final target = containerOf(t).read(cartTargetProvider) as OrderDraftTarget;
    expect(target.kind, OrderKind.counter);
    expect(await ordersOf(t).find(target.orderId), isNull);

    final c = containerOf(t);
    final runner = CommandRunner(
      db: c.read(databaseProvider),
      orders: c.read(orderRepositoryProvider),
      settings: c.read(settingsRepositoryProvider),
      catalog: c.read(catalogRepositoryProvider),
      soldOut: c.read(soldOutRepositoryProvider),
      staff: c.read(staffRepositoryProvider),
      slips: c.read(kitchenSlipRepositoryProvider),
      handhelds: c.read(handheldRepositoryProvider),
      clock: c.read(clockProvider),
      menuStamp: menuStampOf,
      printKitchen: (_, _) {},
      printSlip: (_) {},
      printInterim: (_, _, _) {},
    );
    final answer = await runner.run(
      'hand-theke-1',
      PlaceRound(
        place: const RemotePlace.counterNew(),
        lines: const [RemoteLine(lineId: 'l1', itemId: 'cola', quantity: 1)],
        menuStamp: menuStampOf(demo.catalog),
      ),
      handheldId: 'h1',
      staff: await staffOf(t, '4711'),
    );
    expect(answer.ok, isTrue, reason: '$answer');
    await t.pump();
    await t.pumpAndSettle();

    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();

    final open = (await ordersOf(t).watchOpen().first)
        .where((o) => o.kind == OrderKind.counter)
        .toList();
    expect(open, hasLength(2));
    expect({for (final o in open) o.number}, hasLength(2));
    final mine = containerOf(t).read(cartTargetProvider) as OrderDraftTarget;
    final saved = (await ordersOf(t).find(mine.orderId))!;
    expect(saved.number, mine.number, reason: 'der Bon folgt seiner Nummer');
    expect([for (final l in saved.draft.lines) l.item.id], ['teigtaschen']);
    expect(answer.data['number'], isNot(saved.number));
    // Die Überschrift an der Kassa zeigt die neue Nummer.
    expect(
      textOf(t, const Key('order-header')),
      contains('Theke ${saved.number}'),
    );

    // "Bestellen": der Küchenbon trägt die neue Nummer.
    kitchen.calls.clear();
    await t.tap(find.byKey(const Key('place-order')));
    await t.pumpAndSettle();
    expect(kitchen.calls, ['ticket:Theke ${saved.number}']);
    expect(t.takeException(), isNull);
  });
}
