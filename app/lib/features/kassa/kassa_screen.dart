import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_language.dart' show KitchenMode, RegisterKind;
import '../../core/money.dart';
import '../../data/card_payment_repository.dart';
import '../../data/order_repository.dart' show OrderPaymentConflictException;
import '../../data/providers.dart';
import '../../data/receipt_repository.dart' show VoucherBalanceException;
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../devices/card_terminal.dart';
import '../../devices/device_providers.dart';
import '../../devices/printer_discovery.dart';
import '../../domain/catalog.dart';
import '../../domain/order.dart';
import '../../domain/staff.dart';
import '../../domain/station.dart';
import '../../l10n/generated/l10n.dart';
import '../../rksv/card/card_providers.dart';
import '../../rksv/online/atrust_client.dart';
import '../../rksv/online/online_providers.dart';
import '../../rksv/rksv_providers.dart';
import '../../rksv/rksv_state.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/station_texts.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../login/auto_logout.dart';
import '../login/session.dart';
import '../orders/cancel_sheet.dart';
import '../orders/interim_print.dart';
import '../orders/kitchen_missing_notice.dart';
import '../orders/hand_over.dart';
import '../orders/hand_over_sheet.dart';
import '../orders/move_table_sheet.dart';
import '../orders/order_more_sheet.dart';
import '../orders/order_kitchen.dart';
import '../orders/order_panel.dart';
import 'card_wait.dart';
import 'cart_controller.dart';
import 'cart_panel.dart';
import 'cash_sheet.dart';
import 'category_rail.dart';
import 'deposit_return_sheet.dart';
import 'discount_sheet.dart';
import 'item_grid.dart';
import 'late_kitchen.dart';
import 'modifier_panel.dart';
import 'more_sheet.dart';
import 'open_amount_sheet.dart';
import 'open_orders_notice.dart';
import 'outage_banner.dart';
import 'sale_done.dart';
import 'sale_service.dart';
import 'sold_out_sheet.dart';
import 'tip_sheet.dart';
import 'unclear_card_payment.dart' show unclearCardPaymentsProvider;
import 'voucher_redeem_sheet.dart';
import 'voucher_sheet.dart';

const _favoritesId = 'favorites';

const _cardMessageStay = Duration(seconds: 6);

/// Warum die Kartenzahlung nicht zustande kam, in der Bediensprache. Ein
/// Text des Anbieters ([CardFailed.detail]) bleibt, wie er kommt. Der
/// Kleinstbetrag steht auch in einem arabischen Satz von links nach rechts.
String cardSaleFailedText(BuildContext context, CardSaleFailed f) {
  final l = L10n.of(context);
  return switch (f.problem) {
    CardSaleProblem.alreadyRunning => l.cardAlreadyRunning,
    CardSaleProblem.emptyCart => l.cardEmptyReceipt,
    CardSaleProblem.belowMinimum => l.cardMinimum(
      ltrIsolate(context, formatEuro(f.minimumCents)),
    ),
    CardSaleProblem.notStarted => l.cardNotStarted,
    CardSaleProblem.orderChanged => l.orderPayChanged,
    CardSaleProblem.terminal => switch (f.terminal) {
      null => l.cardFailed,
      CardFailed(:final failure, :final detail) => switch (failure) {
        CardFailure.declined => l.cardDeclined,
        CardFailure.cancelled => l.cardCancelled,
        CardFailure.noInternet => l.cardNoInternet,
        CardFailure.notLoggedIn => l.cardNotLoggedIn,
        CardFailure.noReader => l.cardNoReader,
        CardFailure.permission => l.cardPermission,
        CardFailure.other =>
          detail == null || detail.isEmpty
              ? l.cardFailed
              : l.cardFailedDetail(detail),
      },
    },
  };
}

/// Wofür der Kassenbildschirm steht.
sealed class KassaMode {
  const KassaMode();
}

/// Der Sofort-Bon. Mit [onTables] (Restaurant) steht im Kopf der Bon-Spalte
/// die Taste "Tische" (`back-to-tables`); im Imbiss ist sie null.
///
/// Im Imbiss steht über dem Bon der Hinweis "1 Bestellung ist offen", wenn
/// eine Bestellung offen ist ([OpenOrdersNotice]); [onOpenOrders] ist seine
/// Taste "Öffnen". Ohne [onOpenOrders] steht kein Hinweis da.
class InstantMode extends KassaMode {
  const InstantMode({this.onTables, this.onOpenOrders});

  final VoidCallback? onTables;
  final VoidCallback? onOpenOrders;
}

/// Die Bestellung [orderId] an [kind] [number] (Restaurant): links bonieren
/// wie heute, rechts "Bestellt" und "Neu" ([OrderPanel]). Der Bon steht dafür
/// schon auf dem Entwurf der Bestellung ([CartController.editOrder]).
/// [onTables] verlässt die Bestellung: nach "Tische", nach "Bestellen" und
/// wenn sie gesperrt oder zu Ende ist, während sie offen am Bildschirm ist.
/// [onPay] bekommt die Bestellung, wenn "Zahlen" getippt wird.
/// [sheet] steht, solange gesetzt, in der rechten Spalte statt der
/// Bestellung (etwa die Wahl "Alles" oder "Getrennt"); die Artikelfläche ist
/// dann halb ausgeblendet wie bei den Blättern der Kassa.
///
/// [kind] und [number] sind der Platz, solange die Bestellung noch nicht
/// gespeichert ist; danach zeigt der Kopf den Platz aus der Datenbank. Nach
/// "Tisch wechseln" bekommt [onMoved] die verschobene Bestellung.
class OrderMode extends KassaMode {
  const OrderMode({
    required this.orderId,
    required this.kind,
    required this.number,
    required this.onTables,
    required this.onPay,
    this.onMoved,
    this.sheet,
  });

  final String orderId;
  final OrderKind kind;
  final int number;
  final VoidCallback onTables;
  final void Function(Order order) onPay;
  final void Function(Order order)? onMoved;
  final Widget? sheet;
}

/// Die Zahl-Ansicht der Bestellung [orderId] (Restaurant): links eine ruhige
/// Fläche mit [name] ("Tisch 5" in der Bediensprache) und "Zurück", kein
/// Bonieren; rechts der Bon von heute mit den festen Zeilen der Bestellung
/// (keine Menge ändern, kein "Bon leeren", kein "Freier Betrag", "Pfand
/// zurück" oder "Gutschein" im Kopf). Rabatt, "Gutschein einlösen", Bar,
/// Karte, "Teil bar", Trinkgeld und "Abschließen" gehen wie heute. Der Bon
/// steht dafür schon auf der Zahl-Ansicht ([CartController.payOrder]).
///
/// [onBack] ("Zurück", auch das Zurück des Tablets): nichts ist bezahlt, die
/// Auswahl ist verworfen; ebenso, wenn die Stück beim Bezahlen nicht mehr
/// offen sind (dann mit dem Hinweis `order-pay-changed`). [onNext] kommt
/// nach "Verkauf fertig" mit der Taste "Nächste Rechnung" (`next-bill`,
/// [orderOpen] wahr: an der Bestellung ist laut Datenbank noch etwas offen)
/// oder "Fertig" (`order-done`); ebenso mit [orderOpen] falsch, wenn eine
/// Kartenzahlung unklar endet (die Bestellung ist dann gesperrt).
class OrderPayMode extends KassaMode {
  const OrderPayMode({
    required this.orderId,
    required this.name,
    required this.onBack,
    required this.onNext,
  });

  final String orderId;
  final String name;
  final VoidCallback onBack;
  final void Function({required bool orderOpen}) onNext;
}

/// Ob die Kassa seit dem Start der App schon einmal zu sehen war.
class _KassaMounts {
  bool seen = false;
}

final _kassaMountsProvider = Provider<_KassaMounts>((ref) => _KassaMounts());

/// Der Kassenbildschirm: Kategorien links, Artikel (oder das Zusammenstellen)
/// in der Mitte, der offene Bon rechts (in Arabisch gespiegelt). Mit "Bar" wird die Bon-Spalte zum
/// Bezahlen, mit "Karte" zum Warten auf das Terminal (ist Trinkgeld bei
/// Kartenzahlung eingeschaltet, zuerst zum Blatt "Trinkgeld"), danach zur
/// Fertig-Ansicht; die Artikelfläche ist dabei halb ausgeblendet und reagiert
/// nicht. Darf die angemeldete Person Rabatt geben, wird die Bon-Spalte mit
/// einem Tipp auf eine Zeile oder auf "Rabatt" zum Blatt "Rabatt". Eine Summe
/// von 0,00 € durch einen Rabatt schließt "Abschließen" ohne Bezahlen ab.
/// Darf die Person einen freien Betrag bonieren, wird die Bon-Spalte mit
/// "Freier Betrag" im Kopf zum Blatt "Freier Betrag"; ebenso mit "Pfand
/// zurück" zum Blatt "Pfand zurück", ebenso mit "Gutschein" zum Blatt
/// "Gutschein" (Verkaufen und Prüfen). Darf sie zwei oder drei davon, steht im
/// Kopf "Mehr" mit einem Blatt, das zu allen führt. Liegt die Summe unter 0,
/// zahlt "Bar auszahlen" den Betrag bar aus.
///
/// Ist der Gutschein eingeschaltet, führt "Gutschein" über "Bar" und "Karte"
/// zum Blatt "Gutschein einlösen". Ab einem gewählten Gutschein rechnen
/// "Bar", "Karte", "Teil bar" und Trinkgeld mit dem, was noch zu zahlen ist;
/// decken die Gutscheine alles, schließt "Mit Gutschein abschließen" ab. Hat
/// sich ein Guthaben beim Abschließen oder vor dem Terminal geändert, liest
/// die Kassa alle Guthaben neu, zeigt wieder den Bon und sagt es
/// (`voucher-changed`).
///
/// [mode] sagt, wofür die Kassa steht. Ohne Angabe ist es der Sofort-Bon wie
/// in 1.12.0 (Imbiss); im Restaurant unter "Sofort kassieren" mit der Taste
/// "Tische" ([InstantMode.onTables]) im Kopf der Bon-Spalte.
class KassaScreen extends ConsumerStatefulWidget {
  const KassaScreen({super.key, this.mode = const InstantMode()});

  final KassaMode mode;

  @override
  ConsumerState<KassaScreen> createState() => _KassaScreenState();
}

/// Was die rechte Spalte zeigt.
enum _Side {
  cart,
  paying,
  tip,
  discount,
  openAmount,
  more,
  depositReturn,
  voucher,
  redeem,
  cancelLine,
  orderMore,
  moveTable,
  handOver,
  waitingForCard,
  done,
}

class _KassaScreenState extends ConsumerState<KassaScreen>
    with WidgetsBindingObserver {
  String? _categoryId;
  Item? _building;
  _Side _side = _Side.cart;
  SaleResult? _paid;

  /// Der Betrag, auf den das Terminal wartet (mit Trinkgeld).
  int _cardCents = 0;

  /// Der Bar-Teil der Kartenzahlung, die eben vorbereitet wird ("Teil bar");
  /// 0 ohne.
  int _cashPartCents = 0;

  /// Die Karte mit Bar-Teil ist sicher gescheitert (oder das Blatt
  /// "Trinkgeld" wurde nach "Weiter zur Karte" verlassen): der Bar-Teil und
  /// der Grund. Steht, bis der Bon bezahlt ist, "Bar" getippt wird oder sich
  /// der Bon ändert; "Karte" versucht so lange den Rest mit demselben
  /// Bar-Teil. Wird nicht gespeichert.
  ({int cashPartCents, CardSaleFailed failure})? _splitFailed;

  /// Steht ab dem ersten Tipp auf "Karte" bis zum Ergebnis; ein zweiter Tipp im
  /// selben Bild startet nichts.
  bool _cardRunning = false;

  /// Die Zeile, für die das Blatt "Rabatt" offen ist; null: der ganze Bon.
  String? _discountLineId;

  /// Die Kennung des Bons für "Abschließen" bei Summe 0: ein neuer Versuch
  /// nach einem Fehler schreibt denselben Bon. Jede Änderung des Bons nimmt
  /// sie weg.
  String? _freeSaleId;

  /// Steht ab dem ersten Tipp auf "Abschließen" oder "Bar auszahlen" bis zum
  /// Ergebnis; so lange nimmt die Bon-Spalte keine Tipps.
  bool _finishingFree = false;

  /// Was die Person eben getippt hat, bis die Datenbank es bestätigt: so
  /// wechselt die Ansicht im selben Bild.
  bool? _imagesOverride;

  /// "Bestellen" speichert gerade; ein zweiter Tipp tut nichts. Nach dem
  /// Speichern bleibt es stehen, bis die Bestellung weg ist.
  bool _placing = false;

  /// Die Kennung der Runde für "Bestellen": ein neuer Versuch nach einem
  /// Fehler schreibt dieselbe Runde.
  String? _roundId;

  /// Die Bestellung wurde verlassen ([OrderMode.onTables] ist gerufen).
  bool _left = false;

  /// Verlässt die Bestellung genau einmal.
  void _leaveOrder() {
    final mode = widget.mode;
    if (mode is! OrderMode || _left) return;
    _left = true;
    mode.onTables();
  }

  /// Zahl-Ansicht: ein Blatt ("Bar bezahlen", "Gutschein einlösen") schließt
  /// gerade den Bon ab. Nur für das Zurück des Tablets; kein Bild hängt daran.
  bool _saleBusy = false;

  /// Zahl-Ansicht: der Bon ist bezahlt, die Kassa liest eben, ob an der
  /// Bestellung noch etwas offen ist. So lange nimmt sie keinen Tipp.
  bool _readingPaid = false;

  /// Zahl-Ansicht: nach dem Bezahlen laut Datenbank noch etwas offen.
  bool _orderOpen = false;

  /// "Zurück" der Zahl-Ansicht, genau einmal: zur Bestellung, nichts bezahlt.
  /// Ab sofort nimmt die Zahl-Ansicht keinen Tipp mehr, auch wenn der
  /// Wechsel noch liest.
  void _backFromPay() {
    final mode = widget.mode;
    if (mode is! OrderPayMode || _left) return;
    _left = true;
    if (mounted) setState(() {});
    mode.onBack();
  }

  /// Nach "Verkauf fertig" (oder einer unklaren Kartenzahlung) aus der
  /// Zahl-Ansicht weiter, genau einmal; wie [_backFromPay] ab sofort ohne
  /// Tipps.
  void _nextFromPay({required bool orderOpen}) {
    final mode = widget.mode;
    if (mode is! OrderPayMode || _left) return;
    _left = true;
    if (mounted) setState(() {});
    mode.onNext(orderOpen: orderOpen);
  }

  /// Die Stück der Zahl-Ansicht sind nicht mehr offen: nichts ist bezahlt.
  /// Kurzer Hinweis, dann zurück zur Bestellung. Lag schon ein Bar-Teil in
  /// der Hand, sagt der Hinweis, dass er zurückgeht.
  void _orderChanged({int cashPartCents = 0}) {
    if (!mounted) return;
    final l = L10n.of(context);
    showUndoToast(
      context,
      message: cashPartCents > 0
          ? '${l.orderPayChanged} '
                '${l.unclearReturnCash(ltrIsolate(context, formatEuro(cashPartCents)))}'
          : l.orderPayChanged,
      stay: _cardMessageStay,
      viewKey: const Key('order-pay-changed'),
    );
    _backFromPay();
  }

  /// Das Zurück des Tablets in der Zahl-Ansicht: wie "Zurück", außer es
  /// wird gerade gespeichert oder gezahlt (dann nichts) oder der Bon ist
  /// schon bezahlt (dann wie die Taste unter "Bezahlt"). Das Blatt zur
  /// unklaren Kartenzahlung hat Vorrang.
  void _payPop() {
    if (ref.read(unclearCardPaymentsProvider).isNotEmpty) return;
    if (_finishingFree ||
        _cardRunning ||
        _saleBusy ||
        _readingPaid ||
        _side == _Side.waitingForCard) {
      return;
    }
    if (_side == _Side.done) {
      _nextFromPay(orderOpen: _orderOpen);
      return;
    }
    _backFromPay();
  }

  /// Zahl-Ansicht: der Bon ist bezahlt. Ob noch etwas offen ist, kommt aus
  /// der Datenbank (nicht aus dem Stand vor dem Bezahlen); lässt es sich
  /// nicht lesen, gilt "nichts offen" (die Übersicht zeigt dann, was ist).
  Future<void> _paidInOrder(String orderId, SaleResult result) async {
    var open = false;
    try {
      final order = await ref.read(orderRepositoryProvider).find(orderId);
      open = order != null && order.state == OrderState.open && order.hasOpen;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _readingPaid = false;
      _orderOpen = open;
      _splitFailed = null;
      _paid = result;
      _side = _Side.done;
    });
  }

  /// "Bestellen": die Zeilen unter "Neu" als Runde speichern, mit den
  /// Küchen-Einstellungen von jetzt, den Küchenbon anstoßen (ohne auf den
  /// Drucker zu warten) und zurück zur Übersicht. Scheitert das Speichern,
  /// bleibt die Bestellung offen und "Neu" unverändert.
  Future<void> _placeOrder() async {
    final mode = widget.mode;
    if (mode is! OrderMode || _placing || _left) return;
    final staff = ref.read(sessionProvider);
    final cart = ref.read(cartProvider);
    if (staff == null || cart.isEmpty) return;
    // Bis zum Ergebnis nimmt die ganze Kassa keinen Tipp (`cart-busy`).
    setState(() => _placing = true);
    final roundId = _roundId ??= const Uuid().v4();
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final orders = ref.read(orderRepositoryProvider);
    final kitchen = ref.read(orderKitchenProvider);
    final cartCtl = ref.read(cartProvider.notifier);
    try {
      final settings = await settingsRepo.current();
      // Der Bon reiht das Speichern hinter seine Schreibvorgänge des
      // Entwurfs; danach schreibt er nichts mehr an diese Bestellung.
      final placed = await cartCtl.placeOrder(
        (lines) => orders.placeRound(
          orderId: mode.orderId,
          kind: mode.kind,
          number: mode.number,
          roundId: roundId,
          lines: lines,
          staff: staff,
          kitchenOn: settings.kitchenMode != KitchenMode.off,
          kitchenSkipCategories: settings.kitchenSkipCategories,
        ),
      );
      // Wirft nie; scheitert der Druck, zeigt die Kachel "Küchenbon fehlt".
      if (placed.slip case final slip?) {
        unawaited(kitchen.printEvent(slip.orderId, slip.eventSeq));
      }
      if (mounted) {
        _leaveOrder();
        logoutAfterOrderIfSet(ref);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _placing = false);
      showUndoToast(
        context,
        message: L10n.of(context).kassaSaveFailed,
        stay: _cardMessageStay,
        viewKey: const Key('place-order-failed'),
      );
    }
  }

  /// "Küchenbon noch einmal": druckt die Runde mit "KOPIE" und sagt, wie es
  /// ausging. Scheitert eine weitere Station, nennt der Satz sie und ihren
  /// Grund; scheitert die Küche, ist er wie in 1.14.0.
  Future<void> _reprintRound(OrderRound round) async {
    final mode = widget.mode;
    if (mode is! OrderMode) return;
    final result = await ref
        .read(orderKitchenProvider)
        .reprintRoundAt(mode.orderId, round.number);
    if (!mounted || result == null) return;
    final (:outcome, :station) = result;
    final l = L10n.of(context);
    final kitchenMode =
        (ref.read(settingsStreamProvider).value ?? const RegisterSettings())
            .kitchenMode;
    showUndoToast(
      context,
      message: outcome.ok
          ? l.kassaKitchenPrinted
          : station != null && station != kitchenStation
          // Wie im Bon-Detail: welche Station, darunter ihr Grund.
          ? '${l.stationNotPrinted(stationName(l, station))}\n'
                '${printProblemText(l, outcome.problem!)}'
          : kitchenProblemText(l, outcome.problem!, kitchenMode),
      viewKey: const Key('round-reprint-result'),
    );
  }

  /// Die bestellte Zeile, für die das Blatt "Stornieren" offen ist.
  String? _cancelLineId;

  /// Ein Tipp auf eine bestellte Zeile mit offener Menge: das Blatt
  /// "Stornieren" (oder der Hinweis "Nur Chef").
  void _tapOrderedLine(OrderLine line) {
    if (widget.mode is! OrderMode || line.openQuantity <= 0) return;
    setState(() {
      _cancelLineId = line.id;
      _side = _Side.cancelLine;
    });
  }

  /// Nach dem Storno: zurück in die Bestellung; ist sie damit zu Ende,
  /// zurück zur Übersicht.
  Future<void> _cancelDone() async {
    final mode = widget.mode;
    if (mode is! OrderMode || !mounted) return;
    setState(() => _side = _Side.cart);
    final order = await ref.read(orderRepositoryProvider).find(mode.orderId);
    if (mounted && (order == null || order.state == OrderState.closed)) {
      _leaveOrder();
    }
  }

  /// Der Stand der Zwischenrechnung im Blatt "Mehr"; null: noch nichts.
  InterimState? _interim;

  /// "Tisch wechseln" verschiebt gerade; ein zweiter Tipp tut nichts.
  bool _moving = false;

  /// "Tisch übergeben" übergibt gerade; ein zweiter Tipp tut nichts.
  bool _handingOver = false;

  /// Die letzte Übergabe ging nicht (gesperrt oder zu Ende): das Blatt zeigt
  /// den Hinweis.
  bool _handOverFailed = false;

  /// "Tisch übergeben" an [to]: speichert, was unter "Neu" liegt, übergibt,
  /// geht zur Übersicht und zeigt "Tisch 5 gehört jetzt Anna." mit
  /// "Rückgängig". Geht es nicht, bleibt das Blatt mit einem Hinweis.
  Future<void> _handOverTo(Staff to) async {
    final mode = widget.mode;
    final staff = ref.read(sessionProvider);
    if (mode is! OrderMode || staff == null || _handingOver) return;
    setState(() {
      _handingOver = true;
      _handOverFailed = false;
    });
    final done = await handOverOrder(
      orders: ref.read(orderRepositoryProvider),
      cart: ref.read(cartProvider.notifier),
      orderId: mode.orderId,
      to: to,
      by: staff,
    );
    if (!mounted) return;
    if (done == null) {
      setState(() {
        _handingOver = false;
        _handOverFailed = true;
      });
      return;
    }
    final l = L10n.of(context);
    final name = switch (done.order.kind) {
      OrderKind.table => l.tablesTable(done.order.number),
      OrderKind.counter => l.tablesCounter(done.order.number),
    };
    // Erst der Hinweis, dann zur Übersicht: "Rückgängig" hängt nicht an
    // diesem Bildschirm.
    showUndoToast(
      context,
      message: l.handOverDone(name, nameIsolateIn(context, to.name)),
      onUndo: () => unawaited(done.undo()),
      viewKey: const Key('hand-over-toast'),
      liveRegion: true,
    );
    _leaveOrder();
  }

  /// "Mehr" in der Bestellung.
  void _openOrderMore() => setState(() {
    // Druckt die Zwischenrechnung noch, bleibt der Stand: "Tisch wechseln"
    // bleibt gesperrt und ein zweiter Druck beginnt nicht.
    if (_interim is! InterimPrinting) _interim = null;
    _side = _Side.orderMore;
  });

  /// "Zwischenrechnung": druckt und trägt nach gelungenem Druck ein
  /// ([InterimPrint]); dann zurück in die Bestellung mit einem kurzen
  /// Hinweis. Scheitert etwas, steht es im Blatt. Während des Drucks tut ein
  /// zweiter Tipp nichts.
  Future<void> _printInterim() async {
    final mode = widget.mode;
    final staff = ref.read(sessionProvider);
    if (mode is! OrderMode || staff == null || _interim is InterimPrinting) {
      return;
    }
    setState(() => _interim = const InterimPrinting());
    InterimState? result;
    try {
      final outcome = await ref
          .read(interimPrintProvider)
          .print(mode.orderId, staff: staff);
      result = outcome.ok ? null : InterimFailed(outcome.problem);
    } on InterimNotRecordedException {
      result = const InterimNotRecorded();
    } catch (_) {
      result = const InterimFailed();
    }
    if (!mounted) return;
    setState(() => _interim = result);
    if (result != null || _side != _Side.orderMore) return;
    setState(() => _side = _Side.cart);
    showUndoToast(
      context,
      message: L10n.of(context).orderInterimPrinted,
      viewKey: const Key('interim-printed'),
    );
  }

  /// "Tisch wechseln" auf den freien Tisch [number]: wartet auf die schon
  /// angestoßenen Schreibvorgänge des Entwurfs, verschiebt, stößt den Zettel
  /// für die Küche an (ohne zu warten) und geht zurück in die Bestellung.
  /// Scheitert es (etwa weil der Tisch eben besetzt wurde), bleibt das Blatt
  /// mit einem Hinweis.
  Future<void> _moveTo(int number) async {
    final mode = widget.mode;
    final staff = ref.read(sessionProvider);
    if (mode is! OrderMode || staff == null || _moving) return;
    // Solange die Zwischenrechnung druckt, bleibt der Platz, wie er ist: Der
    // Zettel trüge sonst den alten Namen und der Eintrag stünde an der
    // verschobenen Bestellung.
    if (_interim is InterimPrinting ||
        ref.read(interimPrintProvider).printing(mode.orderId)) {
      return;
    }
    setState(() => _moving = true);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final orders = ref.read(orderRepositoryProvider);
    final kitchen = ref.read(orderKitchenProvider);
    final cartCtl = ref.read(cartProvider.notifier);
    try {
      final settings = await settingsRepo.current();
      final moved = await cartCtl.afterDraftWrites(
        () => orders.moveToTable(
          mode.orderId,
          number,
          staff: staff,
          kitchenOn: settings.kitchenMode != KitchenMode.off,
        ),
      );
      // Wirft nie; scheitert der Druck, zeigt die Bestellung "Küchenbon
      // fehlt".
      if (moved.slip case final slip?) {
        unawaited(kitchen.printEvent(slip.orderId, slip.eventSeq));
      }
      if (!mounted) return;
      setState(() {
        _moving = false;
        _side = _Side.cart;
      });
      mode.onMoved?.call(moved.order);
    } catch (_) {
      if (!mounted) return;
      setState(() => _moving = false);
      showUndoToast(
        context,
        message: L10n.of(context).kassaSaveFailed,
        stay: _cardMessageStay,
        viewKey: const Key('move-table-failed'),
      );
    }
  }

  void _selectCategory(String id) => setState(() {
    _categoryId = id;
    _building = null;
  });

  void _setImages(bool value) {
    setState(() => _imagesOverride = value);
    final repo = ref.read(settingsRepositoryProvider);
    repo
        .current()
        .then((s) => repo.save(s.copyWith(showImages: value)))
        .catchError((Object _) {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prepareTerminal();
    _preparePrinter(resumed: false);
    // Nur das erste Bild der Kassa nach dem Start der App darf Android nach
    // dem Kartenleser fragen lassen; ein Wechsel der Bereiche nicht (C5).
    final first = ref.read(_kassaMountsProvider);
    _warmUpSignature(ask: !first.seen);
    first.seen = true;
    // Wird die Bestellung gesperrt (Kartenzahlung) oder ist sie zu Ende,
    // während sie hier offen ist: zurück zur Übersicht. Nur der Wechsel
    // zählt: ein Stand, den der Strom vom letzten Öffnen noch hält, nicht
    // (geöffnet wird ohnehin nur, was offen und frei ist).
    if (widget.mode case OrderMode(:final orderId)) {
      bool gone(Order? o) =>
          o != null && (o.isLocked || o.state == OrderState.closed);
      ref.listenManual(orderProvider(orderId), (prev, next) {
        if (!gone(next.value) || gone(prev?.value)) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _leaveOrder();
        });
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _preparePrinter(resumed: true);
      _warmUpSignature(ask: true);
    }
  }

  /// Meldet die Kassa in der Online-Probe oder in Betrieb im Voraus bei
  /// A-Trust an, am Halter des Systems der laufenden Kette, damit der
  /// nächste Bon nicht auf die Anmeldung wartet. Läuft eine Kette mit Karte
  /// (Karten-Probe oder in Betrieb), öffnet der Halter der Karte die Sitzung
  /// im Voraus; nur hier, beim Start und beim Fortsetzen ([ask]), darf
  /// Android dafür nach der Erlaubnis für den Kartenleser fragen (C6). In Betrieb liest das
  /// Journal dazu den AES-Schlüssel in den Speicher (Q17). Ohne laufende
  /// Kette von A-Trust entsteht weder Sitzungshalter noch Verbindung; nach
  /// einer Ablehnung schickt der Halter selbst nichts. Auf nichts davon
  /// wartet ein Verkauf oder das erste Bild: Wer das ruft, wartet nicht, und
  /// Fehler gehen still unter.
  Future<void> _warmUpSignature({required bool ask}) async {
    try {
      final state = await ref.read(rksvStateProvider.future);
      if (!mounted) return;
      if (state.unit == RksvUnit.atrust || state.unit == RksvUnit.card) {
        // Ohne Frist, wenn der geschützte Speicher hängt: nie darauf warten.
        ref.read(rksvJournalProvider).primeLiveKey().ignore();
      }
      final system = switch (state.unit) {
        RksvUnit.atrustTest => AtrustSystem.test,
        RksvUnit.atrust => AtrustSystem.live,
        RksvUnit.probe || RksvUnit.cardTest || RksvUnit.card || null => null,
      };
      if (system == null) {
        if (state.unit == RksvUnit.cardTest || state.unit == RksvUnit.card) {
          // Wirft nie.
          ref.read(cardSignerProvider).warmUp(ask: ask).ignore();
        }
        return;
      }
      final keeper = ref.read(atrustKeeperProvider(system));
      try {
        await keeper.restore();
      } catch (_) {
        // Der Halter schickt nichts, solange er das Kennzeichen nicht kennt.
      }
      if (!mounted) return;
      keeper.warmUp();
    } catch (_) {}
  }

  static const _askAgainAfter = Duration(seconds: 10);

  /// Holt die Erlaubnis für einen USB- oder Bluetooth-Drucker, bevor der erste
  /// Bon gedruckt wird: Android vergisst sie für USB, wenn der Drucker
  /// ausgeschaltet oder das Tablet neu gestartet wird. Netzwerk braucht keine.
  /// Fehler gehen still unter: ein Gerät hält nie einen Verkauf auf.
  ///
  /// Ob und wann abgelehnt wurde, gilt für die ganze App ([PrinterAsk]): Das
  /// Schließen der Frage selbst bringt die App wieder in den Vordergrund, und
  /// gleich danach wird nicht noch einmal gefragt. Nach einer Ablehnung fragt
  /// nur noch die Rückkehr in die App ([resumed]), und das erst nach
  /// [_askAgainAfter]; ein neuer Kassenbildschirm (im Restaurant einer je
  /// Bestellung) fragt nicht mehr, bis jemand "Geräte testen" oder die
  /// Drucker-Einstellungen öffnet oder in den Bereich "Kassa" wechselt
  /// ([PrinterAsk.forget]).
  Future<void> _preparePrinter({required bool resumed}) async {
    final ask = ref.read(printerAskProvider);
    if (ask.asking) return;
    final clock = ref.read(clockProvider);
    final refused = ask.refusedAt;
    if (refused != null &&
        (!resumed || clock.now().difference(refused) < _askAgainAfter)) {
      return;
    }
    // Während einer Kartenzahlung liegt der Bildschirm von SumUp darüber.
    if (ref.read(activeCardPaymentProvider) != null) return;
    ask.asking = true;
    try {
      final settings = await ref.read(settingsRepositoryProvider).current();
      final address = settings.printerAddress?.trim() ?? '';
      final kind = settings.printerKind;
      if (address.isEmpty ||
          (kind != PrinterKind.usb && kind != PrinterKind.bluetooth)) {
        return;
      }
      final granted = await ref
          .read(printerDiscoveryProvider)
          .requestAccess(kind, address);
      ask.refusedAt = granted ? null : clock.now();
    } catch (_) {
    } finally {
      ask.asking = false;
    }
  }

  /// Weckt den Kartenleser, wenn das Terminal angemeldet ist. Fehler gehen
  /// still unter: ein Gerät hält nie einen Verkauf auf.
  Future<void> _prepareTerminal() async {
    try {
      final status = await ref.read(cardStatusProvider.future);
      if (!mounted || status.state != CardTerminalState.ready) return;
      await ref.read(cardTerminalProvider).prepare();
    } catch (_) {}
  }

  void _onPaid(SaleResult result) {
    if (widget.mode case OrderPayMode(:final orderId)) {
      setState(() => _readingPaid = true);
      unawaited(_paidInOrder(orderId, result));
      unawaited(_prepareTerminal());
      return;
    }
    setState(() {
      _splitFailed = null;
      _paid = result;
      _side = _Side.done;
    });
    unawaited(_prepareTerminal());
  }

  /// "Bar": das Blatt "Bar bezahlen"; ein Hinweis nach einer gescheiterten
  /// Karte mit Bar-Teil geht weg. Nicht mehr, sobald die Zahl-Ansicht
  /// verlassen wird.
  void _tapCash() {
    if (_left) return;
    setState(() {
      _splitFailed = null;
      _side = _Side.paying;
    });
  }

  /// "Karte": mit Trinkgeld bei Kartenzahlung zuerst das Blatt "Trinkgeld",
  /// sonst direkt zum Terminal. Steht der Hinweis nach einer gescheiterten
  /// Karte mit Bar-Teil, geht nur der Rest nach diesem Bar-Teil an die Karte.
  void _tapCard() => _toCard(_splitFailed?.cashPartCents ?? 0);

  /// "Weiter zur Karte" im Blatt "Bar bezahlen": der Rest nach [cashPartCents]
  /// geht wie "Karte" weiter.
  void _toCard(int cashPartCents) {
    if (_left) return;
    final settings =
        ref.read(settingsStreamProvider).value ?? const RegisterSettings();
    if (settings.cardTipEnabled) {
      if (_cardRunning || ref.read(cartProvider).isEmpty) {
        if (_side == _Side.paying) setState(() => _side = _Side.cart);
        return;
      }
      setState(() {
        _cashPartCents = cashPartCents;
        _side = _Side.tip;
      });
    } else {
      _cashPartCents = cashPartCents;
      _payByCard();
    }
  }

  /// Zurück vom Blatt "Trinkgeld". Kam es von "Weiter zur Karte", liegt der
  /// Bar-Teil vielleicht schon in der Hand: derselbe Hinweis wie nach einer
  /// abgebrochenen Karte bleibt stehen.
  void _backFromTip() => setState(() {
    if (_cashPartCents > 0 && _splitFailed == null) {
      _splitFailed = (
        cashPartCents: _cashPartCents,
        failure: const CardSaleFailed(
          CardSaleProblem.terminal,
          terminal: CardFailed(CardFailure.cancelled),
        ),
      );
    }
    _side = _Side.cart;
  });

  Future<void> _payByCard({int tipCents = 0}) async {
    final staff = ref.read(sessionProvider);
    final cart = ref.read(cartProvider);
    final cashPartCents = _cashPartCents;
    // Die Zahl-Ansicht wird verlassen: nichts geht mehr an das Terminal.
    if (_left) return;
    if (_cardRunning || staff == null || cart.isEmpty) {
      if (_side == _Side.tip || _side == _Side.paying) {
        setState(() => _side = _Side.cart);
      }
      return;
    }
    _cardRunning = true;
    setState(() {
      _cardCents = terminalAmountCents(
        totalCents: cart.pricing.dueCents,
        cashPartCents: cashPartCents,
        tipCents: tipCents,
      );
      _side = _Side.waitingForCard;
    });
    CardSaleOutcome? outcome;
    try {
      outcome = await ref
          .read(saleServiceProvider)
          .payByCard(
            paymentId: const Uuid().v4(),
            cart: cart,
            staff: staff,
            cashPartCents: cashPartCents,
            tipCents: tipCents,
          );
    } on VoucherBalanceException {
      // Vor dem Terminal: nichts ist geschrieben, das Terminal weiß nichts.
      _cardRunning = false;
      if (!mounted) return;
      await _voucherChanged();
      // Kam es von "Teil bar", liegt der Bar-Teil vielleicht schon in der
      // Hand: derselbe Hinweis wie nach einer Karte, die nicht starten
      // konnte. Erst nach dem neuen Lesen der Guthaben, das den Bon ändert
      // (und einen früheren Hinweis wegnimmt).
      if (mounted && cashPartCents > 0) {
        setState(
          () => _splitFailed = (
            cashPartCents: cashPartCents,
            failure: const CardSaleFailed(CardSaleProblem.notStarted),
          ),
        );
      }
      return;
    } catch (_) {
      // payByCard wirft sonst nicht; falls doch, zurück zum Bon. Gibt es eine
      // offene Zahlung, fragt das Blatt danach.
      outcome = null;
    } finally {
      _cardRunning = false;
    }
    if (!mounted) return;
    if (outcome == null) {
      setState(() => _side = _Side.cart);
      return;
    }
    switch (outcome) {
      case CardSaleDone(:final sale):
        _onPaid(sale);
      case CardSaleFailed(problem: CardSaleProblem.orderChanged)
          when widget.mode is OrderPayMode:
        // Nichts ist geschrieben, das Terminal weiß nichts.
        setState(() => _side = _Side.cart);
        _orderChanged(cashPartCents: cashPartCents);
      case final CardSaleFailed failure when cashPartCents > 0:
        // Der Bar-Teil liegt schon in der Hand: der Hinweis bleibt stehen,
        // bis der Bon bezahlt ist, "Bar" getippt wird oder sich der Bon
        // ändert.
        setState(() {
          _side = _Side.cart;
          _splitFailed = (cashPartCents: cashPartCents, failure: failure);
        });
      case CardSaleFailed():
        setState(() => _side = _Side.cart);
        showUndoToast(
          context,
          message: cardSaleFailedText(context, outcome),
          stay: _cardMessageStay,
          viewKey: const Key('card-message'),
        );
      case CardSaleUnclear() when widget.mode is OrderPayMode:
        // Die Bestellung ist gesperrt: die Zahl-Ansicht schließt, die
        // Übersicht zeigt die Kachel gesperrt; die Frage liegt darüber.
        setState(() => _side = _Side.cart);
        _nextFromPay(orderOpen: false);
      case CardSaleUnclear():
        // Der Bon ist leer; die Frage dazu liegt über der ganzen App.
        setState(() => _side = _Side.cart);
    }
  }

  /// Ein Guthaben reicht nicht mehr: nichts ist gespeichert. Die Kassa liest
  /// jedes Guthaben neu (ein Gutschein ohne Guthaben fällt vom Bon), zeigt
  /// wieder den Bon und sagt, dass sich etwas geändert hat.
  Future<void> _voucherChanged() async {
    setState(() => _side = _Side.cart);
    await ref.read(cartProvider.notifier).refreshVouchers();
    if (!mounted) return;
    showUndoToast(
      context,
      message: L10n.of(context).voucherChanged,
      stay: _cardMessageStay,
      viewKey: const Key('voucher-changed'),
    );
  }

  /// "Mit Gutschein abschließen": die gewählten Gutscheine decken den ganzen
  /// Bon. Ein neuer Versuch nach einem Fehler schreibt denselben Bon.
  Future<void> _finishVoucher() async {
    final staff = ref.read(sessionProvider);
    final cart = ref.read(cartProvider);
    if (_left || _finishingFree || staff == null || cart.isEmpty) return;
    if (cart.vouchers.isEmpty || cart.pricing.dueCents != 0) return;
    setState(() => _finishingFree = true);
    final saleId = _freeSaleId ??= const Uuid().v4();
    final cartCtl = ref.read(cartProvider.notifier);
    try {
      final result = await ref
          .read(saleServiceProvider)
          .completeVoucher(saleId: saleId, cart: cart, staff: staff);
      cartCtl.clearAfterSale(cart);
      _freeSaleId = null;
      if (mounted) _onPaid(result);
    } on VoucherBalanceException {
      if (mounted) await _voucherChanged();
    } on OrderPaymentConflictException {
      if (mounted) _orderChanged();
    } catch (_) {
      if (mounted) {
        showUndoToast(
          context,
          message: L10n.of(context).kassaSaveFailed,
          stay: _cardMessageStay,
          viewKey: const Key('finish-free-failed'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _finishingFree = false);
      } else {
        _finishingFree = false;
      }
    }
  }

  void _openDiscount(String? lineId) => setState(() {
    _discountLineId = lineId;
    _side = _Side.discount;
  });

  /// "Abschließen": ein Bon mit Summe 0,00 € durch einen Rabatt oder "Pfand
  /// zurück", ohne Zahlung und ohne Lade.
  Future<void> _finishFree() => _finishWithout(payOut: false);

  /// "Bar auszahlen": ein Bon unter 0; eine Bar-Zahlung über die Summe, die
  /// Lade geht auf.
  Future<void> _payOut() => _finishWithout(payOut: true);

  /// Schließt den Bon ohne Blatt dazwischen ab: bei Summe 0 ohne Zahlung, bei
  /// [payOut] (Summe unter 0) als Auszahlung. Ein neuer Versuch nach einem
  /// Fehler schreibt denselben Bon.
  Future<void> _finishWithout({required bool payOut}) async {
    final staff = ref.read(sessionProvider);
    final cart = ref.read(cartProvider);
    if (_left || _finishingFree || staff == null || cart.isEmpty) return;
    if (payOut ? cart.totalCents >= 0 : cart.totalCents != 0) return;
    // "Bar auszahlen" nur, wer "Pfand zurück" darf ("Nur Chef").
    if (payOut && !_mayDepositReturn(staff)) {
      _depositReturnDenied();
      return;
    }
    setState(() => _finishingFree = true);
    final saleId = _freeSaleId ??= const Uuid().v4();
    final cartCtl = ref.read(cartProvider.notifier);
    final sales = ref.read(saleServiceProvider);
    try {
      final result = payOut
          ? await sales.completePayout(saleId: saleId, cart: cart, staff: staff)
          : await sales.completeFree(saleId: saleId, cart: cart, staff: staff);
      // Der Bon ist gespeichert: der offene Bon und sein Entwurf gehen weg.
      cartCtl.clearAfterSale(cart);
      _freeSaleId = null;
      if (mounted) _onPaid(result);
    } on OrderPaymentConflictException {
      if (mounted) _orderChanged();
    } catch (_) {
      if (mounted) {
        showUndoToast(
          context,
          message: L10n.of(context).kassaSaveFailed,
          stay: _cardMessageStay,
          viewKey: const Key('finish-free-failed'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _finishingFree = false);
      } else {
        _finishingFree = false;
      }
    }
  }

  /// Wie im Aufbau: die Einstellungen, die der Bildschirm gerade zeigt.
  bool _mayDepositReturn(Staff staff) =>
      (ref.read(settingsStreamProvider).value ?? const RegisterSettings())
          .depositReturnAccess
          .allows(staff);

  /// Hinweis: "Pfand zurück" ist für die angemeldete Person nicht erlaubt.
  void _depositReturnDenied() {
    if (!mounted) return;
    showUndoToast(
      context,
      message: L10n.of(context).kassaDepositReturnDenied,
      viewKey: const Key('deposit-return-chef-only'),
    );
  }

  void _tapItem(Catalog catalog, Item item) {
    if (catalog.templateOf(item) != null) {
      setState(() => _building = item);
    } else {
      ref.read(cartProvider.notifier).add(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    ref.listen(settingsStreamProvider, (_, next) {
      if (next.value?.showImages == _imagesOverride) _imagesOverride = null;
    });
    final catalog = ref.watch(catalogStreamProvider).value;
    final stored =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final showImages = _imagesOverride ?? stored.showImages;
    final cart = ref.watch(cartProvider);
    final cartCtl = ref.read(cartProvider.notifier);
    ref.listen(cartProvider, (prev, next) {
      if (!identical(prev, next)) _freeSaleId = null;
      if (_splitFailed != null && !identical(prev, next)) {
        setState(() => _splitFailed = null);
      }
    });
    final mayDiscount = stored.discountAccess.allows(
      ref.watch(sessionProvider),
    );
    final mayOpenAmount = stored.openAmountAccess.allows(
      ref.watch(sessionProvider),
    );
    final staff = ref.watch(sessionProvider);
    final orderMode = switch (widget.mode) {
      final OrderMode m => m,
      _ => null,
    };
    final payMode = switch (widget.mode) {
      final OrderPayMode m => m,
      _ => null,
    };
    final allActions = staff == null || catalog == null
        ? const <HeadAction>[]
        : headActions(settings: stored, staff: staff, catalog: catalog);
    // In einer Bestellung nur der freie Betrag: "Pfand zurück" und
    // "Gutschein" gibt es nur unter "Sofort kassieren". In der Zahl-Ansicht
    // keines davon: die Zeilen sind fest.
    final actions = payMode != null
        ? const <HeadAction>[]
        : orderMode == null
        ? allActions
        : [
            for (final a in allActions)
              if (a == HeadAction.openAmount) a,
          ];
    final mayDepositReturn = actions.contains(HeadAction.depositReturn);
    final mayVoucher = actions.contains(HeadAction.voucher);
    // Die Zeile des Blatts "Stornieren", wie sie gerade gespeichert ist.
    final order = orderMode == null
        ? null
        : ref.watch(orderProvider(orderMode.orderId)).value;
    // Die Personen für "Mehr" und "Tisch übergeben": lebt weiter, während
    // eines der beiden Blätter da ist.
    final persons = _side == _Side.orderMore || _side == _Side.handOver
        ? ref.watch(staffListProvider).value ?? const <Staff>[]
        : const <Staff>[];
    final cancelLine = order?.lines
        .where((x) => x.id == _cancelLineId)
        .firstOrNull;
    // Ist von der Zeile nichts mehr offen (oder die Bestellung zu Ende),
    // steht wieder die Bestellung da.
    if (_side == _Side.cancelLine &&
        (order == null ||
            order.state != OrderState.open ||
            cancelLine == null ||
            cancelLine.openQuantity <= 0)) {
      _side = _Side.cart;
    }
    // Wird der Rabatt, der freie Betrag oder "Pfand zurück" ausgeschaltet,
    // während sein Blatt offen ist, steht wieder der Bon da, auch wenn das
    // Recht später zurückkommt: das Blatt öffnet sich nicht von selbst. Ebenso
    // "Mehr", sobald es weniger als zwei Funktionen gibt.
    if ((_side == _Side.discount && !mayDiscount) ||
        (_side == _Side.openAmount && !mayOpenAmount) ||
        (_side == _Side.depositReturn && !mayDepositReturn) ||
        (_side == _Side.voucher && !mayVoucher) ||
        (_side == _Side.redeem && !stored.voucherEnabled) ||
        (_side == _Side.more && actions.length < 2)) {
      _side = _Side.cart;
    }
    final side = _side;
    final outerSheet = orderMode?.sheet;
    if (catalog == null) return ColoredBox(color: c.ground);
    void open(HeadAction action) => setState(
      () => _side = switch (action) {
        HeadAction.openAmount => _Side.openAmount,
        HeadAction.depositReturn => _Side.depositReturn,
        HeadAction.voucher => _Side.voucher,
      },
    );
    final single = actions.length == 1 ? actions.single : null;

    final favorites = [
      for (final i in catalog.items)
        if (i.favorite) i,
    ];
    final entries = [
      if (favorites.isNotEmpty)
        CategoryEntry(
          id: _favoritesId,
          name: L10n.of(context).kassaFavorites,
          count: favorites.length,
          isFavorites: true,
        ),
      for (final k in catalog.categories)
        CategoryEntry(
          id: k.id,
          name: k.name,
          count: catalog.items.where((i) => i.categoryId == k.id).length,
        ),
    ];
    final selected = entries.any((e) => e.id == _categoryId)
        ? _categoryId
        : (entries.isEmpty ? null : entries.first.id);
    final entry = entries.where((e) => e.id == selected).firstOrNull;
    final items = selected == _favoritesId
        ? favorites
        : [
            for (final i in catalog.items)
              if (i.categoryId == selected) i,
          ];
    final soldOut = ref.watch(soldOutProvider).value ?? const <String>{};
    final quantities = <String, int>{};
    for (final l in cart.lines) {
      quantities[l.item.id] = (quantities[l.item.id] ?? 0) + l.quantity;
    }
    final building = _building;
    final template = building == null ? null : catalog.templateOf(building);

    // Unten bleibt Platz für die Gestenleiste. Die Bon-Spalte füllt ihn mit
    // ihrer Fläche selbst aus.
    final bottomBar = MediaQuery.paddingOf(context).bottom;
    final screen = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (payMode != null)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomBar),
              child: AnimatedOpacity(
                key: const Key('order-pay-dim'),
                opacity: side == _Side.cart ? 1.0 : 0.5,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : KassaTokens.motionFade,
                curve: KassaTokens.motionCurve,
                child: IgnorePointer(
                  ignoring:
                      side != _Side.cart || _finishingFree || _readingPaid,
                  child: _OrderPayAside(
                    name: payMode.name,
                    onBack: _backFromPay,
                  ),
                ),
              ),
            ),
          )
        else ...[
          Padding(
            padding: EdgeInsets.only(bottom: bottomBar),
            // Solange "Abschließen" speichert, kommt nichts Neues auf den Bon.
            child: IgnorePointer(
              ignoring: _finishingFree || _placing,
              child: CategoryRail(
                entries: entries,
                selectedId: selected,
                onSelected: _selectCategory,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomBar),
              child: AnimatedOpacity(
                key: const Key('item-area-dim'),
                opacity: side == _Side.cart && outerSheet == null ? 1.0 : 0.5,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : KassaTokens.motionFade,
                curve: KassaTokens.motionCurve,
                child: IgnorePointer(
                  ignoring:
                      side != _Side.cart ||
                      outerSheet != null ||
                      _finishingFree ||
                      _placing,
                  child: building != null && template != null
                      ? ModifierPanel(
                          key: Key('builder-${building.id}'),
                          item: building,
                          template: template,
                          onCancel: () => setState(() => _building = null),
                          onAdd: (options) {
                            cartCtl.add(building, options: options);
                            setState(() => _building = null);
                          },
                        )
                      : ItemArea(
                          title: switch (entry) {
                            null => '',
                            CategoryEntry(isFavorites: true) => entry.name,
                            _ => ref.watch(menuTextProvider)(entry.name),
                          },
                          items: items,
                          quantities: quantities,
                          showImages: showImages,
                          onShowImages: _setImages,
                          onItem: (item) => _tapItem(catalog, item),
                          soldOut: soldOut,
                          onItemLongPress: (item) =>
                              showSoldOutSheet(context, item),
                        ),
                ),
              ),
            ),
          ),
        ],
        switch (side) {
          _Side.cart when outerSheet != null => _AboveBottomBar(
            child: outerSheet,
          ),
          // Solange "Bestellen" speichert, nimmt die Spalte keinen Tipp (wie
          // bei "Abschließen").
          _Side.cart when orderMode != null => AbsorbPointer(
            key: const Key('cart-busy'),
            absorbing: _placing,
            child: _orderPanel(
              orderMode,
              canPlace: building == null,
              onOpenAmount: single == HeadAction.openAmount
                  ? () => open(HeadAction.openAmount)
                  : null,
              kitchenOn:
                  stored.kitchenMode != KitchenMode.off ||
                  stored.hasExtraStations,
              reprintStations: stored.hasExtraStations
                  ? stored.printingStations
                  : null,
              courses:
                  stored.coursesEnabled &&
                  stored.registerKind == RegisterKind.restaurant,
            ),
          ),
          _Side.cart => AbsorbPointer(
            key: const Key('cart-busy'),
            absorbing: _finishingFree || _readingPaid,
            child: CartPanel(
              onPayCash: _tapCash,
              onPayCard: _tapCard,
              canPay: building == null,
              onLineDiscount: mayDiscount ? _openDiscount : null,
              onReceiptDiscount: mayDiscount ? () => _openDiscount(null) : null,
              onFinishFree: _finishFree,
              // Eine Bestellung liegt nie unter 0.
              onPayOut: payMode == null ? _payOut : null,
              onDepositReturnDenied:
                  payMode != null || stored.depositReturnAccess.allows(staff)
                  ? null
                  : _depositReturnDenied,
              fixedLines: payMode != null,
              onOpenAmount: single == HeadAction.openAmount
                  ? () => open(HeadAction.openAmount)
                  : null,
              onDepositReturn: single == HeadAction.depositReturn
                  ? () => open(HeadAction.depositReturn)
                  : null,
              onVoucher: single == HeadAction.voucher
                  ? () => open(HeadAction.voucher)
                  : null,
              onMore: actions.length >= 2
                  ? () => setState(() => _side = _Side.more)
                  : null,
              onPayVoucher: stored.voucherEnabled
                  ? () => setState(() => _side = _Side.redeem)
                  : null,
              onFinishVoucher: _finishVoucher,
              onTables: switch (widget.mode) {
                InstantMode(:final onTables) => onTables,
                OrderMode() || OrderPayMode() => null,
              },
              payNotice: switch (_splitFailed) {
                null => null,
                final f => SplitCardFailedNotice(
                  cashPartCents: f.cashPartCents,
                  failure: f.failure,
                ),
              },
              notice: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const OutageBanner(),
                  const LateKitchenNotice(),
                  // Im Imbiss mit einer offenen Bestellung: der Hinweis mit
                  // "Öffnen".
                  if (widget.mode case InstantMode(
                    onTables: null,
                    :final onOpenOrders?,
                  ))
                    OpenOrdersNotice(onOpen: onOpenOrders),
                  // Im Imbiss gibt es keine Übersicht: ein fehlender Zettel
                  // einer Bestellung (zu Ende, vom Restaurant) steht hier.
                  if (widget.mode case InstantMode(onTables: null))
                    const KitchenMissingNotices(
                      margin: EdgeInsets.fromLTRB(
                        KassaTokens.spaceXl,
                        KassaTokens.spaceXl,
                        KassaTokens.spaceXl,
                        0,
                      ),
                    ),
                ],
              ),
            ),
          ),
          _Side.paying => _AboveBottomBar(
            child: CashSheet(
              cart: cart,
              onBack: () => setState(() => _side = _Side.cart),
              onPaid: _onPaid,
              onSplit: _toCard,
              onVoucherChanged: _voucherChanged,
              onOrderChanged: payMode == null ? null : _orderChanged,
              onBusy: payMode == null ? null : (busy) => _saleBusy = busy,
              canFinish: payMode == null ? null : () => !_left,
            ),
          ),
          _Side.tip => _AboveBottomBar(
            child: TipSheet(
              // Nach den Gutscheinen: Vorschläge und Trinkgeld rechnen mit
              // dem, was die Karte bucht; das Trinkgeld kommt nie auf einen
              // Gutschein.
              dueCents: cart.pricing.dueCents - _cashPartCents,
              receiptTotalCents: cart.totalCents,
              onBack: _backFromTip,
              onPay: (tip) => _payByCard(tipCents: tip),
            ),
          ),
          _Side.discount => _AboveBottomBar(
            child: DiscountSheet(
              key: ValueKey(_discountLineId),
              lineId: _discountLineId,
              onClose: () => setState(() => _side = _Side.cart),
            ),
          ),
          _Side.openAmount => _AboveBottomBar(
            child: OpenAmountSheet(
              onClose: () => setState(() => _side = _Side.cart),
            ),
          ),
          _Side.more => _AboveBottomBar(
            child: MoreSheet(
              actions: actions,
              onChoose: open,
              onClose: () => setState(() => _side = _Side.cart),
            ),
          ),
          _Side.depositReturn => _AboveBottomBar(
            child: DepositReturnSheet(
              amounts: depositAmounts(catalog),
              onClose: () => setState(() => _side = _Side.cart),
            ),
          ),
          _Side.voucher => _AboveBottomBar(
            child: VoucherSheet(
              onClose: () => setState(() => _side = _Side.cart),
            ),
          ),
          _Side.redeem => _AboveBottomBar(
            child: VoucherRedeemSheet(
              onClose: () => setState(() => _side = _Side.cart),
              onPaid: _onPaid,
              onVoucherChanged: _voucherChanged,
              onOrderChanged: payMode == null ? null : _orderChanged,
              onBusy: payMode == null ? null : (busy) => _saleBusy = busy,
              canFinish: payMode == null ? null : () => !_left,
            ),
          ),
          _Side.cancelLine => _AboveBottomBar(
            child: CancelSheet(
              key: ValueKey(_cancelLineId),
              order: order!,
              line: cancelLine!,
              onDone: _cancelDone,
              onBack: () => setState(() => _side = _Side.cart),
            ),
          ),
          _Side.orderMore => _AboveBottomBar(
            child: OrderMoreSheet(
              order: order,
              interim: _interim,
              onInterim: _printInterim,
              onMove: () => setState(() => _side = _Side.moveTable),
              onHandOver: stored.registerKind == RegisterKind.restaurant
                  ? () => setState(() {
                      _handOverFailed = false;
                      _side = _Side.handOver;
                    })
                  : null,
              onBack: () => setState(() => _side = _Side.cart),
            ),
          ),
          _Side.handOver => _AboveBottomBar(
            child: HandOverSheet(
              title: order?.kind == OrderKind.counter
                  ? L10n.of(context).handOverCounter
                  : L10n.of(context).handOverTable,
              persons: persons,
              leaveOut: order?.ownerId ?? '',
              failed: _handOverFailed,
              busy: _handingOver,
              onChoose: _handOverTo,
              onBack: () => setState(() => _side = _Side.orderMore),
            ),
          ),
          _Side.moveTable => _AboveBottomBar(
            child: MoveTableSheet(
              busy: _moving,
              onChoose: _moveTo,
              onBack: () => setState(() => _side = _Side.orderMore),
            ),
          ),
          _Side.waitingForCard => _AboveBottomBar(
            child: CardWait(amountCents: _cardCents),
          ),
          _Side.done => _AboveBottomBar(
            child: payMode != null
                ? SaleDone(
                    result: _paid!,
                    nextLabel: _orderOpen
                        ? L10n.of(context).orderPayNextBill
                        : L10n.of(context).orderPayDone,
                    nextKey: Key(_orderOpen ? 'next-bill' : 'order-done'),
                    onNext: () => _nextFromPay(orderOpen: _orderOpen),
                  )
                : SaleDone(
                    result: _paid!,
                    onNext: () {
                      setState(() {
                        _paid = null;
                        _side = _Side.cart;
                      });
                      // Der Fertig-Bildschirm war da; erst jetzt abmelden
                      // (Restaurant und Schalter prüft die Funktion selbst).
                      logoutAfterOrderIfSet(ref);
                    },
                  ),
          ),
        },
      ],
    );
    if (payMode == null) return screen;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _payPop();
      },
      // Verlassen ("Zurück", "Fertig", ...): bis die Bestellung oder die
      // Übersicht dasteht, nimmt die Zahl-Ansicht keinen Tipp mehr.
      child: IgnorePointer(ignoring: _left, child: screen),
    );
  }
}

/// Die linke Seite der Zahl-Ansicht: oben "Zurück", der Name der Bestellung
/// und "Zahlen", darunter eine ruhige Fläche (kein Bonieren).
class _OrderPayAside extends StatelessWidget {
  const _OrderPayAside({required this.name, required this.onBack});

  final String name;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return ColoredBox(
      key: const Key('order-pay'),
      color: c.ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(
              minHeight: KassaTokens.receiptHeaderHeight,
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 16, 0),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(
                bottom: BorderSide(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
            ),
            child: Row(
              children: [
                Pressable(
                  key: const Key('order-pay-back'),
                  onTap: onBack,
                  minTapSize: const Size(
                    KassaTokens.minTap,
                    KassaTokens.minTap,
                  ),
                  child: Container(
                    height: KassaTokens.minTap,
                    padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 14, 0),
                    decoration: BoxDecoration(
                      color: c.fill,
                      borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          directionalIcon(
                            context,
                            ltr: LucideIcons.chevronLeft,
                            rtl: LucideIcons.chevronRight,
                          ),
                          size: 24,
                          color: c.ink,
                        ),
                        const SizedBox(width: KassaTokens.spaceXs),
                        Text(l.orderPayBack, style: text.labelLarge),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: KassaTokens.spaceXl),
                Flexible(
                  child: Text(
                    name,
                    key: const Key('order-pay-header'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.headlineMedium,
                  ),
                ),
                const SizedBox(width: KassaTokens.spaceXl),
                Expanded(
                  child: Text(
                    l.orderPay,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: c.ink2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Expanded(child: SizedBox.shrink()),
        ],
      ),
    );
  }
}

extension on _KassaScreenState {
  /// Die rechte Spalte der Bestellung [mode].
  Widget _orderPanel(
    OrderMode mode, {
    required bool canPlace,
    required VoidCallback? onOpenAmount,
    required bool kitchenOn,
    Set<String>? reprintStations,
    bool courses = false,
  }) {
    final l = L10n.of(context);
    final order = ref.watch(orderProvider(mode.orderId)).value;
    // Der Platz steht in der Datenbank (nach "Tisch wechseln" der neue);
    // solange die Bestellung noch nicht gespeichert ist, der vom Öffnen.
    final kind = order?.kind ?? mode.kind;
    final number = order?.number ?? mode.number;
    return OrderPanel(
      key: const Key('order-panel'),
      orderId: mode.orderId,
      name: switch (kind) {
        OrderKind.table => l.tablesTable(number),
        OrderKind.counter => l.tablesCounter(number),
      },
      order: order,
      placing: _placing,
      canPlace: canPlace,
      onTables: _leaveOrder,
      onPlace: _placeOrder,
      onPay: () {
        if (order != null && order.hasOpen) mode.onPay(order);
      },
      onMore: _openOrderMore,
      onOpenAmount: onOpenAmount,
      onTapLine: _tapOrderedLine,
      onReprintRound: kitchenOn ? _reprintRound : null,
      reprintStations: reprintStations,
      courses: courses,
      notice: const OutageBanner(),
    );
  }
}

/// Über dem Summenblock, nachdem die Karte mit Bar-Teil sicher nicht bezahlt
/// wurde: den Bar-Teil zurückgeben oder noch einmal versuchen, darunter der
/// Grund. Bleibt stehen, bis die Kassa ihn wegnimmt.
class SplitCardFailedNotice extends StatelessWidget {
  const SplitCardFailedNotice({
    super.key,
    required this.cashPartCents,
    required this.failure,
  });

  final int cashPartCents;
  final CardSaleFailed failure;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return Container(
      key: const Key('split-card-failed'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.warnBg,
        borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.splitCardFailed(ltrIsolate(context, formatEuro(cashPartCents))),
              style: text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.3,
                color: c.warnInk,
              ),
            ),
            const SizedBox(height: KassaTokens.spaceXxs),
            Text(
              cardSaleFailedText(context, failure),
              style: text.bodyMedium!.copyWith(color: c.warnInk),
            ),
          ],
        ),
      ),
    );
  }
}

/// Die rechte Spalte außer dem Bon bleibt über der Gestenleiste; der Streifen
/// darunter hat die Farbe der Spalte.
class _AboveBottomBar extends StatelessWidget {
  const _AboveBottomBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: KassaColors.of(context).card,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: child,
      ),
    );
  }
}
