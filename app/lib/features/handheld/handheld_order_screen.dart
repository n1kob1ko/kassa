// Stufe 4b-1 (Spec 5.3, 5.5): die Bestellung am Handgerät, hochkant. Oben
// "Zurück", der Platz und "Mehr", darunter die Reiter "Karte" und "Bestellt
// (n)", unten immer der Balken mit "Bestellen". Alles kommt aus dem Stand
// der Kassa; "Neu" liegt in HandheldDrafts. "Bestellen" geht nur über
// HandheldDrafts.place, jeder andere Auftrag (Stornieren, Gang abrufen,
// Mehr) nur über sendOnce: einmal je Tipp, nie von selbst noch einmal.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cart.dart';
import '../../domain/catalog.dart';
import '../../domain/order.dart';
import '../../domain/staff.dart';
import '../../domain/table_access.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart' show LinkPhase;
import '../../remote/command.dart';
import '../../remote/mirror.dart';
import '../../remote/remote_providers.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart' show UndoToastView;
import 'connection_bar.dart';
import 'handheld_cancel_sheet.dart';
import 'handheld_commands.dart';
import 'handheld_drafts.dart';
import 'handheld_menu_tab.dart';
import 'handheld_modifier_screen.dart';
import 'handheld_more_sheet.dart';
import 'handheld_new_sheet.dart';
import 'handheld_order_bar.dart';
import 'handheld_paid_line.dart';
import 'handheld_ordered_tab.dart';
import 'handheld_pay_choice.dart';
import 'handheld_split_screen.dart';
import 'handheld_tables_screen.dart' show HandheldTarget;

/// Eine Übergabe, die die Kassa ausgeführt hat: die Bestellung, ihr Name
/// ("Tisch 5"), an wen sie ging und von wem sie kam (für "Rückgängig").
typedef HandheldHandOver = ({
  String orderId,
  String placeName,
  String toName,
  String fromId,
  String fromName,
});

/// Die Bestellung an [target]. "Zurück" (`handheld-order-back`, auch die
/// Zurück-Geste) ruft [onTables]. Reiter: "Karte" (`hh-tab-menu`) und
/// "Bestellt (n)" (`hh-tab-ordered`, [HandheldOrderedTab]). Hat die Kassa
/// die Runde gespeichert, ruft der Bildschirm [onPlaced] (ohne:
/// [onTables]).
///
/// Im Kopf steht "Mehr" (`hh-more`, [HandheldMoreSheet]), sobald an diesem
/// Platz etwas bestellt ist. Ein Tipp auf eine bestellte Zeile mit Offenem
/// öffnet "Stornieren" ([HandheldCancelSheet]), außer "Stornieren nur Chef"
/// gilt und die Person ist kein Chef. Ist die Bestellung gesperrt
/// (Kartenzahlung offen), steht unter den Reitern der Satz der Kassa
/// (`hh-locked`), und "Gang abrufen", "Stornieren" und "Mehr" nehmen keinen
/// Tipp.
///
/// Hat die Kassa den Tisch gewechselt, ruft der Bildschirm [onMoved] mit dem
/// neuen Platz; hat sie übergeben, [onHandedOver] (auch wenn der Bildschirm
/// schon weg ist). Ist die Bestellung, mit der er geöffnet wurde, zu Ende
/// oder darf die Person sie nicht mehr öffnen, und liegt unter "Neu" nichts,
/// geht er von selbst zu den Tischen ([onTables]). [toast] (etwa "Tisch 5
/// gehört jetzt Ben." mit "Rückgängig") steht unten über dem Balken.
///
/// Ohne Verbindung (Task 15): Artikel gehen weiter in "Neu"; "Bestellen"
/// ist gesperrt und sagt nach einer Sekunde "Noch nicht in der Küche. Warte
/// auf die Kassa …"; Stornieren, Gang abrufen und "Mehr" starten nichts
/// (ein offenes Blatt dazu schließt sich). Karte und Bestelltes sind
/// abgeblendet. Ist "Bestellen" ohne Antwort geblieben (im Zweifel), steht
/// über der Taste "Ob die Bestellung angekommen ist, zeigt sich, sobald die
/// Kassa antwortet.", und "Neu" nimmt keinen Tipp, bis die Kassa es sagt.
///
/// Zahlen (Stufe 4b-2a, Spec 5.1): Ist "Neu" leer und an der Bestellung etwas
/// offen, zeigt der Balken "Zahlen" (`hh-pay`) mit dem offenen Betrag.
/// "Zahlen" ist gesperrt, mit dem Satz über dem Balken, wenn die Bestellung
/// gesperrt ist (Kartenzahlung), die Person den Tisch nicht öffnen darf oder
/// die Summe 0 oder darunter ist ("Bitte an der Kassa kassieren."); ohne
/// Satz, solange an ihr eine Zahlung dieses Geräts im Zweifel ist. Ein Tipp
/// führt zur Wahl "Alles" oder "Getrennt" ([HandheldPayChoice]); bei genau
/// einem offenen Stück gleich weiter. "Getrennt" ist [HandheldSplitScreen].
/// "Alles" und "Weiter" rufen [onPay] mit den Stück in der Reihenfolge der
/// Bestellung und ihrer Summe, gerechnet wie an der Kassa. Ist währenddessen
/// nichts mehr offen (an der Kassa bezahlt), geht es zu den Tischen.
///
/// Mit [startInSplit] beginnt der Bildschirm bei "Getrennt" (nach "Fertig"
/// auf "Bezahlt", wenn noch etwas offen ist); mit [message] steht zu Beginn
/// dieser Satz über dem Balken (eine Absage auf "Bar", etwa "Der Tisch hat
/// sich geändert.").
class HandheldOrderScreen extends ConsumerStatefulWidget {
  const HandheldOrderScreen({
    super.key,
    required this.target,
    required this.onTables,
    this.onPlaced,
    this.onMoved,
    this.onHandedOver,
    this.toast,
    this.onPay,
    this.startInSplit = false,
    this.message,
  });

  final HandheldTarget target;
  final VoidCallback onTables;
  final ValueChanged<Placed>? onPlaced;
  final ValueChanged<HandheldTarget>? onMoved;
  final ValueChanged<HandheldHandOver>? onHandedOver;
  final Widget? toast;
  final void Function(Order order, HandheldPayUnits units, int dueCents)?
  onPay;
  final bool startInSplit;
  final String? message;

  @override
  ConsumerState<HandheldOrderScreen> createState() =>
      _HandheldOrderScreenState();
}

enum _Tab { menu, ordered }

/// Ein Auftrag außer "Bestellen", der gerade unterwegs ist.
enum _Busy { course, cancel, interim, move, handOver }

/// Wo das Zahlen steht: die Wahl "Alles" oder "Getrennt", oder "Getrennt".
enum _PayStep { choice, split }

class _HandheldOrderScreenState extends ConsumerState<HandheldOrderScreen> {
  _Tab _tab = _Tab.menu;
  bool _sheetOpen = false;

  /// Der Artikel, dessen Extras gerade gewählt werden.
  Item? _building;

  /// "Bestellen" ist unterwegs: die Taste nimmt keinen Tipp.
  bool _sending = false;

  /// Der Satz zur letzten Ablehnung.
  String? _message;

  /// "… entfernt." mit "Rückgängig": "Neu" davor und danach.
  ({String message, Cart before, Cart after})? _undo;
  Timer? _undoTimer;

  /// Die bestellte Zeile, deren Blatt "Stornieren" offen ist.
  String? _cancelLineId;

  /// Das Blatt "Mehr" ist offen.
  bool _moreOpen = false;

  /// Ein Auftrag außer "Bestellen" ist unterwegs: keine Taste nimmt einen
  /// zweiten Tipp.
  _Busy? _busy;

  /// Ein kurzer Hinweis ("2. Gang abgerufen", "Zwischenrechnung für Tisch 5
  /// wird an der Kassa gedruckt.").
  String? _note;
  Timer? _noteTimer;

  /// Die Bestellung, mit der der Bildschirm geöffnet wurde (oder an die er
  /// mit dem Tisch gewechselt ist).
  String? _orderId;

  /// Der Bildschirm geht schon zu den Tischen.
  bool _leaving = false;

  /// Zahlen ist offen ([HandheldPayChoice] oder [HandheldSplitScreen]).
  _PayStep? _payStep;

  /// Ein Satz auf der Wahl, etwa "Der Tisch hat sich geändert.", wenn ein
  /// Tipp auf "Alles" zu einem älteren Stand gehörte.
  String? _payNote;

  String get _place => widget.target.place;

  HandheldDrafts get _drafts => ref.read(handheldDraftsProvider);

  @override
  void initState() {
    super.initState();
    _orderId = widget.target.orderId;
    if (widget.startInSplit) _payStep = _PayStep.split;
    _message = widget.message;
  }

  @override
  void didUpdateWidget(HandheldOrderScreen old) {
    super.didUpdateWidget(old);
    if (widget.target.orderId != null) _orderId = widget.target.orderId;
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    _noteTimer?.cancel();
    super.dispose();
  }

  void _showNote(String note) {
    _noteTimer?.cancel();
    _note = note;
    _noteTimer = Timer(KassaTokens.snackStay, () {
      if (mounted) setState(() => _note = null);
    });
  }

  void _closeSheets() {
    _sheetOpen = false;
    _cancelLineId = null;
    _moreOpen = false;
  }

  /// Schickt [command] einmal ([sendOnce]) und zeigt die Antwort: ok ruft
  /// [onOk] (auch wenn der Bildschirm inzwischen weg ist, wenn [always]);
  /// eine Ablehnung oder keine Antwort steht als Satz über dem Balken.
  Future<void> _command(
    _Busy busy,
    RemoteCommand command, {
    required void Function(RemoteAnswer answer) onOk,
    String? target,
    bool always = false,
  }) async {
    if (_busy != null) return;
    // Ohne Verbindung startet kein Auftrag.
    if (ref.read(clientStateProvider).phase != LinkPhase.online) return;
    final l = L10n.of(context);
    final menuText = ref.read(menuTextProvider);
    String person(String n) => nameIsolateIn(context, n);
    setState(() {
      _busy = busy;
      _message = null;
      _dismissUndo();
    });
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(ref, command);
    } on Object {
      answer = null;
    }
    final ok = answer != null && answer.ok;
    if (ok && always) onOk(answer);
    if (!mounted) return;
    final mirror = ref.read(mirrorProvider);
    setState(() {
      _busy = null;
      if (answer == null) {
        _message = l.handheldNoAnswer;
      } else if (!answer.ok) {
        _message = refusalText(
          l,
          answer.refusal!,
          place: mirror == null
              ? handheldPlaceName(
                  l,
                  widget.target.kind,
                  widget.target.number,
                )
              : _placeName(l, mirror),
          data: answer.data,
          itemName: (id) => menuText(
            mirror?.catalog.items.where((i) => i.id == id).firstOrNull?.name ??
                id,
          ),
          person: person,
          target: target,
          command: command,
        );
      }
    });
    if (ok && !always) onOk(answer);
  }

  void _callCourse(Order order) {
    final l = L10n.of(context);
    unawaited(
      _command(
        _Busy.course,
        CallCourse(orderId: order.id),
        onOk: (a) {
          final n = a.data['course'];
          setState(() {
            if (n is int) _showNote(l.courseCalledLog(n));
          });
        },
      ),
    );
  }

  void _cancel(Order order, String lineId, int quantity, CancelReason reason) =>
      unawaited(
        _command(
          _Busy.cancel,
          CancelLine(
            orderId: order.id,
            lineId: lineId,
            quantity: quantity,
            reason: reason,
          ),
          onOk: (_) => setState(() => _cancelLineId = null),
        ),
      );

  void _interim(RegisterMirror mirror, Order order) {
    final l = L10n.of(context);
    final name = _placeName(l, mirror);
    unawaited(
      _command(
        _Busy.interim,
        PrintInterim(orderId: order.id),
        onOk: (_) => setState(() {
          _moreOpen = false;
          _showNote(l.handheldInterimSent(name));
        }),
      ),
    );
  }

  void _move(Order order, int table) {
    final l = L10n.of(context);
    final onMoved = widget.onMoved;
    unawaited(
      _command(
        _Busy.move,
        MoveTable(orderId: order.id, table: table),
        target: l.tablesTable(table),
        onOk: (_) {
          setState(() {
            _moreOpen = false;
            _orderId = order.id;
          });
          onMoved?.call(HandheldTarget.table(table, orderId: order.id));
        },
      ),
    );
  }

  void _handOver(RegisterMirror mirror, Order order, Staff to) {
    final l = L10n.of(context);
    final name = _placeName(l, mirror);
    final onHandedOver = widget.onHandedOver;
    unawaited(
      _command(
        _Busy.handOver,
        HandOverOrder(orderId: order.id, toStaffId: to.id),
        always: true,
        onOk: (a) {
          if (mounted) setState(() => _moreOpen = false);
          final fromId = a.data['fromId'], fromName = a.data['fromName'];
          onHandedOver?.call((
            orderId: order.id,
            placeName: name,
            toName: to.name,
            fromId: fromId is String ? fromId : order.ownerId,
            fromName: fromName is String ? fromName : order.ownerName,
          ));
        },
      ),
    );
  }

  /// Warum "Zahlen" für [order] gerade nicht geht, ohne die Summe: die
  /// Bestellung ist gesperrt, die Person darf den Tisch nicht öffnen, oder
  /// an ihr ist eine Zahlung dieses Geräts im Zweifel ("Ob die Zahlung
  /// gebucht ist, …") oder alt und der Kassa unbekannt ("Bitte an der Kassa
  /// nachsehen, …", bis "Verstanden" über den Tischen).
  ({bool blocked, String? message}) _payBlock(
    L10n l,
    RegisterMirror mirror,
    Order order,
    Staff? me,
  ) {
    final place = _placeName(l, mirror);
    if (order.isLocked) {
      return (blocked: true, message: l.handheldRefusedLocked(place));
    }
    if (me != null &&
        !canOpenOrder(
          access: mirror.config.tableAccess,
          staff: me,
          ownerId: order.ownerId,
          staffIds: {for (final p in mirror.staff) p.id},
        )) {
      return (
        blocked: true,
        message: l.tablesNotYours(
          place,
          nameIsolateIn(context, order.ownerName),
        ),
      );
    }
    final lock = _payLock(order);
    if (lock != HandheldPayLock.none) {
      return (blocked: true, message: handheldPayLockText(l, lock, place));
    }
    return (blocked: false, message: null);
  }

  /// Was eine Zahlung dieses Geräts an [order] oder an diesem Tisch für die
  /// angemeldete Person sperrt (im Zweifel auch an einem Tisch, der frei
  /// aussieht; siehe [handheldPayLockOf]).
  HandheldPayLock _payLock(Order? order) {
    final t = widget.target;
    return handheldPayLockOf(
      ref.read(handheldPaymentsProvider),
      orderId: order?.id ?? _orderId,
      table: t.kind == OrderKind.table ? order?.number ?? t.number : null,
      staffId: ref.read(clientStateProvider).staff?.id,
    );
  }

  /// "Zahlen": die Wahl "Alles" oder "Getrennt"; mit genau einem offenen
  /// Stück gleich weiter (wie an der Kassa).
  void _startPay(Order order) {
    final units = allOpenUnits(order);
    if (units.fold(0, (s, u) => s + u.quantity) == 1) {
      _toCash(order, units);
      return;
    }
    setState(() {
      _closeSheets();
      _message = null;
      _dismissUndo();
      _payStep = _PayStep.choice;
      _payNote = null;
    });
  }

  /// Weiter zu "Bar" mit [units] und ihrer Summe; nie mit einer Summe von 0
  /// oder darunter. Gerechnet wird mit der Bestellung, wie sie jetzt im
  /// Stand steht: Gehörte der Tipp zu einem älteren Bild und sind die Stück
  /// nicht mehr offen, geht nichts weiter, und "Der Tisch hat sich
  /// geändert." steht da (auf der Wahl, sonst über dem Balken; "Getrennt"
  /// sagt es selbst, sobald die Auswahl schrumpft).
  void _toCash(Order shown, HandheldPayUnits units) {
    final order = ref
        .read(mirrorProvider)
        ?.orders
        .where((o) => o.id == shown.id)
        .firstOrNull;
    final due = order == null ? null : handheldDueCents(order, units);
    if (order == null || due == null) {
      final changed = L10n.of(context).handheldRefusedChanged;
      setState(() {
        switch (_payStep) {
          case null:
            _message = changed;
          case _PayStep.choice:
            _payNote = changed;
          case _PayStep.split:
            break;
        }
      });
      return;
    }
    if (due <= 0) return;
    widget.onPay?.call(order, units, due);
  }

  /// Zahlen über den ganzen Bildschirm: die Wahl oder "Getrennt" für
  /// [order], wie sie gerade im Stand steht.
  Widget _payScreen(
    L10n l,
    RegisterMirror mirror,
    Order order,
    Staff? me,
    _PayStep step,
  ) {
    final block = _payBlock(l, mirror, order, me);
    final title = _placeName(l, mirror);
    final all = allOpenUnits(order);
    final allDue = handheldDueCents(order, all) ?? 0;
    void back() => setState(() {
      _payStep = null;
      _payNote = null;
    });
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: switch (step) {
        _PayStep.choice => HandheldPayChoice(
          title: title,
          allCents: allDue,
          message:
              block.message ??
              _payNote ??
              (allDue <= 0 && !block.blocked ? l.handheldPayAtRegister : null),
          onAll: block.blocked || allDue <= 0
              ? null
              : () => _toCash(order, all),
          onSplit: block.blocked
              ? null
              : () => setState(() {
                  _payStep = _PayStep.split;
                  _payNote = null;
                }),
          onBack: back,
        ),
        _PayStep.split => HandheldSplitScreen(
          order: order,
          title: title,
          blocked: block.blocked,
          blockedMessage: block.message,
          onNext: (units, _) => _toCash(order, units),
          onBack: back,
        ),
      },
    );
  }

  /// Geht zu den Tischen, wenn die Bestellung, mit der der Bildschirm
  /// geöffnet wurde, zu Ende ist oder die Person sie nicht mehr öffnen darf
  /// ("Nur wer zuständig ist", etwa nach "Tisch übergeben"), solange unter
  /// "Neu" nichts liegt und kein Auftrag unterwegs ist.
  void _leaveIfGone(RegisterMirror mirror, HandheldDraft? draft, Staff? me) {
    final id = _orderId;
    if (_leaving || id == null || _busy != null || _sending) return;
    if (draft != null && (!draft.cart.isEmpty || draft.inDoubt)) return;
    final order = mirror.orders.where((o) => o.id == id).firstOrNull;
    final gone =
        order == null ||
        (me != null &&
            !canOpenOrder(
              access: mirror.config.tableAccess,
              staff: me,
              ownerId: order.ownerId,
              staffIds: {for (final p in mirror.staff) p.id},
            ));
    if (!gone) return;
    _leaving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onTables();
    });
  }

  void _dismissUndo() {
    _undoTimer?.cancel();
    _undoTimer = null;
    _undo = null;
  }

  void _change(Cart Function(Cart) change) {
    if (_message != null || _undo != null) {
      setState(() {
        _message = null;
        _dismissUndo();
      });
    }
    unawaited(_drafts.update(_place, change));
  }

  void _onItem(Catalog catalog, Item item) {
    if (catalog.templateOf(item) != null) {
      setState(() => _building = item);
      return;
    }
    _change((c) => c.add(item));
  }

  void _remove(CartLine line, Cart before) {
    final after = before.remove(line.lineId);
    _change((_) => after);
    final name = ref.read(menuTextProvider)(line.item.name);
    setState(() {
      _undo = (
        message: L10n.of(context).handheldLineRemoved(name),
        before: before,
        after: after,
      );
      _undoTimer = Timer(KassaTokens.snackStay, () {
        if (mounted) setState(_dismissUndo);
      });
    });
  }

  void _restore() {
    final undo = _undo;
    if (undo == null) return;
    setState(_dismissUndo);
    unawaited(_drafts.update(_place, (_) => undo.before));
  }

  Future<void> _order(RegisterMirror mirror) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _message = null;
      _dismissUndo();
    });
    final PlaceOutcome outcome;
    try {
      outcome = await _drafts.place(_place, widget.target.remote);
    } on Object {
      // Ein Fehler beim Schreiben in die eigene Datenbank: kein Weg zur
      // Kassa wird wiederholt; was der Bildschirm sagt, folgt dem Zustand,
      // den HandheldDrafts hinterlassen hat.
      if (mounted) _afterError();
      return;
    }
    if (!mounted) return;
    final l = L10n.of(context);
    final menuText = ref.read(menuTextProvider);
    final now = ref.read(mirrorProvider) ?? mirror;
    setState(() {
      _sending = false;
      switch (outcome) {
        case Placed():
          break;
        case Refused(:final refusal, :final data):
          _message = refusalText(
            l,
            refusal,
            place: _placeName(l, now),
            data: data,
            itemName: (id) => menuText(
              now.catalog.items.where((i) => i.id == id).firstOrNull?.name ??
                  id,
            ),
            person: (n) => nameIsolateIn(context, n),
          );
        case Blocked():
          _message = blockedText(l, outcome, menuText);
          // Die ausverkauften Zeilen stehen markiert im Blatt.
          if (outcome.soldOutNames.isNotEmpty) _sheetOpen = true;
        case NoAnswer():
          // Ohne Antwort bleibt die Taste gesperrt, bis die Kassa sagt, ob
          // die Runde da ist (HandheldDrafts klärt das selbst).
          break;
      }
    });
    if (outcome is Placed) {
      final onPlaced = widget.onPlaced;
      if (onPlaced != null) {
        onPlaced(outcome);
      } else {
        widget.onTables();
      }
    }
  }

  /// "Bestellen" endete mit einem Fehler am Handgerät selbst. Drei Fälle,
  /// je nach dem, wo [HandheldDrafts.place] stehen blieb:
  /// - "Neu" ist weg: die Kassa hat die Runde gespeichert (nur das Löschen
  ///   am Gerät scheiterte). Zurück zu den Tischen, ohne Satz; die Kachel
  ///   zeigt die Bestellung.
  /// - "Neu" ist in Zweifel: der Auftrag ging hinaus, die Antwort fehlt. Die
  ///   Taste bleibt gesperrt wie bei keiner Antwort; HandheldDrafts fragt die
  ///   Kassa (sendet den Auftrag nicht noch einmal).
  /// - sonst ist nichts ausgeführt: der Satz für `failed`, "Neu" bleibt.
  void _afterError() {
    final draft = _drafts.drafts.value[_place];
    if (draft == null) {
      setState(() => _sending = false);
      widget.onTables();
      return;
    }
    if (draft.inDoubt) {
      setState(() => _sending = false);
      unawaited(_drafts.resolveDoubts().catchError((Object _) {}));
      return;
    }
    setState(() {
      _sending = false;
      _message = L10n.of(context).handheldRefusedFailed;
    });
  }

  /// Die offene Bestellung an diesem Platz im Stand der Kassa: die, mit der
  /// der Bildschirm geöffnet wurde (auch nach einem Tischwechsel), sonst die
  /// am Tisch.
  Order? _orderIn(RegisterMirror mirror) {
    final t = widget.target;
    final id = _orderId;
    if (id != null) {
      for (final o in mirror.orders) {
        if (o.id == id) return o;
      }
    }
    for (final o in mirror.orders) {
      if (t.place.startsWith('table:')) {
        if (o.kind == OrderKind.table && o.number == t.number) return o;
      } else if (t.orderId != null && o.id == t.orderId) {
        return o;
      }
    }
    return null;
  }

  String _placeName(L10n l, RegisterMirror mirror) {
    final order = _orderIn(mirror);
    return handheldPlaceName(
      l,
      widget.target.kind,
      order?.number ?? widget.target.number,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final mirror = ref.watch(mirrorProvider);
    final drafts = ref.watch(handheldDraftsProvider).drafts;
    // Ohne Verbindung schließen Stornieren und "Mehr" (sie senden nichts).
    ref.listen(handheldOfflineProvider, (_, offline) {
      if (offline && (_cancelLineId != null || _moreOpen)) {
        setState(() {
          _cancelLineId = null;
          _moreOpen = false;
        });
      }
    });
    if (mirror == null) {
      return ColoredBox(color: c.ground, child: const SizedBox.expand());
    }
    // Eine Zahlung dieses Geräts im Zweifel sperrt "Zahlen".
    final payments = ref.watch(handheldPaymentsProvider).open;
    return ValueListenableBuilder<Object>(
      valueListenable: payments,
      builder: (context, _, _) =>
          ValueListenableBuilder<Map<String, HandheldDraft>>(
            valueListenable: drafts,
            builder: (context, map, _) => _build(context, mirror, map[_place]),
          ),
    );
  }

  Widget _build(
    BuildContext context,
    RegisterMirror mirror,
    HandheldDraft? draft,
  ) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final catalog = mirror.catalog;
    final building = _building;
    final template = building == null ? null : catalog.templateOf(building);
    if (building != null && template != null) {
      return HandheldModifierScreen(
        key: const Key('hh-modifier'),
        item: building,
        template: template,
        onBack: () => setState(() => _building = null),
        onApply: (options) {
          setState(() => _building = null);
          _change((cart) => cart.add(building, options: options));
        },
      );
    }

    final cart = draft?.cart ?? const Cart.empty();
    final order = _orderIn(mirror);
    final me = ref.watch(clientStateProvider.select((s) => s.staff));
    final payStep = _payStep;
    if (payStep != null) {
      _leaveIfGone(mirror, draft, me);
      if (order != null && order.hasOpen) {
        return _payScreen(l, mirror, order, me, payStep);
      }
      // Nichts mehr offen (an der Kassa bezahlt): zu den Tischen.
      if (!_leaving) {
        _leaving = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onTables();
        });
      }
      return ColoredBox(color: c.ground, child: const SizedBox.expand());
    }
    final quantities = <String, int>{};
    for (final x in cart.lines) {
      quantities[x.item.id] = (quantities[x.item.id] ?? 0) + x.quantity;
    }
    final count = cart.lines.fold<int>(0, (s, x) => s + x.quantity);
    final online = ref.watch(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
    );
    final offline = ref.watch(handheldOfflineProvider);
    final inDoubt = draft?.inDoubt ?? false;
    // Eine Zahlung im Zweifel an dieser Bestellung sperrt wie ein
    // "Bestellen" im Zweifel: "Neu", "Bestellen" und "Zahlen" (Spec 5.2).
    final payLock = _payLock(order);
    final locked = _sending || inDoubt || payLock != HandheldPayLock.none;
    final canPlace = !cart.isEmpty && !locked && online;
    // Im Zweifel nie "noch nicht in der Küche": vielleicht ist sie es.
    final waiting = offline && !locked && !cart.isEmpty
        ? l.handheldPlaceWaiting
        : null;
    final barMessage = inDoubt && !_sending
        ? l.handheldInDoubt
        : handheldPayLockText(l, payLock, _placeName(l, mirror)) ?? _message;
    final ordered =
        order?.lines.fold<int>(
          0,
          (s, x) => s + x.orderedQuantity - x.cancelledQuantity,
        ) ??
        0;
    // Der Hinweis gilt nur für "Neu", wie es nach dem Entfernen war.
    final undo = _undo;
    final showUndo =
        undo != null &&
        (undo.after.isEmpty ? cart.isEmpty : identical(cart, undo.after));
    final instant = MediaQuery.disableAnimationsOf(context);
    final duration = instant ? Duration.zero : KassaTokens.motionFade;

    _leaveIfGone(mirror, draft, me);
    // Kartenzahlung offen: nichts an der Bestellung lässt sich ändern.
    final cardLocked = order?.isLocked ?? false;
    final chefOnly =
        mirror.config.orderCancelChefOnly && !(me?.isChef ?? false);
    final hasOrdered = order != null && order.hasRounds;
    final cancelLine = order == null || _cancelLineId == null
        ? null
        : order.lines.where((x) => x.id == _cancelLineId).firstOrNull;
    final moreOpen = _moreOpen && hasOrdered && me != null;
    final Widget? sheet = _sheetOpen
        ? HandheldNewSheet(
            cart: cart,
            soldOut: mirror.soldOut,
            courses: mirror.config.coursesEnabled,
            courseCalled: order?.courseCalled ?? 1,
            locked: locked,
            onQuantity: (id, q) => _change((x) => x.setQuantity(id, q)),
            onRemove: (line) => _remove(line, cart),
            onNextCourse: () =>
                _change((x) => x.nextCourse(order?.courseCalled ?? 1)),
            onRemoveOpenCourse: () => _change((x) => x.removeOpenCourse()),
            onClose: () => setState(() => _sheetOpen = false),
          )
        : cancelLine != null
        ? HandheldCancelSheet(
            line: cancelLine,
            sending: _busy == _Busy.cancel,
            onConfirm: (q, reason) => _cancel(order!, cancelLine.id, q, reason),
            onClose: () => setState(() => _cancelLineId = null),
          )
        : moreOpen
        ? HandheldMoreSheet(
            order: order,
            me: me,
            staff: mirror.staff,
            tableCount: mirror.config.tableCount,
            rooms: mirror.config.rooms,
            tableAccess: mirror.config.tableAccess,
            takenTables: {
              for (final o in mirror.orders)
                if (o.kind == OrderKind.table) o.number,
            },
            newEmpty: cart.isEmpty && !inDoubt,
            sending: switch (_busy) {
              _Busy.interim => HandheldMoreAction.interim,
              _Busy.move => HandheldMoreAction.move,
              _Busy.handOver => HandheldMoreAction.handOver,
              _ => null,
            },
            onInterim: () => _interim(mirror, order),
            onMove: (n) => _move(order, n),
            onHandOver: (p) => _handOver(mirror, order, p),
            onClose: () => setState(() => _moreOpen = false),
          )
        : null;
    // Unten über dem Balken: der Hinweis der Wurzel (Übergeben,
    // Zwischenrechnung), sonst "… entfernt." mit "Rückgängig", sonst ein
    // kurzer Hinweis.
    final note = _note;
    final Widget? toast =
        widget.toast ??
        (showUndo
            ? UndoToastView(
                message: undo.message,
                onUndo: _restore,
                undoTapSize: KassaTokens.handheldMinTap,
              )
            : note == null
            ? null
            // Ein Hinweis ohne "Rückgängig" lässt jeden Tipp durch.
            : IgnorePointer(
                child: UndoToastView(key: const Key('hh-note'), message: note),
              ));

    final Widget content = switch (_tab) {
      _Tab.menu => HandheldMenuTab(
        catalog: catalog,
        soldOut: mirror.soldOut,
        quantities: quantities,
        onItem: (item) {
          if (!locked) _onItem(catalog, item);
        },
      ),
      _Tab.ordered => HandheldOrderedTab(
        order: order,
        chefOnly: chefOnly,
        calling: _busy == _Busy.course,
        onTapLine: cardLocked || order == null || !online
            ? null
            : (line) => setState(() {
                _closeSheets();
                _cancelLineId = line.id;
                _message = null;
              }),
        onCallCourse: cardLocked || order == null || _busy != null || !online
            ? null
            : () => _callCourse(order),
      ),
    };

    final actions = cancelLine == null && !_moreOpen;
    // "Zahlen" statt "Bestellen": "Neu" ist leer, an der Bestellung ist
    // etwas offen (dieselbe Regel wie an der Kassa).
    final payMode = cart.isEmpty && !inDoubt && (order?.hasOpen ?? false);
    final int? payCents;
    final bool payOk;
    final String? payMessage;
    if (payMode) {
      final due = handheldDueCents(order!, allOpenUnits(order)) ?? 0;
      final block = _payBlock(l, mirror, order, me);
      payCents = due;
      payOk = !block.blocked && due > 0 && _busy == null;
      payMessage =
          block.message ??
          (!block.blocked && due <= 0 ? l.handheldPayAtRegister : null);
    } else {
      payCents = null;
      payOk = false;
      payMessage = null;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_sheetOpen || _cancelLineId != null || _moreOpen) {
          setState(_closeSheets);
        } else {
          widget.onTables();
        }
      },
      child: ColoredBox(
        color: c.ground,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              title: order == null
                  ? _placeName(l, mirror)
                  : '${_placeName(l, mirror)} · '
                        '${nameIsolateIn(context, order.ownerName)}',
              onBack: widget.onTables,
              // "Mehr" gibt es erst, wenn etwas bestellt ist.
              showMore: hasOrdered,
              onMore: cardLocked || !online
                  ? null
                  : () => setState(() {
                      final open = !_moreOpen;
                      _closeSheets();
                      _moreOpen = open;
                      _message = null;
                    }),
            ),
            _Tabs(
              tab: _tab,
              ordered: ordered,
              onSelect: (t) => setState(() {
                _tab = t;
                _closeSheets();
              }),
            ),
            if (cardLocked)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXl,
                  KassaTokens.spaceMd,
                  KassaTokens.spaceXl,
                  0,
                ),
                child: HandheldNote(
                  key: const Key('hh-locked'),
                  text: l.handOverLocked,
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: StaleDim(dimmed: offline, child: content),
                  ),
                  Positioned.fill(
                    child: AnimatedSwitcher(
                      duration: duration,
                      child: sheet == null
                          ? const SizedBox.shrink()
                          : _SheetLayer(
                              // Je Blatt (und je Zeile beim Stornieren) neu.
                              key: ValueKey(
                                _sheetOpen
                                    ? 'neu'
                                    : cancelLine != null
                                    ? 'cancel-${cancelLine.id}'
                                    : 'more',
                              ),
                              onClose: () => setState(_closeSheets),
                              child: sheet,
                            ),
                    ),
                  ),
                  if (toast != null)
                    Positioned(
                      left: KassaTokens.spaceXl,
                      right: KassaTokens.spaceXl,
                      bottom: KassaTokens.spaceXl,
                      child: Center(
                        child: Semantics(liveRegion: true, child: toast),
                      ),
                    ),
                ],
              ),
            ),
            HandheldOrderBar(
              payCents: payCents,
              onPay: payOk ? () => _startPay(order!) : null,
              count: count,
              totalCents: cart.totalCents,
              sheetOpen: _sheetOpen,
              sending: _sending,
              // Der Grund der Sperre geht einem älteren Satz vor. Ist ein
              // Blatt offen (Stornieren, Mehr), ist der Balken wie in
              // 1.17.0: ohne Satz zum Zahlen.
              message: payCents != null && actions
                  ? payMessage ?? _message
                  : barMessage,
              waiting: waiting,
              // Stornieren und "Mehr" haben ihre eigene Taste und brauchen
              // den Platz.
              actions: actions,
              onToggleSheet: () => setState(() {
                final open = !_sheetOpen;
                _closeSheets();
                _sheetOpen = open;
                if (_sheetOpen) _tab = _Tab.menu;
              }),
              onPlace: canPlace ? () => unawaited(_order(mirror)) : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Das Blatt über der Karte, darüber eine Fläche, die es mit einem Tipp
/// schließt.
class _SheetLayer extends StatelessWidget {
  const _SheetLayer({super.key, required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            behavior: HitTestBehavior.opaque,
            child: ColoredBox(color: c.solid.withValues(alpha: 0.32)),
          ),
        ),
        Positioned.fill(
          top: KassaTokens.spaceHuge,
          child: Align(alignment: Alignment.bottomCenter, child: child),
        ),
      ],
    );
  }
}

/// Oben: "Zurück", der Platz ("Tisch 5 · Anna") und mit [showMore] "Mehr"
/// (`hh-more`; ohne [onMore] gesperrt).
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.onBack,
    this.showMore = false,
    this.onMore,
  });

  final String title;
  final VoidCallback onBack;
  final bool showMore;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        KassaTokens.spaceXl,
        KassaTokens.spaceMd,
        KassaTokens.spaceXl,
        KassaTokens.spaceSm,
      ),
      child: Row(
        children: [
          Pressable(
            key: const Key('handheld-order-back'),
            onTap: onBack,
            semanticLabel: l.handheldBack,
            child: Container(
              constraints: const BoxConstraints(
                minWidth: KassaTokens.handheldMinTap,
                minHeight: KassaTokens.handheldMinTap,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                border: Border.all(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
              child: Icon(
                directionalIcon(
                  context,
                  ltr: LucideIcons.arrowLeft,
                  rtl: LucideIcons.arrowRight,
                ),
                size: 22,
                color: c.ink,
              ),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceLg),
          Expanded(
            child: Text(
              title,
              key: const Key('hh-order-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (showMore) ...[
            const SizedBox(width: KassaTokens.spaceMd),
            Pressable(
              key: const Key('hh-more'),
              onTap: onMore,
              semanticLabel: l.kassaMore,
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: KassaTokens.handheldMinTap,
                  minHeight: KassaTokens.handheldMinTap,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceLg,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.fill,
                  borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.ellipsis,
                      size: KassaTokens.handheldIcon,
                      color: c.ink,
                    ),
                    const SizedBox(width: KassaTokens.spaceSm),
                    Text(
                      l.kassaMore,
                      maxLines: 1,
                      style: text.labelLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Die Reiter "Karte" und "Bestellt (n)".
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.tab,
    required this.ordered,
    required this.onSelect,
  });

  final _Tab tab;
  final int ordered;
  final ValueChanged<_Tab> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXl),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              key: const Key('hh-tab-menu'),
              label: l.handheldTabMenu,
              selected: tab == _Tab.menu,
              onTap: () => onSelect(_Tab.menu),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceMd),
          Expanded(
            child: _TabButton(
              key: const Key('hh-tab-ordered'),
              label: l.handheldTabOrdered(ordered),
              selected: tab == _Tab.ordered,
              onTap: () => onSelect(_Tab.ordered),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceMd,
          vertical: KassaTokens.spaceSm,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.solid : c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium!.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            height: 1.15,
            color: selected ? c.solidInk : c.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
