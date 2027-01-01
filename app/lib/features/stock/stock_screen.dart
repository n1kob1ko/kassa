// Der Bereich Lager der Imbisskasse (1.23.0, nur Chef): oben die drei
// Ansichten Bestand, Nachkaufen (mit Zahl) und Rezepte. Siehe
// docs/superpowers/specs/2027-01-01-imbiss-gastro-lager-design.md.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';
import 'recipe_tab.dart';
import 'shopping_tab.dart';
import 'stock_tab.dart';

enum StockView { stock, shopping, recipes }

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  StockView _view = StockView.stock;
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final due = ref.watch(shoppingCountProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, KassaTokens.spaceMd),
          child: SizedBox(
            height: KassaTokens.receiptHeaderHeight,
            child: Row(
              children: [
                Text(l.stockTitle, style: text.headlineMedium),
                const SizedBox(width: KassaTokens.spaceHuge),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Segmented<StockView>(
                      segments: [
                        (StockView.stock, l.stockViewStock),
                        (
                          StockView.shopping,
                          due == 0
                              ? l.stockViewShopping
                              : l.stockViewShoppingCount(due),
                        ),
                        (StockView.recipes, l.stockViewRecipes),
                      ],
                      selected: _view,
                      keyFor: (v) => Key('stock-view-${v.name}'),
                      onSelected: (v) => setState(() => _view = v),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: switch (_view) {
            StockView.stock => StockTab(
              selectedId: _selectedId,
              onSelect: (id) => setState(() => _selectedId = id),
            ),
            StockView.shopping => ShoppingTab(
              onOpen: (id) => setState(() {
                _selectedId = id;
                _view = StockView.stock;
              }),
            ),
            StockView.recipes => const RecipeTab(),
          },
        ),
      ],
    );
  }
}
