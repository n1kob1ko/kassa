// "Zwischenrechnung" in der Bestellung (Spec 5.7): am Bondrucker drucken und
// erst danach ins Protokoll eintragen.

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart' show PrinterKind;
import '../../devices/device_providers.dart' show receiptPrinterProvider;
import '../../devices/escpos.dart';
import '../../devices/printer.dart';
import '../../domain/interim_layout.dart';
import '../../domain/order.dart';
import '../../domain/staff.dart';

/// Der Druck ist gelungen (der Zettel ist beim Gast), aber der Eintrag ins
/// Protokoll ist gescheitert: die Kachel zeigt keine Zwischenrechnung.
class InterimNotRecordedException implements Exception {
  const InterimNotRecordedException(this.cause);

  final Object cause;

  @override
  String toString() => 'InterimNotRecordedException($cause)';
}

/// Druckt die Zwischenrechnung einer Bestellung am Bondrucker.
class InterimPrint {
  InterimPrint(this._ref);

  final Ref _ref;

  /// Die Drucke, die gerade laufen, je Bestellung.
  final Map<String, Future<PrintOutcome>> _running = {};

  /// Die Bestellungen, für die gerade ein Druck läuft. Anders als der Stand
  /// eines Bildschirms überlebt das dessen Wechsel: ein neuer Bildschirm für
  /// dieselbe Bestellung sieht, dass noch gedruckt wird, und erfährt, wann es
  /// zu Ende ist (gelungen, gescheitert oder nach der Frist des Druckers).
  final ValueNotifier<Set<String>> printingOrders = ValueNotifier(const {});

  /// Läuft gerade ein Druck für [orderId]?
  bool printing(String orderId) => _running.containsKey(orderId);

  void _publish() => printingOrders.value = {..._running.keys};

  /// Druckt die Zwischenrechnung der Bestellung [orderId], wie sie jetzt
  /// gespeichert ist, und trägt sie nur nach gelungenem Druck ins Protokoll
  /// ein (mit [staff] und der offenen Summe). Ohne Bondrucker:
  /// [PrintProblem.notSetUp], ohne Druck. Scheitert der Druck, kommt sein
  /// Ergebnis zurück, und nichts ist eingetragen. Scheitert nach dem Druck
  /// der Eintrag: [InterimNotRecordedException]. Ist die Bestellung weg, zu
  /// Ende, gesperrt oder ohne Offenes: [StateError], nichts gedruckt.
  ///
  /// Läuft für die Bestellung schon ein Druck, kommt dessen Ergebnis zurück;
  /// es druckt nicht noch einmal.
  Future<PrintOutcome> print(String orderId, {required Staff staff}) {
    final running = _running[orderId];
    if (running != null) return running;
    final job = _print(orderId, staff);
    _running[orderId] = job;
    _publish();
    job
        .whenComplete(() {
          _running.remove(orderId);
          _publish();
        })
        .ignore();
    return job;
  }

  Future<PrintOutcome> _print(String orderId, Staff staff) async {
    final settings = await _ref.read(settingsRepositoryProvider).current();
    if (settings.printerKind == PrinterKind.none) {
      return const PrintOutcome.failed(PrintProblem.notSetUp);
    }
    final orders = _ref.read(orderRepositoryProvider);
    final order = await orders.find(orderId);
    if (order == null ||
        order.state != OrderState.open ||
        order.isLocked ||
        !order.hasOpen) {
      throw StateError('Bestellung $orderId hat nichts Offenes');
    }
    final catalog = await _ref.read(catalogRepositoryProvider).current();
    if (catalog == null) throw StateError('Keine Speisekarte');
    final columns = settings.printerColumns;
    final printedAt = _ref.read(clockProvider).now();
    // Der Bondrucker hat keinen eigenen Auftrag für diesen Zettel: er geht
    // als fertige Druckdaten durch dieselbe Warteschlange wie Bon und
    // Küchenbon ([ReceiptPrinter.printRaster] schickt die Bytes, wie sie
    // sind).
    final outcome = await _ref
        .read(receiptPrinterProvider)
        .printRaster(
          () async => encodeEscPos(
            layoutInterimBill(
              order,
              business: catalog.business,
              columns: columns,
              printedAt: printedAt,
            ),
            columns: columns,
          ),
        );
    if (!outcome.ok) return outcome;
    try {
      await orders.recordInterim(orderId, staff: staff);
    } catch (e) {
      throw InterimNotRecordedException(e);
    }
    return outcome;
  }
}

final interimPrintProvider = Provider<InterimPrint>(InterimPrint.new);
