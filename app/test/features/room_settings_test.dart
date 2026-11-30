import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/room_settings.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/settings/register_kind_section.dart';
import 'package:kassa/ui/outlined_danger_button.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart' show containerOf, setSettings;
import '../support/orders.dart';
import '../support/pump.dart' show memoryOverrides, pumpApp;
import '../support/rooms.dart';
import '../support/settings_pump.dart';

// Karte "Räume" der Einstellungen: anlegen, Zähler, entfernen, Sperren.

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _restaurant(WidgetTester t, {int tables = 12}) => setSettings(
  t,
  (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: tables),
);

Future<List<Room>> _rooms(WidgetTester t) async =>
    (await settingsOf(t)).tableLayout.rooms;

String _text(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data!;

bool _enabled(WidgetTester t, String key) => t
    .widget<Pressable>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(Pressable),
      ),
    )
    .onTap !=
    null;

/// Zwei Räume wie im Beispiel: Lokal 1 bis 12, Gastgarten 20 bis 27.
Future<void> _twoRooms(WidgetTester t) async {
  await _restaurant(t);
  await setRooms(t, beispielRooms());
}

void main() {
  testWidgets('Imbiss: keine Karte "Räume"; Restaurant: Karte mit Satz und '
      'room-add, kein Block', (t) async {
    await pumpSettings(t);
    expect(find.byKey(const Key('room-section')), findsNothing);
    expect(find.byKey(const Key('room-add')), findsNothing);
    await _restaurant(t);
    expect(find.byKey(const Key('room-section')), findsOneWidget);
    expect(find.byKey(const Key('room-add')), findsOneWidget);
    expect(find.text('Mehrere Räume? Lege den ersten an.'), findsOneWidget);
    expect(find.byKey(const Key('room-block-lokal')), findsNothing);
    expect(find.byKey(const Key('room-tables-hint')), findsNothing);
    expect(find.byKey(const Key('table-count-value')), findsOneWidget);
    // Direkt unter der Karte "Tische".
    final tables = t.getRect(find.byKey(const Key('tables-section')));
    final rooms = t.getRect(find.byKey(const Key('room-section')));
    expect(rooms.top, greaterThan(tables.bottom));
    expect(rooms.top - tables.bottom, lessThan(40));
    expect(rooms.left, tables.left);
    expect(t.takeException(), isNull);
  });

  testWidgets('room-add → Blatt mit zehn Namen → "Lokal": Block lokal mit '
      'Erster Tisch 1, Anzahl 12, "Tisch 1 bis 12"; tables-section zeigt '
      'room-tables-hint und keinen Zähler', (t) async {
    await pumpSettings(t);
    await _restaurant(t);
    await _tap(t, 'room-add');
    expect(find.byKey(const Key('room-name-sheet')), findsOneWidget);
    for (final k in roomKeys) {
      expect(find.byKey(Key('room-name-$k')), findsOneWidget, reason: k);
      expect(
        t.getSize(find.byKey(Key('room-name-$k'))).height,
        greaterThanOrEqualTo(56),
        reason: k,
      );
    }
    await t.tap(find.byKey(const Key('room-name-lokal')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('room-name-sheet')), findsNothing);
    expect(find.byKey(const Key('room-block-lokal')), findsOneWidget);
    expect(_text(t, 'room-first-value-lokal'), '1');
    expect(_text(t, 'room-count-value-lokal'), '12');
    expect(_text(t, 'room-range-lokal'), 'Tisch 1 bis 12');
    expect(find.byKey(const Key('room-tables-hint')), findsOneWidget);
    expect(find.text('Die Tische stehen bei den Räumen.'), findsOneWidget);
    expect(find.byKey(const Key('table-count-minus')), findsNothing);
    expect(find.byKey(const Key('table-count-value')), findsNothing);
    final s = await settingsOf(t);
    expect(s.tableCount, 12);
    expect(s.tableLayout.rooms.single.key, 'lokal');
  });

  testWidgets('zweiter Raum Gastgarten: 13 bis 20; im Blatt ist "Lokal" '
      'gesperrt', (t) async {
    await pumpSettings(t);
    await _restaurant(t);
    await _tap(t, 'room-add');
    await t.tap(find.byKey(const Key('room-name-lokal')));
    await t.pumpAndSettle();
    await _tap(t, 'room-add');
    await t.tap(find.byKey(const Key('room-name-lokal')));
    await t.pumpAndSettle();
    // Gesperrt: das Blatt bleibt offen, nichts ändert sich.
    expect(find.byKey(const Key('room-name-sheet')), findsOneWidget);
    expect(await _rooms(t), hasLength(1));
    await t.tap(find.byKey(const Key('room-name-gastgarten')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('room-name-sheet')), findsNothing);
    expect(_text(t, 'room-first-value-gastgarten'), '13');
    expect(_text(t, 'room-count-value-gastgarten'), '8');
    expect(_text(t, 'room-range-gastgarten'), 'Tisch 13 bis 20');
  });

  testWidgets('room-first-plus-gastgarten siebenmal: "Tisch 20 bis 27"', (
    t,
  ) async {
    await pumpSettings(t);
    await _restaurant(t);
    await setRooms(t, [
      const Room(key: 'lokal', first: 1, count: 12),
      const Room(key: 'gastgarten', first: 13, count: 8),
    ]);
    for (var i = 0; i < 7; i++) {
      await _tap(t, 'room-first-plus-gastgarten');
    }
    expect(_text(t, 'room-first-value-gastgarten'), '20');
    expect(_text(t, 'room-range-gastgarten'), 'Tisch 20 bis 27');
    final r = (await _rooms(t)).last;
    expect((r.first, r.count), (20, 8));
  });

  testWidgets('room-count-plus-lokal ist gesperrt, sobald Lokal an '
      'Gastgarten stößt; room-first-minus-lokal ist bei 1 gesperrt', (
    t,
  ) async {
    await pumpSettings(t);
    await _restaurant(t);
    await setRooms(t, const [
      Room(key: 'lokal', first: 1, count: 12),
      Room(key: 'gastgarten', first: 14, count: 8),
    ]);
    expect(_enabled(t, 'room-count-plus-lokal'), isTrue);
    await _tap(t, 'room-count-plus-lokal');
    expect(_text(t, 'room-count-value-lokal'), '13');
    expect(_enabled(t, 'room-count-plus-lokal'), isFalse);
    expect(_enabled(t, 'room-first-minus-lokal'), isFalse);
    expect(_enabled(t, 'room-first-plus-lokal'), isFalse);
    await t.tap(find.byKey(const Key('room-count-plus-lokal')));
    await t.pumpAndSettle();
    expect((await _rooms(t)).first.count, 13);
    // Der Gastgarten kann nach vorn gehen? Nein: Lokal reicht bis 13.
    expect(_enabled(t, 'room-first-minus-gastgarten'), isFalse);
  });

  testWidgets('Tisch 12 hat eine offene Bestellung: room-count-minus-lokal '
      'ist gesperrt', (t) async {
    await pumpSettings(t);
    await _twoRooms(t);
    expect(_enabled(t, 'room-count-minus-lokal'), isTrue);
    final orders = containerOf(t).read(orderRepositoryProvider);
    await t.runAsync(() => tableOrder(orders, number: 12));
    await t.pumpAndSettle();
    expect(_enabled(t, 'room-count-minus-lokal'), isFalse);
    await t.tap(
      find.byKey(const Key('room-count-minus-lokal')),
      warnIfMissed: false,
    );
    await t.pumpAndSettle();
    expect((await _rooms(t)).first.count, 12);
    // Der Raum darf wachsen und der Anfang darf nach oben gehen, solange
    // Tisch 12 drin bleibt.
    expect(_enabled(t, 'room-count-plus-lokal'), isTrue);
    expect(_enabled(t, 'room-first-plus-lokal'), isTrue);
  });

  testWidgets('Raum entfernen: Rückfrage; "Entfernen" ist umrandet; Zurück '
      'ändert nichts; Entfernen nimmt den Block weg', (t) async {
    await pumpSettings(t);
    await _twoRooms(t);
    await _tap(t, 'room-remove-gastgarten');
    expect(find.byKey(const Key('room-remove-question')), findsOneWidget);
    expect(find.text('Raum Garden entfernen?'), findsNothing);
    expect(find.text('Raum Gastgarten entfernen?'), findsOneWidget);
    // Umrandet in der Warnfarbe, nicht gefüllt.
    final c = KassaColors.of(t.element(find.byKey(const Key('room-section'))));
    final box =
        t
                .widget<Container>(
                  find
                      .descendant(
                        of: find.byType(OutlinedDangerButton),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect(box.color, isNull);
    expect(box.border!.top.color, c.red);
    await _tap(t, 'room-remove-back');
    expect(find.byKey(const Key('room-remove-question')), findsNothing);
    expect(await _rooms(t), hasLength(2));
    await _tap(t, 'room-remove-gastgarten');
    await _tap(t, 'room-remove-confirm');
    expect(find.byKey(const Key('room-block-gastgarten')), findsNothing);
    expect(find.byKey(const Key('room-block-lokal')), findsOneWidget);
    expect((await _rooms(t)).map((r) => r.key), ['lokal']);
  });

  testWidgets('Raum entfernen mit offener Bestellung: Satz mit "Offen: 1", '
      'Block bleibt', (t) async {
    await pumpSettings(t);
    await _twoRooms(t);
    await _tap(t, 'room-remove-gastgarten');
    // Zwischen Rückfrage und Entfernen wird ein Tisch des Raums besetzt.
    final orders = containerOf(t).read(orderRepositoryProvider);
    await t.runAsync(() => tableOrder(orders, number: 21));
    await t.pumpAndSettle();
    await _tap(t, 'room-remove-confirm');
    expect(find.byKey(const Key('room-remove-blocked')), findsOneWidget);
    expect(
      find.text(
        'Das geht erst, wenn in diesem Raum keine Bestellung mehr offen ist. '
        'Offen: 1.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('room-remove-confirm')), findsNothing);
    expect(find.byKey(const Key('room-block-gastgarten')), findsOneWidget);
    expect(await _rooms(t), hasLength(2));
    await _tap(t, 'room-remove-back');
    expect(find.byKey(const Key('room-remove-blocked')), findsNothing);
  });

  testWidgets('letzter Raum entfernt: tables-section zeigt wieder den '
      'Zähler mit der höchsten Nummer des Raums', (t) async {
    await pumpSettings(t);
    await _restaurant(t, tables: 6);
    await setRooms(t, const [Room(key: 'lokal', first: 1, count: 12)]);
    expect(find.byKey(const Key('room-tables-hint')), findsOneWidget);
    await _tap(t, 'room-remove-lokal');
    await _tap(t, 'room-remove-confirm');
    expect(find.byKey(const Key('room-block-lokal')), findsNothing);
    expect(find.byKey(const Key('room-tables-hint')), findsNothing);
    expect(_text(t, 'table-count-value'), '12');
    expect(find.text('Mehrere Räume? Lege den ersten an.'), findsOneWidget);
  });

  testWidgets('sechs Räume: room-add gesperrt; Raum bis Tisch 99: room-add '
      'gesperrt', (t) async {
    await pumpSettings(t);
    await _restaurant(t);
    await setRooms(t, [
      for (var i = 0; i < 6; i++)
        Room(key: roomKeys[i], first: 1 + i * 5, count: 5),
    ]);
    expect(_enabled(t, 'room-add'), isFalse);
    await setRooms(t, const [Room(key: 'lokal', first: 90, count: 10)]);
    expect(_enabled(t, 'room-add'), isFalse);
    await setRooms(t, const [Room(key: 'lokal', first: 90, count: 9)]);
    expect(_enabled(t, 'room-add'), isTrue);
  });

  testWidgets('Mitarbeiter (kein Chef): room-add und die Zähler nehmen '
      'keinen Tipp an', (t) async {
    await pumpApp(
      t,
      SingleChildScrollView(
        child: RegisterKindSection(
          settings: RegisterSettings(
            registerKind: RegisterKind.restaurant,
            rooms: beispielRooms(),
          ),
          onChange: (_) {},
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
    // Die Räume stehen auch im Speicher: nur so kann ein Tipp auf einen
    // Zähler etwas ändern, wenn die Sperre fehlt.
    final repo = container.read(settingsRepositoryProvider);
    await t.runAsync(() => saveRooms(repo, beispielRooms()));
    await t.pumpAndSettle();
    expect((await repo.current()).rooms, beispielRooms());
    // Zu sehen ist alles; gesperrt und halb durchsichtig.
    expect(find.byKey(const Key('room-block-lokal')), findsOneWidget);
    expect(_enabled(t, 'room-add'), isFalse);
    for (final k in [
      'room-first-plus-lokal',
      'room-first-minus-gastgarten',
      'room-count-plus-gastgarten',
      'room-count-minus-lokal',
      'room-add',
      'room-remove-lokal',
    ]) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)), warnIfMissed: false);
      await t.pumpAndSettle();
      // Das Schreiben in den Speicher läuft in echter Zeit.
      await t.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 50),
      ));
      await t.pumpAndSettle();
    }
    // Zuerst der Speicher: er zeigt, dass kein Zähler etwas geändert hat.
    expect((await repo.current()).rooms, beispielRooms());
    expect(find.byKey(const Key('room-name-sheet')), findsNothing);
    expect(find.byKey(const Key('room-remove-question')), findsNothing);
    expect(
      t.widget<Opacity>(
        find.ancestor(
          of: find.byKey(const Key('room-block-lokal')),
          matching: find.byType(Opacity),
        ).first,
      ).opacity,
      lessThan(1),
    );
  });

  testWidgets('eine andere Einstellung ändern und speichern (Geldlade aus): '
      'die Räume sind danach noch da', (t) async {
    await pumpSettings(t);
    await _twoRooms(t);
    await _tap(t, 'toggle-drawer');
    final s = await settingsOf(t);
    expect(s.cashDrawerEnabled, isFalse);
    expect(s.tableLayout.rooms, beispielRooms());
    // Auch die Wahl "Gänge" und die Art speichern über den Bildschirm.
    await _tap(t, 'courses-toggle');
    expect((await _rooms(t)), beispielRooms());
    expect(find.byKey(const Key('room-block-gastgarten')), findsOneWidget);
  });

  testWidgets('alle Tippflächen der Karte sind mindestens 48 dp hoch, auf '
      '1024 x 600 mit Schrift 1,3 (Arabisch, ohne Überlauf)', (t) async {
    await pumpSettings(t, size: const Size(1024, 600), textScale: 1.3);
    await _restaurant(t);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    await setRooms(t, beispielRooms());
    await t.ensureVisible(find.byKey(const Key('room-block-gastgarten')));
    await t.pumpAndSettle();
    await _tap(t, 'room-remove-gastgarten');
    final taps = find.descendant(
      of: find.byKey(const Key('room-section')),
      matching: find.byType(Pressable),
    );
    expect(taps, findsWidgets);
    for (final e in taps.evaluate()) {
      final key = e.widget.key;
      final size = t.getSize(find.byWidget(e.widget));
      expect(size.height, greaterThanOrEqualTo(48), reason: '$key');
    }
    // Die Zähler: 56 dp.
    for (final k in ['room-first-minus-lokal', 'room-count-plus-lokal']) {
      expect(t.getSize(find.byKey(Key(k))), const Size(56, 56), reason: k);
    }
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    expect(t.takeException(), isNull);
    await _tap(t, 'room-remove-back');
    await _tap(t, 'room-add');
    final sheet = find.descendant(
      of: find.byKey(const Key('room-name-sheet')),
      matching: find.byType(Pressable),
    );
    expect(sheet, findsNWidgets(10));
    expect(t.takeException(), isNull);
  });
}
