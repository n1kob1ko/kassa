// "Stornieren" in der Bestellung am Bildschirm (Spec 5.5): Stück einer
// bestellten Zeile vor der Rechnung stornieren, mit Grund. Unten im Blatt
// "Alles Offene stornieren" mit einer Rückfrage im selben Blatt.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart' show KitchenMode;
import '../../data/kitchen_slip_repository.dart' show KitchenSlip;
import '../../data/providers.dart';
import '../../domain/cart.dart' show isOpenAmountItemId;
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart';
import '../../ui/app_toggle.dart';
import '../../ui/menu_text.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../bons/void_question.dart' show BonsActionButton;
import '../kassa/cart_controller.dart';
import '../kassa/cash_sheet.dart' show PayColumnFrame;
import '../kassa/more_sheet.dart' show SheetHeader;
import '../login/session.dart';
import 'order_kitchen.dart';
import 'ordered_lines.dart';

/// Die Gründe für eine Zeile; "Nicht bezahlt" gibt es nur bei "Alles
/// Offene stornieren".
const _lineReasons = [
  CancelReason.wrongEntry,
  CancelReason.guestDeclined,
  CancelReason.soldOut,
  CancelReason.complaint,
];

/// Das Blatt "Stornieren" (`cancel-sheet`) in der rechten Spalte für die
/// bestellte Zeile [line] der Bestellung [order]: Name und was offen ist,
/// die Menge über Minus und Plus (1 bis offen, Vorgabe 1) und der Grund als
/// große Tasten. "Stornieren" (`cancel-confirm`) geht erst mit Grund; es
/// speichert, stößt den Zettel STORNO für die Küche an (ohne zu warten) und
/// ruft [onDone]. Ein Storno lässt sich nicht zurücknehmen.
///
/// Unten steht klein "Alles Offene stornieren" (`cancel-all-open`). Es
/// führt im selben Blatt zur Rückfrage mit der Zahl aller offenen Stück;
/// dort ist "Nicht bezahlt" vorgewählt, die vier anderen Gründe gehen auch.
/// "Zurück" (`cancel-all-back`) führt wieder zur Zeile.
///
/// Steht in den Einstellungen "Nur Chef" und ist eine andere Person
/// angemeldet, steht statt des Blatts der Hinweis `cancel-chef-only` mit
/// "Zurück". [onBack] schließt das Blatt, ohne etwas zu ändern.
///
/// Vor dem Speichern laufen die angestoßenen Schreibvorgänge des Entwurfs
/// zu Ende ([CartController.afterDraftWrites]): die Zeilen unter "Neu"
/// bleiben, wie sie sind.
class CancelSheet extends ConsumerStatefulWidget {
  const CancelSheet({
    super.key,
    required this.order,
    required this.line,
    required this.onDone,
    required this.onBack,
  });

  final Order order;
  final OrderLine line;
  final VoidCallback onDone;
  final VoidCallback onBack;

  @override
  ConsumerState<CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends ConsumerState<CancelSheet> {
  int _quantity = 1;
  CancelReason? _reason;

  /// Die Rückfrage "Alles Offene stornieren" steht da.
  bool _all = false;
  CancelReason _allReason = CancelReason.notPaid;

  /// Der Schalter "Für heute sperren" (bei "Ist aus"), schon eingeschaltet.
  bool _lock = true;

  /// Ab dem ersten Tipp auf "Stornieren" bis zum Ergebnis: ein zweiter Tipp
  /// tut nichts.
  bool _busy = false;

  bool _mayCancel() {
    final settings = ref.read(settingsStreamProvider).value;
    final staff = ref.read(sessionProvider);
    if (staff == null) return false;
    return !(settings?.orderCancelChefOnly ?? false) || staff.isChef;
  }

  /// Sperrt die Artikel [itemIds] für heute (Stufe 3a). Der Storno ist da
  /// schon gespeichert: scheitert das Sperren, bleibt er gültig. Antwort: ob
  /// alle gesperrt sind.
  Future<bool> _lockItems(Iterable<String> itemIds) async {
    final staff = ref.read(sessionProvider);
    if (staff == null) return true;
    final repo = ref.read(soldOutRepositoryProvider);
    var all = true;
    for (final id in itemIds) {
      try {
        await repo.mark(id, staff: staff);
      } catch (_) {
        all = false;
      }
    }
    return all;
  }

  Future<void> _save(
    Future<({Order order, KitchenSlip? slip})> Function(bool kitchenOn) run, {
    Iterable<String> lockItems = const [],
  }) async {
    if (_busy || !_mayCancel()) return;
    setState(() => _busy = true);
    final kitchen = ref.read(orderKitchenProvider);
    final cart = ref.read(cartProvider.notifier);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final onDone = widget.onDone;
    try {
      final settings = await settingsRepo.current();
      final done = await cart.afterDraftWrites(
        () => run(settings.kitchenMode != KitchenMode.off),
      );
      // Wirft nie; scheitert der Druck, zeigt die Bestellung "Küchenbon
      // fehlt".
      if (done.slip case final slip?) {
        unawaited(kitchen.printEvent(slip.orderId, slip.eventSeq));
      }
      final locked = await _lockItems(lockItems);
      // Der Storno gilt; die Person erfährt, dass der Artikel nicht gesperrt
      // ist. Der Hinweis hängt am obersten Overlay und bleibt nach dem
      // Schließen des Blatts stehen.
      if (!locked && mounted) {
        showUndoToast(
          context,
          message: L10n.of(context).soldOutLockFailed,
          viewKey: const Key('sold-out-lock-failed'),
        );
      }
      onDone();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showUndoToast(
        context,
        message: L10n.of(context).kassaSaveFailed,
        viewKey: const Key('cancel-failed'),
      );
    }
  }

  /// Der Schalter "Für heute sperren" steht nur bei "Ist aus".
  bool _lockOffered(CancelReason? reason) => reason == CancelReason.soldOut;

  /// Ein freier Betrag ist kein Artikel: er lässt sich nicht sperren.
  bool _lockable(OrderLine line) => !isOpenAmountItemId(line.snapshot.itemId);

  /// Die Artikel aller Zeilen, von denen noch etwas offen ist (ohne freie
  /// Beträge); "Alles Offene stornieren" storniert genau diese.
  Set<String> _allOpenItemIds() => {
    for (final l in widget.order.lines)
      if (l.openQuantity > 0 && _lockable(l)) l.snapshot.itemId,
  };

  /// Der Schalter unter den Gründen, wenn er gilt.
  Widget _lockSwitch(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: KassaTokens.spaceMd),
      child: AppToggle(
        key: const Key('cancel-sold-out-toggle'),
        label: L10n.of(context).soldOutLockToday,
        value: _lock,
        onChanged: (on) => setState(() => _lock = on),
      ),
    );
  }

  void _cancelLine(int quantity) {
    final reason = _reason;
    final staff = ref.read(sessionProvider);
    if (reason == null || staff == null) return;
    final orders = ref.read(orderRepositoryProvider);
    _save(
      (kitchenOn) => orders.cancel(
        widget.order.id,
        lineId: widget.line.id,
        quantity: quantity,
        reason: reason,
        staff: staff,
        kitchenOn: kitchenOn,
      ),
      lockItems: _lockOffered(reason) && _lock && _lockable(widget.line)
          ? [widget.line.snapshot.itemId]
          : const [],
    );
  }

  void _cancelAll() {
    final staff = ref.read(sessionProvider);
    if (staff == null) return;
    final orders = ref.read(orderRepositoryProvider);
    final reason = _allReason;
    _save(
      (kitchenOn) => orders.cancelAllOpen(
        widget.order.id,
        reason: reason,
        staff: staff,
        kitchenOn: kitchenOn,
      ),
      lockItems: _lockOffered(reason) && _lock ? _allOpenItemIds() : const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    ref.watch(settingsStreamProvider);
    ref.watch(sessionProvider);
    if (!_mayCancel()) return _ChefOnly(onBack: widget.onBack);
    final open = widget.line.openQuantity;
    final quantity = _quantity.clamp(1, open < 1 ? 1 : open);
    final still = MediaQuery.disableAnimationsOf(context);
    return PayColumnFrame(
      child: Column(
        key: const Key('cancel-sheet'),
        children: [
          SheetHeader(
            title: _all ? l.orderCancelAllOpen : l.orderCancelTitle,
            backKey: const Key('cancel-back'),
            onBack: _all ? () => setState(() => _all = false) : widget.onBack,
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: still ? Duration.zero : KassaTokens.motionSwitch,
              switchInCurve: KassaTokens.motionCurve,
              switchOutCurve: KassaTokens.motionCurve,
              // Oben anfangen, nicht mittig wie die Vorgabe.
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: KeyedSubtree(
                key: ValueKey(_all),
                child: _all ? _allBody(context) : _lineBody(context, quantity),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: _all ? _allActions(context) : _lineAction(context, quantity),
          ),
        ],
      ),
    );
  }

  Widget _lineBody(BuildContext context, int quantity) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final menuText = ref.watch(menuTextProvider);
    final line = widget.line;
    final open = line.openQuantity;
    final sub = orderedLineSub(l, menuText, line);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            orderedLineName(l, menuText, line),
            key: const Key('cancel-line-name'),
            style: text.titleLarge,
          ),
          if (sub != null) ...[
            const SizedBox(height: KassaTokens.spaceXxs),
            Text(
              sub,
              style: text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w400,
                color: c.ink2,
              ),
            ),
          ],
          const SizedBox(height: KassaTokens.spaceXs),
          Text(
            l.orderCancelOpenCount(open),
            key: const Key('cancel-open'),
            style: text.bodyMedium!.copyWith(
              fontWeight: FontWeight.w600,
              color: c.ink2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: KassaTokens.spaceXxl),
          _Label(l.orderCancelQuantity),
          const SizedBox(height: KassaTokens.spaceMd),
          _Stepper(
            quantity: quantity,
            name: orderedLineName(l, menuText, line),
            onMinus: quantity > 1
                ? () => setState(() => _quantity = quantity - 1)
                : null,
            onPlus: quantity < open
                ? () => setState(() => _quantity = quantity + 1)
                : null,
          ),
          const SizedBox(height: KassaTokens.spaceXxl),
          _Label(l.orderCancelReason),
          const SizedBox(height: KassaTokens.spaceMd),
          _Reasons(
            reasons: _lineReasons,
            selected: _reason,
            onChoose: (r) => setState(() => _reason = r),
          ),
          // Nur bei "Ist aus", und nicht bei einem freien Betrag.
          if (_lockOffered(_reason) && _lockable(line)) _lockSwitch(context),
          const SizedBox(height: KassaTokens.spaceHuge),
          Center(
            child: Pressable(
              key: const Key('cancel-all-open'),
              onTap: () => setState(() => _all = true),
              minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: KassaTokens.minTap,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceXl,
                ),
                alignment: Alignment.center,
                child: Text(
                  l.orderCancelAllOpen,
                  textAlign: TextAlign.center,
                  style: text.labelLarge!.copyWith(color: c.red),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lineAction(BuildContext context, int quantity) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    return BonsActionButton(
      key: const Key('cancel-confirm'),
      label: l.orderCancelConfirm,
      height: KassaTokens.mainActionHeight,
      radius: KassaTokens.radiusXl,
      bg: c.red,
      fg: c.card,
      bold: true,
      onTap: _reason == null || _busy ? null : () => _cancelLine(quantity),
    );
  }

  Widget _allBody(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final count = widget.order.lines.fold(0, (s, x) => s + x.openQuantity);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.spicyBg,
              borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                l.orderCancelAllQuestion(count),
                key: const Key('cancel-all-question'),
                style: text.titleLarge!.copyWith(
                  fontSize: 17,
                  height: 1.3,
                  color: c.spicyFg,
                ),
              ),
            ),
          ),
          const SizedBox(height: KassaTokens.spaceXxl),
          _Label(l.orderCancelReason),
          const SizedBox(height: KassaTokens.spaceMd),
          _Reasons(
            reasons: const [CancelReason.notPaid, ..._lineReasons],
            selected: _allReason,
            onChoose: (r) => setState(() => _allReason = r),
          ),
          // Nur bei "Ist aus", und nur wenn es einen Artikel zu sperren gibt.
          if (_lockOffered(_allReason) && _allOpenItemIds().isNotEmpty)
            _lockSwitch(context),
        ],
      ),
    );
  }

  Widget _allActions(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    return Row(
      children: [
        Expanded(
          child: BonsActionButton(
            key: const Key('cancel-all-back'),
            label: l.orderCancelBack,
            height: KassaTokens.mainActionHeight,
            radius: KassaTokens.radiusXl,
            maxLines: 2,
            bg: c.fill,
            fg: c.ink,
            onTap: _busy ? null : () => setState(() => _all = false),
          ),
        ),
        const SizedBox(width: KassaTokens.spaceLg),
        Expanded(
          child: BonsActionButton(
            key: const Key('cancel-all-confirm'),
            label: l.orderCancelAllConfirm,
            height: KassaTokens.mainActionHeight,
            radius: KassaTokens.radiusXl,
            maxLines: 2,
            bg: c.red,
            fg: c.card,
            bold: true,
            onTap: _busy ? null : _cancelAll,
          ),
        ),
      ],
    );
  }
}

/// Beschriftung über einem Teil des Blatts ("Menge", "Grund").
class _Label extends StatelessWidget {
  const _Label(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall!.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: KassaColors.of(context).ink2,
      ),
    );
  }
}

/// Minus, Menge, Plus über die ganze Breite. Ohne [onMinus] oder [onPlus]
/// ist die Taste grau.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.quantity,
    required this.name,
    required this.onMinus,
    required this.onPlus,
  });

  final int quantity;
  final String name;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return Row(
      children: [
        _StepKey(
          key: const Key('cancel-minus'),
          icon: LucideIcons.minus,
          label: l.kassaOneLess(name),
          onTap: onMinus,
        ),
        Expanded(
          child: Ltr(
            child: Text(
              '$quantity',
              key: const Key('cancel-quantity'),
              textAlign: TextAlign.center,
              maxLines: 1,
              style: text.headlineMedium!.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        _StepKey(
          key: const Key('cancel-plus'),
          icon: LucideIcons.plus,
          label: l.kassaOneMore(name),
          onTap: onPlus,
        ),
      ],
    );
  }
}

/// Plus oder Minus: 56 dp, ohne [onTap] grau (wie im Blatt "Pfand zurück").
class _StepKey extends StatelessWidget {
  const _StepKey({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
      child: Container(
        width: KassaTokens.keypadKeyHeight,
        height: KassaTokens.keypadKeyHeight,
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
        ),
        child: Icon(icon, size: 22, color: c.ink),
      ),
    );
  }
}

/// Die Gründe als große Tasten, zwei in einer Reihe; der gewählte in der
/// Akzentfarbe.
class _Reasons extends StatelessWidget {
  const _Reasons({
    required this.reasons,
    required this.selected,
    required this.onChoose,
  });

  final List<CancelReason> reasons;
  final CancelReason? selected;
  final ValueChanged<CancelReason> onChoose;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - KassaTokens.spaceMd) / 2;
        return Wrap(
          spacing: KassaTokens.spaceMd,
          runSpacing: KassaTokens.spaceMd,
          children: [
            for (final r in reasons)
              SizedBox(
                width: w,
                child: _ReasonKey(
                  key: Key('cancel-reason-${r.name}'),
                  label: cancelReasonText(l, r),
                  selected: selected == r,
                  onTap: () => onChoose(r),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Eine Taste für einen Grund: mindestens 56 dp hoch, der Text darf auf
/// zwei Zeilen gehen.
class _ReasonKey extends StatelessWidget {
  const _ReasonKey({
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
    final ink = selected ? c.onAccent : c.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : KassaTokens.motionFast,
        constraints: const BoxConstraints(
          minHeight: KassaTokens.keypadKeyHeight,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceMd,
          vertical: KassaTokens.spaceSm,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: KassaTokens.borderButton,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium!
              .copyWith(fontWeight: FontWeight.w700, height: 1.2, color: ink),
        ),
      ),
    );
  }
}

/// Statt des Blatts, wenn nur der Chef storniert: der Hinweis und "Zurück".
class _ChefOnly extends StatelessWidget {
  const _ChefOnly({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return PayColumnFrame(
      child: Column(
        key: const Key('cancel-chef-only'),
        children: [
          SheetHeader(
            title: l.orderCancelTitle,
            backKey: const Key('cancel-back'),
            onBack: onBack,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(KassaTokens.spaceXl),
                decoration: BoxDecoration(
                  color: c.warnBg,
                  borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(LucideIcons.lock, size: 22, color: c.warnInk),
                    const SizedBox(width: KassaTokens.spaceLg),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          l.orderCancelChefOnly,
                          style: text.titleMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                            color: c.warnInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: PrimaryButton(
              key: const Key('cancel-chef-only-back'),
              label: l.orderCancelBack,
              filled: false,
              height: KassaTokens.secondaryActionHeight,
              onPressed: onBack,
            ),
          ),
        ],
      ),
    );
  }
}
