import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_language.dart' show RegisterKind;
import '../../data/providers.dart';
import '../../domain/cart.dart';
import '../../domain/catalog.dart';
import '../../domain/discount.dart';
import '../../domain/order.dart';
import '../../domain/voucher.dart';
import '../login/session.dart';

/// Wofür der offene Bon gerade steht.
sealed class CartTarget {
  const CartTarget();
}

/// Der Sofort-Bon von heute (Imbiss und "Sofort kassieren"): sein Entwurf
/// liegt in den Einstellungen, wie in 1.12.0.
class InstantTarget extends CartTarget {
  const InstantTarget();
}

/// Der Entwurf (die Zeilen unter "Neu") der Bestellung [orderId] an
/// [kind] [number]. Jede Änderung schreibt ihn an die Bestellung.
class OrderDraftTarget extends CartTarget {
  const OrderDraftTarget({
    required this.orderId,
    required this.kind,
    required this.number,
  });

  final String orderId;
  final OrderKind kind;
  final int number;
}

/// Die Zahl-Ansicht der Bestellung [orderId]: die Zeilen sind fest, nichts
/// wird gespeichert.
class OrderPaymentTarget extends CartTarget {
  const OrderPaymentTarget({required this.orderId});

  final String orderId;
}

/// Hält das Ziel des offenen Bons. Nur der [CartController] stellt es um.
class CartTargetController extends Notifier<CartTarget> {
  @override
  CartTarget build() => const InstantTarget();

  void _set(CartTarget target) => state = target;
}

final cartTargetProvider = NotifierProvider<CartTargetController, CartTarget>(
  CartTargetController.new,
);

/// Der offene Bon der Kassa. Er gehört zur Kassa, nicht zur angemeldeten
/// Person: Abmelden und Anmelden lässt ihn stehen. Wohin eine Änderung geht,
/// sagt das Ziel ([cartTargetProvider]):
///
/// - [InstantTarget] (Vorgabe): Jede Änderung schreibt den Entwurf in die
///   Datenbank (ein leerer Bon löscht ihn), beim Start wird er einmal
///   gelesen. Genau wie in 1.12.0.
/// - [OrderDraftTarget]: Jede Änderung schreibt den Entwurf der Bestellung
///   ([OrderRepository.saveDraft]), nie den Sofort-Bon. "Pfand zurück", eine
///   Gutschein-Zeile, Rabatt und das Einlösen eines Gutscheins nimmt der Bon
///   hier nicht an (Spec 5.3: nur unter "Sofort kassieren", Rabatt erst beim
///   Zahlen).
/// - [OrderPaymentTarget]: Nichts wird gespeichert. Zeilen dazu, weg oder in
///   der Menge ändern geht nicht (still, ohne Fehler); Rabatt und Gutschein
///   gehen. [clear] leert nur den Bon im Speicher.
///
/// Der Sofort-Bon in der Datenbank wird nur im Ziel [InstantTarget]
/// angefasst; [backToInstant] liest ihn wieder.
class CartController extends Notifier<Cart> {
  bool _changed = false;

  /// Steigt bei jedem Wechsel des Ziels: ein Lesen des Sofort-Bons, das vor
  /// dem Wechsel begann, setzt danach nichts mehr.
  int _generation = 0;

  /// Zählt die Aufrufe von [editExistingOrder], [backToInstant] und das
  /// Setzen der Zahl-Ansicht ([payOrder]): Ein Aufruf, dem inzwischen ein
  /// anderer folgte, öffnet keine Bestellung mehr.
  int _openSeq = 0;

  /// Die Schreibvorgänge an den Entwurf einer Bestellung, als Kette: jeder
  /// beginnt erst, wenn der vorige fertig ist, in der Reihenfolge der
  /// Änderungen. "Bestellen" ([placeOrder]) reiht sich ein.
  Future<void> _orderWrites = Future.value();

  /// Je Bestellung, wie oft "Bestellen" gelungen ist: ein Schreibvorgang, der
  /// davor angestoßen wurde und erst danach dran ist, schreibt nichts.
  final Map<String, int> _placedCount = {};

  /// Bestellungen, an denen "Bestellen" gelungen ist und die seither nicht
  /// wieder geöffnet wurden ([editOrder]): an sie schreibt der Bon nichts.
  final Set<String> _sealed = {};

  CartTarget get _target => ref.read(cartTargetProvider);

  bool get _paying => _target is OrderPaymentTarget;

  bool get _drafting => _target is OrderDraftTarget;

  /// Die Kassa steht (nach den gelesenen Einstellungen) auf Imbiss: dann
  /// gibt es kein anderes Ziel als "Sofort".
  bool get _imbiss =>
      ref.read(settingsStreamProvider).value?.registerKind ==
      RegisterKind.imbiss;

  @override
  Cart build() {
    _restoreDraft();
    // Der offene Bon folgt dem Katalog, wie nach einem Neustart: neuer Preis,
    // neue Optionen, Zeilen ohne Artikel fallen weg.
    ref.listen(catalogStreamProvider, (_, next) {
      final catalog = next.value;
      if (catalog == null || state.isEmpty) return;
      _set(state.rebind(catalog));
    });
    // Der Abgleich brachte Neues zu Gutscheinen (eine Einlösung an einer
    // anderen Kassa): die gewählten Gutscheine mit dem Guthaben von jetzt.
    ref.listen(voucherArrivalsProvider, (_, _) => refreshVouchers());
    // Im Imbiss gibt es nur den Sofort-Bon: Steht die Art auf Imbiss (auch
    // nach einem Wechsel in den Einstellungen, während der Bon für eine
    // Bestellung stand), ist das Ziel wieder "Sofort" und der Sofort-Bon wird
    // neu gelesen. Gleich, welcher Bildschirm gerade zu sehen ist.
    // Nur ein Wechsel zählt: Im Imbiss steht der Bon für eine offene
    // Bestellung ([editExistingOrder]), auch wenn sich andere Einstellungen
    // ändern.
    ref.listen(settingsStreamProvider, (prev, next) {
      if (next.value?.registerKind != RegisterKind.imbiss) return;
      if (prev?.value?.registerKind == RegisterKind.imbiss) return;
      if (_target is InstantTarget) return;
      backToInstant();
    });
    return const Cart.empty();
  }

  void add(Item item, {List<ModifierOption> options = const []}) {
    if (_paying) return;
    _set(state.add(item, options: options));
  }

  /// Ein freier Betrag als eigene Zeile (siehe [Cart.addOpenAmount]).
  void addOpenAmount({required int amountCents, required TaxRate rate}) {
    if (_paying) return;
    _set(state.addOpenAmount(amountCents: amountCents, rate: rate));
  }

  /// Ein verkaufter Gutschein über [valueCents] als eigene Zeile (siehe
  /// [Cart.addVoucherSale]). Nur im Sofort-Bon.
  void addVoucherSale({required int valueCents}) {
    if (_target is! InstantTarget) return;
    _set(state.addVoucherSale(valueCents: valueCents));
  }

  /// Die Menge einer Zeile. Bei einer Zeile "Pfand zurück" geht sie über
  /// [Cart.setDepositReturn]: höchstens 99, 0 nimmt die Zeile weg. Eine
  /// Gutschein-Zeile hat immer die Menge 1: mehr ändert nichts.
  void setQuantity(String lineId, int quantity) {
    if (_paying) return;
    final line = state.lines.where((l) => l.lineId == lineId).firstOrNull;
    if (line != null && line.isVoucherSale && quantity > 1) return;
    if (line != null && line.isDepositReturn) {
      setDepositReturns({
        -line.item.depositCents: quantity.clamp(0, maxQuantity),
      });
      return;
    }
    _set(state.setQuantity(lineId, quantity));
  }

  /// Setzt jede Reihe des Blatts "Pfand zurück" in einem Schritt: je Betrag
  /// in Cent die Menge (0 nimmt die Zeile weg). Ändert sich nichts, bleibt
  /// der Bon, wie er ist. Nur im Sofort-Bon.
  void setDepositReturns(Map<int, int> quantityByCents) {
    if (_target is! InstantTarget) return;
    var next = state;
    for (final e in quantityByCents.entries) {
      if (next.depositReturnQuantity(e.key) == e.value) continue;
      next = next.setDepositReturn(depositCents: e.key, quantity: e.value);
    }
    if (identical(next, state)) return;
    _set(next);
  }

  void remove(String lineId) {
    if (_paying) return;
    _set(state.remove(lineId));
  }

  /// Setzt eine Trennlinie mit dem nächsten Gang (siehe [Cart.nextCourse]),
  /// mit dem abgerufenen Gang der Bestellung. Nur am Entwurf einer
  /// Bestellung; sonst und wenn es nicht geht, ändert sich nichts.
  void nextCourse() {
    final target = _target;
    if (target is! OrderDraftTarget) return;
    final called = ref.read(orderProvider(target.orderId)).value?.courseCalled;
    final next = state.nextCourse(called ?? 1);
    if (identical(next, state)) return;
    _set(next);
  }

  /// Nimmt die offene letzte Trennlinie wieder weg (siehe
  /// [Cart.removeOpenCourse]). Nur am Entwurf einer Bestellung.
  void removeOpenCourse() {
    if (!_drafting) return;
    final next = state.removeOpenCourse();
    if (identical(next, state)) return;
    _set(next);
  }

  /// Rabatt auf eine Zeile; null nimmt ihn weg. Nicht am Entwurf einer
  /// Bestellung.
  void setLineDiscount(String lineId, Discount? discount) {
    if (_drafting) return;
    _set(state.setLineDiscount(lineId, discount));
  }

  /// Rabatt auf den ganzen Bon; null nimmt ihn weg. Nicht am Entwurf einer
  /// Bestellung.
  void setReceiptDiscount(Discount? discount) {
    if (_drafting) return;
    _set(state.setReceiptDiscount(discount));
  }

  /// Leert den Bon. In der Zahl-Ansicht nur im Speicher.
  void clear() => _set(const Cart.empty());

  /// Nach dem Abschließen von [paid]: leert den Bon wie [clear], aber nur,
  /// wenn er noch für [paid] steht. Ein Bon aus "Sofort" leert nur den
  /// Sofort-Bon, ein Bon aus einer Bestellung nur deren Zahl-Ansicht. Hat
  /// das Ziel inzwischen gewechselt (etwa "Zurück" oder ein anderer Bereich,
  /// während gespeichert wurde), bleibt der Bon, wie er ist: so leert eine
  /// Zahlung einer Bestellung nie den Sofort-Bon und umgekehrt. Im Imbiss
  /// gibt es nur den Sofort-Bon: dort ist es genau [clear].
  void clearAfterSale(Cart paid) {
    final order = paid.order;
    final target = _target;
    final forPaid = order == null
        ? target is InstantTarget
        : target is OrderPaymentTarget && target.orderId == order.orderId;
    if (forPaid) clear();
  }

  /// Wählt [voucher] zum Bezahlen, nach den schon gewählten (siehe
  /// [Cart.applyVoucher]). Ist derselbe Gutschein schon gewählt, ändert sich
  /// nichts. Nicht am Entwurf einer Bestellung.
  void applyVoucher(AppliedVoucher voucher) {
    if (_drafting) return;
    if (state.vouchers.any((v) => v.voucherId == voucher.voucherId)) return;
    _set(state.applyVoucher(voucher));
  }

  /// Nimmt den gewählten Gutschein [voucherId] wieder vom Bon.
  void removeVoucher(String voucherId) {
    if (!state.vouchers.any((v) => v.voucherId == voucherId)) return;
    _set(state.removeVoucher(voucherId));
  }

  /// Liest das Guthaben jedes gewählten Gutscheins neu (nach den Bewegungen,
  /// die die Kassa kennt, und nach der Regel für Übung und echt): ein
  /// Gutschein ohne Guthaben fällt vom Bon, die anderen bekommen ihr neues
  /// Guthaben an ihrer Stelle. Läuft nach dem Laden des Entwurfs, nach einer
  /// verworfenen unklaren Kartenzahlung, wenn ein Guthaben beim Abschließen
  /// nicht mehr gereicht hat, und nach einem Abgleich. Ändert sich nichts,
  /// bleibt der Bon, wie er ist. Wirft nie: lässt sich nichts lesen, bleibt
  /// der Bon, das Abschließen prüft ohnehin noch einmal.
  Future<void> refreshVouchers() async {
    final chosen = state.vouchers;
    if (chosen.isEmpty) return;
    final fresh = <String, int>{};
    try {
      final onTest = await ref
          .read(receiptRepositoryProvider)
          .isTestReceiptNow();
      final vouchers = ref.read(voucherRepositoryProvider);
      for (final v in chosen) {
        fresh[v.voucherId] = usableVoucherBalance(
          await vouchers.byId(v.voucherId),
          onTestReceipt: onTest,
        );
      }
    } catch (_) {
      return;
    }
    if (!ref.mounted) return;
    var next = state;
    for (final MapEntry(key: id, value: cents) in fresh.entries) {
      final now = next.vouchers.where((v) => v.voucherId == id).firstOrNull;
      if (now == null) continue;
      if (cents <= 0) {
        next = next.removeVoucher(id);
      } else if (now.balanceCents != cents) {
        next = next.withVoucherBalance(id, cents);
      }
    }
    if (identical(next, state)) return;
    _set(next);
  }

  /// Setzt einen früheren Bon wieder ein ("Rückgängig"), aber nur auf einen
  /// leeren Bon: was inzwischen auf dem Bon liegt, wird nie ersetzt. In der
  /// Zahl-Ansicht nicht.
  void restore(Cart cart) {
    if (_paying) return;
    if (!state.isEmpty) return;
    _set(cart);
  }

  /// Der Bon wird zum Entwurf der Bestellung [orderId] an [kind] [number],
  /// mit [draft] (dem Entwurf, wie er an der Bestellung steht). Ab jetzt
  /// schreibt jede Änderung an die Bestellung; der Sofort-Bon bleibt in der
  /// Datenbank, wie er ist. Im Imbiss öffnet es nur eine Bestellung, die es
  /// schon gibt und die offen ist ([editExistingOrder]); sonst geschieht
  /// nichts. Im Imbiss beginnt es nie eine neue.
  void editOrder({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
  }) {
    if (_imbiss) {
      unawaited(
        editExistingOrder(
          orderId: orderId,
          kind: kind,
          number: number,
          draft: draft,
        ),
      );
      return;
    }
    _openDraft(orderId, kind, number, draft);
  }

  /// Wie [editOrder], aber nur für eine Bestellung, die es gibt und die offen
  /// ist (die Datenbank sagt es); erst danach steht der Bon auf ihrem
  /// Entwurf. Gibt es sie nicht (oder ist sie zu Ende), geschieht nichts und
  /// die Antwort ist falsch. Das ist der Weg des Imbiss zu seinen offenen
  /// Bestellungen: Er beginnt keine neue.
  Future<bool> editExistingOrder({
    required String orderId,
    required OrderKind kind,
    required int number,
    required Cart draft,
  }) async {
    // Ein Wechsel, der während des Lesens kommt ([backToInstant], ein neuer
    // Aufruf), gewinnt: dann öffnet dieser Aufruf nichts mehr.
    final seq = ++_openSeq;
    Order? order;
    try {
      order = await ref.read(orderRepositoryProvider).find(orderId);
    } catch (_) {
      order = null;
    }
    if (!ref.mounted ||
        seq != _openSeq ||
        order == null ||
        order.state != OrderState.open) {
      return false;
    }
    _openDraft(orderId, kind, number, draft);
    return true;
  }

  void _openDraft(String orderId, OrderKind kind, int number, Cart draft) {
    _openSeq++;
    _generation++;
    _sealed.remove(orderId);
    // Ein Lesen des Sofort-Bons vom Start setzt danach nichts mehr; ihn liest
    // [backToInstant].
    _changed = true;
    ref
        .read(cartTargetProvider.notifier)
        ._set(OrderDraftTarget(orderId: orderId, kind: kind, number: number));
    state = draft;
  }

  /// Die Bestellung [orderId], an deren Entwurf der Bon steht, liegt jetzt
  /// an [kind] [number] (von außen verschoben, Stufe 4b-1): nur das Ziel
  /// bekommt den neuen Platz. Der Bon und seine Schreibvorgänge bleiben, wie
  /// sie sind. Steht der Bon an keiner oder einer anderen Bestellung, oder
  /// stimmt der Platz schon, geschieht nichts.
  void followMove({
    required String orderId,
    required OrderKind kind,
    required int number,
  }) {
    final target = _target;
    if (target is! OrderDraftTarget || target.orderId != orderId) return;
    if (target.kind == kind && target.number == number) return;
    ref
        .read(cartTargetProvider.notifier)
        ._set(OrderDraftTarget(orderId: orderId, kind: kind, number: number));
  }

  /// Der Bon wird zur Zahl-Ansicht mit [orderCart] (Zeilen aus einer
  /// Bestellung, [Cart.order] gesetzt; sonst [ArgumentError]). Nichts wird
  /// gespeichert. Im Imbiss geschieht nichts, außer der Bon steht an einer
  /// Bestellung, die der Imbiss geöffnet hat.
  void payOrder(Cart orderCart) {
    final order = orderCart.order;
    if (order == null) {
      throw ArgumentError.value(orderCart, 'orderCart', 'ohne Bestellung');
    }
    // Im Imbiss nur für eine Bestellung, die er geöffnet hat.
    if (_imbiss && !_drafting) return;
    // Ein [editExistingOrder], das noch liest, öffnet danach nichts mehr: der
    // Entwurf läge sonst über der Zahl-Ansicht.
    _openSeq++;
    _generation++;
    _changed = true;
    ref
        .read(cartTargetProvider.notifier)
        ._set(OrderPaymentTarget(orderId: order.orderId));
    state = orderCart;
  }

  /// Zurück zum Sofort-Bon: liest ihn aus der Datenbank wie beim Start, mit
  /// der Speisekarte von jetzt. Erst wenn er gelesen ist, wechselt das Ziel:
  /// bis dahin bleibt der Bon, wie er war. Steht der Bon schon auf dem
  /// Sofort-Bon, geschieht nichts.
  Future<void> backToInstant() async {
    // Eine Bestellung, die [editExistingOrder] gerade liest, öffnet nicht
    // mehr.
    _openSeq++;
    if (_target is InstantTarget) return;
    final generation = ++_generation;
    final repo = ref.read(settingsRepositoryProvider);
    var cart = const Cart.empty();
    var unreadable = false;
    try {
      final raw = await repo.readDraft();
      if (raw != null) {
        final catalog = await ref.read(catalogRepositoryProvider).current();
        if (catalog != null) {
          cart = Cart.fromJson(
            jsonDecode(raw) as Map<String, dynamic>,
            catalog,
          );
          unreadable = cart.isEmpty;
        }
      }
    } catch (_) {
      unreadable = true;
    }
    if (!ref.mounted || generation != _generation) return;
    ref.read(cartTargetProvider.notifier)._set(const InstantTarget());
    _changed = true;
    state = cart;
    if (unreadable) {
      // Wie beim Start: ein Entwurf, den es nicht lesen kann, wird verworfen.
      await repo.writeDraft(null).catchError((Object _) {});
    }
    await refreshVouchers();
  }

  void _set(Cart cart) {
    _changed = true;
    state = cart;
    switch (_target) {
      case InstantTarget():
        _writeDraft(cart);
      case OrderDraftTarget(:final orderId, :final kind, :final number):
        _writeOrderDraft(orderId, kind, number, cart);
      case OrderPaymentTarget():
        break;
    }
  }

  /// "Bestellen" an der Bestellung, an der der Bon steht: [place] speichert
  /// die Zeilen des Bons von jetzt als Runde. Davor laufen die schon
  /// angestoßenen Schreibvorgänge des Entwurfs zu Ende; was danach
  /// angestoßen wird, wartet auf das Ergebnis. Gelingt es, ist der Bon im
  /// Speicher leer (ohne zu speichern), und bis die Bestellung wieder
  /// geöffnet wird ([editOrder]), schreibt nichts mehr an sie: kein Tipp,
  /// nicht der Abgleich mit der Speisekarte und kein Schreibvorgang, der
  /// noch wartet. Scheitert [place], bleibt alles, wie es war, und der
  /// Fehler kommt zurück. Steht der Bon nicht an einer Bestellung:
  /// [StateError].
  Future<T> placeOrder<T>(Future<T> Function(Cart lines) place) async {
    final target = _target;
    if (target is! OrderDraftTarget) {
      throw StateError('Der Bon steht an keiner Bestellung.');
    }
    final orderId = target.orderId;
    final lines = state;
    final before = _orderWrites;
    final done = Completer<void>();
    _orderWrites = done.future;
    try {
      await before;
      final result = await place(lines);
      _placedCount[orderId] = (_placedCount[orderId] ?? 0) + 1;
      _sealed.add(orderId);
      if (ref.mounted && identical(_target, target)) {
        _changed = true;
        state = const Cart.empty();
      }
      return result;
    } finally {
      done.complete();
    }
  }

  /// Führt [run] aus, wenn die schon angestoßenen Schreibvorgänge des
  /// Entwurfs zu Ende sind; was danach angestoßen wird, wartet auf das
  /// Ergebnis. So liest ein Storno an der Bestellung den Entwurf, wie ihn der
  /// Bon zeigt. Der Bon selbst ändert sich nicht. Ein Fehler kommt zurück.
  Future<T> afterDraftWrites<T>(Future<T> Function() run) async {
    final before = _orderWrites;
    final done = Completer<void>();
    _orderWrites = done.future;
    try {
      await before;
      return await run();
    } finally {
      done.complete();
    }
  }

  void _writeOrderDraft(String orderId, OrderKind kind, int number, Cart cart) {
    if (_sealed.contains(orderId)) return;
    final staff = ref.read(sessionProvider);
    // Ohne angemeldete Person entsteht keine Bestellung; es tippt dann auch
    // niemand.
    if (staff == null) return;
    final orders = ref.read(orderRepositoryProvider);
    final placed = _placedCount[orderId] ?? 0;
    // Wie beim Sofort-Bon wartet der Bildschirm nicht auf die Datenbank. Die
    // Schreibvorgänge laufen nacheinander: ein älterer Stand überholt nie
    // einen neueren.
    _orderWrites = _orderWrites.then((_) {
      if ((_placedCount[orderId] ?? 0) != placed) return null;
      return orders
          .saveDraft(
            orderId: orderId,
            kind: kind,
            number: number,
            draft: cart,
            staff: staff,
          )
          .catchError((Object _) {});
    });
  }

  void _writeDraft(Cart cart) {
    final json = cart.isEmpty ? null : jsonEncode(cart.toJson());
    // Der Bildschirm wartet nicht auf die Datenbank. Ein Fehler beim
    // Speichern darf das Bonieren nicht stören.
    ref
        .read(settingsRepositoryProvider)
        .writeDraft(json)
        .catchError((Object _) {});
  }

  Future<void> _restoreDraft() async {
    final repo = ref.read(settingsRepositoryProvider);
    try {
      final raw = await repo.readDraft();
      if (raw == null) return;
      final catalog = await ref.read(catalogProvider.future);
      if (!ref.mounted) return;
      if (catalog == null) return;
      final cart = Cart.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
        catalog,
      );
      if (_changed) return;
      if (cart.isEmpty) {
        await repo.writeDraft(null);
        return;
      }
      state = cart;
      // Die gewählten Gutscheine mit dem Guthaben von jetzt.
      await refreshVouchers();
    } catch (_) {
      // Ein Entwurf, den es nicht lesen kann, wird verworfen.
      if (ref.mounted && !_changed) {
        await repo.writeDraft(null).catchError((Object _) {});
      }
    }
  }
}

final cartProvider = NotifierProvider<CartController, Cart>(CartController.new);
