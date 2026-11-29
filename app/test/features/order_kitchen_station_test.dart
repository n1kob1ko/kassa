// Die Zettel einer Bestellung an den Druckern ihrer Stationen (Stufe 3a,
// Task 5).

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/station.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:kassa/ui/kitchen_texts.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';
import '../support/stations.dart';

final MonoImage _tinyImage = MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));

class _Transport implements PrinterTransport {
  final sent = <Uint8List>[];
  bool broken = false;

  @override
  void startCall(Duration limit) {}

  @override
  void abandon() {}

  @override
  Future<int?> status(List<int> request) async => null;

  @override
  Future<void> send(Uint8List bytes) async {
    if (broken) throw StateError('Drucker aus');
    sent.add(bytes);
  }
}

/// Ein Zettel-Speicher, dessen Lesen nach [onRead] einen veralteten Stand
/// liefert: der Aufruf liest "wartet", während ein anderer Aufruf den Zettel
/// schon gedruckt hat oder gescheitert ist.
class _StaleSlips extends KitchenSlipRepository {
  _StaleSlips(super.db, super.clock, this.onRead);

  final Future<void> Function() onRead;

  @override
  Future<List<KitchenSlip>> forEvent(String orderId, int eventSeq) async {
    final seen = await super.forEvent(orderId, eventSeq);
    await onRead();
    return seen;
  }
}

void main() {
  late TestShop shop;
  late ProviderContainer container;
  late List<KitchenTicket> rendered;
  late Map<String, _Transport> transports;

  _Transport kitchenT() => transports['192.168.0.60']!;
  _Transport barT() => transports['192.168.0.70']!;

  setUp(() async {
    shop = await TestShop.open();
    rendered = [];
    transports = {
      for (final a in ['192.168.0.50', '192.168.0.60', '192.168.0.70'])
        a: _Transport(),
    };
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        transportFactoryProvider.overrideWithValue(
          (settings) => transports[settings.printerAddress],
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
    container.listen(stationPrinterProvider('bar'), (_, _) {});
  });
  tearDown(() async {
    container.dispose();
    await shop.close();
  });

  /// Küche am eigenen Drucker, die Bar am eigenen Drucker; die Getränke
  /// gehören zur Bar.
  Future<void> configure({
    KitchenMode kitchen = KitchenMode.kitchenPrinter,
    bool bar = true,
    AppLanguage barLanguage = AppLanguage.de,
  }) async {
    final repo = container.read(settingsRepositoryProvider);
    var s = (await repo.current()).copyWith(
      printerKind: PrinterKind.network,
      printerAddress: '192.168.0.50',
      cashDrawerEnabled: false,
      kitchenMode: kitchen,
      kitchenPrinterKind: PrinterKind.network,
      kitchenPrinterAddress: '192.168.0.60',
    );
    s = bar
        ? withBar(s, categories: {cola.categoryId}).copyWith(
            stations: [
              Station(
                key: 'bar',
                ownPrinter: true,
                printerKind: PrinterKind.network,
                printerAddress: '192.168.0.70',
                language: barLanguage,
              ),
            ],
          )
        : s.copyWith(stations: const [], categoryStations: const {});
    await repo.save(s);
    for (var i = 0; i < 100; i++) {
      final now = container.read(settingsStreamProvider).value;
      final catalog = container.read(catalogStreamProvider).value;
      if (now != null &&
          catalog != null &&
          now.kitchenMode == kitchen &&
          now.stations.length == (bar ? 1 : 0)) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Einstellungen kamen nicht an');
  }

  OrderRepository orders() => container.read(orderRepositoryProvider);
  KitchenSlipRepository slips() =>
      container.read(kitchenSlipRepositoryProvider);
  OrderKitchen kitchen() => container.read(orderKitchenProvider);

  Future<KitchenSlip> slipOf(String orderId, int seq, String station) async =>
      (await slips().forEvent(
        orderId,
        seq,
      )).firstWhere((s) => s.station == station);

  Future<KitchenSlipState> stateOf(KitchenSlip s) async =>
      (await slips().find(s.id))!.state;

  /// Tisch 5 mit Gängen: Cola (Bar) sofort, Huhn Bowl (Küche) im 2. Gang.
  Future<int> place() async {
    final placed = await orders().placeRound(
      orderId: tisch5GaengeId,
      kind: OrderKind.table,
      number: 5,
      roundId: 'tisch-5-gaenge-runde-1',
      lines: const Cart.empty()
          .add(cola)
          .nextCourse(1)
          .add(huhnBowl, options: [xxl, nudeln]),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    return placed.slip!.eventSeq;
  }

  List<String> titles() => [for (final t in rendered) t.title];

  final de = kitchenTextsFor(AppLanguage.de);

  test('printEvent nach einer Runde mit Bar und Küche: zwei Drucke an zwei '
      'Druckern, beide Zettel printed', () async {
    await configure();
    final seq = await place();
    final result = await kitchen().printEvent(tisch5GaengeId, seq);
    expect(result.keys.toSet(), {kitchenStation, 'bar'});
    expect(result.values.every((o) => o.ok), isTrue);
    expect(kitchenT().sent, hasLength(1));
    expect(barT().sent, hasLength(1));
    expect(titles().toSet(), {de.station(kitchenStation), de.station('bar')});
    expect(
      await stateOf(await slipOf(tisch5GaengeId, seq, 'bar')),
      KitchenSlipState.printed,
    );
    expect(
      await stateOf(await slipOf(tisch5GaengeId, seq, kitchenStation)),
      KitchenSlipState.printed,
    );
  });

  test('Drucker der Bar fällt aus: Zettel bar failed, Zettel kitchen printed; '
      'watchMissing zeigt nur bar', () async {
    await configure();
    final seq = await place();
    barT().broken = true;
    final result = await kitchen().printEvent(tisch5GaengeId, seq);
    expect(result['bar']!.ok, isFalse);
    expect(result[kitchenStation]!.ok, isTrue);
    expect(
      await stateOf(await slipOf(tisch5GaengeId, seq, 'bar')),
      KitchenSlipState.failed,
    );
    expect(
      await stateOf(await slipOf(tisch5GaengeId, seq, kitchenStation)),
      KitchenSlipState.printed,
    );
    final missing = await slips().watchMissing(tisch5GaengeId).first;
    expect([for (final s in missing) s.station], ['bar']);
  });

  test(
    'printEvent zweimal schnell: jeder Zettel genau einmal gedruckt',
    () async {
      await configure();
      final seq = await place();
      await Future.wait([
        kitchen().printEvent(tisch5GaengeId, seq),
        kitchen().printEvent(tisch5GaengeId, seq),
      ]);
      expect(kitchenT().sent, hasLength(1));
      expect(barT().sent, hasLength(1));
    },
  );

  test('printEvent: ein Zettel, der seit dem Lesen gescheitert ist, druckt '
      'nicht von selbst noch einmal', () async {
    await configure();
    final seq = await place();
    final bar = await slipOf(tisch5GaengeId, seq, 'bar');
    // Ein zweiter Aufruf liest "wartet"; bevor er druckt, ist der Druck eines
    // anderen Aufrufs als gescheitert zu Ende gegangen.
    final stale = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        transportFactoryProvider.overrideWithValue(
          (settings) => transports[settings.printerAddress],
        ),
        kitchenImageRendererProvider.overrideWithValue((
          ticket, {
          required widthDots,
        }) async {
          rendered.add(ticket);
          return _tinyImage;
        }),
        kitchenSlipRepositoryProvider.overrideWith(
          (ref) => _StaleSlips(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            () => slips().setState(bar.id, KitchenSlipState.failed),
          ),
        ),
      ],
    );
    addTearDown(stale.dispose);
    stale.listen(kitchenPrinterProvider, (_, _) {});
    stale.listen(stationPrinterProvider('bar'), (_, _) {});
    for (var i = 0; i < 100; i++) {
      // Die Drucker folgen den Strömen der Einstellungen und der Speisekarte.
      if (stale.read(settingsStreamProvider).value != null &&
          stale.read(catalogStreamProvider).value != null &&
          stale.read(stationPrinterProvider('bar')) != null &&
          stale.read(kitchenPrinterProvider) != null) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    final result = await stale
        .read(orderKitchenProvider)
        .printEvent(tisch5GaengeId, seq);
    expect(result.keys, [kitchenStation]);
    expect(kitchenT().sent, hasLength(1));
    expect(barT().sent, isEmpty, reason: 'nichts von selbst ein zweites Mal');
    expect(await stateOf(bar), KitchenSlipState.failed);
  });

  test('Rundenzettel der Küche nach callCourse über printSlip gedruckt: '
      'heading "2. GANG: WARTEN" steht noch da', () async {
    await configure();
    final seq = await place();
    await orders().callCourse(
      tisch5GaengeId,
      staff: orderStaff,
      kitchenOn: true,
    );
    final slip = await slipOf(tisch5GaengeId, seq, kitchenStation);
    final outcome = await kitchen().printSlip(slip.id);
    expect(outcome?.ok, isTrue);
    expect(rendered.single.kind, KitchenTicketKind.order);
    expect(
      [for (final l in rendered.single.lines) l.heading],
      [de.courseHold(2)],
    );
    expect(de.courseHold(2), '2. GANG: WARTEN');
  });

  test('Zettel ABRUF nach einem späteren Storno gedruckt: Menge vom Moment '
      'des Abrufs', () async {
    await configure();
    await orders().placeRound(
      orderId: tisch5GaengeId,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty()
          .add(cola)
          .nextCourse(1)
          .add(teigtaschen)
          .add(teigtaschen),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    final called = await orders().callCourse(
      tisch5GaengeId,
      staff: orderStaff,
      kitchenOn: true,
    );
    final callSlip = called.slip!;
    expect(callSlip.kind, KitchenSlipKind.course);
    final bowl = lineOfItem(called.order, teigtaschen.id);
    await orders().cancel(
      tisch5GaengeId,
      lineId: bowl.id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: orderStaff,
      kitchenOn: true,
    );
    final outcome = await kitchen().printSlip(callSlip.id);
    expect(outcome?.ok, isTrue);
    final t = rendered.single;
    expect(t.kind, KitchenTicketKind.call);
    expect(t.note, de.course(2));
    expect(t.banner, de.call);
    expect([for (final l in t.lines) l.quantity], [2]);
  });

  test('Zettel der Bar steht in der Sprache der Bar, der der Küche in der '
      'Küchensprache', () async {
    await configure(barLanguage: AppLanguage.en);
    final seq = await place();
    await kitchen().printEvent(tisch5GaengeId, seq);
    final bar = rendered.firstWhere(
      (t) => t.title == kitchenTextsFor(AppLanguage.en).station('bar'),
    );
    expect(bar.language, AppLanguage.en);
    final kitchenTicket = rendered.firstWhere(
      (t) => t.title == de.station(kitchenStation),
    );
    expect(kitchenTicket.language, AppLanguage.de);
    expect(rendered, hasLength(2));
  });

  test('Station bar inzwischen entfernt: printSlip ihres Zettels druckt '
      'nichts und endet wie heute bei "Aus" (notSetUp, failed)', () async {
    await configure();
    final seq = await place();
    await configure(bar: false);
    final slip = await slipOf(tisch5GaengeId, seq, 'bar');
    final outcome = await kitchen().printSlip(slip.id);
    expect(outcome?.problem, PrintProblem.notSetUp);
    expect(barT().sent, isEmpty);
    expect(rendered, isEmpty);
    // Wie bei "Aus" der Küche: der Zettel steht als nicht gedruckt da und
    // druckt nie von selbst.
    expect(await stateOf(slip), KitchenSlipState.failed);
  });

  test('reprintRound: Kopie an Bar und Küche; Küche aus: nur Bar', () async {
    await configure();
    await place();
    final both = await kitchen().reprintRound(tisch5GaengeId, 1);
    expect(both?.ok, isTrue);
    expect(rendered.map((t) => t.kind).toSet(), {KitchenTicketKind.copy});
    expect(titles().toSet(), {de.station(kitchenStation), de.station('bar')});
    expect(kitchenT().sent, hasLength(1));
    expect(barT().sent, hasLength(1));

    rendered.clear();
    await configure(kitchen: KitchenMode.off);
    final onlyBar = await kitchen().reprintRound(tisch5GaengeId, 1);
    expect(onlyBar?.ok, isTrue);
    expect(titles(), [de.station('bar')]);
    expect(kitchenT().sent, hasLength(1));
    expect(barT().sent, hasLength(2));
  });

  test('printStationSample(bar) druckt am Drucker der Bar mit Titel "BAR"; '
      'printSample() ist wie in 1.13.0', () async {
    await configure();
    final service = container.read(kitchenServiceProvider);
    final bar = await service.printStationSample('bar');
    expect(bar.ok, isTrue);
    expect(barT().sent, hasLength(1));
    expect(kitchenT().sent, isEmpty);
    expect(rendered.single.title, 'BAR');
    expect(rendered.single.kind, KitchenTicketKind.sample);

    rendered.clear();
    final kitchenSample = await service.printSample();
    expect(kitchenSample.ok, isTrue);
    expect(kitchenT().sent, hasLength(1));
    expect(barT().sent, hasLength(1));
    expect(rendered.single.title, de.station(kitchenStation));
  });

  test('Storno einer Zeile der Bar: Zettel STORNO am Drucker der Bar, nichts '
      'an der Küche', () async {
    await configure();
    await place();
    final order = (await orders().find(tisch5GaengeId))!;
    final cancelled = await orders().cancel(
      tisch5GaengeId,
      lineId: lineOfItem(order, cola.id).id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: orderStaff,
      kitchenOn: true,
    );
    final slip = cancelled.slip!;
    expect(slip.station, 'bar');
    expect(slip.kind, KitchenSlipKind.cancel);
    final result = await kitchen().printEvent(tisch5GaengeId, slip.eventSeq);
    expect(result.keys, ['bar']);
    expect(result['bar']!.ok, isTrue);
    expect(barT().sent, hasLength(1));
    expect(kitchenT().sent, isEmpty);
    expect(rendered.single.kind, KitchenTicketKind.voided);
    expect(rendered.single.title, de.station('bar'));
    expect([for (final l in rendered.single.lines) l.name], ['Cola 0,33 l']);
  });

  test('Tischwechsel mit Bar und Küche: je ein Zettel an jedem Drucker, in '
      'der Sprache der Station', () async {
    await configure(barLanguage: AppLanguage.en);
    await place();
    final moved = await orders().moveToTable(
      tisch5GaengeId,
      8,
      staff: orderStaff,
      kitchenOn: true,
    );
    final seq = moved.slip!.eventSeq;
    final result = await kitchen().printEvent(tisch5GaengeId, seq);
    expect(result.keys.toSet(), {kitchenStation, 'bar'});
    expect(kitchenT().sent, hasLength(1));
    expect(barT().sent, hasLength(1));
    expect(rendered, hasLength(2));
    final en = kitchenTextsFor(AppLanguage.en);
    final bar = rendered.firstWhere((t) => t.title == en.station('bar'));
    final kit = rendered.firstWhere(
      (t) => t.title == de.station(kitchenStation),
    );
    expect(bar.kind, KitchenTicketKind.moved);
    expect(bar.language, AppLanguage.en);
    expect(bar.note, en.movedTo(en.table(5), en.table(8)));
    expect(kit.language, AppLanguage.de);
    expect(kit.note, de.movedTo(de.table(5), de.table(8)));
  });
}
