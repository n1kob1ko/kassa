// Drucker für Tests mit weiteren Stationen: Bondrucker, Küchendrucker und
// Drucker der Bar sind je ein [FakePrinter]; die Zettel zeichnet ein
// Ersatz-Zeichner und merkt sie sich. Keine Erwartungen.

import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/domain/kitchen_ticket.dart';

import 'fake_devices.dart';
import 'stations.dart';

/// Die Drucker einer Kassa mit Küche und Bar. Die Getränke gehören zur Bar.
///
/// [mode] ist der Küchenbon: "Am Bondrucker" ([KitchenMode.receiptPrinter]),
/// "Am Küchendrucker" oder "Aus". [barAtReceipt]: die Bar druckt am
/// Bondrucker, sonst an ihrem eigenen Drucker.
class StationRig {
  StationRig({
    this.mode = KitchenMode.kitchenPrinter,
    this.barAtReceipt = false,
  });

  final KitchenMode mode;
  final bool barAtReceipt;

  final receipt = FakePrinter();
  final kitchen = FakePrinter();
  final bar = FakePrinter();

  /// Die gezeichneten Zettel in der Reihenfolge des Zeichnens.
  final rendered = <KitchenTicket>[];

  /// Die Titel der gezeichneten Zettel ("KÜCHE", "BAR").
  List<String> get titles => [for (final t in rendered) t.title];

  /// Die Zeilen (Name) des zuletzt gezeichneten Zettels mit [title].
  List<String> linesOf(String title) => [
    for (final l in rendered.lastWhere((t) => t.title == title).lines) l.name,
  ];

  /// Die Ersatzteile für `memoryOverrides` und `pumpKassa`.
  List<Override> get overrides => [
    kitchenPrinterProvider.overrideWith(
      (ref) => mode == KitchenMode.receiptPrinter
          ? ref.watch(receiptPrinterProvider)
          : kitchen,
    ),
    stationPrinterProvider('bar').overrideWith(
      (ref) => barAtReceipt ? ref.watch(receiptPrinterProvider) : bar,
    ),
    kitchenImageRendererProvider.overrideWithValue((
      ticket, {
      required widthDots,
    }) async {
      rendered.add(ticket);
      return MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));
    }),
  ];

  /// Die Einstellungen dazu.
  RegisterSettings settings(RegisterSettings s) =>
      withBar(s, categories: {'getraenke'}).copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.168.0.50',
        cashDrawerEnabled: false,
        kitchenMode: mode,
        kitchenPrinterKind: mode == KitchenMode.kitchenPrinter
            ? PrinterKind.network
            : PrinterKind.none,
        kitchenPrinterAddress: mode == KitchenMode.kitchenPrinter
            ? '192.168.0.60'
            : null,
        stations: [
          Station(
            key: 'bar',
            ownPrinter: !barAtReceipt,
            printerKind: barAtReceipt ? PrinterKind.none : PrinterKind.network,
            printerAddress: barAtReceipt ? null : '192.168.0.70',
          ),
        ],
      );
}
