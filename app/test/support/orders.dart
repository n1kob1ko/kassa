// Helfer für Tests rund um Bestellungen. Keine Erwartungen.

import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';

import 'demo_fixtures.dart';

/// Wer bestellt, wenn ein Test niemanden nennt.
const orderStaff = Staff(id: 'kellner', name: 'Kellner', role: StaffRole.staff);

/// Die Kennung der Bestellung an Tisch 5 aus [tisch5].
const tisch5Id = 'bestellung-tisch-5';

/// Tisch 5 mit Küche an: Runde 1 (2 × Cola, Huhn Bowl XXL mit Nudeln),
/// Runde 2 (Teigtaschen). Offen 24,70 €.
Future<Order> tisch5(OrderRepository orders, {Staff? staff}) async {
  final who = staff ?? orderStaff;
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-1',
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: who,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  final second = await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-2',
    lines: const Cart.empty().add(teigtaschen),
    staff: who,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  return second.order;
}

/// Die Zeile von [order] mit dem Artikel [itemId].
OrderLine lineOfItem(Order order, String itemId) =>
    order.lines.firstWhere((l) => l.snapshot.itemId == itemId);

/// Der Bon für [order]: je Artikel-Kennung in [units] so viele Stück; ohne
/// [units] alles Offene.
Cart billOf(Order order, [Map<String, int>? units]) =>
    Cart.forOrder(CartOrderRef(orderId: order.id, name: order.nameDe), [
      if (units == null)
        for (final l in order.openLines) (line: l, quantity: l.openQuantity)
      else
        for (final e in units.entries)
          (line: lineOfItem(order, e.key), quantity: e.value),
    ]);
