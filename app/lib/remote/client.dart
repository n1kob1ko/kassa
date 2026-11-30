// Stufe 4b-1: das Handgerät als Fernbedienung der Kassa, ohne Bildschirm
// (Spec 5.2, 5.3 "Keine Verbindung", 5.5). Der Client verbindet sich, hält
// den Stand der Kassa (nur durch `state` und `change`), meldet an und ab,
// sendet Aufträge und fragt nach ihnen.
//
// Feste Regeln:
// - Gleich nach der Begrüßung ein `ping`; erst darauf schickt die Kassa
//   `state`. Danach alle [HandheldClient] `ping` ein `ping`.
// - Ein großer Stand kommt in Teilen (`state {part, parts, text}`); der
//   Client setzt sie zusammen. Fehlt ein Teil: trennen, neu verbinden.
// - Eine Lücke in `seq` oder etwas Unlesbares trennt und verbindet neu.
// - Ohne Nachricht für `silence`: Verbindung zu, Phase `offline`; der Stand
//   bleibt stehen (er trägt `at`, die Uhr der Kassa).
// - Nach neuem Verbinden: `resume` mit dem token. Sonst geht nach neuem
//   Verbinden nichts von selbst; ein Auftrag wird nie noch einmal gesendet.
// - Schließt die Kassa bei der Begrüßung ohne Antwort, versucht er es im
//   Abstand `retry` noch zweimal; erst das dritte stille Schließen
//   hintereinander ist `unknownDevice`. In `unknownDevice`, `removed` und
//   `versionMismatch` versucht er still alle `searchEvery` die bekannte
//   Adresse weiter; gelingt es, ist er `online`. Kommt gar keine Verbindung
//   zustande, versucht er es weiter: alle `retry` die bekannte Adresse, alle
//   `searchEvery` die Suche; findet sie nichts, ist die Phase `notFound`
//   (auch nach einem Abriss, der Stand bleibt). Jeder Versuch zu verbinden
//   hat die Frist `answer`.
// - Keine Zeit kommt von der Uhr des Geräts: Stille, Fristen und Abstände
//   laufen über Zeitgeber.
// - Das token liegt nur im Speicher, nie in der Datenbank oder einer
//   Ausgabe; die PIN hält der Client gar nicht.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;

import '../domain/staff.dart';
import 'command.dart';
import 'finder.dart';
import 'frame_channel.dart';
import 'handheld_keys.dart';
import 'mirror.dart';
import 'secure_link.dart';

/// So oft versucht der Client die bekannte Adresse wieder.
const clientRetryEvery = Duration(seconds: 2);

/// So oft sucht der Client die Kassa im WLAN, solange er sie nicht erreicht.
const clientSearchEvery = Duration(seconds: 10);

enum LinkPhase {
  connecting,
  online,
  offline,
  notFound,
  unknownDevice,
  removed,
  versionMismatch,
}

/// Der Zustand der Verbindung, wie die Bildschirme ihn zeigen.
class ClientState {
  const ClientState({
    required this.phase,
    this.mirror,
    this.staff,
    this.requiredApp,
    this.pinRetrySeconds,
    this.registerName,
    this.number,
  });

  final LinkPhase phase;

  /// Der Stand der Kassa; bleibt stehen, wenn die Verbindung weg ist.
  final RegisterMirror? mirror;

  /// Wer am Gerät angemeldet ist.
  final Staff? staff;

  /// Bei [LinkPhase.versionMismatch]: die Version der Kassa.
  final String? requiredApp;

  /// Nach zu vielen falschen PINs: so lange Pause.
  final int? pinRetrySeconds;

  /// Der Name der Kassa (des Betriebs) und die Nummer dieses Handgeräts.
  final String? registerName;
  final int? number;

  ClientState _with({
    LinkPhase? phase,
    RegisterMirror? mirror,
    Staff? staff,
    bool clearStaff = false,
    String? requiredApp,
    int? pinRetrySeconds,
    bool clearPinRetry = false,
    String? registerName,
    int? number,
  }) => ClientState(
    phase: phase ?? this.phase,
    mirror: mirror ?? this.mirror,
    staff: clearStaff ? null : (staff ?? this.staff),
    requiredApp: requiredApp ?? this.requiredApp,
    pinRetrySeconds: clearPinRetry
        ? null
        : (pinRetrySeconds ?? this.pinRetrySeconds),
    registerName: registerName ?? this.registerName,
    number: number ?? this.number,
  );

  @override
  String toString() =>
      'ClientState(${phase.name}, $mirror, ${staff?.name}, '
      'Handgerät $number)';
}

sealed class LoginResult {
  const LoginResult();
}

class LoginOk extends LoginResult {
  const LoginOk(this.staff);

  final Staff staff;
}

class LoginWrongPin extends LoginResult {
  const LoginWrongPin();
}

class LoginPaused extends LoginResult {
  const LoginPaused(this.seconds);

  final int seconds;
}

class LoginNoLink extends LoginResult {
  const LoginNoLink();
}

/// Wie ein Versuch an einer Adresse ausging.
enum _Try { connected, unreachable, silent, quiet }

/// Höchstens so viele Teile hat ein Stand (je 16 KiB).
const _maxStateParts = 8192;

/// So viele stille Schließen hintereinander heißen `unknownDevice`.
const _silentLimit = 3;

/// Eine Begrüßung, bei der wir sehen wollen, ob die Kassa von sich aus
/// schloss (unbekanntes Gerät) oder nur nichts kam (Frist).
class _WatchedChannel implements FrameChannel {
  _WatchedChannel(this._inner);

  final FrameChannel _inner;
  bool peerClosed = false;

  @override
  late final Stream<Uint8List> frames = _inner.frames.transform(
    StreamTransformer.fromHandlers(
      handleDone: (sink) {
        peerClosed = true;
        sink.close();
      },
    ),
  );

  @override
  void send(Uint8List frame) => _inner.send(frame);

  @override
  Future<void> close() => _inner.close();

  @override
  String? get remoteAddress => _inner.remoteAddress;
}

/// Eine laufende Verbindung.
class _Conn {
  _Conn(this.link, this.address, this.number, this.registerName);

  final SecureLink link;
  final String address;
  final int number;
  final String registerName;
  StreamSubscription<Map<String, dynamic>>? sub;
  Timer? ping;
  Timer? silence;
  RegisterMirror? mirror;

  /// Ein Stand in Teilen, der noch nicht ganz da ist.
  StringBuffer? stateText;
  int stateParts = 0;
  int stateNext = 0;

  /// `resume` ist gesendet, die Antwort fehlt noch.
  bool awaitingResume = false;
  bool online = false;
  bool ended = false;
}

/// Eine wartende Anmeldung (in der Reihenfolge des Sendens).
class _Login {
  final completer = Completer<LoginResult>();
}

class HandheldClient {
  HandheldClient({
    required this._dial,
    required this._identities,
    required this._finder,
    required this._appVersion,
    required this._onAddress,
    this._onNotice,
    Duration ping = pingEvery,
    this._silence = silenceLimit,
    this._answer = answerTimeout,
    this._retry = clientRetryEvery,
    this._searchEvery = clientSearchEvery,
  }) : _pingEvery = ping;

  final Future<FrameChannel> Function(String address) _dial;
  final IdentityStore _identities;
  final RegisterFinder _finder;
  final String _appVersion;
  final Future<void> Function(String address) _onAddress;
  final void Function(String kind, String orderId)? _onNotice;
  final Duration _pingEvery, _silence, _answer, _retry, _searchEvery;

  final _state = ValueNotifier<ClientState>(
    const ClientState(phase: LinkPhase.connecting),
  );

  /// Die zuletzt bekannte Adresse der Kassa.
  String? _address;

  /// Die Adresse, die [_onAddress] zuletzt bekam.
  String? _reported;
  _Conn? _conn;
  bool _started = false;
  bool _stopped = false;

  /// removed, unknownDevice, versionMismatch: nur noch still alle
  /// `searchEvery` die bekannte Adresse; die Phase bleibt, bis es gelingt.
  bool _quiet = false;

  /// Stille Schließen bei der Begrüßung hintereinander.
  int _silentCloses = 0;
  bool _attempting = false;

  /// Ein Versuch ist beendet, während schon der nächste gewünscht war.
  bool _again = false;
  bool _searchDue = true;
  Timer? _retryTimer;
  Timer? _searchTimer;

  /// Nur im Speicher.
  String? _token;
  final _sends = <String, Completer<RemoteAnswer?>>{};
  final _asks = <String, Completer<({bool known, RemoteAnswer? answer})?>>{};
  final _logins = <_Login>[];

  ValueListenable<ClientState> get state => _state;

  /// Beginnt zu verbinden und hört nicht auf, es wieder zu versuchen (alle
  /// `retry` die bekannte Adresse, alle `searchEvery` suchen); bei
  /// `removed`, `unknownDevice`, `versionMismatch` nur noch still alle
  /// `searchEvery` (die Phase bleibt, bis es gelingt).
  void start({String? lastAddress}) {
    if (_started || _stopped) return;
    _started = true;
    _address = lastAddress;
    _set(_state.value._with(phase: LinkPhase.connecting));
    unawaited(_attempt());
  }

  /// "Noch einmal suchen": sofort suchen, auch in `unknownDevice`,
  /// `removed` und `versionMismatch`.
  void searchAgain() {
    if (!_started || _stopped || _conn != null) return;
    _quiet = false;
    _silentCloses = 0;
    _searchDue = true;
    _searchTimer?.cancel();
    _set(_state.value._with(phase: LinkPhase.connecting));
    unawaited(_attempt());
  }

  Future<LoginResult> login(String pin) async {
    final c = _conn;
    if (c == null || !c.online) return const LoginNoLink();
    final waiting = _Login();
    _logins.add(waiting);
    c.link.send({'t': 'login', 'pin': pin});
    final timer = Timer(_answer, () {
      if (!waiting.completer.isCompleted) {
        waiting.completer.complete(const LoginNoLink());
      }
    });
    final result = await waiting.completer.future;
    timer.cancel();
    return result;
  }

  void logout() {
    _token = null;
    _set(_state.value._with(clearStaff: true));
    final c = _conn;
    if (c != null && c.online) c.link.send({'t': 'logout'});
  }

  /// Sendet den Auftrag. null: keine Antwort (keine Verbindung oder
  /// `answer` lang still). Wiederholt nie von selbst.
  Future<RemoteAnswer?> send(String commandId, RemoteCommand command) async {
    final c = _conn;
    if (c == null || !c.online || _sends.containsKey(commandId)) return null;
    final waiting = Completer<RemoteAnswer?>();
    _sends[commandId] = waiting;
    c.link.send({'t': 'cmd', 'id': commandId, 'c': command.toJson()});
    final timer = Timer(_answer, () {
      if (!waiting.isCompleted) waiting.complete(null);
    });
    final answer = await waiting.future;
    timer.cancel();
    if (identical(_sends[commandId], waiting)) _sends.remove(commandId);
    return answer;
  }

  /// Fragt die Kassa nach dem Auftrag. `(known: false)`: sie kennt ihn
  /// nicht. null: keine Verbindung (oder keine Antwort).
  Future<({bool known, RemoteAnswer? answer})?> ask(String commandId) async {
    final c = _conn;
    if (c == null || !c.online) return null;
    final existing = _asks[commandId];
    if (existing != null) return existing.future;
    final waiting = Completer<({bool known, RemoteAnswer? answer})?>();
    _asks[commandId] = waiting;
    c.link.send({'t': 'ask', 'id': commandId});
    final timer = Timer(_answer, () {
      if (!waiting.isCompleted) waiting.complete(null);
    });
    final result = await waiting.future;
    timer.cancel();
    if (identical(_asks[commandId], waiting)) _asks.remove(commandId);
    return result;
  }

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    _retryTimer?.cancel();
    _searchTimer?.cancel();
    final c = _conn;
    if (c != null) _end(c);
  }

  // --- Verbinden ---

  Future<void> _attempt() async {
    if (_stopped || _conn != null) return;
    if (_attempting) {
      _again = true;
      return;
    }
    _attempting = true;
    _retryTimer?.cancel();
    try {
      final identity = await _identities.read();
      if (_stopped) return;
      if (identity == null) {
        _goQuiet(LinkPhase.unknownDevice);
        return;
      }
      var outcome = _Try.unreachable;
      final known = _address;
      if (known != null) outcome = await _tryAddress(known, identity);
      if (outcome == _Try.unreachable && _searchDue && !_stopped && !_quiet) {
        _searchDue = false;
        _searchTimer?.cancel();
        _searchTimer = Timer(_searchEvery, () => _searchDue = true);
        final found = await _finder.find(
          identity: identity,
          lastAddress: _address,
        );
        if (_stopped || _quiet || _conn != null) return;
        if (found == null) {
          // Auch nach einem Abriss; der Stand bleibt stehen.
          _set(_state.value._with(phase: LinkPhase.notFound));
        } else {
          _address = found;
          outcome = await _tryAddress(found, identity);
        }
      }
    } on Object {
      // Ein Fehler beim Lesen der Identität oder beim Suchen: wie keine
      // Verbindung; der nächste Versuch kommt.
    } finally {
      _attempting = false;
    }
    if (_stopped || _conn != null) return;
    if (_again) {
      _again = false;
      unawaited(_attempt());
      return;
    }
    _retryTimer = Timer(
      _quiet ? _searchEvery : _retry,
      () => unawaited(_attempt()),
    );
  }

  Future<_Try> _tryAddress(String address, DeviceIdentity identity) async {
    // Jeder Versuch hat eine Frist; ein Kanal, der danach doch noch kommt,
    // wird geschlossen.
    final dialing = _dial(address);
    final FrameChannel raw;
    try {
      raw = await dialing.timeout(_answer);
    } on TimeoutException {
      unawaited(
        dialing.then((late) => late.close(), onError: (Object _) {}),
      );
      return _Try.unreachable;
    } on Object {
      return _Try.unreachable;
    }
    if (_stopped) {
      unawaited(raw.close());
      return _Try.unreachable;
    }
    final channel = _WatchedChannel(raw);
    final ({SecureLink link, int number, String registerName}) opened;
    try {
      opened = await openLink(
        channel,
        identity: identity,
        appVersion: _appVersion,
        timeout: _answer,
      );
    } on LinkRefused catch (e) {
      if (e.reason == 'version') {
        _goQuiet(LinkPhase.versionMismatch, requiredApp: e.requiredApp);
        return _Try.quiet;
      }
      if (channel.peerClosed) {
        // Erst das dritte stille Schließen hintereinander heißt "unbekannt"
        // (die Kassa startet vielleicht gerade neu oder hat viele Gäste).
        _silentCloses++;
        if (_silentCloses >= _silentLimit && !_quiet) {
          _goQuiet(LinkPhase.unknownDevice);
        }
        return _Try.silent;
      }
      return _Try.unreachable;
    } on Object {
      unawaited(raw.close());
      return _Try.unreachable;
    }
    if (_stopped) {
      await opened.link.close();
      return _Try.unreachable;
    }
    _silentCloses = 0;
    final c = _Conn(opened.link, address, opened.number, opened.registerName);
    _conn = c;
    c.sub = c.link.messages.listen(
      (m) => _onMessage(c, m),
      onDone: () => _lost(c),
    );
    c.ping = Timer.periodic(_pingEvery, (_) => c.link.send({'t': 'ping'}));
    _heard(c);
    c.link.send({'t': 'ping'});
    final token = _token;
    if (token != null) {
      c.awaitingResume = true;
      c.link.send({'t': 'resume', 'token': token});
    }
    return _Try.connected;
  }

  /// Etwas kam an: die Frist der Stille beginnt neu.
  void _heard(_Conn c) {
    c.silence?.cancel();
    c.silence = Timer(_silence, () => _lost(c));
  }

  // --- Nachrichten ---

  void _onMessage(_Conn c, Map<String, dynamic> m) {
    if (c.ended) return;
    _heard(c);
    try {
      switch (m['t']) {
        case 'pong':
          break;
        case 'state':
          final json = m.containsKey('parts')
              ? _statePart(c, m)
              : m['mirror'] as Map<String, dynamic>;
          if (json == null) break;
          c.mirror = RegisterMirror.fromJson(json);
          if (c.online) {
            _set(_state.value._with(mirror: c.mirror));
          } else {
            _maybeOnline(c);
          }
        case 'change':
          final before = c.mirror;
          if (before == null) throw const FormatException('change vor state');
          c.mirror = before.apply(
            MirrorChange.fromJson(m['change'] as Map<String, dynamic>),
          );
          if (c.online) _set(_state.value._with(mirror: c.mirror));
        case 'loginResult':
          _onLogin(m);
        case 'resumeResult':
          final ok = m['ok'] == true;
          final staff = ok ? _staffOf(m['staff']) : null;
          if (staff == null) _token = null;
          c.awaitingResume = false;
          _set(
            staff == null
                ? _state.value._with(clearStaff: true)
                : _state.value._with(staff: staff),
          );
          _maybeOnline(c);
        case 'sessionEnded':
          _token = null;
          _set(_state.value._with(clearStaff: true));
        case 'answer':
          final waiting = _sends.remove(m['id']);
          final answer = RemoteAnswer.fromJson(m['a'] as Map<String, dynamic>);
          if (waiting != null && !waiting.isCompleted) {
            waiting.complete(answer);
          }
        case 'askResult':
          final waiting = _asks.remove(m['id']);
          final known = m['known'] == true;
          final a = m['a'];
          final answer = known && a is Map<String, dynamic>
              ? RemoteAnswer.fromJson(a)
              : null;
          if (waiting != null && !waiting.isCompleted) {
            waiting.complete((known: known, answer: answer));
          }
        case 'notice':
          final k = m['k'], orderId = m['orderId'];
          if (k is String && orderId is String) _onNotice?.call(k, orderId);
        case 'removed':
          _goQuiet(LinkPhase.removed);
      }
    } on Object {
      // Lücke in seq oder Unlesbares: trennen und neu verbinden; der Stand
      // bleibt bis zum neuen state stehen.
      _lost(c);
    }
  }

  /// Ein Teil des Stands (`part` von `parts`, der Reihe nach ab 0); nach
  /// dem letzten der ganze Stand als JSON, davor null. Fehlt ein Teil oder
  /// kommt eines außer der Reihe: FormatException (trennen, neu verbinden).
  static Map<String, dynamic>? _statePart(_Conn c, Map<String, dynamic> m) {
    final part = m['part'], parts = m['parts'], text = m['text'];
    if (part is! int ||
        parts is! int ||
        text is! String ||
        parts < 2 ||
        parts > _maxStateParts ||
        part != c.stateNext ||
        (part > 0 && parts != c.stateParts)) {
      throw const FormatException('Teil des Stands fehlt');
    }
    if (part == 0) {
      c.stateText = StringBuffer();
      c.stateParts = parts;
    }
    c.stateText!.write(text);
    c.stateNext = part + 1;
    if (c.stateNext < parts) return null;
    final whole = c.stateText.toString();
    c
      ..stateText = null
      ..stateParts = 0
      ..stateNext = 0;
    final json = jsonDecode(whole);
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Stand');
    }
    return json;
  }

  void _maybeOnline(_Conn c) {
    if (c.online || c.mirror == null || c.awaitingResume) return;
    c.online = true;
    _quiet = false;
    _set(
      _state.value._with(
        phase: LinkPhase.online,
        mirror: c.mirror,
        registerName: c.registerName,
        number: c.number,
      ),
    );
    if (_reported != c.address) {
      _reported = c.address;
      unawaited(_onAddress(c.address).catchError((Object _) {}));
    }
  }

  void _onLogin(Map<String, dynamic> m) {
    final waiting = _logins.isEmpty ? null : _logins.removeAt(0);
    final LoginResult result;
    if (m['ok'] == true) {
      final staff = _staffOf(m['staff']);
      final token = m['token'];
      if (staff == null || token is! String) {
        throw const FormatException('loginResult');
      }
      _token = token;
      _set(_state.value._with(staff: staff, clearPinRetry: true));
      result = LoginOk(staff);
    } else if (m['reason'] == 'paused') {
      final seconds = m['retrySeconds'];
      final s = seconds is int ? seconds : 60;
      _set(_state.value._with(pinRetrySeconds: s));
      result = LoginPaused(s);
    } else {
      result = const LoginWrongPin();
    }
    if (waiting != null && !waiting.completer.isCompleted) {
      waiting.completer.complete(result);
    }
  }

  static Staff? _staffOf(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], name = json['name'], role = json['role'];
    if (id is! String || name is! String || role is! String) return null;
    final r = StaffRole.values.where((x) => x.name == role).firstOrNull;
    if (r == null) return null;
    return Staff(id: id, name: name, role: r);
  }

  // --- Ende ---

  /// Die Verbindung ist weg (Stille, Ende, Lücke): offline, weiter versuchen.
  void _lost(_Conn c) {
    if (c.ended || !identical(_conn, c)) return;
    final wasOnline = c.online;
    _end(c);
    if (_stopped) return;
    if (wasOnline || _state.value.phase == LinkPhase.online) {
      _set(_state.value._with(phase: LinkPhase.offline));
    }
    unawaited(_attempt());
  }

  void _end(_Conn c) {
    if (c.ended) return;
    c.ended = true;
    c.ping?.cancel();
    c.silence?.cancel();
    unawaited(c.sub?.cancel());
    unawaited(c.link.close());
    if (identical(_conn, c)) _conn = null;
    for (final w in _sends.values) {
      if (!w.isCompleted) w.complete(null);
    }
    _sends.clear();
    for (final w in _asks.values) {
      if (!w.isCompleted) w.complete(null);
    }
    _asks.clear();
    for (final l in _logins) {
      if (!l.completer.isCompleted) l.completer.complete(const LoginNoLink());
    }
    _logins.clear();
  }

  /// removed, unknownDevice, versionMismatch: die Phase zeigen und nur
  /// noch still alle `searchEvery` die bekannte Adresse versuchen.
  void _goQuiet(LinkPhase phase, {String? requiredApp}) {
    _quiet = true;
    _silentCloses = 0;
    final c = _conn;
    if (c != null) _end(c);
    _set(_state.value._with(phase: phase, requiredApp: requiredApp));
    // Läuft gerade ein Versuch, plant er selbst den nächsten.
    if (!_attempting && !_stopped) {
      _retryTimer?.cancel();
      _retryTimer = Timer(_searchEvery, () => unawaited(_attempt()));
    }
  }

  void _set(ClientState next) {
    if (_stopped) return;
    _state.value = next;
  }
}
