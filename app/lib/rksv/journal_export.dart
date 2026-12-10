// "Journal ausgeben (§ 131 BAO)", bei Herstellern oft DEP131 genannt: alle
// Bons eines Zeitraums mit Menge und handelsüblicher Bezeichnung. Das
// Protokoll der Signatur (DEP7, `dep_export.dart`) hat diese Angaben nicht;
// sie "müssen aber auch nach dem 31.03.2017 ohne Strukturvorgabe exportierbar
// sein" (Erlass des BMF vom 2.1.2026, 3.2.1.3). Ein Format des BMF gibt es
// dafür nicht: Die Kassa schreibt eine ZIP-Datei mit zwei CSV-Dateien und
// einer Datensatzbeschreibung. Reines Dart.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../domain/catalog.dart';
import '../domain/receipt.dart';

/// `kassa-journal-[PROBE-]<Kassen-ID oder OHNE-ID>-<JJJJMMTT>.zip`.
String journalFileName({
  required String? cashBoxId,
  required bool probe,
  required DateTime now,
}) {
  String two(int v) => v.toString().padLeft(2, '0');
  final date =
      '${now.year.toString().padLeft(4, '0')}${two(now.month)}'
      '${two(now.day)}';
  return 'kassa-journal-${probe ? 'PROBE-' : ''}${cashBoxId ?? 'OHNE-ID'}'
      '-$date.zip';
}

/// Ein Feld der CSV: mit Strichpunkt, Anführungszeichen oder Zeilenumbruch
/// in Anführungszeichen, darin jedes Anführungszeichen verdoppelt.
String csvField(String value) {
  if (!value.contains(RegExp('[;"\r\n]'))) return value;
  return '"${value.replaceAll('"', '""')}"';
}

String _csv(List<String> header, List<List<String>> rows) {
  final out = StringBuffer();
  for (final row in [header, ...rows]) {
    out
      ..write(row.map(csvField).join(';'))
      ..write('\r\n');
  }
  return out.toString();
}

/// '18,20', '-0,25', '0,00': Dezimalkomma, kein Tausenderpunkt.
String _amount(int cents) {
  final negative = cents < 0;
  final abs = cents.abs();
  return '${negative ? '-' : ''}${abs ~/ 100},'
      '${(abs % 100).toString().padLeft(2, '0')}';
}

String _two(int v) => v.toString().padLeft(2, '0');
String _date(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}';
String _time(DateTime t) =>
    '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';

String _kindText(ReceiptKind k) => switch (k) {
  ReceiptKind.sale => 'Verkauf',
  ReceiptKind.voided => 'Storno',
  _ => k.specialTitle!,
};

String _signatureText(RksvStamp? s) {
  if (s == null) return 'ohne Signatur (Testbon)';
  if (s.probe) {
    return s.damaged
        ? 'Probe, Sicherheitseinrichtung ausgefallen'
        : 'Probe-Signatur';
  }
  return s.damaged ? 'Sicherheitseinrichtung ausgefallen' : 'signiert';
}

const _rates = [
  TaxRate.normal,
  TaxRate.reduced1,
  TaxRate.reduced2,
  TaxRate.zero,
  TaxRate.special,
];

/// Spalten von `belege.csv` mit ihrer Beschreibung.
final _receiptColumns = <(String, String)>[
  (
    'Kassen-ID',
    'Kassenidentifikationsnummer der Signatur; leer ohne Signatur.',
  ),
  ('Bon-Nr', 'Laufende Nummer des Bons in der Kassa, lückenlos.'),
  (
    'Belegart',
    'Verkauf, Storno, Startbeleg, Monatsbeleg, Jahresbeleg, Nullbeleg, '
        'Sammelbeleg oder Schlussbeleg.',
  ),
  ('Datum', 'Datum der Erstellung, JJJJ-MM-TT, Ortszeit der Kassa.'),
  ('Uhrzeit', 'Uhrzeit der Erstellung, hh:mm:ss, Ortszeit der Kassa.'),
  ('Bedienung', 'Name der Person, die den Bon erstellt hat.'),
  ('Bestellung', 'Tisch oder Bestellung, aus der der Bon kommt; sonst leer.'),
  ('Storno zu Bon-Nr', 'Beim Storno: Nummer des stornierten Bons.'),
  (
    'Storniert durch Bon-Nr',
    'Nummer des Storno-Bons, der diesen Bon storniert.',
  ),
  ('Summe', 'Gesamtbetrag des Bons in Euro, brutto, mit Pfand.'),
  for (final r in _rates)
    (
      'Betrag ${r.percent} %',
      'Warenwert brutto nach Rabatt zum Steuersatz ${r.percent} %, ohne Pfand.',
    ),
  ('Pfand', 'Verlangtes Pfand abzüglich zurückgegebenem Pfand, in Euro.'),
  ('Rabatt', 'Summe aller Rabatte des Bons in Euro.'),
  ('Bar', 'Bar bezahlter Betrag in Euro.'),
  ('Karte', 'Mit Karte bezahlter Betrag in Euro, ohne Trinkgeld.'),
  ('Gutschein', 'Mit Gutschein bezahlter Betrag in Euro.'),
  ('Trinkgeld', 'Trinkgeld in Euro (nicht in der Summe).'),
  (
    'Signatur',
    'signiert; Sicherheitseinrichtung ausgefallen (Bon im Ausfall, § 17 Abs. 4 '
        'RKSV); Probe-Signatur oder ohne Signatur (Testbon, nicht im '
        'Datenerfassungsprotokoll nach § 7 RKSV).',
  ),
  (
    'Ausfall Beginn Bon-Nr',
    'Nur beim Sammelbeleg: erster Bon des Ausfalls, den er erfasst.',
  ),
  (
    'Ausfall Ende Bon-Nr',
    'Nur beim Sammelbeleg: letzter Bon des Ausfalls, den er erfasst.',
  ),
  ('Bons ohne Signatur', 'Nur beim Sammelbeleg: Anzahl der Bons des Ausfalls.'),
  (
    'Maschinenlesbarer Code',
    'Inhalt des QR-Codes am Bon (§ 10 RKSV), mit Signatur oder '
        '"Sicherheitseinrichtung ausgefallen"; leer ohne Signatur.',
  ),
];

/// Spalten von `positionen.csv` mit ihrer Beschreibung.
const _lineColumns = <(String, String)>[
  ('Kassen-ID', 'Wie in belege.csv.'),
  ('Bon-Nr', 'Nummer des Bons in belege.csv.'),
  ('Zeile', 'Stelle der Zeile im Bon.'),
  ('Menge', 'Stück; beim Storno negativ.'),
  ('Bezeichnung', 'Handelsübliche Bezeichnung des Artikels.'),
  ('Zusatz', 'Gewählte Optionen und Hinweise, mit Beistrich getrennt.'),
  (
    'Einzelpreis',
    'Preis je Stück in Euro, brutto, mit Aufpreisen der Optionen.',
  ),
  ('Rabatt', 'Rabatt der Zeile mit ihrem Anteil am Bon-Rabatt, in Euro.'),
  ('Betrag', 'Warenwert der Zeile in Euro, brutto, nach Rabatt, ohne Pfand.'),
  ('Steuersatz', 'Umsatzsteuersatz der Zeile; mehrere mit Schrägstrich.'),
  ('Pfand je Stück', 'Pfand je Stück in Euro.'),
  ('Pfand', 'Pfand der Zeile in Euro (Menge mal Pfand je Stück).'),
];

/// Inhalt von `belege.csv`. [numbers]: Nummer je Bon-Id, auch für Bons
/// außerhalb von [receipts] (für "Storno zu" und "Storniert durch").
String journalReceiptsCsv(List<Receipt> receipts, Map<String, int> numbers) {
  String number(String? id) => id == null ? '' : '${numbers[id] ?? ''}';
  return _csv(
    [for (final c in _receiptColumns) c.$1],
    [
      for (final r in receipts)
        [
          r.rksv?.cashBoxId ?? '',
          '${r.number}',
          _kindText(r.kind),
          _date(r.createdAt),
          _time(r.createdAt),
          r.staffName,
          r.orderName ?? '',
          number(r.voidsReceiptId),
          number(r.voidedByReceiptId),
          _amount(r.totalCents),
          for (final rate in _rates) _amount(r.grossByRate[rate] ?? 0),
          _amount(r.depositCents),
          _amount(r.discountCents),
          _amount(r.cashCents),
          _amount(r.cardCents),
          _amount(r.voucherCents),
          _amount(r.tipCents),
          _signatureText(r.rksv),
          '${r.rksv?.outage?.firstNumber ?? ''}',
          '${r.rksv?.outage?.lastNumber ?? ''}',
          '${r.rksv?.outage?.count ?? ''}',
          r.rksv?.qrText ?? '',
        ],
    ],
  );
}

/// Inhalt von `positionen.csv`: eine Zeile je Zeile jedes Bons.
String journalLinesCsv(List<Receipt> receipts) => _csv(
  [for (final c in _lineColumns) c.$1],
  [
    for (final r in receipts)
      for (final l in r.lines)
        [
          r.rksv?.cashBoxId ?? '',
          '${r.number}',
          '${l.position}',
          '${l.quantity}',
          l.name,
          [
            for (final o in l.options) o.optionName,
            if (l.info != null && l.info!.isNotEmpty) l.info!,
          ].join(', '),
          _amount(l.unitPriceCents),
          _amount(l.discountCents),
          _amount(l.grossByRate.values.fold(0, (a, b) => a + b)),
          [
            for (final rate in _rates)
              if (l.grossByRate.containsKey(rate)) '${rate.percent} %',
          ].join(' / '),
          _amount(l.unitDepositCents),
          _amount(l.depositCents),
        ],
  ],
);

/// Inhalt von `datensatzbeschreibung.txt`.
String journalDescription({
  required DateTime now,
  required DateTime? from,
  required DateTime? until,
  required int receiptCount,
}) {
  final out = StringBuffer()
    ..writeln('Journal der Kassa (Grundaufzeichnungen nach § 131 BAO)')
    ..writeln()
    ..writeln(
      'Erstellt am ${_date(now)} um ${_time(now)}. Zeitraum: '
      '${from == null ? 'vom ersten Bon' : 'ab ${_date(from)}'}'
      '${until == null ? ' bis heute' : ' bis vor ${_date(until)}'}. '
      'Bons: $receiptCount.',
    )
    ..writeln()
    ..writeln(
      'Diese Datei ergänzt das Datenerfassungsprotokoll nach § 7 RKSV '
      '("Protokoll ausgeben", JSON nach Z 3 der Anlage zur RKSV) um Menge und '
      'handelsübliche Bezeichnung. Sie enthält jeden Bon der Kassa im '
      'Zeitraum, auch Testbons.',
    )
    ..writeln()
    ..writeln(
      'Format: CSV, Zeichensatz UTF-8 mit BOM, Trennzeichen Strichpunkt (;), '
      'Zeilenende CR LF, erste Zeile Spaltennamen. Felder mit Strichpunkt, '
      'Anführungszeichen oder Zeilenumbruch stehen in Anführungszeichen, ein '
      'Anführungszeichen darin ist verdoppelt. Beträge in Euro mit '
      'Dezimalkomma, ohne Tausenderpunkt, Minus voran.',
    );
  void table(String file, String what, List<(String, String)> columns) {
    out
      ..writeln()
      ..writeln('$file: $what')
      ..writeln();
    for (final (i, (name, text)) in columns.indexed) {
      out.writeln('${i + 1}. $name: $text');
    }
  }

  table('belege.csv', 'eine Zeile je Bon, nach Bon-Nr.', _receiptColumns);
  table(
    'positionen.csv',
    'eine Zeile je Artikel eines Bons, nach Bon-Nr und Zeile.',
    _lineColumns,
  );
  return out.toString();
}

const _bom = [0xEF, 0xBB, 0xBF];

List<int> _utf8WithBom(String text) => [..._bom, ...utf8.encode(text)];

/// Die ZIP-Datei mit `belege.csv`, `positionen.csv` und
/// `datensatzbeschreibung.txt`.
Uint8List buildJournalZip(
  List<Receipt> receipts,
  Map<String, int> numbers, {
  required DateTime now,
  required DateTime? from,
  required DateTime? until,
}) {
  final archive = Archive();
  void add(String name, String text) {
    final bytes = _utf8WithBom(text);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('belege.csv', journalReceiptsCsv(receipts, numbers));
  add('positionen.csv', journalLinesCsv(receipts));
  add(
    'datensatzbeschreibung.txt',
    journalDescription(
      now: now,
      from: from,
      until: until,
      receiptCount: receipts.length,
    ),
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
