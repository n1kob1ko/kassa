// Provider für die Geräte der Kassa.

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;

import '../core/app_language.dart';
import '../data/providers.dart';
import '../data/settings_repository.dart';
import '../data/station_settings.dart';
import '../domain/kitchen_ticket.dart';
import '../domain/receipt.dart';
import '../domain/customer.dart';
import '../domain/day.dart';
import '../domain/period_report.dart';
import '../domain/station.dart';
import '../rksv/setup_facts.dart';
import 'card_terminal.dart';
import 'channel_transport.dart';
import 'kitchen_ticket_image.dart';
import 'mono_image.dart';
import 'network_transport.dart';
import 'printer.dart';
import 'printer_discovery.dart' show rawPrintPort;
import 'sumup_terminal.dart';

export 'internet.dart' show internetProvider;

/// Das Kartenterminal der Kassa.
final cardTerminalProvider = Provider<CardTerminal>((ref) => SumUpTerminal());

/// Der Stand des Kartenterminals (angemeldet oder nicht). Wer anmeldet oder
/// abmeldet, holt ihn mit `ref.invalidate` neu. Er wird auch neu geholt, wenn
/// die App wieder in den Vordergrund kommt: die Seiten von SumUp für Anmeldung
/// und Kartenleser sind eigene Android-Bildschirme über der App.
final cardStatusProvider = FutureProvider<CardTerminalStatus>((ref) {
  final observer = _ResumeObserver(ref.invalidateSelf);
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(observer));
  return ref.watch(cardTerminalProvider).status();
});

class _ResumeObserver with WidgetsBindingObserver {
  _ResumeObserver(this._onResumed);

  final VoidCallback _onResumed;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _onResumed();
  }
}

typedef TransportFactory = PrinterTransport? Function(
  RegisterSettings settings,
);

/// Baut den Transport zu den Einstellungen; `null`, wenn kein Drucker
/// eingerichtet ist.
final transportFactoryProvider = Provider<TransportFactory>(
  (ref) => (settings) {
    final address = settings.printerAddress?.trim();
    if (address == null || address.isEmpty) return null;
    return switch (settings.printerKind) {
      PrinterKind.network => NetworkTransport(address),
      PrinterKind.usb => ChannelTransport(PrinterKind.usb, address),
      PrinterKind.bluetooth => ChannelTransport(PrinterKind.bluetooth, address),
      PrinterKind.none => null,
    };
  },
);

/// Der Drucker folgt den Einstellungen und den Betriebsdaten. Solange eines
/// von beiden noch lädt, melden seine Aufrufe "nicht eingerichtet".
///
/// Er hört nur auf die Angaben des Bondruckers: in derselben Zeile der
/// Einstellungen steht der Entwurf des Bons, der sich bei jedem Verkauf
/// ändert, und ein neuer Drucker hätte eine neue, leere Warteschlange (der
/// Bon eines nächsten Verkaufs käme vor dem Küchenbon des vorigen).
final receiptPrinterProvider = Provider<ReceiptPrinter>((ref) {
  // Jedes Feld, das der Bau unten liest, muss hier stehen: sonst bliebe nach
  // einer Änderung der alte Drucker.
  final setup = ref.watch(
    settingsStreamProvider.select(
      (a) => switch (a.value) {
        null => null,
        final s => (
          s.printerKind,
          s.printerAddress,
          s.printerColumns,
          s.printerQrAsImage,
        ),
      },
    ),
  );
  final catalog = ref.watch(catalogStreamProvider).value;
  final settings = ref.read(settingsStreamProvider).value;
  if (setup == null || settings == null || catalog == null) {
    return const _NoPrinter();
  }
  final receipts = ref.watch(receiptRepositoryProvider);
  return EscPosPrinter(
    transport: ref.watch(transportFactoryProvider)(settings),
    business: catalog.business,
    columns: settings.printerColumns,
    qrAsImage: settings.printerQrAsImage,
    clock: ref.watch(clockProvider),
    numberOfReceipt: (id) async => (await receipts.byId(id)).number,
  );
});

/// Drucker für den Küchenbon: bei `receiptPrinter` der Bondrucker (dieselbe Instanz), bei `kitchenPrinter` ein
/// eigener mit dem Küchen-Transport, bei `off` null. Ist als Küchendrucker
/// derselbe Drucker gewählt wie als Bondrucker (gleiche Art, gleiche
/// Adresse), ist es ebenfalls der Bondrucker: eine Warteschlange, Bon und
/// Küchenbon gehen nie gleichzeitig hinaus.
///
/// Hört wie [receiptPrinterProvider] nur auf die eigenen Angaben und auf Art
/// und Adresse des Bondruckers (für den Vergleich).
final kitchenPrinterProvider = Provider<ReceiptPrinter?>((ref) {
  // Jedes Feld, das der Bau unten liest, muss hier stehen: sonst bliebe nach
  // einer Änderung der alte Drucker.
  final setup = ref.watch(
    settingsStreamProvider.select(
      (a) => switch (a.value) {
        null => null,
        final s => (
          s.kitchenMode,
          s.kitchenPrinterKind,
          s.kitchenPrinterAddress,
          s.kitchenPrinterColumns,
          s.printerKind,
          s.printerAddress,
        ),
      },
    ),
  );
  final settings = ref.read(settingsStreamProvider).value;
  if (setup == null || settings == null) return const _NoPrinter();
  switch (settings.kitchenMode) {
    case KitchenMode.off:
      return null;
    case KitchenMode.receiptPrinter:
      // Dieselbe Instanz: Bon und Küchenbon gehen durch eine Warteschlange.
      return ref.watch(receiptPrinterProvider);
    case KitchenMode.kitchenPrinter:
      if (kitchenSharesReceiptPrinter(settings)) {
        return ref.watch(receiptPrinterProvider);
      }
      // Ein Drucker je Gerät: eine Station am selben Gerät teilt die
      // Warteschlange. Ohne Adresse kein Transport, nie der des Bondruckers.
      return ref.watch(
        devicePrinterProvider((
          kind: settings.kitchenPrinterKind,
          address: settings.kitchenPrinterAddress?.trim() ?? '',
        )),
      );
  }
});

/// Ein Drucker je Gerät: gleiche Art und gleiche Adresse (in einer
/// Schreibweise, [printerDeviceAddress]) → dieselbe Instanz, dieselbe
/// Warteschlange. Ohne Adresse hat er
/// keinen Transport und meldet "nicht eingerichtet". Die Breite für Text
/// (Probedruck) kommt vom ersten Eintrag der Einstellungen mit diesem Gerät,
/// sonst 48; Zettel sind Bilder und brauchen sie nicht.
final ProviderFamily<ReceiptPrinter, ({PrinterKind kind, String address})>
devicePrinterProvider =
    Provider.family<ReceiptPrinter, ({PrinterKind kind, String address})>((
      ref,
      device,
    ) {
      final address = printerDeviceAddress(device.kind, device.address);
      if (address != device.address) {
        return ref.watch(
          devicePrinterProvider((kind: device.kind, address: address)),
        );
      }
      final columns = ref.watch(
        settingsStreamProvider.select(
          (a) => a.value == null ? null : _columnsAt(a.value!, device),
        ),
      );
      final catalog = ref.watch(catalogStreamProvider).value;
      final settings = ref.read(settingsStreamProvider).value;
      if (columns == null || settings == null || catalog == null) {
        return const _NoPrinter();
      }
      final transport = device.kind == PrinterKind.none || address.isEmpty
          ? null
          : ref.watch(transportFactoryProvider)(
              settings.copyWith(
                printerKind: device.kind,
                printerAddress: address,
              ),
            );
      return EscPosPrinter(
        transport: transport,
        business: catalog.business,
        columns: columns,
        clock: ref.watch(clockProvider),
        numberOfReceipt: (_) async => null,
      );
    });

int _columnsAt(
  RegisterSettings s,
  ({PrinterKind kind, String address}) device,
) {
  bool same(PrinterKind kind, String? address) =>
      kind == device.kind &&
      printerDeviceAddress(kind, address) == device.address;
  if (s.kitchenMode == KitchenMode.kitchenPrinter &&
      same(s.kitchenPrinterKind, s.kitchenPrinterAddress)) {
    return s.kitchenPrinterColumns;
  }
  for (final st in s.stations) {
    if (st.ownPrinter && same(st.printerKind, st.printerAddress)) {
      return st.printerColumns;
    }
  }
  return 48;
}

/// Der Drucker einer Station. `null`: Sie druckt nicht (Küche auf "Aus",
/// Station gibt es nicht). Die Küche: [kitchenPrinterProvider]. Eine weitere
/// Station: am Bondrucker, oder mit eigenem Drucker gleicher Art und Adresse
/// wie der Bondrucker, der Bondrucker; sonst [devicePrinterProvider]. Eigener
/// Drucker ohne Adresse: Der Druck endet mit `notSetUp`.
final stationPrinterProvider = Provider.family<ReceiptPrinter?, String>((
  ref,
  station,
) {
  if (station == kitchenStation) return ref.watch(kitchenPrinterProvider);
  // Jedes Feld, das der Bau unten liest, muss hier stehen.
  final setup = ref.watch(
    settingsStreamProvider.select(
      (a) => switch (a.value) {
        null => null,
        final s => (s.station(station), s.printerKind, s.printerAddress),
      },
    ),
  );
  final settings = ref.read(settingsStreamProvider).value;
  if (setup == null || settings == null) return const _NoPrinter();
  final st = settings.station(station);
  if (st == null) return null;
  if (stationSharesReceiptPrinter(settings, station)) {
    return ref.watch(receiptPrinterProvider);
  }
  return ref.watch(
    devicePrinterProvider((
      kind: st.printerKind,
      address: st.printerAddress?.trim() ?? '',
    )),
  );
});

/// Der Zettel der Station [station] geht durch die Warteschlange des
/// Bondruckers: die Küche wie [kitchenSharesReceiptPrinter]; eine weitere
/// Station "Am Bondrucker", oder mit eigenem Drucker gleicher Art und
/// Adresse (ohne Leerzeichen am Rand) wie der Bondrucker.
bool stationSharesReceiptPrinter(RegisterSettings s, String station) {
  if (station == kitchenStation) return kitchenSharesReceiptPrinter(s);
  final st = s.station(station);
  if (st == null) return false;
  if (!st.ownPrinter) return true;
  final address = printerDeviceAddress(st.printerKind, st.printerAddress);
  return st.printerKind != PrinterKind.none &&
      address.isNotEmpty &&
      st.printerKind == s.printerKind &&
      address == printerDeviceAddress(s.printerKind, s.printerAddress);
}

/// Die Adresse eines Druckers in einer Schreibweise, für den Vergleich und
/// als Schlüssel von [devicePrinterProvider]: ohne Leerzeichen am Rand, bei
/// einem Netzdrucker ohne den Vorgabe-Port ("192.168.0.50:9100" ist
/// "192.168.0.50", die Verbindung ist dieselbe). So hat ein Drucker in zwei
/// Schreibweisen eine Warteschlange.
String printerDeviceAddress(PrinterKind kind, String? address) {
  final trimmed = address?.trim() ?? '';
  const suffix = ':$rawPrintPort';
  if (kind != PrinterKind.network || !trimmed.endsWith(suffix)) return trimmed;
  final host = trimmed.substring(0, trimmed.length - suffix.length).trim();
  // Ein Doppelpunkt im Rest: keine Adresse der Form "host:port".
  return host.isEmpty || host.contains(':') ? trimmed : host;
}

/// Die Breite des Zettels der Station: am Bondrucker die des Bondruckers,
/// sonst die ihres eigenen Druckers.
int stationColumns(RegisterSettings s, String station) {
  if (station == kitchenStation) {
    return s.kitchenMode == KitchenMode.receiptPrinter
        ? s.printerColumns
        : s.kitchenPrinterColumns;
  }
  final st = s.station(station);
  return st == null || !st.ownPrinter ? s.printerColumns : st.printerColumns;
}

/// Der Küchenbon geht durch die Warteschlange des Bondruckers: bei "Am
/// Bondrucker", und bei "Am Küchendrucker", wenn dort derselbe Drucker
/// gewählt ist (gleiche Art, gleiche Adresse in einer Schreibweise,
/// [printerDeviceAddress]: "192.168.0.50" und "192.168.0.50:9100" sind ein
/// Gerät).
bool kitchenSharesReceiptPrinter(RegisterSettings settings) {
  switch (settings.kitchenMode) {
    case KitchenMode.off:
      return false;
    case KitchenMode.receiptPrinter:
      return true;
    case KitchenMode.kitchenPrinter:
      final kind = settings.kitchenPrinterKind;
      final address = printerDeviceAddress(
        kind,
        settings.kitchenPrinterAddress,
      );
      final receipt = printerDeviceAddress(
        settings.printerKind,
        settings.printerAddress,
      );
      return kind != PrinterKind.none &&
          address.isNotEmpty &&
          kind == settings.printerKind &&
          address == receipt;
  }
}

/// Zeichnet den Küchenbon als Bild; Tests setzen einen falschen Zeichner ein
/// (das echte Zeichnen braucht `dart:ui` und echte Zeit).
typedef KitchenImageRenderer = Future<MonoImage> Function(
  KitchenTicket, {
  required int widthDots,
});

final kitchenImageRendererProvider = Provider<KitchenImageRenderer>(
  (ref) => renderKitchenTicket,
);

class _NoPrinter implements ReceiptPrinter {
  const _NoPrinter();

  static const _outcome = PrintOutcome.failed(PrintProblem.notSetUp);

  @override
  Future<PrintOutcome> printReceipt(
    Receipt receipt, {
    bool openDrawer = false,
    ReceiptRecipient? recipient,
  }) async => _outcome;

  @override
  Future<PrintOutcome> openDrawer() async => _outcome;

  @override
  Future<PrintOutcome> testPrint() async => _outcome;

  @override
  Future<PrintOutcome> printSetupFacts(SetupFacts facts) async => _outcome;

  @override
  Future<PrintOutcome> printVoucher(
    SoldVoucher voucher, {
    required DateTime soldAt,
    required bool isTest,
  }) async => _outcome;

  @override
  Future<PrintOutcome> printDayReport(
    DaySummary summary, {
    required String? registerName,
    required bool drawer,
  }) async => _outcome;

  @override
  Future<PrintOutcome> printPeriodReport(
    PeriodReport report, {
    required String? registerName,
  }) async => _outcome;

  @override
  Future<PrintOutcome> printRaster(Future<Uint8List> Function() bytes) async =>
      _outcome;
}
