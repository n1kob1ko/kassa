// Stufe 4b-1, Task 8: Absturz der Kassa mitten in einem Auftrag (Spec 7).
// Die Datenbank liegt in einer Datei in einem eigenen Ordner unter dem
// Ordner für Zeitweiliges; er wird am Ende gelöscht. Zwei Augenblicke:
// (1) die Zeilen und die Antwort sind geschrieben, die Antwort ist noch
// nicht gesendet; (2) mitten in der Transaktion: Datei und Journal werden
// so festgehalten, wie sie in diesem Augenblick auf der Platte liegen, und
// die Kassa startet mit genau diesen Dateien neu.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/client.dart';
import 'package:kassa/remote/command.dart';

import '../support/remote_harness.dart';

/// Die offenen Bestellungen an Tisch [table] und ihre Runden.
Future<List<Order>> _openAt(RegisterUnderTest r, int table) async => [
  for (final o in await r.orders.openForHandhelds())
    if (o.kind == OrderKind.table && o.number == table) o,
];

Future<int> _count(RegisterUnderTest r, String sql) async =>
    (await r.db.customSelect(sql).getSingle()).read<int>('c');

/// Kopiert [from] nach [to], wenn es [from] gibt; sonst fehlt auch [to].
Future<void> _copyOrNone(File from, File to) async {
  if (await to.exists()) await to.delete();
  if (await from.exists()) await from.copy(to.path);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Absturz der Kassa mitten in einem Auftrag (Datenbank in einer Datei, '
      'die Zentrale wird nach dem Schreiben der Zeilen und vor der Antwort '
      'beendet): nach dem Neustart ist der Auftrag ganz da oder gar nicht; '
      'das Handgerät verbindet sich von selbst, klärt den Zweifel und hat am '
      'Ende genau eine Runde', () async {
    final dir = await Directory.systemTemp.createTemp('kassa-absturz-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/kassa.sqlite');
    final journal = File('${file.path}-journal');
    final r = await RegisterUnderTest.start(file: file);
    addTearDown(r.stop);
    final anna = await HandheldUnderTest.pair(r, pin: annaPin);
    addTearDown(anna.close);
    Cart cola(Cart c) => c
        .add(anna.mirror!.catalog.item('cola'))
        .add(anna.mirror!.catalog.item('teigtaschen'));

    // (1) Geschrieben, nicht beantwortet.
    r.runner.afterRun = (_, _) => r.crash();
    await anna.add('table:4', cola);
    final first = await anna.drafts.place(
      'table:4',
      const RemotePlace.table(4),
    );
    expect(first, isA<NoAnswer>());
    expect(anna.drafts.drafts.value['table:4']!.inDoubt, isTrue);
    expect(anna.online, isFalse);

    await r.restart();
    expect(r.hubStarted, isTrue, reason: 'es gibt ein Handgerät');
    await anna.untilOnline();
    await anna.untilNoDoubt();
    expect(anna.drafts.drafts.value['table:4'], isNull, reason: 'ganz da');
    final t4 = await _openAt(r, 4);
    expect(t4, hasLength(1));
    expect(t4.single.rounds, hasLength(1));
    expect(t4.single.lines, hasLength(2));
    expect(await anna.repo.find('table:4'), isNull);

    // Nach dem Neustart kennt die Kassa die Anmeldung nicht mehr.
    expect(anna.state.staff, isNull);
    expect(await anna.client.login(annaPin), isA<LoginOk>());

    // (2) Mitten in der Transaktion: die Zeilen sind geschrieben, die
    // Antwort noch nicht; so liegen Datei und Journal jetzt auf der Platte.
    final snapshot = File('${dir.path}/absturz.sqlite');
    final snapshotJournal = File('${snapshot.path}-journal');
    r.handhelds.beforeSaveAnswer = () async {
      await _copyOrNone(journal, snapshotJournal);
      await file.copy(snapshot.path);
      r.halt();
    };
    await anna.add('table:5', cola);
    final second = await anna.drafts.place(
      'table:5',
      const RemotePlace.table(5),
    );
    expect(second, isA<NoAnswer>());
    expect(anna.drafts.drafts.value['table:5']!.inDoubt, isTrue);
    await r.crash();
    await snapshot.copy(file.path);
    await _copyOrNone(snapshotJournal, journal);

    await r.restart();
    await anna.untilOnline();
    await anna.untilNoDoubt();
    expect(await _openAt(r, 5), isEmpty, reason: 'gar nicht');
    expect(
      await _count(
        r,
        "SELECT COUNT(*) AS c FROM handheld_commands WHERE kind = 'placeRound'",
      ),
      1,
      reason: 'nur der Auftrag an Tisch 4',
    );
    final freed = anna.drafts.drafts.value['table:5']!;
    expect(freed.inDoubt, isFalse);
    expect(freed.cart.lines, hasLength(2), reason: '"Neu" bleibt');

    // Der nächste Tipp wird einmal ausgeführt.
    expect(await anna.client.login(annaPin), isA<LoginOk>());
    final again = await anna.drafts.place(
      'table:5',
      const RemotePlace.table(5),
    );
    expect(again, isA<Placed>(), reason: '$again');
    final t5 = await _openAt(r, 5);
    expect(t5, hasLength(1));
    expect(t5.single.rounds, hasLength(1));
    expect((await _openAt(r, 4)).single.rounds, hasLength(1));
    expect(anna.state.phase, LinkPhase.online);
    await untilSameState(r, [anna]);
  });
}
