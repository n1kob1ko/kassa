// "Allergenliste drucken" oben unter "Artikel" (Stufe 3b, Spec 5.3): ein
// Tipp druckt die Liste am Bondrucker. Die Liste ist kein Bon und immer
// deutsch; sie geht als fertiger Auftrag durch `printRaster`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../devices/device_providers.dart' show receiptPrinterProvider;
import '../../devices/escpos.dart';
import '../../devices/printer.dart';
import '../../domain/allergen_list_layout.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';

TextStyle _printStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleLarge!.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w800,
    );

/// Die Breite der Taste, wenn ihr Text in einer Zeile steht (mit Rand,
/// Symbol und Abstand), bei der gewählten Schriftgröße.
double allergenPrintWidth(BuildContext context) {
  final painter = TextPainter(
    text: TextSpan(
      text: L10n.of(context).allergenPrint,
      style: _printStyle(context),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width +
      22 +
      KassaTokens.spaceMd +
      2 * KassaTokens.spaceXl +
      2 * KassaTokens.borderStrong;
}

/// Die Taste (`allergen-print`). Solange der Druck läuft, ist sie gesperrt.
/// Scheitert er, meldet [onProblem] das Problem (und `null`, sobald ein neuer
/// Druck beginnt oder gelingt); den Satz dazu zeigt der Bildschirm. Gelingt
/// er, steht kurz "Allergenliste gedruckt." (`allergen-printed-toast`).
class AllergenPrintButton extends ConsumerStatefulWidget {
  const AllergenPrintButton({super.key, required this.onProblem});

  final ValueChanged<PrintProblem?> onProblem;

  @override
  ConsumerState<AllergenPrintButton> createState() =>
      _AllergenPrintButtonState();
}

class _AllergenPrintButtonState extends ConsumerState<AllergenPrintButton> {
  /// Vom Tipp bis zum Ergebnis: ein zweiter Tipp tut nichts.
  bool _busy = false;

  Future<void> _print() async {
    if (_busy) return;
    setState(() => _busy = true);
    widget.onProblem(null);
    PrintProblem? problem;
    try {
      final settings = await ref.read(settingsRepositoryProvider).current();
      final catalog = await ref.read(catalogRepositoryProvider).current();
      if (catalog == null) throw StateError('Keine Speisekarte');
      final columns = settings.printerColumns;
      final printedAt = ref.read(clockProvider).now();
      final outcome = await ref
          .read(receiptPrinterProvider)
          .printRaster(
            () async => encodeEscPos(
              layoutAllergenList(
                catalog,
                printedAt: printedAt,
                columns: columns,
              ),
              columns: columns,
            ),
          );
      problem = outcome.ok ? null : outcome.problem;
    } catch (_) {
      problem = PrintProblem.unreachable;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onProblem(problem);
    // Gelungen: kurz sagen, dass es gedruckt ist (sonst tippt man vielleicht
    // noch einmal).
    if (problem == null) {
      showUndoToast(
        context,
        message: L10n.of(context).allergenPrinted,
        viewKey: const Key('allergen-printed-toast'),
        liveRegion: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final label = L10n.of(context).allergenPrint;
    return Pressable(
      key: const Key('allergen-print'),
      onTap: _busy ? null : _print,
      semanticLabel: label,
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
                style: _printStyle(context).copyWith(color: c.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
