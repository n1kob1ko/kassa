// Stufe 4b-1 (Spec 5.2): die Karte "Handgeräte" in den Einstellungen der
// Kassa, unter der Karte "Mitarbeiter" (nur "Restaurant", nur Chef).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart' show RegisterKind;
import '../../data/providers.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/hub.dart';
import '../../remote/remote_providers.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import '../../ui/undo_toast.dart';
import '../login/session.dart';
import 'handheld_pair_sheet.dart';
import 'settings_rows.dart';

/// Die Karte `handheld-card`: ein Satz, die Taste "Handgerät verbinden" und
/// je gekoppeltem Gerät eine Zeile `handheld-row-<nummer>` mit Punkt (grün:
/// verbunden; grau: zuletzt gesehen um 19:42), dem Namen der angemeldeten
/// Person und "Entfernen" (sperrt sofort aus, "Rückgängig" sieben
/// Sekunden). Ohne Handgerät entsteht dafür keine Zentrale. Kann die Kassa
/// im WLAN nicht lauschen (der Anschluss ist belegt), steht oben die Zeile
/// `handheld-listen-error` mit "Noch einmal versuchen".
class HandheldSection extends ConsumerWidget {
  const HandheldSection({super.key});

  Future<void> _pair(BuildContext context) async {
    final overlay = Overlay.of(context, rootOverlay: true);
    final l = L10n.of(context);
    final number = await showHandheldPairSheet(context);
    if (number == null || !overlay.mounted) return;
    showUndoToast(
      overlay.context,
      overlay: overlay,
      message: l.handheldCardNowConnected(number),
      liveRegion: true,
    );
  }

  void _remove(
    BuildContext context,
    WidgetRef ref,
    HubPresence device,
  ) async {
    final overlay = Overlay.of(context, rootOverlay: true);
    final l = L10n.of(context);
    final handhelds = ref.read(handheldRepositoryProvider);
    // Sofort aussperren; der Hinweis wartet nicht auf das Aufräumen danach.
    final removing = ref
        .read(handheldHubProvider)
        .remove(device.handheldId)
        .then((_) => true, onError: (Object _) => false);
    showUndoToast(
      overlay.context,
      overlay: overlay,
      message: l.handheldCardRemoved(device.number),
      liveRegion: true,
      // Zurück in die Liste; das Gerät verbindet sich von selbst wieder
      // (mit neuer Anmeldung).
      onUndo: () => unawaited(() async {
        await removing;
        try {
          await handhelds.restore(device.handheldId);
        } on Object {
          // Bleibt entfernt.
        }
      }()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isChef = ref.watch(sessionProvider)?.isChef ?? false;
    final restaurant = ref.watch(
      settingsStreamProvider.select(
        (s) => s.value?.registerKind == RegisterKind.restaurant,
      ),
    );
    if (!isChef || !restaurant) return const SizedBox.shrink();
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final devices = ref.watch(handheldPresenceProvider);
    final listenError = ref.watch(hubListenErrorProvider);

    return SettingsCard(
      key: const Key('handheld-card'),
      title: l.handheldCardTitle,
      rows: [
        if (listenError)
          _ListenErrorRow(
            key: const Key('handheld-listen-error'),
            onRetry: () => retryHubListen(ref),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.handheldCardHelp,
                style: text.bodyMedium!.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  height: 1.4,
                  color: c.ink2,
                ),
              ),
              const SizedBox(height: KassaTokens.spaceXl),
              PrimaryButton(
                key: const Key('handheld-pair'),
                label: l.handheldCardPair,
                icon: LucideIcons.qrCode,
                filled: false,
                height: KassaTokens.smallActionHeight,
                onPressed: () => unawaited(_pair(context)),
              ),
            ],
          ),
        ),
        for (final d in devices)
          _DeviceRow(
            key: Key('handheld-row-${d.number}'),
            device: d,
            onRemove: () => _remove(context, ref, d),
          ),
      ],
    );
  }
}

/// Eine Zeile der Liste: Punkt, "Handgerät 2", darunter "verbunden · Anna"
/// oder "zuletzt gesehen um 19:42", rechts "Entfernen".
class _DeviceRow extends StatelessWidget {
  const _DeviceRow({super.key, required this.device, required this.onRemove});

  final HubPresence device;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final n = device.number;
    final seen = device.lastSeenAt;
    final String status;
    if (device.connected) {
      status = l.handheldCardConnected;
    } else if (seen != null) {
      final hhmm =
          '${seen.hour.toString().padLeft(2, '0')}:'
          '${seen.minute.toString().padLeft(2, '0')}';
      status = l.handheldCardLastSeen(ltrIsolate(context, hhmm));
    } else {
      status = l.handheldCardNeverSeen;
    }
    final name = device.connected ? device.staffName : null;
    final small = text.bodyMedium!.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: c.ink2,
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceLg),
        child: Row(
          children: [
            AnimatedContainer(
              key: Key('handheld-dot-$n'),
              duration: KassaTokens.motionFade,
              curve: KassaTokens.motionCurve,
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: device.connected ? c.green : c.line,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: KassaTokens.spaceXl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.handheldNumber(n),
                    style: text.bodyMedium!.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: KassaTokens.spaceXxs),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: status,
                          style: device.connected
                              ? small.copyWith(color: c.green)
                              : small,
                        ),
                        if (name != null) ...[
                          TextSpan(text: ' · ', style: small),
                          TextSpan(
                            text: name,
                            style: small.copyWith(color: c.ink),
                          ),
                        ],
                      ],
                    ),
                    key: Key('handheld-status-$n'),
                  ),
                ],
              ),
            ),
            const SizedBox(width: KassaTokens.spaceXl),
            Pressable(
              key: Key('handheld-remove-$n'),
              onTap: onRemove,
              semanticLabel: '${l.handheldCardRemove}: ${l.handheldNumber(n)}',
              minTapSize: const Size(0, KassaTokens.smallActionHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceLg,
                  vertical: KassaTokens.spaceMd,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.trash2, size: 20, color: c.red),
                    const SizedBox(width: KassaTokens.spaceMd),
                    Text(
                      l.handheldCardRemove,
                      style: text.bodyMedium!.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.red,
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

/// Die rote Zeile, wenn die Kassa im WLAN nicht lauschen kann: Satz und
/// "Noch einmal versuchen" (`handheld-listen-retry`), Tippfläche wie
/// "Entfernen".
class _ListenErrorRow extends StatelessWidget {
  const _ListenErrorRow({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceLg),
        child: Row(
          children: [
            Icon(LucideIcons.wifiOff, size: 20, color: c.red),
            const SizedBox(width: KassaTokens.spaceXl),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l.handheldCardListenError,
                  style: text.bodyMedium!.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: c.red,
                  ),
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceXl),
            Pressable(
              key: const Key('handheld-listen-retry'),
              onTap: onRetry,
              semanticLabel: l.handheldTryAgain,
              minTapSize: const Size(0, KassaTokens.smallActionHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: KassaTokens.spaceLg,
                  vertical: KassaTokens.spaceMd,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.refreshCw, size: 20, color: c.ink),
                    const SizedBox(width: KassaTokens.spaceMd),
                    Text(
                      l.handheldTryAgain,
                      style: text.bodyMedium!.copyWith(
                        fontSize: 16,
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
      ),
    );
  }
}
