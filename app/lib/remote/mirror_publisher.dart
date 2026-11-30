// Stufe 4b-1: die Kassa liest den Stand für die Handgeräte aus ihrer
// Datenbank und meldet jede Änderung (Spec 5.1, 5.5 "Eine Wahrheit",
// "Speisekarte ändert sich").
//
// Der Publisher hält keine eigene Wahrheit: Nach jeder Änderung in der
// Datenbank liest er die betroffenen Abschnitte neu und meldet nur, was
// [diffMirror] findet. Hört niemand zu, geht eine Änderung verloren, statt
// sich anzusammeln. Wer keine Lücke haben darf (ein Handgerät), nimmt
// [MirrorPublisher.open]: Stand und eigener Strom ab genau diesem Stand.

import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, visibleForTesting;

import '../core/clock.dart';
import '../data/catalog_repository.dart';
import '../data/kitchen_slip_repository.dart';
import '../data/order_repository.dart';
import '../data/settings_repository.dart';
import '../data/sold_out_repository.dart';
import '../data/staff_repository.dart';
import '../data/translation_repository.dart';
import '../domain/catalog.dart';
import '../domain/menu_dictionary.dart';
import '../domain/order.dart';
import '../domain/staff.dart';
import 'mirror.dart';
import 'mirror_wire.dart';

/// Die Abschnitte, die eine Änderung in der Datenbank betreffen kann.
enum _Part { menu, dictionary, staff, config, soldOut, orders, slips }

class MirrorPublisher {
  MirrorPublisher({
    required this._catalog,
    required this._translations,
    required this._staff,
    required this._settings,
    required this._soldOut,
    required this._orders,
    required this._slips,
    required this._clock,
    this.settle = const Duration(milliseconds: 50),
    this._printing,
  });

  final CatalogRepository _catalog;
  final TranslationRepository _translations;
  final StaffRepository _staff;
  final SettingsRepository _settings;
  final SoldOutRepository _soldOut;
  final OrderRepository _orders;
  final KitchenSlipRepository _slips;
  final Clock _clock;

  /// Die Kennungen der Küchenbons, die gerade drucken (an der Kassa der
  /// Inhalt von `printingSlipsProvider`); ohne: keiner.
  final ValueListenable<Set<String>>? _printing;

  /// Änderungen, zwischen denen weniger als [settle] liegt, sind eine. Kommt
  /// ohne Pause eine nach der anderen, meldet er spätestens nach dem
  /// Vierfachen.
  final Duration settle;

  late final StreamController<MirrorChange> _changes =
      StreamController.broadcast(onListen: _start);
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _dirty = <_Part>{};
  Future<RegisterMirror>? _first;
  RegisterMirror? _held;
  Timer? _timer;
  final _sinceDirty = Stopwatch();
  Future<void>? _running;
  bool _closed = false;
  final _feeds = <StreamController<MirrorChange>>[];

  /// Der Stand von jetzt (frisch gelesen beim ersten Aufruf, danach der
  /// gehaltene).
  Future<RegisterMirror> current() async {
    if (_closed) throw StateError('MirrorPublisher ist geschlossen.');
    _start();
    await _first;
    return _held!;
  }

  /// Jede Änderung, die nach dem Abonnieren gemeldet wird. Änderungen, die
  /// innerhalb von [settle] kommen, sind eine. Was zwischen [current] und dem
  /// Abonnieren gemeldet wird, fehlt hier: wer keine Lücke haben darf, nimmt
  /// [open].
  Stream<MirrorChange> get changes => _changes.stream;

  /// Der Stand von jetzt und ein eigener Strom (ein Abnehmer) mit jeder
  /// Änderung danach, ohne Lücke und ohne Doppel: die erste hat
  /// `seq == mirror.seq + 1`. Bis zum `listen` sammelt der Strom; wird er
  /// abbestellt, hält der Publisher nichts mehr für ihn. [close] beendet ihn.
  Future<({RegisterMirror mirror, Stream<MirrorChange> changes})> open() async {
    await current();
    if (_closed) throw StateError('MirrorPublisher ist geschlossen.');
    // Ab hier ohne await: Stand und Strom gehören zum selben Augenblick.
    late final StreamController<MirrorChange> feed;
    feed = StreamController<MirrorChange>(
      onCancel: () => _feeds.remove(feed),
    );
    _feeds.add(feed);
    return (mirror: _held!, changes: feed.stream);
  }

  /// Wie viele Ströme aus [open] der Publisher gerade beliefert.
  @visibleForTesting
  int get openFeeds => _feeds.length;

  /// Beendet alle Abos und Timer; danach kommt nichts mehr.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    _printing?.removeListener(_onPrinting);
    final subs = [..._subscriptions];
    _subscriptions.clear();
    for (final s in subs) {
      await s.cancel();
    }
    // Ein Lesen, das noch läuft, endet ohne Meldung.
    try {
      await _first;
      await _running;
    } on Object {
      // Nach close zählt kein Fehler mehr.
    }
    final feeds = [..._feeds];
    _feeds.clear();
    for (final f in feeds) {
      unawaited(f.close());
    }
    await _changes.close();
  }

  void _onPrinting() => _mark(_Part.slips);

  /// Liest den ersten Stand und hört ab dann auf die Datenbank. Die Abos
  /// kommen vor dem Lesen: so geht keine Änderung dazwischen verloren (die
  /// erste Meldung der Abos liest einmal neu und findet nichts). Für die
  /// Speisekarte nur ein Zeichen ohne Lesen: sie ist groß.
  void _start() {
    if (_first != null || _closed) return;
    void on(Stream<Object?> s, _Part part) =>
        _subscriptions.add(s.listen((_) => _mark(part)));
    on(_catalog.changes(), _Part.menu);
    on(_translations.watch(), _Part.dictionary);
    on(_staff.watchAll(), _Part.staff);
    on(_settings.watch(), _Part.config);
    on(_soldOut.watch(), _Part.soldOut);
    on(_orders.watchOpen(), _Part.orders);
    on(_slips.watchAllMissing(), _Part.slips);
    _printing?.addListener(_onPrinting);
    _first = _read(_Part.values.toSet(), null).then((m) => _held = m);
  }

  void _mark(_Part part) {
    if (_closed) return;
    _dirty.add(part);
    if (!_sinceDirty.isRunning) {
      _sinceDirty
        ..reset()
        ..start();
    }
    _schedule();
  }

  /// Wartet [settle] nach der letzten Änderung, höchstens das Vierfache nach
  /// der ersten noch nicht gemeldeten.
  void _schedule() {
    _timer?.cancel();
    final left = settle * 4 - _sinceDirty.elapsed;
    final wait = left < settle ? left : settle;
    _timer = Timer(wait.isNegative ? Duration.zero : wait, _tick);
  }

  void _tick() {
    if (_closed || _running != null) return; // Danach geht es weiter.
    _running = _flush().whenComplete(() {
      _running = null;
      if (!_closed && _dirty.isNotEmpty) _schedule();
    });
  }

  Future<void> _flush() async {
    await _first;
    if (_closed || _dirty.isEmpty) return;
    final parts = {..._dirty};
    _dirty.clear();
    _sinceDirty
      ..stop()
      ..reset();
    final held = _held!;
    try {
      final next = await _read(parts, held);
      if (_closed) return;
      final change = diffMirror(held, next);
      if (change != null) {
        _held = next;
        _changes.add(change);
        for (final f in [..._feeds]) {
          f.add(change);
        }
      }
    } on Object catch (e, st) {
      if (_closed) return;
      // Beim nächsten Mal liest er dieselben Abschnitte noch einmal.
      _dirty.addAll(parts);
      _changes.addError(e, st);
      for (final f in [..._feeds]) {
        f.addError(e, st);
      }
    }
  }

  /// Liest [parts] aus der Datenbank; die übrigen Abschnitte kommen aus
  /// [base]. Nummer: eins nach [base], ohne [base] 1.
  Future<RegisterMirror> _read(Set<_Part> parts, RegisterMirror? base) async {
    final Catalog catalog;
    final String stamp;
    if (base == null || parts.contains(_Part.menu)) {
      final read =
          await _catalog.current() ??
          const Catalog(
            business: BusinessInfo(name: ''),
            categories: [],
            items: [],
            templates: [],
          );
      // Nur, was zum Handgerät geht: ohne Fotos, Adresse und UID.
      catalog = catalogFromWire(catalogToWire(read));
      // Derselbe Weg wie der CommandRunner: der Stempel der gelesenen Karte.
      stamp = menuStampOf(read);
    } else {
      catalog = base.catalog;
      stamp = base.menuStamp;
    }
    MenuDictionary dictionary = base?.dictionary ?? MenuDictionary.empty;
    if (base == null || parts.contains(_Part.dictionary)) {
      dictionary = await _translations.current();
    }
    List<Staff> staff = base?.staff ?? const [];
    if (base == null || parts.contains(_Part.staff)) {
      staff = List.unmodifiable(await _staff.all());
    }
    MirrorConfig config = base?.config ?? const MirrorConfig();
    if (base == null || parts.contains(_Part.config)) {
      final s = await _settings.current();
      config = MirrorConfig(
        tableCount: s.tableCount,
        rooms: s.rooms,
        coursesEnabled: s.coursesEnabled,
        tableAccess: s.tableAccess,
        logoutAfterOrder: s.logoutAfterOrder,
        orderCancelChefOnly: s.orderCancelChefOnly,
      );
    }
    Set<String> soldOut = base?.soldOut ?? const {};
    if (base == null || parts.contains(_Part.soldOut)) {
      soldOut = Set.unmodifiable(await _soldOut.watch().first);
    }
    List<Order> orders = base?.orders ?? const [];
    if (base == null || parts.contains(_Part.orders)) {
      orders = List.unmodifiable(await _orders.openForHandhelds());
    }
    List<MissingSlip> slips = base?.missingSlips ?? const [];
    if (base == null || parts.contains(_Part.slips)) {
      // "Küchenbon fehlt" wie an der Kassa: gescheitert, oder wartend und
      // druckt gerade nicht (nach einem Neustart druckt nichts von selbst).
      final rows = await _slips.watchAllMissing().first;
      final printing = _printing?.value ?? const <String>{};
      slips = List.unmodifiable([
        for (final s in rows)
          if (s.state == KitchenSlipState.failed ||
              (s.state == KitchenSlipState.pending &&
                  !printing.contains(s.id)))
            MissingSlip(slipId: s.id, orderId: s.orderId, station: s.station),
      ]);
    }
    final now = _clock.now().toUtc();
    return RegisterMirror(
      seq: (base?.seq ?? 0) + 1,
      at: DateTime.fromMillisecondsSinceEpoch(
        now.millisecondsSinceEpoch,
        isUtc: true,
      ),
      catalog: catalog,
      menuStamp: stamp,
      dictionary: dictionary,
      staff: staff,
      config: config,
      soldOut: soldOut,
      orders: orders,
      missingSlips: slips,
    );
  }
}
