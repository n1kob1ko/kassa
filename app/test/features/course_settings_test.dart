// Der Schalter "Gänge" am Ende der Karte "Tische" (Spec 5.2, Einschalten).

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/settings/register_kind_section.dart';
import 'package:kassa/ui/app_toggle.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' show cola, teigtaschen;
import '../support/kassa_pump.dart' show containerOf, setSettings;
import '../support/orders.dart';
import '../support/settings_pump.dart';
import '../support/stations.dart';

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Ob der Schalter [key] an ist.
bool _on(WidgetTester t, String key) => t
    .widget<AppToggle>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(AppToggle),
      ),
    )
    .value;

Future<void> _restaurant(WidgetTester t) =>
    setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.restaurant));

void main() {
  testWidgets('Restaurant: Schalter "Gänge" am Ende der Karte "Tische", '
      'Vorgabe aus; an und gespeichert', (t) async {
    await pumpSettings(t);
    await _restaurant(t);
    final toggle = find.byKey(const Key('courses-toggle'));
    expect(toggle, findsOneWidget);
    // In der Karte "Tische", unter der Wahl, wer stornieren darf.
    expect(
      find.descendant(
        of: find.byKey(const Key('tables-section')),
        matching: toggle,
      ),
      findsOneWidget,
    );
    expect(
      t.getTopLeft(toggle).dy,
      greaterThan(t.getTopLeft(find.byKey(const Key('order-cancel-all'))).dy),
    );
    expect(find.text('Gänge'), findsOneWidget);
    expect(
      find.text(
        'Vorspeise und Hauptspeise zusammen bestellen. '
        'Die Küche wartet auf den Abruf.',
      ),
      findsOneWidget,
    );
    expect((await settingsOf(t)).coursesEnabled, isFalse);
    expect(_on(t, 'courses-toggle'), isFalse);
    expect(find.byKey(const Key('courses-blocked')), findsNothing);

    await _tap(t, 'courses-toggle');
    expect((await settingsOf(t)).coursesEnabled, isTrue);
    expect(_on(t, 'courses-toggle'), isTrue);
    // Ausschalten ohne wartenden Gang geht.
    await _tap(t, 'courses-toggle');
    expect((await settingsOf(t)).coursesEnabled, isFalse);
    expect(find.byKey(const Key('courses-blocked')), findsNothing);
  });

  testWidgets('Imbiss: kein Schalter', (t) async {
    await pumpSettings(t);
    expect((await settingsOf(t)).registerKind, RegisterKind.imbiss);
    expect(find.byKey(const Key('courses-toggle')), findsNothing);
    expect(find.byKey(const Key('tables-section')), findsNothing);
    expect(find.text('Gänge'), findsNothing);
  });

  testWidgets('ausschalten, während an Tisch 5 der 2. Gang wartet: bleibt an, '
      'Satz mit "1"', (t) async {
    await pumpSettings(t);
    await _restaurant(t);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    await t.runAsync(() => placeWithCourses(ordersOf(t)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('courses-blocked')), findsNothing);

    await _tap(t, 'courses-toggle');
    expect((await settingsOf(t)).coursesEnabled, isTrue);
    expect(_on(t, 'courses-toggle'), isTrue);
    final blocked = find.byKey(const Key('courses-blocked'));
    expect(blocked, findsOneWidget);
    expect(
      find.descendant(
        of: blocked,
        matching: find.text(
          'An 1 Bestellung wartet noch ein Gang. Zuerst abrufen.',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('zwei Bestellungen mit wartendem Gang: der Satz sagt "2"', (
    t,
  ) async {
    await pumpSettings(t);
    await _restaurant(t);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    final orders = ordersOf(t);
    for (final n in [5, 6]) {
      await t.runAsync(
        () => orders.placeRound(
          orderId: 'bestellung-tisch-$n',
          kind: OrderKind.table,
          number: n,
          roundId: 'tisch-$n-runde-1',
          lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
          staff: orderStaff,
          kitchenOn: true,
          kitchenSkipCategories: const {},
        ),
      );
      await t.pumpAndSettle();
    }
    await t.pumpAndSettle();
    await _tap(t, 'courses-toggle');
    expect((await settingsOf(t)).coursesEnabled, isTrue);
    expect(
      find.descendant(
        of: find.byKey(const Key('courses-blocked')),
        matching: find.text(
          'An 2 Bestellungen wartet noch ein Gang. Zuerst abrufen.',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Tisch 5 ganz bezahlt, 2. Gang wartet: "Imbiss" bleibt gesperrt '
      '(register-kind-blocked)', (t) async {
    await pumpSettings(t);
    await _restaurant(t);
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    final orders = ordersOf(t);
    final staff = await staffOf(t);
    final placed = (await t.runAsync(() => placeWithCourses(orders)))!;
    await t.pumpAndSettle();
    final bill = billOf(placed);
    await t.runAsync(
      () => containerOf(t)
          .read(receiptRepositoryProvider)
          .finalizeCashSale(
            saleId: 'bon-gaenge',
            cart: bill,
            givenCents: bill.totalCents,
            staff: staff,
          ),
    );
    await t.pumpAndSettle();
    // Alles bezahlt, aber der 2. Gang wartet noch: die Bestellung ist offen.
    final order = (await orders.find(tisch5GaengeId))!;
    expect(order.hasOpen, isFalse);
    expect(order.hasWaiting, isTrue);

    await _tap(t, 'register-kind-imbiss');
    expect((await settingsOf(t)).registerKind, RegisterKind.restaurant);
    expect(find.byKey(const Key('register-kind-blocked')), findsOneWidget);
    expect(find.byType(RegisterKindSection), findsOneWidget);
  });
}
