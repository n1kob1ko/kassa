// Stufe 4b-2a: bar kassieren am Handgerät, ohne Bildschirm (Spec 5.2).
//
// "Bar abschließen" ([HandheldPayments.payCash]) hält die Zahlung in der
// Tabelle handheld_payments fest, bevor der Auftrag hinausgeht, und sendet
// ihn genau einmal. Kommt keine Antwort, ist die Zahlung "im Zweifel"
// (`sent`): An dieser Bestellung lässt sich an diesem Gerät nichts zahlen,
// bis [HandheldPayments.resolveDoubts] mit `ask` geklärt hat, ob die Kassa
// gebucht hat. Das geschieht von selbst: gleich auf derselben Verbindung,
// solange keine Antwort kommt alle `askEvery`, nach jedem neuen Verbinden
// und nach dem Laden (auch nach einem Neustart der App). Die Zahlung selbst
// wird nie noch einmal gesendet; ein neues "Bar abschließen" ist eine neue
// Zahlung mit neuer Kennung des Bons und neuer Nummer des Auftrags.
//
// Ein Eintrag bleibt, bis der Kellner ihn bestätigt ("Fertig" oder die Zeile
// über den Tischen): So geht ein Rückgeld nicht verloren, auch wenn die
// Antwort erst nach einem Neustart kommt. Bons schreibt nur die Kassa; was
// hier steht, ist ihre Antwort.

import 'dart:async';

import 'package:flutter/foundation.dart'
    show
        ErrorDescription,
        FlutterError,
        FlutterErrorDetails,
        ValueListenable,
        ValueNotifier;
import 'package:uuid/uuid.dart';

import '../../core/app_language.dart' show ReceiptMode;
import '../../data/handheld_payment_repository.dart';
import '../../domain/order.dart';
import '../../remote/client.dart';
import '../../remote/command.dart';

/// Ab diesem Alter (Uhr des Handgeräts) ist eine offene Frage alt: Sagt die
/// Kassa dann "unbekannt", kann sie den Auftrag beim Tagesabschluss gelöscht
/// haben. Das Handgerät sagt dann nicht "nicht bezahlt", sondern bittet, an
/// der Kassa nachzusehen ([HandheldPaymentState.check]). Ein Alter unter 0
/// (Uhr zurückgestellt) gilt auch als alt. Wie beim Bestellen
/// (`draftsStaleDoubt`).
const paymentsStaleDoubt = Duration(hours: 6);

/// Eine Zahlung, die dieses Handgerät abgeschickt hat und die der Kellner
/// noch nicht mit "Fertig" bestätigt hat.
class HandheldPayment {
  const HandheldPayment({
    required this.receiptId,
    required this.orderId,
    required this.staffId,
    required this.orderKind,
    required this.orderNumber,
    required this.dueCents,
    required this.givenCents,
    required this.sentAt,
    required this.state,
    this.number,
    this.changeCents,
    this.publicToken,
    this.mode,
    this.printing = false,
    this.printer = false,
    this.orderOpen = false,
  });

  /// Die Kennung des Bons, die das Handgerät vergeben hat.
  final String receiptId;
  final String orderId;

  /// Wer am Handgerät kassiert hat.
  final String staffId;
  final OrderKind orderKind;
  final int orderNumber;

  /// Der Betrag. Bei [HandheldPaymentState.paid] die Summe der Kassa (die
  /// gleich der des Handgeräts ist, sonst bucht sie nicht).
  final int dueCents;

  /// "Gegeben". Bei [HandheldPaymentState.paid] wie die Kassa es gebucht hat.
  final int givenCents;

  /// Wann "Bar abschließen" getippt wurde (Uhr des Handgeräts).
  final DateTime sentAt;

  /// [HandheldPaymentState.sent]: im Zweifel oder unterwegs.
  final HandheldPaymentState state;

  /// Bei [HandheldPaymentState.paid]: die Nummer des Bons und das Rückgeld,
  /// wie die Kassa sie gerechnet hat.
  final int? number, changeCents;

  /// Bei [HandheldPaymentState.paid], wenn der Bon eine Seite hat (QR-Code).
  final String? publicToken;

  /// Bei [HandheldPaymentState.paid]: "Kundenbon" an der Kassa.
  final ReceiptMode? mode;

  /// Bei [HandheldPaymentState.paid]: ob die Kassa gleich druckt, ob sie
  /// einen Bondrucker hat, ob an der Bestellung noch etwas offen ist.
  final bool printing, printer, orderOpen;
}

sealed class PayOutcome {
  const PayOutcome();
}

/// Die Kassa hat gebucht.
class PayDone extends PayOutcome {
  const PayDone(this.payment);

  final HandheldPayment payment;
}

/// Die Kassa hat nichts gebucht (Absage oder `failed`); nichts ist
/// festgehalten.
class PayRefused extends PayOutcome {
  const PayRefused(this.refusal, [this.data = const {}]);

  final Refusal refusal;
  final Map<String, dynamic> data;
}

/// Keine Antwort: Die Zahlung ist im Zweifel und festgehalten.
class PayNoAnswer extends PayOutcome {
  const PayNoAnswer(this.payment);

  final HandheldPayment payment;
}

/// Nicht gesendet: keine Verbindung, an dieser Bestellung ist schon eine
/// Zahlung im Zweifel oder unterwegs, die Zahlungen sind noch nicht geladen,
/// oder das Festhalten ist gescheitert.
///
/// [notStored]: Schuld ist der eigene Speicher des Handgeräts (das Laden der
/// Zahlungen ist zuletzt gescheitert, etwa an einer unlesbaren Zeile, oder
/// das Festhalten); nicht die Kassa.
class PayBlocked extends PayOutcome {
  const PayBlocked({this.notStored = false});

  final bool notStored;
}

/// Die Zahlungen dieses Handgeräts: im Speicher und in handheld_payments.
class HandheldPayments {
  HandheldPayments({
    required this._client,
    required this._store,
    required this._now,
    this._askEvery = const Duration(seconds: 2),
  }) {
    _lastPhase = _client.state.value.phase;
    _client.state.addListener(_onClient);
  }

  final HandheldClient _client;
  final HandheldPaymentRepository _store;
  final DateTime Function() _now;
  final Duration _askEvery;
  static const _uuid = Uuid();

  /// Je Kennung des Bons.
  final _records = <String, HandheldPaymentRecord>{};
  final _open = ValueNotifier<List<HandheldPayment>>(const []);

  /// Bestellungen, für die gerade ein [payCash] läuft (vom ersten Tipp an,
  /// noch vor dem Festhalten).
  final _busy = <String>{};

  /// Zahlungen, deren Auftrag gerade unterwegs ist: Sie klärt die Antwort,
  /// nicht [resolveDoubts].
  final _inFlight = <String>{};

  late final _resolved = StreamController<HandheldPayment>.broadcast(
    onListen: _flushUnheard,
  );

  /// Geklärt, als noch niemand zuhörte: geht beim nächsten Abo einmal
  /// hinaus.
  final _unheard = <HandheldPayment>[];

  bool _loaded = false;

  /// Das letzte Laden ist gescheitert (nicht nur: es läuft noch).
  bool _loadFailed = false;
  Future<void>? _loading;
  Timer? _askTimer;
  LinkPhase? _lastPhase;
  Future<void> _writes = Future.value();
  Future<void> _resolving = Future.value();
  bool _disposed = false;

  /// Alle festgehaltenen Zahlungen, nach [HandheldPayment.sentAt] (bei
  /// gleicher Zeit nach der Kennung des Bons).
  ValueListenable<List<HandheldPayment>> get open => _open;

  /// Jede Klärung durch [resolveDoubts] (paid, notPaid, check); eine
  /// Zahlung mit Antwort meldet sich hier nicht. Gepuffert bis zum ersten
  /// Zuhörer.
  Stream<HandheldPayment> get resolved => _resolved.stream;

  /// Ob an der Bestellung [orderId] eine Zahlung im Zweifel oder unterwegs
  /// ist.
  bool inDoubt(String orderId) =>
      _busy.contains(orderId) ||
      _records.values.any(
        (r) => r.orderId == orderId && r.state == HandheldPaymentState.sent,
      );

  /// Liest alle Einträge; ein Fehler wird gemeldet (FlutterError.reportError)
  /// statt geworfen. Bis es gelingt, wird nach jedem neuen Verbinden noch
  /// einmal geladen, und [payCash] sendet nichts. Steht die Verbindung,
  /// klärt es danach gleich, was im Zweifel ist.
  Future<void> tryLoad() {
    if (_loaded) return Future.value();
    return _loading ??= () async {
      try {
        final rows = await _store.all();
        if (_disposed) return;
        for (final r in rows) {
          _records[r.receiptId] = r;
        }
        _loaded = true;
        _loadFailed = false;
        _publish();
        if (_client.state.value.phase == LinkPhase.online) {
          unawaited(resolveDoubts());
        }
      } on Object catch (e, s) {
        _loadFailed = true;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: e,
            stack: s,
            library: 'kassa',
            context: ErrorDescription(
              'beim Laden der Zahlungen am Handgerät',
            ),
          ),
        );
      } finally {
        _loading = null;
      }
    }();
  }

  /// "Bar abschließen": hält die Zahlung fest (neue Kennung des Bons, neue
  /// Nummer des Auftrags, Stand `sent`), sendet sie einmal mit [dueCents]
  /// als erwarteter Summe und wertet die Antwort aus. Gesendet wird nur,
  /// wenn das Festhalten gelungen ist.
  Future<PayOutcome> payCash({
    required Order order,
    required List<({String lineId, int quantity})> units,
    required int dueCents,
    required int givenCents,
    required String staffId,
  }) async {
    if (_disposed ||
        !_loaded ||
        _client.state.value.phase != LinkPhase.online ||
        inDoubt(order.id)) {
      return PayBlocked(notStored: !_disposed && !_loaded && _loadFailed);
    }
    _busy.add(order.id);
    final record = HandheldPaymentRecord(
      receiptId: _uuid.v4(),
      commandId: _uuid.v4(),
      orderId: order.id,
      orderKind: order.kind,
      orderNumber: order.number,
      units: List.unmodifiable(units),
      dueCents: dueCents,
      givenCents: givenCents,
      staffId: staffId,
      sentAt: _now(),
      state: HandheldPaymentState.sent,
    );
    final id = record.receiptId;
    var unanswered = false;
    try {
      try {
        await _write(() => _store.insert(record));
      } on Object {
        // Nicht festgehalten: nicht senden.
        return const PayBlocked(notStored: true);
      }
      if (_disposed) {
        // Inzwischen abgebaut ("Neu scannen", die App geht): nicht senden.
        // Der Eintrag geht wieder weg; gesendet ist nichts. Lässt er sich
        // nicht löschen, klärt er sich nach dem Neustart über `ask` als
        // "nicht bezahlt".
        try {
          await _write(() => _store.remove(id));
        } on Object {
          // Siehe oben.
        }
        return const PayBlocked();
      }
      _records[id] = record;
      _inFlight.add(id);
      _publish();
      final answer = await _client.send(
        record.commandId,
        PayCash(
          orderId: record.orderId,
          units: [
            for (final u in record.units)
              PayUnit(lineId: u.lineId, quantity: u.quantity),
          ],
          givenCents: givenCents,
          expectDueCents: dueCents,
          receiptId: id,
        ),
      );
      if (answer == null) {
        unanswered = true;
        return PayNoAnswer(_paymentOf(record));
      }
      if (answer.ok) {
        return PayDone(await _settle(record, answer.data));
      }
      // Abgelehnt oder `failed`: Die Kassa hat nichts geschrieben.
      await _drop(id);
      return PayRefused(answer.refusal!, answer.data);
    } finally {
      _inFlight.remove(id);
      _busy.remove(order.id);
      // Keine Antwort: gleich auf derselben Verbindung nachfragen (die Kassa
      // bearbeitet das ask erst nach dem Auftrag).
      if (unanswered &&
          !_disposed &&
          _client.state.value.phase == LinkPhase.online) {
        unawaited(resolveDoubts());
      }
    }
  }

  /// Fragt für jede Zahlung im Zweifel mit `client.ask` nach: bekannt und ok
  /// heißt `paid`; bekannt und abgelehnt `notPaid`; unbekannt `notPaid`,
  /// wenn die Frage jünger als [paymentsStaleDoubt] ist, sonst (oder mit
  /// negativem Alter) `check`. Bleibt eine Frage ohne Antwort, wird bei
  /// stehender Verbindung nach `askEvery` wieder gefragt. Sendet nie die
  /// Zahlung selbst noch einmal.
  Future<void> resolveDoubts() {
    final run = _resolving.then((_) => _resolve());
    _resolving = run.catchError((Object _) {});
    return run;
  }

  Future<void> _resolve() async {
    var again = false;
    final waiting = [
      for (final r in _records.values)
        if (r.state == HandheldPaymentState.sent) r,
    ]..sort(_bySent);
    for (final r in waiting) {
      if (_disposed) return;
      final id = r.receiptId;
      if (_inFlight.contains(id) || !_stillSent(r)) continue;
      final result = await _client.ask(r.commandId);
      if (_disposed) return;
      if (result == null) {
        // Keine Antwort: bei stehender Verbindung bald wieder, sonst nach
        // dem nächsten Verbinden.
        again = true;
        break;
      }
      if (!_stillSent(r)) continue;
      final answer = result.answer;
      if (result.known && answer == null) {
        again = true;
        continue;
      }
      if (result.known && answer!.ok) {
        _tell(await _settle(r, answer.data));
        continue;
      }
      final HandheldPaymentState state;
      if (result.known) {
        state = HandheldPaymentState.notPaid;
      } else {
        // Alter unter 0: die Uhr des Telefons wurde zurückgestellt; wie alt
        // die Frage wirklich ist, weiß niemand. Sie gilt als alt (Spec 4b-2
        // 5.8 Punkt 5).
        final age = _now().difference(r.sentAt);
        state = age.isNegative || age > paymentsStaleDoubt
            ? HandheldPaymentState.check
            : HandheldPaymentState.notPaid;
      }
      _tell(await _setState(r, state));
    }
    if (again &&
        !_disposed &&
        _client.state.value.phase == LinkPhase.online &&
        _askTimer == null) {
      _askTimer = Timer(_askEvery, () {
        _askTimer = null;
        if (!_disposed) unawaited(resolveDoubts());
      });
    }
  }

  /// "Fertig" oder die Zeile über den Tischen: Der Eintrag ist weg. Eine
  /// Zahlung im Zweifel lässt sich nicht bestätigen; ohne Eintrag geschieht
  /// nichts.
  Future<void> acknowledge(String receiptId) async {
    final r = _records[receiptId];
    if (r == null || r.state == HandheldPaymentState.sent) return;
    await _drop(receiptId);
  }

  /// Hört auf, dem Client zuzuhören.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _askTimer?.cancel();
    _askTimer = null;
    _client.state.removeListener(_onClient);
    unawaited(_resolved.close());
  }

  // --- intern ---

  void _onClient() {
    if (_disposed) return;
    final phase = _client.state.value.phase;
    final was = _lastPhase;
    _lastPhase = phase;
    if (phase == LinkPhase.online && was != LinkPhase.online) {
      // Noch nicht geladen: jetzt noch einmal (das Laden klärt danach
      // selbst, was im Zweifel ist).
      unawaited(_loaded ? resolveDoubts() : tryLoad());
    }
  }

  bool _stillSent(HandheldPaymentRecord r) =>
      identical(_records[r.receiptId], r) &&
      r.state == HandheldPaymentState.sent;

  /// Die Kassa hat gebucht: `paid` mit ihrer Antwort.
  Future<HandheldPayment> _settle(
    HandheldPaymentRecord r,
    Map<String, dynamic> answer,
  ) => _setState(r, HandheldPaymentState.paid, answer: answer);

  /// Setzt den Stand im Speicher und dann in der Tabelle. Scheitert das
  /// Schreiben, bleibt der Stand im Speicher; nach einem Neustart ist die
  /// Zahlung dann wieder im Zweifel und klärt sich über `ask` noch einmal
  /// (gesendet wird nichts).
  Future<HandheldPayment> _setState(
    HandheldPaymentRecord r,
    HandheldPaymentState state, {
    Map<String, dynamic>? answer,
  }) async {
    final next = HandheldPaymentRecord(
      receiptId: r.receiptId,
      commandId: r.commandId,
      orderId: r.orderId,
      orderKind: r.orderKind,
      orderNumber: r.orderNumber,
      units: r.units,
      dueCents: r.dueCents,
      givenCents: r.givenCents,
      staffId: r.staffId,
      sentAt: r.sentAt,
      state: state,
      answer: answer,
    );
    _records[r.receiptId] = next;
    _publish();
    try {
      await _write(
        () => _store.setState(r.receiptId, state, answer: answer),
      );
    } on Object {
      // Siehe oben.
    }
    return _paymentOf(next);
  }

  /// Der Eintrag ist weg, im Speicher und in der Tabelle. Scheitert das
  /// Löschen, steht er nach einem Neustart wieder da (im Zweifel oder mit
  /// seiner Antwort); gesendet wird nichts.
  Future<void> _drop(String receiptId) async {
    _records.remove(receiptId);
    _publish();
    try {
      await _write(() => _store.remove(receiptId));
    } on Object {
      // Siehe oben.
    }
  }

  void _publish() {
    final list = [for (final r in _records.values) _paymentOf(r)]
      ..sort(
        (a, b) => a.sentAt.compareTo(b.sentAt) != 0
            ? a.sentAt.compareTo(b.sentAt)
            : a.receiptId.compareTo(b.receiptId),
      );
    _open.value = List.unmodifiable(list);
  }

  static int _bySent(HandheldPaymentRecord a, HandheldPaymentRecord b) {
    final c = a.sentAt.compareTo(b.sentAt);
    return c != 0 ? c : a.receiptId.compareTo(b.receiptId);
  }

  void _tell(HandheldPayment p) {
    if (_disposed || _resolved.isClosed) return;
    if (!_resolved.hasListener) {
      _unheard.add(p);
      return;
    }
    _resolved.add(p);
  }

  void _flushUnheard() {
    if (_disposed || _resolved.isClosed || _unheard.isEmpty) return;
    final waiting = [..._unheard];
    _unheard.clear();
    for (final p in waiting) {
      _resolved.add(p);
    }
  }

  /// Schreibt in der Reihenfolge der Aufrufe.
  Future<void> _write(Future<void> Function() job) {
    final run = _writes.then((_) => job());
    _writes = run.catchError((Object _) {});
    return run;
  }

  static HandheldPayment _paymentOf(HandheldPaymentRecord r) {
    final paid = r.state == HandheldPaymentState.paid;
    final a = paid ? r.answer ?? const <String, dynamic>{} : const {};
    T? read<T>(String key) {
      final v = a[key];
      return v is T ? v : null;
    }

    final mode = read<String>('mode');
    return HandheldPayment(
      receiptId: r.receiptId,
      orderId: r.orderId,
      staffId: r.staffId,
      orderKind: r.orderKind,
      orderNumber: r.orderNumber,
      dueCents: read<int>('totalCents') ?? r.dueCents,
      givenCents: read<int>('givenCents') ?? r.givenCents,
      sentAt: r.sentAt,
      state: r.state,
      number: read<int>('number'),
      changeCents: read<int>('changeCents'),
      publicToken: read<String>('publicToken'),
      mode: ReceiptMode.values.where((m) => m.name == mode).firstOrNull,
      printing: read<bool>('printing') ?? false,
      printer: read<bool>('printer') ?? false,
      orderOpen: read<bool>('orderOpen') ?? false,
    );
  }
}
