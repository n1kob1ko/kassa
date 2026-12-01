// Stufe 4b-1 (Spec 5.3, 5.5): die Bestellung am Handgerät, hochkant. Oben
// "Zurück" und der Platz, darunter die Reiter "Karte" und "Bestellt (n)",
// unten immer der Balken mit "Bestellen". Alles kommt aus dem Stand der
// Kassa; "Neu" liegt in HandheldDrafts. "Bestellen" geht nur über
// HandheldDrafts.place: einmal je Tipp, nie von selbst noch einmal.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cart.dart';
import '../../domain/catalog.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart' show LinkPhase;
import '../../remote/mirror.dart';
import '../../remote/remote_providers.dart';
import '../../ui/ltr.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart' show UndoToastView;
import 'handheld_commands.dart';
import 'handheld_drafts.dart';
import 'handheld_menu_tab.dart';
import 'handheld_modifier_screen.dart';
import 'handheld_new_sheet.dart';
import 'handheld_order_bar.dart';
import 'handheld_tables_screen.dart' show HandheldTarget;

/// Die Bestellung an [target]. "Zurück" (`handheld-order-back`, auch die
/// Zurück-Geste) ruft [onTables]. Reiter: "Karte" (`hh-tab-menu`) und
/// "Bestellt (n)" (`hh-tab-ordered`; der Inhalt kommt in Task 14). Hat die
/// Kassa die Runde gespeichert, ruft der Bildschirm [onPlaced] (ohne:
/// [onTables]).
class HandheldOrderScreen extends ConsumerStatefulWidget {
  const HandheldOrderScreen({
    super.key,
    required this.target,
    required this.onTables,
    this.onPlaced,
  });

  final HandheldTarget target;
  final VoidCallback onTables;
  final ValueChanged<Placed>? onPlaced;

  @override
  ConsumerState<HandheldOrderScreen> createState() =>
      _HandheldOrderScreenState();
}

enum _Tab { menu, ordered }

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

  String get _place => widget.target.place;

  HandheldDrafts get _drafts => ref.read(handheldDraftsProvider);

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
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

  /// Die offene Bestellung an diesem Platz im Stand der Kassa.
  Order? _orderIn(RegisterMirror mirror) {
    final t = widget.target;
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
    if (mirror == null) {
      return ColoredBox(color: c.ground, child: const SizedBox.expand());
    }
    return ValueListenableBuilder<Map<String, HandheldDraft>>(
      valueListenable: drafts,
      builder: (context, map, _) => _build(context, mirror, map[_place]),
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
    final quantities = <String, int>{};
    for (final x in cart.lines) {
      quantities[x.item.id] = (quantities[x.item.id] ?? 0) + x.quantity;
    }
    final count = cart.lines.fold<int>(0, (s, x) => s + x.quantity);
    final online = ref.watch(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
    );
    final inDoubt = draft?.inDoubt ?? false;
    final locked = _sending || inDoubt;
    final canPlace = !cart.isEmpty && !locked && online;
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

    final Widget content = switch (_tab) {
      _Tab.menu => HandheldMenuTab(
        catalog: catalog,
        soldOut: mirror.soldOut,
        quantities: quantities,
        onItem: (item) {
          if (!locked) _onItem(catalog, item);
        },
      ),
      // Task 14 zeigt hier, was schon bestellt ist.
      _Tab.ordered => const SizedBox.expand(key: Key('hh-ordered')),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_sheetOpen) {
          setState(() => _sheetOpen = false);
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
            ),
            _Tabs(
              tab: _tab,
              ordered: ordered,
              onSelect: (t) => setState(() {
                _tab = t;
                _sheetOpen = false;
              }),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: content),
                  Positioned.fill(
                    child: AnimatedSwitcher(
                      duration: duration,
                      child: !_sheetOpen
                          ? const SizedBox.shrink()
                          : _SheetLayer(
                              onClose: () =>
                                  setState(() => _sheetOpen = false),
                              child: HandheldNewSheet(
                                cart: cart,
                                soldOut: mirror.soldOut,
                                courses: mirror.config.coursesEnabled,
                                courseCalled: order?.courseCalled ?? 1,
                                locked: locked,
                                onQuantity: (id, q) =>
                                    _change((x) => x.setQuantity(id, q)),
                                onRemove: (line) => _remove(line, cart),
                                onNextCourse: () => _change(
                                  (x) => x.nextCourse(order?.courseCalled ?? 1),
                                ),
                                onRemoveOpenCourse: () =>
                                    _change((x) => x.removeOpenCourse()),
                                onClose: () =>
                                    setState(() => _sheetOpen = false),
                              ),
                            ),
                    ),
                  ),
                  if (showUndo)
                    Positioned(
                      left: KassaTokens.spaceXl,
                      right: KassaTokens.spaceXl,
                      bottom: KassaTokens.spaceXl,
                      child: Center(
                        child: Semantics(
                          liveRegion: true,
                          child: UndoToastView(
                            message: undo.message,
                            onUndo: _restore,
                            undoTapSize: KassaTokens.handheldMinTap,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            HandheldOrderBar(
              count: count,
              totalCents: cart.totalCents,
              sheetOpen: _sheetOpen,
              sending: locked,
              message: _message,
              onToggleSheet: () => setState(() {
                _sheetOpen = !_sheetOpen;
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
  const _SheetLayer({required this.onClose, required this.child});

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

/// Oben: "Zurück" und der Platz ("Tisch 5 · Anna").
class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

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
