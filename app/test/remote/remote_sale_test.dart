// Stufe 4b-2a, Task 6: Runner und SaleService zusammen, so verdrahtet wie an
// der echten Kassa (commandRunnerProvider). Review Focus 5: Die Verbindung
// reißt gleich nach dem Buchen bei "Digital, Druck auf Wunsch"; nach 20
// Sekunden druckt die Kassa den Bon. Alles in gestellter Zeit.

import 'package:drift/drift.dart' show Variable;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app_sync_providers.dart' show hasServerProvider;
import 'package:kassa/core/app_language.dart' show ReceiptMode, RegisterKind;
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:kassa/remote/remote_providers.dart';

import '../support/fake_devices.dart';
import '../support/orders.dart';
import '../support/sales.dart';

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

/// Eine gekoppelte Kassa ("Restaurant", Bondrucker, Lade an) mit dem Runner
/// aus [commandRunnerProvider].
class _Register {
  _Register(this.async, this.shop);

  final FakeAsync async;
  final TestShop shop;
  final printer = FakePrinter();
  late final ProviderContainer c;
  late final CommandRunner runner;

  /// Der letzte Auftrag aus [pay].
  PayCash? lastPay;

  static _Register open(FakeAsync async, {required ReceiptMode mode}) {
    final r = _Register(async, _await(async, TestShop.open()));
    r.c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(r.shop.db),
        clockProvider.overrideWithValue(r.shop.clock),
        receiptRepositoryProvider.overrideWithValue(r.shop.receipts),
        receiptPrinterProvider.overrideWithValue(r.printer),
        hasServerProvider.overrideWithValue(true),
      ],
    );
    final settings = r.c.read(settingsRepositoryProvider);
    _await(
      async,
      settings.current().then(
        (s) => settings.save(
          s.copyWith(
            registerKind: RegisterKind.restaurant,
            tableAccess: TableAccess.all,
            receiptMode: mode,
            printerKind: PrinterKind.network,
            printerAddress: '192.0.2.50',
            cashDrawerEnabled: true,
          ),
        ),
      ),
    );
    _await(
      async,
      r.c
          .read(syncStateRepositoryProvider)
          .saveRegister(
            registerId: 'kassa-1',
            registerName: 'Kassa 1',
            businessId: 'betrieb-1',
          ),
    );
    r.c.listen(commandRunnerProvider, (_, _) {});
    r.runner = r.c.read(commandRunnerProvider);
    return r;
  }

  RemoteAnswer run(String id, RemoteCommand c) => _await(
    async,
    runner.run(id, c, handheldId: 'h1', staff: shop.anna),
  );

  /// Tisch 1, alles bar, vom Handgerät h1 als Bon [receiptId].
  RemoteAnswer pay(String receiptId) {
    final o = _await(
      async,
      tableOrder(
        c.read(orderRepositoryProvider),
        number: 1,
        staff: shop.anna,
      ),
    );
    final command = lastPay = PayCash(
      orderId: o.id,
      units: [
        for (final l in o.openLines)
          PayUnit(lineId: l.id, quantity: l.openQuantity),
      ],
      givenCents: 5000,
      expectDueCents: o.openCents,
      receiptId: receiptId,
    );
    return run('zahlung-1', command);
  }

  List<String> deliveries() => _await(
    async,
    shop.db
        .customSelect('SELECT kind FROM receipt_deliveries ORDER BY kind')
        .get()
        .then((rows) => [for (final r in rows) r.read<String>('kind')]),
  );

  void close() {
    c.dispose();
    _await(async, shop.close());
  }
}

void main() {
  test('Verbindung weg gleich nach dem Buchen bei "Digital, Druck auf '
      'Wunsch": nach 20 s ist der Bon gedruckt (Review Focus 5)', () {
    fakeAsync((async) {
      final k = _Register.open(async, mode: ReceiptMode.digitalOnRequest);
      final a = k.pay('bon-1');
      expect(a.ok, isTrue, reason: '$a');
      expect(a.data['mode'], 'digitalOnRequest');
      expect(a.data['printing'], isFalse);
      expect(a.data['printer'], isTrue);
      async.flushMicrotasks();
      // Das Handgerät hört nichts mehr: weder "Code gezeigt" noch "Bon
      // drucken" kommt an.
      expect(k.printer.log, isEmpty);
      async.elapse(remoteReceiptWatch - _ms);
      expect(k.printer.log, isEmpty);
      async.elapse(_ms);
      async.flushMicrotasks();
      expect(k.printer.log, ['print:bon-1']);
      expect(k.deliveries(), ['printed']);
      async.elapse(const Duration(minutes: 1));
      expect(k.printer.log, ['print:bon-1']);
      expect(k.printer.drawerOpened, 0);
      k.close();
    });
  });

  test('verdrahtet: "Code gezeigt" hält "digital" fest, die Wache druckt '
      'nicht; receiptReady liest die Liste "noch zu senden"', () {
    fakeAsync((async) {
      final k = _Register.open(async, mode: ReceiptMode.digitalOnRequest);
      expect(k.pay('bon-1').ok, isTrue);
      async.flushMicrotasks();
      const ask = ReceiptReady(receiptId: 'bon-1');
      expect(k.run('frage-1', ask), const RemoteAnswer.ok({'ready': false}));
      _await(
        async,
        k.shop.db.customUpdate(
          "DELETE FROM outbox WHERE kind = 'receipt' AND ref = ?",
          variables: [Variable.withString('bon-1')],
        ),
      );
      expect(k.run('frage-1', ask), const RemoteAnswer.ok({'ready': true}));

      async.elapse(const Duration(seconds: 4));
      expect(
        k.run('code-1', const ReceiptShown(receiptId: 'bon-1')),
        const RemoteAnswer.ok(),
      );
      async.flushMicrotasks();
      expect(k.deliveries(), ['digital']);
      async.elapse(remoteReceiptWatch * 2);
      expect(k.printer.log, isEmpty);
      k.close();
    });
  });

  test('verdrahtet: "Bon drucken" druckt an der Kassa ohne Lade; die Wache '
      'druckt keinen zweiten', () {
    fakeAsync((async) {
      final k = _Register.open(async, mode: ReceiptMode.digitalOnRequest);
      expect(k.pay('bon-1').ok, isTrue);
      async.elapse(const Duration(seconds: 6));
      expect(
        k.run('druck-1', const PrintReceipt(receiptId: 'bon-1')),
        const RemoteAnswer.ok(),
      );
      async.flushMicrotasks();
      expect(k.printer.log, ['print:bon-1']);
      async.elapse(remoteReceiptWatch * 2);
      expect(k.printer.log, ['print:bon-1']);
      expect(k.deliveries(), ['printed']);
      k.close();
    });
  });

  test('verdrahtet, "Immer drucken": der Bon druckt gleich, ohne Lade; derselbe '
      'Auftrag noch einmal druckt nicht noch einmal', () {
    fakeAsync((async) {
      final k = _Register.open(async, mode: ReceiptMode.alwaysPrint);
      final a = k.pay('bon-1');
      expect(a.data['mode'], 'alwaysPrint');
      expect(a.data['printing'], isTrue);
      async.flushMicrotasks();
      expect(k.printer.log, ['print:bon-1']);
      final o = _await(async, k.c.read(orderRepositoryProvider).find(
        'bestellung-tisch-1',
      ));
      expect(o!.state, OrderState.closed);
      // Dieselbe Nummer: die gemerkte Antwort, kein zweiter Druck.
      expect(k.run('zahlung-1', k.lastPay!), a);
      async.flushMicrotasks();
      async.elapse(remoteReceiptWatch * 2);
      expect(k.printer.log, ['print:bon-1']);
      expect(k.printer.drawerOpened, 0);
      k.close();
    });
  });
}
