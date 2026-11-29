// Ausdruck von Tagesabschluss und Monatsabrechnung mit offenen Bestellungen
// und dem, was vor der Rechnung storniert wurde (Task 15). Ohne beides ist
// der Ausdruck Zeile für Zeile der aus 1.12.0.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/devices/escpos.dart';
import 'package:kassa/domain/day.dart';
import 'package:kassa/domain/period_report.dart';
import 'package:kassa/domain/report_layout.dart';

import '../devices/printer_test.dart' as printer;
import '../support/report_samples.dart';
import 'report_layout_test.dart' as report;

/// [report.daySample] mit den vier neuen Zahlen.
DaySummary _withOrders(
  DaySummary s, {
  int openCount = 0,
  int openCents = 0,
  int cancelledUnits = 0,
  int cancelledCents = 0,
}) => DaySummary(
  day: s.day,
  receiptCount: s.receiptCount,
  cashReceiptCount: s.cashReceiptCount,
  cardReceiptCount: s.cardReceiptCount,
  voidCount: s.voidCount,
  voidedCents: s.voidedCents,
  revenueCents: s.revenueCents,
  cashRevenueCents: s.cashRevenueCents,
  cardRevenueCents: s.cardRevenueCents,
  depositCents: s.depositCents,
  taxLines: s.taxLines,
  openingFloatCents: s.openingFloatCents,
  cashInCents: s.cashInCents,
  cashOutCents: s.cashOutCents,
  expectedCashCents: s.expectedCashCents,
  movements: s.movements,
  firstNumber: s.firstNumber,
  lastNumber: s.lastNumber,
  openOrderCount: openCount,
  openOrderCents: openCents,
  cancelledBeforeUnits: cancelledUnits,
  cancelledBeforeCents: cancelledCents,
);

/// Die Vorlage aus 1.12.0 bis zur letzten Linie vor "Gedruckt".
final _dayBody = report.daySlip42.sublist(0, report.daySlip42.length - 2);
final _dayEnd = report.daySlip42.sublist(report.daySlip42.length - 2);
final _monthBody = report.monthSlip42.sublist(0, report.monthSlip42.length - 2);
final _monthEnd = report.monthSlip42.sublist(report.monthSlip42.length - 2);

const _rule = '------------------------------------------';

void main() {
  test('Abschluss mit offenen Bestellungen und Storniertem: zwei neue Zeilen; '
      'ohne: der Ausdruck ist Zeile für Zeile der aus 1.12.0', () {
    final sample = report.daySample();
    expect(report.texts(report.day(_withOrders(sample))), report.daySlip42);

    expect(
      report.texts(
        report.day(
          _withOrders(
            sample,
            openCount: 3,
            openCents: 6420,
            cancelledUnits: 2,
            cancelledCents: 630,
          ),
        ),
      ),
      [
        ..._dayBody,
        'BESTELLUNGEN',
        'Offene Bestellungen       3          64,20',
        'Vor der Rechnung storniert',
        '                          2           6,30',
        _rule,
        ..._dayEnd,
      ],
    );

    // Jede Zeile nur, wenn sie nicht 0 ist.
    expect(
      report.texts(
        report.day(_withOrders(sample, openCount: 1, openCents: 2155)),
      ),
      [
        ..._dayBody,
        'BESTELLUNGEN',
        'Offene Bestellungen       1          21,55',
        _rule,
        ..._dayEnd,
      ],
    );
    expect(
      report.texts(
        report.day(_withOrders(sample, cancelledUnits: 1, cancelledCents: 315)),
      ),
      [
        ..._dayBody,
        'BESTELLUNGEN',
        'Vor der Rechnung storniert',
        '                          1           3,15',
        _rule,
        ..._dayEnd,
      ],
    );

    // 48 Zeichen: die lange Bezeichnung passt in eine Zeile.
    final wide = report.texts(
      layoutDayReport(
        _withOrders(sample, cancelledUnits: 1, cancelledCents: 315),
        report.yichi,
        registerName: 'Theke',
        drawer: true,
        printedAt: report.printedAt,
      ),
    );
    expect(wide, contains('Vor der Rechnung storniert      1           3,15'));
  });

  test('Monatsabrechnung mit cancelledBefore: eine Zeile; mit null oder 0: '
      'wie 1.12.0', () {
    final r = report.monthSample();
    List<String> month(({int units, int cents})? c) => report.texts(
      layoutPeriodReport(
        r,
        report.yichi,
        registerName: 'Theke',
        printedAt: report.printedAtMonth,
        columns: 42,
        cancelledBefore: c,
      ),
    );
    expect(month(r.cancelledBefore), report.monthSlip42);
    expect(month(null), report.monthSlip42);
    expect(month((units: 0, cents: 0)), report.monthSlip42);
    expect(month((units: 14, cents: 5230)), [
      ..._monthBody,
      'BESTELLUNGEN',
      'Vor der Rechnung storniert',
      '                         14          52,30',
      _rule,
      ..._monthEnd,
    ]);
  });

  test('der Drucker nimmt cancelledBefore aus der Abrechnung', () async {
    final s = samplePeriod();
    final withCancelled = PeriodReport(
      range: s.range,
      testMode: s.testMode,
      receiptCount: s.receiptCount,
      cashReceiptCount: s.cashReceiptCount,
      cardReceiptCount: s.cardReceiptCount,
      voidCount: s.voidCount,
      voidedCents: s.voidedCents,
      revenueCents: s.revenueCents,
      cashRevenueCents: s.cashRevenueCents,
      cardRevenueCents: s.cardRevenueCents,
      depositCents: s.depositCents,
      taxLines: s.taxLines,
      firstNumber: s.firstNumber,
      lastNumber: s.lastNumber,
      rows: s.rows,
      cancelledBefore: (units: 2, cents: 630),
    );
    final t = printer.RecordingTransport();
    final outcome = await printer
        .printerOf(t)
        .printPeriodReport(withCancelled, registerName: null);
    expect(outcome.ok, isTrue);
    expect(t.sent, [
      encodeEscPos(
        layoutPeriodReport(
          withCancelled,
          printer.business,
          registerName: null,
          printedAt: DateTime(2026, 11, 17, 12),
          cancelledBefore: (units: 2, cents: 630),
        ),
      ),
    ]);
    expect(
      String.fromCharCodes(t.sent.single),
      contains('Vor der Rechnung storniert'),
    );
  });
}
