// Die Übersicht "Tische" im Restaurant (Spec 5.2): oben "Sofort kassieren"
// und "Neue Bestellung Theke", darunter eine Kachel je Tisch und je offener
// Bestellung an der Theke. Alles kommt aus der Datenbank; nach einem
// Neustart steht sie da wie vorher.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/kitchen_slip_repository.dart';
import '../../data/order_repository.dart';
import '../../data/providers.dart';
import '../../data/room_settings.dart';
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/station_texts.dart';
import '../../ui/tokens.dart';
import '../kassa/cart_controller.dart';
import 'kitchen_missing_notice.dart';
import 'order_kitchen.dart';
import 'room_tabs.dart';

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
class TablesScreen extends ConsumerWidget {
  const TablesScreen({
    super.key,
    required this.onInstant,
    required this.onOpenTable,
    required this.onOpenOrder,
    required this.onNewCounter,
    this.onlyOpen = false,
  });

  final VoidCallback onInstant;
  final ValueChanged<int> onOpenTable;
  final ValueChanged<String> onOpenOrder;
  final VoidCallback onNewCounter;
  final bool onlyOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        o.locked ? null : () => onOpenOrder(o.id);

    // Ohne Räume (und im Imbiss mit offenen Bestellungen) alle Tische wie in
    // 1.14.0; mit Räumen die Tische des gewählten Raums.
    final layout = settings.tableLayout;
    final withRooms = layout.hasRooms && !onlyOpen;
    final current = currentRoomKey(layout, ref.watch(selectedRoomProvider));
    final shown = withRooms
        ? layout.shownIn(current!, atTable.keys)
        : layout.shownWithoutRooms(atTable.keys);

    Widget tableTile(int n) => switch (atTable[n]) {
      null => _FreeTile(
        key: Key('table-tile-$n'),
        name: l.tablesTable(n),
        onTap: () => onOpenTable(n),
      ),
      final o => _OrderTile(
        key: Key('table-tile-$n'),
        name: l.tablesTable(n),
        order: o,
        kitchenMissing: kitchenMissing.contains(o.id),
        missingLabel: missingLabel(o.id),
        onTap: openOf(o),
      ),
    };

    final tiles = <Widget>[
      for (final n in shown)
        if (!onlyOpen || atTable[n] != null) tableTile(n),
      for (final o in open)
        if (o.kind == OrderKind.counter)
          _OrderTile(
            key: Key('counter-tile-${o.number}'),
            name: l.tablesCounter(o.number),
            order: o,
            kitchenMissing: kitchenMissing.contains(o.id),
            missingLabel: missingLabel(o.id),
            onTap: openOf(o),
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
              .where(atTable.containsKey)
              .length,
    };

    return ColoredBox(
      key: Key(onlyOpen ? 'open-orders-screen' : 'tables-screen'),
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
                children: onlyOpen
                    ? [
                        Expanded(
                          child: _TopAction(
                            key: const Key('open-orders-back'),
                            icon: Directionality.of(context) == TextDirection.rtl
                                ? LucideIcons.arrowRight
                                : LucideIcons.arrowLeft,
                            label: l.openOrdersBack,
                            onTap: onInstant,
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
                            onTap: onInstant,
                          ),
                        ),
                        const SizedBox(width: KassaTokens.gridGap),
                        Expanded(
                          child: _TopAction(
                            key: const Key('new-counter-order'),
                            icon: LucideIcons.plus,
                            label: l.tablesNewCounterOrder,
                            onTap: onNewCounter,
                          ),
                        ),
                      ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXxl,
                  0,
                  KassaTokens.spaceXxl,
                  KassaTokens.spaceXxl,
                ),
                // Über den Kacheln: "Küchenbon fehlt" für Bestellungen ohne
                // Kachel (zu Ende), eine Zeile je Zettel. Eine offene zeigt es
                // an ihrer Kachel. Solange die offenen Bestellungen laden, ist
                // nicht klar, welche eine Kachel haben: dann steht oben nichts
                // (sonst stünde der Hinweis einer offenen Bestellung für einen
                // Moment oben und danach an der Kachel). Im Imbiss ("nur
                // offene") steht der Hinweis über dem Bon.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!onlyOpen && (openAsync.hasValue || openAsync.hasError))
                      KitchenMissingNotices(
                        rows: true,
                        except: withTile,
                        margin: const EdgeInsets.only(
                          bottom: KassaTokens.gridGap,
                        ),
                      ),
                    if (withRooms)
                      RoomTabs(
                        layout: layout,
                        current: current,
                        occupiedByRoom: occupiedByRoom,
                        onSelect: ref
                            .read(selectedRoomProvider.notifier)
                            .select,
                      ),
                    _TileGrid(tiles: tiles),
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

/// Mindesthöhe einer Kachel: auf dem großen Format (ab der Höhe des
/// Entwurfs) luftig, sonst kompakt; wächst mit der Schrift. Eine freie
/// Kachel ist genau so hoch.
double _tileMinHeight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(
      MediaQuery.sizeOf(context).height >= KassaTokens.designHeight
          ? KassaTokens.tableTileRoomyHeight
          : KassaTokens.tableTileMinHeight,
    );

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
    final opened = order.openedAt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final time = '${two(opened.hour)}:${two(opened.minute)}';
    final marks = [
      if (order.locked)
        _Mark(label: l.tablesCardPending, bg: c.solid, fg: c.solidInk),
      if (kitchenMissing)
        _Mark(label: missingLabel, bg: c.warnBg, fg: c.warnInk),
      if (order.waitingCourse case final course?)
        _Mark(
          key: Key('tile-waiting-${order.id}'),
          label: l.courseWaiting(course),
          bg: c.accent,
          fg: c.onAccent,
        ),
      if (order.hasDraft)
        _Mark(label: l.tablesNotOrdered, bg: c.accentSoft, fg: c.accentInk),
      if (order.interimCurrent)
        _Mark(label: l.tablesInterim, bg: c.fill2, fg: c.ink),
    ];
    // Auf dem kleinen Tablet kürzt die Kachel mit wartendem Gang von hinten
    // auf drei Zeichen ("Zwischenrechnung", dann "Nicht bestellt"), damit
    // zwölf Tische ohne Rollen ins Bild passen. "Kartenzahlung offen",
    // "Küchenbon fehlt" und "wartet" bleiben immer. Ohne wartenden Gang
    // bleibt die Kachel, wie sie war.
    final compact =
        MediaQuery.sizeOf(context).height < KassaTokens.designHeight;
    if (order.waitingCourse != null && compact && marks.length > 3) {
      marks.removeRange(3, marks.length);
    }
    final meta = text.bodySmall!.copyWith(color: c.ink2);
    // Noch keine Runde: offen ist nichts, es liegt nur ein Entwurf darauf.
    // (Die Übersicht kennt die Runden nicht; ohne offenen Betrag mit
    // Entwurf ist nichts bestellt oder alles Bestellte erledigt.)
    final onlyDraft = order.hasDraft && order.openCents == 0;
    return Pressable(
      onTap: onTap,
      dimWhenDisabled: false,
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
                    order.openedByName,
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

/// Ein Zeichen auf einer Kachel: immer mit Text, die Farbe kommt nur dazu.
class _Mark extends StatelessWidget {
  const _Mark({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KassaTokens.spaceLg,
        vertical: KassaTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KassaTokens.radiusPill),
      ),
      child: Text(
        label,
        style: text.labelMedium!.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: fg,
        ),
      ),
    );
  }
}
