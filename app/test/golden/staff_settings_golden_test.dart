import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/settings_pump.dart';

// Bilder der Karte "Mitarbeiter" in den Einstellungen und des Hinweises
// "Tisch 5 gehört Anna." in der Übersicht (Stufe 4a, Task 5). Neu erzeugen
// mit `flutter test --update-goldens test/golden/staff_settings_golden_test.dart`.

/// Restaurant; "Nur wer zuständig ist" und "Nach jeder Bestellung abmelden"
/// sind gewählt, damit beide Zustände im Bild sind.
RegisterSettings _restaurant(RegisterSettings s) => s.copyWith(
  registerKind: RegisterKind.restaurant,
  tableCount: 12,
  tableAccess: TableAccess.own,
  logoutAfterOrder: true,
);

Future<void> _scrollTo(WidgetTester t, String key) async {
  await Scrollable.ensureVisible(
    t.element(find.byKey(Key(key))),
    alignment: 0.05,
  );
  await t.pumpAndSettle();
}

Future<void> _look(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  for (final (name, brightness) in [
    ('hell', Brightness.light),
    ('dunkel', Brightness.dark),
  ]) {
    testWidgets('Einstellungen, Karte Mitarbeiter ($name)', (t) async {
      await pumpSettings(t, brightness: brightness);
      await setSettings(t, _restaurant);
      await _scrollTo(t, 'staff-card');
      await _look(t, 'einstellungen_mitarbeiter_$name');
    });
  }

  testWidgets('Einstellungen, Karte Mitarbeiter (1024 x 600, große Schrift)', (
    t,
  ) async {
    await pumpSettings(t, size: const Size(1024, 600), textScale: 1.3);
    await setSettings(t, _restaurant);
    await _scrollTo(t, 'staff-card');
    await _look(t, 'einstellungen_mitarbeiter_klein');
  });

  testWidgets('Einstellungen, Karte Mitarbeiter (Arabisch)', (t) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => _restaurant(s).copyWith(language: AppLanguage.ar),
    );
    await _scrollTo(t, 'staff-card');
    await _look(t, 'einstellungen_mitarbeiter_arabisch');
  });

  testWidgets('Übersicht: Berta tippt auf Annas Tisch, "Tisch 5 gehört '
      'Anna." (hell)', (t) async {
    await pumpKassa(
      t,
      overrides: await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
    );
    await setSettings(
      t,
      (s) => s.copyWith(
        registerKind: RegisterKind.restaurant,
        tableCount: 12,
        tableAccess: TableAccess.own,
      ),
    );
    final anna = await staffOf(t);
    await containerOf(t)
        .read(staffRepositoryProvider)
        .create(name: 'Berta', pin: '2001', role: StaffRole.staff);
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(cola).add(teigtaschen),
      staff: anna,
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await containerOf(t).read(sessionProvider.notifier).login('2001');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('table-tile-5')));
    await t.pumpAndSettle();
    expect(find.text('Tisch 5 gehört Anna.'), findsOneWidget);
    await _look(t, 'tische_gehoert_anna_hell');
  });
}
