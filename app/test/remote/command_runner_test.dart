// Stufe 4b-1, Task 2: die Kassa führt Aufträge der Handgeräte ohne
// Bildschirm aus, jeden genau einmal (Spec 5.5, 6 Punkt 1).

import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart' show TaxRate;
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_replay.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import 'runner_rig.dart';

var _lineNo = 0;

RemoteLine _line(
  String itemId, {
  int quantity = 1,
  List<String> options = const [],
  int course = 0,
}) => RemoteLine(
  lineId: 'zeile-${_lineNo++}',
  itemId: itemId,
  quantity: quantity,
  optionIds: options,
  course: course,
);

PlaceRound _round(
  RemotePlace place,
  List<RemoteLine> lines, {
  String stamp = 'karte-1',
}) => PlaceRound(place: place, lines: lines, menuStamp: stamp);

void main() {
  late RunnerRig rig;

  setUp(() async => rig = await RunnerRig.open());
  tearDown(() => rig.close());

  Future<RemoteAnswer> run(
    String id,
    RemoteCommand c, {
    Staff? staff,
    String handheld = 'h1',
  }) => rig.runner.run(id, c, handheldId: handheld, staff: staff ?? rig.ben);

  Future<String?> draftOf(String orderId) async => (await rig.shop.db
          .customSelect(
            'SELECT draft_json FROM orders WHERE id = ?',
            variables: [Variable.withString(orderId)],
          )
          .getSingle())
      .read<String?>('draft_json');

  /// Jede Art von Auftrag an die Bestellung [orderId].
  List<RemoteCommand> everyCommand(String orderId, String lineId) => [
    _round(RemotePlace.order(orderId), [_line('cola')]),
    CancelLine(
      orderId: orderId,
      lineId: lineId,
      quantity: 1,
      reason: CancelReason.wrongEntry,
    ),
    CallCourse(orderId: orderId),
    MoveTable(orderId: orderId, table: 9),
    HandOverOrder(orderId: orderId, toStaffId: rig.chef.id),
    HandBackOrder(
      orderId: orderId,
      backStaffId: rig.anna.id,
      backStaffName: 'Anna',
    ),
    PrintInterim(orderId: orderId),
    const PrintSlip(slipId: 'gibt-es-nicht'),
  ];

  test('placeRound an freiem Tisch 5: Bestellung entsteht, zuständig ist die '
      'Person des Handgeräts, Runde 1, ein Zettel, printKitchen einmal '
      'gerufen', () async {
    final a = await run(
      'c1',
      _round(const RemotePlace.table(5), [_line('cola', quantity: 2)]),
    );

    expect(a.ok, isTrue, reason: '$a');
    final orderId = a.data['orderId'] as String;
    expect(a.data, {'orderId': orderId, 'kind': 'table', 'number': 5, 'round': 1});
    final order = (await rig.orders.find(orderId))!;
    expect((order.kind, order.number), (OrderKind.table, 5));
    expect((order.ownerId, order.ownerName), (rig.ben.id, 'Ben'));
    expect((order.openedById, order.openedByName), (rig.ben.id, 'Ben'));
    final line = order.lines.single;
    expect((line.round, line.roundId, line.orderedQuantity), (1, 'c1', 2));
    expect(line.unitPriceCents, cola.priceCents);
    final slips = await rig.slips.forOrder(orderId);
    expect(slips, hasLength(1));
    expect(rig.kitchen, [(orderId, slips.single.eventSeq)]);
    for (final e in await rig.orders.events(orderId)) {
      expect((e.staffId, e.staffName), (rig.ben.id, 'Ben'));
    }
    expect(
      jsonDecode((await rig.handhelds.answerOf('c1'))!),
      a.toJson(),
    );
  });

  test('derselbe Auftrag noch einmal: dieselbe Antwort, keine zweite Runde, '
      'printKitchen nicht noch einmal', () async {
    final c = _round(const RemotePlace.table(5), [_line('cola')]);
    final first = await run('c1', c);
    final counts = await rig.orderCounts();

    final again = await run('c1', c);
    // Auch mit anderem Inhalt und einer anderen Person: die Nummer zählt.
    final other = await run(
      'c1',
      _round(const RemotePlace.table(6), [_line('teigtaschen')]),
      staff: rig.anna,
    );

    expect(again, first);
    expect(other, first);
    expect(await rig.orderCounts(), counts);
    expect(rig.kitchen, hasLength(1));
    expect(await rig.count('handheld_commands'), 1);
  });

  test('zwei Geräte, erste Runde für denselben freien Tisch: die erste legt '
      'an; die zweite hängt an (Alle) oder bekommt notYours mit dem Namen '
      '(Nur wer zuständig ist, kein Chef)', () async {
    final both = await Future.wait([
      run('a', _round(const RemotePlace.table(5), [_line('cola')])),
      run(
        'b',
        _round(const RemotePlace.table(5), [_line('teigtaschen')]),
        staff: rig.anna,
        handheld: 'h2',
      ),
    ]);
    expect(both[0].data['round'], 1);
    expect(both[1].data['round'], 2);
    expect(both[1].data['orderId'], both[0].data['orderId']);
    final order = (await rig.orders.find(both[0].data['orderId'] as String))!;
    expect(order.ownerName, 'Ben');
    expect(order.lines.map((l) => l.staffName), ['Ben', 'Anna']);

    await rig.close();
    rig = await RunnerRig.open(access: TableAccess.own);
    final own = await Future.wait([
      run('a', _round(const RemotePlace.table(5), [_line('cola')])),
      run(
        'b',
        _round(const RemotePlace.table(5), [_line('teigtaschen')]),
        staff: rig.anna,
        handheld: 'h2',
      ),
    ]);
    expect(own[0].ok, isTrue);
    expect(own[1], const RemoteAnswer.refused(Refusal.notYours, {
      'ownerName': 'Ben',
    }));
    final mine = (await rig.orders.find(own[0].data['orderId'] as String))!;
    expect(mine.lines, hasLength(1));
    // Der Chef darf.
    final chef = await run(
      'c',
      _round(const RemotePlace.table(5), [_line('teigtaschen')]),
      staff: rig.chef,
    );
    expect(chef.data['round'], 2);
  });

  test('die Preise kommen von der Kassa: ein Auftrag mit erfundenem Preis, '
      'Rabatt, freiem Betrag, Pfand zurück oder Gutschein im JSON speichert '
      'nur Artikel, Extras, Menge, Gang zum Preis der Kassa', () async {
    final json = {
      'kind': 'placeRound',
      'place': {'kind': 'table', 'number': 3},
      'menuStamp': 'karte-1',
      'discount': {'kind': 'percent', 'value': 100},
      'vouchers': [
        {'id': 'v', 'code': 'X', 'balanceCents': 9999},
      ],
      'lines': [
        {
          'lineId': 'a',
          'itemId': 'cola',
          'quantity': 2,
          'optionIds': <String>[],
          'course': 0,
          'unitPriceCents': 1,
          'priceCents': 1,
          'discount': {'kind': 'percent', 'value': 100},
          'open': {'cents': 1, 'taxPercent': 20},
          'depositReturn': {'cents': 25},
          'voucherSale': {'cents': 5000},
          'frozen': {'itemId': 'cola', 'priceCents': 1},
        },
        {
          'lineId': 'b',
          'itemId': 'huhn-bowl',
          'quantity': 1,
          'optionIds': [xxl.id, nudeln.id],
          'course': 2,
          'unitPriceCents': 0,
        },
      ],
    };

    final a = await run('p', RemoteCommand.fromJson(json));

    expect(a.ok, isTrue, reason: '$a');
    final order = (await rig.orders.find(a.data['orderId'] as String))!;
    final [c, b] = order.lines;
    expect((c.snapshot.itemId, c.orderedQuantity), ('cola', 2));
    expect((c.unitPriceCents, c.unitDepositCents), (
      cola.priceCents,
      cola.depositCents,
    ));
    expect(c.snapshot.options, isEmpty);
    expect((b.snapshot.itemId, b.orderedQuantity, b.course), (
      'huhn-bowl',
      1,
      2,
    ));
    expect(
      b.unitPriceCents,
      huhnBowl.priceCents + xxl.surchargeCents + nudeln.surchargeCents,
    );
    expect(b.snapshot.options.map((o) => o.id), [xxl.id, nudeln.id]);
    expect(
      order.openCents,
      2 * (cola.priceCents + cola.depositCents) +
          huhnBowl.priceCents +
          xxl.surchargeCents +
          nudeln.surchargeCents +
          huhnBowl.depositCents,
    );

    // Zeilen, die nur im Code entstehen, gibt es in der Speisekarte nicht.
    final counts = await rig.orderCounts();
    var n = 0;
    for (final raw in [
      {'itemId': openAmountItemId(TaxRate.normal), 'open': {'cents': 1, 'taxPercent': 20}},
      {'itemId': depositReturnItemId(25), 'depositReturn': {'cents': 25}},
      {'itemId': voucherSaleItemId, 'voucherSale': {'cents': 5000}},
    ]) {
      final bad = RemoteCommand.fromJson({
        ...json,
        'lines': [
          {
            'lineId': 'x',
            'quantity': 1,
            'optionIds': <String>[],
            'course': 0,
            ...raw,
          },
        ],
      });
      expect(
        await run('bad-${n++}', bad),
        const RemoteAnswer.refused(Refusal.menuChanged),
        reason: '$raw',
      );
    }
    expect(await rig.orderCounts(), counts);
  });

  test('Stempel anders: menuChanged, nichts gespeichert; Artikel gibt es nicht '
      'mehr: menuChanged; Artikel ausverkauft: soldOut mit den Ids', () async {
    final counts = await rig.orderCounts();
    const menuChanged = RemoteAnswer.refused(Refusal.menuChanged);

    expect(
      await run(
        '1',
        _round(const RemotePlace.table(5), [_line('cola')], stamp: 'alt'),
      ),
      menuChanged,
    );
    expect(
      await run(
        '2',
        _round(const RemotePlace.table(5), [
          _line('cola'),
          _line('gibt-es-nicht'),
        ]),
      ),
      menuChanged,
    );
    expect(
      await run(
        '3',
        _round(const RemotePlace.table(5), [
          _line('huhn-bowl', options: [xxl.id, 'weg']),
        ]),
      ),
      menuChanged,
    );
    // Eine Pflichtgruppe ohne Wahl passt nicht zur Speisekarte.
    expect(
      await run(
        '4',
        _round(const RemotePlace.table(5), [_line('huhn-bowl')]),
      ),
      menuChanged,
    );
    expect(await rig.orderCounts(), counts);
    expect(rig.kitchen, isEmpty);

    await rig.soldOut.mark('teigtaschen', staff: rig.chef);
    expect(
      await run(
        '5',
        _round(const RemotePlace.table(5), [
          _line('cola'),
          _line('teigtaschen'),
          _line('teigtaschen', course: 2),
        ]),
      ),
      const RemoteAnswer.refused(Refusal.soldOut, {
        'itemIds': ['teigtaschen'],
      }),
    );
    expect(await rig.orderCounts(), counts);
  });

  test('Tisch nur mit Entwurf der Kassa (Anna): Chef hängt an, der Entwurf der '
      'Kassa bleibt stehen (placeRemoteRound); placeRound löscht ihn weiter '
      'wie in 1.16.0', () async {
    await rig.orders.saveDraft(
      orderId: 'kassa-4',
      kind: OrderKind.table,
      number: 4,
      draft: const Cart.empty().add(cola),
      staff: rig.anna,
    );
    final draft = await draftOf('kassa-4');
    expect(draft, isNotNull);

    final a = await run(
      'c1',
      _round(const RemotePlace.table(4), [_line('teigtaschen')]),
      staff: rig.chef,
    );

    expect(a.data['orderId'], 'kassa-4');
    expect(a.data['round'], 1);
    expect(await draftOf('kassa-4'), draft);
    final order = (await rig.orders.find('kassa-4'))!;
    expect(order.ownerName, 'Anna');
    expect(order.lines.single.snapshot.itemId, 'teigtaschen');
    expect(order.draft.lines.single.item.id, 'cola');

    // placeRound wie in 1.16.0.
    await rig.orders.saveDraft(
      orderId: 'kassa-6',
      kind: OrderKind.table,
      number: 6,
      draft: const Cart.empty().add(cola),
      staff: rig.anna,
    );
    await rig.orders.placeRound(
      orderId: 'kassa-6',
      kind: OrderKind.table,
      number: 6,
      roundId: 'r',
      lines: const Cart.empty().add(teigtaschen),
      staff: rig.anna,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    expect(await draftOf('kassa-6'), isNull);

    // Nur wer zuständig ist: Ben bekommt "gehört Anna".
    await rig.configure((s) => s.copyWith(tableAccess: TableAccess.own));
    expect(
      await run(
        'c2',
        _round(const RemotePlace.table(4), [_line('cola')]),
      ),
      const RemoteAnswer.refused(Refusal.notYours, {'ownerName': 'Anna'}),
    );
  });

  test('counterNew bekommt die nächste Nummer der Theke; die Antwort nennt '
      'sie', () async {
    final next = await rig.orders.nextCounterNumber();

    final a = await run(
      'c1',
      _round(const RemotePlace.counterNew(), [_line('cola')]),
    );
    final b = await run(
      'c2',
      _round(const RemotePlace.counterNew(), [_line('cola')]),
    );

    expect((a.data['kind'], a.data['number']), ('counter', next));
    expect((b.data['kind'], b.data['number']), ('counter', next + 1));
    expect(a.data['orderId'], isNot(b.data['orderId']));
    final order = (await rig.orders.find(a.data['orderId'] as String))!;
    expect((order.kind, order.number), (OrderKind.counter, next));
    expect(
      await run(
        'c3',
        _round(const RemotePlace.counterNew(), const []),
      ),
      const RemoteAnswer.refused(Refusal.nothingToOrder),
    );
  });

  test('gesperrte Bestellung: locked bei placeRound, cancel, callCourse, '
      'move, handOver, interim; nichts ändert sich', () async {
    await rig.configure((s) => s.copyWith(printerKind: PrinterKind.network));
    final order = await tableOrder(rig.orders, number: 3, staff: rig.ben);
    await rig.orders.lockForPayment(cart: billOf(order), paymentId: 'karte');
    final counts = await rig.orderCounts();
    final lineId = order.lines.first.id;

    var n = 0;
    for (final c in everyCommand(order.id, lineId)) {
      final a = await run('l${n++}', c);
      if (c is HandBackOrder || c is PrintSlip) continue;
      expect(a, const RemoteAnswer.refused(Refusal.locked), reason: c.kind);
    }
    expect(await rig.orderCounts(), counts);
    expect(rig.kitchen, isEmpty);
    expect(rig.interims, isEmpty);
    expect((await rig.orders.find(order.id))!.ownerId, rig.ben.id);
  });

  test('cancel: Menge größer als offen ist changed; Stornieren nur Chef und '
      'kein Chef ist notAllowed; sonst Storno mit Zettel', () async {
    final order = await tableOrder(rig.orders, number: 3, staff: rig.ben);
    final cola = lineOfItem(order, 'cola');
    CancelLine cancel(int q) => CancelLine(
      orderId: order.id,
      lineId: cola.id,
      quantity: q,
      reason: CancelReason.guestDeclined,
    );
    final counts = await rig.orderCounts();

    expect(
      await run('c1', cancel(2)),
      const RemoteAnswer.refused(Refusal.changed),
    );
    expect(
      await run(
        'c2',
        CancelLine(
          orderId: order.id,
          lineId: 'gibt-es-nicht',
          quantity: 1,
          reason: CancelReason.guestDeclined,
        ),
      ),
      const RemoteAnswer.refused(Refusal.changed),
    );
    await rig.configure((s) => s.copyWith(orderCancelChefOnly: true));
    expect(
      await run('c3', cancel(1)),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(await rig.orderCounts(), counts);
    expect(rig.kitchen, isEmpty);

    final ok = await run('c4', cancel(1), staff: rig.chef);

    expect(ok, const RemoteAnswer.ok());
    final after = (await rig.orders.find(order.id))!;
    expect(lineOfItem(after, 'cola').cancelledQuantity, 1);
    final e = (await rig.orders.events(order.id)).last;
    expect((e.kind, e.staffName), (OrderEventKind.lineCancelled, 'Chef'));
    expect(e.details['reason'], CancelReason.guestDeclined.wire);
    final slips = await rig.slips.forEvent(order.id, e.seq);
    expect(slips.single.kind, KitchenSlipKind.cancel);
    expect(rig.kitchen, [(order.id, e.seq)]);
  });

  test('callCourse, move (frei, besetzt), handOver, handBack wie an der '
      'Kassa; die Person im Protokoll ist die Person des Handgeräts', () async {
    final placed = await run(
      'r1',
      _round(const RemotePlace.table(5), [
        _line('cola'),
        _line('teigtaschen', course: 2),
      ]),
    );
    final orderId = placed.data['orderId'] as String;
    rig.kitchen.clear();

    // Gang abrufen.
    final called = await run('c1', CallCourse(orderId: orderId));
    expect(called, const RemoteAnswer.ok({'course': 2}));
    var e = (await rig.orders.events(orderId)).last;
    expect((e.kind, e.staffName), (OrderEventKind.courseCalled, 'Ben'));
    expect(rig.kitchen, [(orderId, e.seq)]);
    expect(
      await run('c2', CallCourse(orderId: orderId)),
      const RemoteAnswer.refused(Refusal.changed),
    );

    // Tisch wechseln: frei, dann besetzt.
    final moved = await run('m1', MoveTable(orderId: orderId, table: 6));
    expect(moved, const RemoteAnswer.ok());
    expect((await rig.orders.find(orderId))!.number, 6);
    e = (await rig.orders.events(orderId)).last;
    expect((e.kind, e.staffName), (OrderEventKind.moved, 'Ben'));
    expect(rig.kitchen.last, (orderId, e.seq));
    await tableOrder(rig.orders, number: 7, staff: rig.anna);
    expect(
      await run('m2', MoveTable(orderId: orderId, table: 7)),
      const RemoteAnswer.refused(Refusal.tableTaken),
    );
    expect((await rig.orders.find(orderId))!.number, 6);

    // Übergeben, an jemanden, den es nicht gibt, und an Anna.
    expect(
      await run('h0', HandOverOrder(orderId: orderId, toStaffId: 'niemand')),
      const RemoteAnswer.refused(Refusal.changed),
    );
    final handed = await run(
      'h1',
      HandOverOrder(orderId: orderId, toStaffId: rig.anna.id),
    );
    expect(handed, RemoteAnswer.ok({'fromId': rig.ben.id, 'fromName': 'Ben'}));
    expect((await rig.orders.find(orderId))!.ownerName, 'Anna');
    e = (await rig.orders.events(orderId)).last;
    expect((e.kind, e.staffName), (OrderEventKind.handedOver, 'Ben'));
    expect(e.details['toName'], 'Anna');

    // Rückgängig: Anna hat nicht übergeben und ist kein Chef.
    final back = HandBackOrder(
      orderId: orderId,
      backStaffId: rig.ben.id,
      backStaffName: 'Ben',
    );
    expect(
      await run('b1', back, staff: rig.anna),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(await run('b2', back), const RemoteAnswer.ok({'count': 1}));
    expect((await rig.orders.find(orderId))!.ownerName, 'Ben');
    e = (await rig.orders.events(orderId)).last;
    expect((e.kind, e.staffName), (OrderEventKind.handedOver, 'Ben'));
    expect(e.details['toName'], 'Ben');
    // Noch einmal: die letzte Übergabe ging an Ben selbst, von Anna; Ben
    // zurück an Ben passt nicht dazu.
    expect(await run('b3', back), const RemoteAnswer.refused(Refusal.changed));

    // Der Chef darf immer zurückgeben.
    await run('h2', HandOverOrder(orderId: orderId, toStaffId: rig.anna.id));
    expect(
      await run('b4', back, staff: rig.chef),
      const RemoteAnswer.ok({'count': 1}),
    );

    // Ohne Einträge (nur Entwurf der Kassa): die Merkliste des Runners.
    await rig.orders.saveDraft(
      orderId: 'kassa-8',
      kind: OrderKind.table,
      number: 8,
      draft: const Cart.empty().add(cola),
      staff: rig.anna,
    );
    expect(
      await run('h3', HandOverOrder(orderId: 'kassa-8', toStaffId: rig.ben.id)),
      RemoteAnswer.ok({'fromId': rig.anna.id, 'fromName': 'Anna'}),
    );
    final backToAnna = HandBackOrder(
      orderId: 'kassa-8',
      backStaffId: rig.anna.id,
      backStaffName: 'Anna',
    );
    expect(
      await run('b5', backToAnna, staff: rig.anna),
      const RemoteAnswer.refused(Refusal.notAllowed),
    );
    expect(await run('b6', backToAnna), const RemoteAnswer.ok({'count': 1}));
    expect((await rig.orders.find('kassa-8'))!.ownerName, 'Anna');
  });

  test('handBack nimmt Ziel und Namen von der Kassa: an eine dritte Person '
      'oder eine erfundene Kennung ist changed; die Merkliste gilt nur für die '
      'jetzt zuständige Person', () async {
    final placed = await run(
      'r1',
      _round(const RemotePlace.table(5), [_line('cola')]),
    );
    final orderId = placed.data['orderId'] as String;
    await run('h1', HandOverOrder(orderId: orderId, toStaffId: rig.anna.id));
    final events = await rig.orders.events(orderId);
    final counts = await rig.orderCounts();

    for (final (id, name) in [
      (rig.chef.id, 'Chef'),
      ('erfunden', 'Erfunden'),
    ]) {
      expect(
        await run(
          'b-$id',
          HandBackOrder(orderId: orderId, backStaffId: id, backStaffName: name),
        ),
        const RemoteAnswer.refused(Refusal.changed),
        reason: id,
      );
      expect(
        await run(
          'c-$id',
          HandBackOrder(orderId: orderId, backStaffId: id, backStaffName: name),
          staff: rig.chef,
        ),
        const RemoteAnswer.refused(Refusal.changed),
        reason: 'Chef $id',
      );
    }
    expect(await rig.orderCounts(), counts);
    expect((await rig.orders.find(orderId))!.ownerName, 'Anna');

    // Der Name kommt von der Kassa, nicht vom Handgerät.
    expect(
      await run(
        'b-ben',
        HandBackOrder(
          orderId: orderId,
          backStaffId: rig.ben.id,
          backStaffName: 'Falsch',
        ),
      ),
      const RemoteAnswer.ok({'count': 1}),
    );
    final order = (await rig.orders.find(orderId))!;
    expect((order.ownerId, order.ownerName), (rig.ben.id, 'Ben'));
    final e = (await rig.orders.events(orderId)).last;
    expect(e.details['toName'], 'Ben');
    expect(await rig.orders.events(orderId), hasLength(events.length + 1));

    // Nur Entwurf der Kassa: Ben übergibt Annas Tisch an den Chef, dann gibt
    // die Kassa ihn (ohne Eintrag) an Ben. Die Merkliste gilt nicht mehr.
    await rig.orders.saveDraft(
      orderId: 'kassa-8',
      kind: OrderKind.table,
      number: 8,
      draft: const Cart.empty().add(cola),
      staff: rig.anna,
    );
    expect(
      (await run(
        'h2',
        HandOverOrder(orderId: 'kassa-8', toStaffId: rig.chef.id),
      )).ok,
      isTrue,
    );
    await rig.orders.handOver('kassa-8', to: rig.ben, by: rig.chef);
    expect(
      await run(
        'b-8',
        HandBackOrder(
          orderId: 'kassa-8',
          backStaffId: rig.anna.id,
          backStaffName: 'Anna',
        ),
      ),
      const RemoteAnswer.refused(Refusal.changed),
    );
    expect((await rig.orders.find('kassa-8'))!.ownerName, 'Ben');
  });

  test('die Person gibt es nicht mehr: notAllowed bei jedem Auftrag, nichts '
      'gespeichert', () async {
    await rig.configure((s) => s.copyWith(printerKind: PrinterKind.network));
    final order = await tableOrder(rig.orders, number: 3, staff: rig.ben);
    final counts = await rig.orderCounts();
    const gone = Staff(id: 'weg', name: 'Weg', role: StaffRole.chef);

    var n = 0;
    for (final c in [
      _round(const RemotePlace.table(5), [_line('cola')]),
      _round(const RemotePlace.counterNew(), [_line('cola')]),
      ...everyCommand(order.id, order.lines.first.id),
    ]) {
      expect(
        await run('w${n++}', c, staff: gone),
        const RemoteAnswer.refused(Refusal.notAllowed),
        reason: c.kind,
      );
    }
    expect(await rig.orderCounts(), counts);
    expect(rig.kitchen, isEmpty);
    expect(rig.slipPrints, isEmpty);
    expect(rig.interims, isEmpty);
  });

  test('bei "Imbiss": jeder Auftrag notAllowed', () async {
    final order = await tableOrder(rig.orders, number: 3, staff: rig.ben);
    await rig.configure(
      (s) => s.copyWith(
        registerKind: RegisterKind.imbiss,
        printerKind: PrinterKind.network,
      ),
    );
    final counts = await rig.orderCounts();

    var n = 0;
    for (final c in [
      _round(const RemotePlace.table(5), [_line('cola')]),
      ...everyCommand(order.id, order.lines.first.id),
    ]) {
      expect(
        await run('i${n++}', c, staff: rig.chef),
        const RemoteAnswer.refused(Refusal.notAllowed),
        reason: c.kind,
      );
    }
    expect(await rig.orderCounts(), counts);
    expect(rig.kitchen, isEmpty);
  });

  test('interim: ohne Bondrucker noPrinter; sonst ok und printInterim einmal; '
      'printSlip für einen gedruckten Zettel druckt nicht', () async {
    final order = await tableOrder(rig.orders, number: 3, staff: rig.ben);

    expect(
      await run('i1', PrintInterim(orderId: order.id)),
      const RemoteAnswer.refused(Refusal.noPrinter),
    );
    expect(rig.interims, isEmpty);
    await rig.configure((s) => s.copyWith(printerKind: PrinterKind.network));
    expect(
      await run('i2', PrintInterim(orderId: order.id)),
      const RemoteAnswer.ok(),
    );
    expect(rig.interims, [(order.id, rig.ben.id, 'h1')]);
    expect(
      await run('i3', const PrintInterim(orderId: 'gibt-es-nicht')),
      const RemoteAnswer.refused(Refusal.changed),
    );

    // Küchenbon: gedruckt, ausgeblendet, unbekannt druckt nicht; wartend und
    // gescheitert schon.
    final slip = (await rig.slips.forOrder(order.id)).single;
    await rig.slips.setState(slip.id, KitchenSlipState.printed);
    expect(await run('s1', PrintSlip(slipId: slip.id)), const RemoteAnswer.ok());
    await rig.slips.setState(slip.id, KitchenSlipState.hidden);
    expect(await run('s2', PrintSlip(slipId: slip.id)), const RemoteAnswer.ok());
    expect(
      await run('s3', const PrintSlip(slipId: 'gibt-es-nicht')),
      const RemoteAnswer.ok(),
    );
    expect(rig.slipPrints, isEmpty);
    await rig.slips.setState(slip.id, KitchenSlipState.failed);
    expect(await run('s4', PrintSlip(slipId: slip.id)), const RemoteAnswer.ok());
    await rig.slips.setState(slip.id, KitchenSlipState.pending);
    expect(await run('s5', PrintSlip(slipId: slip.id)), const RemoteAnswer.ok());
    expect(rig.slipPrints, [slip.id, slip.id]);
  });

  test('ein Fehler mitten im Auftrag (Datenbank wirft beim Speichern der '
      'Antwort): nichts ist geschrieben, Antwort failed, der nächste Versuch '
      'mit derselben Nummer führt einmal aus', () async {
    final counts = await rig.orderCounts();
    final c = _round(const RemotePlace.table(5), [_line('cola')]);
    rig.handhelds.failNext = true;

    final failed = await run('c1', c);

    expect(failed, const RemoteAnswer.refused(Refusal.failed));
    expect(await rig.orderCounts(), counts);
    expect(await rig.handhelds.answerOf('c1'), isNull);
    expect(rig.kitchen, isEmpty);

    final ok = await run('c1', c);
    expect(ok.ok, isTrue);
    expect(ok.data['round'], 1);
    expect(await run('c1', c), ok);
    final order = (await rig.orders.find(ok.data['orderId'] as String))!;
    expect(order.lines, hasLength(1));
    expect(rig.kitchen, hasLength(1));
  });

  test('zwanzig Aufträge zugleich abgeschickt laufen nacheinander: das '
      'Protokoll hat lückenlose Nummern, keine Runde doppelt', () async {
    final answers = await Future.wait([
      for (var i = 0; i < 20; i++)
        run(
          'c$i',
          _round(const RemotePlace.table(5), [_line('cola')]),
          staff: i.isEven ? rig.ben : rig.anna,
          handheld: 'h${i % 3}',
        ),
    ]);

    expect(answers.every((a) => a.ok), isTrue);
    expect({for (final a in answers) a.data['orderId']}, hasLength(1));
    expect(
      [for (final a in answers) a.data['round']]..sort(),
      [for (var i = 1; i <= 20; i++) i],
    );
    final orderId = answers.first.data['orderId'] as String;
    final events = await rig.orders.events(orderId);
    expect(
      [for (final e in events) e.seq],
      [for (var i = 1; i <= events.length; i++) i],
    );
    expect(() => replayOrder(events), returnsNormally);
    final order = (await rig.orders.find(orderId))!;
    expect({for (final l in order.lines) l.roundId}, hasLength(20));
    expect(rig.kitchen, hasLength(20));
  });

  test('known: bekannte Nummer gibt die Antwort, unbekannte null; known wartet '
      'auf einen laufenden Auftrag mit dieser Nummer', () async {
    expect(await rig.runner.known('c1'), isNull);

    final running = run(
      'c1',
      _round(const RemotePlace.table(5), [_line('cola')]),
    );
    final known = rig.runner.known('c1');

    final answer = await running;
    expect(await known, answer);
    expect(await rig.runner.known('c1'), answer);
    expect(await rig.runner.known('c2'), isNull);
  });

  test('Tagesabschluss löscht Aufträge, die älter sind als der Beginn des '
      'vorigen Geschäftstags; jüngere bleiben', () async {
    final clock = rig.shop.clock;
    Future<void> save(String id, DateTime at) {
      clock.value = at;
      return rig.handhelds.saveAnswer(
        commandId: id,
        handheldId: 'h1',
        staffId: rig.ben.id,
        kind: 'placeRound',
        answerJson: '{"ok":true,"data":{}}',
      );
    }

    Future<void> closeDay(DateTime at) async {
      clock.value = at;
      await rig.shop.days.close(
        countedCents: 0,
        leftInDrawerCents: 0,
        staff: rig.chef,
      );
    }

    Future<Set<String>> ids() async => {
      for (final r in await rig.shop.db
          .select(rig.shop.db.handheldCommandRows)
          .get())
        r.id,
    };

    // Tag 1: kein Tag davor, der Abschluss löscht nichts.
    await save('alt', DateTime(2026, 11, 10, 9));
    clock.value = DateTime(2026, 11, 16, 10);
    await rig.shop.days.openOrCreateDay();
    await save('tag-1', DateTime(2026, 11, 16, 12));
    await closeDay(DateTime(2026, 11, 16, 23));
    expect(await ids(), {'alt', 'tag-1'});

    // Tag 2: alles vor dem Beginn von Tag 1 geht weg.
    clock.value = DateTime(2026, 11, 17, 10);
    await rig.shop.days.openOrCreateDay();
    await save('vor-tag-1', DateTime(2026, 11, 16, 9, 59));
    await save('tag-2', DateTime(2026, 11, 17, 12));
    await closeDay(DateTime(2026, 11, 17, 23));
    expect(await ids(), {'tag-1', 'tag-2'});

    // Tag 3: nun geht Tag 1 weg, Tag 2 bleibt.
    clock.value = DateTime(2026, 11, 18, 10);
    await rig.shop.days.openOrCreateDay();
    await closeDay(DateTime(2026, 11, 18, 23));
    expect(await ids(), {'tag-2'});
  });
}
