import 'package:material_ui/material_ui.dart';

/// Schließt [route], aber nur, wenn sie noch oben liegt. Ein Blatt, das schon
/// zugeht (Tipp daneben, Zurück, ein zweiter Tipp im selben Frame), bleibt
/// so: Ein `pop` nähme sonst die Seite darunter weg, und die App hat nur eine.
/// `mounted` reicht dafür nicht, das Blatt hängt während seiner
/// Schließ-Animation noch im Baum. [route] merkt man sich mit
/// `ModalRoute.of(context)`, bevor man wartet. Gibt zurück, ob geschlossen
/// wurde.
bool closeIfCurrent(ModalRoute<Object?>? route) {
  if (route == null || !route.isCurrent) return false;
  route.navigator?.pop();
  return true;
}
