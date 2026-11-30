// Bondrucker hinter einer Schnittstelle: der Druckdienst setzt einen Bon zu
// Bytes und schickt sie über einen Transport (Netzwerk, USB, Bluetooth).

import 'dart:async';
import 'dart:typed_data';

import '../core/clock.dart';
import '../domain/business_info.dart';
import '../domain/customer.dart';
import '../domain/day.dart';
import '../domain/period_report.dart';
import '../domain/print_document.dart';
import '../domain/receipt.dart';
import '../domain/receipt_layout.dart';
import '../domain/report_layout.dart';
import '../domain/voucher_layout.dart';
import '../rksv/setup_facts.dart';
import 'escpos.dart';

enum PrintProblem {
  notSetUp,
  unreachable,
  noPermission,
  paperOut,
  coverOpen,
  timeout,
}

/// Ergebnis eines Druckversuchs. Ein Druckfehler ist nie eine Ausnahme: die
/// Kassa darf wegen des Druckers keinen Verkauf aufhalten.
class PrintOutcome {
  const PrintOutcome.ok({this.drawerSent = false}) : problem = null;
  const PrintOutcome.failed(
    PrintProblem this.problem, {
    this.drawerSent = false,
  });

  final PrintProblem? problem;

  /// Der Befehl für die Geldlade ist beim Drucker angekommen (nur bei einem
  /// Aufruf, der die Lade öffnen sollte).
  final bool drawerSent;

  bool get ok => problem == null;

  /// Text für die Bedienerin auf Deutsch; leer, wenn alles gut ging. Die
  /// übersetzten Bildschirme nehmen `printProblemText` aus
  /// `ui/print_problem_text.dart` (gleiche Sätze in der Bediensprache).
  String get message => switch (problem) {
    null => '',
    PrintProblem.notSetUp => 'Kein Bondrucker eingerichtet.',
    PrintProblem.unreachable =>
      'Drucker nicht bereit. Ist er eingeschaltet und verbunden?',
    PrintProblem.noPermission =>
      'Kassa darf den Drucker nicht verwenden. Bitte die Erlaubnis geben.',
    PrintProblem.paperOut => 'Drucker nicht bereit. Das Papier ist leer.',
    PrintProblem.coverOpen => 'Drucker nicht bereit. Der Deckel ist offen.',
    PrintProblem.timeout => 'Drucker nicht bereit. Er antwortet nicht.',
  };
}

class PrinterException implements Exception {
  const PrinterException(this.problem);

  final PrintProblem problem;

  @override
  String toString() => 'PrinterException($problem)';
}

abstract interface class PrinterTransport {
  /// Schickt die Bytes. Wirft [PrinterException] mit einem [PrintProblem].
  Future<void> send(Uint8List bytes);

  /// Schickt eine Zustandsfrage und gibt das Antwort-Byte zurück. `null`, wenn
  /// der Drucker binnen 1 Sekunde nicht antwortet oder die Frage scheitert.
  Future<int?> status(List<int> request);

  /// Der Druckdienst beginnt einen Aufruf (Zustandsfragen und Senden), der
  /// höchstens [limit] dauern darf. Was danach noch käme, geht nicht mehr zum
  /// Drucker.
  void startCall(Duration limit);

  /// Der Druckdienst gibt den laufenden Aufruf auf (Limit abgelaufen). Offene
  /// oder später zustande kommende Verbindungen dieses Aufrufs werden
  /// geschlossen; danach darf nichts mehr zum Drucker gehen.
  void abandon();
}

abstract interface class ReceiptPrinter {
  /// Druckt den Bon. Mit [openDrawer] sind die ersten Befehle desselben
  /// Auftrags die für die Geldlade: ein Aufruf, eine Verbindung. Meldet der
  /// Drucker, dass er nicht drucken kann (Papier leer, Deckel offen), geht der
  /// Befehl für die Lade allein hinaus, und das Ergebnis ist das Problem des
  /// Druckers. Mit [recipient] wird der Bon als Rechnung an diesen Empfänger
  /// gedruckt ([layoutReceipt]).
  Future<PrintOutcome> printReceipt(
    Receipt receipt, {
    bool openDrawer = false,
    ReceiptRecipient? recipient,
  });
  Future<PrintOutcome> openDrawer();
  Future<PrintOutcome> testPrint();

  /// Druckt den Zettel "Angaben für FinanzOnline" ([layoutSetupFacts]).
  Future<PrintOutcome> printSetupFacts(SetupFacts facts);

  /// Druckt den Abschnitt eines verkauften Gutscheins ([layoutVoucher]):
  /// [soldAt] ist die Zeit des Verkaufs, [isTest] macht ihn zum
  /// Übungs-Gutschein. Öffnet nie die Lade.
  Future<PrintOutcome> printVoucher(
    SoldVoucher voucher, {
    required DateTime soldAt,
    required bool isTest,
  });

  /// Druckt den Tagesabschluss ([layoutDayReport]). Öffnet nie die Lade;
  /// [drawer] sagt nur, ob der Zettel die Lade ausweist.
  Future<PrintOutcome> printDayReport(
    DaySummary summary, {
    required String? registerName,
    required bool drawer,
  });

  /// Druckt die Abrechnung für einen Monat oder mehrere ([layoutPeriodReport]).
  Future<PrintOutcome> printPeriodReport(
    PeriodReport report, {
    required String? registerName,
  });

  /// Schickt fertige Druckdaten durch dieselbe Warteschlange wie die Bons:
  /// Rasterdaten (Küchenbon) und fertige Text-Aufträge (Zwischenrechnung,
  /// Allergenliste, mit `encodeEscPos` gebaut). Zeitlimit [rasterCallLimit].
  ///
  /// Der Auftrag steht ab dem Aufruf in der Warteschlange; [bytes] läuft erst,
  /// wenn er an der Reihe ist, und vor der Zustandsfrage. Liefert [bytes]
  /// leere Daten, geht nichts zum Drucker (auch keine Zustandsfrage), und das
  /// Ergebnis ist ok.
  Future<PrintOutcome> printRaster(Future<Uint8List> Function() bytes);
}

/// Höchstdauer eines ganzen Aufrufs (Zustandsfragen und Senden).
const printCallLimit = Duration(seconds: 5);

/// Höchstdauer eines Aufrufs mit Rasterdaten (Küchenbon): das Bild entsteht
/// im Aufruf und ist viel größer als ein Textbon.
const rasterCallLimit = Duration(seconds: 20);

class EscPosPrinter implements ReceiptPrinter {
  EscPosPrinter({
    required this.transport,
    required this.business,
    required this.columns,
    this.qrAsImage = false,
    required this.clock,
    required this.numberOfReceipt,
    this.limit = printCallLimit,
    this.rasterLimit = rasterCallLimit,
  });

  final PrinterTransport? transport;
  final BusinessInfo business;
  final int columns;

  /// QR-Code als Bild drucken (für Drucker ohne QR-Befehl).
  final bool qrAsImage;
  final Clock clock;

  /// Nummer des Bons mit dieser Id; `null`, wenn er nicht zu finden ist.
  final Future<int?> Function(String receiptId) numberOfReceipt;

  /// Höchstdauer eines Aufrufs; nur Tests setzen einen anderen Wert.
  final Duration limit;

  /// Höchstdauer eines Aufrufs von [printRaster]; nur Tests setzen einen
  /// anderen Wert.
  final Duration rasterLimit;

  @override
  Future<PrintOutcome> printReceipt(
    Receipt receipt, {
    bool openDrawer = false,
    ReceiptRecipient? recipient,
  }) => _run(
    checkStatus: true,
    openDrawer: openDrawer,
    bytes: () async {
      final voidsId = receipt.voidsReceiptId;
      int? voidedNumber;
      if (receipt.kind == ReceiptKind.voided && voidsId != null) {
        try {
          voidedNumber = await numberOfReceipt(voidsId);
        } catch (_) {
          voidedNumber = null; // ohne Nummer trotzdem drucken
        }
      }
      return encodeEscPos(
        [
          if (openDrawer) const PrintDrawerKick(),
          ...layoutReceipt(
            receipt,
            business,
            columns: columns,
            voidedNumber: voidedNumber,
            recipient: recipient,
          ),
        ],
        qrAsImage: qrAsImage,
        columns: columns,
      );
    },
  );

  @override
  Future<PrintOutcome> openDrawer() => _run(
    checkStatus: false,
    openDrawer: true,
    bytes: () async => encodeDrawerKick(),
  );

  @override
  Future<PrintOutcome> testPrint() => _run(
    checkStatus: true,
    bytes: () async =>
        encodeEscPos(layoutTestPrint(business, clock.now(), columns: columns)),
  );

  @override
  Future<PrintOutcome> printSetupFacts(SetupFacts facts) => _run(
    checkStatus: true,
    bytes: () async => encodeEscPos(
      layoutSetupFacts(facts, business, clock.now(), columns: columns),
    ),
  );

  @override
  Future<PrintOutcome> printVoucher(
    SoldVoucher voucher, {
    required DateTime soldAt,
    required bool isTest,
  }) => _run(
    checkStatus: true,
    bytes: () async => encodeEscPos(
      layoutVoucher(
        voucher,
        business,
        soldAt: soldAt,
        isTest: isTest,
        columns: columns,
      ),
      columns: columns,
    ),
  );

  @override
  Future<PrintOutcome> printDayReport(
    DaySummary summary, {
    required String? registerName,
    required bool drawer,
  }) => _run(
    checkStatus: true,
    bytes: () async => encodeEscPos(
      layoutDayReport(
        summary,
        business,
        registerName: registerName,
        drawer: drawer,
        printedAt: clock.now(),
        columns: columns,
      ),
      qrAsImage: qrAsImage,
      columns: columns,
    ),
  );

  @override
  Future<PrintOutcome> printPeriodReport(
    PeriodReport report, {
    required String? registerName,
  }) => _run(
    checkStatus: true,
    bytes: () async => encodeEscPos(
      layoutPeriodReport(
        report,
        business,
        registerName: registerName,
        printedAt: clock.now(),
        columns: columns,
        cancelledBefore: report.cancelledBefore,
      ),
      qrAsImage: qrAsImage,
      columns: columns,
    ),
  );

  @override
  Future<PrintOutcome> printRaster(Future<Uint8List> Function() bytes) => _run(
    checkStatus: true,
    dataFirst: true,
    limit: rasterLimit,
    bytes: bytes,
  );

  /// Ende des letzten Aufrufs. Das Limit gilt je Transport für einen Aufruf,
  /// darum läuft immer nur einer: der nächste beginnt, wenn der vorige zu Ende
  /// ist oder aufgegeben wurde.
  Future<void> _last = Future.value();

  /// [openDrawer]: Die Bytes enthalten den Befehl für die Lade; kann der
  /// Drucker nicht drucken, geht dieser Befehl allein hinaus.
  Future<PrintOutcome> _run({
    required bool checkStatus,
    bool openDrawer = false,
    bool dataFirst = false,
    Duration? limit,
    required Future<Uint8List> Function() bytes,
  }) {
    final previous = _last;
    final finished = Completer<void>();
    _last = finished.future;
    return previous
        .then(
          (_) => _runNow(
            checkStatus: checkStatus,
            openDrawer: openDrawer,
            dataFirst: dataFirst,
            limit: limit ?? this.limit,
            bytes: bytes,
          ),
        )
        .whenComplete(finished.complete);
  }

  Future<PrintOutcome> _runNow({
    required bool checkStatus,
    required bool openDrawer,
    required bool dataFirst,
    required Duration limit,
    required Future<Uint8List> Function() bytes,
  }) async {
    final transport = this.transport;
    if (transport == null) {
      return const PrintOutcome.failed(PrintProblem.notSetUp);
    }
    final call = _Call();
    try {
      transport.startCall(limit);
      return await _attempt(
        transport,
        call,
        checkStatus,
        openDrawer,
        dataFirst,
        bytes,
      ).timeout(
        limit,
        onTimeout: () {
          call.givenUp = true;
          transport.abandon();
          return const PrintOutcome.failed(PrintProblem.timeout);
        },
      );
    } on PrinterException catch (e) {
      return PrintOutcome.failed(e.problem);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// Nach dem Limit ([_Call.givenUp]) beginnt kein weiterer Schritt mehr:
  /// keine zweite Zustandsfrage und kein Senden.
  Future<PrintOutcome> _attempt(
    PrinterTransport transport,
    _Call call,
    bool checkStatus,
    bool openDrawer,
    bool dataFirst,
    Future<Uint8List> Function() bytes,
  ) async {
    // [dataFirst]: erst die Daten (beim Raster samt Zeichnen); sind sie leer,
    // gibt es nichts zu drucken und der Drucker wird gar nicht gefragt.
    final early = dataFirst ? await bytes() : null;
    if (call.givenUp) return const PrintOutcome.failed(PrintProblem.timeout);
    if (early != null && early.isEmpty) return const PrintOutcome.ok();
    if (checkStatus) {
      final problem = await _offlineProblem(transport, call);
      if (problem != null) {
        if (!openDrawer || call.givenUp) return PrintOutcome.failed(problem);
        // Die Lade geht trotzdem auf: das Rückgeld wartet nicht auf Papier.
        var sent = false;
        try {
          await transport.send(encodeDrawerKick());
          sent = !call.givenUp;
        } catch (_) {}
        return PrintOutcome.failed(problem, drawerSent: sent);
      }
    }
    final data = early ?? await bytes();
    if (call.givenUp) return const PrintOutcome.failed(PrintProblem.timeout);
    await transport.send(data);
    return PrintOutcome.ok(drawerSent: openDrawer);
  }

  /// Bit 3 (0x08) der Druckerstatus-Antwort heißt offline. Ein Fehler oder
  /// keine Antwort ist kein Grund, nicht zu drucken.
  Future<PrintProblem?> _offlineProblem(
    PrinterTransport transport,
    _Call call,
  ) async {
    try {
      final state = await transport.status(escposStatusPrinter);
      if (state == null || state & 0x08 == 0) return null;
      if (call.givenUp) return PrintProblem.timeout;
      final paper = await transport.status(escposStatusPaper);
      if (paper != null && paper & 0x60 != 0) return PrintProblem.paperOut;
      return PrintProblem.coverOpen;
    } catch (_) {
      return null;
    }
  }
}

/// Zustand eines einzelnen Druckaufrufs.
class _Call {
  bool givenUp = false;
}
