import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/orders/order_kitchen.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

final MonoImage _tinyImage = MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));

/// Zählender Drucker-Ersatz: schreibt mit, kann hängen oder scheitern.
class _Transport implements PrinterTransport {
  final sent = <Uint8List>[];
  bool hang = false;
  bool broken = false;
  final release = Completer<void>();

  @override
  void startCall(Duration limit) {}

  @override
  void abandon() {}

  @override
  Future<int?> status(List<int> request) async => null;

  @override
  Future<void> send(Uint8List bytes) async {
    if (hang) await release.future;
    if (broken) throw StateError('Drucker aus');
    sent.add(bytes);
  }
}

void main() {
  late TestShop shop;
  late ProviderContainer container;
  late List<KitchenTicket> rendered;
  late _Transport transport;

  ProviderContainer open() {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        transportFactoryProvider.overrideWithValue((settings) => transport),
        kitchenImageRendererProvider.overrideWithValue((
          ticket, {
          required widthDots,
        }) async {
          rendered.add(ticket);
          return _tinyImage;
        }),
      ],
    );
    c.listen(kitchenPrinterProvider, (_, _) {});
    return c;
  }

  Future<void> configureOn(ProviderContainer c, KitchenMode mode) async {
    final repo = c.read(settingsRepositoryProvider);
    await repo.save(
      (await repo.current()).copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.168.0.50',
        cashDrawerEnabled: false,
        kitchenMode: mode,
        kitchenPrinterKind: PrinterKind.network,
        kitchenPrinterAddress: '192.168.0.60',
      ),
    );
    for (var i = 0; i < 100; i++) {
      final s = c.read(settingsStreamProvider).value;
      if (s?.kitchenMode == mode && c.read(kitchenPrinterProvider) != null ||
          mode == KitchenMode.off && s?.kitchenMode == mode) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Einstellungen kamen nicht an');
  }

  Future<void> configure(KitchenMode mode) => configureOn(container, mode);

  setUp(() async {
    shop = await TestShop.open();
    rendered = [];
    transport = _Transport();
    container = open();
    await configure(KitchenMode.kitchenPrinter);
  });
  tearDown(() async {
    container.dispose();
    await shop.close();
  });

  /// Tisch 5, Runde 1 und 2; der Zettel der Runde 2 wartet.
  Future<KitchenSlip> roundTwoSlip() async {
    final orders = container.read(orderRepositoryProvider);
    await orders.placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(huhnBowl, options: [xxl, nudeln]),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    final second = await orders.placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r2',
      lines: const Cart.empty().add(teigtaschen),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    return second.slip!;
  }

  Future<KitchenSlipState> stateOf(String id) async =>
      (await container.read(kitchenSlipRepositoryProvider).find(id))!.state;

  test('printSlip: druckt einmal, Zustand printed', () async {
    final slip = await roundTwoSlip();
    final kitchen = container.read(orderKitchenProvider);
    final outcome = await kitchen.printSlip(slip.id);
    expect(outcome?.ok, isTrue);
    expect(await stateOf(slip.id), KitchenSlipState.printed);
    expect(transport.sent, hasLength(1));
    expect(rendered.single.orderName, 'Tisch 5');
    expect(rendered.single.number, isNull);
    expect([for (final l in rendered.single.lines) l.name], ['Teigtaschen']);
    expect(kitchen.isPrinting(slip.id), isFalse);
    // Noch einmal: nichts mehr zu drucken.
    expect(await kitchen.printSlip(slip.id), isNull);
    expect(transport.sent, hasLength(1));
  });

  test('unbekannter Zettel: null, nichts gedruckt', () async {
    final kitchen = container.read(orderKitchenProvider);
    expect(await kitchen.printSlip('gibt-es-nicht'), isNull);
    expect(transport.sent, isEmpty);
  });

  test('Drucker nicht erreichbar: Zustand failed; noch einmal printSlip: '
      'druckt, printed', () async {
    final slip = await roundTwoSlip();
    final kitchen = container.read(orderKitchenProvider);
    transport.broken = true;
    final first = await kitchen.printSlip(slip.id);
    expect(first, isNotNull);
    expect(first!.ok, isFalse);
    expect(await stateOf(slip.id), KitchenSlipState.failed);
    expect(kitchen.isPrinting(slip.id), isFalse);

    transport.broken = false;
    final again = await kitchen.printSlip(slip.id);
    expect(again?.ok, isTrue);
    expect(await stateOf(slip.id), KitchenSlipState.printed);
    expect(transport.sent, hasLength(1));
  });

  test('Küche inzwischen aus: failed mit notSetUp, nichts gedruckt', () async {
    final slip = await roundTwoSlip();
    await configure(KitchenMode.off);
    final outcome = await container
        .read(orderKitchenProvider)
        .printSlip(slip.id);
    expect(outcome?.problem, PrintProblem.notSetUp);
    expect(await stateOf(slip.id), KitchenSlipState.failed);
    expect(transport.sent, isEmpty);
  });

  test('zwei Aufrufe zugleich: ein Druck', () async {
    final slip = await roundTwoSlip();
    final kitchen = container.read(orderKitchenProvider);
    transport.hang = true;
    final a = kitchen.printSlip(slip.id);
    final b = kitchen.printSlip(slip.id);
    expect(kitchen.isPrinting(slip.id), isTrue);
    expect(container.read(printingSlipsProvider), {slip.id});
    final results = Future.wait([a, b]);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    transport.release.complete();
    final r = await results;
    expect(r.where((o) => o == null), hasLength(1));
    expect(r.where((o) => o?.ok ?? false), hasLength(1));
    expect(transport.sent, hasLength(1));
    expect(kitchen.isPrinting(slip.id), isFalse);
    expect(await stateOf(slip.id), KitchenSlipState.printed);
  });

  test('pending nach "Neustart": nichts druckt von selbst; hide setzt hidden; '
      'ein verborgener Zettel druckt nicht', () async {
    final slip = await roundTwoSlip();
    container.dispose();
    container = open();
    await configure(KitchenMode.kitchenPrinter);
    final kitchen = container.read(orderKitchenProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(transport.sent, isEmpty);
    expect(kitchen.isPrinting(slip.id), isFalse);
    expect(await stateOf(slip.id), KitchenSlipState.pending);

    await kitchen.hide(slip.id);
    expect(await stateOf(slip.id), KitchenSlipState.hidden);
    expect(await kitchen.printSlip(slip.id), isNull);
    expect(transport.sent, isEmpty);
    expect(await stateOf(slip.id), KitchenSlipState.hidden);
  });

  test('hide lässt einen gedruckten Zettel gedruckt', () async {
    final slip = await roundTwoSlip();
    final kitchen = container.read(orderKitchenProvider);
    await kitchen.printSlip(slip.id);
    await kitchen.hide(slip.id);
    expect(await stateOf(slip.id), KitchenSlipState.printed);
  });

  test('reprintRound druckt KOPIE und ändert keinen Zustand', () async {
    final slip = await roundTwoSlip();
    final kitchen = container.read(orderKitchenProvider);
    final slipsBefore = await container
        .read(kitchenSlipRepositoryProvider)
        .forOrder(tisch5Id);
    final eventsBefore = await container
        .read(orderRepositoryProvider)
        .events(tisch5Id);

    final outcome = await kitchen.reprintRound(tisch5Id, 2);
    expect(outcome?.ok, isTrue);
    expect(transport.sent, hasLength(1));
    expect(rendered.single.kind, KitchenTicketKind.copy);
    expect(rendered.single.banner, 'KOPIE');
    expect(rendered.single.orderName, 'Tisch 5');
    expect(await stateOf(slip.id), KitchenSlipState.pending);
    final slipsAfter = await container
        .read(kitchenSlipRepositoryProvider)
        .forOrder(tisch5Id);
    expect(slipsAfter.length, slipsBefore.length);
    expect(
      [for (final s in slipsAfter) s.state],
      [for (final s in slipsBefore) s.state],
    );
    expect(
      (await container.read(orderRepositoryProvider).events(tisch5Id)).length,
      eventsBefore.length,
    );
    // Unbekannte Runde: nichts.
    expect(await kitchen.reprintRound(tisch5Id, 9), isNull);
    expect(await kitchen.reprintRound('gibt-es-nicht', 1), isNull);
    expect(transport.sent, hasLength(1));
  });

  test('Storno-Zettel: alles Offene stornieren druckt einen Zettel mit allen '
      'Zeilen für die Küche', () async {
    await roundTwoSlip();
    final orders = container.read(orderRepositoryProvider);
    final cancelled = await orders.cancelAllOpen(
      tisch5Id,
      reason: CancelReason.guestDeclined,
      staff: orderStaff,
      kitchenOn: true,
    );
    final kitchen = container.read(orderKitchenProvider);
    final outcome = await kitchen.printSlip(cancelled.slip!.id);
    expect(outcome?.ok, isTrue);
    final t = rendered.single;
    expect(t.kind, KitchenTicketKind.voided);
    expect(t.banner, 'STORNO');
    expect(t.orderName, 'Tisch 5');
    expect([for (final l in t.lines) l.name], ['Huhn Bowl', 'Teigtaschen']);
  });

  test(
    'Storno einzeln: der nächste Storno kommt auf seinen eigenen Zettel',
    () async {
      final slip = await roundTwoSlip();
      final orders = container.read(orderRepositoryProvider);
      final order = (await orders.find(tisch5Id))!;
      final first = await orders.cancel(
        tisch5Id,
        lineId: lineOfItem(order, teigtaschen.id).id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: orderStaff,
        kitchenOn: true,
      );
      final second = await orders.cancel(
        tisch5Id,
        lineId: lineOfItem(order, huhnBowl.id).id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: orderStaff,
        kitchenOn: true,
      );
      final kitchen = container.read(orderKitchenProvider);
      await kitchen.printSlip(first.slip!.id);
      await kitchen.printSlip(second.slip!.id);
      expect([for (final l in rendered[0].lines) l.name], ['Teigtaschen']);
      expect([for (final l in rendered[1].lines) l.name], ['Huhn Bowl']);
      expect(await stateOf(slip.id), KitchenSlipState.pending);
    },
  );

  test('Tischwechsel-Zettel: "Tisch 5 ist jetzt Tisch 8"', () async {
    await roundTwoSlip();
    final orders = container.read(orderRepositoryProvider);
    final moved = await orders.moveToTable(
      tisch5Id,
      8,
      staff: orderStaff,
      kitchenOn: true,
    );
    final outcome = await container
        .read(orderKitchenProvider)
        .printSlip(moved.slip!.id);
    expect(outcome?.ok, isTrue);
    final t = rendered.single;
    expect(t.kind, KitchenTicketKind.moved);
    expect(t.note, 'Tisch 5 ist jetzt Tisch 8');
    expect(t.orderName, 'Tisch 8');
  });

  test('Einzel-Storno mit Zettel, danach einer ohne Zettel (Küche aus): auf '
      'dem ersten Zettel steht nur das erste Stück', () async {
    await roundTwoSlip();
    final orders = container.read(orderRepositoryProvider);
    final order = (await orders.find(tisch5Id))!;
    final first = await orders.cancel(
      tisch5Id,
      lineId: lineOfItem(order, teigtaschen.id).id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: orderStaff,
      kitchenOn: true,
    );
    final second = await orders.cancel(
      tisch5Id,
      lineId: lineOfItem(order, huhnBowl.id).id,
      quantity: 1,
      reason: CancelReason.wrongEntry,
      staff: orderStaff,
      kitchenOn: false,
    );
    expect(second.slip, isNull);
    await container.read(orderKitchenProvider).printSlip(first.slip!.id);
    expect([for (final l in rendered.single.lines) l.name], ['Teigtaschen']);
  });

  test('Alles Offene stornieren mit drei Zeilen, eine ohne Küche: der Zettel '
      'trägt genau die zwei Küchen-Zeilen', () async {
    final orders = container.read(orderRepositoryProvider);
    await orders.placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(cola).add(teigtaschen).add(huhnBowl),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    final r = await orders.cancelAllOpen(
      tisch5Id,
      reason: CancelReason.notPaid,
      staff: orderStaff,
      kitchenOn: true,
    );
    await container.read(orderKitchenProvider).printSlip(r.slip!.id);
    expect([for (final l in rendered.single.lines) l.name]..sort(), [
      'Huhn Bowl',
      'Teigtaschen',
    ]);
  });

  /// Nach dem Bestellen: die Kategorie der Teigtaschen ist "ohne Küche", und
  /// der Artikel heißt anders ([deleted]: ist weg).
  Future<void> changeMenu({required bool deleted}) async {
    final repo = container.read(settingsRepositoryProvider);
    await repo.save(
      (await repo.current()).copyWith(
        kitchenSkipCategories: {teigtaschen.categoryId, huhnBowl.categoryId},
      ),
    );
    if (deleted) {
      await shop.db.customStatement(
        "DELETE FROM items WHERE id IN ('${teigtaschen.id}', '${huhnBowl.id}')",
      );
    } else {
      await shop.db.customStatement(
        "UPDATE items SET name = 'Umbenannt' "
        "WHERE id IN ('${teigtaschen.id}', '${huhnBowl.id}')",
      );
    }
  }

  for (final deleted in [false, true]) {
    final what = deleted ? 'Artikel gelöscht' : 'Artikel umbenannt';
    test('Storno-Zettel nach "ohne Küche" und $what: kommt mit Name aus der '
        'Bestellung', () async {
      await roundTwoSlip();
      final orders = container.read(orderRepositoryProvider);
      final order = (await orders.find(tisch5Id))!;
      final cancel = await orders.cancel(
        tisch5Id,
        lineId: lineOfItem(order, teigtaschen.id).id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: orderStaff,
        kitchenOn: true,
      );
      await changeMenu(deleted: deleted);
      final outcome = await container
          .read(orderKitchenProvider)
          .printSlip(cancel.slip!.id);
      expect(outcome?.ok, isTrue);
      expect(transport.sent, hasLength(1));
      final t = rendered.single;
      expect(t.kind, KitchenTicketKind.voided);
      expect(
        [for (final l in t.lines) (l.quantity, l.name)],
        [(1, 'Teigtaschen')],
      );
    });

    test('Rundenzettel (pending) nach "ohne Küche" und $what: kommt mit Name '
        'und Optionen aus der Bestellung', () async {
      final slip = await roundTwoSlip();
      final orders = container.read(orderRepositoryProvider);
      // Runde 1 hat die Bowl mit Optionen; ihren Zettel gibt es auch.
      final first =
          (await container
                  .read(kitchenSlipRepositoryProvider)
                  .forOrder(tisch5Id))
              .first;
      await changeMenu(deleted: deleted);
      final kitchen = container.read(orderKitchenProvider);
      await kitchen.printSlip(first.id);
      await kitchen.printSlip(slip.id);
      expect(rendered, hasLength(2));
      final bowl = rendered[0].lines.single;
      expect(bowl.name, 'Huhn Bowl');
      expect(bowl.options, ['XXL', 'Nudeln']);
      expect(rendered[1].lines.single.name, 'Teigtaschen');
      expect(await orders.find(tisch5Id), isNotNull);
    });
  }
}
