// Der Bereich "Kassa" im Restaurant: zuerst die Übersicht "Tische", von dort
// "Sofort kassieren" (die Kassa von heute mit der Taste "Tische") oder eine
// Bestellung.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../kassa/cart_controller.dart';
import '../kassa/kassa_screen.dart';
import 'tables_screen.dart';

/// Was der Bereich "Kassa" im Restaurant zeigt.
sealed class _View {
  const _View();
}

/// Die Übersicht "Tische".
class _Tables extends _View {
  const _Tables();
}

/// "Sofort kassieren".
class _Instant extends _View {
  const _Instant();
}

/// Eine Bestellung soll öffnen: an einem freien Tisch ([table]), eine
/// offene ([orderId]) oder eine neue an der Theke (beides null). Den
/// Bildschirm der Bestellung hängt Task 10 hier ein; bis dahin bleibt die
/// Übersicht stehen.
class _Order extends _View {
  const _Order({this.table, this.orderId});

  final int? table;
  final String? orderId;
}

/// Der Bereich "Kassa" bei Art Restaurant. Beginnt immer mit der Übersicht,
/// auch nach einem Wechsel der Art in den Einstellungen.
class RestaurantKassa extends ConsumerStatefulWidget {
  const RestaurantKassa({super.key});

  @override
  ConsumerState<RestaurantKassa> createState() => _RestaurantKassaState();
}

class _RestaurantKassaState extends ConsumerState<RestaurantKassa> {
  _View _view = const _Tables();

  void _show(_View view) => setState(() => _view = view);

  /// "Sofort kassieren": der Bon ist der Sofort-Bon (stand er für eine
  /// Bestellung, liest die Kassa ihn neu), dann die Kassa von heute.
  Future<void> _openInstant() async {
    await ref.read(cartProvider.notifier).backToInstant();
    if (mounted) _show(const _Instant());
  }

  @override
  Widget build(BuildContext context) {
    return switch (_view) {
      _Instant() => KassaScreen(
        key: const Key('restaurant-instant'),
        mode: InstantMode(onTables: () => _show(const _Tables())),
      ),
      // Task 10: Bei _Order steht hier der Bildschirm der Bestellung.
      _Tables() || _Order() => TablesScreen(
        onInstant: _openInstant,
        onOpenTable: (n) => _show(_Order(table: n)),
        onOpenOrder: (id) => _show(_Order(orderId: id)),
        onNewCounter: () => _show(const _Order()),
      ),
    };
  }
}
