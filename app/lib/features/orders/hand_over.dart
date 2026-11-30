// "Tisch übergeben" an der Kassa (Stufe 4a, Spec 5.2): übergibt die offene
// Bestellung an eine andere Person und hält fest, wie "Rückgängig" sie
// zurückgibt. Ohne Oberfläche.

import '../../data/order_repository.dart';
import '../../domain/order.dart';
import '../../domain/staff.dart';
import '../kassa/cart_controller.dart';

/// Eine gelungene Übergabe: die Bestellung, wie sie jetzt ist, und [undo].
class HandedOver {
  const HandedOver({required this.order, required this.undo});

  final Order order;

  /// "Rückgängig": gibt die Bestellung an die Person von vorher zurück, wenn
  /// sie noch offen, nicht gesperrt und noch bei der Person ist, die sie
  /// bekam. Sonst bleibt sie, wie sie ist. Wirft nie.
  final Future<void> Function() undo;
}

/// Übergibt die Bestellung [orderId] an [to], als [by]. Wartet zuerst auf
/// die schon angestoßenen Schreibvorgänge des Entwurfs ([CartController.
/// afterDraftWrites]): was unter "Neu" liegt, steht dann als Entwurf an der
/// Bestellung, und der Bon wird nie anders gelesen, als er zu sehen war.
///
/// `null`, wenn es nicht ging (die Bestellung ist gesperrt, zu Ende oder
/// nicht zu lesen); an der Bestellung ist dann nichts geändert.
Future<HandedOver?> handOverOrder({
  required OrderRepository orders,
  required CartController cart,
  required String orderId,
  required Staff to,
  required Staff by,
}) async {
  try {
    return await cart.afterDraftWrites(() async {
      final before = await orders.find(orderId);
      if (before == null) return null;
      final order = await orders.handOver(orderId, to: to, by: by);
      return HandedOver(
        order: order,
        undo: () async {
          try {
            await orders.handBack(
              [orderId],
              ownerId: to.id,
              backId: before.ownerId,
              backName: before.ownerName,
              by: by,
            );
          } catch (_) {
            // Ein Fehler hier lässt die Bestellung, wie sie ist.
          }
        },
      );
    });
  } catch (_) {
    return null;
  }
}
