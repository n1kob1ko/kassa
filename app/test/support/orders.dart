// Helfer für Tests rund um Bestellungen. Keine Erwartungen.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:material_ui/material_ui.dart';

import 'demo_fixtures.dart';
import 'kassa_pump.dart';
import 'pump.dart';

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

/// Eine Bestellung an Tisch [number] mit einer Runde (Cola und Teigtaschen),
/// Küche an. Kennung `bestellung-tisch-<number>`.
Future<Order> tableOrder(
  OrderRepository orders, {
  required int number,
  Staff? staff,
}) async {
  final placed = await orders.placeRound(
    orderId: 'bestellung-tisch-$number',
    kind: OrderKind.table,
    number: number,
    roundId: 'tisch-$number-runde-1',
    lines: const Cart.empty().add(cola).add(teigtaschen),
    staff: staff ?? orderStaff,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  return placed.order;
}

/// Die Zeile von [order] mit dem Artikel [itemId].
OrderLine lineOfItem(Order order, String itemId) =>
    order.lines.firstWhere((l) => l.snapshot.itemId == itemId);

/// Storniert vor der Rechnung 1 Stück des Artikels [itemId] von [order]
/// (Grund "Falsch boniert", Küche aus).
Future<Order> cancelOne(
  OrderRepository orders,
  Order order,
  String itemId, {
  Staff? staff,
}) async => (await orders.cancel(
  order.id,
  lineId: lineOfItem(order, itemId).id,
  quantity: 1,
  reason: CancelReason.wrongEntry,
  staff: staff ?? orderStaff,
  kitchenOn: false,
)).order;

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

/// Startet die Kassa wie [pumpKassa] (Anna ist angemeldet) mit der Uhr auf
/// [at] (Vorgabe 17.11.2026, 18:42) und stellt sie auf Restaurant mit
/// [tables] Tischen. [extra] kommt zu den Ersatzteilen dazu (etwa eine
/// falsche Küche).
Future<void> pumpRestaurant(
  WidgetTester t, {
  DateTime? at,
  int tables = 12,
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  List<Override> extra = const [],
}) async {
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(at ?? DateTime(2026, 11, 17, 18, 42)),
      ),
      ...extra,
    ],
    size: size,
    brightness: brightness,
    textScale: textScale,
  );
  await setSettings(
    t,
    (s) =>
        s.copyWith(registerKind: RegisterKind.restaurant, tableCount: tables),
  );
}

/// Die Bestellungen der laufenden Kassa.
OrderRepository ordersOf(WidgetTester t) =>
    containerOf(t).read(orderRepositoryProvider);

/// Die Person mit [pin] aus der laufenden Kassa (Vorgabe Anna).
Future<Staff> staffOf(WidgetTester t, [String pin = '1234']) async =>
    (await containerOf(t).read(staffRepositoryProvider).findByPin(pin))!;

/// Eine Bestellung nur mit Entwurf (nichts bestellt) an [kind] [number].
Future<void> draftOrder(
  WidgetTester t, {
  required String orderId,
  required OrderKind kind,
  required int number,
  Cart? draft,
  Staff? staff,
}) async {
  await ordersOf(t).saveDraft(
    orderId: orderId,
    kind: kind,
    number: number,
    draft: draft ?? const Cart.empty().add(cola),
    staff: staff ?? await staffOf(t),
  );
  await t.pumpAndSettle();
}
