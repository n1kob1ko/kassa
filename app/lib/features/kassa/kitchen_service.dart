// Der Küchenbon: aus dem gespeicherten Bon den Zettel bauen, zeichnen und als
// Raster an den Drucker der Küche schicken. Wirft nie und schreibt nichts in
// die Datenbank; der Verkauf wartet nicht darauf.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_language.dart';
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../devices/device_providers.dart';
import '../../devices/escpos.dart';
import '../../devices/printer.dart';
import '../../domain/catalog.dart';
import '../../domain/kitchen_ticket.dart';
import '../../domain/receipt.dart';
import '../../domain/station.dart';
import '../../ui/kitchen_texts.dart';

/// Die Ergebnisse der weiteren Stationen: nur Stationen, die einen Zettel
/// bekamen (der Station ohne Zeile im Bon fehlt der Eintrag).
typedef StationOutcomes = Map<String, PrintOutcome>;

/// Das Ergebnis der Küche und der weiteren Stationen eines Bons als eines:
/// [outcome] ist das erste gescheiterte (die Küche zuerst, dann die übrigen
/// Stationen in ihrer Reihenfolge), sonst das erste gedruckte, sonst `null`
/// (für nichts war ein Zettel fällig); [failed] sind die Stationen, deren
/// Zettel fehlt.
({PrintOutcome? outcome, Set<String> failed}) combineKitchenOutcomes(
  PrintOutcome? kitchen,
  StationOutcomes extra,
) {
  final all = <String, PrintOutcome>{
    kitchenStation: ?kitchen,
    for (final key in extra.keys.toList()..sort(compareStations))
      key: extra[key]!,
  };
  final failed = {
    for (final e in all.entries)
      if (!e.value.ok) e.key,
  };
  final first = failed.isEmpty ? null : all[failed.first];
  return (outcome: first ?? all.values.firstOrNull, failed: failed);
}

/// Der Küchenmodus, nach dem der Grund eines Fehlers erklärt wird: nur wenn
/// die Küche selbst gescheitert ist (oder nichts bekannt), sonst nicht ("Kein
/// Küchendrucker eingerichtet" sagt nichts über die Bar).
KitchenMode kitchenModeFor(Set<String> failed, KitchenMode mode) =>
    failed.isEmpty || failed.contains(kitchenStation)
    ? mode
    : KitchenMode.receiptPrinter;

class KitchenService {
  KitchenService(this._ref);

  final Ref _ref;

  /// `null`: für diesen Bon ist kein Küchenbon fällig (aus, Sonderbeleg, keine Zeile für die Küche).
  Future<PrintOutcome?> printFor(Receipt receipt, {bool copy = false}) async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).current();
      return await _queue(receipt, settings, copy: copy);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// Wie [printFor], für den Verkauf mit dessen [settings]: der Auftrag steht
  /// beim Zurückkehren schon in der Warteschlange des Druckers (am Bondrucker
  /// direkt hinter dem Bon, vor dem Bon eines nächsten Verkaufs). Ob etwas
  /// für die Küche dabei ist, steht erst nach dem Lesen der Datenbank fest:
  /// ist es nichts, ist das Ergebnis `null`, und der Auftrag geht leer durch
  /// die Warteschlange, ohne den Drucker zu fragen.
  Future<PrintOutcome?> printForSale(
    Receipt receipt,
    RegisterSettings settings,
  ) {
    try {
      return _queue(receipt, settings, copy: false);
    } catch (_) {
      return Future.value(const PrintOutcome.failed(PrintProblem.unreachable));
    }
  }

  /// Bis zum Einreihen ohne `await`. Das Lesen der Datenbank beginnt sofort,
  /// neben der Warteschlange; Zeichnen und Umsetzen laufen im Druckaufruf.
  Future<PrintOutcome?> _queue(
    Receipt receipt,
    RegisterSettings settings, {
    required bool copy,
  }) {
    if (settings.kitchenMode == KitchenMode.off) return Future.value();
    if (receipt.kind != ReceiptKind.sale &&
        receipt.kind != ReceiptKind.voided) {
      return Future.value();
    }
    final ticket = _ticket(receipt, settings, copy: copy);
    // Wirft das Einreihen, wartet niemand mehr auf den Zettel: sein Fehler
    // gilt trotzdem als behandelt. Wer ihn später abwartet, bekommt ihn.
    ticket.ignore();
    final job = _enqueue(ticket, settings);
    return _outcome(ticket, job);
  }

  Future<KitchenTicket?> _ticket(
    Receipt receipt,
    RegisterSettings settings, {
    required bool copy,
  }) async {
    final language = settings.kitchenLanguage;
    return buildKitchenTicket(
      receipt,
      language: language,
      texts: kitchenTextsFor(language),
      dictionary: await _ref.read(translationRepositoryProvider).current(),
      categoryOfItem: await _ref
          .read(catalogRepositoryProvider)
          .categoryOfItems(),
      skipCategories: settings.kitchenSkipCategories,
      copy: copy,
      voidedNumber: await _voidedNumber(receipt),
      // Mit weiteren Stationen bekommt die Küche nur ihre Kategorien; ohne
      // sie bleibt es bei der Rechnung von 1.13.0.
      routing: settings.hasExtraStations ? settings.routing : null,
    );
  }

  /// Reiht ohne `await` je weiterer Station einen Küchenbon zum Bon [receipt]
  /// ein (nie für die Küche); die Küche druckt [printForSale]. Die weiteren
  /// Stationen drucken auch, wenn die Küche auf "Aus" steht. [atReceiptPrinter]:
  /// nur die Stationen in der Warteschlange des Bondruckers (`true`), nur die
  /// anderen (`false`), alle (`null`). [only]: nur diese Stationen.
  /// Das Ergebnis enthält nur Stationen, die einen Zettel bekamen. Wirft nie.
  Future<StationOutcomes> queueExtraStations(
    Receipt receipt,
    RegisterSettings settings, {
    bool? atReceiptPrinter,
    Set<String>? only,
    bool copy = false,
  }) {
    final stations = <String>[
      for (final s in settings.stations)
        if ((only == null || only.contains(s.key)) &&
            (atReceiptPrinter == null ||
                stationSharesReceiptPrinter(settings, s.key) ==
                    atReceiptPrinter))
          s.key,
    ];
    const failed = PrintOutcome.failed(PrintProblem.unreachable);
    try {
      if (stations.isEmpty ||
          (receipt.kind != ReceiptKind.sale &&
              receipt.kind != ReceiptKind.voided)) {
        return Future.value(const {});
      }
      final voidedNumber = _voidedNumber(receipt);
      final jobs = <String, Future<PrintOutcome?>>{};
      for (final station in stations) {
        final ticket = _stationTicket(
          receipt,
          settings,
          station,
          copy: copy,
          voidedNumber: voidedNumber,
        );
        ticket.ignore();
        jobs[station] = _outcome(
          ticket,
          _enqueue(ticket, settings, station: station),
        );
      }
      return _collect(jobs);
    } catch (_) {
      return Future.value({for (final s in stations) s: failed});
    }
  }

  /// Wie [queueExtraStations] mit den Einstellungen von jetzt (für den
  /// Nachdruck). Wirft nie.
  Future<StationOutcomes> printExtraStations(
    Receipt receipt, {
    bool copy = false,
    Set<String>? only,
  }) async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).current();
      return await queueExtraStations(
        receipt,
        settings,
        only: only,
        copy: copy,
      );
    } catch (_) {
      return {
        for (final s in only ?? const <String>{})
          s: const PrintOutcome.failed(PrintProblem.unreachable),
      };
    }
  }

  Future<StationOutcomes> _collect(
    Map<String, Future<PrintOutcome?>> jobs,
  ) async {
    final done = <String, PrintOutcome>{};
    await Future.wait([
      for (final e in jobs.entries)
        e.value.then((o) {
          if (o != null) done[e.key] = o;
        }),
    ]);
    return {for (final k in jobs.keys) k: ?done[k]};
  }

  Future<KitchenTicket?> _stationTicket(
    Receipt receipt,
    RegisterSettings settings,
    String station, {
    required bool copy,
    required Future<int?> voidedNumber,
  }) async {
    final language = settings.stationLanguage(station);
    return buildKitchenTicket(
      receipt,
      language: language,
      texts: kitchenTextsFor(language),
      dictionary: await _ref.read(translationRepositoryProvider).current(),
      categoryOfItem: await _ref
          .read(catalogRepositoryProvider)
          .categoryOfItems(),
      skipCategories: settings.kitchenSkipCategories,
      copy: copy,
      voidedNumber: await voidedNumber,
      routing: settings.routing,
      station: station,
    );
  }

  /// `null`, wenn kein Zettel fällig ist, sonst das Ergebnis des Drucks.
  Future<PrintOutcome?> _outcome(
    Future<KitchenTicket?> ticket,
    Future<PrintOutcome> job,
  ) async {
    // Ein Fehler des Auftrags gilt als behandelt, auch wenn nach einem leeren
    // Zettel niemand mehr auf ihn wartet.
    unawaited(job.then<void>((_) {}, onError: (Object _) {}));
    try {
      if (await ticket == null) return null;
      return await job;
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// Druckt einen fertigen Zettel (einer Bestellung) mit [settings]. Wirft
  /// nie: jeder Fehler ist ein `failed`.
  Future<PrintOutcome> printTicket(
    KitchenTicket ticket,
    RegisterSettings settings,
  ) async {
    try {
      return await _enqueue(Future.value(ticket), settings);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// Wie [printTicket], für jede Station (auch die Küche): der Zettel geht an
  /// den Drucker von [station]. Wirft nie.
  Future<PrintOutcome> printStationTicket(
    KitchenTicket ticket,
    RegisterSettings settings,
    String station,
  ) async {
    try {
      return await _enqueue(Future.value(ticket), settings, station: station);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// Wie [printSample], für die Station [station]: Titel und Sprache der
  /// Station, nur Artikel ihrer Kategorien. Druckt die Station nicht (Küche
  /// auf "Aus", Station gibt es nicht), ist es `notSetUp`.
  Future<PrintOutcome> printStationSample(String station) async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).current();
      if (!settings.printingStations.contains(station)) {
        return const PrintOutcome.failed(PrintProblem.notSetUp);
      }
      final language = settings.stationLanguage(station);
      final catalog =
          await _ref.read(catalogRepositoryProvider).current() ??
          const Catalog(
            business: BusinessInfo(name: ''),
            categories: [],
            items: [],
            templates: [],
          );
      final ticket = sampleKitchenTicket(
        catalog,
        language: language,
        texts: kitchenTextsFor(language),
        dictionary: await _ref.read(translationRepositoryProvider).current(),
        skipCategories: settings.kitchenSkipCategories,
        now: _ref.read(clockProvider).now(),
        routing: settings.routing,
        station: station,
      );
      return await _enqueue(Future.value(ticket), settings, station: station);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// Druckt den Beispiel-Küchenbon der Vorschau am gewählten Drucker; bei
  /// "Aus" `notSetUp`.
  Future<PrintOutcome> printSample() async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).current();
      if (settings.kitchenMode == KitchenMode.off) {
        return const PrintOutcome.failed(PrintProblem.notSetUp);
      }
      final language = settings.kitchenLanguage;
      final catalog =
          await _ref.read(catalogRepositoryProvider).current() ??
          const Catalog(
            business: BusinessInfo(name: ''),
            categories: [],
            items: [],
            templates: [],
          );
      final ticket = sampleKitchenTicket(
        catalog,
        language: language,
        texts: kitchenTextsFor(language),
        dictionary: await _ref.read(translationRepositoryProvider).current(),
        skipCategories: settings.kitchenSkipCategories,
        now: _ref.read(clockProvider).now(),
      );
      return await _enqueue(Future.value(ticket), settings);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// Die Nummer des stornierten Bons; ohne sie trägt der Zettel die eigene.
  Future<int?> _voidedNumber(Receipt receipt) async {
    final voidsId = receipt.voidsReceiptId;
    if (receipt.kind != ReceiptKind.voided || voidsId == null) return null;
    try {
      return (await _ref.read(receiptRepositoryProvider).byId(voidsId)).number;
    } catch (_) {
      return null;
    }
  }

  /// Reiht den Druck ohne `await` ein. Zeichnen und Umsetzen laufen im
  /// Druckaufruf und zählen zu seinem Limit; ist kein Zettel fällig, sind die
  /// Daten leer und nichts geht zum Drucker.
  Future<PrintOutcome> _enqueue(
    Future<KitchenTicket?> ticket,
    RegisterSettings settings, {
    String station = kitchenStation,
  }) {
    const notSetUp = PrintOutcome.failed(PrintProblem.notSetUp);
    final PrinterKind kind;
    if (station == kitchenStation) {
      kind = settings.kitchenMode == KitchenMode.receiptPrinter
          ? settings.printerKind
          : settings.kitchenPrinterKind;
    } else {
      final extra = settings.station(station);
      if (extra == null) return Future.value(notSetUp);
      kind = extra.ownPrinter ? extra.printerKind : settings.printerKind;
    }
    final columns = stationColumns(settings, station);
    if (kind == PrinterKind.none) return Future.value(notSetUp);
    final printer = station == kitchenStation
        ? _ref.read(kitchenPrinterProvider)
        : _ref.read(stationPrinterProvider(station));
    if (printer == null) return Future.value(notSetUp);
    final render = _ref.read(kitchenImageRendererProvider);
    return printer.printRaster(() async {
      final t = await ticket;
      if (t == null) return Uint8List(0);
      return encodeRasterTicket(await render(t, widthDots: columns * 12));
    });
  }
}

final kitchenServiceProvider = Provider<KitchenService>(KitchenService.new);
