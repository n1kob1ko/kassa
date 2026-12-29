import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../close/past_days_view.dart'
    show PastDayRow, pastDaysPage, pastDaysProvider;

/// Antwort von [showBonsDaySheet] für "Heute" (der offene Tag).
const bonsToday = '';

/// Das Blatt "Tag wählen" im Bereich Bons: oben "Heute", darunter die
/// abgeschlossenen Tage (der letzte zuerst) mit Datum, Uhrzeit und Umsatz.
/// Ein Tipp schließt das Blatt. Antwort: [bonsToday], die Id eines Tages,
/// oder `null`, wenn es ohne Wahl geschlossen wurde. [current] ist der
/// gezeigte Tag (`null`: heute).
Future<String?> showBonsDaySheet(BuildContext context, {String? current}) =>
    showKassaSheet<String>(
      context,
      tall: true,
      builder: (context) => _DaySheet(current: current),
    );

class _DaySheet extends ConsumerStatefulWidget {
  const _DaySheet({required this.current});

  final String? current;

  @override
  ConsumerState<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends ConsumerState<_DaySheet> {
  int _limit = pastDaysPage;

  void _choose(String id) => Navigator.of(context).pop(id);

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height;
    final all = ref.watch(pastDaysProvider(_limit + 1)).value;
    final more = all != null && all.length > _limit;
    final days = all == null
        ? const []
        : more
        ? all.sublist(0, _limit)
        : all;
    final today = widget.current == null;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height * 0.85),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          KassaTokens.spaceHuge,
          0,
          KassaTokens.spaceHuge,
          KassaTokens.spaceHuge + bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.bonsChooseDay, style: text.headlineMedium),
            const SizedBox(height: KassaTokens.spaceXl),
            Flexible(
              child: ListView(
                key: const Key('bons-day-list'),
                shrinkWrap: true,
                children: [
                  Pressable(
                    key: const Key('bons-day-today'),
                    onTap: () => _choose(bonsToday),
                    selected: today,
                    semanticLabel: l.overviewRangeToday,
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: KassaTokens.receiptLineMinHeight,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: KassaTokens.spaceXxl,
                      ),
                      alignment: AlignmentDirectional.centerStart,
                      decoration: BoxDecoration(
                        color: today ? c.accentSoft : c.card,
                        borderRadius: BorderRadius.circular(
                          KassaTokens.radiusXl,
                        ),
                        border: Border.all(
                          color: today ? c.accent : c.line,
                          width: today
                              ? KassaTokens.borderStrong
                              : KassaTokens.borderButton,
                        ),
                      ),
                      child: Text(
                        l.overviewRangeToday,
                        style: text.bodyLarge!.copyWith(
                          fontWeight: FontWeight.w700,
                          color: today ? c.accentInk : c.ink,
                        ),
                      ),
                    ),
                  ),
                  for (final d in days) ...[
                    const SizedBox(height: KassaTokens.spaceMd),
                    PastDayRow(
                      day: d,
                      selected: d.id == widget.current,
                      onTap: () => _choose(d.id),
                    ),
                  ],
                  if (more) ...[
                    const SizedBox(height: KassaTokens.spaceXl),
                    PrimaryButton(
                      key: const Key('bons-day-more'),
                      label: l.closePastDaysMore,
                      filled: false,
                      height: KassaTokens.smallActionHeight,
                      onPressed: () => setState(() => _limit += pastDaysPage),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Der Tag der Liste als Taste in der Kopfzeile ("Heute, Montag 28.
/// Dezember" mit Pfeil nach unten): öffnet [showBonsDaySheet]. Mindestens
/// 48 dp Tippfläche; der Text kürzt sich mit "…", der Pfeil bleibt.
class BonsDayButton extends StatelessWidget {
  const BonsDayButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  /// Was die Taste neben dem Text braucht (Rand, Abstand, Pfeil).
  static const double extraWidth =
      2 * KassaTokens.spaceLg + KassaTokens.spaceSm + 18 + 2;

  /// So breit bleibt die Taste mindestens neben einem Filter, der wischt:
  /// zwei Tippflächen, damit der Tag auch bei langen Filtern (Kroatisch,
  /// große Schrift) antippbar und gekürzt lesbar bleibt.
  static const double minWidth = 2 * KassaTokens.minTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final style = text.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
      color: c.ink2,
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Ganz eng (große Schrift, viele Filter): nur der Tag wie früher,
        // gekürzt, ohne Rand und Pfeil; er lässt sich trotzdem antippen.
        if (box.maxWidth < extraWidth + 24) {
          return Pressable(
            key: const Key('bons-day-choose'),
            onTap: onTap,
            semanticLabel: label,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                label,
                key: const Key('bons-day'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          );
        }
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Pressable(
            key: const Key('bons-day-choose'),
            onTap: onTap,
            semanticLabel: label,
            minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
            child: Container(
              height: KassaTokens.drawnControlHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: KassaTokens.spaceLg,
              ),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
                border: Border.all(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      key: const Key('bons-day'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceSm),
                  Icon(LucideIcons.chevronDown, size: 18, color: c.ink2),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
