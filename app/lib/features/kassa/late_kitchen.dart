// Ein Küchenbon, der gescheitert ist, nachdem "Verkauf fertig" schon weg war
// ("Nächster Kunde" vor dem Ergebnis, eine bestätigte unklare
// Kartenzahlung): ein Hinweis über dem Bon der Kassa, bis jemand ihn druckt
// oder ausblendet. Sonst käme in der Küche nichts an, ohne dass es jemand
// merkt.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../devices/printer.dart';
import '../../domain/receipt.dart';
import '../../domain/station.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/station_texts.dart';
import '../../ui/tokens.dart';
import 'kitchen_service.dart';

/// Ein Küchenbon, der nicht gedruckt ist.
class LateKitchenTicket {
  const LateKitchenTicket({
    required this.receipt,
    required this.problem,
    this.printing = false,
    this.stations = const {kitchenStation},
  });

  final Receipt receipt;
  final PrintProblem problem;

  /// Die Stationen, deren Zettel fehlt.
  final Set<String> stations;

  /// "Küchenbon drucken" läuft.
  final bool printing;
}

/// Die Küchenbons, die nicht gedruckt sind, der älteste zuerst. Keiner geht
/// verloren: der Hinweis zeigt den neuesten und zählt die übrigen.
class LateKitchen extends Notifier<List<LateKitchenTicket>> {
  @override
  List<LateKitchenTicket> build() => const [];

  /// Wartet auf [kitchen], den Küchenbon zu [receipt]; scheitert er, kommt
  /// er in den Hinweis. Ist kein Küchenbon fällig (`null`) oder ist er
  /// gedruckt, geschieht nichts. Wirft nie.
  ///
  /// [extra] sind die Zettel der weiteren Stationen: jede, die scheitert,
  /// kommt in denselben Hinweis.
  void follow(
    Receipt receipt,
    Future<PrintOutcome?> kitchen, {
    Future<StationOutcomes>? extra,
  }) {
    if (extra == null) {
      kitchen.then((outcome) {
        if (outcome != null && !outcome.ok) _add(receipt, outcome.problem!);
      }, onError: (Object _) => _add(receipt, PrintProblem.unreachable));
      return;
    }
    // Jedes Ergebnis ergänzt den Hinweis, der gerade da ist.
    void note(String station, PrintOutcome? outcome) {
      if (outcome == null || outcome.ok) return;
      _addStation(receipt, station, outcome.problem!);
    }

    kitchen.then(
      (outcome) => note(kitchenStation, outcome),
      onError: (Object _) => note(
        kitchenStation,
        const PrintOutcome.failed(PrintProblem.unreachable),
      ),
    );
    extra.then((outcomes) {
      for (final e in outcomes.entries) {
        note(e.key, e.value);
      }
    }, onError: (Object _) {});
  }

  void _add(Receipt receipt, PrintProblem problem) {
    if (!ref.mounted) return;
    state = [
      for (final t in state)
        if (t.receipt.id != receipt.id) t,
      LateKitchenTicket(receipt: receipt, problem: problem),
    ];
  }

  /// Ergänzt den Hinweis zu [receipt] um die gescheiterte [station]: zum
  /// Hinweis, der gerade da ist (mit seinen Stationen, sein Grund und ein
  /// laufendes "Küchenbon drucken" bleiben), oder ein neuer nur mit ihr.
  void _addStation(Receipt receipt, String station, PrintProblem problem) {
    if (!ref.mounted) return;
    final current = state.where((t) => t.receipt.id == receipt.id).firstOrNull;
    if (current == null) {
      state = [
        ...state,
        LateKitchenTicket(
          receipt: receipt,
          problem: problem,
          stations: {station},
        ),
      ];
      return;
    }
    _replace(
      LateKitchenTicket(
        receipt: receipt,
        problem: current.problem,
        printing: current.printing,
        stations: {...current.stations, station},
      ),
    );
  }

  /// Nimmt den Hinweis zu diesem Bon weg, ohne zu drucken.
  void dismiss(String receiptId) => state = [
    for (final t in state)
      if (t.receipt.id != receiptId) t,
  ];

  /// Druckt den Küchenbon noch einmal, nur für die Stationen des Hinweises
  /// (die Küche über `printFor`, weitere über `printExtraStations`). Gedruckt
  /// (oder nichts mehr für die Station): der Hinweis geht. Gescheitert: er
  /// bleibt mit den Stationen, die noch fehlen, und dem neuen Grund. Ist der
  /// Verkauf inzwischen storniert, geht der Hinweis ohne Druck.
  Future<void> reprint(String receiptId) async {
    final ticket = state.where((t) => t.receipt.id == receiptId).firstOrNull;
    if (ticket == null || ticket.printing) return;
    _replace(
      LateKitchenTicket(
        receipt: ticket.receipt,
        problem: ticket.problem,
        printing: true,
        stations: ticket.stations,
      ),
    );
    // Was noch fehlt, mit dem Grund; die Küche zuerst.
    final missing = <String, PrintProblem>{};
    try {
      // Der Bon, wie er jetzt ist: inzwischen storniert, käme eine abgesagte
      // Bestellung noch einmal in die Küche. Dann geht nur der Hinweis weg.
      Receipt current;
      try {
        current = await ref
            .read(receiptRepositoryProvider)
            .byId(ticket.receipt.id);
      } catch (_) {
        current = ticket.receipt;
      }
      if (!ref.mounted) return;
      if (current.isVoided) {
        dismiss(receiptId);
        return;
      }
      final service = ref.read(kitchenServiceProvider);
      final others = {...ticket.stations}..remove(kitchenStation);
      final kitchenJob = ticket.stations.contains(kitchenStation)
          ? service.printFor(current)
          : Future<PrintOutcome?>.value();
      final extraJob = others.isEmpty
          ? Future<StationOutcomes>.value(const {})
          : service.printExtraStations(current, only: others);
      final kitchen = await kitchenJob;
      final extra = await extraJob;
      if (kitchen != null && !kitchen.ok) {
        missing[kitchenStation] = kitchen.problem!;
      }
      for (final e in extra.entries) {
        if (!e.value.ok) missing[e.key] = e.value.problem!;
      }
    } catch (_) {
      for (final k in ticket.stations) {
        missing[k] = PrintProblem.unreachable;
      }
    }
    if (!ref.mounted) return;
    // Stationen, die während des Drucks dazukamen (ihr Zettel scheiterte
    // eben erst), bleiben im Hinweis.
    final now = state.where((t) => t.receipt.id == receiptId).firstOrNull;
    if (now == null) return;
    final added = now.stations.difference(ticket.stations);
    if (missing.isEmpty && added.isEmpty) {
      dismiss(receiptId);
      return;
    }
    final stations = [...missing.keys, ...added]..sort(compareStations);
    _replace(
      LateKitchenTicket(
        receipt: ticket.receipt,
        problem: missing.isEmpty
            ? now.problem
            : missing[(missing.keys.toList()..sort(compareStations)).first]!,
        stations: stations.toSet(),
      ),
    );
  }

  void _replace(LateKitchenTicket ticket) => state = [
    for (final t in state)
      if (t.receipt.id == ticket.receipt.id) ticket else t,
  ];
}

final lateKitchenProvider =
    NotifierProvider<LateKitchen, List<LateKitchenTicket>>(LateKitchen.new);

/// Der Hinweis über dem Bon der Kassa (`late-kitchen`): "Küchenbon nicht
/// gedruckt", die Bon-Nummer, der Grund in der Bediensprache, gibt es
/// mehrere, wie viele weitere; darunter "Küchenbon drucken" (64 dp, ganze
/// Breite), oben in der Ecke "Ausblenden" (ein Kreuz, 48 dp). Ohne gescheiterten Küchenbon ist er nicht da. Er erscheint
/// und geht mit einer kurzen Größenänderung (ohne bei "Bewegung reduzieren").
class LateKitchenNotice extends ConsumerWidget {
  const LateKitchenNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = ref.watch(lateKitchenProvider);
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: still ? Duration.zero : KassaTokens.motionFade,
      curve: KassaTokens.motionCurve,
      alignment: AlignmentDirectional.topCenter,
      child: tickets.isEmpty
          ? const SizedBox(width: double.infinity)
          : _Notice(ticket: tickets.last, more: tickets.length - 1),
    );
  }
}

class _Notice extends ConsumerWidget {
  const _Notice({required this.ticket, required this.more});

  final LateKitchenTicket ticket;

  /// Weitere Küchenbons, die nicht gedruckt sind.
  final int more;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final settings =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final mode = settings.kitchenMode;
    final notifier = ref.read(lateKitchenProvider.notifier);
    final id = ticket.receipt.id;
    final line = text.bodyLarge!.copyWith(
      fontWeight: FontWeight.w600,
      color: c.warnInk,
    );
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('late-kitchen'),
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        // Mit weiteren Stationen steht da, welche.
                        settings.hasExtraStations
                            ? l.stationNotPrinted(
                                stationNames(l, ticket.stations),
                              )
                            : l.kassaKitchenNotPrinted,
                        style: text.bodyLarge!.copyWith(
                          fontWeight: FontWeight.w800,
                          color: c.warnInk,
                        ),
                      ),
                      const SizedBox(height: KassaTokens.spaceXxs),
                      Text(
                        l.kassaReceiptNumber(ticket.receipt.number),
                        style: line,
                      ),
                    ],
                  ),
                ),
                // Ausblenden: klein in der Ecke, die Hauptsache ist drucken.
                Pressable(
                  key: const Key('late-kitchen-dismiss'),
                  onTap: ticket.printing ? null : () => notifier.dismiss(id),
                  semanticLabel: l.kassaKitchenDismiss,
                  child: SizedBox.square(
                    dimension: KassaTokens.minTap,
                    child: Icon(LucideIcons.x, size: 22, color: c.warnInk),
                  ),
                ),
              ],
            ),
            Text(
              kitchenProblemText(
                l,
                ticket.problem,
                kitchenModeFor(ticket.stations, mode),
              ),
              style: line,
            ),
            if (more > 0) ...[
              const SizedBox(height: KassaTokens.spaceXs),
              Text(l.kassaKitchenLateMore(more), style: line),
            ],
            const SizedBox(height: KassaTokens.spaceMd),
            PrimaryButton(
              key: const Key('late-kitchen-reprint'),
              label: ticket.printing
                  ? l.kassaKitchenPrinting
                  : l.kassaKitchenPrint,
              icon: LucideIcons.printer,
              filled: false,
              height: 64,
              onPressed: ticket.printing ? null : () => notifier.reprint(id),
            ),
          ],
        ),
      ),
    );
  }
}
