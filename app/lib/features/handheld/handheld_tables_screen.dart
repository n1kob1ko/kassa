// Stufe 4b-1 (Spec 5.3): die Tische am Handgerät, hochkant auf einem
// Telefon. Alles kommt aus dem Stand der Kassa (RegisterMirror), auch die
// Regeln aus 4a ("Nur wer zuständig ist", "Alle" / "Meine"); aus der eigenen
// Datenbank liest das Handgerät hier nur "Neu". Kein "Sofort kassieren",
// kein Plan.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart' show selectedRoomProvider;
import '../../domain/order.dart';
import '../../domain/room.dart';
import '../../domain/station.dart';
import '../../domain/table_access.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart';
import '../../remote/command.dart';
import '../../remote/mirror.dart';
import '../../remote/remote_providers.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/station_texts.dart';
import '../../ui/tokens.dart';
import '../orders/room_tabs.dart';
import '../orders/tables_filter.dart';
import 'connection_bar.dart';
import 'handheld_commands.dart';
import 'handheld_drafts.dart';
import 'handheld_paid_line.dart';
import 'handheld_payments.dart' show HandheldPayment;
import 'handheld_table_tile.dart';

/// Wohin ein Tipp auf den Tischen führt (für den Bildschirm der Bestellung).
class HandheldTarget {
  const HandheldTarget({
    required this.place,
    required this.remote,
    required this.kind,
    this.orderId,
    this.number,
  });

  /// Ein Tisch, frei oder besetzt ([orderId]): `table:5`.
  factory HandheldTarget.table(int number, {String? orderId}) => HandheldTarget(
    place: 'table:$number',
    remote: RemotePlace.table(number),
    kind: OrderKind.table,
    orderId: orderId,
    number: number,
  );

  /// Eine offene Bestellung an der Theke: `order:<id>`.
  factory HandheldTarget.counterOrder(Order order) => HandheldTarget(
    place: 'order:${order.id}',
    remote: RemotePlace.order(order.id),
    kind: OrderKind.counter,
    orderId: order.id,
    number: order.number,
  );

  /// Eine neue Bestellung an der Theke: `counter:new`.
  static const counterNew = HandheldTarget(
    place: 'counter:new',
    remote: RemotePlace.counterNew(),
    kind: OrderKind.counter,
  );

  /// Der Platz von "Neu" ([HandheldDrafts]).
  final String place;
  final RemotePlace remote;

  /// Die offene Bestellung; null bei einem freien Tisch oder neu an der
  /// Theke.
  final String? orderId;
  final OrderKind kind;

  /// Tischnummer oder Nummer an der Theke; null neu an der Theke.
  final int? number;

  @override
  String toString() => 'HandheldTarget($place, $orderId)';
}

/// Die Tische (`handheld-tables` setzt, wer sie zeigt). Oben der Kopf mit
/// Punkt der Verbindung, Name und "Abmelden" (`hh-logout`); Punkt und Name
/// sind eine Taste (`hh-me`, mit kleinem Pfeil), die [onMe] ruft ("Meine
/// Abrechnung", Stufe 4b-2a); darunter
/// "Küchenbon fehlt" (`hh-slip-missing`), die Räume zum Wischen, "Alle" /
/// "Meine", die Kacheln (`hh-table-<n>`, `hh-counter-<n>`) und "+ Bestellung
/// an der Theke" (`hh-counter-new`). Ein Tipp ruft [onOpen], außer die Regel
/// "Nur wer zuständig ist" sagt nein: dann steht unten kurz "Tisch 5 gehört
/// Anna." (`hh-not-yours`). Mit [placed] steht dort beim Öffnen kurz dieser
/// Satz ("Tisch 5: bestellt.", `hh-placed`; nach "Bezahlt" "Tisch 5:
/// bezahlt." mit dem Schlüssel [placedKey], `hh-paid-toast`).
///
/// Ohne Verbindung (der rote Balken steht darüber) ist der Stand
/// abgeblendet ([StaleDim]); die Tische lassen sich öffnen ("Neu" geht
/// weiter), "Drucken" ist gesperrt.
///
/// Zahlungen (Stufe 4b-2a, Spec 5.2): Ganz oben steht je Zahlung der
/// angemeldeten Person, die dieses Gerät festgehalten hat, eine Zeile
/// ([HandheldPaidLines], `hh-pay-line-<receiptId>`), die älteste zuerst,
/// höchstens drei und "+ n weitere". "Beleg zeigen" ruft [onShowPaid];
/// "Verstanden" bestätigt die Zahlung, und die Zeile geht weg. Die Zeilen
/// anderer Personen bleiben gespeichert, stehen aber nicht da.
class HandheldTablesScreen extends ConsumerStatefulWidget {
  const HandheldTablesScreen({
    super.key,
    required this.onOpen,
    this.placed,
    this.placedKey = const Key('hh-placed'),
    this.toast,
    this.onLogout,
    this.onShowPaid,
    this.onMe,
  });

  final void Function(HandheldTarget target) onOpen;

  /// "Beleg zeigen" in der Zeile einer gebuchten Zahlung.
  final void Function(HandheldPayment payment)? onShowPaid;

  /// "Tisch 5: bestellt." nach "Bestellen" (Task 13).
  final String? placed;

  /// Der Schlüssel des Satzes [placed].
  final Key placedKey;

  /// Ein Hinweis der Wurzel unten (etwa "Tisch 5 gehört jetzt Ben." mit
  /// "Rückgängig"); steht statt der kurzen Sätze.
  final Widget? toast;

  /// "Abmelden" (`hh-logout`); ohne: der Client meldet direkt ab.
  final VoidCallback? onLogout;

  /// Der Tipp auf den eigenen Namen im Kopf (`hh-me`): "Meine Abrechnung".
  final VoidCallback? onMe;

  @override
  ConsumerState<HandheldTablesScreen> createState() =>
      _HandheldTablesScreenState();
}

/// "Tisch 5 gehört Anna.", solange er steht.
typedef _NotYours = ({OrderKind kind, int number, String owner});

class _HandheldTablesScreenState extends ConsumerState<HandheldTablesScreen> {
  _NotYours? _notYours;
  Timer? _notYoursTimer;

  /// "Tisch 5: bestellt.", solange er steht.
  String? _placed;
  Timer? _placedTimer;

  /// Die Küchenbons, deren "Drucken" gerade unterwegs ist.
  final _printing = <String>{};

  /// Der Satz zu "Drucken" (Ablehnung oder keine Antwort), solange er steht.
  String? _slipMessage;
  Timer? _slipMessageTimer;

  @override
  void initState() {
    super.initState();
    _placed = widget.placed;
    if (_placed != null) {
      _placedTimer = Timer(KassaTokens.planNoSpaceStay, () {
        if (mounted) setState(() => _placed = null);
      });
    }
  }

  @override
  void dispose() {
    _notYoursTimer?.cancel();
    _placedTimer?.cancel();
    _slipMessageTimer?.cancel();
    super.dispose();
  }

  void _showNotYours(_NotYours n) {
    _notYoursTimer?.cancel();
    setState(() => _notYours = n);
    _notYoursTimer = Timer(KassaTokens.planNoSpaceStay, () {
      if (mounted) setState(() => _notYours = null);
    });
  }

  /// "Drucken" bei einem fehlenden Küchenbon: die Kassa druckt ihn noch
  /// einmal. Gesendet wird über [sendOnce], also einmal; solange der Auftrag
  /// unterwegs ist, nimmt die Taste keinen Tipp. Eine Ablehnung zeigt ihren
  /// Satz, ohne Antwort steht "Keine Antwort von der Kassa.".
  Future<void> _print(String slipId, String place) async {
    if (_printing.contains(slipId)) return;
    // Ohne Verbindung startet kein Auftrag.
    if (ref.read(clientStateProvider).phase != LinkPhase.online) return;
    final l = L10n.of(context);
    setState(() => _printing.add(slipId));
    RemoteAnswer? answer;
    try {
      answer = await sendOnce(ref, PrintSlip(slipId: slipId));
    } on Object {
      answer = null;
    }
    if (!mounted) return;
    final message = answer == null
        ? l.handheldNoAnswer
        : answer.ok
        ? null
        : refusalText(
            l,
            answer.refusal!,
            place: place,
            data: answer.data,
            person: (n) => nameIsolateIn(context, n),
          );
    _slipMessageTimer?.cancel();
    setState(() {
      _printing.remove(slipId);
      _slipMessage = message;
    });
    if (message != null) {
      _slipMessageTimer = Timer(KassaTokens.snackStay, () {
        if (mounted) setState(() => _slipMessage = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final mirror = ref.watch(mirrorProvider);
    final me = ref.watch(clientStateProvider.select((s) => s.staff));
    final drafts = ref.watch(handheldDraftsProvider).drafts;
    final payments = ref.watch(handheldPaymentsProvider).open;
    if (mirror == null || me == null) {
      return ColoredBox(color: c.ground, child: const SizedBox.expand());
    }
    return ValueListenableBuilder<List<HandheldPayment>>(
      valueListenable: payments,
      builder: (context, paymentList, _) =>
          ValueListenableBuilder<Map<String, HandheldDraft>>(
            valueListenable: drafts,
            builder: (context, draftMap, _) =>
                _build(context, mirror, draftMap, paymentList),
          ),
    );
  }

  Widget _build(
    BuildContext context,
    RegisterMirror mirror,
    Map<String, HandheldDraft> draftMap,
    List<HandheldPayment> paymentList,
  ) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final me = ref.watch(clientStateProvider.select((s) => s.staff))!;
    final config = mirror.config;
    final orders = mirror.orders;
    final byId = {for (final o in orders) o.id: o};
    final atTable = <int, Order>{
      for (final o in orders)
        if (o.kind == OrderKind.table) o.number: o,
    };
    final counters = [
      for (final o in orders)
        if (o.kind == OrderKind.counter) o,
    ]..sort((a, b) => a.number.compareTo(b.number));

    // Die Stationen je Bestellung, deren Zettel fehlt.
    final missing = <String, Set<String>>{};
    for (final s in mirror.missingSlips) {
      (missing[s.orderId] ??= {}).add(s.station);
    }
    String? missingLabel(Order o) {
      final stations = missing[o.id];
      if (stations == null) return null;
      return stations.every((s) => s == kitchenStation)
          ? l.tablesKitchenMissing
          : l.stationSlipMissing(stationNames(l, stations));
    }

    String nameOf(OrderKind kind, int number) => switch (kind) {
      OrderKind.table => l.tablesTable(number),
      OrderKind.counter => l.tablesCounter(number),
    };

    int newCount(String place) =>
        draftMap[place]?.cart.lines.fold<int>(0, (s, x) => s + x.quantity) ??
        0;

    // "Alle" / "Meine" und "Nur wer zuständig ist" nach den Werten der Kassa.
    final hasFilter = orders.map((o) => o.ownerId).toSet().length >= 2;
    final filter = hasFilter
        ? ref.watch(tablesFilterProvider)
        : TablesFilter.all;
    bool dimmed(Order? o) =>
        filter == TablesFilter.mine && o != null && o.ownerId != me.id;
    final staffIds = {for (final s in mirror.staff) s.id};
    VoidCallback? tapOf(Order? o, HandheldTarget target) {
      if (o == null) return () => widget.onOpen(target);
      // Kartenzahlung offen: lesbar, aber zu.
      if (o.isLocked) return null;
      return () {
        final may = canOpenOrder(
          access: config.tableAccess,
          staff: me,
          ownerId: o.ownerId,
          staffIds: staffIds,
        );
        if (may) {
          widget.onOpen(target);
        } else {
          _showNotYours((kind: o.kind, number: o.number, owner: o.ownerName));
        }
      };
    }

    // Räume wie an der Kassa: die Tische des gewählten Raums.
    final layout = TableLayout(
      tableCount: config.tableCount,
      rooms: config.rooms,
    );
    final current = currentRoomKey(layout, ref.watch(selectedRoomProvider));
    final shown = layout.hasRooms
        ? layout.shownIn(current!, atTable.keys)
        : layout.shownWithoutRooms(atTable.keys);
    final occupiedByRoom = <String, int>{
      if (layout.hasRooms)
        for (final r in layout.rooms)
          r.key: layout
              .shownIn(r.key, atTable.keys)
              .where(
                (n) =>
                    atTable.containsKey(n) &&
                    (filter == TablesFilter.all || !dimmed(atTable[n])),
              )
              .length,
    };

    final tiles = <Widget>[
      for (final n in shown)
        FilterDim(
          dimmed: dimmed(atTable[n]),
          child: HandheldTableTile(
            key: Key('hh-table-$n'),
            label: '$n',
            name: l.tablesTable(n),
            order: atTable[n],
            kitchenMissing: atTable[n] == null
                ? null
                : missingLabel(atTable[n]!),
            newCount: newCount('table:$n'),
            newKey: Key('hh-new-$n'),
            onTap: tapOf(
              atTable[n],
              HandheldTarget.table(n, orderId: atTable[n]?.id),
            ),
          ),
        ),
      for (final o in counters)
        FilterDim(
          dimmed: dimmed(o),
          child: HandheldTableTile(
            key: Key('hh-counter-${o.number}'),
            label: l.tablesCounter(o.number),
            name: l.tablesCounter(o.number),
            order: o,
            kitchenMissing: missingLabel(o),
            newCount: newCount('order:${o.id}'),
            newKey: Key('hh-new-counter-${o.number}'),
            onTap: tapOf(o, HandheldTarget.counterOrder(o)),
          ),
        ),
    ];

    final columns =
        MediaQuery.textScalerOf(context).scale(1) >=
            KassaTokens.handheldTwoColumnsFrom
        ? 2
        : 3;

    final online = ref.watch(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
    );
    final stale = ref.watch(handheldOfflineProvider);

    // Nur die Zahlungen der angemeldeten Person; die anderen bleiben
    // gespeichert.
    final mine = [
      for (final p in paymentList)
        if (p.staffId == me.id) p,
    ];

    final filterButtons = hasFilter
        ? TablesFilterButtons(
            key: const Key('tables-filter'),
            value: filter,
            onSelect: ref.read(tablesFilterProvider.notifier).select,
          )
        : null;

    return ColoredBox(
      color: c.ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            name: me.name,
            onLogout: widget.onLogout,
            onMe: widget.onMe,
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: StaleDim(
                    dimmed: stale,
                    child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      KassaTokens.spaceXl,
                      0,
                      KassaTokens.spaceXl,
                      KassaTokens.spaceHuge,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (mine.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: KassaTokens.gridGap,
                            ),
                            child: HandheldPaidLines(
                              payments: mine,
                              onShow: (p) => widget.onShowPaid?.call(p),
                              onOk: (p) => unawaited(
                                ref
                                    .read(handheldPaymentsProvider)
                                    .acknowledge(p.receiptId)
                                    .catchError((Object _) {}),
                              ),
                            ),
                          ),
                        if (mirror.missingSlips.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: KassaTokens.gridGap,
                            ),
                            child: Column(
                              key: const Key('hh-slip-missing'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (i, s)
                                    in mirror.missingSlips.indexed) ...[
                                  if (i > 0)
                                    const SizedBox(height: KassaTokens.spaceSm),
                                  _SlipRow(
                                    key: ValueKey(s.slipId),
                                    text: _slipText(l, s, byId[s.orderId]),
                                    sending: _printing.contains(s.slipId),
                                    enabled: online,
                                    onPrint: () => unawaited(
                                      _print(
                                        s.slipId,
                                        switch (byId[s.orderId]) {
                                          final o? => nameOf(o.kind, o.number),
                                          null => l.tablesKitchenMissing,
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        if (layout.hasRooms)
                          RoomTabs(
                            layout: layout,
                            current: current,
                            occupiedByRoom: occupiedByRoom,
                            onSelect: ref
                                .read(selectedRoomProvider.notifier)
                                .select,
                            scroll: true,
                          ),
                        if (filterButtons != null)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: KassaTokens.gridGap,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: filterButtons,
                            ),
                          ),
                        _Grid(columns: columns, tiles: tiles),
                        const SizedBox(height: KassaTokens.gridGap),
                        _CounterNewButton(
                          onTap: () => widget.onOpen(HandheldTarget.counterNew),
                        ),
                      ],
                    ),
                  ),
                  ),
                ),
                if (widget.toast case final toast?)
                  Positioned(
                    left: KassaTokens.spaceXl,
                    right: KassaTokens.spaceXl,
                    bottom: KassaTokens.spaceXl,
                    child: Center(
                      child: Semantics(liveRegion: true, child: toast),
                    ),
                  )
                else
                Positioned(
                  left: KassaTokens.spaceXl,
                  right: KassaTokens.spaceXl,
                  bottom: KassaTokens.spaceXl,
                  child: IgnorePointer(
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : KassaTokens.motionFade,
                        child: _slipMessage != null
                            ? _NotYoursStrip(
                                key: const Key('hh-slip-message'),
                                text: _slipMessage!,
                              )
                            : _notYours != null
                            ? _NotYoursStrip(
                                key: const Key('hh-not-yours'),
                                text: l.tablesNotYours(
                                  nameOf(_notYours!.kind, _notYours!.number),
                                  nameIsolateIn(context, _notYours!.owner),
                                ),
                              )
                            : _placed != null
                            ? _NotYoursStrip(
                                key: widget.placedKey,
                                text: _placed!,
                                done: true,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "Küchenbon fehlt: Tisch 5" (mit einer anderen Station als der Küche:
  /// "Küchenbon fehlt: Tisch 5 · Bar"); ist die Bestellung schon zu Ende,
  /// nur "Küchenbon fehlt".
  static String _slipText(L10n l, MissingSlip s, Order? order) {
    if (order == null) return l.tablesKitchenMissing;
    // "Tisch 5" bricht nicht um.
    final name = switch (order.kind) {
      OrderKind.table => l.tablesTable(order.number),
      OrderKind.counter => l.tablesCounter(order.number),
    }.replaceAll(' ', '\u00A0');
    return l.handheldSlipMissing(
      s.station == kitchenStation
          ? name
          : '$name · ${stationName(l, s.station)}',
    );
  }
}

/// Der Kopf: Punkt der Verbindung, wer angemeldet ist, "Abmelden".
class _Header extends ConsumerWidget {
  const _Header({required this.name, this.onLogout, this.onMe});

  final String name;
  final VoidCallback? onLogout;

  /// Der Tipp auf den eigenen Namen (`hh-me`).
  final VoidCallback? onMe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final phase = ref.watch(clientStateProvider.select((s) => s.phase));
    final dot = switch (phase) {
      LinkPhase.online => c.green,
      LinkPhase.connecting => c.ink2,
      _ => c.red,
    };
    return Padding(
      key: const Key('hh-header'),
      padding: const EdgeInsets.fromLTRB(
        KassaTokens.spaceXl,
        KassaTokens.spaceMd,
        KassaTokens.spaceXl,
        KassaTokens.spaceMd,
      ),
      child: Row(
        children: [
          // Der eigene Name ist die Taste zu "Meine Abrechnung" (Stufe 4b-2a):
          // die ganze Breite bis "Abmelden" nimmt den Tipp.
          Expanded(
            child: Pressable(
              key: const Key('hh-me'),
              onTap: onMe,
              dimWhenDisabled: false,
              semanticLabel: [
                name,
                l.settlementMine,
              ].join(l.uiListSeparator),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: KassaTokens.handheldMinTap,
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: KassaTokens.motionFade,
                      curve: KassaTokens.motionCurve,
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: KassaTokens.spaceLg),
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge!.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: KassaTokens.spaceXs),
                    Icon(
                      directionalIcon(
                        context,
                        ltr: LucideIcons.chevronRight,
                        rtl: LucideIcons.chevronLeft,
                      ),
                      size: 20,
                      color: c.ink2,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: KassaTokens.spaceMd),
          Pressable(
            key: const Key('hh-logout'),
            onTap:
                onLogout ??
                () {
                  // Die Kassa erfährt es; "Neu" bleibt an diesem Gerät.
                  ref.read(handheldClientProvider).logout();
                },
            semanticLabel: l.handheldLogout,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: KassaTokens.handheldMinTap,
                minWidth: KassaTokens.handheldMinTap,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: KassaTokens.spaceXl,
              ),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                border: Border.all(
                  color: c.line,
                  width: KassaTokens.borderThin,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.logOut, size: 20, color: c.ink),
                  const SizedBox(width: KassaTokens.spaceMd),
                  Text(
                    l.handheldLogout,
                    style: text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Die Kacheln in Reihen zu [columns], in einer Reihe gleich hoch.
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.tiles});

  final int columns;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    const gap = KassaTokens.spaceMd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < tiles.length; start += columns) ...[
          if (start > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < columns; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    child: start + i < tiles.length
                        ? tiles[start + i]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Eine Zeile "Küchenbon fehlt: Tisch 5" mit "Drucken" (`hh-slip-print`);
/// mit [sending] "Wird gesendet …" und kein Tipp; ohne [enabled] (keine
/// Verbindung) gesperrt.
class _SlipRow extends StatelessWidget {
  const _SlipRow({
    super.key,
    required this.text,
    required this.onPrint,
    this.sending = false,
    this.enabled = true,
  });

  final String text;
  final VoidCallback onPrint;
  final bool sending;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final style = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(
          KassaTokens.spaceXl,
          KassaTokens.spaceXs,
          KassaTokens.spaceXs,
          KassaTokens.spaceXs,
        ),
        decoration: BoxDecoration(
          color: c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.triangleAlert, size: 20, color: c.warnInk),
            const SizedBox(width: KassaTokens.spaceMd),
            Expanded(
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: style.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: c.warnInk,
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Pressable(
              key: const Key('hh-slip-print'),
              onTap: sending || !enabled ? null : onPrint,
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: KassaTokens.handheldMinTap,
                  minHeight: KassaTokens.handheldMinTap,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceXl,
                ),
                decoration: BoxDecoration(
                  color: c.solid,
                  borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.printer, size: 20, color: c.solidInk),
                    const SizedBox(width: KassaTokens.spaceSm),
                    Text(
                      sending ? l.handheldSending : l.orderKitchenPrint,
                      maxLines: 1,
                      style: style.titleMedium!.copyWith(
                        fontWeight: FontWeight.w800,
                        color: c.solidInk,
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

/// "+ Bestellung an der Theke", die ganze Breite.
class _CounterNewButton extends StatelessWidget {
  const _CounterNewButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: const Key('hh-counter-new'),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.handheldMinTap,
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
            Icon(LucideIcons.plus, size: 22, color: c.ink),
            const SizedBox(width: KassaTokens.spaceLg),
            Flexible(
              child: Text(
                L10n.of(context).handheldCounterNew,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium!.copyWith(fontSize: 17, height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Der Streifen "Tisch 5 gehört Anna." unten über den Kacheln; mit [done]
/// ebenso "Tisch 5: bestellt." (dunkel, mit Haken).
class _NotYoursStrip extends StatelessWidget {
  const _NotYoursStrip({super.key, required this.text, this.done = false});

  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final ink = done ? c.solidInk : c.warnInk;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: done ? c.solid : c.warnBg,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          boxShadow: c.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              done ? LucideIcons.check : LucideIcons.triangleAlert,
              size: 20,
              color: ink,
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  fontSize: 17,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
