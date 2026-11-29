import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart' show setSettings;
import '../support/settings_pump.dart';

// Bilder der weiteren Stationen in den Einstellungen. Neu erzeugen mit
// `flutter test --update-goldens test/golden/station_settings_golden_test.dart`.

/// Eine Kassa mit der Station Bar (eigener Drucker, Sprache Englisch) und der
/// Station Grill am Bondrucker; die Getränke gehören zur Bar, die Snacks zum
/// Grill.
RegisterSettings _stations(RegisterSettings s) => s.copyWith(
  kitchenMode: KitchenMode.receiptPrinter,
  printerKind: PrinterKind.network,
  printerAddress: '192.168.1.50:9100',
  printerName: 'Drucker 192.168.1.50',
  stations: const [
    Station(
      key: 'bar',
      ownPrinter: true,
      printerKind: PrinterKind.network,
      printerAddress: '192.168.1.70:9100',
      printerName: 'Drucker 192.168.1.70',
      language: AppLanguage.en,
    ),
    Station(key: 'grill'),
  ],
  categoryStations: const {'getraenke': 'bar', 'snacks': 'grill'},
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
    testWidgets('Einstellungen, Station Bar ($name)', (t) async {
      await pumpSettings(t, brightness: brightness);
      await setSettings(t, _stations);
      await _scrollTo(t, 'station-block-bar');
      await _look(t, 'einstellungen_station_bar_$name');
    });
  }

  testWidgets('Einstellungen, Station Bar (Arabisch)', (t) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => _stations(s).copyWith(language: AppLanguage.ar),
    );
    await _scrollTo(t, 'station-block-bar');
    await _look(t, 'einstellungen_station_bar_arabisch');
  });

  testWidgets('Einstellungen, Station Bar (1024 x 600, große Schrift)', (
    t,
  ) async {
    await pumpSettings(t, size: const Size(1024, 600), textScale: 1.3);
    await setSettings(t, _stations);
    await _scrollTo(t, 'station-block-bar');
    await _look(t, 'einstellungen_station_bar_klein');
  });

  testWidgets('Einstellungen, Blatt mit den Namen der Stationen (hell)', (
    t,
  ) async {
    await pumpSettings(t);
    await setSettings(t, _stations);
    await t.ensureVisible(find.byKey(const Key('station-add')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('station-add')));
    await t.pumpAndSettle();
    await _look(t, 'einstellungen_station_namen_hell');
  });

  testWidgets('Einstellungen, Kategorien mit weiteren Stationen (hell)', (
    t,
  ) async {
    await pumpSettings(t);
    await setSettings(t, _stations);
    await _scrollTo(t, 'category-station-list');
    await _look(t, 'einstellungen_station_kategorien_hell');
  });

  testWidgets('Einstellungen, Station entfernen, Rückfrage (hell)', (t) async {
    await pumpSettings(t);
    await setSettings(t, _stations);
    await t.ensureVisible(find.byKey(const Key('station-remove-bar')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('station-remove-bar')));
    await t.pumpAndSettle();
    await _look(t, 'einstellungen_station_entfernen_hell');
  });
}
