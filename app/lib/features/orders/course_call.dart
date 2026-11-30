// "2. Gang abrufen" in der Bestellung (Spec 5.2, Abrufen): die große Taste
// über "Zahlen" und "Bestellen", sobald an der Bestellung ein Gang wartet.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart' show KitchenMode;
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../kassa/cart_controller.dart';
import '../login/session.dart';
import 'order_kitchen.dart';

/// Die Taste `call-course` mit der Nummer des niedrigsten wartenden Gangs.
/// Wartet nichts, ist hier nichts (kein Platz, kein Bild). Sie hängt nicht am
/// Schalter "Gänge" und nicht an der Art der Kassa.
///
/// Ein Tipp ruft den Gang ab ([OrderRepository.callCourse]) und stößt die
/// Zettel an ([OrderKitchen.printEvent]), ohne auf den Drucker zu warten. Die
/// Taste antwortet sofort: Sie zeigt den nächsten wartenden Gang oder geht
/// weg, und nimmt bis zum Ergebnis keinen Tipp (zwei schnelle Tipps rufen
/// einen Gang ab). Scheitert das Speichern, ist nichts abgerufen: die Taste
/// zeigt wieder den Gang, und unter ihr steht `call-course-failed`. Eine
/// gesperrte Bestellung nimmt keinen Tipp. Geht die Bestellung durch den
/// Abruf zu Ende, sagt die Kassa kurz "Tisch 5 ist erledigt."
/// (`order-done-toast`) und verlässt die Bestellung von selbst.
class CourseCallButton extends ConsumerStatefulWidget {
  const CourseCallButton({super.key, required this.order});

  final Order order;

  @override
  ConsumerState<CourseCallButton> createState() => _CourseCallButtonState();
}

class _CourseCallButtonState extends ConsumerState<CourseCallButton> {
  /// Der höchste Gang, den dieser Tipp abgerufen hat (noch bevor die
  /// Datenbank es meldet); 0 ohne.
  int _called = 0;

  /// Der Abruf läuft: kein zweiter Tipp.
  bool _busy = false;

  bool _failed = false;

  Future<void> _call() async {
    final staff = ref.read(sessionProvider);
    if (_busy || staff == null || widget.order.isLocked) return;
    final course = _next;
    if (course == null) return;
    final before = _called;
    setState(() {
      _busy = true;
      _failed = false;
      _called = course;
    });
    final orders = ref.read(orderRepositoryProvider);
    final kitchen = ref.read(orderKitchenProvider);
    final cart = ref.read(cartProvider.notifier);
    // Der Satz "ist erledigt" hängt nicht an dieser Taste: Meldet die
    // Datenbank das Ende der Bestellung vor dem Ergebnis, verlässt die Kassa
    // die Bestellung, und die Taste ist weg. Darum jetzt merken, was der Satz
    // braucht (die Sprache und das Overlay der App).
    final l = L10n.of(context);
    final overlay = Overlay.of(context, rootOverlay: true);
    try {
      final settings = await ref.read(settingsRepositoryProvider).current();
      // Der Entwurf von "Neu" ist vorher gespeichert: ohne ihn wäre die
      // Bestellung nicht zu Ende.
      final result = await cart.afterDraftWrites(
        () => orders.callCourse(
          widget.order.id,
          staff: staff,
          kitchenOn: settings.kitchenMode != KitchenMode.off,
        ),
      );
      // Wirft nie; scheitert der Druck, zeigt die Kachel "Küchenbon fehlt".
      if (result.slip case final slip?) {
        unawaited(kitchen.printEvent(slip.orderId, slip.eventSeq));
      }
      if (mounted) setState(() => _busy = false);
      // Der Abruf hat die Bestellung beendet: die Kassa verlässt sie von
      // selbst und sagt, dass der Tisch erledigt ist, genau einmal, in
      // welcher Reihenfolge auch Ergebnis und Meldung der Datenbank kommen.
      if (result.order.state == OrderState.closed && overlay.mounted) {
        showUndoToast(
          overlay.context,
          overlay: overlay,
          message: l.orderDoneToast(switch (result.order.kind) {
            OrderKind.table => l.tablesTable(result.order.number),
            OrderKind.counter => l.tablesCounter(result.order.number),
          }),
          viewKey: const Key('order-done-toast'),
          liveRegion: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
        _called = before;
      });
    }
  }

  /// Der Gang, den die Taste zeigt: der niedrigste wartende über dem, den ein
  /// Tipp eben abgerufen hat.
  int? get _next =>
      widget.order.waitingCourses.where((c) => c > _called).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final course = _next;
    if (course == null) return const SizedBox.shrink();
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final enabled = !_busy && !widget.order.isLocked;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        KassaTokens.spaceXl,
        0,
        KassaTokens.spaceXl,
        KassaTokens.spaceXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            key: const Key('call-course'),
            onTap: enabled ? _call : null,
            child: Container(
              height: KassaTokens.courseCallHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: KassaTokens.spaceXxl,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
                border: Border.all(
                  color: c.accent,
                  width: KassaTokens.borderButton,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.conciergeBell, size: 26, color: c.accentInk),
                  const SizedBox(width: KassaTokens.spaceLg),
                  Flexible(
                    child: Text(
                      l.courseCall(course),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge!.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: c.accentInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(top: KassaTokens.spaceMd),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l.courseCallFailed,
                  key: const Key('call-course-failed'),
                  style: text.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: c.red,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
