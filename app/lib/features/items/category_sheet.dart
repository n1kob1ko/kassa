// 1.22.0: Kategorie anlegen oder bearbeiten, mit "Bon geht an" (Küche,
// weitere Stationen dieser Kassa, Kein Zettel) und "Kategorie entfernen".

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../domain/catalog.dart';
import '../../domain/station.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../settings/category_station_list.dart';
import 'item_detail.dart' show FailedHint;
import 'name_entry.dart';

/// Öffnet das Blatt. Ohne [category] legt es eine neue Kategorie an. Die
/// Antwort ist die Kennung der neuen Kategorie, sonst `null`.
Future<String?> showCategorySheet(BuildContext context, {Category? category}) =>
    showKassaSheet<String>(
      context,
      tall: true,
      builder: (context) => CategorySheet(category: category),
    );

class CategorySheet extends ConsumerStatefulWidget {
  const CategorySheet({super.key, this.category});

  /// Die Kategorie zum Bearbeiten; `null` heißt neu.
  final Category? category;

  @override
  ConsumerState<CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<CategorySheet> {
  late final _name = TextEditingController(text: widget.category?.name ?? '')
    ..addListener(() => setState(() {}));
  String? _target;
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Der gekürzte Name. Ein unveränderter Name aus der Speisekarten-Datei
  /// gilt auch, wenn er länger ist als am Tablet erlaubt: sonst ginge "Bon
  /// geht an" bei solchen Kategorien nicht zu speichern.
  String? get _cleanName {
    final old = widget.category;
    if (old != null && _name.text.trim() == old.name.trim()) return old.name;
    return cleanCatalogName(_name.text);
  }

  Future<void> _save(RegisterSettings settings) async {
    final name = _cleanName;
    if (name == null || _busy) return;
    setState(() => _busy = true);
    final catalog = ref.read(catalogRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final old = widget.category;
    try {
      final id = old == null ? await catalog.createCategory(name) : old.id;
      if (old != null && name != old.name) {
        await catalog.updateCategory(id, name: name);
      }
      final target = _target;
      if (target != null) {
        await settingsRepo.save(
          assignCategoryTarget(await settingsRepo.current(), id, target),
        );
      }
      if (mounted) Navigator.of(context).pop(old == null ? id : null);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _remove() async {
    final category = widget.category!;
    final catalog = ref.read(catalogRepositoryProvider);
    final l = L10n.of(context);
    final name = ref.read(menuTextProvider)(category.name);
    try {
      await catalog.updateCategory(category.id, archived: true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    Navigator.of(context).pop();
    showUndoToast(
      context,
      overlay: overlay,
      message: l.categoryRemoved(name),
      onUndo: () => catalog.updateCategory(category.id, archived: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final settings =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final category = widget.category;
    final editing = category != null;
    final target =
        _target ??
        (editing ? categoryTarget(settings, category.id) : kitchenStation);
    final activeCount = editing
        ? (ref.watch(catalogStreamProvider).value?.items ?? const <Item>[])
              .where((i) => i.categoryId == category.id)
              .length
        : 0;
    final canSave = _cleanName != null && !_busy;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      key: const Key('category-sheet'),
      padding: EdgeInsets.only(bottom: inset),
      child: SingleChildScrollView(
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
              editing ? l.categorySheetEditTitle : l.categorySheetNewTitle,
              style: text.headlineMedium,
            ),
            const SizedBox(height: KassaTokens.spaceXxl),
            CatalogNameField(
              controller: _name,
              label: l.itemsName,
              autofocus: !editing,
            ),
            const SizedBox(height: KassaTokens.spaceXxl),
            Text(
              l.categoryTicketTo,
              style: text.bodyLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: KassaTokens.spaceSm),
            Segmented<String>(
              expand: true,
              segments: categoryTargetSegments(l, settings),
              selected: target,
              keyFor: (v) =>
                  Key('category-target-${v == noTicketTarget ? 'none' : v}'),
              onSelected: (v) => setState(() => _target = v),
            ),
            const SizedBox(height: KassaTokens.spaceSm),
            Text(
              l.categoryTicketToHint,
              style: text.bodySmall!.copyWith(fontSize: 14, color: c.ink2),
            ),
            if (editing) ...[
              const SizedBox(height: KassaTokens.spaceXxl),
              Pressable(
                key: const Key('remove-category'),
                onTap: activeCount == 0 ? _remove : null,
                child: Container(
                  height: KassaTokens.secondaryActionHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                    border: Border.all(
                      color: c.line,
                      width: KassaTokens.borderButton,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.trash2,
                        size: 20,
                        color: activeCount == 0 ? c.red : c.ink2,
                      ),
                      const SizedBox(width: KassaTokens.spaceSm),
                      Text(
                        l.categoryRemove,
                        style: text.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w700,
                          color: activeCount == 0 ? c.red : c.ink2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (activeCount > 0) ...[
                const SizedBox(height: KassaTokens.spaceSm),
                Text(
                  l.categoryRemoveBlocked(activeCount),
                  key: const Key('remove-category-blocked'),
                  style: text.bodySmall!.copyWith(fontSize: 14, color: c.ink2),
                ),
              ],
            ],
            if (_failed) const FailedHint(),
            const SizedBox(height: KassaTokens.spaceXxl),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    key: const Key('cancel-category'),
                    label: l.kassaCancel,
                    filled: false,
                    height: KassaTokens.secondaryActionHeight,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: KassaTokens.spaceMd),
                Expanded(
                  child: PrimaryButton(
                    key: const Key('save-category'),
                    label: editing ? l.itemsSave : l.itemsCreate,
                    labelSize: 17,
                    height: KassaTokens.secondaryActionHeight,
                    onPressed: canSave ? () => _save(settings) : null,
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
