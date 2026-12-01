// Stufe 4b-2a, Task 9: Die Kassa stürzt mitten im Auftrag payCash ab (Spec
// 8, nach dem Muster von register_crash_test.dart). Die Datenbank liegt in
// einer Datei in einem eigenen Ordner unter dem Ordner für Zeitweiliges; er
// wird am Ende gelöscht. Zwei Augenblicke: (1) Bon und Antwort sind
// geschrieben (die Transaktion ist fertig), die Antwort ist noch nicht
// gesendet; (2) mitten in der Transaktion, nach dem Bon und vor dem
// Speichern der Antwort: Datei und Journal werden so festgehalten, wie sie
// in diesem Augenblick auf der Platte liegen, und die Kassa startet mit
// genau diesen Dateien neu. Den umgekehrten Augenblick (Antwort ohne Bon)
// gibt es nicht: Die Antwort entsteht erst nach dem Bon, in derselben
// Transaktion.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/handheld_payment_repository.dart'
    show HandheldPaymentState;
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/features/handheld/handheld_payments.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';

import 'handheld_rig.dart';

/// Kopiert [from] nach [to], wenn es [from] gibt; sonst fehlt auch [to].
Future<void> _copyOrNone(File from, File to) async {
  if (await to.exists()) await to.delete();
  if (await from.exists()) await from.copy(to.path);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('die Kassa stürzt mitten im Auftrag payCash ab (nach dem Bon, vor der '
      'Antwort; und umgekehrt ist nicht möglich): nach dem Neustart gibt es '
      'Bon und Antwort oder keines von beiden; das Handgerät klärt richtig', () async {
    final dir = await Directory.systemTemp.createTemp('kassa-absturz-bar-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/kassa.sqlite');
    final journal = File('${file.path}-journal');
    final r = await PayRegister.start(file: file);
    addTearDown(r.stop);
    final anna = await PayHandheld.pair(r, pin: payAnnaPin);
    addTearDown(anna.close);

    Future<Order> table(int n) async {
      final out = await anna.order(
        'table:$n',
        RemotePlace.table(n),
        (c, k) => c.add(k.item('cola')).add(k.item('teigtaschen')),
      );
      expect(out, isA<Placed>(), reason: '$out');
      return anna.untilOrder((out as Placed).orderId);
    }

    Future<bool> receiptThere(String id) async =>
        (await r.receiptRows()).any((b) => b.id == id);
    Future<bool> answerThere(String commandId) async =>
        await r.storedAnswer(commandId) != null;
    Future<String> commandOf(String receiptId) async => (await anna.store.all())
        .firstWhere((x) => x.receiptId == receiptId)
        .commandId;

    // (1) Die Transaktion ist fertig, die Antwort geht nicht mehr hinaus.
    final t4 = await table(4);
    r.runner.afterRun = (_, _) => r.crash();
    final first = await anna.pay(t4, givenCents: 1000);
    expect(first, isA<PayNoAnswer>(), reason: '$first');
    final p1 = (first as PayNoAnswer).payment;
    final command1 = await commandOf(p1.receiptId);
    expect(anna.payments.inDoubt(t4.id), isTrue);
    expect(anna.online, isFalse);
    // Auch die App am Handgerät startet in der Zeit neu: Die Zahlung ist
    // weiter im Zweifel.
    await anna.restartPayments();
    expect(anna.payments.inDoubt(t4.id), isTrue);
    expect(
      anna.payments.open.value.single.state,
      HandheldPaymentState.sent,
    );

    await r.restart();
    expect(await receiptThere(p1.receiptId), isTrue, reason: 'Bon da');
    expect(await answerThere(command1), isTrue, reason: 'Antwort da');
    await anna.untilOnline();
    await anna.untilNoDoubt();
    final heard1 = anna.outcomes[p1.receiptId]!.last;
    expect(heard1.state, HandheldPaymentState.paid);
    expect(heard1.dueCents, 965);
    expect(heard1.changeCents, 35);
    final bon1 = (await r.receiptRows()).single;
    expect(heard1.number, bon1.number);
    expect(bon1.totalCents, 965);
    expect((await r.orders.find(t4.id))!.state, OrderState.closed);
    expect(anna.client.paySends(p1.receiptId), 1);
    expect(anna.client.pays, hasLength(1));

    // Nach dem Neustart kennt die Kassa die Anmeldung nicht mehr.
    expect(anna.staff, isNull);
    await anna.login();

    // (2) Mitten in der Transaktion: Der Bon ist geschrieben, die Antwort
    // noch nicht; so liegen Datei und Journal jetzt auf der Platte.
    //
    // Die App setzt keinen Journalmodus (`driftDatabase` ohne `setup` in
    // lib/data/providers.dart), also gilt wie hier der Vorgabewert von
    // SQLite: `delete`, ein Rücklauf-Journal neben der Datei, kein `-wal`.
    // In diesem Modus schreibt SQLite die alten Seiten zuerst ins
    // `-journal` und erst dann die neuen in die Hauptdatei (oder hält sie
    // noch im Speicher). Während des Hakens steht die Transaktion (sie
    // wartet auf ihn), es wird also nichts geschrieben: Die Kopie von
    // Hauptdatei und `-journal` ist genau der Stand mitten in der
    // Transaktion. Beim Öffnen der Kopie findet SQLite das heiße Journal
    // und rollt zurück, wie nach einem echten Absturz.
    final mode = await r.db.customSelect('PRAGMA journal_mode').getSingle();
    expect(mode.data.values.single, 'delete');
    expect(await File('${file.path}-wal').exists(), isFalse);
    final t5 = await table(5);
    final snapshot = File('${dir.path}/absturz.sqlite');
    final snapshotJournal = File('${snapshot.path}-journal');
    var inTransaction = false, hotJournal = false;
    r.handhelds.beforeSaveAnswer = () async {
      inTransaction = await receiptThere(anna.client.pays.last.receiptId);
      await _copyOrNone(journal, snapshotJournal);
      hotJournal = await snapshotJournal.exists();
      await file.copy(snapshot.path);
      r.halt();
    };
    final second = await anna.pay(t5, givenCents: 1000);
    expect(second, isA<PayNoAnswer>(), reason: '$second');
    final p2 = (second as PayNoAnswer).payment;
    final command2 = await commandOf(p2.receiptId);
    expect(inTransaction, isTrue, reason: 'der Bon stand schon');
    expect(hotJournal, isTrue, reason: 'das Journal der offenen Transaktion');
    await r.crash();
    await snapshot.copy(file.path);
    await _copyOrNone(snapshotJournal, journal);

    await r.restart();
    expect(await receiptThere(p2.receiptId), isFalse, reason: 'kein Bon');
    expect(await answerThere(command2), isFalse, reason: 'keine Antwort');
    await anna.untilOnline();
    await anna.untilNoDoubt();
    expect(anna.outcomes[p2.receiptId]!.last.state, HandheldPaymentState.notPaid);
    expect(anna.payments.inDoubt(t5.id), isFalse);
    expect((await r.orders.find(t5.id))!.state, OrderState.open);
    expect(anna.client.paySends(p2.receiptId), 1);

    // Der nächste Tipp bucht einmal, mit der nächsten Nummer.
    await anna.login();
    final again = await anna.pay(
      await anna.untilOrder(t5.id),
      givenCents: 2000,
    );
    expect(again, isA<PayDone>(), reason: '$again');
    final p3 = (again as PayDone).payment;
    expect(p3.receiptId, isNot(p2.receiptId));
    expect(p3.changeCents, 1035);
    final rows = await r.receiptRows();
    expect([for (final b in rows) b.number], [1, 2]);
    expect([for (final b in rows) b.id], [p1.receiptId, p3.receiptId]);
    expect(p3.number, 2);
    expect((await r.orders.find(t5.id))!.state, OrderState.closed);
    // Jede Zahlung genau einmal gesendet; jede gemerkte Antwort hat ihren
    // Bon.
    expect(anna.client.pays.map((p) => p.receiptId), [
      p1.receiptId,
      p2.receiptId,
      p3.receiptId,
    ]);
    for (final p in [p1, p3]) {
      expect(await answerThere(await commandOf(p.receiptId)), isTrue);
    }
    expect(anna.state.phase, LinkPhase.online);
    await untilPaySameState(r, [anna]);
    final states = {
      for (final p in anna.payments.open.value) p.receiptId: p.state,
    };
    expect(states, {
      p1.receiptId: HandheldPaymentState.paid,
      p2.receiptId: HandheldPaymentState.notPaid,
      p3.receiptId: HandheldPaymentState.paid,
    });
  });
}
