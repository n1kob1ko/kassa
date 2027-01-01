// Lager, Ansicht "Nachkaufen" (1.23.0): was unter dem Mindestbestand liegt
// oder leer ist, mit der Menge zum Kaufen, je Zeile "Geliefert"; oben
// "Einkaufsliste drucken".

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../devices/device_providers.dart' show receiptPrinterProvider;
import '../../devices/escpos.dart';
import '../../devices/printer.dart';
import '../../domain/shopping_list_layout.dart';
import '../../domain/stock.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/primary_button.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../login/session.dart';
import 'stock_texts.dart';
import 'stock_widgets.dart';

class ShoppingTab extends ConsumerStatefulWidget {
  const ShoppingTab({super.key, required this.onOpen});

  /// Öffnet eine Ware unter "Bestand" (Tipp auf die Zeile).
  final ValueChanged<String> onOpen;

  @override
  ConsumerState<ShoppingTab> createState() => _ShoppingTabState();
}

class _ShoppingTabState extends ConsumerState<ShoppingTab> {
  bool _printing = false;
  PrintProblem? _problem;
  final Set<String> _booking = {};

  Future<void> _print() async {
    if (_printing) return;
    setState(() {
      _printing = true;
      _problem = null;
    });
    PrintProblem? problem;
    try {
      final settings = await ref.read(settingsRepositoryProvider).current();
      final levels = await ref.read(stockRepositoryProvider).levels();
      final business =
          (await ref.read(catalogRepositoryProvider).current())
              ?.business
              .name ??
          '';
      final columns = settings.printerColumns;
      final printedAt = ref.read(clockProvider).now();
      final outcome = await ref
          .read(receiptPrinterProvider)
          .printRaster(
            () async => encodeEscPos(
              layoutShoppingList(
                levels,
                businessName: business,
                printedAt: printedAt,
                columns: columns,
              ),
              columns: columns,
            ),
          );
      problem = outcome.ok ? null : outcome.problem;
    } catch (_) {
      problem = PrintProblem.unreachable;
    }
    if (!mounted) return;
    setState(() {
      _printing = false;
      _problem = problem;
    });
    if (problem == null) {
      showUndoToast(
        context,
        message: L10n.of(context).stockPrinted,
        viewKey: const Key('shopping-printed-toast'),
        liveRegion: true,
      );
    }
  }

  Future<void> _delivered(StockLevel level) async {
    final buy = level.buyMilli;
    if (buy == null || _booking.contains(level.item.id)) return;
    _booking.add(level.item.id);
    final l = L10n.of(context);
    final repo = ref.read(stockRepositoryProvider);
    int? moveId;
    try {
      moveId = await repo.book(
        level.item.id,
        StockMoveKind.delivery,
        buy,
        staff: ref.read(sessionProvider),
      );
    } catch (_) {
      // Die Zeile bleibt stehen; ein neuer Tipp versucht es wieder.
    } finally {
      _booking.remove(level.item.id);
    }
    if (!mounted || moveId == null) return;
    final id = moveId;
    showUndoToast(
      context,
      message: l.stockDeliveredToast(
        level.item.name,
        stockAmount(context, buy, level.item.unit),
      ),
      viewKey: const Key('stock-booked-toast'),
      onUndo: () async {
        try {
          await repo.undoMove(id);
        } catch (_) {}
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final levels = ref.watch(stockLevelsProvider).value;
    if (levels == null) return ColoredBox(color: c.ground);
    final due = [
      for (final x in levels)
        if (x.onShoppingList) x,
    ];

    final list = due.isEmpty
        ? StockEmpty(
            key: const Key('shopping-empty'),
            title: l.stockShoppingEmpty,
            body: levels.isEmpty ? l.stockEmptyBody : l.stockShoppingEmptyBody,
          )
        : ListView.builder(
            key: const Key('shopping-list'),
            itemCount: due.length,
            itemBuilder: (context, i) {
              final level = due[i];
              final buy = level.buyMilli;
              return StockRow(
                key: ValueKey('shopping-row-${level.item.id}'),
                title: level.item.name,
                subtitle: l.stockShoppingStock(
                  stockAmount(context, level.milli, level.item.unit),
                ),
                leading: Icon(
                  level.status == StockStatus.empty
                      ? LucideIcons.circleAlert
                      : LucideIcons.triangleAlert,
                  size: 22,
                  color: level.status == StockStatus.empty ? c.red : c.warnInk,
                ),
                onTap: () => widget.onOpen(level.item.id),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        buy == null
                            ? l.stockShoppingNoAmount
                            : l.stockShoppingBuy(buyText(context, level)),
                        textAlign: TextAlign.end,
                        style: text.bodyLarge!.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: buy == null ? c.ink2 : c.ink,
                        ),
                      ),
                    ),
                    if (buy != null) ...[
                      const SizedBox(width: KassaTokens.spaceXl),
                      SizedBox(
                        width: 150,
                        child: PrimaryButton(
                          key: Key('shopping-delivered-${level.item.id}'),
                          label: l.stockDelivered,
                          filled: false,
                          height: KassaTokens.smallActionHeight,
                          onPressed: () => _delivered(level),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_problem case final problem?)
            Padding(
              padding: const EdgeInsets.only(bottom: KassaTokens.spaceMd),
              child: Text(
                printProblemText(l, problem),
                key: const Key('shopping-print-failed'),
                style: text.bodySmall!.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: c.red,
                ),
              ),
            ),
          Expanded(child: StockCard(child: list)),
          const SizedBox(height: KassaTokens.spaceMd),
          StockAddButton(
            key: const Key('shopping-print'),
            label: l.stockPrint,
            icon: LucideIcons.printer,
            onTap: _printing ? null : _print,
          ),
        ],
      ),
    );
  }
}
