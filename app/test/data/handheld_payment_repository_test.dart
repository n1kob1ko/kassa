import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/domain/order.dart';

void main() {
  late KassaDatabase db;
  late HandheldPaymentRepository repo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = KassaDatabase(NativeDatabase.memory());
    repo = HandheldPaymentRepository(db);
  });
  tearDown(() => db.close());

  HandheldPaymentRecord record(
    String receiptId, {
    required DateTime sentAt,
    OrderKind kind = OrderKind.table,
    int number = 5,
  }) => HandheldPaymentRecord(
    receiptId: receiptId,
    commandId: 'auftrag-$receiptId',
    orderId: 'bestellung-$receiptId',
    orderKind: kind,
    orderNumber: number,
    units: const [
      (lineId: 'zeile-1', quantity: 2),
      (lineId: 'zeile-2', quantity: 1),
    ],
    dueCents: 1825,
    givenCents: 2000,
    staffId: 'anna',
    sentAt: sentAt,
    state: HandheldPaymentState.sent,
  );

  /// Alles an einem Eintrag, zum Vergleichen.
  Object? flat(HandheldPaymentRecord r) => [
    r.receiptId,
    r.commandId,
    r.orderId,
    r.orderKind,
    r.orderNumber,
    [for (final u in r.units) (u.lineId, u.quantity)],
    r.dueCents,
    r.givenCents,
    r.staffId,
    r.sentAt.toUtc(),
    r.state,
    r.answer,
  ];

  test('insert, all, setState mit Antwort, remove; sentAt bleibt bei '
      'setState; doppelte receiptId wirft', () async {
    expect(await repo.all(), isEmpty);
    final t1 = DateTime.utc(2026, 12, 1, 18, 30);
    final t2 = DateTime.utc(2026, 12, 1, 18, 10);
    final a = record('bon-a', sentAt: t1);
    final b = record('bon-b', sentAt: t2, kind: OrderKind.counter, number: 3);
    await repo.insert(a);
    await repo.insert(b);

    // Nach sentAt: b (18:10) vor a (18:30); alles kommt zurück, wie es war.
    var all = await repo.all();
    expect(all.map(flat).toList(), [flat(b), flat(a)]);
    expect(all.first.orderKind, OrderKind.counter);
    expect(all.first.state, HandheldPaymentState.sent);
    expect(all.first.answer, isNull);

    // Dieselbe Kennung eines Bons ein zweites Mal: wirft, nichts ändert sich.
    await expectLater(
      repo.insert(record('bon-a', sentAt: t2, number: 9)),
      throwsA(
        isA<SqliteException>().having(
          (e) => e.message,
          'message',
          contains('UNIQUE constraint failed: handheld_payments.receipt_id'),
        ),
      ),
    );
    expect((await repo.all()).map(flat).toList(), [flat(b), flat(a)]);

    // Ein neuer Eintrag ist immer "gesendet", ohne Antwort.
    final c = record('bon-c', sentAt: t1);
    await expectLater(
      repo.insert(
        HandheldPaymentRecord(
          receiptId: c.receiptId,
          commandId: c.commandId,
          orderId: c.orderId,
          orderKind: c.orderKind,
          orderNumber: c.orderNumber,
          units: c.units,
          dueCents: c.dueCents,
          givenCents: c.givenCents,
          staffId: c.staffId,
          sentAt: c.sentAt,
          state: HandheldPaymentState.paid,
        ),
      ),
      throwsArgumentError,
    );
    expect((await repo.all()).map((r) => r.receiptId), ['bon-b', 'bon-a']);

    // bezahlt, mit den Angaben der Kassa; sentAt bleibt.
    const answer = {
      'receiptNumber': 17,
      'totalCents': 1825,
      'changeCents': 175,
      'lines': [
        {'name': 'Cola', 'quantity': 2},
      ],
    };
    await repo.setState('bon-a', HandheldPaymentState.paid, answer: answer);
    all = await repo.all();
    expect(all.map((r) => r.receiptId), ['bon-b', 'bon-a']);
    final paid = all.last;
    expect(paid.state, HandheldPaymentState.paid);
    expect(paid.answer, answer);
    expect(paid.sentAt.toUtc(), t1);
    expect(paid.givenCents, 2000);
    expect(all.first.state, HandheldPaymentState.sent);

    // nicht bezahlt und im Zweifel; ohne Antwort.
    await repo.setState('bon-b', HandheldPaymentState.notPaid);
    expect((await repo.all()).first.state, HandheldPaymentState.notPaid);
    expect((await repo.all()).first.answer, isNull);
    await repo.setState('bon-b', HandheldPaymentState.check);
    expect((await repo.all()).first.state, HandheldPaymentState.check);
    expect((await repo.all()).first.sentAt.toUtc(), t2);

    // Wie es in der Tabelle steht.
    final rows = await db
        .customSelect(
          'SELECT receipt_id, order_kind, state, units_json, answer_json '
          'FROM handheld_payments ORDER BY receipt_id',
        )
        .get();
    expect(
      [for (final r in rows) r.data],
      [
        {
          'receipt_id': 'bon-a',
          'order_kind': 'table',
          'state': 'paid',
          'units_json':
              '[{"lineId":"zeile-1","quantity":2},'
              '{"lineId":"zeile-2","quantity":1}]',
          'answer_json':
              '{"receiptNumber":17,"totalCents":1825,"changeCents":175,'
              '"lines":[{"name":"Cola","quantity":2}]}',
        },
        {
          'receipt_id': 'bon-b',
          'order_kind': 'counter',
          'state': 'check',
          'units_json':
              '[{"lineId":"zeile-1","quantity":2},'
              '{"lineId":"zeile-2","quantity":1}]',
          'answer_json': null,
        },
      ],
    );

    await repo.remove('bon-a');
    expect((await repo.all()).map((r) => r.receiptId), ['bon-b']);
    await repo.remove('bon-a');
    await repo.remove('bon-b');
    expect(await repo.all(), isEmpty);
  });
}
