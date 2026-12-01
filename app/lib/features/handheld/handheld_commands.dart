// Stufe 4b-1 (Spec 5.3, 5.5): die Sätze, die das Handgerät zu einer Antwort
// der Kassa zeigt, an einem Ort, und das Senden der Aufträge, die kein
// "Bestellen" sind ([sendOnce]). "Bestellen" geht nur über
// HandheldDrafts.place.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart';
import '../../remote/command.dart';
import '../../remote/remote_providers.dart';
import 'handheld_drafts.dart' show Blocked;

/// So lange wartet [sendOnce] nach einem Auftrag ohne Antwort höchstens auf
/// die Verbindung, bevor es nachfragt.
const sendOnceReconnectWait = Duration(seconds: 10);

/// Schickt einen Auftrag, der kein "Bestellen" ist, genau einmal mit einer
/// neuen Nummer. Kommt keine Antwort, fragt es einmal mit `ask` nach (das
/// fragt nur, ob die Kassa den Auftrag kennt, und führt nichts aus); ist die
/// Verbindung gerade weg, wartet es dafür höchstens [sendOnceReconnectWait]
/// auf sie. Kennt die Kassa den Auftrag, kommt ihre Antwort; sonst (oder
/// ohne Verbindung) null, und der Bildschirm sagt "Keine Antwort von der
/// Kassa. Der Stand zeigt, was gilt." Denselben Auftrag schickt es nie noch
/// einmal.
Future<RemoteAnswer?> sendOnce(WidgetRef ref, RemoteCommand command) =>
    sendOnceWith(ref.read(handheldClientProvider), command);

/// [sendOnce] mit einem bestimmten Client.
Future<RemoteAnswer?> sendOnceWith(
  HandheldClient client,
  RemoteCommand command, {
  Duration reconnectWait = sendOnceReconnectWait,
}) async {
  final commandId = const Uuid().v4();
  final answer = await client.send(commandId, command);
  if (answer != null) return answer;
  if (!await _online(client, reconnectWait)) return null;
  final asked = await client.ask(commandId);
  if (asked == null || !asked.known) return null;
  return asked.answer;
}

/// Wartet, bis der Client verbunden ist (höchstens [limit]); true, wenn er
/// es ist.
Future<bool> _online(HandheldClient client, Duration limit) async {
  bool now() => client.state.value.phase == LinkPhase.online;
  if (now()) return true;
  final done = Completer<bool>();
  void check() {
    if (now() && !done.isCompleted) done.complete(true);
  }

  client.state.addListener(check);
  final timer = Timer(limit, () {
    if (!done.isCompleted) done.complete(now());
  });
  try {
    return await done.future;
  } finally {
    timer.cancel();
    client.state.removeListener(check);
  }
}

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
/// als eigenen Abschnitt). [target] ist bei `tableTaken` der Tisch, an den
/// es gehen sollte ("Tisch 7 ist besetzt."); [command] macht den Satz bei
/// `notAllowed` genauer (beim Stornieren derselbe Satz wie an der Kassa).
String refusalText(
  L10n l,
  Refusal refusal, {
  required String place,
  Map<String, dynamic> data = const {},
  String Function(String itemId)? itemName,
  String Function(String name) person = _plain,
  String? target,
  RemoteCommand? command,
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
  Refusal.closed || Refusal.changed => l.handheldRefusedChanged,
  // "Tisch 7 ist besetzt.": der Tisch, an den es gehen sollte.
  Refusal.tableTaken => l.handheldRefusedTableTaken(target ?? place),
  Refusal.failed => l.handheldRefusedFailed,
  // Beim Stornieren derselbe Satz wie an der Kassa.
  Refusal.notAllowed => switch (command) {
    CancelLine() => l.orderCancelChefOnly,
    _ => l.handheldRefusedNotAllowed,
  },
  Refusal.noPrinter => l.handheldRefusedNoPrinter,
  Refusal.nothingToOrder => l.handheldRefusedNothing,
  Refusal.counting => l.handheldRefusedCounting,
  Refusal.payAtRegister => l.handheldPayAtRegister,
  Refusal.tooLittle => l.handheldPayTooLittle,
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
