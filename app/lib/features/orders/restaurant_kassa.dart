// Der Bereich "Kassa" im Restaurant: zuerst die Übersicht "Tische", von dort
// "Sofort kassieren" (die Kassa von heute mit der Taste "Tische") oder eine
// Bestellung.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../data/order_repository.dart' show OrderSummary;
import '../../data/providers.dart';
import '../../domain/cart.dart';
import '../../domain/order.dart';
import '../kassa/cart_controller.dart';
import '../kassa/kassa_screen.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/undo_toast.dart';
import '../kassa/unclear_card_payment.dart' show unclearCardPaymentsProvider;
import '../login/auto_logout.dart';
import '../login/session.dart';
import 'pay_choice_sheet.dart';
import 'split_screen.dart';
import 'tables_screen.dart';

/// Was der Bereich "Kassa" im Restaurant zeigt.
sealed class _View {
  const _View();
}

/// Die Übersicht "Tische".
class _Tables extends _View {
  const _Tables();
}

/// "Sofort kassieren".
class _Instant extends _View {
  const _Instant();
}

/// Die Bestellung [orderId] an [kind] [number] ist offen am Bildschirm. Der
/// Bon steht auf ihrem Entwurf. Mit [choosing] steht in der rechten Spalte
/// die Wahl "Alles" oder "Getrennt" für diese Bestellung.
class _Order extends _View {
  const _Order({
    required this.orderId,
    required this.kind,
    required this.number,
    this.choosing,
  });

  final String orderId;
  final OrderKind kind;
  final int number;
  final Order? choosing;
}

/// "Getrennt": die offenen Stück von [order] aufteilen.
class _Split extends _View {
  const _Split(this.order);

  final Order order;
}

/// Die Zahl-Ansicht ([OrderPayMode]) mit dem Bon [cart] für Stück der
/// Bestellung [orderId] an [kind] [number]; der Bon steht dafür auf der
/// Zahl-Ansicht ([CartController.payOrder]).
class _Pay extends _View {
  const _Pay({
    required this.orderId,
    required this.kind,
    required this.number,
    required this.cart,
  });

  final String orderId;
  final OrderKind kind;
  final int number;
  final Cart cart;
}

/// Der Bereich "Kassa" bei Art Restaurant. Beginnt immer mit der Übersicht,
/// auch nach einem Wechsel der Art in den Einstellungen.
///
/// Wer eine Bestellung verlässt ("Tische", nach "Bestellen", "Zurück" des
/// Tablets, gesperrt oder zu Ende, ein anderer Bereich, Abmelden), kommt zur
/// Übersicht, und der Bon steht wieder auf dem Sofort-Bon.
///
/// "Zahlen" in der Bestellung zeigt in der rechten Spalte die Wahl "Alles"
/// oder "Getrennt" ([PayChoiceSheet]); mit genau einem offenen Stück geht es
/// gleich wie "Alles". "Getrennt" führt zum Aufteilen ([SplitScreen]) über
/// die ganze Breite. "Zurück" (in der Wahl, beim Aufteilen oder am Tablet)
/// führt wieder zur Bestellung, ohne etwas zu ändern. Am Ende steht der Bon
/// für die Zahl-Ansicht fest ([payCartOf]), und die Kassa zeigt ihn dort
/// ([OrderPayMode]). "Zurück" der Zahl-Ansicht führt zur Bestellung (die
/// Auswahl ist weg); nach "Verkauf fertig" führt "Nächste Rechnung" zu
/// "Getrennt" mit dem Rest, frisch aus der Datenbank, und "Fertig" zur
/// Übersicht. Wohin es auch geht: Die Bestellung steht nur mit dem Bon auf
/// ihrem Entwurf da, die Übersicht nur mit dem Sofort-Bon (gesichert an
/// einer Stelle, `_show`). Lässt sich die Bestellung dabei nicht lesen,
/// geht es zur Übersicht.
///
/// Mit [onlyOpen] (der Imbiss mit offenen Bestellungen) beginnt sie mit der
/// Übersicht der offenen Bestellungen ([TablesScreen.onlyOpen]): keine neue
/// Bestellung, kein "Sofort kassieren". [onBackToKassa] führt zum Bon des
/// Imbiss: nach "Zurück zur Kassa" und sobald keine Bestellung mehr offen ist.
class RestaurantKassa extends ConsumerStatefulWidget {
  const RestaurantKassa({super.key, this.onlyOpen = false, this.onBackToKassa});

  final bool onlyOpen;
  final VoidCallback? onBackToKassa;

  /// Der Bon, den [state] (der Zustand einer [RestaurantKassa]) für die
  /// Zahl-Ansicht hält; null ohne.
  @visibleForTesting
  static Cart? payCartOf(State state) =>
      switch ((state as _RestaurantKassaState)._view) {
        _Pay(:final cart) => cart,
        _ => null,
      };

  @override
  ConsumerState<RestaurantKassa> createState() => _RestaurantKassaState();
}

class _RestaurantKassaState extends ConsumerState<RestaurantKassa> {
  _View _view = const _Tables();

  /// Der Hinweis "Tisch 5 gehört Anna." für die Übersicht, nachdem der Weg in
  /// eine Bestellung sie abgelehnt hat ([_mayOpen]). Gilt nur, solange die
  /// Übersicht steht; jede andere Ansicht nimmt ihn weg.
  NotYours? _notYours;

  /// Für [dispose]: dort gibt es kein `ref` mehr.
  late final CartController _cart = ref.read(cartProvider.notifier);

  /// Die einzige Stelle, die die Ansicht wechselt. Sie sichert das Ziel des
  /// Bons: Die Übersicht (wie "Getrennt" und "Sofort kassieren") geht nie mit
  /// dem Bon einer Bestellung einher ([CartController.backToInstant], tut
  /// nichts, wenn er schon der Sofort-Bon ist). Die Bestellung zeigt sie nur,
  /// wenn der Bon auf ihrem Entwurf steht; sonst liest sie die Bestellung
  /// frisch und öffnet sie mit ihrem Entwurf ([_reopen]).
  void _show(_View view) {
    if (view is _Order && !_editing(view.orderId)) {
      unawaited(_reopen(view.orderId));
      return;
    }
    setState(() {
      _view = view;
      if (view is! _Tables) _notYours = null;
    });
    if (view is _Tables) unawaited(_cart.backToInstant());
  }

  /// Prüft vor dem Öffnen von [order] noch einmal die Regel "Nur wer
  /// zuständig ist" ([mayOpenOrder]; Schutz, falls ein anderer Weg als die
  /// Übersicht dazukommt). Bei nein: zurück zur Übersicht mit dem Hinweis.
  /// Hat inzwischen etwas anderes die Ansicht gewechselt ([from] ist nicht
  /// mehr die Ansicht), ändert sich nichts. `true`: weiter öffnen.
  Future<bool> _mayOpen(Order order, _View from) async {
    final may = mayOpenOrder(ref, order.ownerId);
    final ok = may is bool ? may : await may;
    if (!mounted || !identical(_view, from)) return false;
    if (ok) return true;
    _notYours = NotYours(
      kind: order.kind,
      number: order.number,
      owner: order.ownerName,
    );
    if (_view is _Tables) {
      // Die Übersicht steht schon: nur der Hinweis kommt dazu.
      setState(() {});
    } else {
      _leaveOrder();
    }
    return false;
  }

  /// Der Bon steht auf dem Entwurf der Bestellung [orderId].
  bool _editing(String orderId) => switch (ref.read(cartTargetProvider)) {
    OrderDraftTarget(orderId: final id) => id == orderId,
    _ => false,
  };

  /// Öffnet die Bestellung [orderId] mit ihrem Entwurf, frisch gelesen. Ist
  /// sie weg, gesperrt oder zu Ende, oder lässt sie sich nicht lesen: die
  /// Übersicht mit dem Sofort-Bon. Hat inzwischen etwas anderes die Ansicht
  /// gewechselt, bleibt diese.
  Future<void> _reopen(String orderId) async {
    final from = _view;
    Order? order;
    try {
      order = await ref.read(orderRepositoryProvider).find(orderId);
    } catch (_) {
      order = null;
    }
    if (!mounted || !identical(_view, from)) return;
    if (order == null || order.isLocked || order.state != OrderState.open) {
      _leaveOrder();
      return;
    }
    if (!await _mayOpen(order, from)) return;
    _edit(order.id, order.kind, order.number, order.draft);
  }

  @override
  void initState() {
    super.initState();
    // Gleich lesen, damit [dispose] es hat.
    _cart;
  }

  @override
  void dispose() {
    // Der Bereich geht (anderer Bereich, Einstellungen, Abmelden): stand der
    // Bon für eine Bestellung, ist er wieder der Sofort-Bon. Der Entwurf der
    // Bestellung ist schon gespeichert.
    unawaited(_cart.backToInstant());
    super.dispose();
  }

  /// "Sofort kassieren": der Bon ist der Sofort-Bon (stand er für eine
  /// Bestellung, liest die Kassa ihn neu), dann die Kassa von heute.
  Future<void> _openInstant() async {
    await _cart.backToInstant();
    if (mounted) _show(const _Instant());
  }

  /// Öffnet eine Bestellung: der Bon wird ihr Entwurf.
  void _edit(String orderId, OrderKind kind, int number, Cart draft) {
    if (widget.onlyOpen) {
      unawaited(_editExisting(orderId, kind, number, draft));
      return;
    }
    _cart.editOrder(orderId: orderId, kind: kind, number: number, draft: draft);
    // Hat [CartController.editOrder] nichts getan (etwa im Imbiss bei einer
    // neuen Bestellung, oder die Art wechselte, während dieser Bereich lebt),
    // endet es nach diesem einen Versuch in der Übersicht: [_show] würde die
    // Bestellung sonst wieder lesen und wieder hierher kommen, ohne Ende.
    if (!_editing(orderId)) {
      _leaveOrder();
      return;
    }
    _show(_Order(orderId: orderId, kind: kind, number: number));
  }

  /// Im Imbiss: der Bon wird der Entwurf einer Bestellung, die es gibt und
  /// die offen ist (der Imbiss beginnt keine neue); erst dann die Ansicht.
  Future<void> _editExisting(
    String orderId,
    OrderKind kind,
    int number,
    Cart draft,
  ) async {
    final from = _view;
    final opened = await _cart.editExistingOrder(
      orderId: orderId,
      kind: kind,
      number: number,
      draft: draft,
    );
    if (!mounted || !opened || !identical(_view, from)) return;
    _show(_Order(orderId: orderId, kind: kind, number: number));
  }

  /// Ein freier Tisch: eine neue Bestellung. Gespeichert ist sie erst mit
  /// der ersten Zeile.
  void _openTable(int number) =>
      _edit(const Uuid().v4(), OrderKind.table, number, const Cart.empty());

  /// Eine offene Bestellung mit ihrem Entwurf. Ist sie inzwischen gesperrt
  /// oder zu Ende, bleibt die Übersicht. Ist an ihr nichts mehr offen und
  /// liest sich "Neu" leer (sein Artikel ist aus der Speisekarte gelöscht),
  /// schreibt sie den leeren Entwurf zurück: Damit ist die Bestellung zu
  /// Ende ([OrderRepository.saveDraft]), und die Übersicht bleibt. Wartet
  /// noch ein Gang (0 € auf der Kachel), geht sie auf.
  Future<void> _openOrder(String orderId) async {
    final orders = ref.read(orderRepositoryProvider);
    final order = await orders.find(orderId);
    if (!mounted || order == null) return;
    if (order.isLocked || order.state != OrderState.open) return;
    if (_view is! _Tables) return;
    if (!await _mayOpen(order, _view)) return;
    final staff = ref.read(sessionProvider);
    // Wartet ein Gang, geht die Bestellung nicht zu Ende: ein Tipp öffnet sie.
    if (order.lines.isNotEmpty &&
        !order.hasOpen &&
        !order.hasWaiting &&
        order.draft.isEmpty &&
        staff != null) {
      await orders.saveDraft(
        orderId: order.id,
        kind: order.kind,
        number: order.number,
        draft: const Cart.empty(),
        staff: staff,
      );
      if (mounted) _saidDone(order.kind, order.number);
      return;
    }
    _edit(order.id, order.kind, order.number, order.draft);
  }

  /// Die Bestellung ist zu Ende, ohne dass jemand zahlt: die Kassa sagt es
  /// kurz ("Tisch 2 ist erledigt.", `order-done-toast`).
  void _saidDone(OrderKind kind, int number) {
    final l = L10n.of(context);
    showUndoToast(
      context,
      message: l.orderDoneToast(switch (kind) {
        OrderKind.table => l.tablesTable(number),
        OrderKind.counter => l.tablesCounter(number),
      }),
      viewKey: const Key('order-done-toast'),
      liveRegion: true,
    );
  }

  /// Eine neue Bestellung an der Theke mit der nächsten freien Nummer.
  Future<void> _newCounter() async {
    final number = await ref.read(orderRepositoryProvider).nextCounterNumber();
    if (!mounted || _view is! _Tables) return;
    _edit(const Uuid().v4(), OrderKind.counter, number, const Cart.empty());
  }

  /// Zurück zur Übersicht; der Bon wird wieder der Sofort-Bon ([_show]). Die
  /// Übersicht steht sofort da, sie wartet nicht auf das Lesen des
  /// Sofort-Bons.
  void _leaveOrder() {
    if (!mounted) return;
    _show(const _Tables());
  }

  /// Zurück in die Bestellung von [order], ohne Wahl. Steht der Bon nicht
  /// mehr auf ihrem Entwurf (etwa "Getrennt" nach "Nächste Rechnung"),
  /// öffnet [_show] sie frisch gelesen mit ihrem Entwurf.
  void _backToOrder(Order order) =>
      _show(_Order(orderId: order.id, kind: order.kind, number: order.number));

  /// Nach "Tisch wechseln": die Ansicht und das Ziel des Bons bekommen den
  /// neuen Platz von [order] (aus der Datenbank). "Neu" ist dabei leer.
  void _moved(Order order) {
    if (_view case _Order(:final orderId) when orderId == order.id) {
      _edit(order.id, order.kind, order.number, order.draft);
    }
  }

  /// Die offenen Bestellungen haben sich geändert, während eine Bestellung
  /// am Bildschirm ist (Stufe 4b-1: ein Handgerät schreibt mit). Liegt die
  /// Bestellung jetzt an einem anderen Platz (von außen verschoben), folgen
  /// ihr die Ansicht und das Ziel des Bons; "Neu" bleibt. Ist sie noch nicht
  /// gespeichert und ist an ihrem Tisch von außen eine Bestellung entstanden,
  /// geht es in diese ([_joinOutside]).
  void _followOutside(List<OrderSummary> open) {
    final view = _view;
    if (view is! _Order || !_editing(view.orderId)) return;
    final mine = open.where((o) => o.id == view.orderId).firstOrNull;
    if (mine != null) {
      if (mine.kind == view.kind && mine.number == view.number) return;
      _cart.followMove(
        orderId: mine.id,
        kind: mine.kind,
        number: mine.number,
      );
      _show(
        _Order(
          orderId: mine.id,
          kind: mine.kind,
          number: mine.number,
          choosing: view.choosing,
        ),
      );
      return;
    }
    // Nur am Tisch: die Theke vergibt jeder Bestellung ihre eigene Nummer.
    if (widget.onlyOpen || view.kind != OrderKind.table) return;
    final other = open
        .where((o) => o.kind == view.kind && o.number == view.number)
        .firstOrNull;
    if (other != null) unawaited(_joinOutside(view, other.id));
  }

  /// Die Bestellung von [from] ist nicht gespeichert, an ihrem Platz ist von
  /// außen [otherId] mit einer Runde entstanden: Eine Bestellung am Tisch,
  /// nicht zwei. Darf
  /// die Person sie öffnen ([_mayOpen]), steht der Bon jetzt auf ihrem
  /// Entwurf, und was eben unter "Neu" lag, kommt dazu. Sonst die Übersicht
  /// mit dem Hinweis "Tisch 5 gehört Anna.". Ist die eigene Bestellung doch
  /// gespeichert, oder hat inzwischen etwas anderes die Ansicht gewechselt,
  /// ändert sich nichts.
  Future<void> _joinOutside(_Order from, String otherId) async {
    final orders = ref.read(orderRepositoryProvider);
    Order? mine;
    Order? other;
    try {
      mine = await orders.find(from.orderId);
      other = await orders.find(otherId);
    } catch (_) {
      return;
    }
    if (!mounted || !identical(_view, from)) return;
    if (mine != null || other == null) return;
    if (other.isLocked || other.state != OrderState.open) return;
    // Ein Handgerät legt eine Bestellung nur mit einer Runde an; eine
    // Bestellung nur mit Entwurf bleibt, wie in 1.16.0, eine andere.
    if (other.lines.isEmpty) return;
    if (!await _mayOpen(other, from)) return;
    final pending = ref.read(cartProvider);
    _edit(other.id, other.kind, other.number, other.draft);
    if (!pending.isEmpty && _editing(other.id)) _cart.restore(pending);
  }

  /// "Zahlen": die Wahl "Alles" oder "Getrennt"; mit genau einem offenen
  /// Stück gleich "Alles".
  void _pay(Order order) {
    final units = order.openLines.fold(0, (s, l) => s + l.openQuantity);
    if (units == 0) return;
    if (units == 1) return _payAll(order);
    _show(
      _Order(
        orderId: order.id,
        kind: order.kind,
        number: order.number,
        choosing: order,
      ),
    );
  }

  /// "Alles": ein Bon mit allen offenen Stück.
  void _payAll(Order order) => _toPay(
    order,
    Cart.forOrder(CartOrderRef(orderId: order.id, name: order.nameDe), [
      for (final l in order.openLines) (line: l, quantity: l.openQuantity),
    ]),
  );

  /// Der Bon [cart] ist fertig: der Bon der Kassa wird die Zahl-Ansicht
  /// (der Entwurf der Bestellung bleibt an ihr gespeichert), dann die
  /// Zahl-Ansicht.
  void _toPay(Order order, Cart cart) {
    _cart.payOrder(cart);
    // Hat [CartController.payOrder] nichts getan (im Imbiss steht der Bon
    // nicht an der Bestellung), zeigt die Kassa nie die Zahl-Ansicht mit dem
    // falschen Bon: zurück zur Übersicht. Die Zahl-Ansicht gilt nur, wenn der
    // Bon jetzt wirklich für diese Bestellung und diesen Bon steht (ein
    // altes Ziel mit leerem Bon zählt nicht).
    final target = ref.read(cartTargetProvider);
    if (target is! OrderPaymentTarget ||
        target.orderId != order.id ||
        !identical(ref.read(cartProvider), cart)) {
      _leaveOrder();
      return;
    }
    _show(
      _Pay(
        orderId: order.id,
        kind: order.kind,
        number: order.number,
        cart: cart,
      ),
    );
  }

  /// "Zurück" in der Zahl-Ansicht: der Bon der Zahl-Ansicht ist verworfen
  /// (der Rabatt und die gewählten Gutscheine sind weg), dann die Bestellung
  /// mit ihrem Entwurf, wie sie jetzt gespeichert ist. Der Bon wechselt
  /// dabei direkt auf ihren Entwurf ([CartController.editOrder]); den
  /// Sofort-Bon hat die Zahl-Ansicht nie angefasst, er liegt unverändert in
  /// der Datenbank. (Ein [CartController.backToInstant] davor würde nur für
  /// einen Augenblick den Sofort-Bon in der Zahl-Ansicht zeigen.) Ist die
  /// Bestellung inzwischen gesperrt oder zu Ende, oder lässt sie sich nicht
  /// lesen: die Übersicht, mit dem Sofort-Bon ([_reopen]).
  Future<void> _payBack(String orderId) => _reopen(orderId);

  /// Nach dem Kassieren, wenn die Kassa zur Übersicht geht: meldet ab, wenn
  /// "Nach jeder Bestellung abmelden" an ist. Eine unklare Kartenzahlung
  /// geht denselben Weg, sperrt aber die Bestellung ([Order.isLocked]); die
  /// Frage dazu liegt dann über der Übersicht, und es wird nicht abgemeldet
  /// (ebenso nicht, wenn sich die Bestellung nicht lesen lässt oder die
  /// Kassa inzwischen nicht mehr bei der Übersicht steht).
  Future<void> _logoutIfNotLocked(String orderId) async {
    Order? order;
    try {
      order = await ref.read(orderRepositoryProvider).find(orderId);
    } catch (_) {
      return;
    }
    if (!mounted || _view is! _Tables) return;
    if (order == null || order.isLocked) return;
    logoutAfterOrderIfSet(ref);
  }

  /// Nach "Verkauf fertig" (oder einer unklaren Kartenzahlung): der Bon wird
  /// wieder der Sofort-Bon. Mit [orderOpen] "Getrennt" mit dem, was jetzt
  /// noch offen ist (frisch gelesen); sonst, wenn doch nichts mehr offen ist
  /// oder sich nichts lesen lässt, die Übersicht.
  Future<void> _payNext(String orderId, {required bool orderOpen}) async {
    if (!orderOpen) {
      _leaveOrder();
      unawaited(_logoutIfNotLocked(orderId));
      return;
    }
    final from = _view;
    Order? order;
    var opened = true;
    try {
      // Im Imbiss bleibt der Bon an der Bestellung (ihr Entwurf): "Getrennt"
      // zahlt den Rest gegen sie, und der Sofort-Bon des Imbiss bleibt, wie
      // er ist ([CartController.payOrder] gilt dort nur für sie). Im
      // Restaurant wird der Bon wieder der Sofort-Bon.
      if (!widget.onlyOpen) await _cart.backToInstant();
      order = await ref.read(orderRepositoryProvider).find(orderId);
      if (widget.onlyOpen &&
          order != null &&
          !order.isLocked &&
          order.state == OrderState.open &&
          order.hasOpen) {
        opened = await _cart.editExistingOrder(
          orderId: order.id,
          kind: order.kind,
          number: order.number,
          draft: order.draft,
        );
      }
    } catch (_) {
      order = null;
    }
    if (!mounted || !identical(_view, from)) return;
    // Ließ sich die Bestellung nicht öffnen (ein Lesefehler, oder sie wurde
    // inzwischen beendet), stünde der Bon noch am alten Ziel: wie bei einer
    // Bestellung, die weg ist, geht es zur Übersicht.
    if (!opened ||
        order == null ||
        order.isLocked ||
        order.state != OrderState.open ||
        !order.hasOpen) {
      _leaveOrder();
      if (order != null && !order.isLocked) logoutAfterOrderIfSet(ref);
      return;
    }
    _show(_Split(order));
  }

  /// Die Bestellung am Bildschirm, mit [sheet] in der rechten Spalte statt
  /// der Bestellung. "Zurück" des Tablets schließt [sheet] (über
  /// [onSheetBack]), sonst verlässt es die Bestellung. Das Blatt zur
  /// unklaren Kartenzahlung hat Vorrang.
  Widget _orderScreen(
    String orderId,
    OrderKind kind,
    int number, {
    Widget? sheet,
    VoidCallback? onSheetBack,
  }) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      if (ref.read(unclearCardPaymentsProvider).isNotEmpty) return;
      (onSheetBack ?? _leaveOrder)();
    },
    child: KassaScreen(
      key: ValueKey('order-$orderId'),
      mode: OrderMode(
        orderId: orderId,
        kind: kind,
        number: number,
        onTables: _leaveOrder,
        onPay: _pay,
        onMoved: _moved,
        sheet: sheet,
      ),
    ),
  );

  /// Im Imbiss: schon zurück zum Bon gerufen.
  bool _backed = false;

  /// Zurück zum Bon des Imbiss, genau einmal.
  void _backToKassa() {
    if (_backed || !mounted) return;
    _backed = true;
    widget.onBackToKassa?.call();
  }

  @override
  Widget build(BuildContext context) {
    // Im Imbiss: Ist keine Bestellung mehr offen und steht die Übersicht da
    // (nicht mitten in einer Bestellung oder beim Bezahlen), geht es zurück
    // zum Bon.
    if (widget.onlyOpen && _view is _Tables) {
      final open = ref.watch(openOrdersProvider);
      if (open.hasValue && open.requireValue.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _backToKassa());
      }
    }
    // "Getrennt" und die Zahl-Ansicht lesen die Bestellung nicht selbst. Ohne
    // einen, der zuhört, ginge ihr Strom weg, und beim "Zurück" stünde die
    // Bestellung im ersten Bild leer da (ohne Runden, mit einer Taste
    // "Bestellen" ohne Wirkung), bis der Strom wieder liefert.
    final held = switch (_view) {
      _Split(:final order) => order.id,
      _Pay(:final orderId) => orderId,
      _ => null,
    };
    if (held != null) ref.listen(orderProvider(held), (_, _) {});
    // Eine Bestellung ist am Bildschirm: Änderungen von außen (Stufe 4b-1).
    if (_view is _Order) {
      ref.listen(openOrdersProvider, (_, next) {
        if (next.value case final open?) _followOutside(open);
      });
    }
    return switch (_view) {
      _Instant() => KassaScreen(
        key: const Key('restaurant-instant'),
        mode: InstantMode(onTables: () => _show(const _Tables())),
      ),
      _Order(:final orderId, :final kind, :final number, :final choosing) =>
        _orderScreen(
          orderId,
          kind,
          number,
          sheet: choosing == null
              ? null
              : PayChoiceSheet(
                  order: choosing,
                  onAll: () => _payAll(choosing),
                  onSplit: () => _show(_Split(choosing)),
                  onBack: () => _backToOrder(choosing),
                ),
          onSheetBack: choosing == null ? null : () => _backToOrder(choosing),
        ),
      _Split(:final order) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (ref.read(unclearCardPaymentsProvider).isNotEmpty) return;
          _backToOrder(order);
        },
        child: SplitScreen(
          order: order,
          onContinue: (cart) => _toPay(order, cart),
          onBack: () => _backToOrder(order),
        ),
      ),
      // Das Zurück des Tablets fängt die Zahl-Ansicht selbst ab.
      _Pay(:final orderId, :final kind, :final number) => KassaScreen(
        key: ValueKey('order-pay-$orderId'),
        mode: OrderPayMode(
          orderId: orderId,
          name: switch (kind) {
            OrderKind.table => L10n.of(context).tablesTable(number),
            OrderKind.counter => L10n.of(context).tablesCounter(number),
          },
          onBack: () => unawaited(_payBack(orderId)),
          onNext: ({required orderOpen}) =>
              unawaited(_payNext(orderId, orderOpen: orderOpen)),
        ),
      ),
      _Tables() => TablesScreen(
        onlyOpen: widget.onlyOpen,
        onInstant: widget.onlyOpen ? _backToKassa : _openInstant,
        onOpenTable: _openTable,
        onOpenOrder: _openOrder,
        onNewCounter: _newCounter,
        notYours: _notYours,
      ),
    };
  }
}
