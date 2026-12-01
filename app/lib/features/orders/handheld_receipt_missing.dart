// Stufe 4b-2a (Spec 5.3, "Kein Bon ohne Beleg"): An der Kassa steht über den
// Tischen je Bon, den ein Handgerät bar kassiert hat und der weder gedruckt
// noch digital gezeigt ist, eine Zeile "Bon 1042 für Tisch 5 vom Handgerät
// ist nicht gedruckt." mit "Drucken" (`handheld-receipt-missing`), wie
// "Küchenbon fehlt". So bleibt ein gescheiterter Druck oder ein Neustart in
// der Wache nicht still. Die Zeile kommt aus der Datenbank; nichts druckt
// von selbst. Solange die Kassa den Beleg selbst erteilt (Wache oder Druck
// läuft), steht sie nicht da; ohne Bondrucker auch nicht (dann gilt wie an
// der Kassa selbst kein Druck). Ohne Handgerät steht hier nie etwas.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/handheld_receipt_gaps.dart';
import '../../ui/tokens.dart';
import '../kassa/sale_service.dart';
import 'kitchen_missing_notice.dart' show MissingRowButton;

/// Druckt den Bon [receiptId] vom Handgerät an der Kassa, ohne Lade (über
/// SaleService.printRemote: derselbe Druck wie "Bon drucken" am Handgerät).
/// Ein gelungener Druck hält "gedruckt" fest; dann geht die Zeile weg.
/// Wirft nie.
Future<void> printHandheldReceipt(WidgetRef ref, String receiptId) async {
  try {
    final receipt = await ref.read(receiptRepositoryProvider).find(receiptId);
    if (receipt == null) return;
    await ref.read(saleServiceProvider).printRemote(receipt);
  } on Object {
    // Die Zeile bleibt; ein neuer Tipp versucht es wieder.
  }
}

/// Die Zeilen über den Tischen, der älteste Bon zuerst. Ohne Bon ohne Beleg
/// nichts (eine Fläche ohne Höhe).
class HandheldReceiptMissingRows extends ConsumerWidget {
  const HandheldReceiptMissingRows({super.key, required this.margin});

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gaps =
        ref.watch(handheldReceiptGapsProvider).value ??
        const <HandheldReceiptGap>[];
    final busy = ref.watch(remoteReceiptsBusyProvider);
    final printer =
        (ref.watch(settingsStreamProvider).value ?? const RegisterSettings())
            .printerKind !=
        PrinterKind.none;
    final shown = [
      if (printer)
        for (final g in gaps)
          if (!busy.contains(g.receiptId)) g,
    ];
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: still ? Duration.zero : KassaTokens.motionFade,
      curve: KassaTokens.motionCurve,
      alignment: AlignmentDirectional.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in shown)
            _Row(
              key: ValueKey('handheld-receipt-missing-${g.receiptId}'),
              gap: g,
              margin: margin,
            ),
        ],
      ),
    );
  }
}

/// Eine Zeile wie "Küchenbon fehlt" in der Übersicht: Zeichen, Satz, rechts
/// "Drucken" (`handheld-receipt-missing-print`).
class _Row extends ConsumerWidget {
  const _Row({super.key, required this.gap, required this.margin});

  final HandheldReceiptGap gap;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final number = gap.orderNumber;
    final name = switch (gap.orderKind) {
      OrderKind.table when number != null => l.tablesTable(number),
      OrderKind.counter when number != null => l.tablesCounter(number),
      _ => null,
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('handheld-receipt-missing'),
        margin: margin,
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXl,
          KassaTokens.spaceXs,
          KassaTokens.spaceXs,
          KassaTokens.spaceXs,
        ),
        decoration: BoxDecoration(
          color: c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.triangleAlert, size: 20, color: c.warnInk),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Text(
                name == null
                    ? l.tablesHandheldReceiptMissingPlain(gap.number)
                    : l.tablesHandheldReceiptMissing(gap.number, name),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                  color: c.warnInk,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            MissingRowButton(
              key: const Key('handheld-receipt-missing-print'),
              label: l.bonsPrint,
              icon: LucideIcons.printer,
              solid: true,
              onTap: () => unawaited(printHandheldReceipt(ref, gap.receiptId)),
            ),
          ],
        ),
      ),
    );
  }
}
