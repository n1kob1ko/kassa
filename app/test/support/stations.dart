// Helfer für Tests rund um Stationen und Gänge. Keine Erwartungen.

import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/station.dart';

import 'demo_fixtures.dart';
import 'orders.dart';

/// [s] mit der weiteren Station Bar; [categories] (Vorgabe: die Getränke)
/// gehören danach zur Bar.
RegisterSettings withBar(
  RegisterSettings s, {
  Set<String> categories = const {'getraenke'},
}) => s.copyWith(
  stations: [
    ...s.stations,
    const Station(key: 'bar'),
  ],
  categoryStations: {
    ...s.categoryStations,
    for (final c in categories) c: 'bar',
  },
);

/// Die Kennung der Bestellung aus [placeWithCourses].
const tisch5GaengeId = 'bestellung-tisch-5-gaenge';

/// "Tisch 5 mit Gängen": eine Runde mit Cola (sofort) und Huhn Bowl im
/// 2. Gang. Mit [routing] druckt, wer dort druckt; sonst nur die Küche.
Future<Order> placeWithCourses(
  OrderRepository orders, {
  Staff? staff,
  StationRouting? routing,
  String orderId = tisch5GaengeId,
  String roundId = 'tisch-5-gaenge-runde-1',
}) async {
  final lines = const Cart.empty()
      .add(cola)
      .nextCourse(1)
      .add(huhnBowl, options: [xxl, nudeln]);
  final placed = await orders.placeRound(
    orderId: orderId,
    kind: OrderKind.table,
    number: 5,
    roundId: roundId,
    lines: lines,
    staff: staff ?? orderStaff,
    kitchenOn: true,
    kitchenSkipCategories: const {},
    routing: routing,
  );
  return placed.order;
}
