// Der Drucker einer Station (Stufe 3a, Task 5): wer sich einen Drucker teilt,
// teilt sich eine Warteschlange.

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/station.dart';

import '../support/sales.dart';

/// Schreibt mit, wann ein Senden beginnt und endet.
class _Transport implements PrinterTransport {
  _Transport(this.log, this.name);

  final List<String> log;
  final String name;
  final sent = <Uint8List>[];

  @override
  void startCall(Duration limit) {}

  @override
  void abandon() {}

  @override
  Future<int?> status(List<int> request) async => null;

  @override
  Future<void> send(Uint8List bytes) async {
    log.add('$name start ${bytes.length}');
    await Future<void>.delayed(const Duration(milliseconds: 30));
    sent.add(bytes);
    log.add('$name end ${bytes.length}');
  }
}

void main() {
  late TestShop shop;
  late ProviderContainer container;
  late List<String> log;
  late Map<String, _Transport> transports;

  setUp(() async {
    shop = await TestShop.open();
    log = [];
    transports = {
      for (final a in ['192.168.0.50', '192.168.0.60', '192.168.0.70'])
        a: _Transport(log, a),
    };
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
        transportFactoryProvider.overrideWithValue(
          (settings) => transports[settings.printerAddress],
        ),
      ],
    );
    container.listen(receiptPrinterProvider, (_, _) {});
    container.listen(kitchenPrinterProvider, (_, _) {});
    container.listen(stationPrinterProvider('bar'), (_, _) {});
    container.listen(stationPrinterProvider('sushi'), (_, _) {});
  });
  tearDown(() async {
    container.dispose();
    await shop.close();
  });

  Station own(String key, String? address) => Station(
    key: key,
    ownPrinter: true,
    printerKind: PrinterKind.network,
    printerAddress: address,
  );

  Future<void> configure({
    KitchenMode kitchen = KitchenMode.kitchenPrinter,
    List<Station> stations = const [],
  }) async {
    final repo = container.read(settingsRepositoryProvider);
    await repo.save(
      (await repo.current()).copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.168.0.50',
        cashDrawerEnabled: false,
        kitchenMode: kitchen,
        kitchenPrinterKind: PrinterKind.network,
        kitchenPrinterAddress: '192.168.0.60',
        stations: stations,
      ),
    );
    for (var i = 0; i < 100; i++) {
      final s = container.read(settingsStreamProvider).value;
      final catalog = container.read(catalogStreamProvider).value;
      if (s != null &&
          catalog != null &&
          s.kitchenMode == kitchen &&
          listEquals(s.stations, stations)) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Einstellungen kamen nicht an');
  }

  ReceiptPrinter? station(String key) =>
      container.read(stationPrinterProvider(key));

  test('Bar "Am Bondrucker": dieselbe Instanz wie der Bondrucker', () async {
    await configure(stations: [const Station(key: 'bar')]);
    expect(station('bar'), same(container.read(receiptPrinterProvider)));
    expect(
      stationSharesReceiptPrinter(
        container.read(settingsStreamProvider).value!,
        'bar',
      ),
      isTrue,
    );
  });

  test('Bar und Sushi mit derselben Netz-Adresse: dieselbe Instanz; mit '
      'verschiedenen: zwei', () async {
    await configure(
      stations: [own('bar', '192.168.0.70'), own('sushi', ' 192.168.0.70 ')],
    );
    expect(station('bar'), isNotNull);
    expect(station('bar'), same(station('sushi')));
    expect(station('bar'), isNot(same(container.read(receiptPrinterProvider))));
    await configure(
      stations: [own('bar', '192.168.0.70'), own('sushi', '192.168.0.60')],
    );
    expect(station('bar'), isNot(same(station('sushi'))));
  });

  test('Netzdrucker mit und ohne Vorgabe-Port 9100 ist ein Gerät: Bar und '
      'Sushi dieselbe Instanz; Adresse des Bondruckers mit Port: der '
      'Bondrucker', () async {
    await configure(
      stations: [own('bar', '192.168.0.70'), own('sushi', '192.168.0.70:9100')],
    );
    expect(station('bar'), isNotNull);
    expect(station('bar'), same(station('sushi')));
    expect(station('bar'), isNot(same(container.read(receiptPrinterProvider))));
    // Ein anderer Port ist ein anderes Gerät.
    await configure(
      stations: [own('bar', '192.168.0.70'), own('sushi', '192.168.0.70:9101')],
    );
    expect(station('bar'), isNot(same(station('sushi'))));

    // Der Bondrucker steht als "192.168.0.50" da.
    await configure(stations: [own('bar', '192.168.0.50:9100')]);
    expect(station('bar'), same(container.read(receiptPrinterProvider)));
    expect(
      stationSharesReceiptPrinter(
        container.read(settingsStreamProvider).value!,
        'bar',
      ),
      isTrue,
    );
  });

  test('Bar mit eigenem Drucker, Art und Adresse des Bondruckers: dieselbe '
      'Instanz wie der Bondrucker', () async {
    await configure(
      stations: [own('bar', ' 192.168.0.50 '), own('sushi', '192.168.0.50')],
    );
    final receipt = container.read(receiptPrinterProvider);
    expect(station('bar'), same(receipt));
    expect(station('sushi'), same(receipt));
    expect(
      stationSharesReceiptPrinter(
        container.read(settingsStreamProvider).value!,
        'bar',
      ),
      isTrue,
    );
    // Eine andere Art mit gleicher Adresse ist ein anderes Gerät.
    await configure(
      stations: [
        own('bar', '192.168.0.50').copyWith(printerKind: PrinterKind.usb),
      ],
    );
    expect(station('bar'), isNot(same(receipt)));
  });

  test('Bar mit der Adresse des Küchendruckers: dieselbe Instanz wie die '
      'Küche', () async {
    await configure(stations: [own('bar', '192.168.0.60')]);
    expect(station('bar'), same(container.read(kitchenPrinterProvider)));
    expect(station('bar'), same(station(kitchenStation)));
  });

  test(
    'Küche aus: stationPrinter(kitchen) null, stationPrinter(bar) da',
    () async {
      await configure(
        kitchen: KitchenMode.off,
        stations: [own('bar', '192.168.0.70')],
      );
      expect(station(kitchenStation), isNull);
      expect(station('bar'), isNotNull);
      // Eine Station, die es nicht gibt, druckt nicht.
      expect(station('sushi'), isNull);
    },
  );

  test('Bar mit eigenem Drucker ohne Adresse: Druck endet notSetUp, nie am '
      'Bondrucker', () async {
    await configure(stations: [own('bar', null)]);
    final outcome = await station('bar')!
        .printRaster(() async => Uint8List.fromList([1, 2, 3]));
    expect(outcome.ok, isFalse);
    expect(outcome.problem, PrintProblem.notSetUp);
    for (final t in transports.values) {
      expect(t.sent, isEmpty);
    }
  });

  test('zwei Stationen an einem Drucker: zwei Aufträge nacheinander, nie '
      'zugleich (Reihenfolge im falschen Transport)', () async {
    await configure(
      stations: [own('bar', '192.168.0.70'), own('sushi', '192.168.0.70')],
    );
    final a = station('bar')!
        .printRaster(() async => Uint8List.fromList([1, 1, 1]));
    final b = station('sushi')!
        .printRaster(() async => Uint8List.fromList([2, 2]));
    final r = await Future.wait([a, b]);
    expect(r.every((o) => o.ok), isTrue);
    expect(log, [
      '192.168.0.70 start 3',
      '192.168.0.70 end 3',
      '192.168.0.70 start 2',
      '192.168.0.70 end 2',
    ]);
  });

  test('stationColumns: am Bondrucker die Breite des Bondruckers, sonst die '
      'der Station', () async {
    await configure(
      stations: [
        const Station(key: 'bar'),
        own('sushi', '192.168.0.70').copyWith(printerColumns: 32),
      ],
    );
    final s = container.read(settingsStreamProvider).value!;
    expect(stationColumns(s, 'bar'), s.printerColumns);
    expect(stationColumns(s, 'sushi'), 32);
    expect(stationColumns(s, kitchenStation), s.kitchenPrinterColumns);
  });

  test('Punkt 11: Bondrucker "192.0.2.10" und Küche "192.0.2.10:9100" '
      'teilen ein Gerät (eine Warteschlange)', () async {
    final repo = container.read(settingsRepositoryProvider);
    await repo.save(
      (await repo.current()).copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.0.2.10',
        cashDrawerEnabled: false,
        kitchenMode: KitchenMode.kitchenPrinter,
        kitchenPrinterKind: PrinterKind.network,
        kitchenPrinterAddress: '192.0.2.10:9100',
      ),
    );
    RegisterSettings? s;
    for (var i = 0; i < 100; i++) {
      s = container.read(settingsStreamProvider).value;
      if (s != null &&
          container.read(catalogStreamProvider).value != null &&
          s.kitchenPrinterAddress == '192.0.2.10:9100') {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(s?.kitchenPrinterAddress, '192.0.2.10:9100');
    expect(kitchenSharesReceiptPrinter(s!), isTrue);
    expect(
      container.read(kitchenPrinterProvider),
      same(container.read(receiptPrinterProvider)),
    );
    expect(
      station(kitchenStation),
      same(container.read(receiptPrinterProvider)),
    );
    expect(stationSharesReceiptPrinter(s, kitchenStation), isTrue);
  });
}
