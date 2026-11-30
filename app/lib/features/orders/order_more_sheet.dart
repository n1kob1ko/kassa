// "Mehr" in der Bestellung (Spec 5.3): "Zwischenrechnung" (5.7) und "Tisch
// wechseln" (5.8), als Blatt in der rechten Spalte.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../devices/printer.dart';
import '../../domain/order.dart';
import '../../domain/table_access.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/primary_button.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/tokens.dart';
import '../kassa/cart_controller.dart';
import '../login/session.dart';
import '../kassa/cash_sheet.dart' show PayColumnFrame;
import '../kassa/more_sheet.dart' show SheetHeader;
import 'interim_print.dart' show interimPrintProvider;

/// Wie es um die Zwischenrechnung steht, solange das Blatt offen ist.
sealed class InterimState {
  const InterimState();
}

/// Der Zettel wird gedruckt.
class InterimPrinting extends InterimState {
  const InterimPrinting();
}

/// Nichts ist gedruckt: der Drucker meldet [problem]; ohne [problem] ein
/// anderer Fehler (die Bestellung ließ sich nicht lesen).
class InterimFailed extends InterimState {
  const InterimFailed([this.problem]);

  final PrintProblem? problem;
}

/// Gedruckt, aber nicht im Protokoll vermerkt.
class InterimNotRecorded extends InterimState {
  const InterimNotRecorded();
}

/// Das Blatt "Mehr" (`order-more-sheet`) in der rechten Spalte der
/// Bestellung [order] (null: noch nichts gespeichert). Zwei große Tasten:
///
/// - "Zwischenrechnung" (`order-more-interim`, [onInterim]), nur mit
///   Bondrucker. Darunter der Stand [interim] (`interim-print-state`).
/// - "Tisch wechseln" (`order-more-move`, [onMove]).
/// - "Tisch übergeben" (`order-more-hand-over`, [onHandOver]), nur mit
///   [onHandOver], gespeicherter Bestellung und mindestens einer Person
///   außer der zuständigen, und nur, wenn die Person übergeben darf
///   ([canHandOver]). Mit "Neu" nicht leer geht sie trotzdem; ist die
///   Bestellung gesperrt (Kartenzahlung offen), ist sie abgeblendet, mit dem
///   Grund darunter.
///
/// Beide gehen nur, wenn "Neu" leer und etwas offen ist; sonst sind sie
/// gesperrt, mit dem Grund darunter ("Zuerst bestellen.", "Nichts offen.").
/// "Zurück" (`order-more-back`, [onBack]) führt wieder zur Bestellung. Das
/// Blatt selbst ändert nichts.
class OrderMoreSheet extends ConsumerWidget {
  const OrderMoreSheet({
    super.key,
    required this.order,
    required this.interim,
    required this.onInterim,
    required this.onMove,
    required this.onBack,
    this.onHandOver,
  });

  final Order? order;
  final InterimState? interim;
  final VoidCallback onInterim;
  final VoidCallback onMove;
  final VoidCallback onBack;

  /// "Tisch übergeben" ([onHandOver] ist null: die Zeile fehlt).
  final VoidCallback? onHandOver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final settings =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final newEmpty = ref.watch(cartProvider).isEmpty;
    final order = this.order;
    final open = order != null && order.hasOpen && !order.isLocked;
    final reason = !newEmpty
        ? l.orderOrderFirst
        : !open
        ? l.orderNothingOpen
        : null;
    final printer = settings.printerKind != PrinterKind.none;
    final me = ref.watch(sessionProvider);
    final staff = ref.watch(staffListProvider).value ?? const [];
    final handOver =
        onHandOver != null &&
        order != null &&
        me != null &&
        staff.any((p) => p.id != order.ownerId) &&
        canHandOver(
          access: settings.tableAccess,
          staff: me,
          ownerId: order.ownerId,
          staffIds: {for (final p in staff) p.id},
          locked: false,
        );
    return PayColumnFrame(
      child: Column(
        key: const Key('order-more-sheet'),
        children: [
          SheetHeader(
            title: l.kassaMore,
            backKey: const Key('order-more-back'),
            onBack: onBack,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (printer) ...[
                    _Entry(
                      entryKey: const Key('order-more-interim'),
                      label: l.orderInterim,
                      icon: LucideIcons.printer,
                      reason: reason,
                      onTap: onInterim,
                    ),
                    if (reason == null && interim != null)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: KassaTokens.spaceLg,
                        ),
                        child: _InterimStateView(state: interim!),
                      ),
                    const SizedBox(height: KassaTokens.spaceXl),
                  ],
                  // Solange die Zwischenrechnung druckt, bleibt der Platz: der
                  // Zettel trüge sonst den alten Namen. Der Druck selbst
                  // zählt ([InterimPrint.printingOrders]), nicht der Stand
                  // dieses Bildschirms: ein neu geöffneter weiß davon nichts.
                  ValueListenableBuilder<Set<String>>(
                    valueListenable: ref
                        .read(interimPrintProvider)
                        .printingOrders,
                    builder: (context, running, _) => _Entry(
                      entryKey: const Key('order-more-move'),
                      label: l.orderMoveTable,
                      icon: LucideIcons.arrowRightLeft,
                      reason: reason,
                      locked:
                          interim is InterimPrinting ||
                          (order != null && running.contains(order.id)),
                      onTap: onMove,
                    ),
                  ),
                  if (handOver) ...[
                    const SizedBox(height: KassaTokens.spaceXl),
                    _Entry(
                      entryKey: const Key('order-more-hand-over'),
                      label: order.kind == OrderKind.table
                          ? l.handOverTable
                          : l.handOverCounter,
                      icon: LucideIcons.userRoundPlus,
                      reason: order.isLocked ? l.handOverLocked : null,
                      onTap: onHandOver!,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Eine große Taste im Blatt; mit [reason] gesperrt und der Grund darunter
/// (gut lesbar, nicht abgedunkelt).
class _Entry extends StatelessWidget {
  const _Entry({
    required this.entryKey,
    required this.label,
    required this.icon,
    required this.reason,
    this.locked = false,
    required this.onTap,
  });

  final Key entryKey;
  final String label;
  final IconData icon;
  final String? reason;

  /// Gesperrt, ohne Grund darunter (er steht schon an anderer Stelle).
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final reason = this.reason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(
          key: entryKey,
          child: PrimaryButton(
            label: label,
            icon: icon,
            filled: false,
            height: KassaTokens.secondaryActionHeight,
            onPressed: reason == null && !locked ? onTap : null,
          ),
        ),
        if (reason != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KassaTokens.spaceXs,
              KassaTokens.spaceSm,
              KassaTokens.spaceXs,
              0,
            ),
            child: Text(
              reason,
              style: text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
                color: c.ink2,
              ),
            ),
          ),
      ],
    );
  }
}

/// Der Stand der Zwischenrechnung: "wird gedruckt" ruhig, ein Fehler in
/// `warnBg` (ein neuer Tipp auf "Zwischenrechnung" druckt noch einmal).
class _InterimStateView extends StatelessWidget {
  const _InterimStateView({required this.state});

  final InterimState state;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final message = switch (state) {
      InterimPrinting() => l.orderInterimPrinting,
      InterimFailed(:final problem?) => printProblemText(l, problem),
      InterimFailed() => l.orderInterimFailed,
      InterimNotRecorded() => l.orderInterimNotRecorded,
    };
    if (state is InterimPrinting) {
      return Semantics(
        liveRegion: true,
        child: Text(
          message,
          key: const Key('interim-print-state'),
          textAlign: TextAlign.center,
          style: text.bodyLarge!.copyWith(
            fontWeight: FontWeight.w600,
            color: c.ink2,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.warnBg,
        borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
      ),
      child: Semantics(
        liveRegion: true,
        child: Text(
          message,
          key: const Key('interim-print-state'),
          style: text.bodyLarge!.copyWith(
            fontWeight: FontWeight.w700,
            color: c.warnInk,
          ),
        ),
      ),
    );
  }
}
