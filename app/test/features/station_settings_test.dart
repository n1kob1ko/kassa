import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/devices/printer_discovery.dart';
import 'package:kassa/domain/station.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_devices.dart';
import '../support/kassa_pump.dart' show containerOf, pumpKassa, setSettings;
import '../support/pump.dart' show tapKeys;
import '../support/settings_pump.dart';
import '../support/station_rig.dart';
import '../support/stations.dart';

// Karte "Küche" der Einstellungen mit weiteren Stationen: anlegen, Block je
// Station, Kategorien, entfernen.

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _withStations(WidgetTester t, List<String> keys) => setSettings(
  t,
  (s) => s.copyWith(stations: [for (final k in keys) Station(key: k)]),
);

const _lan = FoundPrinter(
  kind: PrinterKind.network,
  name: 'Bar 192.168.1.70',
  address: '192.168.1.70:9100',
);

void main() {
  testWidgets('ohne weitere Station: Karte "Küche" wie bisher, dazu nur '
      '"Weitere Station" am Ende', (t) async {
    await pumpSettings(t);
    await setSettings(
      t,
      (s) => s.copyWith(kitchenMode: KitchenMode.receiptPrinter),
    );
    expect(find.byKey(const Key('kitchen-card')), findsOneWidget);
    // Die Karte ist die von heute: Schalter je Kategorie, keine Auswahl.
    expect(find.byKey(const Key('kitchen-category-getraenke')), findsOneWidget);
    expect(
      find.byKey(const Key('category-station-getraenke-none')),
      findsNothing,
    );
    expect(find.byKey(const Key('station-add')), findsOneWidget);
    expect(find.text('Weitere Station'), findsOneWidget);
    expect(find.byKey(const Key('station-name-sheet')), findsNothing);
    expect(find.byKey(const Key('station-block-bar')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('"Weitere Station" → Blatt mit acht Namen → "Bar": Block Bar '
      'da, gespeichert, am Bondrucker, Sprache der Küche', (t) async {
    await pumpSettings(t);
    await setSettings(t, (s) => s.copyWith(kitchenLanguage: AppLanguage.tr));
    await _tap(t, 'station-add');
    expect(find.byKey(const Key('station-name-sheet')), findsOneWidget);
    for (final k in stationKeys) {
      expect(find.byKey(Key('station-name-$k')), findsOneWidget, reason: k);
    }
    await t.tap(find.byKey(const Key('station-name-bar')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('station-name-sheet')), findsNothing);
    expect(find.byKey(const Key('station-block-bar')), findsOneWidget);
    final s = await settingsOf(t);
    expect(s.stations, [const Station(key: 'bar', language: AppLanguage.tr)]);
    expect(s.stations.single.ownPrinter, isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('zwei Namen im selben Frame getippt: eine Station, das Blatt '
      'zu, die Einstellungen bleiben da', (t) async {
    await pumpSettings(t);
    await _tap(t, 'station-add');
    // Beide Tipps kommen an, bevor das Blatt neu gezeichnet ist (etwa über
    // den Bildschirmleser): die Tasten rufen ihr onTap direkt.
    VoidCallback onTapOf(String key) => t
        .widget<Pressable>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Pressable),
          ),
        )
        .onTap!;
    final bar = onTapOf('station-name-bar');
    final grill = onTapOf('station-name-grill');
    bar();
    grill();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('station-name-sheet')), findsNothing);
    expect(find.byKey(const Key('kitchen-card')), findsOneWidget);
    expect((await settingsOf(t)).stations.map((s) => s.key), ['bar']);
    expect(t.takeException(), isNull);
  });

  testWidgets('zweite Station: "Bar" im Blatt gesperrt; mit drei weiteren '
      'Stationen ist "Weitere Station" weg', (t) async {
    await pumpSettings(t);
    await _withStations(t, ['bar']);
    await _tap(t, 'station-add');
    await t.tap(find.byKey(const Key('station-name-bar')));
    await t.pumpAndSettle();
    // Gesperrt: das Blatt bleibt offen, nichts ändert sich.
    expect(find.byKey(const Key('station-name-sheet')), findsOneWidget);
    expect((await settingsOf(t)).stations.map((s) => s.key), ['bar']);
    await t.tap(find.byKey(const Key('station-name-grill')));
    await t.pumpAndSettle();
    expect((await settingsOf(t)).stations.map((s) => s.key), ['bar', 'grill']);
    await _withStations(t, ['bar', 'grill', 'pizza']);
    expect(find.byKey(const Key('station-add')), findsNothing);
    expect(find.byKey(const Key('station-block-pizza')), findsOneWidget);
  });

  testWidgets('Mitarbeiter (kein Chef): keine Taste "Weitere Station", Blöcke '
      'gesperrt wie die Karte heute', (t) async {
    // Die Einstellungen sind nur für den Chef da (kein Knopf für
    // Mitarbeiter); auch mit Stationen führt kein Weg zu Taste oder Block.
    await pumpKassa(t);
    await setSettings(t, (s) => withBar(s));
    expect(find.byKey(const Key('settings')), findsNothing);
    expect(find.byKey(const Key('station-add')), findsNothing);
    expect(find.byKey(const Key('station-block-bar')), findsNothing);
    expect(find.byKey(const Key('kitchen-card')), findsNothing);
  });

  testWidgets('"Eigener Drucker" zeigt die Drucker-Auswahl; Netz-Adresse '
      'über die Zifferntasten; gespeichert', (t) async {
    await pumpSettings(t, discovery: FakeDiscovery(foundNetwork: [_lan]));
    await _withStations(t, ['bar']);
    expect(find.byKey(const Key('station-printer-bar-panel')), findsNothing);
    await _tap(t, 'station-printer-own-bar');
    expect((await settingsOf(t)).stations.single.ownPrinter, isTrue);
    // Ohne Drucker steht die Auswahl gleich offen, mit dem Fund.
    expect(find.byKey(const Key('station-printer-bar-panel')), findsOneWidget);
    expect(
      find.byKey(const Key('station-printer-bar-found-192.168.1.70:9100')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('station-no-printer-bar')), findsOneWidget);
    await _tap(t, 'station-printer-bar-address-open');
    await Scrollable.ensureVisible(
      t.element(find.byKey(const Key('printer-address-save'))),
      alignment: 1,
    );
    await t.pumpAndSettle();
    await tapKeys(t, '1 0 dot 0 dot 0 dot 7 7');
    await t.tap(find.byKey(const Key('printer-address-save')));
    await t.pumpAndSettle();
    final bar = (await settingsOf(t)).stations.single;
    expect(bar.printerKind, PrinterKind.network);
    expect(bar.printerAddress, '10.0.0.77:9100');
    expect(bar.ownPrinter, isTrue);
    expect(find.byKey(const Key('station-no-printer-bar')), findsNothing);
    // Die Kassa und die Küche behalten ihre Drucker.
    final s = await settingsOf(t);
    expect(s.printerKind, PrinterKind.none);
    expect(s.kitchenPrinterKind, PrinterKind.none);
    // Zurück auf "Am Bondrucker": die Auswahl ist weg, der Drucker bleibt
    // gespeichert.
    await _tap(t, 'station-printer-receipt-bar');
    expect(find.byKey(const Key('station-printer-bar-panel')), findsNothing);
    expect((await settingsOf(t)).stations.single.ownPrinter, isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('"Probe drucken" im Block Bar druckt am Drucker der Bar; '
      'Fehler steht im Block', (t) async {
    final rig = StationRig();
    await pumpSettings(t, extra: rig.overrides);
    await setSettings(t, rig.settings);
    await _tap(t, 'station-sample-bar');
    expect(rig.titles, ['BAR']);
    expect(rig.bar.log, isNotEmpty);
    expect(rig.kitchen.log, isEmpty);
    expect(rig.receipt.log, isEmpty);
    expect(find.text('Probe gedruckt.'), findsOneWidget);
    expect(find.byKey(const Key('station-sample-result-bar')), findsOneWidget);

    rig.bar.next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _tap(t, 'station-sample-bar');
    expect(
      find.descendant(
        of: find.byKey(const Key('station-block-bar')),
        matching: find.text(
          'Drucker nicht bereit. Ist er eingeschaltet und verbunden?',
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('Probe gedruckt.'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Kategorie Getränke auf "Bar": categoryStations {getraenke: '
      'bar}; auf "Kein Zettel": in skip, Eintrag weg; auf "Küche": beides '
      'weg', (t) async {
    await pumpSettings(t);
    await _withStations(t, ['bar']);
    await _tap(t, 'category-station-getraenke-bar');
    var s = await settingsOf(t);
    expect(s.categoryStations, {'getraenke': 'bar'});
    expect(s.kitchenSkipCategories, isEmpty);
    await _tap(t, 'category-station-getraenke-none');
    s = await settingsOf(t);
    expect(s.categoryStations, isEmpty);
    expect(s.kitchenSkipCategories, {'getraenke'});
    await _tap(t, 'category-station-getraenke-bar');
    s = await settingsOf(t);
    expect(s.categoryStations, {'getraenke': 'bar'});
    // Die Kategorie steht dann nicht mehr bei "Kein Zettel".
    expect(s.kitchenSkipCategories, isEmpty);
    await _tap(t, 'category-station-getraenke-none');
    await _tap(t, 'category-station-getraenke-kitchen');
    s = await settingsOf(t);
    expect(s.categoryStations, isEmpty);
    expect(s.kitchenSkipCategories, isEmpty);
    // Die anderen Kategorien bleiben bei der Küche.
    expect(s.routing.assigned('bowls'), kitchenStation);
    expect(t.takeException(), isNull);
  });

  testWidgets('mit weiterer Station steht die Liste der Kategorien auch bei '
      'Küche "Aus" da', (t) async {
    await pumpSettings(t);
    expect((await settingsOf(t)).kitchenMode, KitchenMode.off);
    expect(find.byKey(const Key('kitchen-category-getraenke')), findsNothing);
    expect(
      find.byKey(const Key('category-station-getraenke-kitchen')),
      findsNothing,
    );
    await _withStations(t, ['bar']);
    for (final id in ['bowls', 'snacks', 'suesses', 'getraenke']) {
      expect(
        find.byKey(Key('category-station-$id-kitchen')),
        findsOneWidget,
        reason: id,
      );
      expect(find.byKey(Key('category-station-$id-bar')), findsOneWidget);
      expect(find.byKey(Key('category-station-$id-none')), findsOneWidget);
    }
    // Statt der Schalter.
    await setSettings(
      t,
      (s) => s.copyWith(kitchenMode: KitchenMode.receiptPrinter),
    );
    expect(find.byKey(const Key('kitchen-category-getraenke')), findsNothing);
    expect(
      find.byKey(const Key('category-station-getraenke-kitchen')),
      findsOneWidget,
    );
  });

  testWidgets('"Station entfernen" mit offener Bestellung: Satz mit der '
      'Zahl, Station bleibt', (t) async {
    await pumpSettings(t);
    await setSettings(t, (s) => withBar(s));
    await placeWithCourses(containerOf(t).read(orderRepositoryProvider));
    await _tap(t, 'station-remove-bar');
    expect(find.byKey(const Key('station-remove-blocked')), findsOneWidget);
    expect(
      find.text(
        'Das geht erst, wenn keine Bestellung mehr offen ist. Offen: 1.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('station-remove-confirm')), findsNothing);
    await _tap(t, 'station-remove-back');
    expect(find.byKey(const Key('station-remove-blocked')), findsNothing);
    final s = await settingsOf(t);
    expect(s.stations.map((x) => x.key), ['bar']);
    expect(s.categoryStations, {'getraenke': 'bar'});
  });

  testWidgets('"Station entfernen" → "Entfernen": Block weg, Getränke wieder '
      'bei der Küche', (t) async {
    await pumpSettings(t);
    await setSettings(t, (s) => withBar(s));
    await _tap(t, 'station-remove-bar');
    expect(find.byKey(const Key('station-remove-question')), findsOneWidget);
    expect(
      find.text(
        'Station Bar entfernen? Ihre Kategorien gehören danach wieder zur '
        'Küche. Küchenbons dieser Station, die noch fehlen, werden '
        'ausgeblendet.',
      ),
      findsOneWidget,
    );
    // "Zurück" ändert nichts.
    await _tap(t, 'station-remove-back');
    expect(find.byKey(const Key('station-remove-question')), findsNothing);
    expect((await settingsOf(t)).stations, hasLength(1));
    await _tap(t, 'station-remove-bar');
    await _tap(t, 'station-remove-confirm');
    expect(find.byKey(const Key('station-block-bar')), findsNothing);
    final s = await settingsOf(t);
    expect(s.stations, isEmpty);
    expect(s.categoryStations, isEmpty);
    expect(s.routing.assigned('getraenke'), kitchenStation);
    // Die Taste zum Anlegen ist wieder da, die Liste wie früher.
    expect(find.byKey(const Key('station-add')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  Future<void> checkTaps(WidgetTester t) async {
    final taps = find.descendant(
      of: find.byKey(const Key('kitchen-card')),
      matching: find.byType(Pressable),
    );
    expect(taps, findsWidgets);
    for (final e in taps.evaluate()) {
      final size = t.getSize(find.byWidget(e.widget));
      expect(size.height, greaterThanOrEqualTo(48), reason: '${e.widget.key}');
    }
  }

  testWidgets('kein Textfeld; jede Tippfläche mindestens 48 dp; Arabisch von '
      'rechts nach links ohne Überlauf; 1024 x 600 ohne Überlauf', (t) async {
    await pumpSettings(
      t,
      size: const Size(1024, 600),
      textScale: 1.3,
      discovery: FakeDiscovery(foundNetwork: [_lan]),
    );
    await setSettings(
      t,
      (s) => s.copyWith(
        language: AppLanguage.ar,
        kitchenMode: KitchenMode.receiptPrinter,
        stations: const [
          Station(
            key: 'cold',
            ownPrinter: true,
            printerKind: PrinterKind.network,
            printerAddress: '192.168.1.70:9100',
            printerName: 'Drucker 192.168.1.70',
          ),
          Station(key: 'kitchen2'),
          Station(key: 'schank'),
        ],
        categoryStations: const {'getraenke': 'schank', 'snacks': 'cold'},
      ),
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    await _tap(t, 'station-remove-cold');
    await checkTaps(t);
    await _tap(t, 'station-remove-back');
    await checkTaps(t);
    // Das Blatt (mit zwei Stationen hat es noch freie Namen).
    await _withStations(t, ['cold']);
    await _tap(t, 'station-add');
    final sheet = find.descendant(
      of: find.byKey(const Key('station-name-sheet')),
      matching: find.byType(Pressable),
    );
    expect(sheet, findsNWidgets(8));
    for (final e in sheet.evaluate()) {
      expect(
        t.getSize(find.byWidget(e.widget)).height,
        greaterThanOrEqualTo(48),
        reason: '${e.widget.key}',
      );
    }
    expect(t.takeException(), isNull);
    // Arabisch: die Überschrift des Blocks steht rechts.
    await t.tap(find.byKey(const Key('station-name-sushi')));
    await t.pumpAndSettle();
    final card = t.getRect(find.byKey(const Key('kitchen-card')));
    final block = t.getRect(find.byKey(const Key('station-block-sushi')));
    expect(block.right, lessThanOrEqualTo(card.right));
    expect(block.left, greaterThanOrEqualTo(card.left));
    expect(
      Directionality.of(
        t.element(find.byKey(const Key('station-block-sushi'))),
      ),
      TextDirection.rtl,
    );
    expect(t.takeException(), isNull);
  });
}
