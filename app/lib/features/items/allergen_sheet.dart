// Die Allergene eines Artikels (Stufe 3b, Spec 5.3): das Blatt unter
// "Artikel" mit den 14 Schaltern. Erst "Speichern" schreibt; Zurück, der
// Zurück-Knopf von Android und ein Tipp daneben ändern nichts.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/allergen.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/allergen_texts.dart';
import '../../ui/app_toggle.dart';
import '../../ui/close_if_current.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/outlined_danger_button.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import 'item_detail.dart' show FailedHint;

/// Öffnet das Blatt (`allergen-sheet`) für [item]. Es startet mit dem Stand
/// des Artikels und schließt sich nach "Speichern" oder "Wieder auf nicht
/// erfasst", sobald das Schreiben gelungen ist.
Future<void> showAllergenSheet(BuildContext context, Item item) =>
    showKassaSheet<void>(
      context,
      tall: true,
      builder: (context) => AllergenSheet(item: item),
    );

/// Der Inhalt des Blatts: Kopf mit Zurück und dem Namen des Artikels, die 14
/// Schalter zum Rollen, unten fest "Speichern" (und "Wieder auf nicht
/// erfasst", wenn beim Artikel schon etwas erfasst ist).
class AllergenSheet extends ConsumerStatefulWidget {
  const AllergenSheet({super.key, required this.item});

  final Item item;

  @override
  ConsumerState<AllergenSheet> createState() => _AllergenSheetState();
}

class _AllergenSheetState extends ConsumerState<AllergenSheet> {
  late final Set<String> _on = {...?widget.item.allergens};

  /// Vom Tipp bis zum Ergebnis: ein zweiter Tipp tut nichts.
  bool _busy = false;
  bool _failed = false;

  /// Die Rückfrage vor "Wieder auf nicht erfasst" steht unten statt der zwei
  /// Tasten. Sie betrifft den gespeicherten Stand, darum schalten die
  /// Schalter solange nicht.
  bool _asking = false;

  void _toggle(String letter, bool on) {
    if (_busy || _asking) return;
    setState(() {
      _failed = false;
      if (on) {
        _on.add(letter);
      } else {
        _on.remove(letter);
      }
    });
  }

  /// Schreibt [value] (null: wieder nicht erfasst). Gelingt es, geht das
  /// Blatt zu, wenn es noch oben liegt; sonst bleibt es mit dem Satz offen.
  Future<void> _write(Set<String>? value) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final route = ModalRoute.of(context);
    try {
      await ref
          .read(catalogRepositoryProvider)
          .setItemAllergens(widget.item.id, value);
      closeIfCurrent(route);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height;
    final recorded = widget.item.allergens != null;
    final route = ModalRoute.of(context);
    final name = ref.watch(menuTextProvider)(widget.item.name);
    return SizedBox(
      key: const Key('allergen-sheet'),
      // Unter dem Griff des Blatts, mit etwas Luft nach oben.
      height: height * 0.9 - 48,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: KassaTokens.spaceMd,
              end: KassaTokens.spaceHuge,
            ),
            child: Row(
              children: [
                Pressable(
                  key: const Key('allergen-back'),
                  onTap: () => closeIfCurrent(route),
                  semanticLabel: l.allergenBack,
                  minTapSize: const Size(
                    KassaTokens.smallActionHeight,
                    KassaTokens.smallActionHeight,
                  ),
                  child: Icon(
                    directionalIcon(
                      context,
                      ltr: LucideIcons.chevronLeft,
                      rtl: LucideIcons.chevronRight,
                    ),
                    size: 28,
                    color: c.ink,
                  ),
                ),
                const SizedBox(width: KassaTokens.spaceXs),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: const Key('allergen-list'),
              padding: const EdgeInsets.symmetric(
                horizontal: KassaTokens.spaceHuge,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final letter in allergenLetters)
                    _AllergenRow(
                      key: Key('allergen-toggle-$letter'),
                      letter: letter,
                      name: allergenName(l, letter),
                      on: _on.contains(letter),
                      onChanged: (on) => _toggle(letter, on),
                    ),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsetsDirectional.fromSTEB(
              KassaTokens.spaceHuge,
              KassaTokens.spaceXl,
              KassaTokens.spaceHuge,
              KassaTokens.spaceXl + bottom,
            ),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_asking) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      l.allergenResetQuestion,
                      key: const Key('allergen-reset-question'),
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                  ),
                  if (_failed) const FailedHint(),
                  const SizedBox(height: KassaTokens.spaceXl),
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          key: const Key('allergen-reset-back'),
                          label: l.allergenResetBack,
                          filled: false,
                          height: 60,
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                  _asking = false;
                                  _failed = false;
                                }),
                        ),
                      ),
                      const SizedBox(width: KassaTokens.spaceLg),
                      Expanded(
                        child: KeyedSubtree(
                          key: const Key('allergen-reset-confirm'),
                          child: OutlinedDangerButton(
                            label: l.allergenResetConfirm,
                            onPressed: _busy ? null : () => _write(null),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                if (_failed) const FailedHint(),
                // Beide Tasten gleich hoch, auch wenn ein Text zwei Zeilen hat.
                IntrinsicHeight(
                  child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 3,
                      child: _SheetButton(
                        key: const Key('allergen-save'),
                        label: _on.isEmpty
                            ? l.allergenSaveNone
                            : l.allergenSave,
                        onTap: _busy ? null : () => _write({..._on}),
                      ),
                    ),
                    if (recorded) ...[
                      const SizedBox(width: KassaTokens.spaceLg),
                      Expanded(
                        flex: 2,
                        child: _SheetButton(
                          key: const Key('allergen-reset'),
                          label: l.allergenReset,
                          outlined: true,
                          onTap: _busy
                              ? null
                              : () => setState(() {
                                  _asking = true;
                                  _failed = false;
                                }),
                        ),
                      ),
                    ],
                  ],
                  ),
                ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Eine Zeile des Blatts: großer Buchstabe, Name und Schalter; die ganze
/// Zeile schaltet (mindestens 56 dp hoch).
class _AllergenRow extends StatelessWidget {
  const _AllergenRow({
    super.key,
    required this.letter,
    required this.name,
    required this.on,
    required this.onChanged,
  });

  final String letter;
  final String name;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      toggled: on,
      label: '$letter, $name',
      excludeSemantics: true,
      onTap: () => onChanged(!on),
      child: Pressable(
        onTap: () => onChanged(!on),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: KassaTokens.smallActionHeight,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: c.line,
                width: KassaTokens.borderThin,
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                child: Ltr(
                  child: Text(
                    letter,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: text.titleLarge!.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: on ? c.accentInk : c.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: KassaTokens.spaceXl),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: KassaTokens.spaceMd,
                  ),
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
              ),
              // Der Schalter malt nur; getippt wird die ganze Zeile.
              ExcludeSemantics(
                child: IgnorePointer(
                  child: SizedBox(
                    width: 64,
                    child: AppToggle(
                      value: on,
                      onChanged: (_) {},
                      label: '',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eine Taste unten im Blatt: gefüllt (Speichern) oder nur umrandet (Wieder
/// auf nicht erfasst). Der Text darf auf zwei Zeilen laufen.
class _SheetButton extends StatelessWidget {
  const _SheetButton({
    super.key,
    required this.label,
    required this.onTap,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: outlined ? null : c.accent,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: outlined
              ? Border.all(color: c.ink2, width: KassaTokens.borderStrong)
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge!.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: outlined ? c.ink : c.onAccent,
          ),
        ),
      ),
    );
  }
}
