// "Journal ausgeben (§ 131 BAO)", auch DEP131 genannt: alle Bons des
// Zeitraums mit Menge und Bezeichnung als ZIP mit zwei CSV-Dateien und einer
// Datensatzbeschreibung (Erlass des BMF vom 2.1.2026, 3.2.1.3: Menge und
// Bezeichnung "müssen … ohne Strukturvorgabe exportierbar sein").

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/rksv/dep_export.dart';
import 'package:kassa/rksv/journal_export.dart';

import '../support/demo_fixtures.dart' show cola, huhnBowl;
import '../support/fake_signature_unit.dart';
import '../support/rksv_rig.dart';
import '../support/sales.dart' show cart, cartCard;

/// Die Dateien der zuletzt gespeicherten ZIP-Datei, Name zu Text (ohne BOM).
Map<String, String> _unzip(RksvRig rig) {
  final archive = ZipDecoder().decodeBytes(rig.saver.saved.last.$2);
  return {
    for (final f in archive.files)
      f.name: utf8.decode(f.content as List<int>).replaceFirst('﻿', ''),
  };
}

/// Die Zeilen einer CSV-Datei als Listen von Feldern (ohne Anführungszeichen
/// in den Feldern dieser Tests).
List<List<String>> _rows(String csv) => [
  for (final line in csv.split('\r\n'))
    if (line.isNotEmpty) line.split(';'),
];

/// Das Feld [column] (nach Überschrift) der Zeile, deren Bon-Nr [number] ist.
String _cell(List<List<String>> rows, int number, String column) {
  final header = rows.first;
  final i = header.indexOf(column);
  if (i < 0) fail('Spalte "$column" fehlt: $header');
  final no = header.indexOf('Bon-Nr');
  return rows.skip(1).firstWhere((r) => r[no] == '$number')[i];
}

void main() {
  late RksvRig rig;

  setUp(() async {
    rig = await RksvRig.open();
    rig.clock.value = DateTime(2026, 12, 10, 12);
  });
  tearDown(() => rig.close());

  group('journalFileName', () {
    test('mit Kassen-ID, Probe mit "PROBE-"', () {
      expect(
        journalFileName(
          cashBoxId: 'ABCDEFGH23',
          probe: true,
          now: DateTime(2026, 12, 10),
        ),
        'kassa-journal-PROBE-ABCDEFGH23-20261210.zip',
      );
      expect(
        journalFileName(
          cashBoxId: 'ABCDEFGH23',
          probe: false,
          now: DateTime(2027, 1, 5),
        ),
        'kassa-journal-ABCDEFGH23-20270105.zip',
      );
    });

    test('ohne Signatur: OHNE-ID', () {
      expect(
        journalFileName(cashBoxId: null, probe: false, now: DateTime(2026)),
        'kassa-journal-OHNE-ID-20260101.zip',
      );
    });
  });

  test('csvField: Strichpunkt, Anführungszeichen und Zeilenumbruch kommen in '
      'Anführungszeichen, verdoppelt', () {
    expect(csvField('Cola'), 'Cola');
    expect(csvField('Bowl; groß'), '"Bowl; groß"');
    expect(csvField('Der "Beste"'), '"Der ""Beste"""');
    expect(csvField('a\nb'), '"a\nb"');
  });

  test('ZIP mit belege.csv, positionen.csv und datensatzbeschreibung.txt; '
      'UTF-8 mit BOM, Strichpunkt, CRLF', () async {
    await rig.service.enableProbe(staff: rig.chef);
    await rig.sell('s1', cart);
    expect(
      await rig.service.exportJournal(ExportRange.all, now: rig.clock.now()),
      ExportOutcome.saved,
    );
    final (name, bytes) = rig.saver.saved.last;
    final cashBoxId = (await rig.chainRow(1)).cashBoxId;
    expect(name, 'kassa-journal-PROBE-$cashBoxId-20261210.zip');
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(
      [for (final f in archive.files) f.name],
      ['belege.csv', 'positionen.csv', 'datensatzbeschreibung.txt'],
    );
    for (final f in archive.files) {
      final raw = f.content as List<int>;
      expect(raw.take(3), [0xEF, 0xBB, 0xBF], reason: f.name);
    }
    final files = _unzip(rig);
    expect(files['belege.csv'], contains('\r\n'));
    expect(files['belege.csv']!.split('\r\n').first, startsWith('Kassen-ID;'));
  });

  test('belege.csv: jede Art von Bon mit Summe, Sätzen, Zahlungen, Signatur '
      'und Code; Sammelbeleg mit Beginn und Ende des Ausfalls', () async {
    await rig.service.enableProbe(staff: rig.chef);
    final sale = await rig.sell('s1', cart);
    final card = await rig.sellCard('k1', cartCard, tipCents: 50);
    final voided = await rig.receipts.voidReceipt('s1', staff: rig.chef);
    rig.fake.mode = FakeMode.error;
    final damaged = await rig.sell('a1', cart);
    rig.fake.mode = FakeMode.ok;
    final after = await rig.sell('d1', cart);

    await rig.service.exportJournal(ExportRange.all, now: rig.clock.now());
    final rows = _rows(_unzip(rig)['belege.csv']!);
    final header = rows.first;
    expect(header, [
      'Kassen-ID',
      'Bon-Nr',
      'Belegart',
      'Datum',
      'Uhrzeit',
      'Bedienung',
      'Bestellung',
      'Storno zu Bon-Nr',
      'Storniert durch Bon-Nr',
      'Summe',
      'Betrag 20 %',
      'Betrag 10 %',
      'Betrag 13 %',
      'Betrag 0 %',
      'Betrag 19 %',
      'Pfand',
      'Rabatt',
      'Bar',
      'Karte',
      'Gutschein',
      'Trinkgeld',
      'Signatur',
      'Ausfall Beginn Bon-Nr',
      'Ausfall Ende Bon-Nr',
      'Bons ohne Signatur',
      'Maschinenlesbarer Code',
    ]);
    // Startbeleg, Verkauf, Karte, Storno, Ausfall, Sammelbeleg, Verkauf.
    expect(rows, hasLength(1 + 7));
    final cashBoxId = (await rig.chainRow(1)).cashBoxId;
    expect(_cell(rows, sale.number, 'Kassen-ID'), cashBoxId);
    expect(_cell(rows, sale.number, 'Belegart'), 'Verkauf');
    expect(_cell(rows, sale.number, 'Datum'), '2026-12-10');
    expect(_cell(rows, sale.number, 'Uhrzeit'), '12:00:00');
    expect(_cell(rows, sale.number, 'Bedienung'), 'Anna');
    expect(_cell(rows, sale.number, 'Summe'), '18,20');
    expect(_cell(rows, sale.number, 'Pfand'), '0,50');
    expect(_cell(rows, sale.number, 'Bar'), '18,20');
    expect(_cell(rows, sale.number, 'Karte'), '0,00');
    expect(
      _cell(rows, sale.number, 'Storniert durch Bon-Nr'),
      '${voided.number}',
    );
    expect(_cell(rows, sale.number, 'Signatur'), 'Probe-Signatur');
    expect(
      _cell(rows, sale.number, 'Maschinenlesbarer Code'),
      sale.rksv!.qrText,
    );
    expect(_cell(rows, card.number, 'Trinkgeld'), '0,50');
    expect(_cell(rows, voided.number, 'Belegart'), 'Storno');
    expect(_cell(rows, voided.number, 'Storno zu Bon-Nr'), '${sale.number}');
    expect(_cell(rows, voided.number, 'Summe'), '-18,20');
    expect(
      _cell(rows, damaged.number, 'Signatur'),
      'Probe, Sicherheitseinrichtung ausgefallen',
    );
    final collective = after.number - 1;
    expect(_cell(rows, collective, 'Belegart'), 'Sammelbeleg');
    expect(_cell(rows, collective, 'Summe'), '0,00');
    expect(
      _cell(rows, collective, 'Ausfall Beginn Bon-Nr'),
      '${damaged.number}',
    );
    expect(_cell(rows, collective, 'Ausfall Ende Bon-Nr'), '${damaged.number}');
    expect(_cell(rows, collective, 'Bons ohne Signatur'), '1');
    expect(_cell(rows, 1, 'Belegart'), 'Startbeleg');
  });

  test('positionen.csv: Menge, Bezeichnung mit Optionen, Einzelpreis, Pfand, '
      'Betrag und Steuersatz je Zeile', () async {
    final sale = await rig.sell('s1', cart);
    await rig.service.exportJournal(ExportRange.all, now: rig.clock.now());
    final rows = _rows(_unzip(rig)['positionen.csv']!);
    expect(rows.first, [
      'Kassen-ID',
      'Bon-Nr',
      'Zeile',
      'Menge',
      'Bezeichnung',
      'Zusatz',
      'Einzelpreis',
      'Rabatt',
      'Betrag',
      'Steuersatz',
      'Pfand je Stück',
      'Pfand',
    ]);
    final lines = rows.skip(1).toList();
    expect(lines, hasLength(sale.lines.length));
    for (final (i, l) in sale.lines.indexed) {
      final r = lines[i];
      expect(r[0], '', reason: 'ohne Signatur keine Kassen-ID');
      expect(r[1], '${sale.number}');
      expect(r[2], '${l.position}');
      expect(r[3], '${l.quantity}');
      expect(r[4], l.name);
    }
    final bowl = lines.firstWhere((r) => r[4] == huhnBowl.name);
    expect(bowl[5], 'XXL, Nudeln');
    expect(bowl[9], '10 %');
    final colaRow = lines.firstWhere((r) => r[4] == cola.name);
    expect(
      (
        colaRow[3],
        colaRow[6],
        colaRow[8],
        colaRow[9],
        colaRow[10],
        colaRow[11],
      ),
      ('2', '2,90', '5,80', '20 %', '0,25', '0,50'),
    );
  });

  test(
    'ohne Signatur: alle Bons, Signatur "ohne Signatur (Testbon)"',
    () async {
      final sale = await rig.sell('s1', cart);
      await rig.service.exportJournal(ExportRange.all, now: rig.clock.now());
      expect(rig.saver.saved.last.$1, 'kassa-journal-OHNE-ID-20261210.zip');
      final rows = _rows(_unzip(rig)['belege.csv']!);
      expect(rows, hasLength(2));
      expect(_cell(rows, sale.number, 'Signatur'), 'ohne Signatur (Testbon)');
      expect(_cell(rows, sale.number, 'Maschinenlesbarer Code'), '');
    },
  );

  test('Zeitraum: nur Bons des Vierteljahrs; keiner: empty, nichts '
      'gespeichert', () async {
    rig.clock.value = DateTime(2026, 9, 30, 23);
    final old = await rig.sell('alt', cart);
    rig.clock.value = DateTime(2026, 10, 1, 8);
    final now = await rig.sell('neu', cart);
    await rig.service.exportJournal(
      ExportRange.thisQuarter,
      now: DateTime(2026, 12, 10),
    );
    final rows = _rows(_unzip(rig)['belege.csv']!);
    expect([for (final r in rows.skip(1)) r[1]], ['${now.number}']);
    await rig.service.exportJournal(
      ExportRange.lastQuarter,
      now: DateTime(2026, 12, 10),
    );
    expect(
      [for (final r in _rows(_unzip(rig)['belege.csv']!).skip(1)) r[1]],
      ['${old.number}'],
    );
    final before = rig.saver.saved.length;
    expect(
      await rig.service.exportJournal(
        ExportRange.lastQuarter,
        now: DateTime(2027, 6, 1),
      ),
      ExportOutcome.empty,
    );
    expect(rig.saver.saved, hasLength(before));
  });

  test('Datensatzbeschreibung nennt jede Spalte beider Dateien', () async {
    await rig.sell('s1', cart);
    await rig.service.exportJournal(ExportRange.all, now: rig.clock.now());
    final files = _unzip(rig);
    final description = files['datensatzbeschreibung.txt']!;
    for (final csv in ['belege.csv', 'positionen.csv']) {
      expect(description, contains(csv));
      for (final column in _rows(files[csv]!).first) {
        expect(description, contains(column), reason: '$csv: $column');
      }
    }
    expect(description, contains('§ 131'));
  });

  test('abgebrochen: cancelled', () async {
    await rig.sell('s1', cart);
    rig.saver.accept = false;
    expect(
      await rig.service.exportJournal(ExportRange.all, now: rig.clock.now()),
      ExportOutcome.cancelled,
    );
  });
}
