// Stufe 4a, Task 5: die Karte "Mitarbeiter" in den Einstellungen (Spec 5.3):
// wer einen besetzten Tisch öffnen darf, Abmelden nach jeder Bestellung,
// Trinkgeld über Karte bar. Nur bei "Restaurant", nur der Chef ändert.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/settings/register_kind_section.dart';
import 'package:kassa/features/settings/settings_rows.dart';
import 'package:kassa/features/settings/staff_section.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart' show setSettings;
import '../support/pump.dart' show memoryOverrides, pumpApp;
import '../support/settings_pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<void> _restaurant(WidgetTester t) => setSettings(
  t,
  (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
);

bool _selected(WidgetTester t, String key) =>
    t.widget<ChoiceTile>(_key(key)).selected;

bool _toggled(WidgetTester t, String key) => t
    .widget<RowToggle>(
      find.descendant(of: _key(key), matching: find.byType(RowToggle)),
    )
    .value;

void main() {
  testWidgets('Karte "Mitarbeiter" nur bei Restaurant; drei Einstellungen '
      'auf Alle, aus, aus', (t) async {
    await pumpSettings(t);
    expect(_key('staff-card'), findsNothing);
    await _restaurant(t);
    expect(_key('staff-card'), findsOneWidget);
    Finder inCard(String text) => find.descendant(
      of: _key('staff-card'),
      matching: find.text(text),
    );
    for (final text in [
      'Mitarbeiter',
      'Wer darf einen besetzten Tisch öffnen?',
      'Alle',
      'Nur wer zuständig ist',
      'Nach jeder Bestellung abmelden',
      'Nach dem Bestellen und nach dem Kassieren fragt die Kassa wieder '
          'nach der PIN.',
      'Trinkgeld über Karte wird bar ausbezahlt',
      'Dann zieht die Abrechnung es von „Bar abzugeben“ ab.',
    ]) {
      expect(inCard(text), findsOneWidget, reason: text);
    }
    // Direkt unter der Karte "Räume", in derselben Spalte.
    final rooms = t.getRect(_key('room-section'));
    final staff = t.getRect(_key('staff-card'));
    expect(staff.top, greaterThan(rooms.bottom));
    expect(staff.top - rooms.bottom, lessThan(40));
    expect(staff.left, rooms.left);

    // Die Vorgaben: Alle, aus, aus.
    expect(_selected(t, 'staff-access-all'), isTrue);
    expect(_selected(t, 'staff-access-own'), isFalse);
    expect(_toggled(t, 'staff-logout-after-order'), isFalse);
    expect(_toggled(t, 'staff-tip-payout'), isFalse);
    var s = await settingsOf(t);
    expect(s.tableAccess, TableAccess.all);
    expect(s.logoutAfterOrder, isFalse);
    expect(s.tipPayoutCash, isFalse);
    for (final k in [
      'staff-access-all',
      'staff-access-own',
      'staff-logout-after-order',
      'staff-tip-payout',
    ]) {
      expect(t.getSize(_key(k)).height, greaterThanOrEqualTo(56), reason: k);
    }

    // Der Chef stellt um; jede Wahl ist sofort gespeichert.
    await _tap(t, 'staff-access-own');
    expect((await settingsOf(t)).tableAccess, TableAccess.own);
    expect(_selected(t, 'staff-access-own'), isTrue);
    expect(_selected(t, 'staff-access-all'), isFalse);
    await _tap(t, 'staff-logout-after-order');
    await _tap(t, 'staff-tip-payout');
    s = await settingsOf(t);
    expect(s.logoutAfterOrder, isTrue);
    expect(s.tipPayoutCash, isTrue);
    expect(_toggled(t, 'staff-logout-after-order'), isTrue);
    expect(_toggled(t, 'staff-tip-payout'), isTrue);
    // Nichts anderes hat sich geändert.
    expect(s.registerKind, RegisterKind.restaurant);
    expect(s.tableCount, 12);
    await _tap(t, 'staff-access-all');
    await _tap(t, 'staff-logout-after-order');
    s = await settingsOf(t);
    expect(s.tableAccess, TableAccess.all);
    expect(s.logoutAfterOrder, isFalse);
    expect(s.tipPayoutCash, isTrue);

    // Zurück auf Imbiss: keine Karte.
    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    expect(_key('staff-card'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Mitarbeiter (kein Chef) kann keine der drei ändern '
      '(gespeicherte Werte gleich nach den Tipps)', (t) async {
    await pumpApp(
      t,
      const SingleChildScrollView(
        child: StaffSection(
          settings: RegisterSettings(registerKind: RegisterKind.restaurant),
        ),
      ),
      overrides: await memoryOverrides(),
    );
    final container = ProviderScope.containerOf(
      t.element(find.byType(StaffSection)),
    );
    await t.runAsync(
      () => container.read(sessionProvider.notifier).login('1234'),
    );
    await t.pumpAndSettle();
    expect(container.read(sessionProvider)?.isChef, isFalse);
    final repo = container.read(settingsRepositoryProvider);
    final before = await t.runAsync(repo.current);
    expect(before!.tableAccess, TableAccess.all);

    for (final k in [
      'staff-access-own',
      'staff-logout-after-order',
      'staff-tip-payout',
    ]) {
      expect(_key(k), findsOneWidget, reason: k);
      await t.ensureVisible(_key(k));
      await t.pumpAndSettle();
      await t.tap(_key(k), warnIfMissed: false);
      await t.pumpAndSettle();
      // Das Schreiben in den Speicher läuft in echter Zeit.
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
    }
    final after = await t.runAsync(repo.current);
    expect(after!.tableAccess, TableAccess.all);
    expect(after.logoutAfterOrder, isFalse);
    expect(after.tipPayoutCash, isFalse);
    // Zu sehen ist alles; gesperrt und halb durchsichtig.
    expect(_selected(t, 'staff-access-all'), isTrue);
    for (final k in [
      'staff-access-all',
      'staff-access-own',
      'staff-logout-after-order',
      'staff-tip-payout',
    ]) {
      final opacity = t.widget<Opacity>(
        find.ancestor(of: _key(k), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 0.4, reason: k);
    }
    expect(t.takeException(), isNull);
  });
}
