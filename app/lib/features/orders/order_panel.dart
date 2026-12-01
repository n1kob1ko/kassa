// Die rechte Spalte einer Bestellung (Spec 5.3): Kopf, "Küchenbon fehlt",
// "Bestellt", "Neu", Summe und eine große Taste.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../kassa/cart_controller.dart';
import '../kassa/cart_edits.dart';
import '../kassa/cart_line_row.dart';
import '../kassa/cart_panel.dart';
import 'course_call.dart';
import 'kitchen_missing_notice.dart';
import 'ordered_lines.dart';

/// Die rechte Spalte einer Bestellung, 392 dp breit wie der Bon. Von oben:
/// [notice] (wie am Bon), der Kopf mit "Tische" (`back-to-tables`), dem
/// Namen (`order-header`) und, wenn erlaubt, "Freier Betrag"; der Hinweis
/// "Küchenbon fehlt"; "Bestellt" nach Runden ([OrderedLines]); "Neu"
/// (`new-lines`) mit den Zeilen des Entwurfs wie am Bon (Menge, Optionen,
/// "Leeren" mit Rückgängig); die offene Summe der Bestellung mit "Neu"
/// (`order-total`), darunter wie am Bon "inkl. Pfand …", wenn Pfand dabei
/// ist; unten eine große Taste.
///
/// Die Zeilen zeigen ihren Preis ohne Pfand, wie am Bon; die Summe hat das
/// Pfand. Zeilen plus Pfand-Zeile ergeben die Summe.
///
/// Die große Taste steht immer an derselben Stelle: Liegt etwas in "Neu",
/// ist sie "Bestellen" (`place-order`, [onPlace]); sonst, wenn etwas offen
/// ist, "Zahlen" (`pay-order`, [onPay]); sonst "Bestellen" ohne Wirkung.
/// Daneben, mit fester Breite, "Mehr" (`order-more`, [onMore]).
/// Rabatt, "Pfand zurück", "Gutschein", "Bar" und "Karte" gibt es hier nicht.
///
/// Wartet an der Bestellung ein Gang, steht über der großen Taste "2. Gang
/// abrufen" (`call-course`, [CourseCallButton]); sie geht auch, wenn "Neu"
/// Zeilen hat.
///
/// Wird die Bestellung mit Zeilen in "Neu" geöffnet, rollt die Spalte so,
/// dass "Neu" ganz zu sehen ist, wenn es passt, und keine Überschrift oben
/// halb angeschnitten steht.
class OrderPanel extends ConsumerStatefulWidget {
  const OrderPanel({
    super.key,
    required this.orderId,
    required this.name,
    required this.order,
    required this.onTables,
    required this.onPlace,
    required this.onPay,
    required this.onMore,
    this.placing = false,
    this.canPlace = true,
    this.notice,
    this.onOpenAmount,
    this.onTapLine,
    this.onReprintRound,
    this.reprintStations,
    this.courses = false,
  });

  final String orderId;

  /// "Tisch 5" oder "Theke 3" in der Bediensprache.
  final String name;

  /// Die Bestellung, wie sie gespeichert ist; null, solange es sie nicht gibt
  /// (ein freier Tisch ohne Zeile).
  final Order? order;
  final VoidCallback onTables;
  final VoidCallback onPlace;
  final VoidCallback onPay;

  /// "Mehr": das Blatt mit "Zwischenrechnung" und "Tisch wechseln".
  final VoidCallback onMore;

  /// "Bestellen" speichert gerade: die Taste nimmt keinen Tipp.
  final bool placing;

  /// false, solange etwas zusammengestellt wird.
  final bool canPlace;
  final Widget? notice;

  /// Öffnet das Blatt "Freier Betrag"; null: keine Taste im Kopf.
  final VoidCallback? onOpenAmount;

  /// Ein Tipp auf eine bestellte Zeile.
  final ValueChanged<OrderLine>? onTapLine;

  /// "Küchenbon noch einmal" für eine Runde; null: kein Tipp auf die Runden
  /// (die Küche ist aus).
  final ValueChanged<OrderRound>? onReprintRound;

  /// Die Stationen, die gerade drucken (siehe [OrderedLines.reprintStations]);
  /// `null`: wie in 1.13.0.
  final Set<String>? reprintStations;

  /// "Gänge" ist an: unter den Zeilen von "Neu" steht "Nächster Gang"
  /// (`next-course`). Trennlinien zeigt "Neu" auch ohne, wenn der Entwurf
  /// welche hat.
  final bool courses;

  @override
  ConsumerState<OrderPanel> createState() => _OrderPanelState();
}

class _OrderPanelState extends ConsumerState<OrderPanel> with CartEdits {
  final ScrollController _scroll = ScrollController();

  /// Der Inhalt der Spalte, zum Messen der Überschriften.
  final GlobalKey _content = GlobalKey();

  /// Die Runde, unter der "Küchenbon noch einmal" steht.
  int? _reprintRound;

  /// Die Liste stand schon einmal mit der gelesenen Bestellung da.
  bool _shown = false;

  /// Leerer Platz am Ende der Liste, damit beim Öffnen eine Überschrift ganz
  /// oben aus dem Bild rollen kann, ohne dass "Neu" unten abgeschnitten wird.
  double _endRoom = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Eine neue Zeile in "Neu" steht unten: die Liste rollt hin, damit sie
  /// zu sehen ist.
  void _showEnd() {
    if (_endRoom != 0) setState(() => _endRoom = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(
          end,
          duration: KassaTokens.motionFade,
          curve: KassaTokens.motionCurve,
        );
      }
    });
  }

  /// Beim Öffnen mit Zeilen in "Neu": steht "Neu" mit dem Ende der Liste im
  /// Bild, rollt die Liste ans Ende; schneidet der obere Rand dort eine
  /// Überschrift, rollt sie, bis die Überschrift ganz darüber ist (mit
  /// leerem Platz am Ende). Ist "Neu" höher als die Spalte, steht seine
  /// Überschrift oben.
  void _showNewOnOpen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final content = _content.currentContext;
      final box = content?.findRenderObject();
      if (content == null || box is! RenderBox) return;
      final titles = <({double top, double bottom, bool isNew})>[];
      void visit(Element e) {
        final w = e.widget;
        if (w is OrderListTitle) {
          final r = e.renderObject;
          if (r is RenderBox && r.hasSize) {
            final top = r.localToGlobal(Offset.zero, ancestor: box).dy;
            titles.add((
              top: top,
              bottom: top + r.size.height,
              isNew: w is OrderSectionTitle && w.current,
            ));
          }
          return;
        }
        e.visitChildren(visit);
      }

      (content as Element).visitChildren(visit);
      final end = _scroll.position.maxScrollExtent;
      final newTop = titles.where((t) => t.isNew).firstOrNull?.top;
      if (newTop != null && newTop <= end) {
        _scroll.jumpTo(newTop);
        return;
      }
      final cut = titles
          .where((t) => t.top < end - 0.5 && t.bottom > end + 0.5)
          .firstOrNull;
      if (cut == null) {
        _scroll.jumpTo(end);
        return;
      }
      setState(() => _endRoom = cut.bottom - end);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(cut.bottom);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final cart = ref.watch(cartProvider);
    listenCartEdits(onLineAdded: _showEnd);
    final controller = ref.read(cartProvider.notifier);
    final order = widget.order;
    // Liegt beim Öffnen schon etwas in "Neu" (nicht bestellt), steht es im
    // Bild, sobald die Bestellung gelesen ist.
    if (!_shown && order != null) {
      _shown = true;
      if (!cart.isEmpty) _showNewOnOpen();
    }
    final hasRounds = order?.hasRounds ?? false;
    final openCents = order?.openCents ?? 0;
    final depositCents = (order?.openDepositCents ?? 0) + cart.depositCents;
    final count = cart.lines.fold<int>(0, (s, x) => s + x.quantity);
    final VoidCallback? onOpenAmount = switch (widget.onOpenAmount) {
      null => null,
      final f => () {
        dismissToast();
        f();
      },
    };
    // Die offene letzte Trennlinie: nach ihr liegt noch nichts.
    final openCourse =
        cart.course > 0 && !cart.lines.any((l) => l.course == cart.course);
    final called = order?.courseCalled ?? 1;
    final lastCourse = called > cart.course ? called : cart.course;
    final newLines = Column(
      key: const Key('new-lines'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cart.isEmpty && !hasRounds && !openCourse)
          const CartEmptyState()
        else if (cart.isEmpty && !openCourse)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KassaTokens.spaceXxl,
              KassaTokens.spaceXs,
              KassaTokens.spaceXxl,
              KassaTokens.spaceXxl,
            ),
            child: Text(
              l.orderNewEmpty,
              style: text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w400,
                color: c.ink2,
              ),
            ),
          )
        else
          for (final (i, line) in cart.lines.indexed) ...[
            // Vor der ersten Zeile eines Gangs steht seine Trennlinie.
            if (line.course > 0 &&
                (i == 0 || cart.lines[i - 1].course != line.course))
              CourseDivider(
                key: Key('course-divider-${line.course}'),
                course: line.course,
              ),
            CartLineRow(
              key: Key('line-${line.lineId}'),
              line: line,
              flash: flash[line.lineId] ?? 0,
              onQuantity: (q) => controller.setQuantity(line.lineId, q),
            ),
          ],
        // Die offene letzte Trennlinie steht auch ohne Zeile da; ihr "x"
        // nimmt sie ohne Rückfrage wieder weg.
        if (openCourse)
          CourseDivider(
            key: Key('course-divider-${cart.course}'),
            course: cart.course,
            onRemove: () {
              dismissToast();
              controller.removeOpenCourse();
            },
          ),
        // Nach dem 9. Gang gibt es die Taste nicht mehr.
        if (widget.courses && lastCourse < maxCourse)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KassaTokens.spaceXxl,
              KassaTokens.spaceXl,
              KassaTokens.spaceXxl,
              KassaTokens.spaceXxl,
            ),
            child: PrimaryButton(
              key: const Key('next-course'),
              label: l.courseNext,
              icon: LucideIcons.chevronsDown,
              filled: false,
              labelSize: 16,
              height: KassaTokens.smallActionHeight,
              onPressed: widget.placing || !cart.canNextCourse(called)
                  ? null
                  : () {
                      dismissToast();
                      controller.nextCourse();
                      _showEnd();
                    },
            ),
          ),
      ],
    );

    final Widget action;
    if (!cart.isEmpty || !(order?.hasOpen ?? false)) {
      action = PrimaryButton(
        key: const Key('place-order'),
        label: l.orderPlace,
        icon: LucideIcons.send,
        labelSize: 22,
        height: KassaTokens.mainActionHeight,
        onPressed: cart.isEmpty || widget.placing || !widget.canPlace
            ? null
            : () {
                dismissToast();
                widget.onPlace();
              },
      );
    } else {
      action = PrimaryButton(
        key: const Key('pay-order'),
        label: l.orderPay,
        icon: LucideIcons.wallet,
        solid: true,
        labelSize: 22,
        height: KassaTokens.mainActionHeight,
        onPressed: widget.canPlace
            ? () {
                dismissToast();
                widget.onPay();
              }
            : null,
      );
    }

    return Container(
      width: KassaTokens.receiptColumnWidth,
      decoration: BoxDecoration(
        color: c.card,
        border: BorderDirectional(
          start: BorderSide(color: c.line, width: KassaTokens.borderThin),
        ),
      ),
      child: Column(
        children: [
          ?widget.notice,
          _OrderHeader(
            name: widget.name,
            onTables: () {
              dismissToast();
              widget.onTables();
            },
            onOpenAmount: onOpenAmount,
          ),
          KitchenMissingNotice(orderId: widget.orderId),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: c.line, width: KassaTokens.borderThin),
                ),
              ),
              // Alle Zeilen sind gebaut (eine Bestellung hat selten mehr als
              // ein paar Dutzend): so lässt sich beim Öffnen messen, wohin
              // die Liste rollt.
              child: SingleChildScrollView(
                key: const Key('order-scroll'),
                controller: _scroll,
                child: Column(
                  key: _content,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (order != null && hasRounds)
                      OrderedLines(
                        order: order,
                        onTapLine: widget.onTapLine,
                        onTapRound: widget.onReprintRound == null
                            ? null
                            : (r) => setState(
                                () => _reprintRound = _reprintRound == r.number
                                    ? null
                                    : r.number,
                              ),
                        reprintStations: widget.reprintStations,
                        reprintRound: widget.onReprintRound == null
                            ? null
                            : _reprintRound,
                        onReprint: (r) {
                          setState(() => _reprintRound = null);
                          widget.onReprintRound?.call(r);
                        },
                      ),
                    if (hasRounds || !cart.isEmpty || openCourse)
                      OrderSectionTitle(
                        label: l.orderNew,
                        current: true,
                        count: cart.isEmpty ? null : count,
                        trailing: cart.isEmpty
                            ? null
                            : Pressable(
                                key: const Key('clear-new'),
                                onTap: () => clearWithUndo(l.orderNewCleared),
                                minTapSize: const Size(0, KassaTokens.minTap),
                                child: Container(
                                  height: KassaTokens.minTap,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: KassaTokens.spaceXl,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    l.orderClearNew,
                                    style: text.labelLarge!.copyWith(
                                      color: c.red,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    newLines,
                    if (_endRoom > 0) SizedBox(height: _endRoom),
                  ],
                ),
              ),
            ),
          ),
          TotalsBlock(
            children: [
              TotalRow(
                cents: openCents + cart.totalCents,
                amountKey: const Key('order-total'),
              ),
              // Wie am Bon: das Pfand in der Summe, nur wenn welches dabei
              // ist.
              if (depositCents != 0) ...[
                const SizedBox(height: KassaTokens.spaceXs),
                IncludedRow(depositCents: depositCents),
              ],
            ],
          ),
          // Wartet ein Gang, steht "2. Gang abrufen" über der großen Taste.
          if (order != null) CourseCallButton(order: order),
          // Die große Taste füllt die Reihe, "Mehr" steht mit fester Breite
          // am Ende: die große Taste bleibt in jedem Zustand gleich breit.
          MainActionPadding(
            child: Row(
              children: [
                Expanded(child: action),
                const SizedBox(width: KassaTokens.spaceLg),
                _MoreButton(
                  onTap: () {
                    dismissToast();
                    widget.onMore();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Die Trennlinie eines Gangs in "Neu": der Name des Gangs ("2. Gang") auf
/// ruhiger Fläche mit Linien oben und unten, wie der Kopf einer Runde in
/// "Bestellt". Mit [onRemove] (nur die offene letzte) steht am Ende ein "x"
/// von 48 dp; der Tipp nimmt die Trennlinie ohne Rückfrage weg. Das "x"
/// blendet nach dem Anlegen in [KassaTokens.courseSeparatorGuard] ein und
/// nimmt erst einen Tipp an, wenn es ganz da ist: ein hastiger Doppeltipp auf
/// "Nächster Gang" träfe es sonst. Ohne Animationen (Einstellung des Geräts)
/// bleibt die Frist, das "x" steht aber gleich ganz da. Die Frist gilt für
/// die Trennlinie, solange sie im Baum steht; nach einem Neustart oder wenn
/// die Bestellung neu geöffnet wird, beginnt sie von vorn.
class CourseDivider extends StatefulWidget {
  const CourseDivider({
    super.key,
    required this.course,
    this.onRemove,
    this.tapSize = KassaTokens.minTap,
  });

  final int course;
  final VoidCallback? onRemove;

  /// Höhe der Trennlinie und Größe des "x" (an der Kassa 48 dp, am
  /// Handgerät 56 dp; Stufe 4b-1).
  final double tapSize;

  @override
  State<CourseDivider> createState() => _CourseDividerState();
}

class _CourseDividerState extends State<CourseDivider> {
  /// Das "x" ist ganz eingeblendet (oder die Frist ohne Animation um).
  bool _ready = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ohne Animationen zählt die Frist als Uhr.
    if (MediaQuery.disableAnimationsOf(context) &&
        !_ready &&
        _timer == null) {
      _timer = Timer(KassaTokens.courseSeparatorGuard, () => _ready = true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final onRemove = widget.onRemove;
    final still = MediaQuery.disableAnimationsOf(context);
    final line = BorderSide(color: c.line, width: KassaTokens.borderThin);
    Widget remove() => Pressable(
      key: Key('course-divider-remove-${widget.course}'),
      onTap: () {
        if (_ready) onRemove!();
      },
      semanticLabel: l.courseRemove,
      minTapSize: Size(widget.tapSize, widget.tapSize),
      child: SizedBox(
        width: widget.tapSize,
        height: widget.tapSize,
        child: const _RemoveIcon(),
      ),
    );
    return Container(
      constraints: BoxConstraints(minHeight: widget.tapSize),
      padding: EdgeInsetsDirectional.only(
        start: KassaTokens.spaceXxl,
        end: onRemove == null ? KassaTokens.spaceXxl : KassaTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: c.fill,
        border: Border(top: line, bottom: line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l.courseNumber(widget.course),
              style: text.labelLarge!.copyWith(
                fontWeight: FontWeight.w800,
                color: c.accentInk,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (onRemove != null)
            if (still)
              remove()
            else
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: KassaTokens.courseSeparatorGuard,
                curve: KassaTokens.motionCurve,
                onEnd: () => _ready = true,
                builder: (context, v, child) =>
                    Opacity(opacity: v, child: child),
                child: remove(),
              ),
        ],
      ),
    );
  }
}

class _RemoveIcon extends StatelessWidget {
  const _RemoveIcon();

  @override
  Widget build(BuildContext context) =>
      Icon(LucideIcons.x, size: 20, color: KassaColors.of(context).ink2);
}

/// "Mehr" neben der großen Taste: so hoch wie sie, ruhig gefärbt, das
/// Zeichen über dem Wort (bricht bei großer Schrift in zwei Zeilen um).
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Pressable(
      key: const Key('order-more'),
      onTap: onTap,
      child: Container(
        width: KassaTokens.orderMoreWidth,
        height: KassaTokens.mainActionHeight,
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceSm),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.ellipsis, size: 24, color: c.ink),
            const SizedBox(height: KassaTokens.spaceXxs),
            Text(
              L10n.of(context).kassaMore,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.labelLarge!.copyWith(height: 1.1),
            ),
          ],
        ),
      ),
    );
  }
}

/// Der Kopf der Bestellung: "Tische", der Name, "Freier Betrag".
class _OrderHeader extends StatelessWidget {
  const _OrderHeader({
    required this.name,
    required this.onTables,
    this.onOpenAmount,
  });

  final String name;
  final VoidCallback onTables;
  final VoidCallback? onOpenAmount;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KassaTokens.receiptHeaderHeight,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 0),
        child: Row(
          children: [
            TablesButton(onTap: onTables),
            const SizedBox(width: KassaTokens.spaceLg),
            Expanded(
              child: Text(
                name,
                key: const Key('order-header'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.headlineMedium,
              ),
            ),
            if (onOpenAmount case final f?)
              Flexible(
                child: HeadButton(
                  action: (
                    key: const Key('open-amount-button'),
                    label: l.openAmountTitle,
                    icon: LucideIcons.plus,
                    onTap: f,
                    halfAtMost: false,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
