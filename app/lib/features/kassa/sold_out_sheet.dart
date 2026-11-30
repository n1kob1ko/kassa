// "Heute ausverkauft" (Stufe 3a, Spec 5.3): das Blatt nach einem langen Tipp
// auf eine Artikeltaste. Es zeigt den Namen und eine große Taste: sperrt den
// Artikel für heute, oder, wenn er gesperrt ist, "Wieder da". Das darf jede
// angemeldete Person.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/close_if_current.dart';
import '../../ui/language_picker.dart' show showKassaSheet;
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
    return SingleChildScrollView(
      child: Padding(
        key: const Key('sold-out-sheet'),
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
                      style: Theme.of(context).textTheme.bodyMedium!
                          .copyWith(fontWeight: FontWeight.w700, color: c.ink2),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: KassaTokens.spaceXxl),
            if (blocked ?? false)
              PrimaryButton(
                key: const Key('sold-out-clear'),
                label: l.soldOutBack,
                onPressed: _busy ? null : () => _change(false),
              )
            else
              PrimaryButton(
                key: const Key('sold-out-mark'),
                label: l.soldOutToday,
                onPressed: _busy || blocked == null
                    ? null
                    : () => _change(true),
              ),
          ],
        ),
      ),
    );
  }
}
