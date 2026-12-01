import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_sync_providers.dart';
import 'core/app_language.dart';
import 'core/orientation_policy.dart';
import 'data/providers.dart';
import 'data/settings_repository.dart';
import 'domain/device_role.dart';
import 'features/handheld/handheld_home.dart';
import 'features/login/pin_screen.dart';
import 'features/login/session.dart';
import 'features/settings/plan_guard.dart';
import 'features/setup/setup_screen.dart';
import 'features/shell/shell_screen.dart';
import 'l10n/generated/l10n.dart';
import 'remote/remote_providers.dart';
import 'ui/ltr.dart';
import 'ui/primary_button.dart';
import 'ui/system_bars.dart';
import 'ui/theme.dart';
import 'ui/tokens.dart';

/// Die Sprache der Oberfläche, aus den Einstellungen der Kassa. Solange sie
/// nicht geladen sind: Deutsch.
final appLanguageProvider = Provider<AppLanguage>(
  (ref) =>
      ref.watch(settingsStreamProvider.select((s) => s.value?.language)) ??
      AppLanguage.de,
);

/// Wurzel der App: Einrichtung, solange es keine Speisekarte und keinen Chef
/// gibt, dann Anmeldung, dann die Kassa.
class KassaApp extends ConsumerWidget {
  const KassaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Der Abgleich im Hintergrund beginnt, sobald die Kassa gekoppelt ist.
    if (ref.watch(hasServerProvider) &&
        ref.watch(syncStateProvider.select((s) => s.value?.paired ?? false))) {
      ref.watch(syncServiceProvider);
    }
    // Die Zentrale für Handgeräte: lauscht nur bei "Restaurant" mit einem
    // Handgerät an einer Kassa; sonst ist nichts offen.
    ref.watch(hubListeningProvider);
    // Das Angebot Imbiss: zurück auf Imbiss, sobald nichts mehr offen ist.
    ref.watch(planGuardProvider);
    // Solange die Einstellungen nicht geladen sind: wie das Tablet.
    final mode = ref.watch(
      settingsStreamProvider.select((s) => s.value?.themeMode),
    );
    return MaterialApp(
      title: 'Kassa',
      debugShowCheckedModeBanner: false,
      theme: kassaTheme(Brightness.light),
      darkTheme: kassaTheme(Brightness.dark),
      locale: ref.watch(appLanguageProvider).locale,
      supportedLocales: L10n.supportedLocales,
      // Material aus `material_ui` (nicht `L10n.localizationsDelegates`: die
      // nennen die Material-Texte aus `flutter_localizations`, die die
      // Widgets von `material_ui` nicht lesen). Darin auch Widgets
      // (Leserichtung) und Cupertino.
      localizationsDelegates: const [
        L10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      themeMode: switch (mode) {
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      builder: (context, child) {
        // Systemweite Textvergrößerung höchstens bis 1,3.
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: KassaTokens.maxTextScale,
          child: _Orientation(child: SystemBarsFrame(child: child!)),
        );
      },
      home: const _Home(),
    );
  }
}

/// Setzt Hoch- oder Querformat nach [orientationsFor], sobald Rolle,
/// Einrichtung und Größe bekannt sind, und bei jeder Änderung. `main.dart`
/// hat beim Start quer gesetzt; solange das gilt, ruft dieses Widget nichts
/// auf (eine Kassa bleibt also genau wie bisher).
class _Orientation extends ConsumerStatefulWidget {
  const _Orientation({required this.child});

  final Widget child;

  @override
  ConsumerState<_Orientation> createState() => _OrientationState();
}

class _OrientationState extends ConsumerState<_Orientation> {
  List<DeviceOrientation> _applied = kassaStartOrientations;

  Future<void> _apply(List<DeviceOrientation> orientations) async {
    try {
      await SystemChrome.setPreferredOrientations(orientations);
    } catch (_) {
      // Ohne Android (Tests, andere Plattformen) bleibt die Lage, wie sie ist.
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(deviceRoleProvider).value;
    final setUp = ref.watch(setupCompleteProvider).value;
    final shortestSide = MediaQuery.sizeOf(context).shortestSide;
    if (role != null && setUp != null) {
      final wanted = orientationsFor(
        role: role,
        setUp: setUp,
        shortestSideDp: shortestSide,
      );
      if (!listEquals(wanted, _applied)) {
        _applied = wanted;
        _apply(wanted);
      }
    }
    return widget.child;
  }
}

class _EmptyScreen extends StatelessWidget {
  const _EmptyScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(backgroundColor: KassaColors.of(context).ground);
  }
}

/// Das erste Lesen der Datenbank ist gescheitert: ein Satz, der Fehler und eine
/// Taste, damit die Person am Tablet etwas melden kann.
class _StartError extends StatelessWidget {
  const _StartError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: c.ground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Die Kassa kann nicht starten.',
                  textAlign: TextAlign.center,
                  style: text.headlineMedium,
                ),
                const SizedBox(height: KassaTokens.spaceMd),
                Text(
                  'Die Daten auf diesem Tablet lassen sich nicht lesen.',
                  textAlign: TextAlign.center,
                  style: text.bodyLarge,
                ),
                const SizedBox(height: KassaTokens.spaceMd),
                Text(
                  '${error.runtimeType}: $error',
                  key: const Key('start-error-detail'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall!.copyWith(color: c.ink2),
                ),
                const SizedBox(height: KassaTokens.spaceXxl),
                PrimaryButton(
                  key: const Key('start-retry'),
                  label: 'Nochmal versuchen',
                  onPressed: onRetry,
                  muted: true,
                  height: KassaTokens.minTap + 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Ein Handgerät hat keine Einrichtung, keine Anmeldung der Kassa und
    // keine Kassa: nur seine eigene Wurzel.
    final role = ref.watch(deviceRoleProvider);
    if (role.value == DeviceRole.handheld) return const HandheldHome();
    // Solange die Datenbank das erste Mal gelesen wird: nur der Grund.
    final setup = ref.watch(setupCompleteProvider);
    final complete = setup.value;
    if (complete == null) {
      final error = setup.error;
      if (error == null) return const _EmptyScreen();
      return _StartError(
        error: error,
        onRetry: () {
          ref.invalidate(catalogProvider);
          ref.invalidate(setupCompleteProvider);
        },
      );
    }
    if (!complete) {
      // Erst die Rolle kennen: ein Handgerät sieht die Einrichtung nie.
      if (!role.hasValue && !role.hasError) return const _EmptyScreen();
      // Die Einrichtung bleibt Deutsch: von links nach rechts.
      return const Ltr(child: SetupScreen());
    }
    if (ref.watch(sessionProvider) == null) return const PinScreen();
    return const ShellScreen();
  }
}
