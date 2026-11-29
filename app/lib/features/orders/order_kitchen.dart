// Der Küchenzettel einer Bestellung (Runde, Storno, Tischwechsel): aus dem
// gespeicherten Zettel und dem Protokoll den Ausdruck bauen, genau einmal
// drucken und das Ergebnis festhalten. Nichts druckt von selbst ein zweites
// Mal: ein Zettel im Zustand "wartet" ohne laufenden Druck (nach einem
// Neustart) zeigt sich als "Küchenbon fehlt" und wartet auf ein Tippen.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_language.dart';
import '../../data/kitchen_slip_repository.dart';
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../devices/printer.dart';
import '../../domain/kitchen_ticket.dart';
import '../../domain/order.dart';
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

  /// Druckt die Runde [round] noch einmal mit "KOPIE". Ändert keinen Zustand
  /// und schreibt nichts. `null`: die Runde hat nichts für die Küche. Wirft
  /// nie.
  Future<PrintOutcome?> reprintRound(String orderId, int round) async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).current();
      if (settings.kitchenMode == KitchenMode.off) {
        return const PrintOutcome.failed(PrintProblem.notSetUp);
      }
      final order = await _ref.read(orderRepositoryProvider).find(orderId);
      if (order == null) return null;
      OrderRound? found;
      for (final r in order.rounds) {
        if (r.number == round) found = r;
      }
      if (found == null) return null;
      final language = settings.kitchenLanguage;
      final ticket = buildRoundTicket(
        order,
        round,
        language: language,
        texts: kitchenTextsFor(language),
        dictionary: await _ref.read(translationRepositoryProvider).current(),
        time: found.at,
        staffName: found.staffName,
        copy: true,
      );
      if (ticket == null) return null;
      return await _ref
          .read(kitchenServiceProvider)
          .printTicket(ticket, settings);
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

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
    if (settings.kitchenMode == KitchenMode.off) {
      return const PrintOutcome.failed(PrintProblem.notSetUp);
    }
    final ticket = await _ticketOf(slip, settings);
    if (ticket == null) return null;
    return _ref.read(kitchenServiceProvider).printTicket(ticket, settings);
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
    final language = settings.kitchenLanguage;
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
        );
      case KitchenSlipKind.cancel:
        // Ein Zettel kann mehrere Stornos tragen ("alles Offene stornieren"):
        // die Einträge von hier an, bis ein anderer Eintrag oder der Zettel
        // eines späteren Stornos kommt.
        final laterSlips = {
          for (final s
              in await _ref
                  .read(kitchenSlipRepositoryProvider)
                  .forOrder(slip.orderId))
            if (s.eventSeq > slip.eventSeq) s.eventSeq,
        };
        final cancelled = <({OrderLine line, int quantity})>[];
        for (var i = index; i < events.length; i++) {
          final e = events[i];
          if (e.kind != OrderEventKind.lineCancelled) break;
          if (i > index && laterSlips.contains(e.seq)) break;
          final lineId = e.details['lineId'];
          final quantity = e.details['quantity'];
          if (lineId is! String || quantity is! int) continue;
          for (final l in order.lines) {
            if (l.id == lineId) cancelled.add((line: l, quantity: quantity));
          }
        }
        return buildCancelTicket(
          order,
          cancelled,
          language: language,
          texts: texts,
          dictionary: dictionary,
          time: event.at,
          staffName: event.staffName,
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
        );
    }
  }
}

final orderKitchenProvider = Provider<OrderKitchen>(OrderKitchen.new);
