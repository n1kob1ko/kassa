import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/settings/register_kind_section.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' show cola;
import '../support/kassa_pump.dart' show containerOf, setSettings;
import '../support/orders.dart';
import '../support/pump.dart' show memoryOverrides, pumpApp;
import '../support/settings_pump.dart';

// Karte "Art der Kassa" und Karte "Tische" in den Einstellungen.

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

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

bool _enabled(WidgetTester t, String key) {
  final p = t.widget<Pressable>(
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(Pressable)),
  );
  return p.onTap != null;
}

void main() {
  testWidgets('Vorgabe Imbiss; Tipp auf Restaurant speichert und zeigt die '
      'Karte "Tische" mit 12', (t) async {
    await pumpSettings(t);
    expect(find.byKey(const Key('register-kind-section')), findsOneWidget);
    expect(find.byKey(const Key('tables-section')), findsNothing);
    expect((await settingsOf(t)).registerKind, RegisterKind.imbiss);
    await _tap(t, 'register-kind-restaurant');
    expect((await settingsOf(t)).registerKind, RegisterKind.restaurant);
    expect(find.byKey(const Key('tables-section')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('table-count-value'))).data,
      '12',
    );
  });

  testWidgets('Plus und Minus: 12 → 13 → 12; bei 1 und bei 99 ist die Taste '
      'gesperrt', (t) async {
    await pumpSettings(t);
    await _tap(t, 'register-kind-restaurant');
    await _tap(t, 'table-count-plus');
    expect((await settingsOf(t)).tableCount, 13);
    await _tap(t, 'table-count-minus');
    expect((await settingsOf(t)).tableCount, 12);

    await setSettings(t, (s) => s.copyWith(tableCount: 1));
    expect(_enabled(t, 'table-count-minus'), isFalse);
    expect(_enabled(t, 'table-count-plus'), isTrue);
    await t.tap(find.byKey(const Key('table-count-minus')));
    await t.pumpAndSettle();
    expect((await settingsOf(t)).tableCount, 1);

    await setSettings(t, (s) => s.copyWith(tableCount: 99));
    expect(_enabled(t, 'table-count-plus'), isFalse);
    expect(_enabled(t, 'table-count-minus'), isTrue);
    await t.tap(find.byKey(const Key('table-count-plus')));
    await t.pumpAndSettle();
    expect((await settingsOf(t)).tableCount, 99);
  });

  testWidgets('Tisch 9 ist besetzt: Minus geht bis 9, dann gesperrt', (
    t,
  ) async {
    await pumpSettings(t);
    await _openTable(t, 9);
    await _tap(t, 'register-kind-restaurant');
    await setSettings(t, (s) => s.copyWith(tableCount: 11));
    await _tap(t, 'table-count-minus');
    await _tap(t, 'table-count-minus');
    expect((await settingsOf(t)).tableCount, 9);
    expect(_enabled(t, 'table-count-minus'), isFalse);
    await t.tap(find.byKey(const Key('table-count-minus')));
    await t.pumpAndSettle();
    expect((await settingsOf(t)).tableCount, 9);
  });

  testWidgets('zurück auf Imbiss mit 3 offenen Bestellungen: bleibt '
      'Restaurant, Hinweis mit "3 Bestellungen sind offen"', (t) async {
    await pumpSettings(t);
    await _tap(t, 'register-kind-restaurant');
    for (final n in [2, 5, 7]) {
      await _openTable(t, n);
    }
    expect(find.byKey(const Key('register-kind-blocked')), findsNothing);
    await _tap(t, 'register-kind-imbiss');
    expect((await settingsOf(t)).registerKind, RegisterKind.restaurant);
    expect(find.byKey(const Key('tables-section')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('register-kind-blocked')),
        matching: find.textContaining('3 Bestellungen sind offen'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('eine offene Bestellung: Einzahl', (t) async {
    await pumpSettings(t);
    await _tap(t, 'register-kind-restaurant');
    await _openTable(t, 4);
    await _tap(t, 'register-kind-imbiss');
    expect(
      find.descendant(
        of: find.byKey(const Key('register-kind-blocked')),
        matching: find.textContaining('1 Bestellung ist offen'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('ohne offene Bestellung zurück auf Imbiss: gespeichert, Karte '
      '"Tische" weg', (t) async {
    await pumpSettings(t);
    await _tap(t, 'register-kind-restaurant');
    expect(find.byKey(const Key('tables-section')), findsOneWidget);
    await _tap(t, 'register-kind-imbiss');
    expect((await settingsOf(t)).registerKind, RegisterKind.imbiss);
    expect(find.byKey(const Key('tables-section')), findsNothing);
    expect(find.byKey(const Key('register-kind-blocked')), findsNothing);
  });

  testWidgets('Mitarbeiter (nicht Chef): die Tasten sind gesperrt', (t) async {
    final changes = <RegisterSettings>[];
    await pumpApp(
      t,
      SingleChildScrollView(
        child: RegisterKindSection(
          settings: const RegisterSettings(
            registerKind: RegisterKind.restaurant,
          ),
          onChange: changes.add,
        ),
      ),
      overrides: await memoryOverrides(),
    );
    final container = ProviderScope.containerOf(
      t.element(find.byType(RegisterKindSection)),
    );
    await t.runAsync(
      () => container.read(sessionProvider.notifier).login('1234'),
    );
    await t.pumpAndSettle();
    expect(container.read(sessionProvider)?.isChef, isFalse);
    // Zu sehen ist alles.
    expect(find.byKey(const Key('register-kind-section')), findsOneWidget);
    expect(find.byKey(const Key('tables-section')), findsOneWidget);
    for (final k in [
      'register-kind-imbiss',
      'register-kind-restaurant',
      'table-count-minus',
      'table-count-plus',
      'order-cancel-chef',
    ]) {
      await t.tap(find.byKey(Key(k)), warnIfMissed: false);
      await t.pumpAndSettle();
    }
    expect(changes, isEmpty);
    expect(_enabled(t, 'table-count-minus'), isFalse);
    expect(_enabled(t, 'table-count-plus'), isFalse);
    expect(_enabled(t, 'register-kind-imbiss'), isFalse);
  });

  testWidgets('"Nur Chef" speichert orderCancelChefOnly', (t) async {
    await pumpSettings(t);
    await _tap(t, 'register-kind-restaurant');
    expect((await settingsOf(t)).orderCancelChefOnly, isFalse);
    await _tap(t, 'order-cancel-chef');
    expect((await settingsOf(t)).orderCancelChefOnly, isTrue);
    await _tap(t, 'order-cancel-all');
    expect((await settingsOf(t)).orderCancelChefOnly, isFalse);
  });

  for (final language in AppLanguage.values) {
    for (final size in const [Size(1280, 800), Size(1024, 600)]) {
      testWidgets('${language.name}, ${size.width.toInt()} x '
          '${size.height.toInt()}, große Schrift: kein Überlauf', (t) async {
        await pumpSettings(t, size: size, textScale: 1.5);
        await setSettings(t, (s) => s.copyWith(language: language));
        await _tap(t, 'register-kind-restaurant');
        await _openTable(t, 3);
        await _tap(t, 'register-kind-imbiss');
        expect(find.byKey(const Key('register-kind-blocked')), findsOneWidget);
        await t.ensureVisible(find.byKey(const Key('order-cancel-chef')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }
}
