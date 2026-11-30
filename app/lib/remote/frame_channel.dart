// Stufe 4b-1: Nachrichten mit Länge zwischen Handgerät und Kassa.
//
// Auf der Leitung: 4 Bytes Länge (big endian), dann so viele Bytes.
// Länge 0 oder über [maxFrameBytes]: Verbindung zu.

import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'secure_link.dart' show maxFrameBytes;

abstract interface class FrameChannel {
  /// Schließt ohne Fehler, wenn die andere Seite schließt oder eine Nachricht
  /// zu groß ist.
  Stream<Uint8List> get frames;

  void send(Uint8List frame);

  Future<void> close();

  /// Die Adresse der anderen Seite, null im Speicher.
  String? get remoteAddress;
}

void _checkOutgoing(Uint8List frame) {
  if (frame.isEmpty || frame.length > maxFrameBytes) {
    throw ArgumentError.value(
        frame.length, 'frame.length', 'muss 1 bis $maxFrameBytes sein');
  }
}

/// Nachrichten über eine TCP-Verbindung.
class SocketFrameChannel implements FrameChannel {
  SocketFrameChannel(Socket socket) : _socket = socket {
    try {
      remoteAddress = socket.remoteAddress.address;
    } on Object {
      remoteAddress = null;
    }
    _sub = socket.listen(_onData,
        onError: (Object _) => _shutDown(), onDone: _shutDown);
    // Fehler beim Schreiben (die andere Seite ist weg) enden still.
    socket.done.then((_) {}, onError: (Object _) {}).whenComplete(_shutDown);
  }

  final Socket _socket;
  late final StreamSubscription<Uint8List> _sub;
  final _frames = StreamController<Uint8List>();
  final _reader = _FrameReader();
  bool _closed = false;

  @override
  late final String? remoteAddress;

  @override
  Stream<Uint8List> get frames => _frames.stream;

  void _onData(Uint8List data) {
    if (_closed) return;
    _reader.add(data);
    while (!_closed) {
      final frame = _reader.next();
      if (frame == null) return;
      if (identical(frame, _FrameReader.bad)) {
        _shutDown();
        return;
      }
      _frames.add(frame);
    }
  }

  @override
  void send(Uint8List frame) {
    _checkOutgoing(frame);
    if (_closed) return;
    final header = ByteData(4)..setUint32(0, frame.length, Endian.big);
    try {
      _socket.add(header.buffer.asUint8List());
      _socket.add(frame);
    } on Object {
      _shutDown();
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    // Erst zu Ende schreiben, was noch wartet, dann ganz schließen.
    _closed = true;
    unawaited(_sub.cancel());
    unawaited(_frames.close());
    try {
      await _socket.close().timeout(const Duration(seconds: 2));
    } on Object {
      // Die andere Seite ist schon weg oder hängt.
    }
    _socket.destroy();
  }

  void _shutDown() {
    if (_closed) return;
    _closed = true;
    unawaited(_sub.cancel());
    unawaited(_frames.close());
    _socket.destroy();
  }
}

/// Liest Nachrichten aus beliebig zerteilten Stücken, ohne bei großen
/// Nachrichten alles immer wieder umzukopieren.
class _FrameReader {
  static final bad = Uint8List(0);

  final _chunks = Queue<Uint8List>();
  int _offset = 0; // gelesene Bytes im ersten Stück
  int _available = 0;
  int? _length;

  void add(Uint8List data) {
    if (data.isEmpty) return;
    _chunks.add(data);
    _available += data.length;
  }

  /// Die nächste ganze Nachricht, null, wenn sie noch nicht ganz da ist,
  /// [bad] bei Länge 0 oder über [maxFrameBytes].
  Uint8List? next() {
    if (_length == null) {
      if (_available < 4) return null;
      final head = ByteData.sublistView(_take(4));
      final length = head.getUint32(0, Endian.big);
      if (length == 0 || length > maxFrameBytes) return bad;
      _length = length;
    }
    final length = _length!;
    if (_available < length) return null;
    _length = null;
    return _take(length);
  }

  Uint8List _take(int n) {
    final out = Uint8List(n);
    var filled = 0;
    while (filled < n) {
      final chunk = _chunks.first;
      final here = chunk.length - _offset;
      final want = n - filled;
      if (here <= want) {
        out.setRange(filled, filled + here, chunk, _offset);
        filled += here;
        _chunks.removeFirst();
        _offset = 0;
      } else {
        out.setRange(filled, n, chunk, _offset);
        _offset += want;
        filled = n;
      }
    }
    _available -= n;
    return out;
  }
}

/// Zwei verbundene Enden im Speicher, für Tests. [cut] trennt beide;
/// [dropNext] lässt die nächsten n Nachrichten dieser Richtung verschwinden;
/// [onSend] sieht jede Nachricht (zum Aufzeichnen und Verändern; null
/// schluckt sie). Mit [separateEvents] kommt jede Nachricht in einem
/// eigenen Ereignis an (wie zwischen zwei Geräten), sonst im nächsten
/// Microtask.
class MemoryFrameChannel implements FrameChannel {
  MemoryFrameChannel._(this._separate);

  static (MemoryFrameChannel, MemoryFrameChannel) pair({
    bool separateEvents = false,
  }) {
    final a = MemoryFrameChannel._(separateEvents);
    final b = MemoryFrameChannel._(separateEvents);
    a._peer = b;
    b._peer = a;
    return (a, b);
  }

  final bool _separate;
  late final MemoryFrameChannel _peer;
  final _frames = StreamController<Uint8List>();
  bool _closed = false;
  int _drop = 0;

  Uint8List? Function(Uint8List frame)? onSend;

  @override
  Stream<Uint8List> get frames => _frames.stream;

  @override
  String? get remoteAddress => null;

  @override
  void send(Uint8List frame) {
    _checkOutgoing(frame);
    if (_closed) return;
    Uint8List? out = Uint8List.fromList(frame);
    final hook = onSend;
    if (hook != null) out = hook(out);
    if (out == null) return;
    if (_drop > 0) {
      _drop--;
      return;
    }
    if (_peer._closed) return;
    final copy = Uint8List.fromList(out);
    if (!_separate) {
      _peer._frames.add(copy);
      return;
    }
    Timer.run(() {
      if (!_peer._closed) _peer._frames.add(copy);
    });
  }

  /// Die nächsten [n] Nachrichten von diesem Ende verschwinden.
  void dropNext(int n) => _drop += n;

  /// Trennt beide Enden.
  void cut() {
    _end();
    _peer._end();
  }

  @override
  Future<void> close() async => cut();

  void _end() {
    if (_closed) return;
    _closed = true;
    unawaited(_frames.close());
  }
}
