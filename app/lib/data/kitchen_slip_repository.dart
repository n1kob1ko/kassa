// Die Zettel für die Küche (Runde, Storno, Tischwechsel) mit ihrem
// gespeicherten Zustand. Daraus kommen "Küchenbon fehlt" und der Hinweis in
// der Bestellung.

import 'package:drift/drift.dart';

import '../core/clock.dart';
import '../domain/station.dart';
import 'database.dart';

/// `course` ist der Abruf eines Gangs (Stufe 3a).
enum KitchenSlipKind { round, cancel, move, course }

enum KitchenSlipState { pending, printed, failed, hidden }

class KitchenSlip {
  const KitchenSlip({
    required this.id,
    required this.orderId,
    required this.kind,
    required this.eventSeq,
    required this.state,
    required this.createdAt,
    this.station = kitchenStation,
  });

  final String id;
  final String orderId;
  final KitchenSlipKind kind;

  /// Der Eintrag im Protokoll, auf den sich der Zettel bezieht. Bei einem
  /// Zettel für mehrere Stornos (alles Offene stornieren) der erste davon.
  final int eventSeq;
  final KitchenSlipState state;
  final DateTime createdAt;

  /// Die Station, für die der Zettel ist (Schlüssel; die Küche `kitchen`).
  final String station;
}

/// Liest eine Zeile aus `kitchen_slips`; für das [OrderRepository] offen.
KitchenSlip kitchenSlipOf(KitchenSlipRow r) => KitchenSlip(
  id: r.id,
  orderId: r.orderId,
  kind: KitchenSlipKind.values.byName(r.kind),
  eventSeq: r.eventSeq,
  state: KitchenSlipState.values.byName(r.state),
  createdAt: r.createdAt,
  station: r.station,
);

class KitchenSlipRepository {
  KitchenSlipRepository(this._db, this._clock);

  final KassaDatabase _db;
  final Clock _clock;

  /// Die Zettel von [orderId], die wartet oder gescheitert sind, der älteste
  /// zuerst.
  Stream<List<KitchenSlip>> watchMissing(String orderId) =>
      (_db.select(_db.kitchenSlipRows)
            ..where(
              (t) =>
                  t.orderId.equals(orderId) &
                  t.state.isIn([
                    KitchenSlipState.pending.name,
                    KitchenSlipState.failed.name,
                  ]),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.createdAt),
              (t) => OrderingTerm.asc(t.eventSeq),
            ]))
          .map(kitchenSlipOf)
          .watch();

  /// Die Zettel aller Bestellungen, die wartet oder gescheitert sind (für
  /// "Küchenbon fehlt" an den Kacheln), der älteste zuerst.
  Stream<List<KitchenSlip>> watchAllMissing() =>
      (_db.select(_db.kitchenSlipRows)
            ..where(
              (t) => t.state.isIn([
                KitchenSlipState.pending.name,
                KitchenSlipState.failed.name,
              ]),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.createdAt),
              (t) => OrderingTerm.asc(t.eventSeq),
            ]))
          .map(kitchenSlipOf)
          .watch();

  Future<KitchenSlip?> find(String id) => (_db.select(
    _db.kitchenSlipRows,
  )..where((t) => t.id.equals(id))).map(kitchenSlipOf).getSingleOrNull();

  /// Alle Zettel von [orderId], nach dem Eintrag im Protokoll geordnet.
  Future<List<KitchenSlip>> forOrder(String orderId) =>
      (_db.select(_db.kitchenSlipRows)
            ..where((t) => t.orderId.equals(orderId))
            ..orderBy([(t) => OrderingTerm.asc(t.eventSeq)]))
          .map(kitchenSlipOf)
          .get();

  /// Die Zettel zu einem Eintrag im Protokoll, einer je Station: die Küche
  /// zuerst, dann die übrigen Stationen nach Schlüssel.
  Future<List<KitchenSlip>> forEvent(String orderId, int eventSeq) async {
    final found =
        await (_db.select(_db.kitchenSlipRows)..where(
              (t) => t.orderId.equals(orderId) & t.eventSeq.equals(eventSeq),
            ))
            .map(kitchenSlipOf)
            .get();
    found.sort((a, b) => compareStations(a.station, b.station));
    return found;
  }

  Future<void> setState(String id, KitchenSlipState state) =>
      (_db.update(_db.kitchenSlipRows)..where((t) => t.id.equals(id))).write(
        KitchenSlipRowsCompanion(
          state: Value(state.name),
          updatedAt: Value(_clock.now()),
        ),
      );
}
