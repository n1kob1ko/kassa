// Die Übersicht "Tische" im Restaurant (Spec 5.2): oben "Sofort kassieren"
// und "Neue Bestellung Theke", darunter eine Kachel je Tisch und je offener
// Bestellung an der Theke. Alles kommt aus der Datenbank; nach einem
// Neustart steht sie da wie vorher. Mit Räumen öffnet der Chef hier das
// Anordnen des Plans.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart' show RegisterKind;
import '../../core/money.dart';
import '../../data/kitchen_slip_repository.dart';
import '../../data/order_repository.dart';
import '../../data/providers.dart';
import '../../data/room_settings.dart';
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../domain/order.dart';
import '../../domain/table_access.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/station_texts.dart';
import '../../ui/tokens.dart';
import '../kassa/cart_controller.dart';
import '../login/session.dart';
import 'floor_plan.dart';
import 'floor_plan_arrange.dart';
import 'handheld_receipt_missing.dart';
import 'kitchen_missing_notice.dart';
import 'order_kitchen.dart';
import 'room_tabs.dart';
import 'tables_filter.dart';

/// Die Übersicht (`tables-screen`). [onInstant] öffnet "Sofort kassieren",
/// [onOpenTable] eine neue Bestellung an einem freien Tisch, [onOpenOrder]
/// eine offene Bestellung (Tisch oder Theke), [onNewCounter] eine neue
/// Bestellung an der Theke. Eine Bestellung, die eine Kartenzahlung sperrt,
/// zeigt "Kartenzahlung offen" und öffnet nicht.
///
/// Mit [onlyOpen] (der Imbiss mit offenen Bestellungen, `open-orders-screen`)
/// stehen nur die Kacheln offener Bestellungen da: keine freien Tische, kein
/// "Neue Bestellung Theke", kein "Sofort kassieren". Dafür steht oben "Zurück
/// zur Kassa" (`open-orders-back`); es ruft [onInstant].
///
/// Mit Räumen (nicht bei [onlyOpen]) steht für den Chef rechts in der Reihe
/// der Räume "Anordnen" (`plan-arrange`); es zeigt statt der Übersicht
/// [FloorPlanArrange] für den gewählten Raum, bis "Fertig".
///
/// Bei "Nur wer zuständig ist" (Spec 5.3) öffnet ein Tipp auf eine fremde
/// besetzte Kachel, einen fremden Tisch im Plan oder eine fremde Bestellung
/// an der Theke nichts ([mayOpenOrder]); unten steht kurz "Tisch 5 gehört
/// Anna." (`tables-not-yours`). Die Kachel sieht dabei aus wie immer.
/// [notYours] zeigt denselben Hinweis von außen (der Weg in eine Bestellung
/// prüft die Regel noch einmal); jedes neue Objekt zeigt ihn einmal.
class TablesScreen extends ConsumerStatefulWidget {
  const TablesScreen({
    super.key,
    required this.onInstant,
    required this.onOpenTable,
    required this.onOpenOrder,
    required this.onNewCounter,
    this.onlyOpen = false,
    this.notYours,
  });

  final VoidCallback onInstant;
  final ValueChanged<int> onOpenTable;
  final ValueChanged<String> onOpenOrder;
  final VoidCallback onNewCounter;
  final bool onlyOpen;
  final NotYours? notYours;

  @override
  ConsumerState<TablesScreen> createState() => _TablesScreenState();
}

/// Der Hinweis "Tisch 5 gehört Anna.": [kind] [number] gehört [owner].
/// Absichtlich ohne `const`: jeder Hinweis ist ein eigenes Objekt.
class NotYours {
  NotYours({required this.kind, required this.number, required this.owner});

  final OrderKind kind;
  final int number;
  final String owner;
}

/// Ob die angemeldete Person die offene Bestellung der Person [ownerId]
/// öffnen darf ([canOpenOrder] mit der Einstellung "Wer darf einen besetzten
/// Tisch öffnen?"). Gilt nur im Restaurant (im Imbiss gibt es die Karte
/// "Mitarbeiter" nicht). Steht die Antwort ohne die Liste der Personen fest
/// ("Alle", der Chef, die eigene Bestellung), kommt sie sofort; sonst liest
/// sie die Personen frisch: Gibt es die zuständige Person nicht mehr, darf
/// jede Person öffnen. Lässt sich die Liste nicht lesen: nein.
FutureOr<bool> mayOpenOrder(WidgetRef ref, String ownerId) {
  final settings =
      ref.read(settingsStreamProvider).value ?? const RegisterSettings();
  final me = ref.read(sessionProvider);
  if (me == null || settings.registerKind != RegisterKind.restaurant) {
    return true;
  }
  bool rule(Set<String> staffIds) => canOpenOrder(
    access: settings.tableAccess,
    staff: me,
    ownerId: ownerId,
    staffIds: staffIds,
  );
  // Gibt es [ownerId] sicher, entscheiden nur Einstellung, Chef und Kennung.
  if (rule({ownerId})) return true;
  return ref
      .read(staffRepositoryProvider)
      .all()
      .then((all) => rule({for (final p in all) p.id}), onError: (_) => false);
}

class _TablesScreenState extends ConsumerState<TablesScreen> {
  /// Der Raum, den der Chef gerade anordnet.
  String? _arranging;

  /// Der Hinweis "Tisch 5 gehört Anna.", solange er steht.
  NotYours? _notYours;
  Timer? _notYoursTimer;

  @override
  void initState() {
    super.initState();
    if (widget.notYours case final n?) _showNotYours(n, build: false);
  }

  @override
  void didUpdateWidget(TablesScreen old) {
    super.didUpdateWidget(old);
    if (widget.notYours case final n? when !identical(n, old.notYours)) {
      _showNotYours(n, build: false);
    }
  }

  @override
  void dispose() {
    _notYoursTimer?.cancel();
    super.dispose();
  }

  /// Zeigt [n] für [KassaTokens.planNoSpaceStay]; ein neuer Hinweis ersetzt
  /// den alten. Mit [build] `false` (aus [initState] und [didUpdateWidget])
  /// ohne `setState`.
  void _showNotYours(NotYours n, {bool build = true}) {
    _notYoursTimer?.cancel();
    if (build) {
      setState(() => _notYours = n);
    } else {
      _notYours = n;
    }
    _notYoursTimer = Timer(KassaTokens.planNoSpaceStay, () {
      if (mounted) setState(() => _notYours = null);
    });
  }

  /// Ein Tipp auf eine offene Bestellung: öffnet sie, wenn die Regel es
  /// erlaubt ([mayOpenOrder]), sonst der Hinweis. Mit "Alle" öffnet sie
  /// sofort, wie in 1.15.0.
  Future<void> _tapOrder(OrderSummary o) async {
    final may = mayOpenOrder(ref, o.ownerId);
    final ok = may is bool ? may : await may;
    if (!mounted) return;
    if (ok) {
      widget.onOpenOrder(o.id);
      return;
    }
    _showNotYours(
      NotYours(kind: o.kind, number: o.number, owner: o.ownerName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final settings =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final openAsync = ref.watch(openOrdersProvider);
    final open = openAsync.value ?? const <OrderSummary>[];
    final missing =
        ref.watch(missingKitchenSlipsProvider).value ?? const <KitchenSlip>[];
    final printing = ref.watch(printingSlipsProvider);
    // Die Zahl der Zeilen im Sofort-Bon, damit niemand einen halben Bon
    // vergisst. Steht der Bon gerade für eine Bestellung, gilt sie nicht.
    final cart = ref.watch(cartProvider);
    final instantLines = ref.watch(cartTargetProvider) is InstantTarget
        ? cart.lines.length
        : 0;

    // "Küchenbon fehlt": ein Zettel ist gescheitert, oder er wartet und
    // druckt gerade nicht (nach einem Neustart druckt nichts von selbst).
    final kitchenMissing = <String>{
      for (final s in missing)
        if (s.state == KitchenSlipState.failed ||
            (s.state == KitchenSlipState.pending && !printing.contains(s.id)))
          s.orderId,
    };
    // Mit weiteren Stationen sagt die Kachel, welche Zettel fehlen.
    String missingLabel(String orderId) => !settings.hasExtraStations
        ? l.tablesKitchenMissing
        : l.stationSlipMissing(
            stationNames(l, {
              for (final s in missing)
                if (s.orderId == orderId &&
                    (s.state == KitchenSlipState.failed ||
                        (s.state == KitchenSlipState.pending &&
                            !printing.contains(s.id))))
                  s.station,
            }),
          );

    final atTable = <int, OrderSummary>{
      for (final o in open)
        if (o.kind == OrderKind.table) o.number: o,
    };
    VoidCallback? openOf(OrderSummary o) =>
        o.locked ? null : () => unawaited(_tapOrder(o));

    // Ohne Räume (und im Imbiss mit offenen Bestellungen) alle Tische wie in
    // 1.14.0; mit Räumen die Tische des gewählten Raums.
    final layout = settings.tableLayout;
    final withRooms = layout.hasRooms && !widget.onlyOpen;
    final current = currentRoomKey(layout, ref.watch(selectedRoomProvider));
    final me = ref.watch(sessionProvider);
    final isChef = me?.isChef ?? false;
    // "Alle" / "Meine": nur bei offenen Bestellungen von zwei Personen (im
    // Imbiss mit offenen Bestellungen nie); sonst ist nichts abgeblendet.
    final hasFilter = !widget.onlyOpen && hasTablesFilter(open);
    final filter = hasFilter
        ? ref.watch(tablesFilterProvider)
        : TablesFilter.all;
    bool dimmed(OrderSummary? o) => dimmedByFilter(filter, me?.id, o);
    final arranging = _arranging;
    if (arranging != null) {
      if (withRooms && isChef && settings.room(arranging) != null) {
        return ColoredBox(
          key: const Key('tables-screen'),
          color: c.ground,
          child: SafeArea(
            top: false,
            child: FloorPlanArrange(
              roomKey: arranging,
              onDone: () => setState(() => _arranging = null),
            ),
          ),
        );
      }
      // Den Raum gibt es nicht mehr (oder kein Chef): zurück zur Übersicht.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _arranging = null);
      });
    }
    final shown = withRooms
        ? layout.shownIn(current!, atTable.keys)
        : layout.shownWithoutRooms(atTable.keys);

    Widget tableTile(int n) => switch (atTable[n]) {
      null => _FreeTile(
        key: Key('table-tile-$n'),
        name: l.tablesTable(n),
        onTap: () => widget.onOpenTable(n),
      ),
      final o => FilterDim(
        dimmed: dimmed(o),
        child: _OrderTile(
          key: Key('table-tile-$n'),
          name: l.tablesTable(n),
          order: o,
          kitchenMissing: kitchenMissing.contains(o.id),
          missingLabel: missingLabel(o.id),
          onTap: openOf(o),
        ),
      ),
    };

    // Ein Raum, in dem ein Tisch einen Platz hat, zeigt den Plan; unter dem
    // Plan stehen die Tische ohne Platz, die fremden Nummern und die Theken.
    final room = withRooms
        ? layout.rooms.firstWhere((r) => r.key == current)
        : null;
    PlanTable planTable(int n, String name, OrderSummary? o) => PlanTable(
      number: n,
      name: name,
      order: o,
      kitchenMissing: o != null && kitchenMissing.contains(o.id),
      onTap: o == null ? () => widget.onOpenTable(n) : openOf(o),
      dimmed: dimmed(o),
      semantics: _tableSentence(
        context,
        name: name,
        order: o,
        kitchenMissing: o != null && kitchenMissing.contains(o.id),
        missingLabel: o == null ? '' : missingLabel(o.id),
      ),
    );
    Widget? plan;
    if (room != null && room.hasPlan) {
      plan = FloorPlan(
        room: room,
        tables: {
          for (final n in room.tables)
            n: planTable(n, l.tablesTable(n), atTable[n]),
        },
        rest: [
          for (final n in shown)
            if (!room.plan.containsKey(n))
              PlanRestTile(
                key: Key('plan-rest-$n'),
                table: planTable(n, l.tablesTable(n), atTable[n]),
                label: '$n',
              ),
          for (final o in open)
            if (o.kind == OrderKind.counter)
              PlanRestTile(
                key: Key('counter-tile-${o.number}'),
                table: planTable(o.number, l.tablesCounter(o.number), o),
                label: l.tablesCounter(o.number),
              ),
        ],
      );
    }

    final tiles = <Widget>[
      for (final n in shown)
        if (!widget.onlyOpen || atTable[n] != null) tableTile(n),
      for (final o in open)
        if (o.kind == OrderKind.counter)
          FilterDim(
            dimmed: dimmed(o),
            child: _OrderTile(
              key: Key('counter-tile-${o.number}'),
              name: l.tablesCounter(o.number),
              order: o,
              kitchenMissing: kitchenMissing.contains(o.id),
              missingLabel: missingLabel(o.id),
              onTap: openOf(o),
            ),
          ),
    ];

    // Bestellungen mit einer Kachel auf diesem Bild; für alle anderen steht
    // oben "Küchenbon fehlt" (mit Räumen auch für die Tische der anderen
    // Räume).
    final withTile = <String>{
      for (final o in open)
        if (!withRooms ||
            o.kind == OrderKind.counter ||
            shown.contains(o.number))
          o.id,
    };

    // Besetzte Tische je Raum, so wie die Kacheln des Raums sie zeigen.
    final occupiedByRoom = <String, int>{
      if (withRooms)
        for (final r in layout.rooms)
          r.key: layout
              .shownIn(r.key, atTable.keys)
              .where(
                (n) =>
                    atTable.containsKey(n) &&
                    (filter == TablesFilter.all ||
                        !dimmed(atTable[n])),
              )
              .length,
    };

    const bodyPadding = EdgeInsets.fromLTRB(
      KassaTokens.spaceXxl,
      0,
      KassaTokens.spaceXxl,
      KassaTokens.spaceXxl,
    );
    final filterButtons = hasFilter
        ? TablesFilterButtons(
            key: const Key('tables-filter'),
            value: filter,
            onSelect: ref.read(tablesFilterProvider.notifier).select,
          )
        : null;
    final above = <Widget>[
      if (!widget.onlyOpen && (openAsync.hasValue || openAsync.hasError))
        KitchenMissingNotices(
          rows: true,
          except: withTile,
          margin: const EdgeInsets.only(bottom: KassaTokens.gridGap),
        ),
      // Stufe 4b-2a: ein Bon vom Handgerät ohne Beleg (Druck gescheitert,
      // oder die Kassa startete neu). Ohne Handgerät steht hier nichts.
      if (!widget.onlyOpen)
        const HandheldReceiptMissingRows(
          margin: EdgeInsets.only(bottom: KassaTokens.gridGap),
        ),
      if (withRooms)
        RoomTabs(
          layout: layout,
          current: current,
          occupiedByRoom: occupiedByRoom,
          onSelect: ref.read(selectedRoomProvider.notifier).select,
          filter: filterButtons,
          trailing: isChef
              ? RoomArrangeButton(
                  key: const Key('plan-arrange'),
                  onTap: () => setState(() => _arranging = current),
                )
              : null,
        )
      else if (filterButtons != null)
        Padding(
          padding: const EdgeInsets.only(bottom: KassaTokens.gridGap),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: filterButtons,
          ),
        ),
    ];

    return ColoredBox(
      key: Key(widget.onlyOpen ? 'open-orders-screen' : 'tables-screen'),
      color: c.ground,
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXxl,
                KassaTokens.spaceXxl,
                KassaTokens.spaceXxl,
                KassaTokens.spaceXl,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: widget.onlyOpen
                    ? [
                        Expanded(
                          child: _TopAction(
                            key: const Key('open-orders-back'),
                            icon: Directionality.of(context) == TextDirection.rtl
                                ? LucideIcons.arrowRight
                                : LucideIcons.arrowLeft,
                            label: l.openOrdersBack,
                            onTap: widget.onInstant,
                          ),
                        ),
                      ]
                    : [
                        Expanded(
                          child: _TopAction(
                            key: const Key('instant-sale'),
                            icon: LucideIcons.receiptText,
                            label: l.tablesInstantSale,
                            count: instantLines,
                            onTap: widget.onInstant,
                          ),
                        ),
                        const SizedBox(width: KassaTokens.gridGap),
                        Expanded(
                          child: _TopAction(
                            key: const Key('new-counter-order'),
                            icon: LucideIcons.plus,
                            label: l.tablesNewCounterOrder,
                            onTap: widget.onNewCounter,
                          ),
                        ),
                      ],
              ),
            ),
            Expanded(
              child: _NotYoursOver(
                notYours: _notYours,
                child: plan == null
                    ? SingleChildScrollView(
                        padding: bodyPadding,
                        // Über den Kacheln: "Küchenbon fehlt" für Bestellungen
                        // ohne Kachel (zu Ende), eine Zeile je Zettel. Eine
                        // offene zeigt es an ihrer Kachel. Solange die offenen
                        // Bestellungen laden, ist nicht klar, welche eine
                        // Kachel haben: dann steht oben nichts (sonst stünde
                        // der Hinweis einer offenen Bestellung für einen Moment
                        // oben und danach an der Kachel). Im Imbiss ("nur
                        // offene") steht der Hinweis über dem Bon.
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [...above, _TileGrid(tiles: tiles)],
                        ),
                      )
                    // Mit Plan rollt nur das Raster; die Reihe darunter bleibt
                    // stehen. Der Plan füllt die Fläche unter den Hinweisen und
                    // den Räumen; nehmen die fast alles, bleibt er
                    // [_planMinHeight] hoch und das Ganze rollt.
                    : CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: bodyPadding,
                            sliver: SliverMainAxisGroup(
                              slivers: [
                                SliverList.list(children: above),
                                SliverLayoutBuilder(
                                  builder: (context, box) => SliverToBoxAdapter(
                                    child: SizedBox(
                                      height: math.max(
                                        box.viewportMainAxisExtent -
                                            box.precedingScrollExtent -
                                            bodyPadding.bottom,
                                        _planMinHeight(context),
                                      ),
                                      child: plan,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Legt den Hinweis "Tisch 5 gehört Anna." (`tables-not-yours`) unten über
/// [child], solange [notYours] da ist: ein Streifen in der Farbe der Warnung
/// mit Zeichen, wie "Hier ist kein Platz." beim Anordnen. Über den Kacheln
/// statt dazwischen, so springt nichts; Tipps gehen durch ihn hindurch, die
/// Kacheln darunter bleiben bedienbar. Wird vorgelesen, sobald er erscheint.
class _NotYoursOver extends StatelessWidget {
  const _NotYoursOver({required this.notYours, required this.child});

  final NotYours? notYours;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final n = notYours;
    final strip = n == null
        ? const SizedBox.shrink()
        : Semantics(
            key: const Key('tables-not-yours'),
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: KassaTokens.spaceXl,
                vertical: KassaTokens.spaceMd,
              ),
              decoration: BoxDecoration(
                color: c.warnBg,
                borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                boxShadow: c.cardShadow,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.triangleAlert, size: 20, color: c.warnInk),
                  const SizedBox(width: KassaTokens.spaceMd),
                  Flexible(
                    child: Text(
                      l.tablesNotYours(
                        switch (n.kind) {
                          OrderKind.table => l.tablesTable(n.number),
                          OrderKind.counter => l.tablesCounter(n.number),
                        },
                        nameIsolateIn(context, n.owner),
                      ),
                      style: text.titleMedium!.copyWith(
                        fontSize: 17,
                        color: c.warnInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          left: KassaTokens.spaceXxl,
          right: KassaTokens.spaceXxl,
          bottom: KassaTokens.spaceXxl,
          child: IgnorePointer(
            child: Center(
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : KassaTokens.motionFade,
                child: strip,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Mindesthöhe einer Kachel: auf dem großen Format (ab der Höhe des
/// Entwurfs) luftig, sonst kompakt; wächst mit der Schrift. Eine freie
/// Kachel ist genau so hoch.
double _tileMinHeight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(
      MediaQuery.sizeOf(context).height >= KassaTokens.designHeight
          ? KassaTokens.tableTileRoomyHeight
          : KassaTokens.tableTileMinHeight,
    );

/// Wie hoch der Plan mindestens ist, wenn Hinweise und Räume darüber fast
/// die ganze Fläche nehmen: drei Felder und eine Reihe darunter.
double _planMinHeight(BuildContext context) =>
    math.max(
          KassaTokens.planCellMin,
          MediaQuery.textScalerOf(context).scale(KassaTokens.planCellMin),
        ) *
        4 +
    KassaTokens.gridGap;

/// Kacheln in Reihen: so viele Spalten, wie Kacheln von mindestens
/// [KassaTokens.tableTileMinWidth] hineinpassen. Jede Kachel ist so hoch wie
/// nötig, mindestens [_tileMinHeight]; eine besetzte Kachel mit vielen
/// Zeichen wird höher, die freien daneben nicht.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = KassaTokens.gridGap;
        final columns =
            ((box.maxWidth + gap) / (KassaTokens.tableTileMinWidth + gap))
                .floor()
                .clamp(1, 99);
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var start = 0; start < tiles.length; start += columns) ...[
              if (start > 0) const SizedBox(height: gap),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) const SizedBox(width: gap),
                    SizedBox(
                      width: width,
                      child: start + i < tiles.length ? tiles[start + i] : null,
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Eine der beiden Tasten oben. Mit [count] über 0 steht die Zahl als kleine
/// Marke daneben (Zeilen im Sofort-Bon, `instant-sale-count`).
class _TopAction extends StatelessWidget {
  const _TopAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.count = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.tablesActionHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(color: c.line, width: KassaTokens.borderThin),
          boxShadow: c.cardShadow,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: c.ink),
            const SizedBox(width: KassaTokens.spaceLg),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium!.copyWith(fontSize: 17, height: 1.2),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: KassaTokens.spaceLg),
              Container(
                key: const Key('instant-sale-count'),
                constraints: const BoxConstraints(minWidth: 28),
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceMd,
                  vertical: KassaTokens.spaceXxs,
                ),
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
                ),
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: text.labelLarge!.copyWith(
                    fontWeight: FontWeight.w800,
                    color: c.onAccent,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

const _tilePadding = EdgeInsets.symmetric(
  horizontal: KassaTokens.spaceXxl,
  vertical: KassaTokens.spaceXl,
);

/// Ein freier Tisch: nur der Name, ruhig auf dem Grund.
class _FreeTile extends StatelessWidget {
  const _FreeTile({super.key, required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      semanticLabel: _tableSentence(context, name: name),
      child: Container(
        constraints: BoxConstraints(minHeight: _tileMinHeight(context)),
        padding: _tilePadding,
        alignment: AlignmentDirectional.topStart,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: Border.all(color: c.line, width: KassaTokens.borderButton),
        ),
        child: Text(
          name,
          style: text.titleLarge!.copyWith(
            fontWeight: FontWeight.w700,
            color: c.ink2,
          ),
        ),
      ),
    );
  }
}

/// Eine besetzte Kachel: Name, offene Summe, seit wann, wer sie geöffnet hat,
/// dazu die Zeichen mit Text. Ohne [onTap] (gesperrt) bleibt sie lesbar.
class _OrderTile extends StatelessWidget {
  const _OrderTile({
    super.key,
    required this.name,
    required this.order,
    required this.kitchenMissing,
    required this.missingLabel,
    required this.onTap,
  });

  final String name;
  final OrderSummary order;
  final bool kitchenMissing;

  /// Der Text des Zeichens "Küchenbon fehlt", mit Station, wenn es mehrere
  /// gibt.
  final String missingLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final time = _since(order);
    final marks = [
      for (final m in _tileMarks(
        context,
        order,
        kitchenMissing: kitchenMissing,
        missingLabel: missingLabel,
      ))
        TableTileMark(
          key: m.kind == _TileMark.waiting
              ? Key('tile-waiting-${order.id}')
              : null,
          label: m.label,
          bg: switch (m.kind) {
            _TileMark.locked => c.solid,
            _TileMark.kitchen => c.warnBg,
            _TileMark.waiting => c.accent,
            _TileMark.draft => c.accentSoft,
            _TileMark.interim => c.fill2,
          },
          fg: switch (m.kind) {
            _TileMark.locked => c.solidInk,
            _TileMark.kitchen => c.warnInk,
            _TileMark.waiting => c.onAccent,
            _TileMark.draft => c.accentInk,
            _TileMark.interim => c.ink,
          },
        ),
    ];
    final meta = text.bodySmall!.copyWith(color: c.ink2);
    final onlyDraft = _onlyDraft(order);
    return Pressable(
      onTap: onTap,
      dimWhenDisabled: false,
      semanticLabel: _tableSentence(
        context,
        name: name,
        order: order,
        kitchenMissing: kitchenMissing,
        missingLabel: missingLabel,
      ),
      child: Container(
        constraints: BoxConstraints(minHeight: _tileMinHeight(context)),
        padding: _tilePadding,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: Border.all(color: c.line, width: KassaTokens.borderThin),
          boxShadow: c.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Name und offene Summe in einer Zeile. Ist noch nichts
            // bestellt (nur ein Entwurf), steht keine Summe da: "0,00 €"
            // läse sich wie "nichts offen".
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(name, style: text.titleLarge)),
                if (!onlyDraft) ...[
                  const SizedBox(width: KassaTokens.spaceMd),
                  // Der Betrag steht in jeder Sprache von links nach rechts
                  // und bricht nie um.
                  Ltr(
                    child: Text(
                      formatEuro(order.openCents),
                      maxLines: 1,
                      softWrap: false,
                      style: text.headlineMedium,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: KassaTokens.spaceXs),
            Row(
              children: [
                Text(l.tablesSince(ltrIsolate(context, time)), style: meta),
                const SizedBox(width: KassaTokens.spaceMd),
                Flexible(
                  child: Text(
                    order.ownerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: meta,
                  ),
                ),
              ],
            ),
            if (marks.isNotEmpty) ...[
              const SizedBox(height: KassaTokens.spaceMd),
              Wrap(
                spacing: KassaTokens.spaceSm,
                runSpacing: KassaTokens.spaceSm,
                children: marks,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _TileMark { locked, kitchen, waiting, draft, interim }

/// Die Zeichen einer besetzten Kachel mit ihrem Text, in der Reihenfolge der
/// Kachel.
List<({_TileMark kind, String label})> _tileMarks(
  BuildContext context,
  OrderSummary order, {
  required bool kitchenMissing,
  required String missingLabel,
}) {
  final l = L10n.of(context);
  final marks = [
    if (order.locked) (kind: _TileMark.locked, label: l.tablesCardPending),
    if (kitchenMissing) (kind: _TileMark.kitchen, label: missingLabel),
    if (order.waitingCourse case final course?)
      (kind: _TileMark.waiting, label: l.courseWaiting(course)),
    if (order.hasDraft) (kind: _TileMark.draft, label: l.tablesNotOrdered),
    if (order.interimCurrent) (kind: _TileMark.interim, label: l.tablesInterim),
  ];
  // Auf dem kleinen Tablet kürzt die Kachel mit wartendem Gang von hinten
  // auf drei Zeichen ("Zwischenrechnung", dann "Nicht bestellt"), damit
  // zwölf Tische ohne Rollen ins Bild passen. "Kartenzahlung offen",
  // "Küchenbon fehlt" und "wartet" bleiben immer. Ohne wartenden Gang
  // bleibt die Kachel, wie sie war.
  final compact = MediaQuery.sizeOf(context).height < KassaTokens.designHeight;
  if (order.waitingCourse != null && compact && marks.length > 3) {
    marks.removeRange(3, marks.length);
  }
  return marks;
}

/// Noch keine Runde: offen ist nichts, es liegt nur ein Entwurf darauf.
/// (Die Übersicht kennt die Runden nicht; ohne offenen Betrag mit Entwurf
/// ist nichts bestellt oder alles Bestellte erledigt.)
bool _onlyDraft(OrderSummary order) => order.hasDraft && order.openCents == 0;

/// Seit wann die Bestellung offen ist, "18:42".
String _since(OrderSummary order) {
  final opened = order.openedAt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(opened.hour)}:${two(opened.minute)}';
}

/// Der Satz für Vorlese-Hilfen eines Tischs oder einer Theke, für Kachel und
/// Plan derselbe: frei nur der Name; besetzt Name, offener Betrag (ohne,
/// wenn nichts bestellt ist), seit wann, wer, dann die Zeichen der Kachel,
/// je eine Zeile. So, wie die Kachel ihre Texte vorliest; der Betrag steht
/// in einer Sprache von rechts nach links als eigener Abschnitt von links
/// nach rechts.
String _tableSentence(
  BuildContext context, {
  required String name,
  OrderSummary? order,
  bool kitchenMissing = false,
  String missingLabel = '',
}) {
  if (order == null) return name;
  final l = L10n.of(context);
  final rtl = Directionality.of(context) == TextDirection.rtl;
  final amount = formatEuro(order.openCents);
  return [
    name,
    if (!_onlyDraft(order))
      // LEFT-TO-RIGHT EMBEDDING … POP DIRECTIONAL FORMATTING
      rtl ? '\u202A$amount\u202C' : amount,
    l.tablesSince(ltrIsolate(context, _since(order))),
    order.ownerName,
    for (final m in _tileMarks(
      context,
      order,
      kitchenMissing: kitchenMissing,
      missingLabel: missingLabel,
    ))
      m.label,
  ].join('\n');
}

/// Ein Zeichen auf einer Kachel: immer mit Text, die Farbe kommt nur dazu.
/// Auch das Handgerät zeigt seine Zeichen so, mit [compact] (weniger Rand
/// und etwas kleinere Schrift, für seine schmalen Kacheln).
class TableTileMark extends StatelessWidget {
  const TableTileMark({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
    this.compact = false,
  });

  final String label;
  final Color bg;
  final Color fg;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? KassaTokens.spaceSm : KassaTokens.spaceLg,
        vertical: compact ? KassaTokens.spaceXxs : KassaTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
      ),
      child: Text(
        label,
        style: text.labelMedium!.copyWith(
          fontSize: compact ? 11.5 : 12.5,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: fg,
        ),
      ),
    );
  }
}
