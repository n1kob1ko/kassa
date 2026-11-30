// Ein Abend mit Bar, Gängen und einem ausverkauften Artikel für die Tests der
// Bildschirme in fünf Sprachen (Stufe 3a, Task 16). Keine Erwartungen.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:material_ui/material_ui.dart';

import 'demo_fixtures.dart';
import 'fake_devices.dart';
import 'kassa_pump.dart';
import 'orders.dart';
import 'pump.dart';
import 'stations.dart';

/// Die Bestellungen des Abends.
class StationScene {
  const StationScene({
    required this.chef,
    required this.tisch5,
    this.tisch3,
    this.tisch4,
    this.tisch7,
  });

  final Staff chef;

  /// Tisch 5 mit Cola (sofort) und Huhn Bowl im 2. Gang (wartet).
  final Order tisch5;

  /// Tisch 3: alles bezahlt, das Dessert (2. Gang) wartet.
  final Order? tisch3;

  /// Tisch 4: der 2. Gang ist abgerufen.
  final Order? tisch4;

  /// Tisch 7: der Zettel der Bar ist gescheitert.
  final Order? tisch7;
}

/// Starte die Kassa als Chef in [language], uhr 17.11.2026 19:40, Restaurant
/// mit 12 Tischen, Bar (am Bondrucker) für die Getränke, Gänge an, die Pommes
/// ausverkauft. Mit [imbiss] steht nur Tisch 5 offen und die Kassa ist auf
/// Imbiss gestellt (der Hinweis "1 Bestellung ist offen").
Future<StationScene> pumpStationScene(
  WidgetTester t, {
  required AppLanguage language,
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  bool imbiss = false,
}) async {
  final clock = FixedClock(DateTime(2026, 11, 17, 19, 40));
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(clock: clock),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
    size: size,
    brightness: brightness,
    textScale: textScale,
    pin: '4711',
  );
  await setSettings(
    t,
    (s) => withBar(s).copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
      coursesEnabled: true,
    ),
  );
  final orders = ordersOf(t);
  final chef = await staffOf(t, '4711');
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);

  Future<void> printed(Order o, {String? except}) async {
    for (final s in await slips.forOrder(o.id)) {
      await slips.setState(
        s.id,
        s.station == except
            ? KitchenSlipState.failed
            : KitchenSlipState.printed,
      );
    }
  }

  final tisch5 = await placeWithCourses(orders, staff: chef);
  await printed(tisch5);
  if (imbiss) {
    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    return StationScene(chef: chef, tisch5: tisch5);
  }

  Future<Order> place(int number, Cart lines) async {
    final placed = await orders.placeRound(
      orderId: 'bestellung-tisch-$number',
      kind: OrderKind.table,
      number: number,
      roundId: 'tisch-$number-runde-1',
      lines: lines,
      staff: chef,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    return placed.order;
  }

  // Tisch 3: alles bezahlt, das Dessert wartet.
  var tisch3 = await place(
    3,
    const Cart.empty().add(teigtaschen).nextCourse(1).add(catalog.item('mochi')),
  );
  await printed(tisch3);
  final bill = billOf(tisch3);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-tisch-3',
        cart: bill,
        givenCents: bill.totalCents,
        staff: chef,
      );
  tisch3 = (await orders.find(tisch3.id))!;

  // Tisch 4: der 2. Gang ist abgerufen.
  var tisch4 = await place(
    4,
    const Cart.empty().add(teigtaschen).nextCourse(1).add(catalog.item('mochi')),
  );
  await orders.callCourse(tisch4.id, staff: chef, kitchenOn: true);
  tisch4 = (await orders.find(tisch4.id))!;
  await printed(tisch4);

  // Tisch 7: der Zettel der Bar ist gescheitert.
  final tisch7 = await place(
    7,
    const Cart.empty().add(cola).add(catalog.item('pommes')),
  );
  await printed(tisch7, except: 'bar');

  await containerOf(t)
      .read(soldOutRepositoryProvider)
      .mark('pommes', staff: chef);
  await t.pumpAndSettle();
  return StationScene(
    chef: chef,
    tisch5: tisch5,
    tisch3: tisch3,
    tisch4: tisch4,
    tisch7: tisch7,
  );
}
