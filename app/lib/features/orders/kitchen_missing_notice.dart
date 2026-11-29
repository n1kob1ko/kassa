// "Küchenbon fehlt" in der Bestellung am Bildschirm (Spec 5.4): ein Zettel
// für die Küche ist gescheitert, oder er wartet und druckt gerade nicht
// (nach einem Neustart weiß die Kassa nicht, ob er kam). Der Hinweis kommt
// aus der Datenbank und fragt: "Drucken" oder "Ausblenden". Nichts druckt
// von selbst.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/kitchen_slip_repository.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import 'order_kitchen.dart';

/// Die Zettel von [orderId], die als "Küchenbon fehlt" gelten, der älteste
/// zuerst: gescheitert, oder wartend ohne laufenden Druck.
List<KitchenSlip> missingSlipsOf(
  String orderId,
  List<KitchenSlip> missing,
  Set<String> printing,
) => [
  for (final s in missing)
    if (s.orderId == orderId &&
        (s.state == KitchenSlipState.failed ||
            (s.state == KitchenSlipState.pending && !printing.contains(s.id))))
      s,
];

/// Der Hinweis (`kitchen-missing`) zum ältesten fehlenden Zettel von
/// [orderId], mit "Drucken" (`kitchen-missing-print`) und "Ausblenden"
/// (`kitchen-missing-hide`); gibt es mehrere, zählt er die übrigen. Ohne
/// fehlenden Zettel ist er nicht da. Er erscheint und geht mit einer kurzen
/// Größenänderung (ohne bei "Bewegung reduzieren").
class KitchenMissingNotice extends ConsumerWidget {
  const KitchenMissingNotice({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slips = missingSlipsOf(
      orderId,
      ref.watch(missingKitchenSlipsProvider).value ?? const [],
      ref.watch(printingSlipsProvider),
    );
    final order = ref.watch(orderProvider(orderId)).value;
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: still ? Duration.zero : KassaTokens.motionFade,
      curve: KassaTokens.motionCurve,
      alignment: AlignmentDirectional.topCenter,
      child: slips.isEmpty || order == null
          ? const SizedBox(width: double.infinity)
          : _Notice(
              slip: slips.first,
              more: slips.length - 1,
              kind: order.kind,
              number: order.number,
            ),
    );
  }
}

class _Notice extends ConsumerWidget {
  const _Notice({
    required this.slip,
    required this.more,
    required this.kind,
    required this.number,
  });

  final KitchenSlip slip;
  final int more;
  final OrderKind kind;
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final kitchen = ref.read(orderKitchenProvider);
    final name = switch (kind) {
      OrderKind.table => l.tablesTable(number),
      OrderKind.counter => l.tablesCounter(number),
    };
    final line = text.bodyLarge!.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: c.warnInk,
    );
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('kitchen-missing'),
        margin: const EdgeInsets.fromLTRB(
          KassaTokens.spaceXl,
          0,
          KassaTokens.spaceXl,
          KassaTokens.spaceXl,
        ),
        padding: const EdgeInsets.all(KassaTokens.spaceXl),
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
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: KassaTokens.spaceXxs,
                    end: KassaTokens.spaceMd,
                  ),
                  child: Icon(
                    LucideIcons.triangleAlert,
                    size: 20,
                    color: c.warnInk,
                  ),
                ),
                Expanded(child: Text(l.orderKitchenMissing(name), style: line)),
              ],
            ),
            if (more > 0) ...[
              const SizedBox(height: KassaTokens.spaceXs),
              Text(l.kassaKitchenLateMore(more), style: line),
            ],
            const SizedBox(height: KassaTokens.spaceLg),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    key: const Key('kitchen-missing-print'),
                    label: l.orderKitchenPrint,
                    icon: LucideIcons.printer,
                    solid: true,
                    height: KassaTokens.smallActionHeight,
                    onPressed: () => kitchen.printSlip(slip.id),
                  ),
                ),
                const SizedBox(width: KassaTokens.spaceLg),
                Expanded(
                  child: PrimaryButton(
                    key: const Key('kitchen-missing-hide'),
                    label: l.kassaKitchenDismiss,
                    filled: false,
                    height: KassaTokens.smallActionHeight,
                    onPressed: () => kitchen.hide(slip.id),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
