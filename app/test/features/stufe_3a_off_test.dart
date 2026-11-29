// Ohne weitere Station, mit Gängen aus und ohne ausverkauften Artikel ist kein
// Tipp, kein Bildschirm, kein Ausdruck, kein gespeicherter Entwurf und kein
// Eintrag im Protokoll anders als in 1.13.0, im Imbiss und im Restaurant.
// Der Test legt keine neuen Vorlagen an: Er vergleicht mit den Erwartungen
// der vorhandenen Tests (Küchenbon, Bestellungen, Protokoll, Entwurf) und mit
// den Bildern. Jede Aufgabe der Stufe 3a ergänzt [_newKeys].

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/escpos.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt_layout.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

/// Die Schlüssel, die die Stufe 3a dazubringt (Stationen, Gänge,
/// Ausverkauft). Ohne weitere Station, mit Gängen aus und ohne ausverkauften
/// Artikel steht keiner im Baum.
const _newKeys = <String>[
  'add-station',
  'course-divider',
  'course-fire',
  'sold-out-toggle',
];

void _expectNoNewKey(String where) {
  for (final k in _newKeys) {
    expect(find.byKey(Key(k)), findsNothing, reason: '$where: $k');
  }
}

/// Eine Kassa ohne weitere Station.
Future<void> _expectNothingSet(WidgetTester t) async {
  final s = await containerOf(t).read(settingsRepositoryProvider).current();
  expect(s.stations, isEmpty);
  expect(s.categoryStations, isEmpty);
  expect(s.hasExtraStations, isFalse);
}

/// Kassa mit gefülltem Bon, bar verkauft, "Verkauf fertig", Bons.
Future<void> _sellAndLook(WidgetTester t) async {
  await _expectNothingSet(t);
  await tapItem(t, 'cola');
  await tapItem(t, 'teigtaschen');
  await t.pumpAndSettle();
  _expectNoNewKey('Kassa');
  // Der gespeicherte Entwurf: Zeilen mit Kennung, Artikel, Menge und
  // Optionen, sonst nichts (kein Gang, keine Station).
  final draft = jsonDecode((await draftOf(t))!) as Map<String, dynamic>;
  expect(draft, {
    'lines': [
      {
        'lineId': isA<String>(),
        'itemId': 'cola',
        'quantity': 1,
        'optionIds': <String>[],
      },
      {
        'lineId': isA<String>(),
        'itemId': 'teigtaschen',
        'quantity': 1,
        'optionIds': <String>[],
      },
    ],
  });

  await t.tap(find.byKey(const Key('pay-cash')));
  await t.pumpAndSettle();
  _expectNoNewKey('Bar');
  await t.tap(find.byKey(const Key('finish-sale')));
  await t.pumpAndSettle();
  expect(find.byKey(const Key('next-customer')), findsOneWidget);
  _expectNoNewKey('Verkauf fertig');
  expect(
    await queryRows(t, 'SELECT position, kind, amount_cents FROM payments'),
    [
      {'position': 0, 'kind': 'cash', 'amount_cents': 965},
    ],
  );
  expect(await queryRows(t, 'SELECT id FROM orders'), isEmpty);
  expect(await draftOf(t), isNull);

  await t.tap(find.byKey(const Key('next-customer')));
  await t.pumpAndSettle();
  _expectNoNewKey('Kassa leer');

  await t.tap(find.byKey(const Key('tab-Bons')));
  await t.pumpAndSettle();
  _expectNoNewKey('Bons');
  await t.tap(find.byKey(const Key('receipt-1')));
  await t.pumpAndSettle();
  expect(find.byKey(const Key('detail-total')), findsOneWidget);
  _expectNoNewKey('Bon-Detail');

  if (containerOf(t).read(sessionProvider)!.isChef) {
    await t.tap(find.byKey(const Key('tab-Abschluss')));
    await t.pumpAndSettle();
    _expectNoNewKey('Abschluss');
  }
}

final MonoImage _tinyImage = MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));

/// Zählender Drucker-Ersatz.
class _Transport implements PrinterTransport {
  final sent = <Uint8List>[];

  @override
  void startCall(Duration limit) {}

  @override
  void abandon() {}

  @override
  Future<int?> status(List<int> request) async => null;

  @override
  Future<void> send(Uint8List bytes) async => sent.add(bytes);
}

/// Menge, Name und Optionen der Zeilen eines Zettels, als Text.
List<String> _linesOf(KitchenTicket t) => [
  for (final l in t.lines)
    '${l.quantity} ${l.name}'
        '${l.options.isEmpty ? '' : ' [${l.options.join(', ')}]'}',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Imbiss: Kassa, Bezahlen bar, Verkauf fertig, Bons, Bon-Detail, '
      'Abschluss: kein neuer Schlüssel, Entwurf wie in 1.13.0', (t) async {
    await pumpKassa(t);
    expect(containerOf(t).read(sessionProvider)?.isChef, isFalse);
    await _sellAndLook(t);
  });

  testWidgets('Imbiss, Chef angemeldet: auch für ihn kein neuer Schlüssel', (
    t,
  ) async {
    await pumpKassa(t, pin: '4711');
    expect(containerOf(t).read(sessionProvider)?.isChef, isTrue);
    await _sellAndLook(t);
  });

  testWidgets('Imbiss, Bezahlen mit Karte: kein neuer Schlüssel', (t) async {
    await pumpKassa(
      t,
      overrides: await memoryOverrides(
        terminal: FakeCardTerminal(
          statusValue: const CardTerminalStatus(
            CardTerminalState.ready,
            merchantName: 'MH12345',
          ),
        ),
      ),
    );
    await _expectNothingSet(t);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pay-card')));
    await t.pump();
    _expectNoNewKey('Karte');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    _expectNoNewKey('Karte bezahlt');
  });

  testWidgets('Restaurant: Übersicht, Bestellung mit zwei Runden, Zahlen: '
      'kein neuer Schlüssel', (t) async {
    await pumpRestaurant(t);
    await _expectNothingSet(t);
    _expectNoNewKey('Übersicht');
    await tisch5(ordersOf(t), staff: await staffOf(t));
    await t.pumpAndSettle();
    _expectNoNewKey('Übersicht mit Bestellung');
    await t.tap(find.byKey(const Key('table-tile-5')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ordered-lines')), findsOneWidget);
    _expectNoNewKey('Bestellung');
    await t.tap(find.byKey(const Key('pay-order')));
    await t.pumpAndSettle();
    _expectNoNewKey('Zahlen');
    await t.tap(find.byKey(const Key('pay-all')));
    await t.pumpAndSettle();
    _expectNoNewKey('Zahl-Ansicht');
  });

  group('gedruckt und gespeichert', () {
    late TestShop shop;
    late ProviderContainer container;
    late List<KitchenTicket> rendered;
    late _Transport receiptT;
    late _Transport kitchenT;

    final raster = encodeRasterTicket(_tinyImage);

    setUp(() async {
      shop = await TestShop.open();
      rendered = [];
      receiptT = _Transport();
      kitchenT = _Transport();
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(shop.db),
          clockProvider.overrideWithValue(shop.clock),
          transportFactoryProvider.overrideWithValue(
            (settings) =>
                settings.printerAddress == '192.168.0.50' ? receiptT : kitchenT,
          ),
          kitchenImageRendererProvider.overrideWithValue((
            ticket, {
            required widthDots,
          }) async {
            rendered.add(ticket);
            return _tinyImage;
          }),
        ],
      );
      container.listen(receiptPrinterProvider, (_, _) {});
      container.listen(kitchenPrinterProvider, (_, _) {});
      final repo = container.read(settingsRepositoryProvider);
      await repo.save(
        (await repo.current()).copyWith(
          printerKind: PrinterKind.network,
          printerAddress: '192.168.0.50',
          cashDrawerEnabled: false,
          kitchenMode: KitchenMode.receiptPrinter,
        ),
      );
      for (var i = 0; i < 100; i++) {
        final s = container.read(settingsStreamProvider).value;
        final c = container.read(catalogStreamProvider).value;
        if (s?.kitchenMode == KitchenMode.receiptPrinter && c != null) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('Einstellungen kamen nicht an');
    });
    tearDown(() async {
      container.dispose();
      await shop.close();
    });

    test('Imbiss: der gedruckte Bon und der Küchenbon sind die aus 1.13.0: '
        'Bon, dann Küchenbon KÜCHE mit allen Zeilen, am Bondrucker', () async {
      final r = await container
          .read(saleServiceProvider)
          .completeCash(
            saleId: 's1',
            cart: cart,
            givenCents: 2000,
            staff: shop.anna,
          );
      expect((await r.print).ok, isTrue);
      expect((await r.kitchen)!.ok, isTrue);
      expect(receiptT.sent, [
        encodeEscPos(layoutReceipt(r.receipt, catalog.business)),
        raster,
      ]);
      expect(kitchenT.sent, isEmpty);
      final t = rendered.single;
      expect(t.title, 'KÜCHE');
      expect(t.kind, KitchenTicketKind.order);
      expect(t.banner, isNull);
      expect(t.number, r.receipt.number);
      expect(t.orderName, isNull);
      expect(t.note, isNull);
      expect(t.staffName, 'Anna');
      expect(_linesOf(t), ['2 Cola 0,33 l', '1 Huhn Bowl [XXL, Nudeln]']);
    });

    test('Restaurant: Bestellung mit zwei Runden, Storno, Tischwechsel, '
        'Zahlen: Protokoll und Zettel wie in 1.13.0', () async {
      final orders = container.read(orderRepositoryProvider);
      final slips = container.read(kitchenSlipRepositoryProvider);
      final kitchen = container.read(orderKitchenProvider);
      await tisch5(orders);
      var order = (await orders.find(tisch5Id))!;
      final cola = lineOfItem(order, 'cola');
      final bowl = lineOfItem(order, 'huhn-bowl');
      final teig = lineOfItem(order, 'teigtaschen');

      var events = await orders.events(tisch5Id);
      expect(events[0].details, {
        'kind': 'table',
        'number': 5,
        'name': 'Tisch 5',
      });
      expect(events[1].details, {
        'round': 1,
        'roundId': 'tisch-5-runde-1',
        'lines': [
          {
            'lineId': cola.id,
            'itemId': 'cola',
            'name': 'Cola 0,33 l',
            'quantity': 2,
            'unitPriceCents': 290,
            'unitDepositCents': 25,
            'taxPercent': 20,
            'options': <String>[],
            'forKitchen': true,
          },
          {
            'lineId': bowl.id,
            'itemId': 'huhn-bowl',
            'name': 'Huhn Bowl',
            'quantity': 1,
            'unitPriceCents': 1190,
            'unitDepositCents': 0,
            'taxPercent': 10,
            'options': ['XXL', 'Nudeln'],
            'forKitchen': true,
          },
        ],
      });
      expect(events[2].details['round'], 2);
      expect(events[2].details.keys.toSet(), {'round', 'roundId', 'lines'});
      expect(events[2].details['lines'], [
        {
          'lineId': teig.id,
          'itemId': 'teigtaschen',
          'name': 'Teigtaschen',
          'quantity': 1,
          'unitPriceCents': 650,
          'unitDepositCents': 0,
          'taxPercent': 10,
          'options': <String>[],
          'forKitchen': true,
        },
      ]);
      // Je Runde ein Zettel der Küche.
      expect(
        [for (final s in await slips.forOrder(tisch5Id)) (s.kind, s.station)],
        [
          (KitchenSlipKind.round, 'kitchen'),
          (KitchenSlipKind.round, 'kitchen'),
        ],
      );
      for (final s in await slips.forOrder(tisch5Id)) {
        expect((await kitchen.printSlip(s.id))!.ok, isTrue);
      }
      expect(rendered, hasLength(2));
      expect([for (final t in rendered) t.title], ['KÜCHE', 'KÜCHE']);
      expect([for (final t in rendered) t.orderName], ['Tisch 5', 'Tisch 5']);
      expect([for (final t in rendered) t.number], [null, null]);
      expect(_linesOf(rendered[0]), [
        '2 Cola 0,33 l',
        '1 Huhn Bowl [XXL, Nudeln]',
      ]);
      expect(_linesOf(rendered[1]), ['1 Teigtaschen']);

      // Storno einer Cola.
      rendered.clear();
      final cancelled = await orders.cancel(
        tisch5Id,
        lineId: cola.id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: orderStaff,
        kitchenOn: true,
      );
      events = await orders.events(tisch5Id);
      expect(events.last.details, {
        'lineId': cola.id,
        'name': 'Cola 0,33 l',
        'quantity': 1,
        'reason': 'wrong_entry',
        'cents': 315,
      });
      expect((await kitchen.printSlip(cancelled.slip!.id))!.ok, isTrue);
      expect(rendered.single.kind, KitchenTicketKind.voided);
      expect(rendered.single.banner, 'STORNO');
      expect(rendered.single.title, 'KÜCHE');
      expect(_linesOf(rendered.single), ['1 Cola 0,33 l']);

      // Tischwechsel.
      rendered.clear();
      final moved = await orders.moveToTable(
        tisch5Id,
        8,
        staff: orderStaff,
        kitchenOn: true,
      );
      events = await orders.events(tisch5Id);
      expect(events.last.details, {
        'fromKind': 'table',
        'fromNumber': 5,
        'toKind': 'table',
        'toNumber': 8,
        'fromName': 'Tisch 5',
        'toName': 'Tisch 8',
      });
      expect((await kitchen.printSlip(moved.slip!.id))!.ok, isTrue);
      expect(rendered.single.kind, KitchenTicketKind.moved);
      expect(rendered.single.note, 'Tisch 5 ist jetzt Tisch 8');
      expect(rendered.single.orderName, 'Tisch 8');
      expect(rendered.single.title, 'KÜCHE');

      // Alles Offene bar zahlen.
      order = (await orders.find(tisch5Id))!;
      final receipt = await shop.receipts.finalizeCashSale(
        saleId: 'b1',
        cart: billOf(order),
        givenCents: 2155,
        staff: shop.anna,
      );
      events = await orders.events(tisch5Id);
      expect(
        [for (final e in events) e.kind],
        [
          OrderEventKind.opened,
          OrderEventKind.round,
          OrderEventKind.round,
          OrderEventKind.lineCancelled,
          OrderEventKind.moved,
          OrderEventKind.paid,
          OrderEventKind.closed,
        ],
      );
      expect(events[5].details, {
        'receiptId': 'b1',
        'receiptNumber': receipt.number,
        'totalCents': 2155,
        'units': [
          for (final l in order.openLines)
            {'lineId': l.id, 'quantity': l.openQuantity},
        ],
      });
      expect(events[6].details, isEmpty);
      // Gedruckt wurde nichts außer den vier Zetteln, alle am Bondrucker.
      expect(receiptT.sent, [raster, raster, raster, raster]);
      expect(kitchenT.sent, isEmpty);
      for (final s in await slips.forOrder(tisch5Id)) {
        expect(s.station, 'kitchen');
        expect(s.state, KitchenSlipState.printed);
      }
    });
  });
}
