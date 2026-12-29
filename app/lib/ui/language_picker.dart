import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart' show appLanguageProvider;
import '../core/app_language.dart';
import '../data/providers.dart';
import '../l10n/generated/l10n.dart';
import 'close_if_current.dart';
import 'pressable.dart';
import 'tokens.dart';

/// Große Tasten, eine je Sprache, jede mit ihrem Namen in der eigenen
/// Schrift, in Reihen zu je [perRow] (acht Sprachen: zwei Reihen zu vier).
/// Die gewählte ist Petrol mit Haken. Schlüssel der Tasten:
/// `<keyPrefix>-<Kürzel>`, zum Beispiel `language-en`.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.keyPrefix = 'language',
  });

  final AppLanguage value;
  final ValueChanged<AppLanguage> onChanged;
  final String keyPrefix;

  /// Tasten je Reihe: so bleibt jede Taste breit genug für "Hrvatski" in
  /// großer Schrift, und alle acht stehen ohne Blättern da.
  static const int perRow = 4;

  @override
  Widget build(BuildContext context) {
    const all = AppLanguage.values;
    final rows = <List<AppLanguage>>[
      for (var i = 0; i < all.length; i += perRow)
        all.sublist(i, (i + perRow).clamp(0, all.length)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (r, row) in rows.indexed) ...[
          if (r > 0) const SizedBox(height: KassaTokens.spaceMd),
          Row(
            children: [
              for (var i = 0; i < perRow; i++) ...[
                if (i > 0) const SizedBox(width: KassaTokens.spaceMd),
                Expanded(
                  child: i < row.length
                      ? _LanguageButton(
                          key: Key('$keyPrefix-${row[i].name}'),
                          language: row[i],
                          selected: row[i] == value,
                          onTap: () => onChanged(row[i]),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton({
    super.key,
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final instant = MediaQuery.disableAnimationsOf(context);
    final ink = selected ? c.onAccent : c.ink;
    final style = TextStyle(
      fontFamily: KassaTokens.fontFamily,
      fontFamilyFallback: KassaTokens.fontFallback,
      fontSize: 16,
      fontWeight: FontWeight.w800,
      height: 1.2,
      color: ink,
    );
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: language.nativeName,
      child: AnimatedContainer(
        duration: instant ? Duration.zero : KassaTokens.motionFast,
        curve: Curves.linear,
        height: KassaTokens.languageButtonHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.accent : c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            const tick = 18.0;
            const gap = KassaTokens.spaceSm;
            const pad = KassaTokens.spaceMd;
            final name = Text(
              language.nativeName,
              // Der Name steht in seiner eigenen Sprache, auch auf einem
              // deutschen Bildschirm: Schrift und Zeichen wählt Flutter
              // nach dieser Sprache.
              locale: language.locale,
              style: style,
            );
            // Passt der Name nicht auf die Taste (große Schrift), schrumpft
            // er; passt er, bleibt alles, wie es war.
            final fitted = FittedBox(fit: BoxFit.scaleDown, child: name);
            // Haken und Name nebeneinander, wenn beide in den Platz zwischen
            // den Rändern passen.
            final painter = TextPainter(
              text: TextSpan(text: language.nativeName, style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
              locale: language.locale,
              maxLines: 1,
            )..layout();
            final nameWidth = painter.width;
            painter.dispose();
            final together = nameWidth + tick + gap <= box.maxWidth - 2 * pad;
            if (!selected || together) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: pad),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Gewählt nicht nur durch Farbe: der Haken.
                    if (selected) ...[
                      Icon(LucideIcons.check, size: tick, color: ink),
                      const SizedBox(width: gap),
                    ],
                    Flexible(child: fitted),
                  ],
                ),
              );
            }
            // Zu eng für beide: der Haken steht als kleines Zeichen in der
            // Ecke am Anfang der Taste, der Name wie auf den anderen Tasten
            // in der Mitte mit demselben Rand.
            return SizedBox(
              width: box.maxWidth,
              height: box.maxHeight,
              child: Stack(
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: pad),
                      child: fitted,
                    ),
                  ),
                  PositionedDirectional(
                    top: KassaTokens.spaceSm - 2,
                    start: KassaTokens.spaceSm - 2,
                    child: Icon(LucideIcons.check, size: 12, color: ink),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Öffnet die Tasten der Sprachen als Blatt von unten (Anmeldebildschirm). Es lässt
/// sich nach unten wischen und mit einem Tipp daneben schließen. Ein Tipp auf
/// eine Sprache schließt es und stellt sofort um.
Future<void> showLanguageSheet(BuildContext context, WidgetRef ref) =>
    showKassaSheet(context, builder: (context) => const _LanguageSheet());

/// Ein Blatt von unten im Stil der App: Karte mit Griff, Abdunkelung, lässt
/// sich nach unten wischen und mit einem Tipp daneben schließen. Mit
/// [tall] darf das Blatt höher als die Vorgabe werden (ein Blatt mit einer
/// langen Liste und fester Taste unten).
Future<T?> showKassaSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool tall = false,
}) {
  final c = KassaColors.of(context);
  final instant = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: tall,
    backgroundColor: c.card,
    barrierColor: KassaTokens.scrim,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(KassaTokens.radiusCard),
      ),
    ),
    sheetAnimationStyle: instant
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: KassaTokens.motionSnack,
            reverseDuration: KassaTokens.motionFade,
            curve: KassaTokens.motionCurve,
          ),
    builder: builder,
  );
}

class _LanguageSheet extends ConsumerWidget {
  const _LanguageSheet();

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    AppLanguage language,
  ) async {
    final repo = ref.read(settingsRepositoryProvider);
    if (!closeIfCurrent(ModalRoute.of(context))) return;
    try {
      await repo.save((await repo.current()).copyWith(language: language));
    } catch (_) {
      // Gescheitert: die Taste zeigt weiter die bisherige Sprache.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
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
          Text(
            L10n.of(context).languageSheetTitle,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: KassaTokens.spaceXxl),
          LanguagePicker(
            value: ref.watch(appLanguageProvider),
            onChanged: (l) => _choose(context, ref, l),
          ),
        ],
      ),
    );
  }
}
