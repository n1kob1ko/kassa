// Der Bereich "Kassa" im Restaurant: zuerst die Übersicht "Tische", von dort
// "Sofort kassieren" (die Kassa von heute mit der Taste "Tische") oder eine
// Bestellung.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../data/providers.dart';
import '../../domain/cart.dart';
import '../../domain/order.dart';
import '../kassa/cart_controller.dart';
import '../kassa/kassa_screen.dart';
import '../kassa/unclear_card_payment.dart' show unclearCardPaymentsProvider;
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

/// Die Bestellung [orderId] an [kind] [number] ist offen am Bildschirm. Der
/// Bon steht auf ihrem Entwurf.
class _Order extends _View {
  const _Order({
    required this.orderId,
    required this.kind,
    required this.number,
  });

  final String orderId;
  final OrderKind kind;
  final int number;
}

/// Der Bereich "Kassa" bei Art Restaurant. Beginnt immer mit der Übersicht,
/// auch nach einem Wechsel der Art in den Einstellungen.
///
/// Wer eine Bestellung verlässt ("Tische", nach "Bestellen", "Zurück" des
/// Tablets, gesperrt oder zu Ende, ein anderer Bereich, Abmelden), kommt zur
/// Übersicht, und der Bon steht wieder auf dem Sofort-Bon.
class RestaurantKassa extends ConsumerStatefulWidget {
  const RestaurantKassa({super.key});

  @override
  ConsumerState<RestaurantKassa> createState() => _RestaurantKassaState();
}

class _RestaurantKassaState extends ConsumerState<RestaurantKassa> {
  _View _view = const _Tables();

  /// Für [dispose]: dort gibt es kein `ref` mehr.
  late final CartController _cart = ref.read(cartProvider.notifier);

  void _show(_View view) => setState(() => _view = view);

  @override
  void initState() {
    super.initState();
    // Gleich lesen, damit [dispose] es hat.
    _cart;
  }

  @override
  void dispose() {
    // Der Bereich geht (anderer Bereich, Einstellungen, Abmelden): stand der
    // Bon für eine Bestellung, ist er wieder der Sofort-Bon. Der Entwurf der
    // Bestellung ist schon gespeichert.
    unawaited(_cart.backToInstant());
    super.dispose();
  }

  /// "Sofort kassieren": der Bon ist der Sofort-Bon (stand er für eine
  /// Bestellung, liest die Kassa ihn neu), dann die Kassa von heute.
  Future<void> _openInstant() async {
    await _cart.backToInstant();
    if (mounted) _show(const _Instant());
  }

  /// Öffnet eine Bestellung: der Bon wird ihr Entwurf.
  void _edit(String orderId, OrderKind kind, int number, Cart draft) {
    _cart.editOrder(orderId: orderId, kind: kind, number: number, draft: draft);
    _show(_Order(orderId: orderId, kind: kind, number: number));
  }

  /// Ein freier Tisch: eine neue Bestellung. Gespeichert ist sie erst mit
  /// der ersten Zeile.
  void _openTable(int number) =>
      _edit(const Uuid().v4(), OrderKind.table, number, const Cart.empty());

  /// Eine offene Bestellung mit ihrem Entwurf. Ist sie inzwischen gesperrt
  /// oder zu Ende, bleibt die Übersicht.
  Future<void> _openOrder(String orderId) async {
    final order = await ref.read(orderRepositoryProvider).find(orderId);
    if (!mounted || order == null) return;
    if (order.isLocked || order.state != OrderState.open) return;
    if (_view is! _Tables) return;
    _edit(order.id, order.kind, order.number, order.draft);
  }

  /// Eine neue Bestellung an der Theke mit der nächsten freien Nummer.
  Future<void> _newCounter() async {
    final number = await ref.read(orderRepositoryProvider).nextCounterNumber();
    if (!mounted || _view is! _Tables) return;
    _edit(const Uuid().v4(), OrderKind.counter, number, const Cart.empty());
  }

  /// Zurück zur Übersicht; der Bon wird wieder der Sofort-Bon. Die Übersicht
  /// steht sofort da, sie wartet nicht auf das Lesen des Sofort-Bons.
  void _leaveOrder() {
    if (!mounted) return;
    _show(const _Tables());
    unawaited(_cart.backToInstant());
  }

  @override
  Widget build(BuildContext context) {
    return switch (_view) {
      _Instant() => KassaScreen(
        key: const Key('restaurant-instant'),
        mode: InstantMode(onTables: () => _show(const _Tables())),
      ),
      _Order(:final orderId, :final kind, :final number) => PopScope(
        canPop: false,
        // "Zurück" des Tablets verlässt die Bestellung. Das Blatt zur
        // unklaren Kartenzahlung hat Vorrang.
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (ref.read(unclearCardPaymentsProvider).isNotEmpty) return;
          _leaveOrder();
        },
        child: KassaScreen(
          key: ValueKey('order-$orderId'),
          mode: OrderMode(
            orderId: orderId,
            kind: kind,
            number: number,
            onTables: _leaveOrder,
            // "Zahlen" (Alles oder Getrennt) bauen Task 12 und 13.
            onPay: (_) {},
          ),
        ),
      ),
      _Tables() => TablesScreen(
        onInstant: _openInstant,
        onOpenTable: _openTable,
        onOpenOrder: _openOrder,
        onNewCounter: _newCounter,
      ),
    };
  }
}
