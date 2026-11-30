// Helfer für Tests rund um Räume (Stufe 3b). Keine Erwartungen.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/room.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'kassa_pump.dart';
import 'pump.dart';

/// Das Beispiel aus dem Plan: Lokal (Tisch 1 bis 12) mit Tisch 1 Quadrat auf
/// (0,0), Tisch 2 rund auf (2,0), Tisch 3 quer auf (4,0), Tisch 4 hoch auf
/// (0,2); Gastgarten (Tisch 20 bis 27) ohne Plan.
List<Room> beispielRooms() => const [
  Room(
    key: 'lokal',
    first: 1,
    count: 12,
    plan: {
      1: TablePlace(x: 0, y: 0),
      2: TablePlace(x: 2, y: 0, shape: TableShape.round),
      3: TablePlace(x: 4, y: 0, shape: TableShape.wide),
      4: TablePlace(x: 0, y: 2, shape: TableShape.tall),
    },
  ),
  Room(key: 'gastgarten', first: 20, count: 8),
];

/// Dieselben Räume wie [beispielRooms], aber ohne Plan: Lokal (Tisch 1 bis
/// 12) und Gastgarten (Tisch 20 bis 27) zeigen Kacheln.
List<Room> beispielRoomsOhnePlan() => [
  for (final r in beispielRooms()) r.copyWith(plan: const {}),
];

/// Speichert [rooms] in den Einstellungen der laufenden Kassa.
Future<void> setRooms(WidgetTester t, List<Room> rooms) =>
    setSettings(t, (s) => s.copyWith(rooms: rooms));

/// Speichert [rooms] in den Einstellungen von [repo].
Future<void> saveRooms(SettingsRepository repo, List<Room> rooms) async =>
    repo.save((await repo.current()).copyWith(rooms: rooms));

/// Restaurant mit [rooms] (Vorgabe [beispielRooms]), angemeldet ist der Chef.
/// Wie `pumpRestaurant` um 18:42; [extra] ersetzt weitere Provider.
Future<void> pumpChefRooms(
  WidgetTester t, {
  List<Room>? rooms,
  Size size = const Size(1280, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
  List<Override> extra = const [],
}) async {
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
      ...extra,
    ],
    size: size,
    brightness: brightness,
    textScale: textScale,
    pin: '4711',
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      rooms: rooms ?? beispielRooms(),
      language: language,
    ),
  );
}
