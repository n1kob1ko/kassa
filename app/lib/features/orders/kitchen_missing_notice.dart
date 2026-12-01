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
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/station_texts.dart';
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
  const KitchenMissingNotice({
    super.key,
    required this.orderId,
    this.margin = _noticeMargin,
  });

  final String orderId;

  /// Der Rand um den Hinweis; die Vorgabe passt in die Spalte der Bestellung.
  final EdgeInsetsGeometry margin;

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
              margin: margin,
            ),
    );
  }
}

const _noticeMargin = EdgeInsets.fromLTRB(
  KassaTokens.spaceXl,
  0,
  KassaTokens.spaceXl,
  KassaTokens.spaceXl,
);

/// "Küchenbon fehlt" für Bestellungen, die keine Kachel haben: ihre
/// Bestellung ist zu Ende (bezahlt oder ganz storniert), oder die Kassa
/// steht auf Imbiss und hat keine Übersicht. Je solcher Bestellung ein
/// [KitchenMissingNotice] mit [margin], in der Reihenfolge der Zettel; die
/// Bestellungen in [except] (die eine Kachel haben) nicht. Ohne einen
/// solchen Zettel steht hier nichts.
///
/// Mit [rows] (die Übersicht "Tische") steht je Zettel eine niedrige Zeile
/// da (`kitchen-missing`, mit "Drucken" und "Ausblenden" nur für diesen
/// Zettel), statt eines Hinweises je Bestellung.
class KitchenMissingNotices extends ConsumerWidget {
  const KitchenMissingNotices({
    super.key,
    this.except = const {},
    required this.margin,
    this.rows = false,
  });

  final Set<String> except;
  final EdgeInsetsGeometry margin;
  final bool rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final printing = ref.watch(printingSlipsProvider);
    final missing = ref.watch(missingKitchenSlipsProvider).value ?? const [];
    if (rows) {
      final shown = [
        for (final s in missing)
          if (!except.contains(s.orderId) &&
              missingSlipsOf(s.orderId, [s], printing).isNotEmpty)
            s,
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
            for (final s in shown)
              _SlipRow(
                key: ValueKey('kitchen-missing-row-${s.id}'),
                slip: s,
                margin: margin,
              ),
          ],
        ),
      );
    }
    final orderIds = <String>{
      for (final s in missing)
        if (!except.contains(s.orderId) &&
            missingSlipsOf(s.orderId, [s], printing).isNotEmpty)
          s.orderId,
    };
    if (orderIds.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in orderIds)
          KitchenMissingNotice(
            key: ValueKey('kitchen-missing-$id'),
            orderId: id,
            margin: margin,
          ),
      ],
    );
  }
}

class _Notice extends ConsumerWidget {
  const _Notice({
    required this.slip,
    required this.more,
    required this.kind,
    required this.number,
    required this.margin,
  });

  final KitchenSlip slip;
  final int more;
  final OrderKind kind;
  final int number;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final kitchen = ref.read(orderKitchenProvider);
    final extraStations =
        (ref.watch(settingsStreamProvider).value ?? const RegisterSettings())
            .hasExtraStations;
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
        margin: margin,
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
                Expanded(
                  child: extraStations
                      // Mit weiteren Stationen steht da, welche fehlt.
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.stationSlipMissing(
                                stationName(l, slip.station),
                              ),
                              style: line.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              l.stationSlipMissingHint(
                                name,
                                stationName(l, slip.station),
                              ),
                              style: line,
                            ),
                          ],
                        )
                      : Text(l.orderKitchenMissing(name), style: line),
                ),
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

/// Eine Zeile für einen fehlenden Zettel in der Übersicht (`kitchen-missing`):
/// der Satz mit dem Namen der Bestellung (mit weiteren Stationen: und der
/// Station), rechts "Drucken" und "Ausblenden" für genau diesen Zettel. Je
/// Taste mindestens [KassaTokens.minTap] hoch; die Zeile ist so niedrig wie
/// die Tasten es zulassen, damit die Kacheln im Bild bleiben.
class _SlipRow extends ConsumerWidget {
  const _SlipRow({super.key, required this.slip, required this.margin});

  final KitchenSlip slip;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderProvider(slip.orderId)).value;
    if (order == null) return const SizedBox(width: double.infinity);
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final kitchen = ref.read(orderKitchenProvider);
    final extraStations =
        (ref.watch(settingsStreamProvider).value ?? const RegisterSettings())
            .hasExtraStations;
    final name = switch (order.kind) {
      OrderKind.table => l.tablesTable(order.number),
      OrderKind.counter => l.tablesCounter(order.number),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('kitchen-missing'),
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
                extraStations
                    ? l.stationSlipMissingHint(
                        name,
                        stationName(l, slip.station),
                      )
                    : l.orderKitchenMissing(name),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                  color: c.warnInk,
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            MissingRowButton(
              key: const Key('kitchen-missing-print'),
              label: l.orderKitchenPrint,
              icon: LucideIcons.printer,
              solid: true,
              onTap: () => kitchen.printSlip(slip.id),
            ),
            const SizedBox(width: KassaTokens.spaceXs),
            MissingRowButton(
              key: const Key('kitchen-missing-hide'),
              label: l.kassaKitchenDismiss,
              onTap: () => kitchen.hide(slip.id),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eine Taste in [_SlipRow] (und in der Zeile "Bon vom Handgerät nicht
/// gedruckt"): [KassaTokens.minTap] hoch, so breit wie ihre Beschriftung
/// braucht, nie unter [KassaTokens.minTap] breit.
class MissingRowButton extends StatelessWidget {
  const MissingRowButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.solid = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final fg = solid ? c.solidInk : c.ink;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minWidth: KassaTokens.minTap,
          minHeight: KassaTokens.minTap,
        ),
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXl),
        decoration: BoxDecoration(
          color: solid ? c.solid : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: KassaTokens.spaceMd),
            ],
            Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
