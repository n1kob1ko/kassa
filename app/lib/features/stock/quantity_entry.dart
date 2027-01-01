// Eine Menge über das Zahlenfeld eingeben (Lager, 1.23.0), wie der Preis im
// Bereich Artikel: Überschrift, Anzeige mit Zeichen, Zahlenfeld, unten
// "Abbrechen" und "Übernehmen".

import 'package:material_ui/material_ui.dart';

import '../../domain/stock.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/keypad.dart';
import '../../ui/ltr.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../items/item_detail.dart' show FailedHint;

class QuantityEntry extends StatefulWidget {
  const QuantityEntry({
    super.key,
    required this.title,
    required this.label,
    required this.symbol,
    required this.thousandths,
    required this.onSave,
    required this.onCancel,
    this.saveLabel,
    this.allowZero = false,
    this.failed = false,
    this.help,
  });

  /// Der Name der Ware oder des Artikels.
  final String title;

  /// Was einzugeben ist ("Wie viel kam dazu?").
  final String label;

  /// Das Zeichen hinter der Zahl ("Stk.", "kg", "g").
  final String symbol;

  /// Ganze Tausendstel ohne Komma (g, ml) statt der Einheit mit Komma.
  final bool thousandths;
  final ValueChanged<int> onSave;
  final VoidCallback onCancel;
  final String? saveLabel;

  /// 0 darf man übernehmen (Gezählt: nichts mehr da; Grenze löschen).
  final bool allowZero;
  final bool failed;
  final String? help;

  @override
  State<QuantityEntry> createState() => _QuantityEntryState();
}

class _QuantityEntryState extends State<QuantityEntry> {
  late QuantityInput _input = widget.thousandths
      ? const QuantityInput.inThousandths()
      : const QuantityInput.inUnit();

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final empty = _input.isEmpty;
    final canSave = widget.allowZero ? !empty : _input.milli > 0;
    return Column(
      key: const Key('quantity-entry'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.headlineMedium,
                ),
                const SizedBox(height: KassaTokens.spaceXl),
                Text(
                  widget.label,
                  style: text.bodySmall!.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.ink2,
                  ),
                ),
                if (widget.help case final help?) ...[
                  const SizedBox(height: KassaTokens.spaceXs),
                  Text(
                    help,
                    style: text.bodySmall!.copyWith(
                      fontSize: 14,
                      color: c.ink2,
                    ),
                  ),
                ],
                const SizedBox(height: KassaTokens.spaceMd),
                Container(
                  height: KassaTokens.keypadInputHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.centerRight,
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                    border: Border.all(
                      color: c.accent,
                      width: KassaTokens.borderStrong,
                    ),
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Ltr(
                        child: Text(
                          '${empty ? '0' : _input.text} ${widget.symbol}',
                          key: const Key('quantity-field'),
                          maxLines: 1,
                          style: text.titleLarge!.copyWith(
                            fontSize: 30,
                            letterSpacing: -0.3,
                            color: empty ? c.ink2 : c.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: KassaTokens.spaceMd),
                Keypad(
                  showComma: !widget.thousandths,
                  onKey: (k) => setState(() => _input = _input.tap(k)),
                ),
              ],
            ),
          ),
        ),
        if (widget.failed) const FailedHint(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  key: const Key('cancel-quantity'),
                  label: l.kassaCancel,
                  filled: false,
                  height: KassaTokens.secondaryActionHeight,
                  onPressed: widget.onCancel,
                ),
              ),
              const SizedBox(width: KassaTokens.spaceMd),
              Expanded(
                child: PrimaryButton(
                  key: const Key('save-quantity'),
                  label: widget.saveLabel ?? l.itemsApply,
                  labelSize: 17,
                  height: KassaTokens.secondaryActionHeight,
                  onPressed: canSave ? () => widget.onSave(_input.milli) : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
