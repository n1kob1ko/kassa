// Stufe 4b-1 (Spec 5.3): die Extras eines Artikels am Handgerät, über den
// ganzen Bildschirm. Derselbe Inhalt wie an der Kassa (dieselben Karten der
// Auswahlgruppen, dieselbe Auswahl), oben "Zurück", unten "Übernehmen".

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/cart.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../kassa/modifier_panel.dart' show ModifierGroupCard;

/// Die Extras zu [item] (`hh-modifier`). "Zurück" (`hh-modifier-back`, auch
/// die Zurück-Geste) ruft [onBack] und legt nichts in "Neu". "Übernehmen"
/// (`hh-modifier-apply`) ist gesperrt und nennt die fehlenden Gruppen, bis
/// jede Pflichtgruppe gewählt ist; dann ruft es [onApply] mit der Auswahl.
class HandheldModifierScreen extends ConsumerStatefulWidget {
  const HandheldModifierScreen({
    super.key = const Key('hh-modifier'),
    required this.item,
    required this.template,
    required this.onBack,
    required this.onApply,
  });

  final Item item;
  final ModifierTemplate template;
  final VoidCallback onBack;
  final ValueChanged<List<ModifierOption>> onApply;

  @override
  ConsumerState<HandheldModifierScreen> createState() =>
      _HandheldModifierScreenState();
}

class _HandheldModifierScreenState
    extends ConsumerState<HandheldModifierScreen> {
  late Selection _selection = Selection.defaults(widget.template);

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final menuText = ref.watch(menuTextProvider);
    final missing = _selection.missing;
    final price = widget.item.priceCents + _selection.surchargeCents;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: ColoredBox(
        color: c.ground,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
                KassaTokens.spaceXl,
                KassaTokens.spaceMd,
              ),
              child: Row(
                children: [
                  Pressable(
                    key: const Key('hh-modifier-back'),
                    onTap: widget.onBack,
                    semanticLabel: l.handheldBack,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: KassaTokens.handheldMinTap,
                        minHeight: KassaTokens.handheldMinTap,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(
                          KassaTokens.radiusXl,
                        ),
                        border: Border.all(
                          color: c.line,
                          width: KassaTokens.borderThin,
                        ),
                      ),
                      child: Icon(
                        directionalIcon(
                          context,
                          ltr: LucideIcons.arrowLeft,
                          rtl: LucideIcons.arrowRight,
                        ),
                        size: 22,
                        color: c.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceLg),
                  Expanded(
                    child: Text(
                      menuText(widget.item.name),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: KassaTokens.spaceMd),
                  Ltr(
                    child: Text(
                      formatEuro(price),
                      key: const Key('hh-modifier-price'),
                      style: text.titleLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                        color: c.accentInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                key: const Key('hh-modifier-groups'),
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXl,
                  0,
                  KassaTokens.spaceXl,
                  KassaTokens.spaceXl,
                ),
                itemCount: widget.template.groups.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: KassaTokens.spaceMd),
                itemBuilder: (context, i) {
                  final g = widget.template.groups[i];
                  return ModifierGroupCard(
                    group: g,
                    selection: _selection,
                    optionMinHeight: KassaTokens.handheldMinTap,
                    onToggle: (o) =>
                        setState(() => _selection = _selection.toggle(g, o)),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.all(KassaTokens.spaceXl),
              decoration: BoxDecoration(
                color: c.card,
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              child: PrimaryButton(
                key: const Key('hh-modifier-apply'),
                label: missing.isEmpty
                    ? l.itemsApply
                    : l.kassaStillToChoose(
                        missing
                            .map((g) => menuText(g.name))
                            .join(l.uiListSeparator),
                      ),
                muted: missing.isNotEmpty,
                labelSize: 18,
                height: KassaTokens.handheldPlaceHeight,
                onPressed: missing.isEmpty
                    ? () => widget.onApply(_selection.chosen)
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
