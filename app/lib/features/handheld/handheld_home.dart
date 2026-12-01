// Stufe 4b-1 (Spec 5.2, 5.3): die Wurzel der App am Handgerät. Sie steht
// statt Einrichtung, Anmeldung und Kassa, sobald die Rolle des Geräts
// "Handgerät" ist.

import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart' show translationRepositoryProvider;
import '../../domain/order.dart' show Order, OrderKind;
import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart' show LinkPhase;
import '../../remote/command.dart';
import '../../remote/mirror.dart' show MissingSlip;
import '../../remote/remote_providers.dart';
import '../../remote/secure_link.dart' show DeviceIdentity;
import '../../ui/kassa_logo.dart';
import '../../ui/ltr.dart' show nameIsolateIn;
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart' show UndoToastView;
import '../login/pin_screen.dart' show LoginLanguageButton;
import '../login/session.dart';
import 'connection_bar.dart';
import 'handheld_blocked_screens.dart';
import 'handheld_cash_screen.dart';
import 'handheld_commands.dart';
import 'handheld_drafts.dart' show DoubtResolved, HandheldDrafts, Placed;
import 'handheld_order_screen.dart';
import 'handheld_pay_choice.dart';
import 'handheld_paid_screen.dart';
import 'handheld_payments.dart' show HandheldPayment, HandheldPayments;
import 'handheld_pin_screen.dart';
import 'handheld_scan_screen.dart';
import 'handheld_settlement_screen.dart';
import 'handheld_tables_screen.dart';
import 'link_status.dart';

/// Wurzel des Handgeräts. Zeigt je nach Phase und Anmeldung: Verbinden
/// (`handheld-connecting`, bis der erste Stand der Kassa da ist), die PIN
/// (`handheld-pin`), die Tische (`handheld-tables`) und nach einem Tipp auf
/// einen Tisch die Bestellung (`handheld-order`, [HandheldOrderScreen]). Wer
/// angemeldet ist, sagt die Kassa ([clientStateProvider]); die Wurzel
/// übernimmt die Person in [sessionProvider] (für "Alle" / "Meine"). Das
/// Wörterbuch der Speisekarte aus dem Stand schreibt sie bei jeder Änderung
/// in die eigene Tabelle (für [menuTextProvider]).
///
/// Unten über Tischen und Bestellung steht ein Hinweis der Wurzel
/// (`hh-toast`): nach "Tisch übergeben" "Tisch 5 gehört jetzt Ben." mit
/// "Rückgängig" (sieben Sekunden; schickt `HandBackOrder` über sendOnce),
/// und wenn die Kassa meldet, dass eine Zwischenrechnung nicht gedruckt
/// wurde (`notice interimFailed`), "Zwischenrechnung für Tisch 5 wurde
/// nicht gedruckt." mit einem kurzen Brummen.
///
/// Ohne Verbindung (Task 15): Über Tischen und Bestellung steht nach einer
/// Sekunde der rote Balken ([ConnectionBar]); das Gerät sucht still weiter.
/// Ohne Anmeldung steht nach zehn Sekunden "Kassa nicht gefunden"
/// ([HandheldNotFoundView]). Entfernt oder unbekannt:
/// [HandheldRemovedScreen]; eine andere Version: [HandheldVersionScreen].
/// Klärt sich ein "Bestellen" ohne Antwort, sagt die Wurzel es einmal:
/// "Tisch 5: bestellt." oder "Tisch 5 ist noch nicht bestellt. …", bei
/// einem alten Zweifel, den die Kassa nicht mehr kennt, "Bitte an der Kassa
/// nachsehen, ob Tisch 5 bestellt ist." (ist niemand angemeldet, nach der
/// Anmeldung). Beendet die Kassa die Anmeldung
/// (nicht das Gerät selbst), steht an der PIN "Bitte neu anmelden.".
///
/// Zahlen (Stufe 4b-2a): "Alles" und "Weiter" in der Bestellung führen zu
/// "Bar" ([HandheldCashScreen], `hh-cash`) mit den gewählten Stück und ihrer
/// Summe; "Zurück" führt wieder zur Bestellung. Bucht die Kassa, steht
/// "Bezahlt" ([HandheldPaidScreen], `hh-paid`), bis "Fertig": Die Zahlung
/// ist damit bestätigt; ist an der Bestellung noch etwas offen, geht es zu
/// "Getrennt" mit dem Rest, sonst zu den Tischen mit "Tisch 5: bezahlt."
/// (`hh-paid-toast`; gilt "Nach jeder Bestellung abmelden", zur PIN). Sagt
/// die Kassa ab, weil sich der Tisch geändert hat (oder er zu ist, jemand
/// anderem gehört, gesperrt ist), geht es mit dem Satz zur Bestellung; ohne
/// Antwort zu den Tischen (die Zahlung ist im Zweifel).
///
/// Im Zweifel (Spec 5.2): Über den Tischen steht je Zahlung eine Zeile
/// ([HandheldTablesScreen]); "Beleg zeigen" öffnet "Bezahlt" für diese
/// Zahlung, "Fertig" bestätigt sie (zu den Tischen, nie zu "Getrennt").
/// Klärt sich eine Zahlung der angemeldeten Person, brummt das Gerät einmal
/// kurz, wie bei "Küchenbon fehlt".
///
/// Meine Abrechnung (Stufe 4b-2a, Task 13): Ein Tipp auf den eigenen Namen
/// im Kopf der Tische (`hh-me`) öffnet [HandheldSettlementScreen]
/// (`hh-settlement`); "Zurück" führt wieder zu den Tischen. Abgemeldet geht
/// es wie sonst zur PIN.
class HandheldHome extends ConsumerStatefulWidget {
  const HandheldHome({super.key});

  @override
  ConsumerState<HandheldHome> createState() => _HandheldHomeState();
}

class _HandheldHomeState extends ConsumerState<HandheldHome> {
  /// Der Tisch (oder die Theke), der gerade offen ist.
  HandheldTarget? _target;

  /// "Bar" für diese Stück der Bestellung an [_target].
  ({Order order, HandheldPayUnits units, int dueCents})? _cash;

  /// "Bezahlt" für diese Zahlung an [_target], bis "Fertig".
  HandheldPayment? _paid;

  /// [_paid] kam aus "Beleg zeigen" über den Tischen (eine Zahlung, die sich
  /// erst später geklärt hat): Das Handgerät lässt dann nie selbst drucken.
  bool _paidLate = false;

  /// "Meine Abrechnung" steht statt der Tische.
  bool _settlement = false;

  /// Die Bestellung, die als Nächstes entsteht, beginnt bei "Getrennt" (nach
  /// "Fertig" mit Rest).
  bool _splitNext = false;

  /// Der Satz, mit dem die Bestellung, die als Nächstes entsteht, beginnt
  /// (eine Absage auf "Bar").
  String? _orderMessage;

  /// Der Schlüssel des kurzen Satzes über den Tischen: `hh-placed` nach
  /// "Bestellen", `hh-paid-toast` nach "Fertig" auf "Bezahlt".
  Key _placedKey = const Key('hh-placed');

  /// "Tisch 5: bestellt." für die Tische, nach "Bestellen".
  String? _placed;

  /// Die fehlenden Küchenbons, die das Gerät schon kennt (für das Brummen);
  /// null, solange niemand angemeldet ist. Steht hier über den Tischen und
  /// der Bestellung, damit ein Bon auch brummt, während ein Tisch offen ist.
  Set<String>? _knownSlips;

  static Set<String> _slipIds(List<MissingSlip>? slips) => {
    for (final s in slips ?? const <MissingSlip>[]) s.slipId,
  };

  /// Der Hinweis unten (mit "Rückgängig", wenn [onUndo]).
  ({String message, VoidCallback? onUndo})? _toast;
  Timer? _toastTimer;

  /// Der Hinweis unten ist der Satz zu einem geklärten Zweifel
  /// ([_onResolved]); nur er weicht dem nächsten "bestellt."
  bool _toastFromDoubt = false;

  /// "Rückgängig" ist unterwegs.
  bool _undoing = false;
  StreamSubscription<HandheldNotice>? _notices;
  StreamSubscription<DoubtResolved>? _resolved;
  HandheldDrafts? _resolvedOf;
  StreamSubscription<HandheldPayment>? _payResolved;
  HandheldPayments? _payResolvedOf;

  /// Der Satz zu einem geklärten Zweifel, der auf die Anmeldung wartet.
  String? _afterLogin;

  /// Das Gerät selbst hat abgemeldet ("Abmelden", nach dem Bestellen).
  bool _selfLogout = false;

  /// Die Kassa hat die Anmeldung beendet: "Bitte neu anmelden." an der PIN.
  bool _signInAgain = false;

  /// Entfernt, unbekannt oder andere Version: gilt, bis die Verbindung
  /// wieder steht.
  LinkPhase? _blockedBy;

  /// Meldet ab; die Kassa erfährt es. "Neu" bleibt an diesem Gerät.
  void _logout() {
    _selfLogout = true;
    ref.read(handheldClientProvider).logout();
  }

  /// "Noch einmal suchen" und "Noch einmal versuchen": sofort.
  void _retry() => ref.read(handheldClientProvider).searchAgain();

  /// "Neu scannen": die Kamera. Ein neuer Code ersetzt Kennung, Schlüssel und
  /// Adresse der Kassa (der Bildschirm schreibt sie); danach entsteht der
  /// Client neu und verbindet sich mit Kennung und Adresse aus dem Code.
  /// "Neu" entsteht dabei auch neu und liest seine Plätze samt gemerkten
  /// Aufträgen aus der Datenbank; gesendet wird nichts, ein Zweifel klärt
  /// sich nur über `ask`. Ohne neuen Code ("Zurück") bleibt der Client, wie
  /// er ist: wer angemeldet ist, bleibt es (Spec 4b-2 5.8 Punkt 6).
  Future<void> _rescan() async {
    final store = ref.read(identityStoreProvider);
    // Vorher lesen: ein neuer Code schreibt erst nach dem Scannen.
    final before = store.read().then<DeviceIdentity?>(
      (id) => id,
      onError: (Object _) => null,
    );
    await Navigator.of(context).push(handheldScanRoute(context));
    if (!mounted) return;
    DeviceIdentity? after;
    try {
      after = await store.read();
    } on Object {
      after = null;
    }
    final old = await before;
    if (!mounted) return;
    // Jede neue Kopplung hat eine neue Installation.
    if (after?.deviceId == old?.deviceId &&
        after?.installId == old?.installId) {
      return;
    }
    ref.invalidate(handheldClientProvider);
  }

  /// Hört auf geklärte Zweifel ([HandheldDrafts.resolved]), einmal je
  /// "Neu".
  void _listenResolved() {
    final drafts = ref.read(handheldDraftsProvider);
    if (identical(drafts, _resolvedOf)) return;
    _resolvedOf = drafts;
    unawaited(_resolved?.cancel());
    _resolved = drafts.resolved.listen(_onResolved);
  }

  /// Hört auf geklärte Zahlungen ([HandheldPayments.resolved]), einmal je
  /// Zahlungen.
  void _listenPayments() {
    final payments = ref.read(handheldPaymentsProvider);
    if (identical(payments, _payResolvedOf)) return;
    _payResolvedOf = payments;
    unawaited(_payResolved?.cancel());
    _payResolved = payments.resolved.listen(_onPaymentResolved);
  }

  /// Eine Zahlung im Zweifel ist geklärt (gebucht, nicht gebucht oder "an
  /// der Kassa nachsehen"): Ist die Person angemeldet, die kassiert hat,
  /// brummt das Gerät einmal kurz; die Zeile über den Tischen sagt den Rest.
  void _onPaymentResolved(HandheldPayment p) {
    if (!mounted) return;
    final staff = ref.read(clientStateProvider).staff;
    if (staff == null || staff.id != p.staffId) return;
    unawaited(HapticFeedback.vibrate());
  }

  /// Ein "Bestellen" ohne Antwort ist geklärt. Ist die Bestellung dieses
  /// Platzes offen und die Runde angekommen, geht es wie nach "Bestellen"
  /// zu den Tischen; sonst steht der Satz unten. Ohne Anmeldung wartet er.
  void _onResolved(DoubtResolved r) {
    if (!mounted) return;
    final l = L10n.of(context);
    final staff = ref.read(clientStateProvider).staff;
    final kind = _kindOf(r.data['kind']);
    final number = r.data['number'], orderId = r.data['orderId'];
    if (r.placed &&
        staff != null &&
        _target?.place == r.place &&
        kind != null &&
        number is int &&
        orderId is String) {
      _onPlaced(Placed(orderId, kind, number));
      return;
    }
    final name = _nameOf(l, r);
    final message = r.placed
        ? l.handheldPlaced(name)
        : r.stale
        ? l.handheldCheckIfPlaced(name)
        : l.handheldNotPlacedYet(name);
    if (staff == null) {
      _afterLogin = message;
      return;
    }
    _showToast(message, fromDoubt: true);
  }

  static OrderKind? _kindOf(Object? wire) {
    if (wire is! String) return null;
    try {
      return OrderKind.fromWire(wire);
    } on Object {
      return null;
    }
  }

  /// "Tisch 5", "Theke 3" oder "Bestellung an der Theke" für den Platz.
  String _nameOf(L10n l, DoubtResolved r) {
    final kind = _kindOf(r.data['kind']), number = r.data['number'];
    if (kind != null && number is int) {
      return handheldPlaceName(l, kind, number);
    }
    final place = r.place;
    if (place.startsWith('table:')) {
      final n = int.tryParse(place.substring('table:'.length));
      if (n != null) return l.tablesTable(n);
    }
    if (place.startsWith('order:')) {
      final id = place.substring('order:'.length);
      final o = ref
          .read(mirrorProvider)
          ?.orders
          .where((o) => o.id == id)
          .firstOrNull;
      if (o != null) return handheldPlaceName(l, o.kind, o.number);
    }
    return l.handheldCounterNew;
  }

  void _showToast(
    String message, {
    VoidCallback? onUndo,
    bool fromDoubt = false,
  }) {
    _toastTimer?.cancel();
    setState(() {
      _undoing = false;
      _toast = (message: message, onUndo: onUndo);
      _toastFromDoubt = fromDoubt;
    });
    _toastTimer = Timer(KassaTokens.snackStay, () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _hideToast() {
    _toastTimer?.cancel();
    _toastTimer = null;
    _toast = null;
    _toastFromDoubt = false;
    _undoing = false;
  }

  /// Die Kassa hat übergeben: "Tisch 5 gehört jetzt Ben." mit "Rückgängig".
  void _onHandedOver(HandheldHandOver h) {
    if (!mounted) return;
    final l = L10n.of(context);
    _showToast(
      l.handOverDone(h.placeName, nameIsolateIn(context, h.toName)),
      onUndo: () => unawaited(_handBack(h)),
    );
  }

  /// "Rückgängig" nach dem Übergeben: einmal senden; die Kassa gibt nur
  /// zurück, wenn die Bestellung noch bei der Person ist, die sie bekam.
  Future<void> _handBack(HandheldHandOver h) async {
    if (_undoing) return;
    final l = L10n.of(context);
    _toastTimer?.cancel();
    setState(() => _undoing = true);
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(
        ref,
        HandBackOrder(
          orderId: h.orderId,
          backStaffId: h.fromId,
          backStaffName: h.fromName,
        ),
      );
    } on Object {
      answer = null;
    }
    if (!mounted) return;
    if (answer != null && answer.ok) {
      setState(_hideToast);
      return;
    }
    _showToast(
      answer == null
          ? l.handheldNoAnswer
          : refusalText(
              l,
              answer.refusal!,
              place: h.placeName,
              data: answer.data,
              person: (n) => nameIsolateIn(context, n),
            ),
    );
  }

  /// Eine Meldung der Kassa: die Zwischenrechnung wurde nicht gedruckt.
  void _onNotice(HandheldNotice n) {
    if (!mounted || n.kind != 'interimFailed') return;
    if (ref.read(clientStateProvider).staff == null) return;
    final l = L10n.of(context);
    final order = ref
        .read(mirrorProvider)
        ?.orders
        .where((o) => o.id == n.orderId)
        .firstOrNull;
    unawaited(HapticFeedback.vibrate());
    _showToast(
      order == null
          ? l.orderInterimFailed
          : l.handheldInterimFailed(
              handheldPlaceName(l, order.kind, order.number),
            ),
    );
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    unawaited(_notices?.cancel());
    unawaited(_resolved?.cancel());
    unawaited(_payResolved?.cancel());
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _notices = ref.read(handheldNoticesProvider).stream.listen(_onNotice);
    // "Neu" erst lesen, wenn der Client verbunden ist: Der Client lädt "Neu"
    // selbst vor dem Start (ein früheres Lesen hier ginge diesem Laden vor).
    ref.listenManual(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
      (_, online) {
        if (online) {
          _listenResolved();
          _listenPayments();
        }
      },
      fireImmediately: true,
    );
    // Das Wörterbuch der Kassa ersetzt das eigene, damit die Namen der
    // Speisekarte in der Sprache des Geräts stehen.
    ref.listenManual(mirrorProvider.select((m) => m?.dictionary), (_, d) {
      if (d == null) return;
      unawaited(
        ref
            .read(translationRepositoryProvider)
            .replaceAll(d)
            .catchError((Object _) {}),
      );
    }, fireImmediately: true);
  }

  /// Die Kassa hat die Runde gespeichert: zurück zu den Tischen mit "Tisch
  /// 5: bestellt."; gilt "Nach jeder Bestellung abmelden", zur PIN. Steht
  /// unten noch der Satz zu einem geklärten Zweifel (etwa "… ist noch nicht
  /// bestellt."), ist er damit überholt und geht weg; jeder andere Hinweis
  /// bleibt seine Zeit stehen.
  void _onPlaced(Placed p) {
    final l = L10n.of(context);
    final logout =
        ref.read(mirrorProvider)?.config.logoutAfterOrder ?? false;
    setState(() {
      if (_toast != null && _toastFromDoubt) _hideToast();
      _target = null;
      _cash = null;
      _paid = null;
      _placedKey = const Key('hh-placed');
      _placed = logout
          ? null
          : l.handheldPlaced(handheldPlaceName(l, p.kind, p.number));
    });
    if (logout) _logout();
  }

  /// "Fertig" auf "Bezahlt": Die Zahlung ist bestätigt. Ist an der
  /// Bestellung noch etwas offen (sagt die Kassa, und der Stand zeigt es),
  /// geht es zu "Getrennt" mit dem Rest; sonst zu den Tischen mit "Tisch 5:
  /// bezahlt.", oder, wenn "Nach jeder Bestellung abmelden" gilt, zur PIN.
  /// Kam "Bezahlt" aus einer Zeile über den Tischen (kein Tisch offen), geht
  /// es immer zu den Tischen.
  void _onPaidDone(HandheldPayment p) {
    unawaited(
      ref
          .read(handheldPaymentsProvider)
          .acknowledge(p.receiptId)
          .catchError((Object _) {}),
    );
    final l = L10n.of(context);
    final mirror = ref.read(mirrorProvider);
    final order = mirror?.orders.where((o) => o.id == p.orderId).firstOrNull;
    if (_target != null && p.orderOpen && order != null && order.hasOpen) {
      setState(() {
        _paid = null;
        _cash = null;
        _splitNext = true;
        _orderMessage = null;
      });
      return;
    }
    final logout = mirror?.config.logoutAfterOrder ?? false;
    setState(() {
      _target = null;
      _cash = null;
      _paid = null;
      _placedKey = const Key('hh-paid-toast');
      _placed = logout
          ? null
          : l.handheldPaidDone(
              handheldPlaceName(l, p.orderKind, p.orderNumber),
            );
    });
    if (logout) _logout();
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    // Die Person der Kassa gilt am Gerät; abgemeldet (auch von der Kassa
    // aus): zurück zur PIN.
    ref.listen(clientStateProvider.select((s) => s.staff), (before, staff) {
      ref.read(sessionProvider.notifier).adopt(staff);
      if (staff != null) {
        _signInAgain = false;
        _selfLogout = false;
        // Ein Zweifel, der sich vor der Anmeldung geklärt hat.
        final note = _afterLogin;
        _afterLogin = null;
        if (note != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showToast(note, fromDoubt: true);
          });
        }
      }
      if (staff == null) {
        // Nicht das Gerät hat abgemeldet: die Kassa (Neustart, Person
        // gelöscht).
        if (before != null) _signInAgain = !_selfLogout;
        _selfLogout = false;
        _knownSlips = null;
        _placed = null;
        _splitNext = false;
        _orderMessage = null;
        if (_target != null ||
            _toast != null ||
            _paid != null ||
            _settlement) {
          setState(() {
            _target = null;
            _cash = null;
            _paid = null;
            _settlement = false;
            _hideToast();
          });
        }
      }
    });
    // Ein Küchenbon fehlt neu, während jemand angemeldet ist: einmal kurz
    // brummen (der Kellner steht nicht bei der Kassa). Was beim Anmelden
    // schon fehlt, brummt nicht.
    ref.listen(mirrorProvider.select((m) => m?.missingSlips), (_, next) {
      final known = _knownSlips;
      if (known == null) return;
      final ids = _slipIds(next);
      _knownSlips = ids;
      if (ids.difference(known).isNotEmpty) {
        unawaited(HapticFeedback.vibrate());
      }
    });
    // Bis der erste Stand der Kassa da ist: Verbinden.
    final hasMirror = ref.watch(mirrorProvider.select((m) => m != null));
    final staff = ref.watch(clientStateProvider.select((s) => s.staff));
    if (staff == null) {
      _knownSlips = null;
    } else {
      _knownSlips ??= _slipIds(ref.read(mirrorProvider)?.missingSlips);
    }
    final target = _target;
    final instant = MediaQuery.disableAnimationsOf(context);
    final duration = instant ? Duration.zero : KassaTokens.motionFade;
    // Beide Fristen laufen ab dem Start, auch solange niemand sie zeigt.
    ref.watch(handheldOfflineProvider);
    final notFound = ref.watch(handheldNotFoundProvider);
    final phase = ref.watch(clientStateProvider.select((s) => s.phase));
    // Ausgesperrt bleibt ausgesperrt, bis die Verbindung wieder steht (auch
    // während "Noch einmal versuchen" läuft).
    switch (phase) {
      case LinkPhase.removed ||
          LinkPhase.unknownDevice ||
          LinkPhase.versionMismatch:
        _blockedBy = phase;
      case LinkPhase.online:
        _blockedBy = null;
      case LinkPhase.connecting || LinkPhase.offline || LinkPhase.notFound:
        break;
    }
    final blocked = _blockedBy;
    if (blocked == LinkPhase.removed || blocked == LinkPhase.unknownDevice) {
      return HandheldRemovedScreen(
        onRetry: _retry,
        onRescan: () => unawaited(_rescan()),
      );
    }
    if (blocked == LinkPhase.versionMismatch) {
      return HandheldVersionScreen(
        version:
            ref.watch(clientStateProvider.select((s) => s.requiredApp)) ?? '',
        onRetry: _retry,
      );
    }
    if (!hasMirror || staff == null) {
      // Verbinden und PIN: der Zustand der Verbindung steht oben fest (mit
      // der PIN daneben die Sprachtaste wie an der Kassa).
      return Scaffold(
        backgroundColor: c.ground,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXxl,
                  KassaTokens.spaceMd,
                  KassaTokens.spaceMd,
                  0,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: KassaTokens.handheldMinTap,
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: LinkStatus(),
                        ),
                      ),
                      if (hasMirror) ...[
                        const SizedBox(width: KassaTokens.spaceMd),
                        const LoginLanguageButton(
                          height: KassaTokens.handheldMinTap,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: duration,
                  // "Kassa nicht gefunden" nur ohne Anmeldung.
                  child: notFound
                      ? HandheldNotFoundView(
                          onSearchAgain: _retry,
                          onRescan: () => unawaited(_rescan()),
                        )
                      : hasMirror
                      ? HandheldPinScreen(
                          key: const Key('handheld-pin'),
                          signInAgain: _signInAgain,
                        )
                      : const _Connecting(key: Key('handheld-connecting')),
                ),
              ),
            ],
          ),
        ),
      );
    }
    // Der Satz geht genau einmal an die Tische, die jetzt entstehen; nie an
    // eine spätere Anmeldung oder nach einem neuen Verbinden.
    final placed = target == null ? _placed : null;
    _placed = null;
    final t = _toast;
    final toast = t == null
        ? null
        // Ein Hinweis ohne "Rückgängig" lässt jeden Tipp durch.
        : IgnorePointer(
            ignoring: t.onUndo == null,
            child: UndoToastView(
              key: const Key('hh-toast'),
              message: _undoing ? L10n.of(context).handheldSending : t.message,
              onUndo: _undoing ? null : t.onUndo,
              undoTapSize: KassaTokens.handheldMinTap,
            ),
          );
    final cash = _cash;
    final paid = _paid;
    // Beide gelten nur für die Bestellung, die jetzt entsteht.
    final splitNext = _splitNext, orderMessage = _orderMessage;
    if (target != null && cash == null && paid == null) {
      _splitNext = false;
      _orderMessage = null;
    }
    // "Bezahlt" auch ohne offenen Tisch: aus der Zeile über den Tischen.
    final Widget body = paid != null
        ? HandheldPaidScreen(
            key: const Key('hh-paid'),
            payment: paid,
            autoPrint: !_paidLate,
            onDone: () => _onPaidDone(paid),
          )
        : target != null && cash != null
        ? HandheldCashScreen(
            key: const Key('hh-cash'),
            order: cash.order,
            units: cash.units,
            dueCents: cash.dueCents,
            onBack: () => setState(() => _cash = null),
            onPaid: (p) => setState(() {
              _paid = p;
              _paidLate = false;
              _cash = null;
            }),
            onRefused: (message) => setState(() {
              _cash = null;
              _orderMessage = message;
            }),
            onNoAnswer: () => setState(() {
              _target = null;
              _cash = null;
            }),
          )
        : target != null
        ? HandheldOrderScreen(
            key: const Key('handheld-order'),
            target: target,
            startInSplit: splitNext,
            message: orderMessage,
            onTables: () => setState(() {
              _target = null;
              _cash = null;
            }),
            onPlaced: _onPlaced,
            onMoved: (next) => setState(() => _target = next),
            onHandedOver: _onHandedOver,
            onPay: (order, units, dueCents) => setState(
              () => _cash = (order: order, units: units, dueCents: dueCents),
            ),
            toast: toast,
          )
        : _settlement
        ? HandheldSettlementScreen(
            onBack: () => setState(() => _settlement = false),
          )
        : HandheldTablesScreen(
            key: const Key('handheld-tables'),
            placed: placed,
            placedKey: _placedKey,
            toast: toast,
            onLogout: _logout,
            onMe: () => setState(() {
              _settlement = true;
              _placed = null;
            }),
            onShowPaid: (p) => setState(() {
              _paid = p;
              _paidLate = true;
              _placed = null;
            }),
            onOpen: (t) => setState(() {
              _target = t;
              _cash = null;
              _paid = null;
              _placed = null;
            }),
          );
    return Scaffold(
      backgroundColor: c.ground,
      body: SafeArea(
        // Ohne Verbindung oben der rote Balken; mit Verbindung nimmt er
        // keinen Platz ein.
        // Ein eigener Schlüssel: die Bestellung und die Tische übernehmen
        // nichts vom Bildschirm der PIN (kein Überblenden).
        child: Column(
          key: const ValueKey('hh-signed-in'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ConnectionBar(),
            Expanded(
              child: AnimatedSwitcher(duration: duration, child: body),
            ),
          ],
        ),
      ),
    );
  }
}

/// Der Name aus Task 10, als "Bar" noch ein Platzhalter war: Tests lesen
/// über ihn [HandheldCashScreen.order], [HandheldCashScreen.units] und
/// [HandheldCashScreen.dueCents].
typedef HandheldCashPlaceholder = HandheldCashScreen;

/// Name des Betriebs und Nummer des Geräts, groß in der Mitte.
class _Identity extends ConsumerWidget {
  const _Identity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final state = ref.watch(clientStateProvider);
    final saved = ref.watch(handheldLinkProvider).value;
    final name = state.registerName ?? saved?.name;
    final number = state.number ?? saved?.number;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const KassaLogo(size: 56),
        const SizedBox(height: KassaTokens.spaceXxl),
        if (name != null)
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.headlineLarge!.copyWith(fontSize: 28),
          ),
        if (number != null) ...[
          const SizedBox(height: KassaTokens.spaceXs),
          Text(
            L10n.of(context).handheldNumber(number),
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.ink2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

/// Name und Nummer in der Mitte, bis der erste Stand da ist.
class _Connecting extends StatelessWidget {
  const _Connecting({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(KassaTokens.spaceHuge),
        child: _Identity(),
      ),
    );
  }
}
