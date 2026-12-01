// Erzeugt test/data/fixtures/kassa_v14.sqlite: eine Datenbank im Stand der
// Version 1.17.0 (Datenbank Version 14). Wie `make_kassa_v13_fixture.dart`
// schreibt es alles mit dem Code von 1.17.0 selbst: Es kopiert
// `kassa_v13.sqlite` (1.16.0), öffnet die Kopie mit `KassaDatabase` (das
// führt Schritt 14 aus) und schreibt die Zeilen der Handgeräte mit
// `HandheldRepository` und `HandheldDraftRepository`, damit sie genau die
// Form haben, die 1.17.0 schreibt. Darum läuft es nur, solange
// `KassaDatabase.schemaVersion` 14 ist (sonst bricht es ab); später mit dem
// Stand von 1.17.0 (Commit 0cee8e8). Die eingecheckte Datei entstand am Stand
// `4aff455`, der sich unter `lib/data`, `lib/features/kassa`,
// `lib/features/orders`, `lib/features/close` und `lib/devices` nicht von
// 1.17.0 (`0cee8e8`) unterscheidet. Aufruf aus `app/`:
//
//   flutter test tool/make_kassa_v14_fixture.dart
//
// Inhalt (alles erfunden, keine echten Namen, keine Schlüssel): alles aus
// `kassa_v13.sqlite` nach Schritt 14 (die Einstellungen bleiben "Kassa"),
// dazu zwei Handgeräte (Nummer 1 gekoppelt an eine Installation, Nummer 2
// wartend), drei gespeicherte Antworten auf Aufträge (Storno und Gang
// abrufen ausgeführt, eine Übergabe abgelehnt) und ein Entwurf am
// Handgerät (Tisch 3, mit einem gesendeten Auftrag ohne Antwort).

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/data/handheld_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/remote/command.dart';

import '../test/support/demo_fixtures.dart';

const _source = 'test/data/fixtures/kassa_v13.sqlite';
const _target = 'test/data/fixtures/kassa_v14.sqlite';

/// Die Kennungen der zwei Handgeräte (32 Hex-Zeichen, erfunden).
const _handheld1 = '0123456789abcdef0123456789abcdef';
const _handheld2 = 'fedcba9876543210fedcba9876543210';

void main() {
  test('schreibt $_target', _write);
}

Future<void> _write() async {
  // Erst die Version prüfen, dann die eingecheckte Datei löschen: mit dem
  // Code einer späteren Version bleibt sie, wie sie ist.
  final probe = KassaDatabase(NativeDatabase.memory());
  final version = probe.schemaVersion;
  await probe.close();
  if (version != 14) {
    fail(
      'Abbruch: der Code ist nicht mehr 1.17.0 '
      '(Datenbank-Version $version statt 14).',
    );
  }
  final file = File(_target);
  if (file.existsSync()) file.deleteSync();
  File(_source).copySync(_target);
  final db = KassaDatabase(NativeDatabase(file));

  // Schritt 14 an der Datenbank von 1.16.0.
  final userVersion = (await db
          .customSelect('PRAGMA user_version')
          .getSingle())
      .read<int>('user_version');
  if (userVersion != 14) fail('Version nach dem Öffnen: $userVersion');

  final staff = {
    for (final r in await db.customSelect('SELECT id, name FROM staff').get())
      r.read<String>('name'): r.read<String>('id'),
  };
  final anna = staff['Anna']!;
  final chef = staff['Chef']!;

  // 2026-11-30, ab 18 Uhr (am Tag nach den Bestellungen aus 1.16.0).
  final clock = FixedClock(DateTime.utc(2026, 11, 30, 18));
  void later() => clock.value = clock.value.add(const Duration(minutes: 3));

  final handhelds = HandheldRepository(db, clock);
  // Nummer 1: gekoppelt und zuletzt gesehen.
  await handhelds.createPending(
    id: _handheld1,
    expiresAt: clock.value.add(const Duration(minutes: 10)),
  );
  later();
  if (!await handhelds.bind(_handheld1, installId: 'installation-v14-1')) {
    fail('Handgerät 1 ließ sich nicht binden');
  }
  later();
  await handhelds.touch(_handheld1);
  // Nummer 2: wartend, noch nicht gekoppelt.
  later();
  await handhelds.createPending(
    id: _handheld2,
    expiresAt: clock.value.add(const Duration(minutes: 10)),
  );

  // Drei Antworten auf Aufträge von Handgerät 1.
  later();
  await handhelds.saveAnswer(
    commandId: 'auftrag-v14-1',
    handheldId: _handheld1,
    staffId: anna,
    kind: 'cancel',
    answerJson: jsonEncode(const RemoteAnswer.ok().toJson()),
  );
  later();
  await handhelds.saveAnswer(
    commandId: 'auftrag-v14-2',
    handheldId: _handheld1,
    staffId: anna,
    kind: 'callCourse',
    answerJson: jsonEncode(const RemoteAnswer.ok({'course': 2}).toJson()),
  );
  later();
  await handhelds.saveAnswer(
    commandId: 'auftrag-v14-3',
    handheldId: _handheld1,
    staffId: chef,
    kind: 'handOver',
    answerJson: jsonEncode(
      const RemoteAnswer.refused(Refusal.notYours, {
        'ownerName': 'Anna',
      }).toJson(),
    ),
  );

  // Ein Entwurf am Handgerät: Tisch 3, eine Cola, gesendet ohne Antwort.
  final drafts = HandheldDraftRepository(db, clock);
  later();
  await drafts.save(
    'table:3',
    cartJson: jsonEncode(const Cart.empty().add(cola).toJson()),
  );
  later();
  await drafts.setPending('table:3', commandId: 'auftrag-v14-4');

  final counts = {
    for (final t in const ['handhelds', 'handheld_commands', 'handheld_drafts'])
      t: (await db.customSelect('SELECT COUNT(*) AS c FROM "$t"').getSingle())
          .read<int>('c'),
  };
  if (counts['handhelds'] != 2 ||
      counts['handheld_commands'] != 3 ||
      counts['handheld_drafts'] != 1) {
    fail('Erwartet 2, 3 und 1 Zeilen: $counts');
  }

  await db.customStatement('VACUUM');
  await db.close();
  // ignore: avoid_print
  print('Geschrieben: $_target ($counts)');
}
