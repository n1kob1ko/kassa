// Stufe 4b-1 (Spec 5.3, 5.5): die Sätze, die das Handgerät zu einer Antwort
// der Kassa zeigt, an einem Ort. Task 14 ergänzt hier das Senden der übrigen
// Aufträge.

import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/command.dart';
import 'handheld_drafts.dart' show Blocked;

String _plain(String name) => name;

/// Der Name eines Platzes in der Sprache des Geräts: "Tisch 5", "Theke 3";
/// eine neue Bestellung an der Theke ohne Nummer: "Bestellung an der
/// Theke".
String handheldPlaceName(L10n l, OrderKind kind, int? number) =>
    switch ((kind, number)) {
      (OrderKind.table, final n?) => l.tablesTable(n),
      (OrderKind.counter, final n?) => l.tablesCounter(n),
      _ => l.handheldCounterNew,
    };

/// Der Satz zu einer Ablehnung der Kassa in der Sprache des Geräts.
///
/// [place] ist der Name des Platzes ("Tisch 5"). [data] sind die Angaben der
/// Kassa: bei `notYours` die zuständige Person (`ownerName`), bei `soldOut`
/// die Artikel (`itemIds`), deren Namen [itemName] in der Sprache des Geräts
/// nennt. [person] setzt einen Namen einer Person in den Satz (in Arabisch
/// als eigenen Abschnitt).
String refusalText(
  L10n l,
  Refusal refusal, {
  required String place,
  Map<String, dynamic> data = const {},
  String Function(String itemId)? itemName,
  String Function(String name) person = _plain,
}) => switch (refusal) {
  Refusal.menuChanged => l.handheldRefusedMenuChanged,
  Refusal.soldOut => l.handheldRefusedSoldOut(
    [
      for (final id in (data['itemIds'] as List? ?? const []).whereType<String>())
        itemName?.call(id) ?? id,
    ].join(l.uiListSeparator),
  ),
  Refusal.notYours => switch (data['ownerName']) {
    final String owner => l.tablesNotYours(place, person(owner)),
    _ => l.handheldRefusedChanged,
  },
  Refusal.locked => l.handheldRefusedLocked(place),
  Refusal.closed ||
  Refusal.changed ||
  Refusal.tableTaken => l.handheldRefusedChanged,
  Refusal.failed => l.handheldRefusedFailed,
  Refusal.notAllowed => l.handheldRefusedNotAllowed,
  Refusal.noPrinter => l.handheldRefusedNoPrinter,
  Refusal.nothingToOrder => l.handheldRefusedNothing,
};

/// Der Satz, wenn "Bestellen" nicht gesendet wurde ([Blocked]): "Ausverkauft:
/// Teigtaschen." und/oder "Nicht mehr auf der Karte: Mochi.". [menuText]
/// nennt einen Namen der Speisekarte in der Sprache des Geräts.
String blockedText(L10n l, Blocked b, String Function(String name) menuText) {
  String names(List<String> n) => n.map(menuText).join(l.uiListSeparator);
  return [
    if (b.soldOutNames.isNotEmpty) l.handheldRefusedSoldOut(names(b.soldOutNames)),
    if (b.droppedNames.isNotEmpty)
      l.handheldRefusedNotOnMenu(names(b.droppedNames)),
  ].join(' ');
}
