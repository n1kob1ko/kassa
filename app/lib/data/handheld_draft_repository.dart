// Am Handgerät (Stufe 4b-1): der Entwurf je Ort und der gesendete Auftrag,
// bis seine Antwort da ist. Orte: `table:5`, `order:<id>` (Theke, gibt es
// schon), `counter:new`.

import 'dart:convert';

import 'package:drift/drift.dart';

import '../core/clock.dart';
import 'database.dart';

/// Ein gespeicherter Entwurf an einem Ort.
class StoredDraft {
  const StoredDraft({
    required this.place,
    required this.cartJson,
    this.pendingCommandId,
    this.pendingSince,
  });

  final String place;

  /// Der Bon als JSON (`Cart.toJson`).
  final String cartJson;

  /// Der gesendete Auftrag, dessen Antwort noch fehlt.
  final String? pendingCommandId;

  /// Wann [pendingCommandId] gemerkt wurde ("Bestellen" getippt, Uhr des
  /// Geräts); null ohne offenen Auftrag.
  final DateTime? pendingSince;
}

class HandheldDraftRepository {
  HandheldDraftRepository(this._db, this._clock);

  final KassaDatabase _db;
  final Clock _clock;

  Future<StoredDraft?> find(String place) async {
    final row = await _row(place);
    return row == null ? null : _toDraft(row);
  }

  /// Alle Entwürfe, nach Ort.
  Future<List<StoredDraft>> all() async => [
    for (final r in await (_db.select(
      _db.handheldDraftRows,
    )..orderBy([(t) => OrderingTerm.asc(t.place)])).get())
      _toDraft(r),
  ];

  /// Leerer Bon und kein offener Auftrag: die Zeile wird gelöscht.
  Future<void> save(String place, {required String cartJson}) =>
      _db.transaction(() async {
        final row = await _row(place);
        if (_isEmptyCart(cartJson) && row?.pendingCommandId == null) {
          await delete(place);
          return;
        }
        await _db
            .into(_db.handheldDraftRows)
            .insertOnConflictUpdate(
              HandheldDraftRowsCompanion(
                place: Value(place),
                cartJson: Value(cartJson),
                // Ist ein Auftrag offen, bleibt die Zeit des "Bestellen"
                // ([StoredDraft.pendingSince]).
                updatedAt: Value(
                  row?.pendingCommandId != null
                      ? row!.updatedAt
                      : _clock.now(),
                ),
              ),
            );
      });

  /// Merkt die Nummer des gesendeten Auftrags, bis die Antwort da ist. Ohne
  /// Entwurf an [place] entsteht einer mit leerem Bon.
  Future<void> setPending(String place, {required String commandId}) =>
      _db.transaction(() async {
        final row = await _row(place);
        await _db
            .into(_db.handheldDraftRows)
            .insertOnConflictUpdate(
              HandheldDraftRowsCompanion(
                place: Value(place),
                cartJson: Value(row?.cartJson ?? _emptyCart),
                pendingCommandId: Value(commandId),
                updatedAt: Value(_clock.now()),
              ),
            );
      });

  /// Die Antwort ist da: kein Auftrag ist mehr offen. Der Bon bleibt.
  Future<void> clearPending(String place) =>
      (_db.update(_db.handheldDraftRows)..where((t) => t.place.equals(place)))
          .write(
            HandheldDraftRowsCompanion(
              pendingCommandId: const Value(null),
              updatedAt: Value(_clock.now()),
            ),
          );

  /// Ersetzt die Zeile an [place] in einem Schritt durch eine ohne Auftrag
  /// (ein gemerkter Auftrag fällt weg); ein leerer Bon hinterlässt keine
  /// Zeile. Scheitert es, bleibt die alte Zeile, wie sie war.
  Future<void> replace(String place, {required String cartJson}) =>
      _db.transaction(() async {
        await (_db.delete(
          _db.handheldDraftRows,
        )..where((t) => t.place.equals(place))).go();
        if (_isEmptyCart(cartJson)) return;
        await _db
            .into(_db.handheldDraftRows)
            .insert(
              HandheldDraftRowsCompanion(
                place: Value(place),
                cartJson: Value(cartJson),
                updatedAt: Value(_clock.now()),
              ),
            );
      });

  Future<void> delete(String place) => (_db.delete(
    _db.handheldDraftRows,
  )..where((t) => t.place.equals(place))).go();

  /// Der leere Bon, wie `Cart.toJson` ihn schreibt.
  static const _emptyCart = '{"lines":[]}';

  /// Ein Bon ohne Zeilen. JSON, das sich nicht lesen lässt, gilt nicht als
  /// leer.
  static bool _isEmptyCart(String json) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map) return false;
      final lines = decoded['lines'];
      return lines is List && lines.isEmpty;
    } on FormatException {
      return false;
    }
  }

  Future<HandheldDraftRow?> _row(String place) => (_db.select(
    _db.handheldDraftRows,
  )..where((t) => t.place.equals(place))).getSingleOrNull();

  static StoredDraft _toDraft(HandheldDraftRow r) => StoredDraft(
    place: r.place,
    cartJson: r.cartJson,
    pendingCommandId: r.pendingCommandId,
    pendingSince: r.pendingCommandId == null ? null : r.updatedAt,
  );
}
