// Stufe 4b-1 (Spec 5.3): der Balken unten in der Bestellung am Handgerät,
// immer ganz zu sehen: der Satz einer Ablehnung (wenn es einen gibt),
// Anzahl und Summe von "Neu" mit dem Pfeil zum Blatt, darunter "Bestellen"
// über die volle Breite.

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';

/// Der Balken (`hh-order-bar`). [count] und [totalCents] sind Anzahl und
/// Summe von "Neu", gerechnet mit den Preisen aus dem Stand der Kassa
/// (`hh-order-count`, `hh-order-total`). Der Pfeil (`hh-new-open`) öffnet
/// und schließt das Blatt "Neu". "Bestellen" (`hh-place`) ist ohne
/// [onPlace] gesperrt; mit [sending] sagt sie "Wird gesendet …". [message]
/// steht darüber (`hh-order-message`). Ohne [actions] (ein anderes Blatt
/// ist offen und hat seine eigene Taste) steht nur [message] da, ohne
/// [message] gar nichts. Mit [waiting] (keine Verbindung) ist "Bestellen"
/// gesperrt und trägt diesen Satz ("Noch nicht in der Küche. Warte auf die
/// Kassa …") statt des Worts.
class HandheldOrderBar extends StatelessWidget {
  const HandheldOrderBar({
    super.key = const Key('hh-order-bar'),
    required this.count,
    required this.totalCents,
    required this.sheetOpen,
    required this.onToggleSheet,
    required this.onPlace,
    this.sending = false,
    this.message,
    this.actions = true,
    this.waiting,
  });

  final int count;
  final int totalCents;
  final bool sheetOpen;
  final VoidCallback onToggleSheet;
  final VoidCallback? onPlace;
  final bool sending;
  final String? message;
  final bool actions;
  final String? waiting;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    if (!actions && message == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final style = text.titleMedium!.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: c.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(
        KassaTokens.spaceXl,
        KassaTokens.spaceSm,
        KassaTokens.spaceXl,
        KassaTokens.spaceXl,
      ),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(
          top: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: KassaTokens.spaceSm),
              child: _Message(key: const Key('hh-order-message'), text: message!),
            ),
          if (actions) ...[
            Pressable(
              key: const Key('hh-new-open'),
              onTap: onToggleSheet,
              selected: sheetOpen,
              semanticLabel: '${l.orderNew}: ${l.kassaItemCount(count)}',
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: KassaTokens.handheldMinTap,
                ),
                padding: const EdgeInsetsDirectional.only(
                  start: KassaTokens.spaceXs,
                ),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        l.kassaItemCount(count),
                        key: const Key('hh-order-count'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                    Text(' · ', style: style.copyWith(color: c.ink2)),
                    Ltr(
                      child: Text(
                        formatEuro(totalCents),
                        key: const Key('hh-order-total'),
                        maxLines: 1,
                        style: style.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: KassaTokens.handheldMinTap,
                      height: KassaTokens.handheldMinTap,
                      alignment: Alignment.center,
                      child: Icon(
                        sheetOpen
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronUp,
                        size: 26,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (waiting case final w? when !sending)
              PrimaryButton(
                key: const Key('hh-place'),
                label: w,
                icon: LucideIcons.hourglass,
                labelSize: 16,
                maxLines: 2,
                muted: true,
                height: KassaTokens.handheldPlaceHeight,
                onPressed: null,
              )
            else
              PrimaryButton(
                key: const Key('hh-place'),
                label: sending ? l.handheldSending : l.orderPlace,
                icon: LucideIcons.send,
                labelSize: 20,
                height: KassaTokens.handheldPlaceHeight,
                onPressed: onPlace,
              ),
          ],
        ],
      ),
    );
  }
}

/// Der Satz einer Ablehnung über dem Balken.
class _Message extends StatelessWidget {
  const _Message({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.triangleAlert, size: 20, color: c.warnInk),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Text(
                text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: c.warnInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
