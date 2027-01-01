import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/app_language.dart' show RegisterKind;
import '../../core/edition.dart';
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../l10n/generated/l10n.dart';
import '../../rksv/card/card_facts.dart';
import '../../rksv/online/atrust_client.dart' show AtrustSystem;
import '../../ui/language_picker.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';
import '../items/item_detail.dart' show FailedHint;
import '../login/session.dart';
import 'card_check_screen.dart';
import 'card_panel.dart';
import 'card_setup_screen.dart';
import 'connection_check_screen.dart';
import 'credentials_screen.dart';
import 'device_test_screen.dart';
import 'handheld_section.dart';
import 'kitchen_section.dart';
import 'payment_section.dart';
import 'printer_panel.dart';
import 'receipt_section.dart';
import 'register_kind_section.dart';
import 'reimport_panel.dart';
import 'server_panel.dart';
import 'settings_rows.dart';
import 'setup_facts_screen.dart';
import 'signature_panel.dart';
import 'signer_choice_screen.dart';
import 'staff_section.dart';

/// Der Bereich Einstellungen (nur Chef): links Signatur, Kassa, Zahlen und
/// Kundenbon, rechts Sprache, Geräte, Küche, Anzeige und Server (Signatur oben links wie
/// im Entwurf `s1b-2`; sie muss ohne Scrollen ganz im Bild stehen, darum steht
/// die Sprache oben rechts).
/// Jede Änderung wird sofort gespeichert, der Bildschirm folgt dem Strom der
/// Einstellungen.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    required this.testingDevices,
    required this.onTestingDevices,
    required this.checkingCard,
    required this.onCheckingCard,
    required this.checkingConnection,
    required this.onCheckingConnection,
    required this.credentials,
    required this.onCredentials,
    required this.cardSetup,
    required this.onCardSetup,
    required this.choosingSigner,
    required this.onChoosingSigner,
    required this.cardFacts,
    required this.onCardFacts,
  });

  /// Die Seite "Geräte testen" ersetzt die Karten, bis sie geschlossen wird.
  /// Der Zustand liegt in der Kopfleiste-Hülle (`ShellScreen`), damit auch
  /// "Zurück" des Tablets sie schließen kann.
  final bool testingDevices;
  final ValueChanged<bool> onTestingDevices;

  /// Die Seite "Karte prüfen" ersetzt die Karten wie "Geräte testen".
  final bool checkingCard;
  final ValueChanged<bool> onCheckingCard;

  /// Die Seite "Verbindung prüfen" ersetzt die Karten wie "Karte prüfen",
  /// geöffnet wie angegeben; `null` zeigt die Karten.
  final ConnectionCheckOpening? checkingConnection;
  final ValueChanged<ConnectionCheckOpening?> onCheckingConnection;

  /// Der Weg "Zugangsdaten von A-Trust" ersetzt die Karten wie "Verbindung
  /// prüfen"; `null` zeigt die Karten.
  final CredentialsRoute? credentials;
  final ValueChanged<CredentialsRoute?> onCredentials;

  /// Die Seite "Karte und PIN" ersetzt die Karten wie "Karte prüfen", für
  /// diesen Zweck; `null` zeigt die Karten.
  final CardSetupPurpose? cardSetup;
  final ValueChanged<CardSetupPurpose?> onCardSetup;

  /// Die Wahl "Womit signiert die Kassa?" ersetzt die Karten. Bleibt unter
  /// "Karte und PIN" ([cardSetup] ist dann [CardSetupPurpose.live]) und unter
  /// den Zugangsdaten, wenn sie von hier geöffnet wurden: "Zurück" führt
  /// dann zu ihr.
  final bool choosingSigner;
  final ValueChanged<bool> onChoosingSigner;

  /// "Angaben für FinanzOnline" mit dieser Karte steht über "Karte und PIN";
  /// `null` ohne.
  final CardFacts? cardFacts;
  final ValueChanged<CardFacts?> onCardFacts;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _failed = false;

  /// Das Ergebnis eines Wegs, der eben geschlossen hat ("Die Kassa ist in
  /// Betrieb."), für die Karte "Signatur". Geht weg, sobald eine Seite an
  /// Stelle der Karten öffnet.
  String? _announcement;

  @override
  void initState() {
    super.initState();
    // "Geräte testen" ist schon offen (die Seite blieb von vorher).
    if (widget.testingDevices) ref.read(printerAskProvider).forget();
  }

  @override
  void didUpdateWidget(SettingsScreen old) {
    super.didUpdateWidget(old);
    // Wer "Geräte testen" öffnet, kümmert sich um die Geräte: die Kassa darf
    // danach wieder nach der Erlaubnis für den Drucker fragen.
    if (widget.testingDevices && !old.testingDevices) {
      ref.read(printerAskProvider).forget();
    }
    if (widget.testingDevices ||
        widget.checkingCard ||
        widget.checkingConnection != null ||
        widget.credentials != null ||
        widget.cardSetup != null ||
        widget.choosingSigner ||
        widget.cardFacts != null) {
      _announcement = null;
    }
  }

  Future<void> _change(
    RegisterSettings Function(RegisterSettings s) change,
  ) async {
    final repo = ref.read(settingsRepositoryProvider);
    try {
      await repo.save(change(await repo.current()));
      if (mounted && _failed) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Die Seiten der Einrichtung bleiben Deutsch und stehen darum in jeder
    // Sprache von links nach rechts (wie die Abschnitte Signatur, Drucker,
    // Karte, Server und Neu einspielen unten).
    if (widget.testingDevices) {
      return Ltr(
        child: DeviceTestScreen(
          key: const Key('device-test'),
          onBack: () => widget.onTestingDevices(false),
        ),
      );
    }
    if (widget.checkingCard) {
      return Ltr(
        child: CardCheckScreen(
          key: const Key('card-check'),
          onBack: () => widget.onCheckingCard(false),
        ),
      );
    }
    if (widget.checkingConnection case final opening?) {
      return Ltr(
        child: ConnectionCheckScreen(
          key: const Key('connection-check-screen'),
          opening: opening,
          // In Betrieb prüft "Verbindung prüfen" das echte System, ohne
          // "Weiter": Es gibt keinen nächsten Schritt.
          system: opening == ConnectionCheckOpening.checkLive
              ? AtrustSystem.live
              : AtrustSystem.test,
          onBack: () => widget.onCheckingConnection(null),
        ),
      );
    }
    if (widget.cardFacts case final card?) {
      return Ltr(
        child: SetupFactsScreen.card(
          key: const Key('setup-facts-card'),
          card: card,
          // Zurück zu "Karte und PIN", das darunter liegt.
          onBack: () => widget.onCardFacts(null),
          onLive: () {
            setState(() => _announcement = 'Die Kassa ist in Betrieb.');
            widget.onCardFacts(null);
            widget.onCardSetup(null);
            widget.onChoosingSigner(false);
          },
        ),
      );
    }
    if (widget.cardSetup case final purpose?) {
      return Ltr(
        child: CardSetupScreen(
          key: const Key('card-setup-screen'),
          purpose: purpose,
          // Auf dem Weg zum echten Betrieb liegt die Wahl darunter.
          onBack: () => widget.onCardSetup(null),
          onLive: (facts) => widget.onCardFacts(facts),
          onProbeStarted: (sentence) {
            setState(() => _announcement = sentence);
            widget.onCardSetup(null);
          },
        ),
      );
    }
    if (widget.credentials case final route?) {
      return Ltr(
        child: CredentialsScreen(
          key: const Key('credentials-screen'),
          edit: route.edit,
          checking: route.check,
          onChecking: (check) =>
              widget.onCredentials(CredentialsRoute(check: check)),
          setup: route.setup,
          onSetup: (facts) => widget.onCredentials(
            facts == null
                ? const CredentialsRoute()
                : CredentialsRoute(setup: facts),
          ),
          onLive: () {
            setState(() => _announcement = 'Die Kassa ist in Betrieb.');
            widget.onCredentials(null);
            widget.onChoosingSigner(false);
          },
          // Von der Wahl geöffnet, liegt sie darunter, und "Zurück" führt zu
          // ihr; sonst in die Einstellungen.
          onBack: () => widget.onCredentials(null),
        ),
      );
    }
    if (widget.choosingSigner) {
      return Ltr(
        child: SignerChoiceScreen(
          key: const Key('signer-choice-screen'),
          onCard: () => widget.onCardSetup(CardSetupPurpose.live),
          // Die Wahl bleibt unter den Zugangsdaten.
          onOnline: () => widget.onCredentials(const CredentialsRoute()),
          onBack: () => widget.onChoosingSigner(false),
        ),
      );
    }
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final s =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final business = ref.watch(catalogStreamProvider).value?.businessName;
    const gap = SizedBox(height: KassaTokens.spaceXxl);
    final edition = ref.watch(editionProvider);
    final hideKind =
        edition.imbissOnly && s.registerKind != RegisterKind.restaurant;

    final language = SettingsCard(
      title: l.languageSectionTitle,
      rows: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceXxl),
          child: LanguagePicker(
            value: s.language,
            onChanged: (l) => _change((s) => s.copyWith(language: l)),
          ),
        ),
      ],
    );
    final devices = SettingsCard(
      title: l.settingsDevices,
      rows: [
        const Ltr(child: PrinterPanel()),
        const Ltr(child: CardPanel()),
        SettingsRow(
          title: l.settingsDrawer,
          help: l.settingsDrawerHelp,
          control: RowToggle(
            key: const Key('toggle-drawer'),
            label: l.settingsDrawer,
            value: s.cashDrawerEnabled,
            onChanged: (v) => _change((s) => s.copyWith(cashDrawerEnabled: v)),
          ),
        ),
        Pressable(
          key: const Key('open-device-test'),
          onTap: () => widget.onTestingDevices(true),
          semanticLabel: l.settingsDeviceTest,
          child: SettingsRow(
            title: l.settingsDeviceTest,
            help: l.settingsDeviceTestHelp,
            control: Icon(
              directionalIcon(
                context,
                ltr: LucideIcons.chevronRight,
                rtl: LucideIcons.chevronLeft,
              ),
              size: 24,
              color: c.ink2,
            ),
          ),
        ),
      ],
    );
    final display = SettingsCard(
      title: l.settingsDisplay,
      rows: [
        SettingsRow(
          title: l.settingsImages,
          help: l.settingsImagesHelp,
          control: RowToggle(
            key: const Key('toggle-images'),
            label: l.settingsImages,
            value: s.showImages,
            onChanged: (v) => _change((s) => s.copyWith(showImages: v)),
          ),
        ),
        SettingsRow(
          title: l.settingsView,
          help: l.settingsViewHelp,
          below: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Segmented<AppThemeMode>(
              segments: [
                (AppThemeMode.system, l.settingsThemeSystem),
                (AppThemeMode.light, l.settingsThemeLight),
                (AppThemeMode.dark, l.settingsThemeDark),
              ],
              selected: s.themeMode,
              keyFor: (m) => Key('theme-${m.name}'),
              onSelected: (m) => _change((s) => s.copyWith(themeMode: m)),
            ),
          ),
        ),
      ],
    );
    final register = SettingsCard(
      title: l.settingsRegister,
      rows: [
        SettingsRow(
          title: l.settingsVoidChef,
          help: l.settingsVoidChefHelp,
          control: RowToggle(
            key: const Key('toggle-void-chef'),
            label: l.settingsVoidChef,
            value: s.voidRequiresChef,
            onChanged: (v) => _change((s) => s.copyWith(voidRequiresChef: v)),
          ),
        ),
        const Ltr(child: ReimportPanel()),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: KassaTokens.receiptHeaderHeight,
            child: Row(
              children: [
                Text(l.settingsTitle, style: text.headlineMedium),
                const SizedBox(width: KassaTokens.spaceLg),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      // "Kassa 1": Name der App und Nummer, in jeder Sprache.
                      business == null
                          ? 'Kassa 1'
                          : l.settingsRegisterAt(business),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.ink2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_failed) const FailedHint(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Ltr(
                      child: SignaturePanel(
                        announcement: _announcement,
                        onOpenCardCheck: () => widget.onCheckingCard(true),
                        onOpenConnectionCheck: widget.onCheckingConnection,
                      ),
                    ),
                    gap,
                    register,
                    gap,
                    PaymentSection(settings: s, onChange: _change),
                    gap,
                    ReceiptSection(settings: s, onChange: _change),
                  ],
                ),
              ),
              const SizedBox(width: KassaTokens.spaceXxl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Die Imbisskasse (1.23.0) kennt keine Wahl der Art:
                    // die Karte fehlt, solange die Kassa auf Imbiss steht.
                    if (!hideKind)
                      RegisterKindSection(
                        settings: s,
                        onChange: (n) => _change(
                          (cur) => cur.copyWith(
                            registerKind: n.registerKind,
                            tableCount: n.tableCount,
                            orderCancelChefOnly: n.orderCancelChefOnly,
                            coursesEnabled: n.coursesEnabled,
                          ),
                        ),
                      ),
                    // Die Karte "Mitarbeiter" unter der Karte "Räume", darunter
                    // für den Chef die Karte "Handgeräte".
                    if (s.registerKind == RegisterKind.restaurant) ...[
                      gap,
                      StaffSection(settings: s),
                      if (ref.watch(sessionProvider)?.isChef ?? false) ...[
                        gap,
                        const HandheldSection(),
                      ],
                    ],
                    if (!hideKind) gap,
                    language,
                    gap,
                    devices,
                    gap,
                    KitchenSection(settings: s, onChange: _change),
                    gap,
                    display,
                    gap,
                    const Ltr(child: ServerPanel()),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: KassaTokens.spaceXxl),
          Text(
            switch (edition) {
              AppEdition.imbiss => l.settingsVersionImbiss(appVersion),
              AppEdition.gastro => l.settingsVersionGastro(appVersion),
              AppEdition.all => l.settingsVersion(appVersion),
            },
            key: const Key('app-version'),
            style: text.bodySmall!.copyWith(color: c.ink2),
          ),
        ],
      ),
    );
  }
}
