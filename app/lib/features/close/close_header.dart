import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/l10n.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';

/// Die Kopfzeile links im Bereich Abschluss (Tag, Frühere Tage, Monat):
/// [lead] (Überschrift und Datum, darf sich kürzen), [extras] (Pillen) und
/// rechts der Umschalter "Tag | Frühere Tage | Monat". Passt das nicht in
/// eine Zeile (schmaler Bildschirm, große Schrift, lange Sprache), steht der
/// Umschalter in einer eigenen Zeile darunter, rechtsbündig.
class CloseHeader extends StatelessWidget {
  const CloseHeader({
    super.key,
    required this.lead,
    required this.leadMinWidth,
    this.extras = const [],
    this.extrasWidth = 0,
    required this.switcher,
  });

  final Widget lead;

  /// So breit muss [lead] mindestens sein (die Überschrift ganz).
  final double leadMinWidth;
  final List<Widget> extras;

  /// Breite aller [extras] zusammen, ohne Abstände.
  final double extrasWidth;
  final Widget switcher;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final switcherWidth = segmentedWidth(context, [
      l.closeDay,
      l.closePastDays,
      l.closeMonth,
    ]);
    return LayoutBuilder(
      builder: (context, box) {
        final need =
            leadMinWidth +
            extrasWidth +
            switcherWidth +
            KassaTokens.spaceLg * (extras.length + 1) +
            8;
        final fits = need <= box.maxWidth;
        final top = SizedBox(
          height: KassaTokens.receiptHeaderHeight,
          child: Row(
            children: [
              Expanded(child: lead),
              for (final e in extras) ...[
                const SizedBox(width: KassaTokens.spaceLg),
                e,
              ],
              if (fits) ...[
                const SizedBox(width: KassaTokens.spaceLg),
                switcher,
              ],
            ],
          ),
        );
        if (fits) return top;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            top,
            Align(alignment: AlignmentDirectional.centerEnd, child: switcher),
            const SizedBox(height: KassaTokens.spaceMd),
          ],
        );
      },
    );
  }
}
