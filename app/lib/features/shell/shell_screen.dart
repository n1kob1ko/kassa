import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/edition.dart';
import '../../data/providers.dart';
import '../../devices/device_providers.dart';
import '../../rksv/card/card_facts.dart';
import '../../ui/app_header.dart';
import '../../core/app_language.dart' show RegisterKind;
import '../../ui/tokens.dart';
import '../bons/bons_screen.dart';
import '../close/close_screen.dart';
import '../close/forgotten_close_banner.dart';
import '../items/items_screen.dart';
import '../kassa/kassa_screen.dart';
import '../kassa/sale_service.dart';
import '../kassa/unclear_card_payment.dart';
import '../login/session.dart';
import '../orders/restaurant_kassa.dart';
import '../overview/overview_screen.dart';
import '../settings/card_setup_screen.dart' show CardSetupPurpose;
import '../settings/credentials_screen.dart' show CredentialsRoute;
import '../settings/settings_screen.dart';
import '../settings/signature_panel.dart' show ConnectionCheckOpening;
import '../stock/stock_screen.dart';
import 'irreversible_step.dart';

/// Öffnet in den Einstellungen "Zugangsdaten von A-Trust", mit [edit] gleich
/// die Felder. Wie jede Seite der Einstellungen nur für den Chef: Für jemand
/// anderen geschieht nichts, auch nichts, was ein späterer Chef sähe.
/// [context] liegt unter der [ShellScreen].
void openCredentials(BuildContext context, {bool edit = false}) => context
    .findAncestorStateOfType<_ShellScreenState>()
    ?._openCredentials(edit: edit);

/// Öffnet in den Einstellungen "Karte und PIN" für [purpose], nur für den
/// Chef und unter denselben Bedingungen wie [openCredentials]. [context]
/// liegt unter der [ShellScreen].
void openCardSetup(BuildContext context, CardSetupPurpose purpose) => context
    .findAncestorStateOfType<_ShellScreenState>()
    ?._openCardSetup(purpose);

/// Öffnet in den Einstellungen die Wahl "Womit signiert die Kassa?", nur
/// für den Chef und unter denselben Bedingungen wie [openCredentials].
/// [context] liegt unter der [ShellScreen].
void openSignerChoice(BuildContext context) =>
    context.findAncestorStateOfType<_ShellScreenState>()?._openSignerChoice();

/// Kopfleiste und der gewählte Bereich darunter.
class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  AppArea _area = AppArea.kassa;

  /// Die Einstellungen stehen an Stelle des Bereichs. [_area] bleibt, damit
  /// der Knopf dorthin zurückführt.
  bool _settingsOpen = false;

  /// Die Seite "Geräte testen" ersetzt die Karten der Einstellungen.
  bool _testingDevices = false;

  /// Die Seite "Karte prüfen" ersetzt die Karten der Einstellungen.
  bool _checkingCard = false;

  /// Die Seite "Verbindung prüfen" ersetzt die Karten der Einstellungen, wie
  /// sie geöffnet wurde; `null` ohne.
  ConnectionCheckOpening? _checkingConnection;

  /// Der Weg "Zugangsdaten von A-Trust" ersetzt die Karten der
  /// Einstellungen; `null` ohne.
  CredentialsRoute? _credentials;

  /// Die Seite "Karte und PIN" ersetzt die Karten der Einstellungen, für
  /// diesen Zweck; `null` ohne.
  CardSetupPurpose? _cardSetup;

  /// Die Wahl "Womit signiert die Kassa?" ersetzt die Karten der
  /// Einstellungen. Unter "Karte und PIN" und unter den Zugangsdaten, die von
  /// ihr aus geöffnet wurden, bleibt sie, damit "Zurück" zu ihr führt.
  /// [openCredentials] von anderswo schließt sie.
  bool _choosingSigner = false;

  /// "Angaben für FinanzOnline" mit den Angaben dieser Karte steht über
  /// "Karte und PIN" ([_cardSetup] ist dann [CardSetupPurpose.live]); `null`
  /// ohne.
  CardFacts? _cardFacts;

  /// Beim letzten Aufbau stand der Bereich "Kassa" da.
  bool _showedKassa = false;

  /// Eine Seite der Einstellungen darf öffnen: nur für den Chef, nicht
  /// während einer Kartenzahlung und nicht während eines Schritts, der sich
  /// nicht zurücknehmen lässt.
  bool get _mayOpenPage =>
      (ref.read(sessionProvider)?.isChef ?? false) &&
      ref.read(activeCardPaymentProvider) == null &&
      !ref.read(irreversibleStepProvider);

  /// Schließt jede Seite, die an Stelle der Karten der Einstellungen steht.
  void _closePages() {
    _testingDevices = false;
    _checkingCard = false;
    _checkingConnection = null;
    _credentials = null;
    _cardSetup = null;
    _choosingSigner = false;
    _cardFacts = null;
  }

  void _openCardSetup(CardSetupPurpose purpose) {
    if (!_mayOpenPage) return;
    setState(() {
      _settingsOpen = true;
      _closePages();
      _cardSetup = purpose;
    });
  }

  void _openCredentials({required bool edit}) {
    if (!_mayOpenPage) return;
    setState(() {
      _settingsOpen = true;
      _closePages();
      _credentials = CredentialsRoute(edit: edit);
    });
  }

  void _openSignerChoice() {
    if (!_mayOpenPage) return;
    setState(() {
      _settingsOpen = true;
      _closePages();
      _choosingSigner = true;
    });
  }

  /// "Zurück" des Tablets schließt die oberste offene Ebene: erst "Geräte
  /// testen", "Karte prüfen", "Verbindung prüfen" oder "Karte und PIN" (bei
  /// den Zugangsdaten erst die Prüfung oder die Angaben für FinanzOnline,
  /// dann die Zugangsdaten; auf dem Weg mit der Karte erst die Angaben, dann
  /// "Karte und PIN"; danach die Wahl, wenn sie darunter liegt), dann die
  /// Einstellungen. An der
  /// Kassa tut es nichts, die App verlässt man nur mit der Home-Geste. Das Blatt zur unklaren Kartenzahlung
  /// hat ein eigenes `PopScope`; jedes `PopScope` einer Route bekommt den Ruf,
  /// darum rührt dieser hier nichts an, solange das Blatt offen ist.
  void _onBack(bool didPop, Object? result) {
    if (didPop) return;
    if (ref.read(unclearCardPaymentsProvider).isNotEmpty) return;
    // Während der Inbetriebnahme oder der Außerbetriebnahme bleibt der
    // Bildschirm stehen, bis ihr Ergebnis da ist.
    if (ref.read(irreversibleStepProvider)) return;
    if (_testingDevices) {
      setState(() => _testingDevices = false);
    } else if (_checkingCard) {
      setState(() => _checkingCard = false);
    } else if (_checkingConnection != null) {
      setState(() => _checkingConnection = null);
    } else if (_cardFacts != null) {
      setState(() => _cardFacts = null);
    } else if (_cardSetup != null) {
      setState(() => _cardSetup = null);
    } else if (_credentials?.check != null || _credentials?.setup != null) {
      setState(() => _credentials = const CredentialsRoute());
    } else if (_credentials != null) {
      setState(() => _credentials = null);
    } else if (_choosingSigner) {
      setState(() => _choosingSigner = false);
    } else if (_settingsOpen) {
      setState(() => _settingsOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final staff = ref.watch(sessionProvider);
    final c = KassaColors.of(context);
    if (staff == null) return Scaffold(backgroundColor: c.ground);
    final blocked = ref.watch(unclearCardPaymentsProvider).isNotEmpty;
    // Während eine Kartenzahlung läuft, bleibt die Kassa stehen: kein anderer
    // Bereich, keine Einstellungen, kein Abmelden. Sonst ginge das Ergebnis
    // der Zahlung an einer Kassa verloren, die es nicht mehr gibt.
    // Ebenso während der Inbetriebnahme und der Außerbetriebnahme: Ihr
    // Ergebnis (der neue Stand oder der Satz, warum nicht) muss zu sehen
    // sein.
    final paying =
        ref.watch(activeCardPaymentProvider) != null ||
        ref.watch(irreversibleStepProvider);
    // Wer in den Bereich "Kassa" wechselt (oder sich anmeldet), bekommt wie
    // in 1.13.0 eine Kassa, die wieder nach dem Drucker fragen darf (R26).
    final showsKassa =
        !(_settingsOpen && staff.isChef) && _area == AppArea.kassa;
    if (showsKassa && !_showedKassa) ref.read(printerAskProvider).forget();
    _showedKassa = showsKassa;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _onBack,
      child: Scaffold(
        backgroundColor: c.ground,
        body: Stack(
          children: [
            // Solange das Blatt zur unklaren Kartenzahlung offen ist, erreicht
            // nichts darunter Tipps, Tastatur oder Vorlesehilfe.
            ExcludeSemantics(
              excluding: blocked,
              child: ExcludeFocus(
                excluding: blocked,
                child: Column(
                  children: [
                    AppHeader(
                      area: _area,
                      settingsActive: _settingsOpen,
                      onArea: (a) {
                        if (paying) return;
                        setState(() {
                          _area = a;
                          _settingsOpen = false;
                          _closePages();
                        });
                      },
                      staffName: staff.name,
                      isChef: staff.isChef,
                      onStaff: () {
                        if (paying) return;
                        ref.read(sessionProvider.notifier).logout();
                      },
                      onSettings: () {
                        if (paying) return;
                        setState(() {
                          _settingsOpen = !_settingsOpen;
                          _closePages();
                        });
                      },
                      businessName: ref
                          .watch(catalogProvider)
                          .value
                          ?.businessName,
                      offline: !(ref.watch(internetProvider).value ?? true),
                      showStock: ref.watch(editionProvider).hasStock,
                      stockBadge: ref.watch(shoppingCountProvider),
                    ),
                    if (_settingsOpen || _area != AppArea.close)
                      ForgottenCloseBanner(
                        isChef: staff.isChef,
                        onClose: () {
                          if (paying) return;
                          setState(() {
                            _area = AppArea.close;
                            _settingsOpen = false;
                            _closePages();
                          });
                        },
                      ),
                    Expanded(
                      child: _settingsOpen && staff.isChef
                          ? _AboveBottomBar(
                              child: SettingsScreen(
                                key: const Key('area-settings'),
                                testingDevices: _testingDevices,
                                onTestingDevices: (v) =>
                                    setState(() => _testingDevices = v),
                                checkingCard: _checkingCard,
                                onCheckingCard: (v) =>
                                    setState(() => _checkingCard = v),
                                checkingConnection: _checkingConnection,
                                onCheckingConnection: (v) =>
                                    setState(() => _checkingConnection = v),
                                credentials: _credentials,
                                onCredentials: (v) =>
                                    setState(() => _credentials = v),
                                cardSetup: _cardSetup,
                                onCardSetup: (v) =>
                                    setState(() => _cardSetup = v),
                                choosingSigner: _choosingSigner,
                                onChoosingSigner: (v) =>
                                    setState(() => _choosingSigner = v),
                                cardFacts: _cardFacts,
                                onCardFacts: (v) =>
                                    setState(() => _cardFacts = v),
                              ),
                            )
                          : _areaWidget(
                              _area,
                              () => setState(() => _area = AppArea.kassa),
                              restaurant:
                                  ref
                                      .watch(settingsStreamProvider)
                                      .value
                                      ?.registerKind ==
                                  RegisterKind.restaurant,
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const Positioned.fill(child: UnclearCardOverlay()),
          ],
        ),
      ),
    );
  }
}

/// Hier wird das Bild eines Bereichs gewählt. [toKassa] wechselt zur Kassa.
/// Mit [restaurant] ist die Kassa die Übersicht "Tische" mit ihren Wegen.
Widget _areaWidget(
  AppArea area,
  VoidCallback toKassa, {
  required bool restaurant,
}) {
  switch (area) {
    // Die Kassa hält den Platz unten selbst frei, damit die Bon-Spalte bis an
    // den Rand reicht.
    case AppArea.kassa:
      return restaurant
          ? const RestaurantKassa(key: Key('area-kassa-restaurant'))
          : const _ImbissKassa();
    case AppArea.bons:
      return const _AboveBottomBar(child: BonsScreen(key: Key('area-bons')));
    case AppArea.overview:
      return const _AboveBottomBar(
        child: OverviewScreen(key: Key('area-overview')),
      );
    case AppArea.items:
      return const _AboveBottomBar(child: ItemsScreen(key: Key('area-items')));
    case AppArea.stock:
      return const _AboveBottomBar(child: StockScreen(key: Key('area-stock')));
    case AppArea.close:
      return _AboveBottomBar(
        child: CloseScreen(key: const Key('area-close'), onToKassa: toKassa),
      );
  }
}

/// Die Kassa im Imbiss: der Bon. Ist eine Bestellung offen, steht über dem
/// Bon der Hinweis mit "Öffnen"; er führt zu den offenen Bestellungen (nur
/// diese, keine neue), von dort zurück zum Bon.
class _ImbissKassa extends StatefulWidget {
  const _ImbissKassa();

  @override
  State<_ImbissKassa> createState() => _ImbissKassaState();
}

class _ImbissKassaState extends State<_ImbissKassa> {
  bool _orders = false;

  @override
  Widget build(BuildContext context) {
    if (_orders) {
      return RestaurantKassa(
        key: const Key('area-kassa-open-orders'),
        onlyOpen: true,
        onBackToKassa: () => setState(() => _orders = false),
      );
    }
    return KassaScreen(
      key: const Key('area-kassa'),
      mode: InstantMode(onOpenOrders: () => setState(() => _orders = true)),
    );
  }
}

/// Hält alles Bedienbare über der Gesten- oder Tastenleiste des Tablets.
class _AboveBottomBar extends StatelessWidget {
  const _AboveBottomBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, left: false, right: false, child: child);
}
