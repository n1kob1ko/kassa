// Der Küchenzettel einer Bestellung (Runde, Storno, Tischwechsel): aus dem
// gespeicherten Zettel und dem Protokoll den Ausdruck bauen, genau einmal
// drucken und das Ergebnis festhalten. Nichts druckt von selbst ein zweites
// Mal: ein Zettel im Zustand "wartet" ohne laufenden Druck (nach einem
// Neustart) zeigt sich als "Küchenbon fehlt" und wartet auf ein Tippen.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/kitchen_slip_repository.dart';
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../devices/printer.dart';
import '../../domain/kitchen_ticket.dart';
import '../../domain/order.dart';
import '../../domain/station.dart';
import '../../ui/kitchen_texts.dart';
import '../kassa/kitchen_service.dart';

/// Die Zettel, die gerade gedruckt werden.
class PrintingSlips extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void begin(String slipId) => state = {...state, slipId};

  void end(String slipId) => state = {...state}..remove(slipId);
}

final printingSlipsProvider = NotifierProvider<PrintingSlips, Set<String>>(
  PrintingSlips.new,
);

class OrderKitchen {
  OrderKitchen(this._ref);

  final Ref _ref;

  /// Läuft der Druck dieses Zettels gerade?
  bool isPrinting(String slipId) =>
      _ref.read(printingSlipsProvider).contains(slipId);

  /// Baut den Zettel [slipId] aus der Datenbank, druckt ihn und schreibt
  /// `printed` oder `failed`. `null`: es gab nichts zu drucken (Zettel
  /// unbekannt, schon gedruckt, ausgeblendet, oder sein Druck läuft schon).
  /// Wirft nie: jeder Fehler endet als `failed`.
  Future<PrintOutcome?> printSlip(String slipId) async {
    // Ohne `await` vor dem Merken: ein zweiter Aufruf sieht es sofort.
    if (isPrinting(slipId)) return null;
    _ref.read(printingSlipsProvider.notifier).begin(slipId);
    try {
      final slips = _ref.read(kitchenSlipRepositoryProvider);
      final slip = await slips.find(slipId);
      if (slip == null ||
          slip.state == KitchenSlipState.printed ||
          slip.state == KitchenSlipState.hidden) {
        return null;
      }
      final PrintOutcome? outcome;
      try {
        outcome = await _print(slip);
      } catch (_) {
        return await _finish(
          slips,
          slipId,
          const PrintOutcome.failed(PrintProblem.unreachable),
        );
      }
      if (outcome == null) {
        // Es gibt für die Küche nichts auf diesem Zettel: kein Hinweis.
        await slips.setState(slipId, KitchenSlipState.hidden);
        return null;
      }
      return await _finish(slips, slipId, outcome);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    } finally {
      _ref.read(printingSlipsProvider.notifier).end(slipId);
    }
  }

  /// Druckt jeden Zettel des Eintrags [eventSeq], der noch `pending` ist,
  /// jeden an seinem Drucker (über [printSlip]). Die Drucke laufen neben
  /// einander; wer sich einen Drucker teilt, teilt sich seine Warteschlange.
  /// Schlüssel: die Station; Zettel ohne Ergebnis (nichts zu drucken, Druck
  /// läuft schon) fehlen. Wirft nie.
  Future<Map<String, PrintOutcome>> printEvent(
    String orderId,
    int eventSeq,
  ) async {
    final out = <String, PrintOutcome>{};
    try {
      final slips = _ref.read(kitchenSlipRepositoryProvider);
      final all = await slips.forEvent(orderId, eventSeq);
      await Future.wait([
        for (final slip in all)
          if (slip.state == KitchenSlipState.pending)
            () async {
              // Der Stand von eben kann veraltet sein: hat inzwischen ein
              // anderer Aufruf diesen Zettel gedruckt oder ist er gescheitert,
              // druckt er nicht von selbst noch einmal (dafür gibt es
              // "Drucken").
              final fresh = await slips.find(slip.id);
              if (fresh == null || fresh.state != KitchenSlipState.pending) {
                return;
              }
              final o = await printSlip(slip.id);
              if (o != null) out[slip.station] = o;
            }(),
      ]);
    } catch (_) {
      // Was fertig ist, bleibt im Ergebnis.
    }
    return out;
  }

  /// Druckt die Runde [round] noch einmal mit "KOPIE", an jeder Station der
  /// Runde, die druckt (die Küche zuerst). Ändert keinen Zustand und
  /// schreibt nichts. `null`: die Runde hat nichts für eine druckende
  /// Station. Ergebnis: alle gut, dann gut, sonst der erste Fehler. Wirft
  /// nie.
  Future<PrintOutcome?> reprintRound(String orderId, int round) async =>
      (await _reprint(orderId, round))?.outcome;

  /// Wie reprintRound, sagt aber dazu, an welcher Station der erste Fehler
  /// war (null, wenn alles gut ging oder keine Station druckt).
  Future<({PrintOutcome outcome, String? station})?> reprintRoundAt(
    String orderId,
    int round,
  ) => _reprint(orderId, round);

  /// [reprintRound] und [reprintRoundAt]: das Ergebnis und die Station des
  /// ersten Fehlers (in der Reihenfolge von [compareStations]).
  Future<({PrintOutcome outcome, String? station})?> _reprint(
    String orderId,
    int round,
  ) async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).current();
      final printing = settings.printingStations;
      if (printing.isEmpty) {
        return (
          outcome: const PrintOutcome.failed(PrintProblem.notSetUp),
          station: null,
        );
      }
      final orders = _ref.read(orderRepositoryProvider);
      final order = await orders.find(orderId);
      if (order == null) return null;
      OrderRound? found;
      for (final r in order.rounds) {
        if (r.number == round) found = r;
      }
      if (found == null) return null;
      var courseCalledThen = 1;
      for (final e in await orders.events(orderId)) {
        if (e.kind == OrderEventKind.round && e.details['round'] == round) {
          final c = e.details['courseCalled'];
          if (c is int) courseCalledThen = c;
        }
      }
      final stations = {
        for (final l in order.lines)
          if (l.round == round && printing.contains(l.station)) l.station,
      }.toList()..sort(compareStations);
      final dictionary = await _ref
          .read(translationRepositoryProvider)
          .current();
      final service = _ref.read(kitchenServiceProvider);
      final jobs = <Future<PrintOutcome>>[];
      final sent = <String>[];
      for (final station in stations) {
        final language = settings.stationLanguage(station);
        final ticket = buildRoundTicket(
          order,
          round,
          language: language,
          texts: kitchenTextsFor(language),
          dictionary: dictionary,
          time: found.at,
          staffName: found.staffName,
          copy: true,
          station: station,
          courseCalledThen: courseCalledThen,
        );
        if (ticket == null) continue;
        jobs.add(_send(service, ticket, settings, station));
        sent.add(station);
      }
      if (jobs.isEmpty) return null;
      final results = await Future.wait(jobs);
      for (var i = 0; i < results.length; i++) {
        if (!results[i].ok) return (outcome: results[i], station: sent[i]);
      }
      return (outcome: results.first, station: null);
    } catch (_) {
      return (
        outcome: const PrintOutcome.failed(PrintProblem.unreachable),
        station: null,
      );
    }
  }

  /// Die Küche über `printTicket` (so fangen es die Ersatz-Dienste der Tests
  /// wie bisher ab), jede weitere Station über `printStationTicket`.
  Future<PrintOutcome> _send(
    KitchenService service,
    KitchenTicket ticket,
    RegisterSettings settings,
    String station,
  ) => station == kitchenStation
      ? service.printTicket(ticket, settings)
      : service.printStationTicket(ticket, settings, station);

  /// Blendet den Hinweis "Küchenbon fehlt" dieses Zettels aus. Ein gedruckter
  /// Zettel bleibt gedruckt.
  Future<void> hide(String slipId) async {
    final slips = _ref.read(kitchenSlipRepositoryProvider);
    final slip = await slips.find(slipId);
    if (slip == null ||
        slip.state == KitchenSlipState.printed ||
        slip.state == KitchenSlipState.hidden) {
      return;
    }
    await slips.setState(slipId, KitchenSlipState.hidden);
  }

  Future<PrintOutcome> _finish(
    KitchenSlipRepository slips,
    String slipId,
    PrintOutcome outcome,
  ) async {
    await slips.setState(
      slipId,
      outcome.ok ? KitchenSlipState.printed : KitchenSlipState.failed,
    );
    return outcome;
  }

  /// Druckt [slip]; `null`, wenn der Zettel keine Zeile für die Küche hat.
  Future<PrintOutcome?> _print(KitchenSlip slip) async {
    final settings = await _ref.read(settingsRepositoryProvider).current();
    // Druckt die Station nicht (Küche auf "Aus", Station entfernt): wie bei
    // "Aus" heute.
    if (!settings.printingStations.contains(slip.station)) {
      return const PrintOutcome.failed(PrintProblem.notSetUp);
    }
    final ticket = await _ticketOf(slip, settings);
    if (ticket == null) return null;
    return _send(
      _ref.read(kitchenServiceProvider),
      ticket,
      settings,
      slip.station,
    );
  }

  Future<KitchenTicket?> _ticketOf(
    KitchenSlip slip,
    RegisterSettings settings,
  ) async {
    final orders = _ref.read(orderRepositoryProvider);
    final order = await orders.find(slip.orderId);
    if (order == null) throw StateError('Bestellung fehlt');
    final events = await orders.events(slip.orderId);
    final index = events.indexWhere((e) => e.seq == slip.eventSeq);
    if (index < 0) throw StateError('Eintrag im Protokoll fehlt');
    final event = events[index];
    final language = settings.stationLanguage(slip.station);
    final texts = kitchenTextsFor(language);
    final dictionary = await _ref.read(translationRepositoryProvider).current();

    switch (slip.kind) {
      case KitchenSlipKind.round:
        final round = event.details['round'];
        if (round is! int) throw StateError('Runde fehlt im Protokoll');
        return buildRoundTicket(
          order,
          round,
          language: language,
          texts: texts,
          dictionary: dictionary,
          time: event.at,
          staffName: event.staffName,
          station: slip.station,
          courseCalledThen: switch (event.details['courseCalled']) {
            final int c => c,
            _ => 1,
          },
        );
      case KitchenSlipKind.cancel:
        // Ein Zettel für "alles Offene stornieren" trägt alle direkt
        // folgenden Einträge mit `all: true`; sonst steht nur sein eigener
        // Eintrag darauf.
        final cancelled = <({OrderLine line, int quantity})>[];
        final isAll = event.details['all'] == true;
        for (var i = index; i < events.length; i++) {
          final e = events[i];
          if (e.kind != OrderEventKind.lineCancelled) break;
          if (i > index && !(isAll && e.details['all'] == true)) break;
          final lineId = e.details['lineId'];
          final quantity = e.details['quantity'];
          if (lineId is String && quantity is int) {
            for (final l in order.lines) {
              if (l.id == lineId) cancelled.add((line: l, quantity: quantity));
            }
          }
          if (!isAll) break;
        }
        return buildCancelTicket(
          order,
          cancelled,
          language: language,
          texts: texts,
          dictionary: dictionary,
          time: event.at,
          staffName: event.staffName,
          station: slip.station,
        );
      case KitchenSlipKind.move:
        String name(String kind, Object? number) {
          if (number is! int) throw StateError('Nummer fehlt im Protokoll');
          return OrderKind.fromWire(kind) == OrderKind.table
              ? texts.table(number)
              : texts.counter(number);
        }

        final d = event.details;
        return buildMoveTicket(
          fromName: name('${d['fromKind']}', d['fromNumber']),
          toName: name('${d['toKind']}', d['toNumber']),
          language: language,
          texts: texts,
          time: event.at,
          staffName: event.staffName,
          station: slip.station,
        );
      case KitchenSlipKind.course:
        // Gang und Mengen stehen im Eintrag, nicht im Stand von jetzt.
        final course = event.details['course'];
        final logged = event.details['lines'];
        if (course is! int || logged is! List) {
          throw StateError('Abruf fehlt im Protokoll');
        }
        final called = <({OrderLine line, int quantity})>[];
        for (final entry in logged) {
          if (entry is! Map) continue;
          final lineId = entry['lineId'];
          final quantity = entry['quantity'];
          if (lineId is! String || quantity is! int) continue;
          for (final l in order.lines) {
            if (l.id == lineId) called.add((line: l, quantity: quantity));
          }
        }
        return buildCallTicket(
          order,
          course: course,
          lines: called,
          station: slip.station,
          language: language,
          texts: texts,
          dictionary: dictionary,
          time: event.at,
          staffName: event.staffName,
        );
    }
  }
}

final orderKitchenProvider = Provider<OrderKitchen>(OrderKitchen.new);
