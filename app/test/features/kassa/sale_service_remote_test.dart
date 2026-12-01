// Stufe 4b-2a, Task 6: der Beleg zu einem Bon vom Handgerät (Spec 5.3
// "Beleg", "Ohne Bondrucker", 5.1 "Bezahlt"). Die Kassa druckt ohne Lade,
// schickt den Bon bei einem digitalen Wert sofort zum Server und wacht bei
// "Digital, Druck auf Wunsch" 20 Sekunden lang; was sie für ihren eigenen
// Verkauf hält, bleibt unberührt. Alles in gestellter Zeit.

import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app_sync_providers.dart'
    show hasServerProvider, syncServiceProvider;
import 'package:kassa/core/app_language.dart' show ReceiptMode;
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/sync/sync_service.dart';

import '../../support/fake_devices.dart';
import '../../support/orders.dart';
import '../../support/sales.dart';

const _ms = Duration(milliseconds: 1);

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

/// Der Abgleich, der nur zählt, wie oft "sofort senden" kam.
class _FakeSync implements SyncService {
  int pushes = 0;

  @override
  void pushNow() => pushes++;

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

/// Eine Kassa im Speicher mit Drucker-Double, gestellter Uhr und Abgleich.
class _Rig {
  _Rig(this.async, this.shop);

  final FakeAsync async;
  final TestShop shop;
  final printer = FakePrinter();
  final sync = _FakeSync();
  late final ProviderContainer c;
  late final SaleService service;
  var _tables = 0;

  static _Rig open(
    FakeAsync async, {
    required ReceiptMode mode,
    bool paired = true,
    PrinterKind printer = PrinterKind.network,
    bool drawer = true,
  }) {
    final rig = _Rig(async, _await(async, TestShop.open()));
    rig.c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(rig.shop.db),
        clockProvider.overrideWithValue(rig.shop.clock),
        receiptRepositoryProvider.overrideWithValue(rig.shop.receipts),
        receiptPrinterProvider.overrideWithValue(rig.printer),
        hasServerProvider.overrideWithValue(true),
        syncServiceProvider.overrideWithValue(rig.sync),
      ],
    );
    // Der Abgleich läuft (wie an der gekoppelten Kassa).
    rig.c.read(syncServiceProvider);
    rig.configure(mode: mode, printer: printer, drawer: drawer);
    if (paired) {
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
    }
    rig.service = rig.c.read(saleServiceProvider);
    return rig;
  }

  void configure({
    required ReceiptMode mode,
    PrinterKind printer = PrinterKind.network,
    bool drawer = true,
  }) {
    final repo = c.read(settingsRepositoryProvider);
    _await(
      async,
      repo.current().then(
        (s) => repo.save(
          s.copyWith(
            receiptMode: mode,
            printerKind: printer,
            printerAddress: '192.0.2.50',
            cashDrawerEnabled: drawer,
          ),
        ),
      ),
    );
  }

  /// Ein Bon vom Handgerät: eine neue Bestellung, alles bar.
  Receipt remoteReceipt(String id) {
    _tables++;
    final o = _await(
      async,
      tableOrder(
        c.read(orderRepositoryProvider),
        number: _tables,
        staff: shop.anna,
      ),
    );
    final r = _await(
      async,
      shop.receipts.finalizeCashSale(
        saleId: id,
        cart: billOf(o),
        givenCents: 5000,
        staff: shop.anna,
      ),
    );
    expect(r.publicToken, isNotNull);
    expect(r.orderId, isNotNull);
    return r;
  }

  ({ReceiptMode mode, bool printing, bool printer}) plan(Receipt r) =>
      _await(async, service.remoteReceiptPlan(r));

  List<Map<String, Object?>> deliveries() => _await(
    async,
    shop.db
        .customSelect(
          'SELECT receipt_id, kind FROM receipt_deliveries '
          'ORDER BY receipt_id, kind',
        )
        .get()
        .then((rows) => [for (final r in rows) r.data]),
  );

  void close() {
    c.dispose();
    _await(async, shop.close());
  }
}

void main() {
  test('"Immer drucken": outputRemoteSale druckt den Bon einmal, ohne '
      'Lade-Befehl; plan: printing true', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      final r = rig.remoteReceipt('h1');
      expect(
        rig.plan(r),
        (mode: ReceiptMode.alwaysPrint, printing: true, printer: true),
      );
      // Der Plan liest nur.
      expect(rig.printer.log, isEmpty);

      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();
      expect(rig.printer.log, ['print:h1']);
      expect(rig.deliveries(), [
        {'receipt_id': 'h1', 'kind': 'printed'},
      ]);
      // Bei "Immer drucken" geht der Bon nicht sofort zum Server.
      expect(rig.sync.pushes, 0);
      async.elapse(const Duration(minutes: 1));
      expect(rig.printer.log, ['print:h1']);
      expect(rig.printer.drawerOpened, 0);
      rig.close();
    });
  });

  test('"Drucken und digital": Druck ohne Lade, der Bon geht sofort zum '
      'Server; plan: printing true', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.printAndDigital);
      final r = rig.remoteReceipt('h1');
      expect(
        rig.plan(r),
        (mode: ReceiptMode.printAndDigital, printing: true, printer: true),
      );
      expect(rig.sync.pushes, 0);

      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();
      expect(rig.printer.log, ['print:h1']);
      expect(rig.sync.pushes, 1);
      async.elapse(const Duration(minutes: 1));
      expect(rig.printer.log, ['print:h1']);
      expect(rig.printer.drawerOpened, 0);
      rig.close();
    });
  });

  test('"Digital, Druck auf Wunsch": kein Druck; nach remoteShown ist '
      '"digital" festgehalten und nach 20 s druckt nichts', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.digitalOnRequest);
      final r = rig.remoteReceipt('h1');
      expect(
        rig.plan(r),
        (mode: ReceiptMode.digitalOnRequest, printing: false, printer: true),
      );

      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();
      expect(rig.printer.log, isEmpty);
      expect(rig.sync.pushes, 1);

      async.elapse(const Duration(seconds: 3));
      _await(async, rig.service.remoteShown('h1'));
      expect(rig.deliveries(), [
        {'receipt_id': 'h1', 'kind': 'digital'},
      ]);
      async.elapse(remoteReceiptWatch * 2);
      expect(rig.printer.log, isEmpty);
      rig.close();
    });
  });

  test('"Digital, Druck auf Wunsch", 20 s ohne Zeichen: ein Druck, ohne '
      'Lade', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.digitalOnRequest);
      final r = rig.remoteReceipt('h1');
      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();

      // Die Uhr der Kassa (3 s) läuft für diesen Bon nicht.
      async.elapse(receiptFallbackDelay * 2);
      expect(rig.printer.log, isEmpty);
      async.elapse(remoteReceiptWatch - receiptFallbackDelay * 2 - _ms);
      expect(rig.printer.log, isEmpty);
      async.elapse(_ms);
      async.flushMicrotasks();
      expect(rig.printer.log, ['print:h1']);
      expect(rig.deliveries(), [
        {'receipt_id': 'h1', 'kind': 'printed'},
      ]);
      async.elapse(const Duration(minutes: 1));
      expect(rig.printer.log, ['print:h1']);
      expect(rig.printer.drawerOpened, 0);
      rig.close();
    });
  });

  test('"Digital, Druck auf Wunsch", printRemote nach 5 s: ein Druck; nach '
      '20 s kein zweiter', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.digitalOnRequest);
      final r = rig.remoteReceipt('h1');
      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 5));
      expect(rig.printer.log, isEmpty);
      final outcome = _await(async, rig.service.printRemote(r));
      expect(outcome.ok, isTrue);
      expect(rig.printer.log, ['print:h1']);
      async.elapse(remoteReceiptWatch * 2);
      expect(rig.printer.log, ['print:h1']);
      expect(rig.printer.drawerOpened, 0);
      rig.close();
    });
  });

  test('printRemote, während der Druck des Bons noch läuft: dessen '
      'Ergebnis, kein zweiter Druck; danach druckt es wieder', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      final r = rig.remoteReceipt('h1');
      final hold = rig.printer.hold = Completer<void>();
      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();
      expect(rig.printer.log, ['print:h1']);

      PrintOutcome? second;
      rig.service.printRemote(r).then((o) => second = o);
      async.flushMicrotasks();
      expect(rig.printer.log, ['print:h1']);
      expect(second, isNull);
      rig.printer.next = const PrintOutcome.failed(PrintProblem.paperOut);
      rig.printer.hold = null;
      hold.complete();
      async.flushMicrotasks();
      expect(second?.problem, PrintProblem.paperOut);

      rig.printer.next = const PrintOutcome.ok();
      expect(_await(async, rig.service.printRemote(r)).ok, isTrue);
      expect(rig.printer.log, ['print:h1', 'print:h1']);
      rig.close();
    });
  });

  test('nicht gekoppelt: gilt als "Immer drucken"', () {
    fakeAsync((async) {
      final rig = _Rig.open(
        async,
        mode: ReceiptMode.digitalOnRequest,
        paired: false,
      );
      final r = rig.remoteReceipt('h1');
      expect(
        rig.plan(r),
        (mode: ReceiptMode.alwaysPrint, printing: true, printer: true),
      );
      rig.service.outputRemoteSale(r);
      async.flushMicrotasks();
      expect(rig.printer.log, ['print:h1']);
      expect(rig.sync.pushes, 0);
      // Keine Wache.
      async.elapse(remoteReceiptWatch * 2);
      expect(rig.printer.log, ['print:h1']);
      expect(rig.printer.drawerOpened, 0);
      rig.close();
    });
  });

  test('ohne Bondrucker: plan printer false; nichts druckt; nichts wirft', () {
    fakeAsync((async) {
      final rig = _Rig.open(
        async,
        mode: ReceiptMode.alwaysPrint,
        printer: PrinterKind.none,
      );
      var n = 0;
      for (final mode in ReceiptMode.values) {
        rig.configure(mode: mode, printer: PrinterKind.none);
        final r = rig.remoteReceipt('h${++n}');
        expect(rig.plan(r), (mode: mode, printing: false, printer: false));
        rig.service.outputRemoteSale(r);
        async.flushMicrotasks();
        expect(
          _await(async, rig.service.printRemote(r)).problem,
          PrintProblem.notSetUp,
        );
        _await(async, rig.service.remoteShown(r.id));
      }
      // Eine Wache ohne Zeichen und ohne Drucker: auch nichts.
      rig.configure(mode: ReceiptMode.digitalOnRequest, printer: PrinterKind.none);
      rig.service.outputRemoteSale(rig.remoteReceipt('h-still'));
      async.elapse(remoteReceiptWatch * 2);
      expect(rig.printer.log, isEmpty);
      rig.close();
    });
  });

  test('outputRemoteSale zweimal für denselben Bon: ein Druck', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      final a = rig.remoteReceipt('h1');
      rig.service.outputRemoteSale(a);
      rig.service.outputRemoteSale(a);
      async.flushMicrotasks();
      rig.service.outputRemoteSale(a);
      async.elapse(remoteReceiptWatch * 2);
      expect(rig.printer.log, ['print:h1']);

      // Bei "Digital, Druck auf Wunsch": eine Wache, ein Druck.
      rig.configure(mode: ReceiptMode.digitalOnRequest);
      final b = rig.remoteReceipt('h2');
      rig.service.outputRemoteSale(b);
      async.elapse(const Duration(seconds: 10));
      rig.service.outputRemoteSale(b);
      async.elapse(remoteReceiptWatch * 2);
      expect(rig.printer.log, ['print:h1', 'print:h2']);
      expect(rig.sync.pushes, 1);
      rig.close();
    });
  });

  test('die Lade ist eingeschaltet: bei keinem Wert von "Kundenbon" geht ein '
      'Lade-Befehl hinaus', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.alwaysPrint);
      var n = 0;
      for (final mode in ReceiptMode.values) {
        rig.configure(mode: mode, drawer: true);
        // Mit der Wache (ohne Zeichen) und mit "Bon drucken".
        final quiet = rig.remoteReceipt('h${++n}');
        rig.service.outputRemoteSale(quiet);
        final asked = rig.remoteReceipt('h${++n}');
        rig.service.outputRemoteSale(asked);
        async.flushMicrotasks();
        expect(_await(async, rig.service.printRemote(asked)).ok, isTrue);
        async.elapse(remoteReceiptWatch * 2);
      }
      expect(rig.printer.printed, isNotEmpty);
      expect(rig.printer.drawerOpened, 0);
      expect(rig.printer.log.where((e) => e.contains('drawer')), isEmpty);
      rig.close();
    });
  });

  test('die Kassa zeigt gerade "Verkauf fertig" für ihren eigenen Bon mit '
      'laufender Uhr: ein Bon vom Handgerät dazwischen ändert nichts daran '
      '("Nochmal drucken" holt die Lade nach, die Uhr druckt ihren Bon nach '
      '3 s genau einmal)', () {
    fakeAsync((async) {
      final rig = _Rig.open(async, mode: ReceiptMode.digitalOnRequest);
      // Der eigene Verkauf: die Lade allein geht nicht auf.
      rig.printer.next = const PrintOutcome.failed(PrintProblem.unreachable);
      final own = _await(
        async,
        rig.service.completeCash(
          saleId: 's1',
          cart: cart,
          givenCents: 2000,
          staff: rig.shop.anna,
        ),
      );
      async.flushMicrotasks();
      expect(own.receiptMode, ReceiptMode.digitalOnRequest);
      expect(rig.printer.log, ['drawer']);
      rig.printer.next = const PrintOutcome.ok();
      final fallbacks = <ReceiptFallback>[];
      own.fallback.listen(fallbacks.add);

      // Dazwischen ein Bon vom Handgerät: ausgegeben, gedruckt, gezeigt.
      async.elapse(const Duration(seconds: 1));
      final remote = rig.remoteReceipt('h1');
      rig.service.outputRemoteSale(remote);
      async.flushMicrotasks();
      expect(_await(async, rig.service.printRemote(remote)).ok, isTrue);
      _await(async, rig.service.remoteShown('h1'));
      expect(rig.printer.log, ['drawer', 'print:h1']);

      // Die Uhr der Kassa druckt ihren Bon nach 3 s genau einmal, mit der
      // Lade, die noch fehlt; sie kommt wieder nicht an.
      rig.printer.kickGoesOut = false;
      async.elapse(const Duration(seconds: 2) - _ms);
      expect(rig.printer.log, ['drawer', 'print:h1']);
      async.elapse(_ms);
      async.flushMicrotasks();
      expect(rig.printer.log, ['drawer', 'print:h1', 'print+drawer:s1']);
      expect(fallbacks, [ReceiptFallback.printed]);
      expect(_await(async, own.print).ok, isTrue);
      rig.printer.kickGoesOut = null;

      // "Nochmal drucken" holt die Lade nach, ohne zweiten Bon.
      expect(_await(async, rig.service.printAgain(own.receipt)).ok, isTrue);
      expect(rig.printer.log, [
        'drawer',
        'print:h1',
        'print+drawer:s1',
        'drawer',
      ]);
      async.elapse(remoteReceiptWatch * 2);
      expect(rig.printer.printed, ['h1', 's1']);
      expect(rig.deliveries(), [
        {'receipt_id': 'h1', 'kind': 'digital'},
        {'receipt_id': 'h1', 'kind': 'printed'},
        {'receipt_id': 's1', 'kind': 'printed'},
      ]);
      rig.close();
    });
  });
}
