// Stufe 4b-1: "Neu" je Platz am Handgerät (Spec 5.3, 5.5 "Neu gehört dem
// Gerät"). Im Speicher und in der Tabelle handheld_drafts, damit "Neu" ein
// Beenden der App übersteht.
//
// "Bestellen" ([HandheldDrafts.place]) merkt den Auftrag in der Datenbank,
// bevor er gesendet wird. Kommt keine Antwort, ist der Platz "in Zweifel":
// "Neu" lässt sich nicht ändern, bis [HandheldDrafts.resolveDoubts] mit der
// Kassa klärt, ob der Auftrag angekommen ist. Das geschieht von selbst,
// sobald es geht: gleich nach "Bestellen" ohne Antwort (auf derselben
// Verbindung), nach `ask` ohne Antwort alle [draftsAskAgain] wieder, beim
// Laden mit stehender Verbindung und nach jedem neuen Verbinden. Der Auftrag selbst wird nie
// noch einmal gesendet; ein neuer Tipp auf "Bestellen" hat eine neue
// Nummer.
//
// Orte (wie in HandheldDraftRepository): `table:5`, `order:<id>`,
// `counter:new`.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show
        ErrorDescription,
        FlutterError,
        FlutterErrorDetails,
        ValueListenable,
        ValueNotifier;
import 'package:uuid/uuid.dart';

import '../../core/clock.dart';
import '../../data/handheld_draft_repository.dart';
import '../../domain/cart.dart';
import '../../domain/catalog.dart';
import '../../domain/order.dart';
import '../../remote/client.dart';
import '../../remote/command.dart';
import '../../remote/mirror_wire.dart' show menuStampOf;

/// Ein `ask` ohne Antwort, während die Verbindung steht: so bald wieder
/// fragen.
const draftsAskAgain = Duration(seconds: 2);

/// Ab diesem Alter eines "Bestellen" (Uhr des Handgeräts) ist ein Zweifel
/// alt: Sagt die Kassa dann "unbekannt", kann sie den Auftrag beim
/// Tagesabschluss gelöscht haben (Spec 5.6). Das Handgerät sagt dann nicht
/// "noch nicht bestellt", sondern bittet, an der Kassa nachzusehen
/// (Festlegung P26). Ein Alter unter 0 (Uhr zurückgestellt) gilt auch als
/// alt.
const draftsStaleDoubt = Duration(hours: 6);

/// "Neu" an einem Platz.
class HandheldDraft {
  const HandheldDraft({
    required this.place,
    required this.cart,
    this.inDoubt = false,
    this.droppedNames = const [],
  });

  final String place;
  final Cart cart;

  /// Ein Auftrag ist gesendet, seine Antwort fehlt: "Neu" ist gesperrt.
  final bool inDoubt;

  /// Artikel, die mit der neuen Speisekarte aus "Neu" gefallen sind und
  /// noch nicht gezeigt wurden.
  final List<String> droppedNames;

  HandheldDraft _with({Cart? cart, bool? inDoubt, List<String>? dropped}) =>
      HandheldDraft(
        place: place,
        cart: cart ?? this.cart,
        inDoubt: inDoubt ?? this.inDoubt,
        droppedNames: dropped ?? droppedNames,
      );
}

sealed class PlaceOutcome {
  const PlaceOutcome();
}

/// Die Kassa hat die Runde gespeichert.
class Placed extends PlaceOutcome {
  const Placed(this.orderId, this.kind, this.number);

  final String orderId;
  final OrderKind kind;
  final int number;
}

/// Die Kassa hat abgelehnt; "Neu" bleibt.
class Refused extends PlaceOutcome {
  const Refused(this.refusal, [this.data = const {}]);

  final Refusal refusal;
  final Map<String, dynamic> data;
}

/// Keine Verbindung (nichts gesendet) oder keine Antwort (der Platz ist in
/// Zweifel).
class NoAnswer extends PlaceOutcome {
  const NoAnswer();
}

/// Nicht gesendet: ein Artikel ist ausverkauft, oder Artikel sind aus "Neu"
/// gefallen, die noch nicht gezeigt wurden.
class Blocked extends PlaceOutcome {
  const Blocked(this.soldOutNames, this.droppedNames);

  final List<String> soldOutNames;
  final List<String> droppedNames;
}

/// Ein Platz in Zweifel ist mit der Kassa geklärt ([HandheldDrafts.resolved]):
/// [placed] heißt, die Runde ist an der Kassa ("Neu" ist leer; [data] ist die
/// Antwort der Kassa mit `orderId`, `kind`, `number`); sonst ist "Neu" wieder
/// frei. [stale]: Die Kassa kennt den Auftrag nicht, und das "Bestellen" ist
/// älter als [draftsStaleDoubt]; ob die Runde in der Küche ist, weiß dann
/// nur die Kassa (sie kann den Auftrag beim Tagesabschluss gelöscht haben).
class DoubtResolved {
  const DoubtResolved(
    this.place, {
    required this.placed,
    this.data = const {},
    this.stale = false,
  });

  final String place;
  final bool placed;
  final Map<String, dynamic> data;
  final bool stale;
}

/// "Neu" je Platz am Handgerät: im Speicher und in handheld_drafts.
class HandheldDrafts {
  HandheldDrafts({
    required this._repo,
    required this._client,
    required this._uuid,
    this._askAgain = draftsAskAgain,
    this._clock = const SystemClock(),
    this._staleDoubt = draftsStaleDoubt,
  }) {
    _lastPhase = _client.state.value.phase;
    _client.state.addListener(_onClient);
  }

  final HandheldDraftRepository _repo;
  final HandheldClient _client;
  final Uuid _uuid;

  /// Nach `ask` ohne Antwort bei stehender Verbindung: so bald wieder.
  final Duration _askAgain;
  Timer? _askTimer;

  /// Die Uhr des Geräts (für das Alter eines Zweifels).
  final Clock _clock;

  /// Ab diesem Alter ist ein Zweifel alt ([DoubtResolved.stale]).
  final Duration _staleDoubt;

  final _drafts = ValueNotifier<Map<String, HandheldDraft>>(const {});
  late final _resolved = StreamController<DoubtResolved>.broadcast(
    onListen: _flushUnheard,
  );

  /// Geklärt, als noch niemand zuhörte (etwa nach einem Neustart, bevor die
  /// Wurzel zuhört): geht beim nächsten Abo einmal hinaus.
  final _unheard = <DoubtResolved>[];

  /// Gelesen, aber noch ohne Speisekarte (der Stand fehlt noch).
  List<StoredDraft>? _unbound;

  /// [load] ist gelungen. Vorher nimmt "Neu" nichts an: Ein neuer Bon
  /// überschriebe sonst eine gespeicherte Zeile samt gemerktem Auftrag.
  bool _loaded = false;
  Future<void>? _loading;

  /// Der gemerkte Auftrag je Platz in Zweifel.
  final _pending = <String, String>{};

  /// Wann "Bestellen" getippt wurde, je Platz in Zweifel (nach einem
  /// Neustart aus der Zeile in handheld_drafts).
  final _pendingSince = <String, DateTime>{};

  /// Plätze, deren Auftrag gerade unterwegs ist.
  final _inFlight = <String>{};

  /// Plätze, deren Runde an der Kassa ist, deren Zeile in handheld_drafts
  /// sich aber nicht löschen ließ (sie trägt noch den alten Auftrag).
  final _stale = <String>{};
  String? _stamp;
  LinkPhase? _lastPhase;
  Future<void> _writes = Future.value();
  Future<void> _resolving = Future.value();
  bool _disposed = false;

  ValueListenable<Map<String, HandheldDraft>> get drafts => _drafts;

  /// Je Platz in Zweifel, sobald [resolveDoubts] ihn geklärt hat (nur von
  /// dort; ein "Bestellen" mit Antwort meldet sich hier nicht).
  Stream<DoubtResolved> get resolved => _resolved.stream;

  /// Beim Start (vor `client.start`): liest alle, mit der Speisekarte des
  /// Stands, sobald er da ist.
  Future<void> load() async {
    final rows = await _repo.all();
    _unbound = rows;
    _loaded = true;
    final mirror = _client.state.value.mirror;
    if (mirror != null) _bind(mirror.catalog, mirror.menuStamp);
    // Steht die Verbindung schon, gleich klären.
    if (_client.state.value.phase == LinkPhase.online) {
      unawaited(resolveDoubts());
    }
  }

  /// Wie [load], aber ein Fehler wird gemeldet (FlutterError.reportError)
  /// statt geworfen. Bis es gelingt, wird nach jedem neuen Verbinden noch
  /// einmal geladen; gesendet wird dabei nichts.
  Future<void> tryLoad() {
    if (_loaded) return Future.value();
    return _loading ??= () async {
      try {
        await load();
      } on Object catch (e, s) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: e,
            stack: s,
            library: 'kassa',
            context: ErrorDescription('beim Laden von "Neu" am Handgerät'),
          ),
        );
      } finally {
        _loading = null;
      }
    }();
  }

  /// Tut nichts, solange der Platz in Zweifel ist, noch keine Speisekarte
  /// da ist oder "Neu" noch nicht geladen ist.
  Future<void> update(String place, Cart Function(Cart) change) async {
    if (!_loaded || _stamp == null || _inFlight.contains(place)) return;
    final d = _drafts.value[place];
    if (d != null && d.inDoubt) return;
    final next = change(d?.cart ?? const Cart.empty());
    _put(
      HandheldDraft(
        place: place,
        cart: next,
        droppedNames: d?.droppedNames ?? const [],
      ),
    );
    await _write(() => _store(place, _encode(next)));
  }

  /// "Bestellen": merkt den Auftrag (setPending), sendet ihn, und je nach
  /// Antwort: ok leert "Neu"; eine Ablehnung lässt "Neu" stehen und löscht
  /// den gemerkten Auftrag; keine Antwort lässt den Platz inDoubt. Auf ok
  /// folgt immer [Placed], auch wenn das Gerät "Neu" nicht löschen kann.
  Future<PlaceOutcome> place(String place, RemotePlace target) async {
    if (_inFlight.contains(place)) return const NoAnswer();
    final s = _client.state.value;
    final mirror = s.mirror;
    if (s.phase != LinkPhase.online || mirror == null) {
      return const NoAnswer();
    }
    if (_stamp != mirror.menuStamp) _bind(mirror.catalog, mirror.menuStamp);
    final d = _drafts.value[place];
    if (d == null || d.inDoubt) return const NoAnswer();
    final sold = <String>{
      for (final l in d.cart.lines)
        if (mirror.soldOut.contains(l.item.id)) l.item.name,
    }.toList();
    if (sold.isNotEmpty || d.droppedNames.isNotEmpty) {
      final dropped = d.droppedNames;
      if (dropped.isNotEmpty) _put(d._with(dropped: const []));
      return Blocked(sold, dropped);
    }
    if (d.cart.isEmpty) return const Refused(Refusal.nothingToOrder);

    // Die Nummer entsteht beim Tipp; gemerkt wird sie vor dem Senden.
    final commandId = _uuid.v4();
    final at = _clock.now();
    final cart = d.cart;
    _inFlight.add(place);
    var unanswered = false;
    try {
      await _write(() async {
        await _store(place, _encode(cart));
        await _repo.setPending(place, commandId: commandId);
      });
      _pending[place] = commandId;
      _pendingSince[place] = at;
      _put(d._with(inDoubt: true));
      final answer = await _client.send(
        commandId,
        PlaceRound(
          place: target,
          lines: [
            for (final l in cart.lines)
              RemoteLine(
                lineId: l.lineId,
                itemId: l.item.id,
                quantity: l.quantity,
                optionIds: [for (final o in l.options) o.id],
                course: l.course,
              ),
          ],
          menuStamp: mirror.menuStamp,
        ),
      );
      if (answer == null) {
        unanswered = true;
        return const NoAnswer();
      }
      if (answer.ok) {
        await _cleared(place);
        final data = answer.data;
        return Placed(
          data['orderId'] as String,
          OrderKind.fromWire(data['kind'] as String),
          data['number'] as int,
        );
      }
      await _freed(place);
      return Refused(answer.refusal!, answer.data);
    } finally {
      _inFlight.remove(place);
      // Keine Antwort: gleich auf derselben Verbindung nachfragen (die Kassa
      // bearbeitet das ask erst nach dem Auftrag).
      if (unanswered && _client.state.value.phase == LinkPhase.online) {
        unawaited(resolveDoubts());
      }
    }
  }

  /// Klärt jeden Platz, der inDoubt ist, mit client.ask: bekannt und ok
  /// leert "Neu", bekannt und abgelehnt oder unbekannt gibt "Neu" wieder
  /// frei. "Unbekannt" heißt nur bei einem jungen Zweifel "nicht
  /// ausgeführt": Die Kassa löscht Aufträge beim Tagesabschluss (Spec 5.6).
  /// Ist das "Bestellen" älter als [draftsStaleDoubt], meldet die Klärung
  /// [DoubtResolved.stale]. Sendet nie den Auftrag selbst noch einmal.
  Future<void> resolveDoubts() {
    final run = _resolving.then((_) => _resolve());
    _resolving = run.catchError((Object _) {});
    return run;
  }

  Future<void> _resolve() async {
    var again = false;
    for (final entry in [..._pending.entries]) {
      if (_disposed) return;
      final place = entry.key;
      if (_inFlight.contains(place) || _pending[place] != entry.value) continue;
      final result = await _client.ask(entry.value);
      if (_disposed) return;
      if (result == null) {
        // Keine Antwort: bei stehender Verbindung bald wieder, sonst nach
        // dem nächsten Verbinden.
        again = true;
        break;
      }
      if (_pending[place] != entry.value) continue;
      final answer = result.answer;
      if (result.known && answer == null) {
        // Bekannt, aber ohne Antwort: bleibt in Zweifel.
        again = true;
      } else if (result.known && answer!.ok) {
        await _cleared(place);
        _tell(DoubtResolved(place, placed: true, data: answer.data));
      } else {
        final since = _pendingSince[place];
        final age = since == null ? null : _clock.now().difference(since);
        // Alter unter 0: die Uhr des Telefons wurde zurückgestellt; wie alt
        // die Frage wirklich ist, weiß niemand. Sie gilt als alt (Spec 4b-2
        // 5.8 Punkt 5).
        final stale =
            !result.known &&
            age != null &&
            (age.isNegative || age > _staleDoubt);
        await _freed(place);
        _tell(DoubtResolved(place, placed: false, stale: stale));
      }
    }
    if (again &&
        !_disposed &&
        _client.state.value.phase == LinkPhase.online &&
        _askTimer == null) {
      _askTimer = Timer(_askAgain, () {
        _askTimer = null;
        if (!_disposed) unawaited(resolveDoubts());
      });
    }
  }

  /// Die Speisekarte hat sich geändert: jeden Entwurf neu binden;
  /// weggefallene Artikel mit Namen merken.
  void rebind(Catalog catalog) => _bind(catalog, menuStampOf(catalog));

  /// Hört auf, dem Client zuzuhören.
  void dispose() {
    _disposed = true;
    _askTimer?.cancel();
    _askTimer = null;
    _client.state.removeListener(_onClient);
    unawaited(_resolved.close());
  }

  void _tell(DoubtResolved r) {
    if (_disposed || _resolved.isClosed) return;
    if (!_resolved.hasListener) {
      _unheard.add(r);
      return;
    }
    _resolved.add(r);
  }

  void _flushUnheard() {
    if (_disposed || _resolved.isClosed || _unheard.isEmpty) return;
    final waiting = [..._unheard];
    _unheard.clear();
    for (final r in waiting) {
      _resolved.add(r);
    }
  }

  // --- intern ---

  void _onClient() {
    if (_disposed) return;
    final s = _client.state.value;
    final mirror = s.mirror;
    if (mirror != null && (_stamp != mirror.menuStamp || _unbound != null)) {
      _bind(mirror.catalog, mirror.menuStamp);
    }
    final was = _lastPhase;
    _lastPhase = s.phase;
    if (s.phase == LinkPhase.online && was != LinkPhase.online) {
      // Ist "Neu" noch nicht geladen, jetzt noch einmal (load klärt danach
      // selbst, was in Zweifel ist).
      unawaited(_loaded ? resolveDoubts() : tryLoad());
    }
  }

  void _bind(Catalog catalog, String stamp) {
    final next = <String, HandheldDraft>{};
    final changed = <String, Cart>{};
    final raw = _unbound;
    if (raw != null) {
      _unbound = null;
      for (final row in raw) {
        final json = _decode(row.cartJson);
        final cart = Cart.fromJson(json, catalog);
        final names = json['names'];
        final kept = {for (final l in cart.lines) l.lineId};
        final dropped = <String>[
          for (final l in (json['lines'] as List? ?? const []))
            if (l is Map && l['lineId'] is String && !kept.contains(l['lineId']))
              _nameOf(names, l['itemId']),
        ];
        if (row.pendingCommandId != null) {
          _pending[row.place] = row.pendingCommandId!;
          final since = row.pendingSince;
          if (since != null) _pendingSince[row.place] = since;
        }
        next[row.place] = HandheldDraft(
          place: row.place,
          cart: cart,
          inDoubt: row.pendingCommandId != null,
          droppedNames: dropped,
        );
        if (dropped.isNotEmpty) changed[row.place] = cart;
      }
    }
    for (final d in _drafts.value.values) {
      if (next.containsKey(d.place)) continue;
      final cart = d.cart.rebind(catalog);
      final kept = {for (final l in cart.lines) l.lineId};
      final dropped = [
        for (final l in d.cart.lines)
          if (!kept.contains(l.lineId)) l.item.name,
      ];
      next[d.place] = d._with(
        cart: cart,
        dropped: dropped.isEmpty
            ? null
            : {...d.droppedNames, ...dropped}.toList(),
      );
      if (_encode(cart) != _encode(d.cart)) changed[d.place] = cart;
    }
    _stamp = stamp;
    _drafts.value = Map.unmodifiable(next);
    for (final e in changed.entries) {
      unawaited(
        _write(
          () => _store(e.key, _encode(e.value)),
        ).catchError((Object _) {}),
      );
    }
  }

  static String _nameOf(Object? names, Object? itemId) {
    if (names is Map && names[itemId] is String) return names[itemId] as String;
    return itemId is String ? itemId : '?';
  }

  /// Der Auftrag ist an der Kassa: "Neu" ist leer.
  Future<void> _cleared(String place) async {
    _pending.remove(place);
    _pendingSince.remove(place);
    _remove(place);
    await _write(() async {
      try {
        await _repo.delete(place);
      } on Object {
        // Die Runde ist an der Kassa, auch wenn das Gerät die Zeile nicht
        // löschen kann. Sie bleibt mit dem alten Auftrag stehen: nach einem
        // Neustart ist der Platz in Zweifel, `ask` antwortet ok, und die
        // Zeile wird gelöscht; gesendet wird nichts. Bis dahin ersetzt jedes
        // Schreiben an diesem Platz die Zeile ganz (siehe [_store]).
        _stale.add(place);
      }
    });
  }

  /// Schreibt "Neu" an [place]. Steht dort noch die Zeile einer Runde, die
  /// schon an der Kassa ist ([_stale]), wird sie in einem Schritt durch eine
  /// Zeile ohne Auftrag ersetzt: sonst hinge der neue Bon am alten Auftrag
  /// und würde nach einem Neustart als "bestellt" gelöscht.
  Future<void> _store(String place, String cartJson) async {
    if (!_stale.contains(place)) {
      return _repo.save(place, cartJson: cartJson);
    }
    await _repo.replace(place, cartJson: cartJson);
    _stale.remove(place);
  }

  /// Der Auftrag ist nicht ausgeführt: "Neu" ist wieder frei.
  Future<void> _freed(String place) async {
    _pending.remove(place);
    _pendingSince.remove(place);
    final d = _drafts.value[place];
    if (d != null) _put(d._with(inDoubt: false));
    await _write(() async {
      await _repo.clearPending(place);
      // Ein leerer Bon ohne Auftrag braucht keine Zeile.
      if (d != null && d.cart.isEmpty) await _repo.delete(place);
    });
  }

  void _put(HandheldDraft d) {
    final next = {..._drafts.value};
    if (d.cart.isEmpty && !d.inDoubt && d.droppedNames.isEmpty) {
      next.remove(d.place);
    } else {
      next[d.place] = d;
    }
    _drafts.value = Map.unmodifiable(next);
  }

  void _remove(String place) {
    if (!_drafts.value.containsKey(place)) return;
    _drafts.value = Map.unmodifiable({..._drafts.value}..remove(place));
  }

  /// Schreibt in der Reihenfolge der Aufrufe.
  Future<void> _write(Future<void> Function() job) {
    final run = _writes.then((_) => job());
    _writes = run.catchError((Object _) {});
    return run;
  }

  /// Der Bon als JSON, dazu die Namen der Artikel (damit ein Artikel, der
  /// später wegfällt, mit Namen genannt werden kann).
  static String _encode(Cart cart) => jsonEncode({
    ...cart.toJson(),
    'names': {for (final l in cart.lines) l.item.id: l.item.name},
  });

  static Map<String, dynamic> _decode(String json) {
    try {
      final v = jsonDecode(json);
      return v is Map<String, dynamic> ? v : const {};
    } on FormatException {
      return const {};
    }
  }
}
