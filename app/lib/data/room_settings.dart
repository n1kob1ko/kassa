// Die Räume der Einstellungen als Regeln (Stufe 3b, Spec 5.5).

import '../domain/room.dart';
import 'settings_repository.dart';

extension RoomSettings on RegisterSettings {
  /// Die Tische, die es gibt; die Räume gehen durch [cleanRooms].
  TableLayout get tableLayout =>
      TableLayout(tableCount: tableCount, rooms: cleanRooms(rooms));

  /// Der Raum [key] oder `null`.
  Room? room(String key) {
    for (final r in tableLayout.rooms) {
      if (r.key == key) return r;
    }
    return null;
  }
}
