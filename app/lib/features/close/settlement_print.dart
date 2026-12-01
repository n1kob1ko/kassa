// "Drucken" unten im Blatt "Abrechnung" (Stufe 4a, Spec 5.5): ein Tipp druckt
// die Abrechnung am Bondrucker. Sie ist kein Beleg, immer deutsch, nicht
// signiert, steht nicht unter "Bons" und wird nirgends gespeichert; sie geht
// als fertiger Auftrag durch `printRaster`, wie die Allergenliste.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/german_dates.dart';
import '../../data/providers.dart';
import '../../devices/device_providers.dart' show receiptPrinterProvider;
import '../../devices/escpos.dart';
import '../../devices/printer.dart';
import '../../domain/print_builder.dart' show dateText;
import '../../domain/settlement_layout.dart';
import '../../domain/staff.dart';
import '../../domain/staff_settlement.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';

/// Der Geschäftstag für den Ausdruck: "Montag, 30.11.2026".
String settlementDayLabel(DateTime openedAt) =>
    '${germanWeekdays[openedAt.weekday - 1]}, ${dateText(openedAt)}';

/// Der Ausdruck der Abrechnung am Bondrucker: derselbe für "Drucken" im
/// Blatt und für "Drucken" am Handgerät (Stufe 4b-2a).
class SettlementPrintService {
  SettlementPrintService(this._ref);

  final Ref _ref;

  /// Druckt [data] für den Geschäftstag ab [openedAt]. Ein unerwarteter
  /// Fehler (auch: keine Speisekarte) ist `unreachable`; wirft nie.
  Future<PrintOutcome> print(
    StaffSettlement data, {
    required DateTime openedAt,
    required bool tipPayoutCash,
  }) async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).current();
      final catalog = await _ref.read(catalogRepositoryProvider).current();
      if (catalog == null) throw StateError('Keine Speisekarte');
      final columns = settings.printerColumns;
      final printedAt = _ref.read(clockProvider).now();
      return await _ref
          .read(receiptPrinterProvider)
          .printRaster(
            () async => encodeEscPos(
              layoutSettlement(
                data,
                business: catalog.business,
                dayLabel: settlementDayLabel(openedAt),
                printedAt: printedAt,
                tipPayoutCash: tipPayoutCash,
                columns: columns,
              ),
              columns: columns,
            ),
          );
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }

  /// "Meine Abrechnung" von [staff], wie das Blatt sie für diese Person
  /// zeigt: die Zahlen frisch aus `SettlementRepository.of`, der offene
  /// Geschäftstag (ohne: jetzt) und "Trinkgeld über Karte wird bar
  /// ausbezahlt" aus den Einstellungen. Wirft nie.
  Future<PrintOutcome> printFor(Staff staff) async {
    try {
      final data = await _ref
          .read(settlementRepositoryProvider)
          .of(staff.id, name: staff.name);
      final day = await _ref.read(dayRepositoryProvider).openDay();
      final settings = await _ref.read(settingsRepositoryProvider).current();
      return await print(
        data,
        openedAt: day?.openedAt ?? _ref.read(clockProvider).now(),
        tipPayoutCash: settings.tipPayoutCash,
      );
    } catch (_) {
      return const PrintOutcome.failed(PrintProblem.unreachable);
    }
  }
}

final settlementPrintProvider = Provider<SettlementPrintService>(
  SettlementPrintService.new,
);

/// Die Taste (`settlement-print`). Solange [data] fehlt (die Zahlen laden),
/// ist sie gesperrt, ebenso, solange der Druck läuft. Scheitert er, meldet
/// [onProblem] das Problem (und `null`, sobald ein neuer Druck beginnt oder
/// gelingt); den Satz dazu (`settlement-print-failed`) zeigt das Blatt.
/// Gelingt er, steht kurz "Abrechnung gedruckt." (`settlement-printed-toast`).
class SettlementPrintButton extends ConsumerStatefulWidget {
  const SettlementPrintButton({
    super.key,
    required this.data,
    required this.openedAt,
    required this.tipPayoutCash,
    required this.onProblem,
  });

  final StaffSettlement? data;
  final DateTime openedAt;
  final bool tipPayoutCash;
  final ValueChanged<PrintProblem?> onProblem;

  @override
  ConsumerState<SettlementPrintButton> createState() =>
      _SettlementPrintButtonState();
}

class _SettlementPrintButtonState extends ConsumerState<SettlementPrintButton> {
  /// Vom Tipp bis zum Ergebnis: ein zweiter Tipp tut nichts.
  bool _busy = false;

  Future<void> _print(StaffSettlement data) async {
    if (_busy) return;
    setState(() => _busy = true);
    widget.onProblem(null);
    final outcome = await ref
        .read(settlementPrintProvider)
        .print(
          data,
          openedAt: widget.openedAt,
          tipPayoutCash: widget.tipPayoutCash,
        );
    final problem = outcome.ok ? null : outcome.problem;
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onProblem(problem);
    // Gelungen: kurz sagen, dass es gedruckt ist (sonst tippt man vielleicht
    // noch einmal).
    if (problem == null) {
      showUndoToast(
        context,
        message: L10n.of(context).settlementPrinted,
        viewKey: const Key('settlement-printed-toast'),
        liveRegion: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final label = L10n.of(context).closePrint;
    final data = widget.data;
    final enabled = data != null && !_busy;
    return Pressable(
      key: const Key('settlement-print'),
      onTap: enabled ? () => _print(data) : null,
      semanticLabel: label,
      minTapSize: const Size(0, KassaTokens.smallActionHeight),
      child: Opacity(
        opacity: data == null ? 0.5 : 1,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: KassaTokens.smallActionHeight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXl),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
            border: Border.all(color: c.ink2, width: KassaTokens.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.printer, size: 22, color: c.ink),
              const SizedBox(width: KassaTokens.spaceMd),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge!.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
