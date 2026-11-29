// Was der Bon von heute und "Neu" einer Bestellung gleich tun: "Leeren" mit
// Rückgängig und das Aufleuchten neuer Zeilen.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cart.dart';
import '../../ui/undo_toast.dart';
import 'cart_controller.dart';

/// Für die Spalte, die den offenen Bon ([cartProvider]) zeigt.
///
/// [clearWithUndo] leert den Bon und zeigt den Hinweis mit "Rückgängig";
/// jede andere Änderung des Bons schließt ihn wieder. [listenCartEdits] (im
/// `build` zu rufen) zählt je Zeile [flash] hoch, wenn sie neu ist oder mehr
/// wird.
mixin CartEdits<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// Je Zeile ein Zähler: steigt er, leuchtet die Zeile einmal auf.
  final Map<String, int> flash = {};

  /// Schließt den Hinweis "geleert", solange er offen ist.
  VoidCallback? _closeToast;

  /// Der leere Bon, auf den sich der Hinweis bezieht.
  Cart? _clearedCart;

  /// Schließt den Hinweis "geleert", falls er offen ist.
  void dismissToast() {
    _closeToast?.call();
    _closeToast = null;
    _clearedCart = null;
  }

  /// Leert den Bon und zeigt [message] mit "Rückgängig". Ein leerer Bon
  /// bleibt, wie er ist.
  void clearWithUndo(String message) {
    final controller = ref.read(cartProvider.notifier);
    final before = ref.read(cartProvider);
    if (before.isEmpty) return;
    controller.clear();
    _clearedCart = ref.read(cartProvider);
    _closeToast = showUndoToast(
      context,
      message: message,
      onUndo: () {
        _closeToast = null;
        _clearedCart = null;
        controller.restore(before);
      },
    );
  }

  /// Im `build` zu rufen. [onLineAdded]: eine Zeile ist neu dazugekommen.
  void listenCartEdits({VoidCallback? onLineAdded}) {
    ref.listen(cartProvider, (prev, next) {
      if (_clearedCart != null && !identical(next, _clearedCart)) {
        dismissToast();
      }
      final old = {
        for (final l in prev?.lines ?? const <CartLine>[]) l.lineId: l,
      };
      var added = false;
      for (final l in next.lines) {
        final was = old[l.lineId];
        if (was == null || l.quantity > was.quantity) {
          flash[l.lineId] = (flash[l.lineId] ?? 0) + 1;
          if (was == null) added = true;
        }
      }
      if (added) onLineAdded?.call();
    });
  }
}
