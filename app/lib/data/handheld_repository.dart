// An der Kassa (Stufe 4b-1): die Handgeräte und die Antworten auf ihre
// Aufträge. Die Schlüssel der Handgeräte liegen nicht hier, sondern im
// geschützten Speicher.

import 'package:drift/drift.dart';

import '../core/clock.dart';
import 'database.dart';

/// Ein Handgerät dieser Kassa.
class Handheld {
  const Handheld({
    required this.id,
    required this.number,
    required this.createdAt,
    this.installId,
    this.expiresAt,
    this.connectedSince,
    this.lastSeenAt,
    this.removedAt,
  });

  /// 32 Hex-Zeichen.
  final String id;

  /// Die Nummer, ab 1.
  final int number;
  final String? installId;
  final DateTime createdAt;

  /// Bis wann ein wartendes Handgerät gekoppelt werden kann.
  final DateTime? expiresAt;
  final DateTime? connectedSince;
  final DateTime? lastSeenAt;
  final DateTime? removedAt;

  bool get isPaired => connectedSince != null;
}

class HandheldRepository {
  HandheldRepository(this._db, this._clock);

  final KassaDatabase _db;
  final Clock _clock;

  /// Wie lange ein entferntes Handgerät noch zurückkommen kann.
  static const removeGrace = Duration(minutes: 1);

  /// Neue Zeile, noch nicht gekoppelt. Nummer: die kleinste Zahl ab 1, die
  /// keine Zeile trägt.
  Future<Handheld> createPending({
    required String id,
    required DateTime expiresAt,
  }) => _db.transaction(() async {
    final used = {
      for (final r in await _db.select(_db.handheldRows).get()) r.number,
    };
    var number = 1;
    while (used.contains(number)) {
      number++;
    }
    await _db
        .into(_db.handheldRows)
        .insert(
          HandheldRowsCompanion.insert(
            id: id,
            number: number,
            createdAt: _clock.now(),
            expiresAt: Value(expiresAt),
          ),
        );
    return (await find(id))!;
  });

  Future<Handheld?> find(String id) async {
    final row = await _row(id);
    return row == null ? null : _toHandheld(row);
  }

  /// Gekoppelt und nicht entfernt, nach Nummer.
  Stream<List<Handheld>> watchPaired() =>
      (_db.select(_db.handheldRows)
            ..where((t) => t.connectedSince.isNotNull() & t.removedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.number)]))
          .watch()
          .map((rows) => [for (final r in rows) _toHandheld(r)]);

  /// Zeilen, die nicht entfernt sind (gekoppelt oder wartend und nicht
  /// abgelaufen). Gezählt wird mit der Zeit jeder Änderung.
  Stream<int> watchLiveCount() =>
      (_db.select(_db.handheldRows)..where((t) => t.removedAt.isNull()))
          .watch()
          .map((rows) {
            final now = _clock.now();
            return rows.where((r) => !_expired(r, now)).length;
          })
          .distinct();

  /// Erste Begrüßung: bindet die Zeile an [installId]. false, wenn sie
  /// fehlt, entfernt oder abgelaufen ist oder schon an eine andere
  /// Installation gebunden ist. Mit derselben Installation: true, nichts
  /// ändert sich.
  Future<bool> bind(String id, {required String installId}) =>
      _db.transaction(() async {
        final row = await _row(id);
        if (row == null || row.removedAt != null) return false;
        if (row.installId != null) return row.installId == installId;
        final now = _clock.now();
        if (_expired(row, now)) return false;
        await _update(
          id,
          HandheldRowsCompanion(
            installId: Value(installId),
            connectedSince: Value(now),
          ),
        );
        return true;
      });

  /// Merkt, dass das Handgerät sich eben gemeldet hat.
  Future<void> touch(String id) =>
      _update(id, HandheldRowsCompanion(lastSeenAt: Value(_clock.now())));

  Future<void> remove(String id) =>
      _update(id, HandheldRowsCompanion(removedAt: Value(_clock.now())));

  Future<void> restore(String id) =>
      _update(id, const HandheldRowsCompanion(removedAt: Value(null)));

  /// Löscht abgelaufene wartende Zeilen und Zeilen, die länger als eine
  /// Minute entfernt sind. Ergebnis: ihre Ids.
  Future<List<String>> purge() => _db.transaction(() async {
    final now = _clock.now();
    final gone = [
      for (final r in await (_db.select(
        _db.handheldRows,
      )..orderBy([(t) => OrderingTerm.asc(t.number)])).get())
        if (_expired(r, now) ||
            (r.removedAt != null &&
                now.difference(r.removedAt!) > removeGrace))
          r.id,
    ];
    if (gone.isNotEmpty) {
      await (_db.delete(_db.handheldRows)..where((t) => t.id.isIn(gone))).go();
    }
    return gone;
  });

  /// Die gespeicherte Antwort auf den Auftrag [commandId]; null ohne.
  Future<String?> answerOf(String commandId) async =>
      (await (_db.select(_db.handheldCommandRows)
                ..where((t) => t.id.equals(commandId)))
              .getSingleOrNull())
          ?.answerJson;

  /// Speichert die Antwort auf einen ausgeführten Auftrag. Gibt es den
  /// Auftrag schon, wirft sie (der Schlüssel ist die Nummer des Auftrags).
  Future<void> saveAnswer({
    required String commandId,
    required String handheldId,
    required String staffId,
    required String kind,
    required String answerJson,
  }) => _db
      .into(_db.handheldCommandRows)
      .insert(
        HandheldCommandRowsCompanion.insert(
          id: commandId,
          handheldId: handheldId,
          staffId: staffId,
          kind: kind,
          at: _clock.now(),
          answerJson: answerJson,
        ),
        mode: InsertMode.insert,
      );

  /// Löscht die Aufträge vor [before]. Ergebnis: wie viele.
  Future<int> pruneCommands({required DateTime before}) => (_db.delete(
    _db.handheldCommandRows,
  )..where((t) => t.at.isSmallerThanValue(before))).go();

  /// Wartend (nicht gekoppelt) und die Zeit zum Koppeln ist um.
  static bool _expired(HandheldRow r, DateTime now) =>
      r.connectedSince == null &&
      r.expiresAt != null &&
      !now.isBefore(r.expiresAt!);

  Future<HandheldRow?> _row(String id) => (_db.select(
    _db.handheldRows,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> _update(String id, HandheldRowsCompanion values) => (_db.update(
    _db.handheldRows,
  )..where((t) => t.id.equals(id))).write(values);

  static Handheld _toHandheld(HandheldRow r) => Handheld(
    id: r.id,
    number: r.number,
    installId: r.installId,
    createdAt: r.createdAt,
    expiresAt: r.expiresAt,
    connectedSince: r.connectedSince,
    lastSeenAt: r.lastSeenAt,
    removedAt: r.removedAt,
  );
}
