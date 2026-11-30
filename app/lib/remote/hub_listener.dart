// Stufe 4b-1: der Lauscher der Zentrale auf dem TCP-Anschluss der Kassa.
// Jede Verbindung geht an [HandheldHub.attach]. Höchstens
// [maxPendingGreetings] Verbindungen zugleich dürfen noch nicht gelten
// (Begrüßung läuft oder ist fertig, aber noch keine gültige Nachricht);
// jede weitere schließt er sofort, ohne ein Byte.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'frame_channel.dart';
import 'hub.dart';
import 'secure_link.dart' show handheldPort;

/// So viele Verbindungen zugleich, die noch nicht gelten.
const maxPendingGreetings = 8;

class HubListener {
  HubListener._(this._hub, this._address);

  final HandheldHub _hub;
  final InternetAddress _address;
  ServerSocket? _server;
  StreamSubscription<Socket>? _sub;
  int _port = 0;
  int _pending = 0;
  bool _closed = false;

  /// Lauscht auf TCP [port] (alle IPv4-Adressen) und reicht jede Verbindung
  /// an hub.attach.
  static Future<HubListener> bind(
    HandheldHub hub, {
    int port = handheldPort,
    InternetAddress? address,
  }) async {
    final listener = HubListener._(hub, address ?? InternetAddress.anyIPv4);
    await listener._listen(port);
    return listener;
  }

  int get port => _port;

  /// Der Socket dahinter, für Tests.
  @visibleForTesting
  ServerSocket get socketForTesting => _server!;

  Future<void> _listen(int port) async {
    final server = await ServerSocket.bind(_address, port);
    _server = server;
    _port = server.port;
    _sub = server.listen(_onSocket, onError: (Object _) {});
  }

  void _onSocket(Socket socket) {
    if (_closed || _pending >= maxPendingGreetings) {
      socket.destroy();
      return;
    }
    _pending++;
    var released = false;
    void release() {
      if (released) return;
      released = true;
      _pending--;
    }

    // Der Platz wird frei, wenn die Verbindung gilt oder endet.
    unawaited(
      _hub
          .attach(SocketFrameChannel(socket), onLive: release)
          .catchError((Object _) {})
          .whenComplete(release),
    );
  }

  /// Prüft, ob der Anschluss noch lebt (verbindet sich kurz mit sich
  /// selbst); wenn nicht, lauscht neu auf demselben Anschluss.
  Future<void> ensureAlive() async {
    if (_closed) return;
    final target = _address == InternetAddress.anyIPv4
        ? InternetAddress.loopbackIPv4
        : _address;
    try {
      final probe = await Socket.connect(
        target,
        _port,
        timeout: const Duration(seconds: 1),
      );
      probe.destroy();
      return;
    } on Object {
      // Niemand lauscht: neu.
    }
    await _sub?.cancel();
    try {
      await _server?.close();
    } on Object {
      // Schon zu.
    }
    if (_closed) return;
    await _listen(_port);
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _sub?.cancel();
    await _server?.close();
  }
}
