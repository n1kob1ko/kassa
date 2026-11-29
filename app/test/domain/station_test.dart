import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/domain/station.dart';

void main() {
  test('Schlüssel: Küche und die acht weiteren Stationen', () {
    expect(kitchenStation, 'kitchen');
    expect(maxStations, 4);
    expect(stationKeys, hasLength(8));
    expect(isStationKey('kitchen'), isTrue);
    for (final key in stationKeys) {
      expect(isStationKey(key), isTrue, reason: key);
    }
    expect(isStationKey(''), isFalse);
    expect(isStationKey('Bar'), isFalse);
    expect(isStationKey('keller'), isFalse);
  });

  group('StationRouting', () {
    test('assigned: Eintrag gewinnt vor "Kein Zettel"; ohne Eintrag und ohne '
        'skip die Küche', () {
      const routing = StationRouting(
        printing: {'kitchen', 'bar'},
        categoryStations: {'getraenke': 'bar', 'suppen': 'bar'},
        skipCategories: {'getraenke', 'beilagen'},
      );
      // Eintrag vor skip.
      expect(routing.assigned('getraenke'), 'bar');
      expect(routing.assigned('suppen'), 'bar');
      // Nur skip: kein Zettel.
      expect(routing.assigned('beilagen'), '');
      // Weder noch: die Küche.
      expect(routing.assigned('bowls'), 'kitchen');
    });

    test('stationOf: Station druckt nicht → leer; reserved → leer', () {
      const routing = StationRouting(
        printing: {'bar'},
        categoryStations: {'getraenke': 'bar', 'pizza': 'pizza'},
      );
      expect(routing.stationOf('getraenke'), 'bar');
      // Die Pizza-Station druckt nicht: leer.
      expect(routing.stationOf('pizza'), '');
      // Die Küche druckt nicht: leer.
      expect(routing.stationOf('bowls'), '');
      // Reservierte Artikel (freier Betrag, Pfand zurück, Gutschein).
      expect(routing.stationOf('getraenke', reserved: true), '');
      expect(routing.stationOf('bowls', reserved: true), '');
      const withKitchen = StationRouting(printing: {'kitchen'});
      expect(withKitchen.stationOf('bowls'), 'kitchen');
      expect(withKitchen.stationOf('bowls', reserved: true), '');
    });

    test('legacy(kitchenOn: true, skip: {getraenke}): bowl → kitchen, '
        'getraenke → leer; kitchenOn false: alles leer', () {
      final on = StationRouting.legacy(
        kitchenOn: true,
        skipCategories: {'getraenke'},
      );
      expect(on.stationOf('bowls'), 'kitchen');
      expect(on.stationOf('getraenke'), '');
      expect(on.stationOf('bowls', reserved: true), '');
      final off = StationRouting.legacy(
        kitchenOn: false,
        skipCategories: {'getraenke'},
      );
      expect(off.stationOf('bowls'), '');
      expect(off.stationOf('getraenke'), '');
      expect(off.printing, isEmpty);
    });
  });

  group('StationSettings', () {
    const bar = Station(key: 'bar');
    const sushi = Station(key: 'sushi', ownPrinter: true);

    test('printingStations: Küche aus und Bar da → {bar}; Küche an → '
        '{kitchen, bar}', () {
      const off = RegisterSettings(stations: [bar]);
      expect(off.printingStations, {'bar'});
      const on = RegisterSettings(
        stations: [bar],
        kitchenMode: KitchenMode.receiptPrinter,
      );
      expect(on.printingStations, {'kitchen', 'bar'});
      expect(
        const RegisterSettings(kitchenMode: KitchenMode.kitchenPrinter)
            .printingStations,
        {'kitchen'},
      );
      expect(const RegisterSettings().printingStations, isEmpty);
    });

    test('stationOrder, station, hasExtraStations', () {
      const s = RegisterSettings(stations: [sushi, bar]);
      expect(s.stationOrder, ['kitchen', 'sushi', 'bar']);
      expect(s.station('bar'), bar);
      expect(s.station('kitchen'), isNull);
      expect(s.station('grill'), isNull);
      expect(s.hasExtraStations, isTrue);
      expect(const RegisterSettings().hasExtraStations, isFalse);
      expect(const RegisterSettings().stationOrder, ['kitchen']);
    });

    test('stationLanguage: Küche folgt kitchenLanguage', () {
      final s = const RegisterSettings(
        kitchenLanguage: AppLanguage.tr,
        stations: [Station(key: 'bar', language: AppLanguage.en)],
      );
      expect(s.stationLanguage('kitchen'), AppLanguage.tr);
      expect(s.stationLanguage('bar'), AppLanguage.en);
    });

    test('routing: Einträge nur für Stationen, die es gibt; Kein Zettel '
        'bleibt', () {
      const s = RegisterSettings(
        kitchenMode: KitchenMode.receiptPrinter,
        kitchenSkipCategories: {'beilagen'},
        stations: [bar],
        categoryStations: {'getraenke': 'bar', 'pizzen': 'pizza'},
      );
      final routing = s.routing;
      expect(routing.printing, {'kitchen', 'bar'});
      expect(routing.categoryStations, {'getraenke': 'bar'});
      expect(routing.skipCategories, {'beilagen'});
      expect(routing.stationOf('getraenke'), 'bar');
      // "pizza" gibt es nicht: die Kategorie fällt auf die Küche zurück.
      expect(routing.stationOf('pizzen'), 'kitchen');
      expect(routing.stationOf('beilagen'), '');
    });

    test('ohne weitere Station ist routing das Verhalten von 1.13.0', () {
      const s = RegisterSettings(
        kitchenMode: KitchenMode.kitchenPrinter,
        kitchenSkipCategories: {'getraenke'},
      );
      expect(s.routing.stationOf('bowls'), 'kitchen');
      expect(s.routing.stationOf('getraenke'), '');
    });
  });

  group('Station', () {
    test('toJson und fromJson', () {
      const s = Station(
        key: 'bar',
        ownPrinter: true,
        printerKind: PrinterKind.network,
        printerAddress: '192.0.2.7:9100',
        printerName: 'Bar-Drucker',
        printerColumns: 32,
        language: AppLanguage.en,
      );
      expect(Station.fromJson(s.toJson()), s);
      expect(
        Station.fromJson(const Station(key: 'grill').toJson()),
        const Station(key: 'grill'),
      );
    });

    test('fromJson: Unlesbares und unbekannter Schlüssel ergeben null, '
        'ohne zu werfen', () {
      for (final raw in <Object?>[
        null,
        42,
        'bar',
        <Object?>[],
        <String, Object?>{},
        {'key': 7},
        {'key': 'keller'},
        {'key': 'kitchen'},
      ]) {
        expect(Station.fromJson(raw), isNull, reason: '$raw');
      }
      // Fehlende oder falsche Nebenfelder fallen auf die Vorgaben.
      final s = Station.fromJson({
        'key': 'bar',
        'ownPrinter': 'ja',
        'printerKind': 'xyz',
        'printerColumns': 'breit',
        'language': 'fr',
      });
      expect(s, const Station(key: 'bar'));
    });

    test('copyWith', () {
      const s = Station(key: 'bar');
      final t = s.copyWith(ownPrinter: true, printerColumns: 32);
      expect((t.key, t.ownPrinter, t.printerColumns), ('bar', true, 32));
    });
  });
}
