// Stufe 4b-2a, Fixwelle (Schlussprüfung K2): Kann das Handgerät seine eigenen
// Zahlungen nicht lesen (eine Zeile in handheld_payments ist unlesbar) oder
// nicht festhalten, sendet es nichts und sagt PayBlocked mit notStored. Ohne
// Verbindung oder während des ersten Ladens bleibt notStored falsch (dann
// stimmt "Warte auf die Kassa …" oder der Satz für die Kassa).

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, ValueListenable, ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/finder.dart';
import 'package:kassa/remote/frame_channel.dart';
import 'package:kassa/remote/handheld_keys.dart';
import 'package:kassa/remote/secure_link.dart';

import 'handheld_rig.dart' show rigApp;

/// Ein Client, dessen Verbindung der Test vorgibt; send antwortet nie.
class _Client extends HandheldClient {
  _Client(LinkPhase phase)
    : _state = ValueNotifier(ClientState(phase: phase)),
      super(
        dial: (_) => Completer<FrameChannel>().future,
        identities: MemoryIdentityStore(),
        finder: _NoFinder(),
        appVersion: rigApp,
        onAddress: (_) async {},
      );

  final ValueNotifier<ClientState> _state;
  final sent = <String>[];

  @override
  ValueListenable<ClientState> get state => _state;

  @override
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command) async {
    sent.add(commandId);
    return null;
  }

  @override
  Future<({bool known, RemoteAnswer? answer})?> ask(String commandId) async =>
      null;
}

class _NoFinder implements RegisterFinder {
  @override
  Future<String?> find({
    required DeviceIdentity identity,
    String? lastAddress,
  }) async => null;
}

/// Ein Speicher, dessen Lesen scheitert (wie bei einer unlesbaren Zeile).
class _Unreadable extends HandheldPaymentRepository {
  _Unreadable(super.db);

  @override
  Future<List<HandheldPaymentRecord>> all() async =>
      throw const FormatException('unlesbar');
}

/// Ein Speicher, dessen Festhalten scheitert.
class _Full extends HandheldPaymentRepository {
  _Full(super.db);

  @override
  Future<void> insert(HandheldPaymentRecord record) async =>
      throw StateError('Platte voll');
}

/// Ein Speicher, dessen erstes Lesen wartet.
class _Slow extends HandheldPaymentRepository {
  _Slow(super.db);

  final gate = Completer<void>();

  @override
  Future<List<HandheldPaymentRecord>> all() async {
    await gate.future;
    return super.all();
  }
}

final _order = Order(
  id: 'tisch-5',
  kind: OrderKind.table,
  number: 5,
  state: OrderState.open,
  openedAt: DateTime(2026, 12, 1, 17),
  openedById: 'anna',
  openedByName: 'Anna',
  lines: const [],
);

void main() {
  late KassaDatabase db;
  setUp(() => db = KassaDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  HandheldPayments make(HandheldClient client, HandheldPaymentRepository s) {
    final p = HandheldPayments(
      client: client,
      store: s,
      now: () => DateTime(2026, 12, 1, 18),
    );
    addTearDown(p.dispose);
    return p;
  }

  Future<PayOutcome> pay(HandheldPayments p) => p.payCash(
    order: _order,
    units: const [(lineId: 'zeile-1', quantity: 1)],
    dueCents: 1840,
    givenCents: 2000,
    staffId: 'anna',
  );

  test('eine unlesbare Zeile: PayBlocked mit notStored, nichts gesendet; die '
      'echte Tabelle mit einem unbekannten Stand ebenso', () async {
    final reported = <Object>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => reported.add(d.exception);
    addTearDown(() => FlutterError.onError = old);

    final client = _Client(LinkPhase.online);
    final payments = make(client, _Unreadable(db));
    await payments.tryLoad();
    final outcome = await pay(payments);
    expect(outcome, isA<PayBlocked>());
    expect((outcome as PayBlocked).notStored, isTrue);
    expect(client.sent, isEmpty);

    // Dieselbe Lage mit der echten Tabelle: ein Stand, den es nicht gibt.
    await db.customStatement(
      "INSERT INTO handheld_payments (receipt_id, command_id, order_id, "
      "order_kind, order_number, units_json, due_cents, given_cents, "
      "staff_id, sent_at, state) VALUES ('bon-1', 'auftrag-1', 'tisch-9', "
      "'table', 9, '[]', 100, 100, 'anna', 0, 'kaputt')",
    );
    final real = make(client, HandheldPaymentRepository(db));
    await real.tryLoad();
    final again = await pay(real);
    expect((again as PayBlocked).notStored, isTrue);
    expect(client.sent, isEmpty);
    expect(reported, hasLength(2));
  });

  test('das Festhalten scheitert: PayBlocked mit notStored', () async {
    final client = _Client(LinkPhase.online);
    final payments = make(client, _Full(db));
    await payments.tryLoad();
    final outcome = await pay(payments);
    expect((outcome as PayBlocked).notStored, isTrue);
    expect(client.sent, isEmpty);
  });

  test('ohne Verbindung, oder solange das erste Laden läuft: notStored '
      'falsch', () async {
    final offline = make(_Client(LinkPhase.offline), HandheldPaymentRepository(db));
    await offline.tryLoad();
    expect((await pay(offline) as PayBlocked).notStored, isFalse);

    final slow = _Slow(db);
    final loading = make(_Client(LinkPhase.online), slow);
    unawaited(loading.tryLoad());
    expect((await pay(loading) as PayBlocked).notStored, isFalse);
    slow.gate.complete();
    await loading.tryLoad();
  });
}
