// "Heute ausverkauft" (Stufe 3a, Spec 5.3): das Blatt nach einem langen Tipp
// auf eine Artikeltaste. Es zeigt den Namen und eine große Taste: sperrt den
// Artikel für heute, oder, wenn er gesperrt ist, "Wieder da". Das darf jede
// angemeldete Person. Ist bei irgendeinem Artikel der Speisekarte etwas zu
// den Allergenen erfasst, steht unter dem Namen auch ihr Stand (Stufe 3b,
// Spec 5.3).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/allergen.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/allergen_texts.dart';
import '../../ui/close_if_current.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../login/session.dart';

/// Öffnet das Blatt für [item] (`sold-out-sheet`). Es schließt sich, sobald
/// die Sperre geschrieben ist; mit einem Wisch nach unten oder einem Tipp
/// daneben schließt es, ohne etwas zu ändern.
Future<void> showSoldOutSheet(BuildContext context, Item item) =>
    showKassaSheet<void>(
      context,
      builder: (context) => SoldOutSheet(item: item),
    );

/// Der Inhalt des Blatts. Ob der Artikel gesperrt ist, folgt dem Strom der
/// Sperren: ist er es, steht "Wieder da" da (`sold-out-clear`), sonst
/// "Heute ausverkauft" (`sold-out-mark`).
class SoldOutSheet extends ConsumerStatefulWidget {
  const SoldOutSheet({super.key, required this.item});

  final Item item;

  @override
  ConsumerState<SoldOutSheet> createState() => _SoldOutSheetState();
}

class _SoldOutSheetState extends ConsumerState<SoldOutSheet> {
  /// Vom Tipp bis zum Ergebnis: ein zweiter Tipp tut nichts.
  bool _busy = false;

  Future<void> _change(bool block) async {
    final staff = ref.read(sessionProvider);
    if (_busy || staff == null) return;
    setState(() => _busy = true);
    final repo = ref.read(soldOutRepositoryProvider);
    final route = ModalRoute.of(context);
    try {
      if (block) {
        await repo.mark(widget.item.id, staff: staff);
      } else {
        await repo.clear(widget.item.id);
      }
      closeIfCurrent(route);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showUndoToast(
        context,
        message: L10n.of(context).kassaSaveFailed,
        viewKey: const Key('sold-out-failed'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final name = ref.watch(menuTextProvider)(widget.item.name);
    final blocked = ref.watch(soldOutProvider).value?.contains(widget.item.id);
    final catalog = ref.watch(catalogStreamProvider).value;
    // Der Stand der Allergene folgt der Speisekarte, nicht dem Artikel, mit
    // dem das Blatt geöffnet wurde.
    final item =
        catalog?.items.where((i) => i.id == widget.item.id).firstOrNull ??
        widget.item;
    final showAllergens = catalog == null
        ? item.allergens != null
        : anyAllergensRecorded(catalog.items);
    final head = <Widget>[
      Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      // Gesperrt: das Blatt sagt es auch mit einem Wort.
      if (blocked ?? false) ...[
        const SizedBox(height: KassaTokens.spaceSm),
        Row(
          children: [
            Icon(LucideIcons.ban, size: 18, color: c.ink2),
            const SizedBox(width: KassaTokens.spaceSm),
            Flexible(
              child: Text(
                l.soldOutLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: c.ink2,
                ),
              ),
            ),
          ],
        ),
      ],
    ];
    final button = (blocked ?? false)
        ? PrimaryButton(
            key: const Key('sold-out-clear'),
            label: l.soldOutBack,
            onPressed: _busy ? null : () => _change(false),
          )
        : PrimaryButton(
            key: const Key('sold-out-mark'),
            label: l.soldOutToday,
            onPressed: _busy || blocked == null ? null : () => _change(true),
          );
    final padding = EdgeInsets.fromLTRB(
      KassaTokens.spaceHuge,
      0,
      KassaTokens.spaceHuge,
      KassaTokens.spaceHuge + bottom,
    );
    if (!showAllergens) {
      return SingleChildScrollView(
        child: Padding(
          key: const Key('sold-out-sheet'),
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...head,
              const SizedBox(height: KassaTokens.spaceXxl),
              button,
            ],
          ),
        ),
      );
    }
    // Mit dem Block rollt nur der Block; die Taste bleibt unten stehen.
    return Padding(
      key: const Key('sold-out-sheet'),
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...head,
          const SizedBox(height: KassaTokens.spaceLg),
          Flexible(child: _AllergenBlock(allergens: item.allergens)),
          const SizedBox(height: KassaTokens.spaceXxl),
          button,
        ],
      ),
    );
  }
}

/// Der Block "Allergene" unter dem Namen (`sold-out-allergens`): je Buchstabe
/// eine Zeile mit Buchstabe und Name in der Bediensprache, oder der Satz für
/// "keine", oder der Satz für "nicht erfasst". Rollt, wenn der Platz fehlt.
class _AllergenBlock extends StatelessWidget {
  const _AllergenBlock({required this.allergens});

  final Set<String>? allergens;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final set = allergens;
    final Widget content;
    if (set == null) {
      content = _Sentence(
        key: const Key('sold-out-allergens-unknown'),
        text: l.allergenSoldOutUnknown,
        color: c.ink2,
      );
    } else if (set.isEmpty) {
      content = _Sentence(
        key: const Key('sold-out-allergens-none'),
        text: l.allergenSoldOutNone,
        color: c.ink,
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: KassaTokens.spaceXs),
            child: Text(
              l.allergenRowLabel,
              style: text.labelLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: c.ink2,
              ),
            ),
          ),
          for (final letter in sortedAllergens(set))
            _LetterRow(
              key: Key('sold-out-allergens-$letter'),
              letter: letter,
              name: allergenName(l, letter),
            ),
        ],
      );
    }
    return SingleChildScrollView(
      key: const Key('sold-out-allergens'),
      child: content,
    );
  }
}

class _Sentence extends StatelessWidget {
  const _Sentence({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceXs),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

/// Eine Zeile des Blocks: Buchstabe (immer von links nach rechts) und Name.
class _LetterRow extends StatelessWidget {
  const _LetterRow({super.key, required this.letter, required this.name});

  final String letter;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: '$letter, $name',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceXs),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Ltr(
                child: Text(
                  letter,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: text.titleLarge!.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: c.accentInk,
                  ),
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceLg),
            Expanded(
              child: Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium!.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
