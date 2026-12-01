// Stufe 4b-2a, Task 8: Das Handgerät kassiert bar, ohne Bildschirm (Spec
// 5.2). Jede Zahlung steht in handheld_payments, bevor sie hinausgeht; sie
// wird genau einmal gesendet; im Zweifel fragt das Handgerät nach und schickt
// sie nie von selbst noch einmal. Die Kassa ist die echte HandheldHub mit
// einem Runner, der bar kassiert (test/remote/handheld_rig.dart); das
// Handgerät hat seine eigene Datenbank im Speicher. Die Leitung braucht
// echte, kurze Zeit; das Alter einer Frage kommt aus einer gestellten Uhr,
// der Takt des Nachfragens aus fakeAsync.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show ReceiptMode;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/remote/secure_link.dart';

import '../support/orders.dart';
import 'handheld_rig.dart';

typedef _Units = List<({String lineId, int quantity})>;

/// Alles Offene von [order].
_Units _all(Order order) => [
  for (final l in order.openLines) (lineId: l.id, quantity: l.openQuantity),
];

/// Ein Speicher, dessen Festhalten scheitert.
class _FailingStore extends HandheldPaymentRepository {
  _FailingStore(super.db);

  @override
  Future<void> insert(HandheldPaymentRecord record) async =>
      throw StateError('Platte voll');
}

/// Ein Speicher nur im Speicher (für fakeAsync).
class _MemoryStore extends HandheldPaymentRepository {
  _MemoryStore(super.db);

  final rows = <String, HandheldPaymentRecord>{};

  @override
  Future<List<HandheldPaymentRecord>> all() async => [...rows.values];

  @override
  Future<void> insert(HandheldPaymentRecord record) async {
    if (rows.containsKey(record.receiptId)) throw StateError('doppelt');
    rows[record.receiptId] = record;
  }

  @override
  Future<void> setState(
    String receiptId,
    HandheldPaymentState state, {
    Map<String, dynamic>? answer,
  }) async {
    final r = rows[receiptId];
    if (r == null) return;
    rows[receiptId] = HandheldPaymentRecord(
      receiptId: r.receiptId,
      commandId: r.commandId,
      orderId: r.orderId,
      orderKind: r.orderKind,
      orderNumber: r.orderNumber,
      units: r.units,
      dueCents: r.dueCents,
      givenCents: r.givenCents,
      staffId: r.staffId,
      sentAt: r.sentAt,
      state: state,
      answer: answer,
    );
  }

  @override
  Future<void> remove(String receiptId) async => rows.remove(receiptId);
}

/// Wie [_MemoryStore]; ist [gate] gesetzt, wartet `insert` (nach dem
/// Schreiben) darauf.
class _GatedStore extends _MemoryStore {
  _GatedStore(super.db);

  Completer<void>? gate;

  @override
  Future<void> insert(HandheldPaymentRecord record) async {
    await super.insert(record);
    final g = gate;
    if (g != null) await g.future;
  }
}

/// Ein Client, der online ist, dessen send nie antwortet und dessen ask der
/// Test vorgibt.
class _StubClient extends HandheldClient {
  _StubClient()
    : _state = ValueNotifier(const ClientState(phase: LinkPhase.online)),
      super(
        dial: (_) => Completer<FrameChannel>().future,
        identities: MemoryIdentityStore(),
        finder: _NoFinder(),
        appVersion: rigApp,
        onAddress: (_) async {},
      );

  final ValueNotifier<ClientState> _state;
  final sent = <String>[];
  final asks = <String>[];

  /// Die Antwort auf ask; null heißt keine Antwort.
  ({bool known, RemoteAnswer? answer})? reply;

  @override
  ValueListenable<ClientState> get state => _state;

  @override
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command) async {
    sent.add(commandId);
    return null;
  }

  @override
  Future<({bool known, RemoteAnswer? answer})?> ask(String commandId) async {
    asks.add(commandId);
    return reply;
  }
}

class _NoFinder implements RegisterFinder {
  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async => null;
}

void main() {
  late HandheldRig rig;
  late KassaDatabase handheldDb;
  late HandheldPaymentRepository store;
  late DateTime clockNow;
  DateTime now() => clockNow;

  setUp(() async {
    rig = await openPayingRig();
    // Die Kassa sagt, wie der Beleg entsteht (wie remote_providers.dart).
    rig.r.plan = (_) async => {
      'mode': ReceiptMode.alwaysPrint.name,
      'printing': true,
      'printer': true,
    };
    handheldDb = KassaDatabase(NativeDatabase.memory());
    store = HandheldPaymentRepository(handheldDb);
    clockNow = DateTime(2026, 12, 1, 11);
  });
  tearDown(() async {
    await handheldDb.close();
    await rig.close();
  });

  HandheldPayments make(HandheldClient client, {HandheldPaymentRepository? s}) {
    final p = HandheldPayments(
      client: client,
      store: s ?? store,
      now: now,
      askEvery: rigAskAgain,
    );
    addTearDown(p.dispose);
    return p;
  }

  /// Ein Handgerät online, Anna angemeldet, die Zahlungen geladen.
  Future<(CountingClient, HandheldPayments)> ready({
    HandheldPaymentRepository? s,
    Duration? silence,
  }) async {
    final (_, ids) = await rig.pair();
    final client = await rig.countingOnline(ids, silence: silence);
    addTearDown(client.stop);
    expect(await client.login('1111'), isA<LoginOk>());
    final payments = make(client, s: s);
    await payments.tryLoad();
    return (client, payments);
  }

  /// Tisch [number] an der Kassa (Cola, Teigtaschen, Anna), wie das
  /// Handgerät ihn im Stand sieht.
  Future<Order> tableAt(HandheldClient c, int number) async {
    final o = await tableOrder(rig.r.orders, number: number, staff: rig.r.anna);
    await until(
      () => c.state.value.mirror!.orders.any((m) => m.id == o.id),
      what: 'Tisch $number im Stand',
    );
    return c.state.value.mirror!.orders.firstWhere((m) => m.id == o.id);
  }

  Future<PayOutcome> pay(
    HandheldPayments p,
    Order order, {
    int? due,
    int extra = 160,
  }) => p.payCash(
    order: order,
    units: _all(order),
    dueCents: due ?? order.openCents,
    givenCents: order.openCents + extra,
    staffId: rig.r.anna.id,
  );

  /// Ein Eintrag, wie ein früheres "Bar abschließen" ihn hinterließ.
  HandheldPaymentRecord record(
    String receiptId, {
    required String commandId,
    required DateTime sentAt,
    String orderId = 'bestellung-alt',
  }) => HandheldPaymentRecord(
    receiptId: receiptId,
    commandId: commandId,
    orderId: orderId,
    orderKind: OrderKind.table,
    orderNumber: 9,
    units: const [(lineId: 'zeile-1', quantity: 1)],
    dueCents: 1840,
    givenCents: 2000,
    staffId: rig.r.anna.id,
    sentAt: sentAt,
    state: HandheldPaymentState.sent,
  );

  test('payCash, die Kassa antwortet: PayDone mit Nummer, Rückgeld, Angaben '
      'zum Beleg; ein Eintrag paid; an der Kassa ein Bon', () async {
    final (client, payments) = await ready();
    final order = await tableAt(client, 3);
    final due = order.openCents;

    final out = await pay(payments, order);
    expect(out, isA<PayDone>());
    final p = (out as PayDone).payment;
    final bon = (await rig.r.shop.receipts.find(p.receiptId))!;
    expect(p.state, HandheldPaymentState.paid);
    expect(p.orderId, order.id);
    expect((p.orderKind, p.orderNumber), (OrderKind.table, 3));
    expect(p.staffId, rig.r.anna.id);
    expect(p.number, bon.number);
    expect(p.dueCents, due);
    expect(p.givenCents, due + 160);
    expect(p.changeCents, 160);
    expect(bon.cashPayment!.changeCents, 160);
    expect(p.publicToken, bon.publicToken);
    expect(p.mode, ReceiptMode.alwaysPrint);
    expect((p.printing, p.printer, p.orderOpen), (true, true, false));
    expect(p.sentAt, clockNow);

    expect(payments.inDoubt(order.id), isFalse);
    expect(payments.open.value.map((e) => (e.receiptId, e.state)), [
      (p.receiptId, HandheldPaymentState.paid),
    ]);
    final rows = await store.all();
    expect(rows.single.receiptId, p.receiptId);
    expect(rows.single.state, HandheldPaymentState.paid);
    expect(rows.single.answer!['changeCents'], 160);
    expect(await rig.receiptCount(), 1);
    expect(client.paySends(p.receiptId), 1);
  });

  test('Absage changed: PayRefused, kein Eintrag, an der Kassa kein Bon', () async {
    final (client, payments) = await ready();
    final order = await tableAt(client, 3);

    final out = await pay(payments, order, due: order.openCents + 10);
    expect(out, isA<PayRefused>());
    out as PayRefused;
    expect(out.refusal, Refusal.changed);
    expect(out.data, {'dueCents': order.openCents});
    expect(payments.open.value, isEmpty);
    expect(payments.inDoubt(order.id), isFalse);
    expect(await store.all(), isEmpty);
    expect(await rig.receiptCount(), 0);
    expect(client.pays, hasLength(1));
  });

  test('die Antwort geht verloren: PayNoAnswer, Eintrag sent, inDoubt wahr; '
      'die Verbindung kommt wieder: resolved meldet paid mit dem Rückgeld; an '
      'der Kassa genau ein Bon', () async {
    final (client, payments) = await ready();
    final order = await tableAt(client, 3);
    final heard = <HandheldPayment>[];
    final sub = payments.resolved.listen(heard.add);
    addTearDown(sub.cancel);

    rig.muteRegister();
    final out = await pay(payments, order);
    expect(out, isA<PayNoAnswer>());
    final p = (out as PayNoAnswer).payment;
    expect(p.state, HandheldPaymentState.sent);
    expect(payments.inDoubt(order.id), isTrue);
    expect((await store.all()).single.state, HandheldPaymentState.sent);
    expect(payments.open.value.single.state, HandheldPaymentState.sent);

    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);
    await until(() => heard.isNotEmpty, what: 'die Zahlung geklärt');
    expect(heard.single.receiptId, p.receiptId);
    expect(heard.single.state, HandheldPaymentState.paid);
    expect(heard.single.changeCents, 160);
    expect(heard.single.number, isNotNull);
    expect(payments.inDoubt(order.id), isFalse);
    expect(payments.open.value.single.state, HandheldPaymentState.paid);
    expect((await store.all()).single.state, HandheldPaymentState.paid);
    expect(await rig.receiptCount(), 1);
    expect(client.paySends(p.receiptId), 1);
    expect(client.pays, hasLength(1));
  });

  test('der Auftrag geht verloren: nach dem Klären notPaid; an der Kassa kein '
      'Bon; ein neues payCash bucht einmal', () async {
    final (client, payments) = await ready();
    final order = await tableAt(client, 3);
    final heard = <HandheldPayment>[];
    final sub = payments.resolved.listen(heard.add);
    addTearDown(sub.cancel);

    rig.muteHandheld();
    final out = await pay(payments, order);
    expect(out, isA<PayNoAnswer>());
    final lost = (out as PayNoAnswer).payment;

    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);
    await until(() => heard.isNotEmpty, what: 'die Zahlung geklärt');
    expect(heard.single.receiptId, lost.receiptId);
    expect(heard.single.state, HandheldPaymentState.notPaid);
    expect(payments.inDoubt(order.id), isFalse);
    expect(await rig.receiptCount(), 0);

    final again = await pay(payments, order);
    expect(again, isA<PayDone>());
    final paid = (again as PayDone).payment;
    expect(paid.receiptId, isNot(lost.receiptId));
    expect(await rig.receiptCount(), 1);
    expect(client.paySends(lost.receiptId), 1);
    expect(client.paySends(paid.receiptId), 1);
    expect(
      {for (final r in await store.all()) r.receiptId: r.state},
      {
        lost.receiptId: HandheldPaymentState.notPaid,
        paid.receiptId: HandheldPaymentState.paid,
      },
    );
  });

  test('bekannt und abgelehnt: die Absage geht verloren, nach dem Klären '
      'notPaid; an der Kassa kein Bon', () async {
    final (client, payments) = await ready();
    final order = await tableAt(client, 3);
    final heard = <HandheldPayment>[];
    final sub = payments.resolved.listen(heard.add);
    addTearDown(sub.cancel);

    rig.muteRegister();
    final out = await pay(payments, order, due: order.openCents + 10);
    expect(out, isA<PayNoAnswer>());

    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);
    await until(() => heard.isNotEmpty, what: 'die Zahlung geklärt');
    expect(heard.single.state, HandheldPaymentState.notPaid);
    expect(await rig.receiptCount(), 0);
    expect(client.pays, hasLength(1));
  });

  test('im Zweifel: ein zweites payCash für dieselbe Bestellung ist '
      'PayBlocked und sendet nichts; eine andere Bestellung geht', () async {
    // Eine lange Stille: Das Handgerät bleibt online, während die Kassa
    // schweigt.
    final (client, payments) = await ready(
      silence: const Duration(seconds: 10),
    );
    final three = await tableAt(client, 3);
    final four = await tableAt(client, 4);
    final heard = <HandheldPayment>[];
    final sub = payments.resolved.listen(heard.add);
    addTearDown(sub.cancel);

    rig.muteRegister();
    final first = await pay(payments, three);
    expect(first, isA<PayNoAnswer>());
    expect(payments.inDoubt(three.id), isTrue);
    expect(client.state.value.phase, LinkPhase.online);

    expect(await pay(payments, three), isA<PayBlocked>());
    expect(client.pays, hasLength(1));
    expect(payments.open.value, hasLength(1));

    // Tisch 4 geht hinaus (die Antwort fehlt auch hier: die Kassa schweigt).
    expect(payments.inDoubt(four.id), isFalse);
    final other = await pay(payments, four);
    expect(other, isA<PayNoAnswer>());
    expect(client.pays.map((p) => p.orderId), [three.id, four.id]);
    await until(() => rig.r.remoteSales.length == 2, what: 'zwei Bons');

    // Neue Leitung: beide klären sich als bezahlt.
    rig.links.last.$1.cut();
    await until(() => heard.length == 2, what: 'beide geklärt');
    expect(heard.map((h) => h.state), everyElement(HandheldPaymentState.paid));
    expect(await rig.receiptCount(), 2);
    expect(client.pays, hasLength(2));
  });

  test('Neustart im Zweifel: ein neues HandheldPayments mit demselben '
      'Speicher lädt die Zahlung, fragt nach und meldet paid', () async {
    final (client, before) = await ready();
    final order = await tableAt(client, 3);
    rig.muteRegister();
    final out = await pay(before, order);
    expect(out, isA<PayNoAnswer>());
    final p = (out as PayNoAnswer).payment;
    // Die App wird beendet, bevor die Antwort kommt.
    before.dispose();

    final after = make(client);
    await after.tryLoad();
    expect(after.inDoubt(order.id), isTrue);
    expect(after.open.value.single.receiptId, p.receiptId);
    expect(after.open.value.single.state, HandheldPaymentState.sent);
    expect(after.open.value.single.givenCents, order.openCents + 160);

    final heard = <HandheldPayment>[];
    final sub = after.resolved.listen(heard.add);
    addTearDown(sub.cancel);
    await until(() => heard.isNotEmpty, what: 'die Zahlung geklärt');
    expect(heard.single.state, HandheldPaymentState.paid);
    expect(heard.single.changeCents, 160);
    expect(after.open.value.single.changeCents, 160);
    expect(after.inDoubt(order.id), isFalse);
    expect(await rig.receiptCount(), 1);
    expect(client.paySends(p.receiptId), 1);
    expect(client.pays, hasLength(1));
  });

  test('über die ganze Zeit zählt das Gerüst für jede Zahlung genau ein send', () async {
    final (client, first) = await ready();
    final t1 = await tableAt(client, 1);
    final t2 = await tableAt(client, 2);
    final t3 = await tableAt(client, 3);
    final t4 = await tableAt(client, 4);

    // Gebucht; abgelehnt.
    expect(await pay(first, t1), isA<PayDone>());
    expect(await pay(first, t2, due: t2.openCents + 1), isA<PayRefused>());
    // Die Antwort geht verloren.
    rig.muteRegister();
    expect(await pay(first, t3), isA<PayNoAnswer>());
    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);
    // Der Auftrag geht verloren, und die App wird beendet.
    rig.muteHandheld();
    expect(await pay(first, t4), isA<PayNoAnswer>());
    first.dispose();
    await untilPhase(client, LinkPhase.offline);
    await untilPhase(client, LinkPhase.online);

    // Nach dem Neustart: geklärt, dann einige Takte des Nachfragens.
    final after = make(client);
    final heard = <HandheldPayment>[];
    final sub = after.resolved.listen(heard.add);
    addTearDown(sub.cancel);
    await after.tryLoad();
    await until(
      () => !after.inDoubt(t3.id) && !after.inDoubt(t4.id),
      what: 'alles geklärt',
    );
    await settle(rigAskAgain.inMilliseconds * 3);
    expect(await pay(after, t4), isA<PayDone>());
    await settle(rigAskAgain.inMilliseconds * 3);

    // Fünf Zahlungen, fünf Kennungen, fünf Nummern, je genau ein send.
    final pays = client.pays;
    expect(pays, hasLength(5));
    expect(pays.map((p) => p.receiptId).toSet(), hasLength(5));
    expect(client.sends.map((s) => s.$1).toSet(), hasLength(5));
    for (final p in pays) {
      expect(client.paySends(p.receiptId), 1, reason: p.receiptId);
    }
    expect(rig.runner.runs.toSet(), hasLength(rig.runner.runs.length));
    expect(await rig.receiptCount(), 3);
    expect(
      after.open.value.map((p) => (p.orderId, p.state)),
      unorderedEquals([
        (t1.id, HandheldPaymentState.paid),
        (t3.id, HandheldPaymentState.paid),
        (t4.id, HandheldPaymentState.notPaid),
        (t4.id, HandheldPaymentState.paid),
      ]),
    );
  });

  test('die Kassa kennt den Auftrag nicht: jünger als 6 Stunden notPaid; älter '
      'check; Uhr zurückgestellt (negatives Alter) check', () async {
    await store.insert(
      record(
        'bon-jung',
        commandId: 'auftrag-jung',
        sentAt: clockNow.subtract(const Duration(hours: 5, minutes: 59)),
      ),
    );
    await store.insert(
      record(
        'bon-alt',
        commandId: 'auftrag-alt',
        sentAt: clockNow.subtract(const Duration(hours: 6, minutes: 1)),
      ),
    );
    await store.insert(
      record(
        'bon-zukunft',
        commandId: 'auftrag-zukunft',
        sentAt: clockNow.add(const Duration(minutes: 1)),
      ),
    );
    final (client, payments) = await ready();
    final heard = <HandheldPayment>[];
    final sub = payments.resolved.listen(heard.add);
    addTearDown(sub.cancel);
    await until(() => heard.length == 3, what: 'drei geklärt');
    expect({for (final h in heard) h.receiptId: h.state}, {
      'bon-jung': HandheldPaymentState.notPaid,
      'bon-alt': HandheldPaymentState.check,
      'bon-zukunft': HandheldPaymentState.check,
    });
    expect({for (final r in await store.all()) r.receiptId: r.state}, {
      'bon-jung': HandheldPaymentState.notPaid,
      'bon-alt': HandheldPaymentState.check,
      'bon-zukunft': HandheldPaymentState.check,
    });
    expect(payments.inDoubt('bestellung-alt'), isFalse);
    expect(client.sends, isEmpty);
  });

  test('das Festhalten scheitert: PayBlocked, nichts gesendet', () async {
    final (client, payments) = await ready(s: _FailingStore(handheldDb));
    final order = await tableAt(client, 3);
    final runs = rig.runner.runs.length;

    expect(await pay(payments, order), isA<PayBlocked>());
    expect(client.sends, isEmpty);
    expect(rig.runner.runs, hasLength(runs));
    expect(payments.open.value, isEmpty);
    expect(payments.inDoubt(order.id), isFalse);
    expect(await rig.receiptCount(), 0);
  });

  test('acknowledge entfernt den Eintrag; ein sent-Eintrag lässt sich nicht '
      'bestätigen', () async {
    final (client, payments) = await ready();
    final order = await tableAt(client, 3);
    // Ohne Verbindung bleibt "bon-offen" sent.
    rig.blackout();
    await untilPhase(client, LinkPhase.offline);
    await store.insert(
      record('bon-offen', commandId: 'auftrag-offen', sentAt: clockNow),
    );
    final waiting = make(client);
    await waiting.tryLoad();
    expect(waiting.open.value.single.state, HandheldPaymentState.sent);
    await waiting.acknowledge('bon-offen');
    expect(waiting.open.value.single.receiptId, 'bon-offen');
    expect(waiting.open.value.single.state, HandheldPaymentState.sent);
    expect((await store.all()).single.receiptId, 'bon-offen');

    // Wieder online: "bon-offen" klärt sich (notPaid), dann ein Bon.
    final heard = <HandheldPayment>[];
    final sub = waiting.resolved.listen(heard.add);
    addTearDown(sub.cancel);
    rig.reachable = true;
    await untilPhase(client, LinkPhase.online);
    await until(() => heard.isNotEmpty, what: 'geklärt');
    expect(heard.single.state, HandheldPaymentState.notPaid);
    await until(
      () => client.state.value.staff != null,
      what: 'wieder angemeldet',
    );
    final done = await pay(waiting, order);
    final id = (done as PayDone).payment.receiptId;
    expect(waiting.open.value, hasLength(2));

    await waiting.acknowledge(id);
    expect(waiting.open.value.single.receiptId, 'bon-offen');
    await waiting.acknowledge('bon-offen');
    expect(waiting.open.value, isEmpty);
    expect(await store.all(), isEmpty);
    // Noch einmal: nichts geschieht.
    await waiting.acknowledge(id);
    expect(waiting.open.value, isEmpty);
    // Der erste Dienst hielt nie etwas.
    expect(payments.open.value, isEmpty);
  });

  test('resolved puffert bis zum ersten Zuhörer', () {
    fakeAsync((async) {
      final client = _StubClient()..reply = (known: false, answer: null);
      final memory = _MemoryStore(handheldDb);
      unawaited(
        memory.insert(
          record('bon-1', commandId: 'auftrag-ohne-antwort', sentAt: clockNow),
        ),
      );
      final payments = HandheldPayments(
        client: client,
        store: memory,
        now: now,
      );
      unawaited(payments.tryLoad());
      async.flushMicrotasks();
      // Geklärt, bevor jemand zuhört.
      expect(client.asks, ['auftrag-ohne-antwort']);
      expect(payments.open.value.single.state, HandheldPaymentState.notPaid);

      final first = <HandheldPayment>[];
      final sub = payments.resolved.listen(first.add);
      async.flushMicrotasks();
      expect(first.map((h) => (h.receiptId, h.state)), [
        ('bon-1', HandheldPaymentState.notPaid),
      ]);
      unawaited(sub.cancel());

      final second = <HandheldPayment>[];
      final again = payments.resolved.listen(second.add);
      async.flushMicrotasks();
      expect(second, isEmpty);
      unawaited(again.cancel());
      payments.dispose();
      async.flushMicrotasks();
    });
  });

  test('ohne Verbindung: PayBlocked, nichts festgehalten', () async {
    final (_, ids) = await rig.pair();
    final online = await rig.countingOnline(ids);
    addTearDown(online.stop);
    expect(await online.login('1111'), isA<LoginOk>());
    final order = await tableAt(online, 3);

    // Noch nicht geladen: PayBlocked, obwohl die Verbindung steht.
    final unloaded = make(online);
    expect(await pay(unloaded, order), isA<PayBlocked>());

    rig.blackout();
    await untilPhase(online, LinkPhase.offline);
    final payments = make(online);
    await payments.tryLoad();
    expect(await pay(payments, order), isA<PayBlocked>());
    expect(online.sends, isEmpty);
    expect(await store.all(), isEmpty);
    expect(payments.open.value, isEmpty);
    expect(payments.inDoubt(order.id), isFalse);
  });

  test('Takt: gleich nachfragen, dann alle askEvery, solange keine Antwort '
      'kommt; danach nicht mehr; nie ein zweites send', () {
    fakeAsync((async) {
      final client = _StubClient();
      final memory = _MemoryStore(handheldDb);
      final payments = HandheldPayments(
        client: client,
        store: memory,
        now: now,
        askEvery: const Duration(seconds: 2),
      );
      unawaited(payments.tryLoad());
      async.flushMicrotasks();
      final order = Order(
        id: 'bestellung-7',
        kind: OrderKind.table,
        number: 7,
        state: OrderState.open,
        openedAt: clockNow,
        openedById: 'anna',
        openedByName: 'Anna',
        lines: const [],
      );
      final heard = <HandheldPayment>[];
      payments.resolved.listen(heard.add);
      PayOutcome? out;
      unawaited(
        payments
            .payCash(
              order: order,
              units: const [(lineId: 'z1', quantity: 1)],
              dueCents: 1840,
              givenCents: 2000,
              staffId: 'anna',
            )
            .then((o) => out = o),
      );
      async.flushMicrotasks();
      expect(out, isA<PayNoAnswer>());
      final commandId = client.sent.single;
      // Gleich nachgefragt.
      expect(client.asks, [commandId]);
      async.elapse(const Duration(milliseconds: 1999));
      expect(client.asks, hasLength(1));
      async.elapse(const Duration(milliseconds: 1));
      expect(client.asks, hasLength(2));
      async.elapse(const Duration(seconds: 2));
      expect(client.asks, hasLength(3));

      client.reply = (
        known: true,
        answer: const RemoteAnswer.ok({
          'receiptId': 'x',
          'number': 1042,
          'totalCents': 1840,
          'givenCents': 2000,
          'changeCents': 160,
          'orderOpen': false,
          'mode': 'printAndDigital',
          'printing': true,
          'printer': true,
          'publicToken': 'seite-1',
        }),
      );
      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(client.asks, hasLength(4));
      expect(heard.single.state, HandheldPaymentState.paid);
      expect(heard.single.number, 1042);
      expect(heard.single.changeCents, 160);
      expect(heard.single.publicToken, 'seite-1');
      expect(heard.single.mode, ReceiptMode.printAndDigital);
      expect(memory.rows.values.single.state, HandheldPaymentState.paid);

      async.elapse(const Duration(seconds: 20));
      expect(client.asks, hasLength(4));
      expect(client.sent, hasLength(1));
      payments.dispose();
    });
  });

  test('handheldPaymentsProvider: gebaut wie handheldDraftsProvider, nach '
      'neuem Client ("Neu scannen") neu gebaut und geladen', () async {
    await store.insert(
      record('bon-1', commandId: 'auftrag-1', sentAt: clockNow),
    );
    final first = _StubClient();
    var client = first;
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(handheldDb),
        clockProvider.overrideWithValue(FixedClock(clockNow)),
        handheldClientProvider.overrideWith((ref) => client),
      ],
    );
    addTearDown(c.dispose);
    final before = c.read(handheldPaymentsProvider);
    await before.tryLoad();
    expect(before.open.value.single.receiptId, 'bon-1');

    client = _StubClient();
    c.invalidate(handheldClientProvider);
    final after = c.read(handheldPaymentsProvider);
    expect(identical(after, before), isFalse);
    await after.tryLoad();
    expect(after.open.value.single.receiptId, 'bon-1');
    await pumpEventQueue();
    // Der neue fragt den neuen Client; gesendet wird nichts.
    expect(client.asks, ['auftrag-1']);
    expect([...first.sent, ...client.sent], isEmpty);
  });

  /// Bestellung [id] an Tisch [number], ohne Zeilen (für den _StubClient).
  Order bareOrder(String id, int number) => Order(
    id: id,
    kind: OrderKind.table,
    number: number,
    state: OrderState.open,
    openedAt: clockNow,
    openedById: 'anna',
    openedByName: 'Anna',
    lines: const [],
  );

  Future<PayOutcome> stubPay(HandheldPayments p, Order order) => p.payCash(
    order: order,
    units: const [(lineId: 'z1', quantity: 1)],
    dueCents: 1840,
    givenCents: 2000,
    staffId: 'anna',
  );

  test('der Dienst wird abgebaut, während die Zahlung festgehalten wird: '
      'PayBlocked, kein send, kein Eintrag', () {
    fakeAsync((async) {
      final client = _StubClient();
      final memory = _GatedStore(handheldDb);
      final payments = HandheldPayments(
        client: client,
        store: memory,
        now: now,
      );
      unawaited(payments.tryLoad());
      async.flushMicrotasks();
      final gate = memory.gate = Completer<void>();
      PayOutcome? out;
      unawaited(
        stubPay(payments, bareOrder('bestellung-7', 7)).then((o) => out = o),
      );
      async.flushMicrotasks();
      expect(out, isNull, reason: 'das Festhalten wartet');
      expect(memory.rows, hasLength(1));
      // "Neu scannen" oder die App geht: der Dienst ist weg.
      payments.dispose();
      gate.complete();
      async.flushMicrotasks();
      expect(out, isA<PayBlocked>());
      expect(client.sent, isEmpty);
      expect(memory.rows, isEmpty);
      async.elapse(const Duration(seconds: 10));
      expect(client.sent, isEmpty);
      expect(client.asks, isEmpty);
    });
  });

  test('zwei Tipps gleichzeitig auf dieselbe Bestellung: der zweite ist '
      'PayBlocked; genau ein send, genau ein Eintrag', () {
    fakeAsync((async) {
      final client = _StubClient();
      final memory = _MemoryStore(handheldDb);
      final payments = HandheldPayments(
        client: client,
        store: memory,
        now: now,
      );
      unawaited(payments.tryLoad());
      async.flushMicrotasks();
      final order = bareOrder('bestellung-7', 7);
      PayOutcome? first, second;
      // Ohne await dazwischen.
      unawaited(stubPay(payments, order).then((o) => first = o));
      unawaited(stubPay(payments, order).then((o) => second = o));
      async.flushMicrotasks();
      expect(first, isA<PayNoAnswer>());
      expect(second, isA<PayBlocked>());
      expect(client.sent, hasLength(1));
      expect(memory.rows, hasLength(1));
      expect(payments.open.value, hasLength(1));
      payments.dispose();
      async.flushMicrotasks();
    });
  });

  test('mit dem echten handheldClientProvider in der Rolle Handgerät: eine '
      'Zahlung im Zweifel ist nach dem Start geladen, ohne tryLoad im Test', () async {
    await store.insert(
      record('bon-1', commandId: 'auftrag-1', sentAt: clockNow),
    );
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(handheldDb),
        clockProvider.overrideWithValue(FixedClock(clockNow)),
        identityStoreProvider.overrideWithValue(MemoryIdentityStore()),
        dialProvider.overrideWithValue(
          (_) async => throw StateError('keine Kassa'),
        ),
        registerFinderProvider.overrideWithValue(_NoFinder()),
        remoteAppVersionProvider.overrideWith((ref) => rigApp),
      ],
    );
    addTearDown(c.dispose);
    await c
        .read(settingsRepositoryProvider)
        .becomeHandheld(
          registerName: 'YICHI',
          registerAddress: rigAddress,
          number: 1,
        );
    c.listen(handheldClientProvider, (_, _) {});
    c.listen(handheldPaymentsProvider, (_, _) {});
    for (var i = 0;
        i < 100 && c.read(handheldPaymentsProvider).open.value.isEmpty;
        i++) {
      await pumpEventQueue();
    }
    final payments = c.read(handheldPaymentsProvider);
    expect(payments.open.value.single.receiptId, 'bon-1');
    expect(payments.open.value.single.state, HandheldPaymentState.sent);
    expect(payments.inDoubt('bestellung-alt'), isTrue);
  });
}
