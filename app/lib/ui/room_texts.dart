// Der Name eines Raums in der Bediensprache, für Tasten und Hinweise.

import '../l10n/generated/l10n.dart';

/// "Lokal", "Gastgarten", "Terrasse" … für den Raum [key] in der
/// Bediensprache. Ein unbekannter Schlüssel steht unverändert da.
String roomName(L10n l, String key) => switch (key) {
  'lokal' => l.roomNameLokal,
  'gastgarten' => l.roomNameGastgarten,
  'terrasse' => l.roomNameTerrasse,
  'bar' => l.roomNameBar,
  'saal' => l.roomNameSaal,
  'stueberl' => l.roomNameStueberl,
  'wintergarten' => l.roomNameWintergarten,
  'oben' => l.roomNameOben,
  'keller' => l.roomNameKeller,
  'nebenraum' => l.roomNameNebenraum,
  _ => key,
};
