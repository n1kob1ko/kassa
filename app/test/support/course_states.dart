// Helfer für die großen Tests der Stufe 3a: der Stand einer Bestellung aus der
// Datenbank und aus dem Protokoll (mit Station, Gang und abgerufenem Gang),
// und die Zettel der Stationen. Keine Erwartungen.

import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order_replay.dart';

/// Der Stand von [orderId]: links, wie die Datenbank ihn hält, rechts, wie das
/// Protokoll allein ihn ergibt (Art, Nummer, Zustand, abgerufener Gang, Zahl
/// und Kennungen der Zeilen, je Zeile Menge bestellt, storniert, bezahlt,
/// Station und Gang). Sind beide
/// gleich, ist das Protokoll vollständig.
Future<(List<Object>, List<Object>)> courseStatesOf(
  OrderRepository orders,
  String orderId,
) async {
  final o = (await orders.find(orderId))!;
  final r = replayOrder(await orders.events(orderId));
  final byId = {for (final l in r.lines) l.lineId: l};
  return (
    <Object>[
      o.kind,
      o.number,
      o.state,
      o.courseCalled,
      o.hasWaiting,
      o.lines.length,
      [for (final l in o.lines) l.id]..sort(),
      for (final l in o.lines)
        (
          l.id,
          l.orderedQuantity,
          l.cancelledQuantity,
          l.paidQuantity,
          l.station,
          l.course,
        ),
    ],
    <Object>[
      r.kind,
      r.number,
      r.state,
      r.courseCalled,
      r.hasWaiting,
      r.lines.length,
      [for (final l in r.lines) l.lineId]..sort(),
      for (final l in o.lines)
        if (byId[l.id] case final x?)
          (x.lineId, x.ordered, x.cancelled, x.paid, x.station, x.course)
        else
          'fehlt ${l.id}',
    ],
  );
}

/// Wie oft ein Zettel je Eintrag im Protokoll und Station in `kitchen_slips`
/// steht; jeder Wert über 1 ist ein Fehler (der Index verbietet es).
Future<Map<(int, String), int>> slipsPerEventAndStation(
  KitchenSlipRepository slips,
  String orderId,
) async {
  final counts = <(int, String), int>{};
  for (final s in await slips.forOrder(orderId)) {
    final key = (s.eventSeq, s.station);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return counts;
}

/// Menge je Station und Zeile ("Name / Option / Option") auf den Zetteln der
/// Art [kind] mit dem Banner [banner] (ohne: Zettel ohne Banner), je nach
/// Titel des Zettels. Eine wartende Zeile zählt wie jede andere.
Map<String, Map<String, int>> printedPerStation(
  Iterable<KitchenTicket> tickets, {
  required KitchenTicketKind kind,
  String? banner,
}) {
  final result = <String, Map<String, int>>{};
  for (final t in tickets) {
    if (t.kind != kind || t.banner != banner) continue;
    final perStation = result.putIfAbsent(t.title, () => {});
    for (final l in t.lines) {
      final key = [l.name, ...l.options].join(' / ');
      perStation[key] = (perStation[key] ?? 0) + l.quantity;
    }
  }
  return result;
}
