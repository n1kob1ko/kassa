// Stufe 4b-2a, Fixwelle (Spec 5.3, 11.10 Punkte 46 und 47): Ein Bon vom
// Handgerät ohne Beleg bleibt nicht still. Die Kassa weiß aus ihrer
// Datenbank, welche Bons Handgeräte kassiert haben (gemerkte Antwort `ok`
// auf `payCash`) und für welche weder "gedruckt" noch "digital" festgehalten
// ist; dazu, welche sie gerade selbst erteilt (Wache oder Druck läuft). Nach
// einem Neustart druckt sie nie von selbst. Alles in gestellter Zeit.

import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app_sync_providers.dart'
    show hasServerProvider, syncServiceProvider;
import 'package:kassa/core/app_language.dart' show ReceiptMode;
import 'package:kassa/data/delivery_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/handheld_receipt_gaps.dart';
import 'package:kassa/sync/sync_service.dart';

import '../../support/fake_devices.dart';
import '../../support/orders.dart';
import '../../support/sales.dart';

/// Wartet in gedachter Zeit auf [f], ohne die Zeit weiterzudrehen.
T _await<T>(FakeAsync async, Future<T> f) {
  late T value;
  Object? error;
  var done = false;
  f.then(
    (v) {
      value = v;
      done = true;
    },
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  async.flushMicrotasks();
  if (!done) fail('Nicht fertig, ohne dass die Zeit weiterläuft.');
  if (error != null) throw error!;
  return value;
}

class _FakeSync implements SyncService {
  @override
  void pushNow() {}

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

/// Eine Kassa im Speicher; [restart] baut die App neu auf derselben
/// Datenbank (die Wache und alles im Speicher ist weg).
class _Rig {
  _Rig(this.async, this.shop);

  final FakeAsync async;
  final TestShop shop;
  final printer = FakePrinter();
  late ProviderContainer c;
  late SaleService service;
  var _tables = 0;

  static _Rig open(
    FakeAsync async, {
    required ReceiptMode mode,
    PrinterKind printer = PrinterKind.network,
  }) {
    final rig = _Rig(async, _await(async, TestShop.open()));
    rig._build();
    final repo = rig.c.read(settingsRepositoryProvider);
    _await(
      async,
      repo.current().then(
        (s) => repo.save(
          s.copyWith(
            receiptMode: mode,
            printerKind: printer,
            printerAddress: '192.0.2.50',
            cashDrawerEnabled: true,
          ),
        ),
      ),
    );
    _await(
      async,
      rig.c
          .read(syncStateRepositoryProvider)
          .saveRegister(
            registerId: 'kassa-1',
            registerName: 'Kassa 1',
            businessId: 'betrieb-1',
          ),
    );
    return rig;
  }

  void _build() {
    c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        receiptRepositoryProvider.overrideWithValue(shop.receipts),
        receiptPrinterProvider.overrideWithValue(printer),
        hasServerProvider.overrideWithValue(true),
        syncServiceProvider.overrideWithValue(_FakeSync()),
      ],
    );
    c.read(syncServiceProvider);
    service = c.read(saleServiceProvider);
  }

  /// Die App startet neu: neuer Container, dieselbe Datenbank.
  void restart() {
    c.dispose();
    async.flushMicrotasks();
    _build();
  }

  /// Ein Bon, den das Handgerät `h1` bar kassiert hat: Bon und gemerkte
  /// Antwort `ok` auf `payCash` (wie CommandRunner sie schreibt).
  Receipt handheldReceipt(String id, {String command = 'zahlung'}) {
    final r = ownReceipt(id);
    _await(
      async,
      c
          .read(handheldRepositoryProvider)
          .saveAnswer(
            commandId: '$command-$id',
            handheldId: 'h1',
            staffId: shop.anna.id,
            kind: PayCash.wireKind,
            answerJson: jsonEncode(
              RemoteAnswer.ok({
                'receiptId': r.id,
                'number': r.number,
                'totalCents': r.totalCents,
              }).toJson(),
            ),
          ),
    );
    return r;
  }

  /// Ein Bon an einem neuen Tisch, ohne gemerkte Antwort (wie an der Kassa
  /// selbst kassiert).
  Receipt ownReceipt(String id) {
    _tables++;
    final o = _await(
      async,
      tableOrder(
        c.read(orderRepositoryProvider),
        number: _tables,
        staff: shop.anna,
      ),
    );
    return _await(
      async,
      shop.receipts.finalizeCashSale(
        saleId: id,
        cart: billOf(o),
        givenCents: 5000,
        staff: shop.anna,
      ),
    );
  }

  List<String> gaps() => [
    for (final g in _await(async, handheldReceiptGaps(shop.db))) g.receiptId,
  ];

  Set<String> busy() => c.read(remoteReceiptsBusyProvider);

  void close() {
    c.dispose();
    _await(async, shop.close());
  }
}

void main() {
  test('ohne Handgerät: keine Lücke, auch nicht für einen Bon der Kassa ohne '
      'Beleg', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      rig.ownReceipt('kassa-1');
      expect(rig.gaps(), isEmpty);
      expect(rig.busy(), isEmpty);
      rig.close();
    });
  });

  test('"Immer drucken", der Druck scheitert: der Bon steht als Lücke mit '
      'Nummer und Tisch; "Drucken" (printRemote) nimmt sie weg', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      final r = rig.handheldReceipt('h-1');
      rig.printer.next = const PrintOutcome.failed(PrintProblem.paperOut);
      final hold = rig.printer.hold = Completer<void>();
      rig.service.outputRemoteSale(r);
      // Während der Druck läuft, erteilt die Kassa den Beleg selbst.
      expect(rig.busy(), {'h-1'});
      async.flushMicrotasks();
      expect(rig.printer.printed, ['h-1']);
      expect(rig.busy(), {'h-1'});
      rig.printer.hold = null;
      hold.complete();
      async.flushMicrotasks();
      expect(rig.busy(), isEmpty);
      final gaps = _await(async, handheldReceiptGaps(rig.shop.db));
      expect(gaps, hasLength(1));
      expect(gaps.single.receiptId, 'h-1');
      expect(gaps.single.number, r.number);
      expect(gaps.single.orderKind, OrderKind.table);
      expect(gaps.single.orderNumber, 1);

      rig.printer.next = const PrintOutcome.ok();
      final outcome = _await(async, rig.service.printRemote(r));
      expect(outcome.ok, isTrue);
      expect(rig.printer.printed, ['h-1', 'h-1']);
      expect(rig.gaps(), isEmpty);
      expect(rig.busy(), isEmpty);
      rig.close();
    });
  });

  test('"Digital, Druck auf Wunsch": während der Wache keine Lücke (busy); '
      'Neustart in den 20 Sekunden: Lücke, und die Kassa druckt nie von '
      'selbst', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.digitalOnRequest);
      final r = rig.handheldReceipt('h-1');
      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();
      expect(rig.busy(), {'h-1'});
      expect(rig.gaps(), ['h-1']);
      async.elapse(const Duration(seconds: 5));
      expect(rig.busy(), {'h-1'});

      rig.restart();
      expect(rig.busy(), isEmpty);
      expect(rig.gaps(), ['h-1']);
      async.elapse(const Duration(minutes: 2));
      expect(rig.printer.printed, isEmpty);
      expect(rig.gaps(), ['h-1']);

      // "Code gezeigt" kommt noch (das Handgerät hatte ihn): erledigt.
      _await(async, rig.service.remoteShown('h-1'));
      expect(rig.gaps(), isEmpty);
      rig.close();
    });
  });

  test('"Digital, Druck auf Wunsch": die Wache druckt, der Druck scheitert: '
      'Lücke; gelingt er, keine', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.digitalOnRequest);
      final a = rig.handheldReceipt('h-1');
      final b = rig.handheldReceipt('h-2');
      rig.printer.next = const PrintOutcome.failed(PrintProblem.unreachable);
      rig.service.outputRemoteSale(a);
      async.elapse(const Duration(seconds: 21));
      expect(rig.printer.printed, ['h-1']);
      expect(rig.busy(), isEmpty);
      expect(rig.gaps(), ['h-1', 'h-2']);

      rig.printer.next = const PrintOutcome.ok();
      rig.service.outputRemoteSale(b);
      async.elapse(const Duration(seconds: 21));
      expect(rig.printer.printed, ['h-1', 'h-2']);
      expect(rig.gaps(), ['h-1']);
      rig.close();
    });
  });

  test('ein Bon aus "Bons" nachgedruckt oder digital festgehalten zählt; eine '
      'Absage auf payCash ist keine Lücke', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      rig.handheldReceipt('h-1');
      rig.handheldReceipt('h-2');
      _await(
        async,
        rig.c
            .read(handheldRepositoryProvider)
            .saveAnswer(
              commandId: 'zahlung-abgesagt',
              handheldId: 'h1',
              staffId: rig.shop.anna.id,
              kind: PayCash.wireKind,
              answerJson: jsonEncode(
                const RemoteAnswer.refused(Refusal.changed, {
                  'dueCents': 100,
                }).toJson(),
              ),
            ),
      );
      // Eine unlesbare Antwort stört die anderen nicht.
      _await(
        async,
        rig.c
            .read(handheldRepositoryProvider)
            .saveAnswer(
              commandId: 'zahlung-kaputt',
              handheldId: 'h1',
              staffId: rig.shop.anna.id,
              kind: PayCash.wireKind,
              answerJson: 'kein json',
            ),
      );
      expect(rig.gaps(), ['h-1', 'h-2']);
      final deliveries = rig.c.read(deliveryRepositoryProvider);
      _await(
        async,
        deliveries.record(
          'h-1',
          DeliveryKind.printed,
          at: rig.shop.clock.now(),
        ),
      );
      _await(
        async,
        deliveries.record(
          'h-2',
          DeliveryKind.digital,
          at: rig.shop.clock.now(),
        ),
      );
      expect(rig.gaps(), isEmpty);
      rig.close();
    });
  });

  test('der Strom liefert neu, sobald ein Beleg festgehalten ist', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      rig.handheldReceipt('h-1');
      final seen = <List<String>>[];
      final sub = watchHandheldReceiptGaps(
        rig.shop.db,
      ).listen((g) => seen.add([for (final x in g) x.receiptId]));
      async.elapse(const Duration(milliseconds: 10));
      expect(seen.last, ['h-1']);
      _await(
        async,
        rig.c
            .read(deliveryRepositoryProvider)
            .record('h-1', DeliveryKind.printed, at: rig.shop.clock.now()),
      );
      async.elapse(const Duration(milliseconds: 10));
      expect(seen.last, isEmpty);
      unawaited(sub.cancel());
      async.elapse(const Duration(milliseconds: 10));
      rig.close();
    });
  });

  test('"Bon drucken" von selbst (unlessDelivered): hat die Wache den Bon '
      'schon gedruckt, druckt die Kassa keinen zweiten; ohne Beleg druckt sie',
      () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.digitalOnRequest);
      final a = rig.handheldReceipt('h-1');
      rig.service.outputRemoteSale(a);
      async.elapse(const Duration(seconds: 21));
      expect(rig.printer.printed, ['h-1']);
      final again = _await(
        async,
        rig.service.printRemote(a, unlessDelivered: true),
      );
      expect(again.ok, isTrue);
      expect(rig.printer.printed, ['h-1']);
      // Ein ausdrückliches "Bon drucken" druckt weiter.
      _await(async, rig.service.printRemote(a));
      expect(rig.printer.printed, ['h-1', 'h-1']);

      final b = rig.handheldReceipt('h-2');
      rig.service.outputRemoteSale(b);
      async.flushMicrotasks();
      _await(async, rig.service.printRemote(b, unlessDelivered: true));
      expect(rig.printer.printed, ['h-1', 'h-1', 'h-2']);
      // Die Wache ist damit beendet: kein zweiter Zettel nach 20 s.
      async.elapse(const Duration(seconds: 30));
      expect(rig.printer.printed, ['h-1', 'h-1', 'h-2']);
      expect(rig.gaps(), isEmpty);
      rig.close();
    });
  });
}
