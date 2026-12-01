import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' show cola;
import '../support/kassa_pump.dart' show containerOf, setSettings;
import '../support/business_plan.dart';
import '../support/orders.dart';
import '../support/settings_pump.dart';

// Die Kassa folgt dem Angebot des Betriebs (1.19.0), siehe
// docs/superpowers/specs/2026-12-01-angebote-imbiss-restaurant-design.md.

Future<void> _openTable(WidgetTester t, int number) async {
  final orders = containerOf(t).read(orderRepositoryProvider);
  await t.runAsync(() async {
    await orders.placeRound(
      orderId: 'bestellung-tisch-$number',
      kind: OrderKind.table,
      number: number,
      roundId: 'tisch-$number-runde-1',
      lines: const Cart.empty().add(cola),
      staff: orderStaff,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
  });
  await t.pumpAndSettle();
}

Future<void> _cancelTable(WidgetTester t, int number) async {
  final orders = containerOf(t).read(orderRepositoryProvider);
  await t.runAsync(() async {
    await orders.cancelAllOpen(
      'bestellung-tisch-$number',
      reason: CancelReason.notPaid,
      staff: orderStaff,
      kitchenOn: false,
    );
  });
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Wartet, bis der Wächter gespeichert hat (echte Zeit für die Datenbank).
Future<RegisterKind> _kind(WidgetTester t) async {
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await t.pumpAndSettle();
  return (await settingsOf(t)).registerKind;
}

bool _enabled(WidgetTester t, String key) {
  final p = t.widget<Pressable>(
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(Pressable)),
  );
  return p.onTap != null;
}

Finder _inside(String key, Finder f) =>
    find.descendant(of: find.byKey(Key(key)), matching: f);

void main() {
  testWidgets('ohne Angebot: alles wie bisher, kein Schloss, kein Hinweis', (
    t,
  ) async {
    await pumpSettings(t);
    await setPlan(t, null);
    expect(find.byKey(const Key('choice-locked')), findsNothing);
    expect(
      find.byKey(const Key('register-kind-plan-restaurant')),
      findsNothing,
    );
    await _tap(t, 'register-kind-restaurant');
    expect(await _kind(t), RegisterKind.restaurant);
  });

  testWidgets('Angebot Imbiss: Restaurant ist gesperrt, mit Schloss und dem '
      'Satz zum Angebot; ein Tipp ändert nichts', (t) async {
    await pumpSettings(t);
    await setPlan(t, 'imbiss');
    expect(
      _inside(
        'register-kind-restaurant',
        find.byKey(const Key('choice-locked')),
      ),
      findsOneWidget,
    );
    expect(
      _inside(
        'register-kind-restaurant',
        find.text('Restaurant ist ein eigenes Angebot. Frag deinen Anbieter.'),
      ),
      findsOneWidget,
    );
    expect(_enabled(t, 'register-kind-restaurant'), isFalse);
    expect(_enabled(t, 'register-kind-imbiss'), isTrue);
    await _tap(t, 'register-kind-restaurant');
    expect(await _kind(t), RegisterKind.imbiss);
    expect(find.byKey(const Key('tables-section')), findsNothing);
  });

  testWidgets('Angebot Imbiss an einer Kassa ohne Kopplung: nichts gesperrt, '
      'nichts umgestellt', (t) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant),
    );
    await setPlan(t, 'imbiss', paired: false);
    expect(await _kind(t), RegisterKind.restaurant);
    expect(find.byKey(const Key('choice-locked')), findsNothing);
  });

  testWidgets('Angebot Imbiss, Kassa auf Restaurant mit 2 offenen '
      'Bestellungen: bleibt, sagt wie viele; nach der letzten stellt sie '
      'selbst auf Imbiss', (t) async {
    await pumpSettings(t);
    await _tap(t, 'register-kind-restaurant');
    await _openTable(t, 3);
    await _openTable(t, 8);
    await setPlan(t, 'imbiss');
    expect(await _kind(t), RegisterKind.restaurant);
    expect(
      find.text(
        'Dein Angebot ist Imbiss. Die Kassa stellt auf Imbiss um, sobald die '
        '2 offenen Bestellungen bezahlt oder storniert sind.',
      ),
      findsOneWidget,
    );
    // Solange sie auf Restaurant steht, kein Schloss am gewählten Restaurant.
    expect(find.byKey(const Key('choice-locked')), findsNothing);

    await _cancelTable(t, 3);
    expect(await _kind(t), RegisterKind.restaurant);
    expect(
      find.text(
        'Dein Angebot ist Imbiss. Die Kassa stellt auf Imbiss um, sobald die '
        'offene Bestellung bezahlt oder storniert ist.',
      ),
      findsOneWidget,
    );

    await _cancelTable(t, 8);
    expect(await _kind(t), RegisterKind.imbiss);
    expect(find.byKey(const Key('register-kind-plan-pending')), findsNothing);
    expect(find.byKey(const Key('tables-section')), findsNothing);
    expect(
      _inside(
        'register-kind-restaurant',
        find.byKey(const Key('choice-locked')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Angebot Imbiss beim Start, nichts offen: die Kassa stellt '
      'sofort auf Imbiss', (t) async {
    await pumpSettings(t);
    await _tap(t, 'register-kind-restaurant');
    await setPlan(t, 'imbiss');
    expect(await _kind(t), RegisterKind.imbiss);
  });

  testWidgets('Angebot Restaurant: beide Wahlen frei, mit Satz zur '
      'Abholtheke; der Chef stellt diese Kassa auf Imbiss und zurück', (
    t,
  ) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant),
    );
    await setPlan(t, 'restaurant');
    expect(
      find.byKey(const Key('register-kind-plan-restaurant')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('choice-locked')), findsNothing);
    await _tap(t, 'register-kind-imbiss');
    expect(await _kind(t), RegisterKind.imbiss);
    await _tap(t, 'register-kind-restaurant');
    expect(await _kind(t), RegisterKind.restaurant);
  });
}
