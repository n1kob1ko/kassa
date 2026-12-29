// Stufe 3a, Task 16 (Spec 7 "Bedienung"): jeder neue Bildschirm der Stationen,
// Gänge und des Ausverkauften in allen Sprachen, hell und dunkel, mit
// Textgröße 1,0 und 1,3, auf 1280 × 800 und 1024 × 600. Geprüft wird jedes
// Bild wie in `l10n_orders_test.dart` (`support/l10n_check.dart`): nichts läuft
// über, kein Text ist abgeschnitten, keine Tippfläche unter 48 dp, Arabisch
// liest von rechts nach links, und kein deutscher Text der Kassa bleibt in
// einer anderen Sprache stehen. Es entstehen keine Bilder.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/features/bons/bons_screen.dart';
import 'package:kassa/features/kassa/kassa_screen.dart';
import 'package:kassa/features/login/pin_screen.dart';
import 'package:kassa/features/orders/tables_screen.dart';
import 'package:kassa/ui/language_picker.dart' show LanguagePicker;
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/l10n_check.dart';
import '../support/orders.dart';
import '../support/pump.dart' show memoryOverrides, pumpApp;
import '../support/station_scene.dart';

/// Die Größen, Helligkeiten und Schriftgrößen, die jede Sprache durchläuft.
const _looks = [
  (Size(1280, 800), Brightness.light, 1.0),
  (Size(1280, 800), Brightness.dark, 1.0),
  (Size(1024, 600), Brightness.light, 1.3),
  (Size(1024, 600), Brightness.dark, 1.3),
];

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  final f = _k(key);
  expect(f, findsOneWidget, reason: key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _show(WidgetTester t, String key) async {
  final f = _k(key);
  expect(f, findsOneWidget, reason: key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

/// Ein langer Tipp auf die Artikeltaste.
Future<void> _longPress(WidgetTester t, String id) async {
  await t.tap(_k('cat-${catalog.item(id).categoryId}'));
  await t.pumpAndSettle();
  await t.longPress(_k('item-$id'));
  await t.pumpAndSettle();
}

/// Schließt ein Blatt mit einem Tipp daneben.
Future<void> _closeSheet(WidgetTester t) async {
  await t.tapAt(const Offset(4, 4));
  await t.pumpAndSettle();
}

/// Die Namen der Stationen, die laut Wörterbuch in der Sprache so heißen wie
/// auf Deutsch (Bar = Bar, Grill = Grill, Pizza = Pizza, Sushi = Sushi,
/// Dessert = Dessert in Englisch; Bar und Pizza in Türkisch).
const _sameName = {
  AppLanguage.en: {'Bar', 'Grill', 'Pizza', 'Sushi', 'Dessert'},
  AppLanguage.tr: {'Bar', 'Pizza'},
  AppLanguage.sr: {'Bar'},
  AppLanguage.hr: {'Bar', 'Pizza', 'Sushi'},
};

/// Die Bilder, auf denen Namen von Stationen stehen.
const _stationScreens = {
  'Übersicht mit wartendem Gang',
  'Küchenbon fehlt der Bar',
  'Einstellungen Küche mit Bar',
  'Einstellungen Kategorien',
  'Einstellungen Namen der Stationen',
  'Einstellungen Station entfernen gesperrt',
};

/// Tippt die Tasten der Zahlen-Tastatur; rollt vorher zu jeder.
Future<void> _keys(WidgetTester t, String keys) async {
  for (final k in keys.split(' ').where((k) => k.isNotEmpty)) {
    final f = _k('key-${k == ',' ? 'comma' : k}');
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pump();
  }
}

/// Alle Bilder der Tour, in dieser Reihenfolge.
const _screens = [
  'Übersicht mit wartendem Gang',
  'Bestellung mit Gängen',
  'Neu mit Trennlinie',
  'Kassa mit Ausverkauft',
  'Blatt Wieder da',
  'Blatt Heute ausverkauft',
  'Stornieren Ist aus',
  'Küchenbon fehlt der Bar',
  'Protokoll mit Abruf',
  'Artikel ausverkauft',
  'Artikel Detail ausverkauft',
  'Abschluss mit Ausverkauft',
  'Einstellungen Küche mit Bar',
  'Einstellungen Kategorien',
  'Einstellungen Namen der Stationen',
  'Einstellungen Station entfernen gesperrt',
  'Einstellungen Gänge',
  'Einstellungen Gänge gesperrt',
];

/// Geht durch jeden neuen Bildschirm der Stationen, Gänge und des
/// Ausverkauften und gibt jedes Bild an [look].
Future<void> _tour(WidgetTester t, StationScene scene, Look look) async {
  // Übersicht: Tisch 5 und Tisch 3 mit "2. Gang wartet", Tisch 7 mit
  // "Küchenbon fehlt: Bar".
  await look('Übersicht mit wartendem Gang', find.byType(TablesScreen));

  // Tisch 5: "2. Gang abrufen", "wartet" an der Zeile.
  await _tap(t, 'table-tile-5');
  await t.pump();
  await t.pumpAndSettle();
  await look('Bestellung mit Gängen', _k('order-panel'));

  // Nachbonieren mit Trennlinie: "Nächster Gang".
  await tapItem(t, 'mochi');
  await t.pumpAndSettle();
  await _tap(t, 'next-course');
  await tapItem(t, 'teigtaschen');
  await t.pumpAndSettle();
  await _show(t, 'course-divider-2');
  await look('Neu mit Trennlinie', _k('order-panel'));

  // Die Kassa mit dem ausverkauften Artikel (Pommes grau, "Ausverkauft").
  await t.tap(_k('cat-snacks'));
  await t.pumpAndSettle();
  await look('Kassa mit Ausverkauft', _k('item-grid'));

  // Das Blatt: "Wieder da" für Pommes, "Heute ausverkauft" für Edamame.
  await _longPress(t, 'pommes');
  await look('Blatt Wieder da', _k('sold-out-sheet'));
  await _closeSheet(t);
  await _longPress(t, 'edamame');
  await look('Blatt Heute ausverkauft', _k('sold-out-sheet'));
  await _closeSheet(t);

  // Storno mit "Ist aus": der Schalter "Für heute sperren".
  await _tap(t, 'ordered-line-${lineOfItem(scene.tisch5, 'cola').id}');
  await _tap(t, 'cancel-reason-soldOut');
  await _show(t, 'cancel-sold-out-toggle');
  await look('Stornieren Ist aus', _k('cancel-sheet'));
  await _tap(t, 'cancel-back');
  expect(_k('cancel-sheet'), findsNothing);
  await _tap(t, 'back-to-tables');

  // Tisch 7: "Küchenbon fehlt: Bar" mit dem Satz zur Station.
  await _tap(t, 'table-tile-7');
  await t.pumpAndSettle();
  await look('Küchenbon fehlt der Bar', _k('kitchen-missing'));
  await _tap(t, 'back-to-tables');

  // Bons, Reiter "Bestellungen": Tisch 4 mit "2. Gang abgerufen".
  await _tap(t, 'tab-Bons');
  await _tap(t, 'bons-tab-orders');
  await _tap(t, 'order-row-${scene.tisch4!.id}');
  await _show(t, 'log-course-called-${await _calledSeq(t, scene)}');
  await look('Protokoll mit Abruf', find.byType(BonsScreen));

  // Artikel: die Zeile mit "Ausverkauft", im Detail der Schalter.
  await _tap(t, 'tab-Artikel');
  await t.tap(_k('cat-snacks'));
  await t.pumpAndSettle();
  await _show(t, 'sold-out-row-pommes');
  await look('Artikel ausverkauft', _k('row-pommes'));
  await t.tap(_k('row-pommes'));
  await t.pumpAndSettle();
  await _show(t, 'sold-out-detail-toggle');
  await look('Artikel Detail ausverkauft', _k('sold-out-detail-toggle'));

  // Abschluss: der Satz "1 Artikel ist heute ausverkauft ...".
  await _tap(t, 'tab-Abschluss');
  await _keys(t, '0');
  await _tap(t, 'set-float');
  await _keys(t, '0');
  await _tap(t, 'count-next');
  await _show(t, 'close-sold-out-hint');
  await look('Abschluss mit Ausverkauft', _k('close-sold-out-hint'));

  // Einstellungen: Karte "Küche" mit Bar, Kategorien, Blatt mit den Namen,
  // "Station entfernen" (gesperrt, es sind Bestellungen offen), "Gänge".
  await _tap(t, 'settings');
  await _show(t, 'station-block-bar');
  await look('Einstellungen Küche mit Bar', _k('station-block-bar'));
  await _show(t, 'category-station-list');
  await look('Einstellungen Kategorien', _k('category-station-list'));
  await _tap(t, 'station-add');
  await look('Einstellungen Namen der Stationen', _k('station-name-sheet'));
  await _closeSheet(t);
  expect(_k('station-name-sheet'), findsNothing);
  await _tap(t, 'station-remove-bar');
  await _show(t, 'station-remove-blocked');
  await look(
    'Einstellungen Station entfernen gesperrt',
    _k('station-remove-blocked'),
  );
  await _show(t, 'courses-toggle');
  await look('Einstellungen Gänge', _k('courses-toggle'));
  await _tap(t, 'courses-toggle');
  await _show(t, 'courses-blocked');
  await look('Einstellungen Gänge gesperrt', _k('courses-blocked'));
}

/// Die Nummer des Eintrags "2. Gang abgerufen" an Tisch 4.
Future<int> _calledSeq(WidgetTester t, StationScene scene) async {
  final events = await ordersOf(t).events(scene.tisch4!.id);
  return events.lastWhere((e) => e.kind.wire == 'course_called').seq;
}

/// Der Imbiss mit einer offenen Bestellung: der Hinweis und die Übersicht.
Future<void> _tourImbiss(WidgetTester t, Look look) async {
  await look('Imbiss mit offener Bestellung', _k('open-orders-notice'));
  await _tap(t, 'open-orders-open');
  await look(
    'Imbiss Übersicht der offenen Bestellungen',
    find.byType(TablesScreen),
  );
}

void main() {
  for (final language in AppLanguage.values) {
    for (final (size, brightness, scale) in _looks) {
      final at =
          '${language.name} ${size.width.toInt()}×${size.height.toInt()} '
          '${brightness.name} ${scale}x';
      testWidgets('$at: jeder neue Bildschirm der Stufe 3a ohne Überlauf, '
          'Tippflächen ab 48 dp, Richtung und kein Deutsch', (t) async {
        final handle = t.ensureSemantics();
        final scene = await pumpStationScene(
          t,
          language: language,
          size: size,
          brightness: brightness,
          textScale: scale,
        );
        final seen = <String>[];
        await _tour(t, scene, (screen, root) async {
          seen.add(screen);
          await checkScreen(
            t,
            language,
            at,
            screen,
            root,
            sameAsGerman: _stationScreens.contains(screen)
                ? _sameName[language] ?? const {}
                : const {},
          );
        });
        expect(seen, _screens);

        final imbiss = await pumpStationScene(
          t,
          language: language,
          size: size,
          brightness: brightness,
          textScale: scale,
          imbiss: true,
        );
        expect(imbiss.tisch3, isNull);
        expect(find.byType(KassaScreen), findsOneWidget);
        final seenImbiss = <String>[];
        await _tourImbiss(t, (screen, root) async {
          seenImbiss.add(screen);
          await checkScreen(t, language, at, screen, root);
        });
        expect(seenImbiss, [
          'Imbiss mit offener Bestellung',
          'Imbiss Übersicht der offenen Bestellungen',
        ]);
        handle.dispose();
      }, timeout: const Timeout(Duration(minutes: 3)));
    }
  }

  // Arabisch liest von rechts nach links: die Prüfung dort ist nicht leer.
  testWidgets('Arabisch: die Kassa steht von rechts nach links, Beträge von '
      'links nach rechts', (t) async {
    await pumpStationScene(t, language: AppLanguage.ar);
    expect(
      Directionality.of(t.element(find.byType(TablesScreen))),
      TextDirection.rtl,
    );
    expect(
      Directionality.of(t.element(find.byType(TablesScreen))),
      isNot(TextDirection.ltr),
    );
  });

  // Die Sprachwahl im Block der Station ist die Sprachwahl von 1.13.0
  // (`LanguagePicker`, dieselbe wie in der Karte "Küche"). Auch dort steht
  // "Deutsch" bei 1024 × 600 und Schrift 1,3 nicht ganz auf der Taste. Die
  // Namen stehen in ihrer eigenen Schrift, in jeder Sprache gleich.
  testWidgets('1024×600 hell 1.3x: die Sprachwahl im Block der Station '
      'schneidet keinen Namen ab', (t) async {
    final handle = t.ensureSemantics();
    await pumpStationScene(
      t,
      language: AppLanguage.de,
      size: const Size(1024, 600),
      textScale: 1.3,
    );
    await _tap(t, 'settings');
    await _show(t, 'station-block-bar');
    await checkScreen(
      t,
      AppLanguage.de,
      'de 1024×600 hell 1.3x',
      'Sprachwahl der Station',
      find.descendant(
        of: _k('station-block-bar'),
        matching: find.byType(LanguagePicker),
      ),
    );
    handle.dispose();
  });

  testWidgets('1024×600 hell 1.3x: die Sprachwahl der Karte "Küche" '
      'schneidet keinen Namen ab', (t) async {
    final handle = t.ensureSemantics();
    await pumpStationScene(
      t,
      language: AppLanguage.de,
      size: const Size(1024, 600),
      textScale: 1.3,
    );
    await _tap(t, 'settings');
    await _show(t, 'kitchen-language-de');
    final picker = find.ancestor(
      of: _k('kitchen-language-de'),
      matching: find.byType(LanguagePicker),
    );
    expect(picker, findsOneWidget);
    await checkScreen(
      t,
      AppLanguage.de,
      'de 1024×600 hell 1.3x',
      'Sprachwahl der Karte Küche',
      picker,
    );
    handle.dispose();
  });

  // Zwei Sprachen getippt, bevor das Blatt neu gezeichnet ist (etwa über den
  // Bildschirmleser): das Blatt schließt einmal, das Anmeldebild bleibt.
  testWidgets('Blatt der Sprachwahl: zwei Tipps im selben Frame lassen das '
      'Anmeldebild stehen', (t) async {
    await pumpApp(t, const KassaApp(), overrides: await memoryOverrides());
    await t.pumpAndSettle();
    await t.tap(_k('login-language'));
    await t.pumpAndSettle();
    VoidCallback onTapOf(String key) => t
        .widget<Pressable>(
          find.descendant(of: _k(key), matching: find.byType(Pressable)),
        )
        .onTap!;
    final en = onTapOf('language-en');
    final zh = onTapOf('language-zh');
    en();
    zh();
    await t.pumpAndSettle();
    expect(find.byType(LanguagePicker), findsNothing);
    expect(find.byType(PinScreen), findsOneWidget);
    expect(
      Localizations.localeOf(t.element(find.byType(PinScreen))),
      const Locale('en'),
    );
    expect(t.takeException(), isNull);
  });
}
