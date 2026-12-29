// 1.22.0: Ein Artikel kommt in eine andere Kategorie. Große Tasten, die
// jetzige Kategorie ist markiert und tut nichts.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';

/// Öffnet das Blatt; die Antwort ist die gewählte Kategorie oder `null`.
Future<String?> showCategoryPicker(
  BuildContext context, {
  required List<Category> categories,
  required String currentId,
}) => showKassaSheet<String>(
  context,
  tall: true,
  builder: (context) =>
      CategoryPicker(categories: categories, currentId: currentId),
);

class CategoryPicker extends ConsumerWidget {
  const CategoryPicker({
    super.key,
    required this.categories,
    required this.currentId,
  });

  final List<Category> categories;
  final String currentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final name = ref.watch(menuTextProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SingleChildScrollView(
      key: const Key('category-picker'),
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
          Text(l.itemsMoveTitle, style: text.headlineMedium),
          const SizedBox(height: KassaTokens.spaceXxl),
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 560 ? 3 : 2;
              const gap = KassaTokens.spaceMd;
              final width = (box.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final k in categories)
                    SizedBox(
                      width: width,
                      child: Pressable(
                        key: Key('move-to-${k.id}'),
                        onTap: k.id == currentId
                            ? null
                            : () => Navigator.of(context).pop(k.id),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 64),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: k.id == currentId ? c.accentSoft : c.fill,
                            borderRadius: BorderRadius.circular(
                              KassaTokens.radiusXl,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name(k.name),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyLarge!.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: k.id == currentId
                                        ? c.accentInk
                                        : c.ink,
                                  ),
                                ),
                              ),
                              if (k.id == currentId)
                                Icon(
                                  LucideIcons.check,
                                  size: 22,
                                  color: c.accentInk,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
