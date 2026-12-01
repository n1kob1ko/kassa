// Stufe 4b-1: die Zentrale an der Kassa für ihre Handgeräte (Spec 5.2,
// 5.5, 5.6). Sie nimmt Verbindungen an, koppelt neue Geräte, prüft die PIN,
// schickt Stand und Änderungen, führt Aufträge über den [CommandRunner] aus
// und hält die Liste, welche Geräte verbunden sind. Sie druckt nichts selbst.
//
// Nachrichten (JSON, jede mit "v":1 und "t"):
//   H an K: ping, login {pin}, resume {token}, logout, cmd {id, c}, ask {id}
//   K an H: pong, state {mirror} oder in Teilen state {part, parts, text}
//           (ein Stand über [statePartBytes]), change {change},
//           loginResult {ok, staff, token | reason, retrySeconds},
//           resumeResult {ok, staff}, sessionEnded, answer {id, a},
//           askResult {id, known, a}, notice {k, orderId}, removed
//
// PIN und token kommen nie in eine Ausgabe, in die Datenbank oder in
// [HubPresence].

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;

import '../core/clock.dart';
import '../data/handheld_repository.dart';
import '../data/staff_repository.dart';
import '../domain/staff.dart';
import 'command.dart';
import 'command_runner.dart';
import 'frame_channel.dart';
import 'handheld_keys.dart';
import 'mirror.dart';
import 'mirror_publisher.dart';
import 'pairing_code.dart';
import 'secure_link.dart';

/// Kommt so lange keine Nachricht, schließt die Zentrale die Verbindung.
const hubSilenceLimit = Duration(seconds: 6);

/// So oft schaut die Zentrale nach der Zeit (Stille, Fristen). Sie läuft
/// nur, solange es eine Verbindung oder eine Frist gibt.
const _tickEvery = Duration(milliseconds: 250);

/// Mehr offene (noch nicht fertig bearbeitete) Nachrichten einer
/// Verbindung beenden sie.
const maxOpenMessages = 32;

/// Länge des token in Bytes.
const _tokenBytes = 16;

/// Längste Nummer eines Auftrags.
const _maxCommandId = 128;

/// Größte Nachricht `state` in Bytes Klartext. Ein größerer Stand geht in
/// Teilen; zwischen zwei Teilen ist der Ereignislauf der Kassa frei (die
/// Verschlüsselung eines Teils hält ihn im Test mit der langsamen
/// Verschlüsselung nur kurz an, siehe test/remote/large_menu_test.dart).
const statePartBytes = 16 * 1024;

/// So viele UTF-16-Einheiten des JSON je Teil: jede wird beim Einbetten in
/// einen JSON-Text zu höchstens 3 Bytes (ASCII mit Escape 2, sonst 3, ein
/// Paar zusammen 4), dazu der Umschlag.
const _statePartUnits = 5000;

/// `{"v":1,"t":"state","mirror":` und `}`, aufgerundet.
const _stateEnvelope = 64;

bool _isLead(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

/// Eine Zeile der Liste der Handgeräte.
class HubPresence {
  const HubPresence({
    required this.handheldId,
    required this.number,
    required this.connected,
    this.lastSeenAt,
    this.staffName,
  });

  final String handheldId;
  final int number;
  final bool connected;
  final DateTime? lastSeenAt;

  /// Wer am Gerät angemeldet ist, solange es verbunden ist.
  final String? staffName;

  @override
  bool operator ==(Object other) =>
      other is HubPresence &&
      other.handheldId == handheldId &&
      other.number == number &&
      other.connected == connected &&
      other.lastSeenAt == lastSeenAt &&
      other.staffName == staffName;

  @override
  int get hashCode =>
      Object.hash(handheldId, number, connected, lastSeenAt, staffName);

  @override
  String toString() =>
      'HubPresence($number, ${connected ? 'verbunden' : 'getrennt'}, '
      '$lastSeenAt, $staffName)';
}

/// Eine Anmeldung an einem Gerät; gilt im Speicher, bis `logout`, Entfernen
/// oder Neustart der Kassa.
class _Session {
  _Session(this.token, this.staffId);

  final Uint8List token;
  final String staffId;
}

/// Falsche PINs eines Geräts (nur im Speicher).
class _PinState {
  int fails = 0;
  DateTime? pausedUntil;

  /// Wann die Pause begann, nach der Zeit, die nicht springt.
  Duration? pausedAt;
}

/// Ohne eingereichte Zeit: die Zeit seit dem Bau nach [clock] (verhält
/// sich bei einer gestellten Uhr wie 1.17.0). Die Kassa selbst reicht über
/// `hubElapsedProvider` eine Zeit ein, die nicht springt.
Duration Function() _sinceBuilt(Clock clock) {
  final start = clock.now();
  return () => clock.now().difference(start);
}

class HandheldHub {
  HandheldHub({
    required this._handhelds,
    required this._keys,
    required this._staff,
    required this._runner,
    required this._publisher,
    required this._businessName,
    required this._clock,
    required this._appVersion,
    Random? random,
    Duration Function()? elapsed,
  }) : _random = random ?? Random.secure(),
       _elapsed = elapsed ?? _sinceBuilt(_clock) {
    _greetings = GreetingMemory(elapsed: _elapsed);
    _ready = _start();
  }

  final HandheldRepository _handhelds;
  final HandheldKeys _keys;
  final StaffRepository _staff;
  final CommandRunner _runner;
  final MirrorPublisher _publisher;
  final Future<String> Function() _businessName;
  final Clock _clock;
  final String _appVersion;
  final Random _random;

  /// Die Zeit, die nicht springt (Stille, Frist wartender Verbindungen,
  /// PIN-Pause, gesehene Begrüßungen). Die Kassa reicht eine [Stopwatch]
  /// ein (`hubElapsedProvider`); ohne: die Zeit seit dem Bau nach der Uhr.
  final Duration Function() _elapsed;

  /// Die Begrüßungen der letzten [greetingMemoryWindow].
  late final GreetingMemory _greetings;

  late final Future<void> _ready;
  bool _closed = false;
  StreamSubscription<List<Handheld>>? _rowsSub;
  List<Handheld> _rows = const [];
  final _presence = ValueNotifier<List<HubPresence>>(const []);

  /// Verbindungen in der Begrüßung.
  final _greeting = <FrameChannel>{};

  /// Begrüßte Verbindungen.
  final _conns = <_Connection>{};

  /// Je Gerät die Verbindung, die gilt.
  final _active = <String, _Connection>{};
  final _sessions = <String, _Session>{};
  final _pins = <String, _PinState>{};
  final _pairings = <String, Completer<void>>{};
  final _lastSeen = <String, DateTime>{};

  /// Wann wieder aufgeräumt wird (nach dem Entfernen eines Geräts).
  final _purgeAt = <DateTime>[];
  Timer? _ticker;

  Future<void> _start() async {
    try {
      await _purge();
    } on Object {
      // Beim nächsten Koppeln oder Entfernen wieder.
    }
    if (_closed) return;
    _rowsSub = _handhelds.watchPaired().listen((rows) {
      _rows = rows;
      _refresh();
    }, onError: (Object _) {});
  }

  /// Eine neue Verbindung (vom Lauscher oder aus einem Test). Kehrt zurück,
  /// wenn sie zu Ende ist. [onLive] kommt einmal, sobald sie gilt (erste
  /// gültige Nachricht nach der Begrüßung).
  Future<void> attach(FrameChannel channel, {void Function()? onLive}) async {
    if (_closed) {
      await channel.close();
      return;
    }
    _greeting.add(channel);
    ({SecureLink link, String deviceId})? accepted;
    try {
      await _ready;
      if (_closed) {
        await channel.close();
        return;
      }
      accepted = await acceptLink(
        channel,
        lookup: _lookup,
        bind: (id, install) => _handhelds.bind(id, installId: install),
        appVersion: _appVersion,
        info: _info,
        seen: _greetings,
      );
    } on Object {
      await channel.close();
      return;
    } finally {
      _greeting.remove(channel);
    }
    if (accepted == null) return;
    if (_closed) {
      await accepted.link.close();
      return;
    }
    final conn = _Connection(this, accepted.link, accepted.deviceId, onLive);
    // Je Gerät höchstens eine Verbindung, die noch nicht gilt: eine neue
    // Begrüßung schließt die alte wartende (eine geltende bleibt).
    for (final other in [..._conns]) {
      if (other.deviceId == conn.deviceId && !other.live) other.end();
    }
    _conns.add(conn);
    _wake();
    await conn.run();
  }

  /// Je gekoppeltem, nicht entferntem Gerät eine Zeile, nach Nummer.
  ValueListenable<List<HubPresence>> get presence => _presence;

  /// Legt Zeile und Schlüssel für ein neues Gerät an (gilt [pairingValid])
  /// und gibt den Code für den QR.
  Future<PairingCode> startPairing({
    required List<String> addresses,
    required int port,
  }) async {
    await _ready;
    if (_closed) throw StateError('Die Zentrale ist geschlossen.');
    try {
      await _purge();
    } on Object {
      // Beim nächsten Mal wieder.
    }
    final id = _hex(_bytes(16));
    final key = _bytes(32);
    await _keys.put(id, key);
    final Handheld row;
    try {
      row = await _handhelds.createPending(
        id: id,
        expiresAt: _clock.now().add(pairingValid),
      );
    } on Object {
      await _keys.delete(id);
      rethrow;
    }
    final name = await _businessName();
    _pairings[id] = Completer<void>();
    return PairingCode(
      addresses: List.unmodifiable(addresses),
      port: port,
      deviceId: id,
      key: key,
      number: row.number,
      businessName: name,
      appVersion: _appVersion,
    );
  }

  /// Meldet einmal, sobald das Gerät von [code] zum ersten Mal verbunden ist.
  Future<void> paired(PairingCode code) async {
    var c = _pairings[code.deviceId];
    if (c == null) {
      c = _pairings[code.deviceId] = Completer<void>();
      // Aus einer früheren Sitzung der Kassa schon gekoppelt.
      final row = await _handhelds.find(code.deviceId);
      if (row != null && row.isPaired && !c.isCompleted) c.complete();
    }
    return c.future;
  }

  /// Sendet `removed`, schließt, sperrt.
  Future<void> remove(String handheldId) async {
    await _handhelds.remove(handheldId);
    _sessions.remove(handheldId);
    for (final conn in [..._conns]) {
      if (conn.deviceId != handheldId) continue;
      conn.link.send({'t': 'removed'});
      conn.end();
    }
    _refresh();
    // Nach der Frist ist die Zeile weg und mit ihr der Schlüssel.
    _purgeAt.add(
      _clock.now().add(
        HandheldRepository.removeGrace + const Duration(seconds: 1),
      ),
    );
    _wake();
    try {
      await _purge();
    } on Object {
      // Der Zeitgeber versucht es wieder.
    }
  }

  Future<void> restore(String handheldId) => _handhelds.restore(handheldId);

  /// Sagt dem Handgerät, dass die Zwischenrechnung nicht gedruckt wurde
  /// (wenn es verbunden ist).
  void interimFailed(String handheldId, String orderId) => _active[handheldId]
      ?.link
      .send({'t': 'notice', 'k': 'interimFailed', 'orderId': orderId});

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _ticker?.cancel();
    _ticker = null;
    _purgeAt.clear();
    for (final conn in [..._conns]) {
      conn.end();
    }
    for (final channel in [..._greeting]) {
      unawaited(channel.close());
    }
    try {
      await _ready;
    } on Object {
      // Nach close zählt kein Fehler mehr.
    }
    await _rowsSub?.cancel();
  }

  // --- Begrüßung ---

  Future<Uint8List?> _lookup(String deviceId) async {
    final row = await _handhelds.find(deviceId);
    if (row == null || row.removedAt != null) return null;
    final expires = row.expiresAt;
    if (!row.isPaired &&
        expires != null &&
        !_clock.now().isBefore(expires)) {
      return null;
    }
    return _keys.keyOf(deviceId);
  }

  Future<({int number, String name})> _info(String deviceId) async {
    final row = await _handhelds.find(deviceId);
    return (number: row?.number ?? 0, name: await _businessName());
  }

  // --- Verbindungen ---

  /// [conn] hat die erste gültige Nachricht geschickt: sie gilt ab jetzt
  /// für ihr Gerät; eine ältere desselben Geräts ist ersetzt.
  void _activate(_Connection conn) {
    final id = conn.deviceId;
    final old = _active[id];
    _active[id] = conn;
    if (old != null && !identical(old, conn)) old.end();
    conn.onLive?.call();
    unawaited(_handhelds.touch(id).catchError((Object _) {}));
    _refresh();
    final pairing = _pairings[id];
    if (pairing != null && !pairing.isCompleted) {
      pairing.complete();
      unawaited(_purge().catchError((Object _) {}));
    }
  }

  void _onEnded(_Connection conn) {
    _conns.remove(conn);
    final id = conn.deviceId;
    if (!identical(_active[id], conn)) return;
    _active.remove(id);
    if (!_closed) {
      unawaited(_handhelds.touch(id).catchError((Object _) {}));
      _refresh();
    }
  }

  /// Startet den Blick auf die Uhr, wenn es etwas zu prüfen gibt.
  void _wake() {
    if (_closed || _ticker != null) return;
    if (_conns.isEmpty && _purgeAt.isEmpty) return;
    _ticker = Timer.periodic(_tickEvery, (_) => _tick());
  }

  /// Schließt stille Verbindungen (auch wartende, die noch nicht gelten)
  /// nach der Zeit, die nicht springt; räumt nach Fristen der Datenbank auf
  /// (nach der Uhr der Kassa).
  void _tick() {
    final elapsed = _elapsed();
    for (final conn in [..._conns]) {
      if (elapsed - conn.heardAt >= hubSilenceLimit) conn.end();
    }
    final now = _clock.now();
    final due = _purgeAt.where((at) => !now.isBefore(at)).toList();
    if (due.isNotEmpty) {
      _purgeAt.removeWhere(due.contains);
      unawaited(_purge().catchError((Object _) {}));
    }
    if (_conns.isEmpty && _purgeAt.isEmpty) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _refresh() {
    if (_closed) return;
    _presence.value = List.unmodifiable([
      for (final r in _rows)
        HubPresence(
          handheldId: r.id,
          number: r.number,
          connected: _active.containsKey(r.id),
          lastSeenAt: _lastSeen[r.id] ?? r.lastSeenAt,
          staffName: _active[r.id]?.staff?.name,
        ),
    ]);
  }

  /// Löscht abgelaufene und lange entfernte Zeilen und ihre Schlüssel.
  Future<void> _purge() async {
    final gone = await _handhelds.purge();
    for (final id in gone) {
      _sessions.remove(id);
      _pins.remove(id);
      _lastSeen.remove(id);
      _pairings.remove(id);
      await _keys.delete(id);
    }
  }

  Uint8List _bytes(int n) =>
      Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));
}

/// Eine begrüßte Verbindung. Nachrichten außer `ping` laufen eine nach der
/// anderen.
class _Connection {
  _Connection(this.hub, this.link, this.deviceId, this.onLive)
    : lastHeard = hub._clock.now(),
      heardAt = hub._elapsed();

  final void Function()? onLive;

  final HandheldHub hub;
  final SecureLink link;
  final String deviceId;

  /// Wer auf dieser Verbindung angemeldet ist.
  Staff? staff;

  /// Gilt: die erste gültige Nachricht ist da.
  bool live = false;

  /// Nachrichten in der Reihe, noch nicht fertig bearbeitet.
  int _open = 0;
  bool _ended = false;

  /// Wann zuletzt etwas kam (Uhr der Kassa, für die Anzeige); ab der
  /// Begrüßung.
  DateTime lastHeard;

  /// Dasselbe nach der Zeit, die nicht springt (für die Stille).
  Duration heardAt;
  StreamSubscription<Map<String, dynamic>>? _messages;
  StreamSubscription<MirrorChange>? _feed;
  Future<void> _queue = Future.value();
  final _done = Completer<void>();

  /// Liest Nachrichten bis zum Ende. Stand und Strom erst, wenn die
  /// Verbindung gilt ([_openMirror]).
  Future<void> run() {
    _messages = link.messages.listen(_onMessage, onDone: end);
    return _done.future;
  }

  /// Der Stand, dann jede Änderung danach. Nur für eine geltende
  /// Verbindung, als Erstes in ihrer Reihe.
  Future<void> _openMirror() async {
    final row = await hub._handhelds.find(deviceId);
    if (_ended) return;
    if (row == null || row.removedAt != null) {
      end();
      return;
    }
    final opened = await hub._publisher.open();
    if (_ended) {
      // Den eigenen Strom abbestellen, sonst sammelt der Publisher.
      await opened.changes.listen(null).cancel();
      return;
    }
    // Der Stand, dann jede Änderung danach: der Strom sammelt, bis er nach
    // dem letzten Teil abonniert wird.
    if (!await _sendState(opened.mirror)) {
      await opened.changes.listen(null).cancel();
      return;
    }
    _feed = opened.changes.listen(_sendChange, onError: (Object _) {});
  }

  /// Schickt den Stand: passt er in [statePartBytes], als eine Nachricht
  /// `state {mirror}` wie bisher; sonst in Teilen `state {part, parts,
  /// text}` (part 0 bis parts - 1, der Reihe nach; text ist ein Stück des
  /// JSON von mirror), zwischen zwei Teilen ist der Ereignislauf frei.
  /// false: die Verbindung endete dabei.
  Future<bool> _sendState(RegisterMirror mirror) async {
    final json = mirror.toJson();
    final text = jsonEncode(json);
    if (utf8.encode(text).length + _stateEnvelope <= statePartBytes) {
      link.send({'t': 'state', 'mirror': json});
      return true;
    }
    final parts = <String>[];
    for (var start = 0; start < text.length;) {
      var end = min(start + _statePartUnits, text.length);
      // Ein Zeichen aus zwei Einheiten bleibt beisammen.
      if (end < text.length && _isLead(text.codeUnitAt(end - 1))) end--;
      parts.add(text.substring(start, end));
      start = end;
    }
    for (var i = 0; i < parts.length; i++) {
      // Vor jedem Teil (auch dem ersten, nach dem Lesen als Text) ist der
      // Ereignislauf frei.
      await Future<void>.delayed(Duration.zero);
      if (_ended) return false;
      link.send({
        't': 'state',
        'part': i,
        'parts': parts.length,
        'text': parts[i],
      });
    }
    return !_ended;
  }

  /// Ein Fehler beim Senden einer Änderung (etwa größer als
  /// [maxFrameBytes]) beendet die Verbindung: das Gerät verbindet neu und
  /// bekommt den Stand, wenn nötig in Teilen.
  void _sendChange(MirrorChange c) {
    if (_ended) return;
    try {
      link.send({'t': 'change', 'change': c.toJson()});
    } on Object {
      end();
    }
  }

  /// Zu Ende oder ersetzt: nichts mehr lesen, nichts mehr ausführen.
  bool get _dead => _ended;

  void _onMessage(Map<String, dynamic> m) {
    if (_ended) return;
    lastHeard = hub._clock.now();
    heardAt = hub._elapsed();
    if (!_valid(m)) {
      end();
      return;
    }
    hub._lastSeen[deviceId] = lastHeard;
    if (!live) {
      live = true;
      hub._activate(this);
      _enqueue(_openMirror);
    }
    if (m['t'] == 'ping') {
      link.send({'t': 'pong'});
      return;
    }
    if (_open >= maxOpenMessages) {
      end();
      return;
    }
    _open++;
    _enqueue(() async {
      try {
        await _handle(m);
      } finally {
        _open--;
      }
    });
  }

  void _enqueue(Future<void> Function() job) {
    _queue = _queue.then((_) => job()).catchError((Object _) => end());
  }

  /// Die Form der Nachricht; ein Auftrag `c` wird erst beim Ausführen
  /// gelesen.
  static bool _valid(Map<String, dynamic> m) {
    bool id(Object? v) => v is String && v.isNotEmpty && v.length <= _maxCommandId;
    return switch (m['t']) {
      'ping' || 'logout' => true,
      'login' => m['pin'] is String,
      'resume' => m['token'] is String,
      'cmd' => id(m['id']) && m['c'] is Map<String, dynamic>,
      'ask' => id(m['id']),
      _ => false,
    };
  }

  Future<void> _handle(Map<String, dynamic> m) async {
    if (_dead) return;
    switch (m['t']) {
      case 'login':
        await _login(m['pin'] as String);
      case 'resume':
        await _resume(m['token'] as String);
      case 'logout':
        hub._sessions.remove(deviceId);
        staff = null;
        hub._refresh();
      case 'cmd':
        await _command(m['id'] as String, m['c'] as Map<String, dynamic>);
      case 'ask':
        final id = m['id'] as String;
        final answer = await hub._runner.known(id);
        if (_dead) return;
        link.send({
          't': 'askResult',
          'id': id,
          'known': answer != null,
          if (answer != null) 'a': answer.toJson(),
        });
    }
  }

  Future<void> _login(String pin) async {
    final pins = hub._pins.putIfAbsent(deviceId, _PinState.new);
    final paused = _pausedFor(pins);
    if (paused != null) {
      link.send(_paused(paused));
      return;
    }
    // Nur genau vier Ziffern werden gesucht; alles andere ist falsch.
    final person = _pinPattern.hasMatch(pin)
        ? await hub._staff.findByPin(pin)
        : null;
    if (_dead) return;
    if (person == null) {
      pins.fails++;
      if (pins.fails >= pinTries) {
        pins
          ..fails = 0
          ..pausedUntil = hub._clock.now().add(pinPause)
          ..pausedAt = hub._elapsed();
        link.send(_paused(pinPause));
      } else {
        link.send({'t': 'loginResult', 'ok': false, 'reason': 'wrongPin'});
      }
      return;
    }
    pins.fails = 0;
    final token = hub._bytes(_tokenBytes);
    hub._sessions[deviceId] = _Session(token, person.id);
    staff = person;
    hub._refresh();
    link.send({
      't': 'loginResult',
      'ok': true,
      'staff': _staffJson(person),
      'token': _hex(token),
    });
  }

  /// Wie lange die Pause noch dauert; null ohne Pause. Nie länger als
  /// [pinPause] ab ihrem Beginn, auch wenn die Uhr der Kassa zurückspringt.
  Duration? _pausedFor(_PinState pins) {
    final until = pins.pausedUntil;
    final at = pins.pausedAt;
    if (until == null || at == null) return null;
    final byClock = until.difference(hub._clock.now());
    final byElapsed = pinPause - (hub._elapsed() - at);
    final left = byClock < byElapsed ? byClock : byElapsed;
    if (left > Duration.zero) return left;
    pins
      ..pausedUntil = null
      ..pausedAt = null
      ..fails = 0;
    return null;
  }

  static Map<String, dynamic> _paused(Duration left) => {
    't': 'loginResult',
    'ok': false,
    'reason': 'paused',
    'retrySeconds': max(1, (left.inMilliseconds / 1000).ceil()),
  };

  Future<void> _resume(String token) async {
    final session = hub._sessions[deviceId];
    final given = _unhex(token);
    // Vergleich in fester Zeit, auch ohne Anmeldung oder mit falscher Länge.
    final same = _sameBytes(
      session?.token ?? Uint8List(_tokenBytes),
      given ?? Uint8List(_tokenBytes),
    );
    Staff? person;
    if (same && session != null && given != null) {
      final people = await hub._staff.all();
      if (_dead) return;
      person = people.where((p) => p.id == session.staffId).firstOrNull;
      if (person == null) hub._sessions.remove(deviceId);
    }
    staff = person;
    hub._refresh();
    link.send({
      't': 'resumeResult',
      'ok': person != null,
      if (person != null) 'staff': _staffJson(person),
    });
  }

  Future<void> _command(String id, Map<String, dynamic> body) async {
    final me = staff;
    if (me == null) {
      _answer(id, const RemoteAnswer.refused(Refusal.notAllowed));
      return;
    }
    final RemoteCommand command;
    try {
      command = RemoteCommand.fromJson(body);
    } on Object {
      _answer(id, const RemoteAnswer.refused(Refusal.failed));
      return;
    }
    // Die Person frisch von der Kassa.
    final people = await hub._staff.all();
    // Ohne await zwischen dieser Prüfung und dem Einreihen beim Runner: ein
    // Auftrag einer ersetzten Verbindung kommt nie an.
    if (_dead) return;
    final fresh = people.where((p) => p.id == me.id).firstOrNull;
    if (fresh == null) {
      hub._sessions.remove(deviceId);
      staff = null;
      hub._refresh();
      link.send({'t': 'sessionEnded'});
      return;
    }
    staff = fresh;
    final answer = await hub._runner.run(
      id,
      command,
      handheldId: deviceId,
      staff: fresh,
    );
    _answer(id, answer);
  }

  void _answer(String id, RemoteAnswer answer) {
    if (_dead) return;
    link.send({'t': 'answer', 'id': id, 'a': answer.toJson()});
  }

  /// Beendet die Verbindung (Stille, Entfernen, Ersetzen, Fehler, close der
  /// Zentrale) und bestellt den Strom des Publishers ab.
  void end() {
    if (_ended) return;
    _ended = true;
    unawaited(_messages?.cancel());
    unawaited(_feed?.cancel());
    unawaited(link.close());
    hub._onEnded(this);
    _done.complete();
  }
}

Map<String, dynamic> _staffJson(Staff s) => {
  'id': s.id,
  'name': s.name,
  'role': s.role.name,
};

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

final _pinPattern = RegExp(r'^[0-9]{4}$');

final _tokenPattern = RegExp('^[0-9a-f]{${_tokenBytes * 2}}\$');

Uint8List? _unhex(String s) {
  if (!_tokenPattern.hasMatch(s)) return null;
  return Uint8List.fromList([
    for (var i = 0; i < s.length; i += 2)
      int.parse(s.substring(i, i + 2), radix: 16),
  ]);
}

/// Gleich lange Bytes, verglichen ohne frühes Ende.
bool _sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}
