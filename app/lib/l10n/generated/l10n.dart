// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'l10n_ar.dart';
import 'l10n_de.dart';
import 'l10n_en.dart';
import 'l10n_hi.dart';
import 'l10n_hr.dart';
import 'l10n_sr.dart';
import 'l10n_tr.dart';
import 'l10n_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/l10n.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('hi'),
    Locale('hr'),
    Locale('sr'),
    Locale('tr'),
    Locale('zh'),
  ];

  /// Überschrift des Abschnitts in den Einstellungen.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get languageSectionTitle;

  /// Titel des Blatts mit den Sprachen am Anmeldebildschirm.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get languageSheetTitle;

  /// Semantik der Sprachtaste am Anmeldebildschirm.
  ///
  /// In de, this message translates to:
  /// **'Sprache ändern'**
  String get languageChangeLabel;

  /// Titel der PIN-Karte am Anmeldebildschirm.
  ///
  /// In de, this message translates to:
  /// **'PIN eingeben'**
  String get loginTitle;

  /// Hinweis unter dem Titel, solange nichts falsch ist.
  ///
  /// In de, this message translates to:
  /// **'Jede Person hat ihre eigene PIN'**
  String get loginHint;

  /// Die getippte PIN gehört zu niemandem.
  ///
  /// In de, this message translates to:
  /// **'Diese PIN kennt die Kassa nicht.'**
  String get loginWrongPin;

  /// Die Prüfung der PIN ist gescheitert (Fehler).
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte nochmal versuchen.'**
  String get loginFailed;

  /// Vorlesehilfe der vier Punkte der PIN.
  ///
  /// In de, this message translates to:
  /// **'{filled} von 4 Ziffern eingegeben'**
  String loginDigitsEntered(int filled);

  /// Reiter: der Verkauf (Kassa).
  ///
  /// In de, this message translates to:
  /// **'Kassa'**
  String get shellTabKassa;

  /// Reiter: die gespeicherten Bons.
  ///
  /// In de, this message translates to:
  /// **'Bons'**
  String get shellTabBons;

  /// Reiter: Übersicht mit Umsatz.
  ///
  /// In de, this message translates to:
  /// **'Übersicht'**
  String get shellTabOverview;

  /// Reiter: Artikel der Speisekarte.
  ///
  /// In de, this message translates to:
  /// **'Artikel'**
  String get shellTabItems;

  /// Reiter: Tages- und Monatsabschluss.
  ///
  /// In de, this message translates to:
  /// **'Abschluss'**
  String get shellTabClose;

  /// Pille in der Kopfleiste ohne Internet.
  ///
  /// In de, this message translates to:
  /// **'Kein Internet. Bar bonieren geht weiter.'**
  String get shellOffline;

  /// Vorlesehilfe der Taste mit dem Namen.
  ///
  /// In de, this message translates to:
  /// **'Mitarbeiter wechseln, angemeldet: {name}'**
  String shellSwitchStaff(String name);

  /// Vorlesehilfe der Taste Einstellungen.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get shellSettings;

  /// Taste im Hinweis unten.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get uiUndo;

  /// Vorlesehilfe der Komma-Taste im Zahlenfeld.
  ///
  /// In de, this message translates to:
  /// **'Komma'**
  String get uiKeypadComma;

  /// Vorlesehilfe der Punkt-Taste im Zahlenfeld.
  ///
  /// In de, this message translates to:
  /// **'Punkt'**
  String get uiKeypadDot;

  /// Vorlesehilfe der Löschtaste im Zahlenfeld.
  ///
  /// In de, this message translates to:
  /// **'Letzte Ziffer löschen'**
  String get uiKeypadDelete;

  /// Vorlesehilfe des QR-Codes am Bon.
  ///
  /// In de, this message translates to:
  /// **'QR-Code des Bons'**
  String get uiReceiptQr;

  /// Trennt Namen in einer Aufzählung (Optionen, fehlende Gruppen).
  ///
  /// In de, this message translates to:
  /// **', '**
  String get uiListSeparator;

  /// Anzahl Artikel (Bon, Artikelfläche).
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{{count} Artikel}}'**
  String kassaItemCount(int count);

  /// Vorlesehilfe einer Kategorie; items ist kassaItemCount.
  ///
  /// In de, this message translates to:
  /// **'{name}, {items}'**
  String kassaCategoryLabel(String name, String items);

  /// Kategorie mit den Lieblingsartikeln.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get kassaFavorites;

  /// Umschalter der Artikelfläche.
  ///
  /// In de, this message translates to:
  /// **'Mit Bildern'**
  String get kassaWithImages;

  /// Umschalter der Artikelfläche.
  ///
  /// In de, this message translates to:
  /// **'Kompakt'**
  String get kassaCompact;

  /// Zusatz auf der Artikeltaste bei Pfand.
  ///
  /// In de, this message translates to:
  /// **'+ Pfand'**
  String get kassaPlusDeposit;

  /// Artikel ist ausgeschaltet.
  ///
  /// In de, this message translates to:
  /// **'Nicht im Verkauf'**
  String get kassaNotForSale;

  /// Vorlesehilfe: so oft liegt er auf dem Bon.
  ///
  /// In de, this message translates to:
  /// **'{count} auf dem Bon'**
  String kassaOnReceipt(int count);

  /// Kennzeichen auf der Artikeltaste.
  ///
  /// In de, this message translates to:
  /// **'VEGAN'**
  String get kassaTagVegan;

  /// Kennzeichen auf der Artikeltaste.
  ///
  /// In de, this message translates to:
  /// **'SCHARF'**
  String get kassaTagSpicy;

  /// Vorlesehilfe der Minus-Taste einer Bonzeile.
  ///
  /// In de, this message translates to:
  /// **'Eins weniger: {name}'**
  String kassaOneLess(String name);

  /// Vorlesehilfe der Plus-Taste einer Bonzeile.
  ///
  /// In de, this message translates to:
  /// **'Eins mehr: {name}'**
  String kassaOneMore(String name);

  /// Titel der Bon-Spalte.
  ///
  /// In de, this message translates to:
  /// **'Bon'**
  String get kassaReceipt;

  /// Taste im Kopf der Bon-Spalte.
  ///
  /// In de, this message translates to:
  /// **'Bon leeren'**
  String get kassaClearCart;

  /// Hinweis nach "Bon leeren".
  ///
  /// In de, this message translates to:
  /// **'Bon geleert'**
  String get kassaCartCleared;

  /// Leerer Bon, Überschrift.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts boniert'**
  String get kassaEmptyTitle;

  /// Leerer Bon, Erklärung. Ohne Richtung, wo die Artikel stehen (in Arabisch rechts).
  ///
  /// In de, this message translates to:
  /// **'Tippe links auf einen Artikel. Jeder Tipp legt ihn einmal auf den Bon.'**
  String get kassaEmptyHint;

  /// Summenzeile des Bons.
  ///
  /// In de, this message translates to:
  /// **'Summe'**
  String get kassaTotal;

  /// Pfand in der Summe; amount wie "0,50 €".
  ///
  /// In de, this message translates to:
  /// **'davon Pfand {amount}'**
  String kassaDepositIncluded(String amount);

  /// Steuer in der Summe; amount wie "1,20 €".
  ///
  /// In de, this message translates to:
  /// **'inkl. {amount} MwSt'**
  String kassaTaxIncluded(String amount);

  /// Große Taste: bar bezahlen.
  ///
  /// In de, this message translates to:
  /// **'Bar'**
  String get kassaCash;

  /// Große Taste: mit Karte bezahlen.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get kassaCard;

  /// Zeile unter "Karte": kein Terminal.
  ///
  /// In de, this message translates to:
  /// **'nicht eingerichtet'**
  String get kassaCardNotSetUp;

  /// Zeile unter "Karte": nicht angemeldet.
  ///
  /// In de, this message translates to:
  /// **'nicht angemeldet'**
  String get kassaCardLoggedOut;

  /// Zeile unter "Karte": kein Internet.
  ///
  /// In de, this message translates to:
  /// **'kein Internet'**
  String get kassaCardNoInternet;

  /// Zeile unter "Karte": Kleinstbetrag.
  ///
  /// In de, this message translates to:
  /// **'ab {amount}'**
  String kassaCardFrom(String amount);

  /// Zusammenstellen abbrechen.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get kassaCancel;

  /// Zusammengestellten Artikel auf den Bon.
  ///
  /// In de, this message translates to:
  /// **'Auf den Bon'**
  String get kassaAddToReceipt;

  /// Taste, solange Pflichtgruppen fehlen; groups sind deren Namen.
  ///
  /// In de, this message translates to:
  /// **'Noch wählen: {groups}'**
  String kassaStillToChoose(String groups);

  /// Gruppe: genau eine Wahl.
  ///
  /// In de, this message translates to:
  /// **'eine Wahl'**
  String get kassaPickOne;

  /// Gruppe: keine oder eine Wahl.
  ///
  /// In de, this message translates to:
  /// **'höchstens eine'**
  String get kassaAtMostOne;

  /// Gruppe: Mindestzahl.
  ///
  /// In de, this message translates to:
  /// **'mindestens {min}'**
  String kassaAtLeast(int min);

  /// Gruppe: Höchstzahl.
  ///
  /// In de, this message translates to:
  /// **'bis zu {max}'**
  String kassaUpTo(int max);

  /// Gruppe: Pflichtwahl fehlt.
  ///
  /// In de, this message translates to:
  /// **'Bitte wählen'**
  String get kassaPleaseChoose;

  /// Gruppe: so viele gewählt.
  ///
  /// In de, this message translates to:
  /// **'{count} gewählt'**
  String kassaChosenCount(int count);

  /// Vorlesehilfe einer gewählten Option.
  ///
  /// In de, this message translates to:
  /// **'{name}, gewählt'**
  String kassaOptionChosen(String name);

  /// Titel der Spalte beim Barzahlen.
  ///
  /// In de, this message translates to:
  /// **'Bar bezahlen'**
  String get kassaPayCashTitle;

  /// Vorlesehilfe des Pfeils zurück.
  ///
  /// In de, this message translates to:
  /// **'Zurück zum Bon'**
  String get kassaBackToReceipt;

  /// Betrag, der zu zahlen ist.
  ///
  /// In de, this message translates to:
  /// **'Zu zahlen'**
  String get kassaAmountDue;

  /// Betrag, den der Kunde gibt.
  ///
  /// In de, this message translates to:
  /// **'Gegeben'**
  String get kassaGiven;

  /// Vorschlag: genau der Betrag.
  ///
  /// In de, this message translates to:
  /// **'Passend'**
  String get kassaExact;

  /// Taste zum Zahlenfeld.
  ///
  /// In de, this message translates to:
  /// **'Anderer Betrag'**
  String get kassaOtherAmount;

  /// Zurück zu den Vorschlägen.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge zeigen'**
  String get kassaShowSuggestions;

  /// Zu wenig gegeben: so viel fehlt.
  ///
  /// In de, this message translates to:
  /// **'Fehlt noch'**
  String get kassaStillMissing;

  /// Rückgeld beim Bezahlen.
  ///
  /// In de, this message translates to:
  /// **'Rückgeld'**
  String get kassaChange;

  /// Der Bon wurde nicht gespeichert.
  ///
  /// In de, this message translates to:
  /// **'Der Bon konnte nicht gespeichert werden. Bitte noch einmal.'**
  String get kassaSaveFailed;

  /// Verkauf abschließen, ohne Drucker.
  ///
  /// In de, this message translates to:
  /// **'Abschließen'**
  String get kassaFinish;

  /// Verkauf abschließen, mit Drucker.
  ///
  /// In de, this message translates to:
  /// **'Abschließen und Bon drucken'**
  String get kassaFinishAndPrint;

  /// Titel, solange das Terminal arbeitet.
  ///
  /// In de, this message translates to:
  /// **'Warte auf Karte'**
  String get kassaWaitingForCard;

  /// Erklärung, solange das Terminal arbeitet.
  ///
  /// In de, this message translates to:
  /// **'Der Kunde hält Karte oder Handy an das Gerät.'**
  String get kassaCardHint;

  /// Verkauf fertig: Überschrift.
  ///
  /// In de, this message translates to:
  /// **'Bezahlt'**
  String get kassaPaid;

  /// Verkauf fertig: Nummer des Bons.
  ///
  /// In de, this message translates to:
  /// **'Bon Nr. {number}'**
  String kassaReceiptNumber(int number);

  /// Verkauf fertig: kein Rückgeld.
  ///
  /// In de, this message translates to:
  /// **'Passend bezahlt'**
  String get kassaPaidExact;

  /// Verkauf fertig: Rückgeld herausgeben.
  ///
  /// In de, this message translates to:
  /// **'Rückgeld geben'**
  String get kassaGiveChange;

  /// Verkauf fertig: Rückgeld, mit Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Rückgeld aus der Lade geben'**
  String get kassaGiveChangeFromDrawer;

  /// Verkauf fertig: mit Karte bezahlt.
  ///
  /// In de, this message translates to:
  /// **'Mit Karte bezahlt'**
  String get kassaPaidByCard;

  /// Verkauf fertig: zurück zur leeren Kassa.
  ///
  /// In de, this message translates to:
  /// **'Nächster Kunde'**
  String get kassaNextCustomer;

  /// Der Bon wird gerade gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Bon wird gedruckt …'**
  String get kassaPrinting;

  /// Der Bon ist gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Bon gedruckt'**
  String get kassaPrinted;

  /// Taste nach einem Druckfehler.
  ///
  /// In de, this message translates to:
  /// **'Nochmal drucken'**
  String get kassaPrintAgain;

  /// Kartenzahlung: es läuft schon eine.
  ///
  /// In de, this message translates to:
  /// **'Es läuft schon eine Kartenzahlung.'**
  String get cardAlreadyRunning;

  /// Kartenzahlung: der Bon ist leer.
  ///
  /// In de, this message translates to:
  /// **'Der Bon ist leer.'**
  String get cardEmptyReceipt;

  /// Kartenzahlung: unter dem Kleinstbetrag.
  ///
  /// In de, this message translates to:
  /// **'Kartenzahlung geht erst ab {amount}.'**
  String cardMinimum(String amount);

  /// Kartenzahlung: ließ sich nicht starten.
  ///
  /// In de, this message translates to:
  /// **'Die Kartenzahlung konnte nicht gestartet werden.'**
  String get cardNotStarted;

  /// Kartenzahlung: nicht abgeschlossen.
  ///
  /// In de, this message translates to:
  /// **'Die Kartenzahlung wurde nicht abgeschlossen.'**
  String get cardDeclined;

  /// Kartenzahlung: abgebrochen.
  ///
  /// In de, this message translates to:
  /// **'Kartenzahlung abgebrochen.'**
  String get cardCancelled;

  /// Kartenzahlung: kein Internet.
  ///
  /// In de, this message translates to:
  /// **'Kein Internet. Kartenzahlung geht gerade nicht.'**
  String get cardNoInternet;

  /// Kartenzahlung: SumUp nicht angemeldet.
  ///
  /// In de, this message translates to:
  /// **'SumUp ist nicht angemeldet. Bitte in den Einstellungen anmelden.'**
  String get cardNotLoggedIn;

  /// Kartenzahlung: kein Kartenleser.
  ///
  /// In de, this message translates to:
  /// **'Kein Kartenleser verbunden. Bitte in den Einstellungen verbinden.'**
  String get cardNoReader;

  /// Kartenzahlung: Erlaubnis fehlt.
  ///
  /// In de, this message translates to:
  /// **'Kassa braucht die Erlaubnis für Bluetooth und Standort.'**
  String get cardPermission;

  /// Kartenzahlung: anderer Fehler.
  ///
  /// In de, this message translates to:
  /// **'Die Kartenzahlung hat nicht geklappt.'**
  String get cardFailed;

  /// Kartenzahlung: anderer Fehler; detail ist der Text des Anbieters.
  ///
  /// In de, this message translates to:
  /// **'Die Kartenzahlung hat nicht geklappt. ({detail})'**
  String cardFailedDetail(String detail);

  /// Drucker: keiner eingerichtet.
  ///
  /// In de, this message translates to:
  /// **'Kein Bondrucker eingerichtet.'**
  String get printNotSetUp;

  /// Drucker: nicht erreichbar.
  ///
  /// In de, this message translates to:
  /// **'Drucker nicht bereit. Ist er eingeschaltet und verbunden?'**
  String get printUnreachable;

  /// Drucker: Erlaubnis fehlt.
  ///
  /// In de, this message translates to:
  /// **'Kassa darf den Drucker nicht verwenden. Bitte die Erlaubnis geben.'**
  String get printNoPermission;

  /// Drucker: Papier leer.
  ///
  /// In de, this message translates to:
  /// **'Drucker nicht bereit. Das Papier ist leer.'**
  String get printPaperOut;

  /// Drucker: Deckel offen.
  ///
  /// In de, this message translates to:
  /// **'Drucker nicht bereit. Der Deckel ist offen.'**
  String get printCoverOpen;

  /// Drucker: antwortet nicht.
  ///
  /// In de, this message translates to:
  /// **'Drucker nicht bereit. Er antwortet nicht.'**
  String get printTimeout;

  /// Überschrift; since ist "13:05" oder an einem anderen Tag "16.11. 18:30".
  ///
  /// In de, this message translates to:
  /// **'Signatur ausgefallen seit {since}'**
  String outageTitle(String since);

  /// Fester Satz unter dem Grund, wenn der Grund in der Bediensprache steht.
  ///
  /// In de, this message translates to:
  /// **'Du kannst normal weiterverkaufen.'**
  String get outageSellOn;

  /// Fester Satz unter dem Grund, wenn der Grund (aus der Signatur, immer Deutsch) nicht in der Bediensprache steht.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa läuft weiter. Bitte dem Chef Bescheid geben.'**
  String get outageKeepsWorking;

  /// Statt des Grunds: A-Trust lehnt ab.
  ///
  /// In de, this message translates to:
  /// **'A-Trust hat die Zugangsdaten abgelehnt. Bitte den Chef holen.'**
  String get outageRejected;

  /// Ergebnis von "Nochmal prüfen": geht nicht.
  ///
  /// In de, this message translates to:
  /// **'Geht noch nicht.'**
  String get outageNotYet;

  /// Ergebnis von "Nochmal prüfen": geht wieder.
  ///
  /// In de, this message translates to:
  /// **'Die Signatur geht wieder.'**
  String get outageBack;

  /// Taste im Hinweis.
  ///
  /// In de, this message translates to:
  /// **'Nochmal prüfen'**
  String get outageRetry;

  /// Taste im Hinweis für den Chef.
  ///
  /// In de, this message translates to:
  /// **'PIN neu eingeben'**
  String get outageRepin;

  /// Blatt zur unklaren Kartenzahlung: Frage.
  ///
  /// In de, this message translates to:
  /// **'War diese Kartenzahlung erfolgreich?'**
  String get unclearTitle;

  /// Wann und von wem; time wie "14:32".
  ///
  /// In de, this message translates to:
  /// **'Gestartet um {time} von {name}'**
  String unclearStarted(String time, String name);

  /// Weitere Zeilen des Bons, die nicht dastehen.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{und {count} weitere}}'**
  String unclearMore(int count);

  /// Hinweis; "Verkäufe" ist der Menüpunkt der SumUp-App in ihrer Sprache.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa hat von SumUp keine Antwort bekommen. Schau in der SumUp-App unter Verkäufe nach, ob {amount} um {time} angekommen ist.'**
  String unclearNoAnswer(String amount, String time);

  /// Der Bon lässt sich nicht mehr bauen.
  ///
  /// In de, this message translates to:
  /// **'Der Bon lässt sich nicht mehr zusammenstellen, weil sich die Speisekarte geändert hat. Wähle Nein. Ist das Geld bei SumUp angekommen, buche es in der SumUp-App zurück und kassiere neu.'**
  String get unclearUnreadable;

  /// Entscheiden ist gescheitert.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte noch einmal.'**
  String get unclearFailed;

  /// Taste: das Geld ist angekommen.
  ///
  /// In de, this message translates to:
  /// **'Ja, ist angekommen'**
  String get unclearYes;

  /// Taste: das Geld ist nicht angekommen.
  ///
  /// In de, this message translates to:
  /// **'Nein, nicht angekommen'**
  String get unclearNo;

  /// Folge von "Ja", mit Drucker.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa schreibt den Bon als Kartenzahlung und druckt ihn.'**
  String get unclearEffectPaidPrint;

  /// Folge von "Ja", ohne Drucker.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa schreibt den Bon als Kartenzahlung.'**
  String get unclearEffectPaid;

  /// Folge von "Nein": Artikel zurück.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa verwirft die Zahlung und legt die Artikel wieder auf den Bon.'**
  String get unclearEffectRestore;

  /// Folge von "Nein": Bon bleibt.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa verwirft die Zahlung. Der Bon auf der Kassa bleibt, wie er ist.'**
  String get unclearEffectDiscard;

  /// Taste: Entscheidung bestätigen.
  ///
  /// In de, this message translates to:
  /// **'Bestätigen'**
  String get unclearConfirm;

  /// Taste: zurück zur Frage.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get unclearBack;

  /// Name des 1. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'Jänner'**
  String get dateMonthJanuary;

  /// Name des 2. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'Februar'**
  String get dateMonthFebruary;

  /// Name des 3. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'März'**
  String get dateMonthMarch;

  /// Name des 4. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'April'**
  String get dateMonthApril;

  /// Name des 5. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'Mai'**
  String get dateMonthMay;

  /// Name des 6. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'Juni'**
  String get dateMonthJune;

  /// Name des 7. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'Juli'**
  String get dateMonthJuly;

  /// Name des 8. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'August'**
  String get dateMonthAugust;

  /// Name des 9. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'September'**
  String get dateMonthSeptember;

  /// Name des 10. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'Oktober'**
  String get dateMonthOctober;

  /// Name des 11. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'November'**
  String get dateMonthNovember;

  /// Name des 12. Monats am Bildschirm (Österreich: Jänner).
  ///
  /// In de, this message translates to:
  /// **'Dezember'**
  String get dateMonthDecember;

  /// Name des 1. Wochentags (Montag zuerst).
  ///
  /// In de, this message translates to:
  /// **'Montag'**
  String get dateWeekdayMonday;

  /// Name des 2. Wochentags (Montag zuerst).
  ///
  /// In de, this message translates to:
  /// **'Dienstag'**
  String get dateWeekdayTuesday;

  /// Name des 3. Wochentags (Montag zuerst).
  ///
  /// In de, this message translates to:
  /// **'Mittwoch'**
  String get dateWeekdayWednesday;

  /// Name des 4. Wochentags (Montag zuerst).
  ///
  /// In de, this message translates to:
  /// **'Donnerstag'**
  String get dateWeekdayThursday;

  /// Name des 5. Wochentags (Montag zuerst).
  ///
  /// In de, this message translates to:
  /// **'Freitag'**
  String get dateWeekdayFriday;

  /// Name des 6. Wochentags (Montag zuerst).
  ///
  /// In de, this message translates to:
  /// **'Samstag'**
  String get dateWeekdaySaturday;

  /// Name des 7. Wochentags (Montag zuerst).
  ///
  /// In de, this message translates to:
  /// **'Sonntag'**
  String get dateWeekdaySunday;

  /// Kurzform des 1. Wochentags (Montag zuerst), z. B. in der Tagesliste.
  ///
  /// In de, this message translates to:
  /// **'Mo.'**
  String get dateWeekdayShortMonday;

  /// Kurzform des 2. Wochentags (Montag zuerst), z. B. in der Tagesliste.
  ///
  /// In de, this message translates to:
  /// **'Di.'**
  String get dateWeekdayShortTuesday;

  /// Kurzform des 3. Wochentags (Montag zuerst), z. B. in der Tagesliste.
  ///
  /// In de, this message translates to:
  /// **'Mi.'**
  String get dateWeekdayShortWednesday;

  /// Kurzform des 4. Wochentags (Montag zuerst), z. B. in der Tagesliste.
  ///
  /// In de, this message translates to:
  /// **'Do.'**
  String get dateWeekdayShortThursday;

  /// Kurzform des 5. Wochentags (Montag zuerst), z. B. in der Tagesliste.
  ///
  /// In de, this message translates to:
  /// **'Fr.'**
  String get dateWeekdayShortFriday;

  /// Kurzform des 6. Wochentags (Montag zuerst), z. B. in der Tagesliste.
  ///
  /// In de, this message translates to:
  /// **'Sa.'**
  String get dateWeekdayShortSaturday;

  /// Kurzform des 7. Wochentags (Montag zuerst), z. B. in der Tagesliste.
  ///
  /// In de, this message translates to:
  /// **'So.'**
  String get dateWeekdayShortSunday;

  /// Datum mit Wochentag und Monatsnamen, z. B. "Dienstag, 17. November". Tag als Ziffern.
  ///
  /// In de, this message translates to:
  /// **'{weekday}, {day}. {month}'**
  String dateWeekdayDayMonth(String weekday, int day, String month);

  /// Überschrift des Bereichs Bons.
  ///
  /// In de, this message translates to:
  /// **'Bons'**
  String get bonsTitle;

  /// Untertitel: der Tag der Liste ist heute; day ist bonsDayLabel.
  ///
  /// In de, this message translates to:
  /// **'Heute, {day}'**
  String bonsToday(String day);

  /// Tag der Liste im Untertitel, z. B. "Dienstag 17. November".
  ///
  /// In de, this message translates to:
  /// **'{weekday} {day}. {month}'**
  String bonsDayLabel(String weekday, int day, String month);

  /// Bons: Blatt zum Wählen des Tages der Liste.
  ///
  /// In de, this message translates to:
  /// **'Tag wählen'**
  String get bonsChooseDay;

  /// Leere Liste eines früheren Tages.
  ///
  /// In de, this message translates to:
  /// **'An diesem Tag gibt es keine Bons.'**
  String get bonsNoneThatDay;

  /// Leere Liste: heute noch kein Bon.
  ///
  /// In de, this message translates to:
  /// **'Heute gibt es noch keine Bons.'**
  String get bonsNoneToday;

  /// Leere Liste: kein Bon passt zum Filter.
  ///
  /// In de, this message translates to:
  /// **'Keine Bons mit diesem Filter.'**
  String get bonsNoneForFilter;

  /// Filter: alle Bons.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get bonsFilterAll;

  /// Filter, Pille und Zahlung: bar.
  ///
  /// In de, this message translates to:
  /// **'Bar'**
  String get bonsCash;

  /// Filter, Pille und Zahlung: Karte.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get bonsCard;

  /// Pille und Zahlung: Bon, der teils bar und teils mit Karte bezahlt wurde.
  ///
  /// In de, this message translates to:
  /// **'Bar + Karte'**
  String get bonsCashAndCard;

  /// Filter und Pille: stornierter Bon.
  ///
  /// In de, this message translates to:
  /// **'Storniert'**
  String get bonsVoided;

  /// Pille eines Storno-Bons.
  ///
  /// In de, this message translates to:
  /// **'Storno'**
  String get bonsVoidReceipt;

  /// Art des Sonderbelegs (RKSV).
  ///
  /// In de, this message translates to:
  /// **'Startbeleg'**
  String get bonsKindStart;

  /// Art des Sonderbelegs (RKSV).
  ///
  /// In de, this message translates to:
  /// **'Monatsbeleg'**
  String get bonsKindMonth;

  /// Art des Sonderbelegs (RKSV).
  ///
  /// In de, this message translates to:
  /// **'Jahresbeleg'**
  String get bonsKindYear;

  /// Art des Sonderbelegs (RKSV).
  ///
  /// In de, this message translates to:
  /// **'Nullbeleg'**
  String get bonsKindZero;

  /// Art des Sonderbelegs (RKSV).
  ///
  /// In de, this message translates to:
  /// **'Sammelbeleg'**
  String get bonsKindCollective;

  /// Art des Sonderbelegs (RKSV).
  ///
  /// In de, this message translates to:
  /// **'Schlussbeleg'**
  String get bonsKindClosing;

  /// Nummer in der Liste.
  ///
  /// In de, this message translates to:
  /// **'Nr. {number}'**
  String bonsNumberShort(int number);

  /// Taste: Bon noch einmal drucken.
  ///
  /// In de, this message translates to:
  /// **'Drucken'**
  String get bonsPrint;

  /// Taste: Bon stornieren.
  ///
  /// In de, this message translates to:
  /// **'Stornieren'**
  String get bonsVoid;

  /// Spalte rechts, solange kein Bon gewählt ist.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf einen Bon, um ihn anzusehen.'**
  String get bonsNothingSelected;

  /// Uhrzeit im Kopf des Bons; time ist "11:05".
  ///
  /// In de, this message translates to:
  /// **'{time} Uhr'**
  String bonsTime(String time);

  /// Zeile Pfand im Bon.
  ///
  /// In de, this message translates to:
  /// **'Pfand'**
  String get bonsDeposit;

  /// Steuerzeile im Bon.
  ///
  /// In de, this message translates to:
  /// **'{percent} % MwSt'**
  String bonsTaxRate(int percent);

  /// Zeile Zahlungsart im Bon.
  ///
  /// In de, this message translates to:
  /// **'Zahlung'**
  String get bonsPayment;

  /// Storno-Bon: zu welchem Bon; number ist die Nummer oder "?".
  ///
  /// In de, this message translates to:
  /// **'Storno zu Bon Nr. {number}'**
  String bonsVoidOf(String number);

  /// Wer den Storno-Bon gemacht hat.
  ///
  /// In de, this message translates to:
  /// **'Storniert von {name}'**
  String bonsVoidedBy(String name);

  /// Wer den Sonderbeleg erstellt hat.
  ///
  /// In de, this message translates to:
  /// **'Erstellt von {name}'**
  String bonsCreatedBy(String name);

  /// Wer den Verkauf boniert hat.
  ///
  /// In de, this message translates to:
  /// **'Boniert von {name}'**
  String bonsRungUpBy(String name);

  /// Stornierter Bon, ohne bekannten Storno-Bon.
  ///
  /// In de, this message translates to:
  /// **'Storniert. Dieser Bon zählt nicht zum Umsatz.'**
  String get bonsVoidedNotCounted;

  /// Stornierter Bon mit der Person des Stornos.
  ///
  /// In de, this message translates to:
  /// **'Storniert von {name}. Dieser Bon zählt nicht zum Umsatz.'**
  String bonsVoidedByNotCounted(String name);

  /// Kassen-ID der Signatur unter dem QR-Code.
  ///
  /// In de, this message translates to:
  /// **'Kassen-ID {id}'**
  String bonsCashBoxId(String id);

  /// Kennzeichen Testbon (Probe der Signatur).
  ///
  /// In de, this message translates to:
  /// **'Testbon'**
  String get bonsTestReceipt;

  /// Die Signatur war beim Bon ausgefallen.
  ///
  /// In de, this message translates to:
  /// **'Sicherheitseinrichtung ausgefallen'**
  String get bonsDeviceFailed;

  /// Sammelbeleg in Bons: Überschrift zu den Bons des Ausfalls, die er erfasst.
  ///
  /// In de, this message translates to:
  /// **'Ausfall der Sicherheitseinrichtung'**
  String get bonsOutageTitle;

  /// Sammelbeleg: erster Bon des Ausfalls; time ist "10.12.2026 12:03".
  ///
  /// In de, this message translates to:
  /// **'Beginn: Bon Nr. {number}, {time}'**
  String bonsOutageStart(String number, String time);

  /// Sammelbeleg: letzter Bon des Ausfalls; time ist "10.12.2026 12:05".
  ///
  /// In de, this message translates to:
  /// **'Ende: Bon Nr. {number}, {time}'**
  String bonsOutageEnd(String number, String time);

  /// Sammelbeleg: so viele Bons tragen den Ausfall-Vermerk.
  ///
  /// In de, this message translates to:
  /// **'Bons ohne Signatur: {count}'**
  String bonsOutageCount(String count);

  /// Testbon mit Probe-Signatur.
  ///
  /// In de, this message translates to:
  /// **'Testbon mit Probe-Signatur.'**
  String get bonsProbeSignature;

  /// Hinweis unter dem QR-Code.
  ///
  /// In de, this message translates to:
  /// **'Der QR-Code steht auch am gedruckten Bon.'**
  String get bonsQrOnPaper;

  /// Storno nicht gespeichert.
  ///
  /// In de, this message translates to:
  /// **'Der Storno konnte nicht gespeichert werden. Bitte noch einmal.'**
  String get bonsVoidFailed;

  /// Bon nicht in der Kette der Probe-Signatur.
  ///
  /// In de, this message translates to:
  /// **'Dieser Bon ist älter als die Probe-Signatur und kann nicht storniert werden.'**
  String get bonsVoidOlderThanProbe;

  /// Bon aus der Testzeit, Kassa in Betrieb.
  ///
  /// In de, this message translates to:
  /// **'Dieser Bon stammt aus der Testzeit und kann nicht storniert werden.'**
  String get bonsVoidFromTestTime;

  /// Rückfrage vor dem Storno.
  ///
  /// In de, this message translates to:
  /// **'Bon Nr. {number} wirklich stornieren?'**
  String bonsVoidQuestion(int number);

  /// Rückfrage, Barzahlung: Geld zurückgeben.
  ///
  /// In de, this message translates to:
  /// **'Du gibst {amount} bar zurück.'**
  String bonsVoidCashBack(String amount);

  /// Rückfrage, Kartenzahlung: in SumUp rückbuchen.
  ///
  /// In de, this message translates to:
  /// **'Das Geld geht nicht von selbst zurück. Bitte die Zahlung in der SumUp-App rückbuchen.'**
  String get bonsVoidCardHint;

  /// Taste: Storno einer Kartenzahlung bestätigen.
  ///
  /// In de, this message translates to:
  /// **'Stornieren, Rückbuchung mache ich in SumUp'**
  String get bonsVoidConfirmCard;

  /// Taste: Storno bestätigen.
  ///
  /// In de, this message translates to:
  /// **'Ja, stornieren'**
  String get bonsVoidConfirm;

  /// Überschrift des Bereichs Artikel.
  ///
  /// In de, this message translates to:
  /// **'Artikel'**
  String get itemsTitle;

  /// Zweite Zeile: Artikel mit Auswahl-Vorlage.
  ///
  /// In de, this message translates to:
  /// **'Mit Auswahl'**
  String get itemsWithChoice;

  /// Zweite Zeile: Artikel mit Pfand.
  ///
  /// In de, this message translates to:
  /// **'plus {amount} Pfand'**
  String itemsPlusDeposit(String amount);

  /// Kopf der Liste: Spalte Artikel.
  ///
  /// In de, this message translates to:
  /// **'Artikel'**
  String get itemsColumnItem;

  /// Kopf der Liste und Detail: Preis.
  ///
  /// In de, this message translates to:
  /// **'Preis'**
  String get itemsPrice;

  /// Kopf der Liste: Spalte Favorit.
  ///
  /// In de, this message translates to:
  /// **'Favorit'**
  String get itemsFavorite;

  /// Kopf der Liste: Spalte Im Verkauf.
  ///
  /// In de, this message translates to:
  /// **'Im Verkauf'**
  String get itemsInSale;

  /// Vorlesehilfe des Sterns, Artikel ist Favorit.
  ///
  /// In de, this message translates to:
  /// **'{name} aus den Favoriten nehmen'**
  String itemsFavoriteRemove(String name);

  /// Vorlesehilfe des Sterns, Artikel ist kein Favorit.
  ///
  /// In de, this message translates to:
  /// **'{name} zu den Favoriten'**
  String itemsFavoriteAdd(String name);

  /// Vorlesehilfe des Schalters Im Verkauf.
  ///
  /// In de, this message translates to:
  /// **'{name} im Verkauf'**
  String itemsInSaleLabel(String name);

  /// Taste: Preis ändern.
  ///
  /// In de, this message translates to:
  /// **'Preis ändern'**
  String get itemsChangePrice;

  /// Schalter Pfand mit dem Betrag.
  ///
  /// In de, this message translates to:
  /// **'Pfand {amount}'**
  String itemsDepositToggle(String amount);

  /// Schalter Vegan.
  ///
  /// In de, this message translates to:
  /// **'Vegan'**
  String get itemsVegan;

  /// Schalter Scharf.
  ///
  /// In de, this message translates to:
  /// **'Scharf'**
  String get itemsSpicy;

  /// Zeile Steuersatz.
  ///
  /// In de, this message translates to:
  /// **'Steuersatz'**
  String get itemsTaxRate;

  /// Überschrift: Auswahl, die beim Bonieren kommt.
  ///
  /// In de, this message translates to:
  /// **'Auswahl beim Bonieren'**
  String get itemsChoiceWhenRinging;

  /// Die Gruppen der Auswahl, mit Satzende; groups ist eine Aufzählung.
  ///
  /// In de, this message translates to:
  /// **'{groups}.'**
  String itemsChoiceGroups(String groups);

  /// Eine Änderung wurde nicht gespeichert (auch in den Einstellungen).
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte nochmal versuchen.'**
  String get itemsWriteFailed;

  /// Preiseingabe: Zeile über dem Feld.
  ///
  /// In de, this message translates to:
  /// **'Neuer Preis, bisher {amount}'**
  String itemsNewPrice(String amount);

  /// Taste: neuen Preis übernehmen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get itemsApply;

  /// Taste unter der Liste und Überschrift beim Anlegen (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Neuer Artikel'**
  String get itemsNewItem;

  /// Taste "+ Kategorie" unter den Kategorien links (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get itemsNewCategory;

  /// Taste unter der Liste: öffnet das Blatt der Kategorie (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Kategorie bearbeiten'**
  String get itemsEditCategory;

  /// Beschriftung des Namensfelds (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get itemsName;

  /// Speichern von Name oder Kategorie (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get itemsSave;

  /// Anlegen eines Artikels oder einer Kategorie (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get itemsCreate;

  /// Vom Namen zum Preis beim neuen Artikel (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get itemsNext;

  /// Überschrift und Vorlesehilfe "Name ändern" (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Name ändern'**
  String get itemsChangeName;

  /// Zeile in der Detailspalte, öffnet die Auswahl der Kategorie (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get itemsCategory;

  /// Taste unten in der Detailspalte (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Artikel entfernen'**
  String get itemsRemove;

  /// Hinweis mit Rückgängig nach dem Entfernen (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'{name} entfernt'**
  String itemsRemoved(String name);

  /// Aufklappbare Zeile am Ende der Liste (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Entfernter Artikel (1)} other{Entfernte Artikel ({count})}}'**
  String itemsRemovedList(int count);

  /// Taste in der Liste der entfernten Artikel (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Zurückholen'**
  String get itemsRestore;

  /// Überschrift der Auswahl der Kategorie (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'In welche Kategorie?'**
  String get itemsMoveTitle;

  /// Überschrift des Blatts beim Anlegen (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Neue Kategorie'**
  String get categorySheetNewTitle;

  /// Überschrift des Blatts beim Bearbeiten (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Kategorie bearbeiten'**
  String get categorySheetEditTitle;

  /// Wohin der Zettel der Kategorie geht: Küche, Station oder Kein Zettel (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Bon geht an'**
  String get categoryTicketTo;

  /// Hinweis unter "Bon geht an" (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Gilt für diese Kassa. Ändern geht auch in den Einstellungen unter Küche.'**
  String get categoryTicketToHint;

  /// Taste im Blatt der Kategorie (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'Kategorie entfernen'**
  String get categoryRemove;

  /// Warum die Kategorie nicht entfernt werden kann (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Darin steht noch 1 Artikel. Entfernen geht erst, wenn die Kategorie leer ist.} other{Darin stehen noch {count} Artikel. Entfernen geht erst, wenn die Kategorie leer ist.}}'**
  String categoryRemoveBlocked(int count);

  /// Hinweis mit Rückgängig nach dem Entfernen (1.22.0).
  ///
  /// In de, this message translates to:
  /// **'{name} entfernt'**
  String categoryRemoved(String name);

  /// Überschrift des Bereichs Übersicht.
  ///
  /// In de, this message translates to:
  /// **'Übersicht'**
  String get overviewTitle;

  /// Umschalter Zeitraum: heute.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get overviewRangeToday;

  /// Umschalter Zeitraum: 7 Tage.
  ///
  /// In de, this message translates to:
  /// **'7 Tage'**
  String get overviewRange7;

  /// Umschalter Zeitraum: 30 Tage.
  ///
  /// In de, this message translates to:
  /// **'30 Tage'**
  String get overviewRange30;

  /// Untertitel beim Zeitraum 7 Tage.
  ///
  /// In de, this message translates to:
  /// **'Letzte 7 Tage'**
  String get overviewLast7;

  /// Untertitel beim Zeitraum 30 Tage.
  ///
  /// In de, this message translates to:
  /// **'Letzte 30 Tage'**
  String get overviewLast30;

  /// Gewählter Balken am Tag: eine Stunde.
  ///
  /// In de, this message translates to:
  /// **'{from} bis {to} Uhr'**
  String overviewHourRange(int from, int to);

  /// Vergleich mit dem gleichen Wochentag der Vorwoche: gleich.
  ///
  /// In de, this message translates to:
  /// **'Gleich wie letzten {weekday}'**
  String overviewSameAsWeekday(String weekday);

  /// Vergleich mit dem gleichen Wochentag der Vorwoche: mehr.
  ///
  /// In de, this message translates to:
  /// **'{percent} % mehr als letzten {weekday}'**
  String overviewMoreThanWeekday(int percent, String weekday);

  /// Vergleich mit dem gleichen Wochentag der Vorwoche: weniger.
  ///
  /// In de, this message translates to:
  /// **'{percent} % weniger als letzten {weekday}'**
  String overviewLessThanWeekday(int percent, String weekday);

  /// Vergleich mit den Tagen davor: gleich.
  ///
  /// In de, this message translates to:
  /// **'Gleich wie in den {days} Tagen davor'**
  String overviewSameAsDaysBefore(int days);

  /// Vergleich mit den Tagen davor: mehr.
  ///
  /// In de, this message translates to:
  /// **'{percent} % mehr als in den {days} Tagen davor'**
  String overviewMoreThanDaysBefore(int percent, int days);

  /// Vergleich mit den Tagen davor: weniger.
  ///
  /// In de, this message translates to:
  /// **'{percent} % weniger als in den {days} Tagen davor'**
  String overviewLessThanDaysBefore(int percent, int days);

  /// Beschriftung Umsatz.
  ///
  /// In de, this message translates to:
  /// **'Umsatz'**
  String get overviewRevenue;

  /// Kennzahl: Anzahl Bons.
  ///
  /// In de, this message translates to:
  /// **'Bons'**
  String get overviewReceipts;

  /// Kennzahl: Umsatz pro Bon.
  ///
  /// In de, this message translates to:
  /// **'Pro Bon'**
  String get overviewPerReceipt;

  /// Kennzahl: Anzahl Stornos.
  ///
  /// In de, this message translates to:
  /// **'Stornos'**
  String get overviewVoids;

  /// Überschrift des Diagramms am Tag.
  ///
  /// In de, this message translates to:
  /// **'Umsatz pro Stunde'**
  String get overviewPerHour;

  /// Überschrift des Diagramms über Tage.
  ///
  /// In de, this message translates to:
  /// **'Umsatz pro Tag'**
  String get overviewPerDay;

  /// Diagramm ohne Bons.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bons in diesem Zeitraum.'**
  String get overviewNoneInRange;

  /// Vorlesehilfe eines Balkens: Zeit und Betrag.
  ///
  /// In de, this message translates to:
  /// **'{label}, {amount}'**
  String overviewBarLabel(String label, String amount);

  /// Die Zahlen konnten nicht geladen werden.
  ///
  /// In de, this message translates to:
  /// **'Die Zahlen konnten nicht geladen werden.'**
  String get overviewLoadFailed;

  /// Taste nach einem Ladefehler.
  ///
  /// In de, this message translates to:
  /// **'Nochmal versuchen'**
  String get overviewRetry;

  /// Karte Zahlungsarten.
  ///
  /// In de, this message translates to:
  /// **'Zahlungsarten'**
  String get overviewPayments;

  /// Karte ohne Bons.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bons.'**
  String get overviewNoReceipts;

  /// Karte Meistverkauft.
  ///
  /// In de, this message translates to:
  /// **'Meistverkauft'**
  String get overviewTopItems;

  /// Umsatz nach Kategorie.
  ///
  /// In de, this message translates to:
  /// **'Nach Kategorie'**
  String get overviewByCategory;

  /// Uhrzeit im Abschluss; time ist "14:32".
  ///
  /// In de, this message translates to:
  /// **'{time} Uhr'**
  String closeClockTime(String time);

  /// Anzahl Bons; formatted ist die Zahl mit Tausenderpunkt.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Bon} other{{formatted} Bons}}'**
  String closeBonCount(int count, String formatted);

  /// Grund einer Bargeld-Bewegung: Bank.
  ///
  /// In de, this message translates to:
  /// **'Bank'**
  String get closeReasonBank;

  /// Grund einer Bargeld-Bewegung: Einkauf.
  ///
  /// In de, this message translates to:
  /// **'Einkauf'**
  String get closeReasonPurchase;

  /// Grund einer Bargeld-Bewegung: Wechselgeld.
  ///
  /// In de, this message translates to:
  /// **'Wechselgeld'**
  String get closeReasonChange;

  /// Grund einer Bargeld-Bewegung: Sonstiges.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get closeReasonOther;

  /// Titel und Taste: Bargeld einlegen.
  ///
  /// In de, this message translates to:
  /// **'Bargeld einlegen'**
  String get closeCashIn;

  /// Titel und Taste: Bargeld entnehmen.
  ///
  /// In de, this message translates to:
  /// **'Bargeld entnehmen'**
  String get closeCashOut;

  /// Vorlesehilfe der Taste X.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get closeCloseSheet;

  /// Feld Betrag.
  ///
  /// In de, this message translates to:
  /// **'Betrag'**
  String get closeAmount;

  /// Feld Grund.
  ///
  /// In de, this message translates to:
  /// **'Grund'**
  String get closeReason;

  /// Taste: Einlage speichern.
  ///
  /// In de, this message translates to:
  /// **'Einlage speichern'**
  String get closeSaveCashIn;

  /// Taste: Entnahme speichern.
  ///
  /// In de, this message translates to:
  /// **'Entnahme speichern'**
  String get closeSaveCashOut;

  /// Titel: Wechselgeld am Morgen.
  ///
  /// In de, this message translates to:
  /// **'Wechselgeld'**
  String get closeFloatTitle;

  /// Frage nach dem Wechselgeld, mit Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Wie viel Wechselgeld war am Morgen in der Lade?'**
  String get closeFloatQuestionDrawer;

  /// Frage nach dem Wechselgeld, ohne Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Wie viel Wechselgeld war am Morgen da?'**
  String get closeFloatQuestion;

  /// Taste: Wechselgeld speichern.
  ///
  /// In de, this message translates to:
  /// **'Wechselgeld speichern'**
  String get closeSaveFloat;

  /// Noch kein Betrag getippt.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts eingetippt'**
  String get closeNothingTyped;

  /// Gezählt stimmt mit dem Soll.
  ///
  /// In de, this message translates to:
  /// **'Stimmt genau'**
  String get closeExact;

  /// Es fehlt Geld (Betrag daneben).
  ///
  /// In de, this message translates to:
  /// **'Es fehlen'**
  String get closeMissing;

  /// Zu viel Geld in der Lade (Betrag daneben).
  ///
  /// In de, this message translates to:
  /// **'Zu viel in der Lade'**
  String get closeTooMuchDrawer;

  /// Zu viel Bargeld (Betrag daneben).
  ///
  /// In de, this message translates to:
  /// **'Zu viel Bargeld'**
  String get closeTooMuchCash;

  /// Titel: Geldlade zählen.
  ///
  /// In de, this message translates to:
  /// **'Geldlade zählen'**
  String get closeCountDrawer;

  /// Titel: Bargeld zählen (ohne Geldlade).
  ///
  /// In de, this message translates to:
  /// **'Bargeld zählen'**
  String get closeCountCash;

  /// Schritt im Abschluss.
  ///
  /// In de, this message translates to:
  /// **'Schritt {step} von {total}'**
  String closeStep(int step, int total);

  /// Soll in der Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Soll in der Lade'**
  String get closeExpectedDrawer;

  /// Soll in bar (ohne Geldlade).
  ///
  /// In de, this message translates to:
  /// **'Soll in bar'**
  String get closeExpectedCash;

  /// Gezählter Betrag.
  ///
  /// In de, this message translates to:
  /// **'Gezählt'**
  String get closeCounted;

  /// Taste: weiter zu Schritt 2.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get closeNext;

  /// Titel Schritt 2, mit Geldlade.
  ///
  /// In de, this message translates to:
  /// **'In der Lade lassen'**
  String get closeLeaveInDrawer;

  /// Titel Schritt 2, ohne Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Wechselgeld für morgen'**
  String get closeFloatForTomorrow;

  /// Unterschied von Gezählt zum Soll.
  ///
  /// In de, this message translates to:
  /// **'Unterschied zum Soll'**
  String get closeDifferenceToExpected;

  /// Frage, wie viel in der Lade bleibt.
  ///
  /// In de, this message translates to:
  /// **'Wie viel bleibt als Wechselgeld in der Lade?'**
  String get closeLeaveQuestionDrawer;

  /// Frage, wie viel als Wechselgeld bleibt (ohne Geldlade).
  ///
  /// In de, this message translates to:
  /// **'Wie viel bleibt als Wechselgeld?'**
  String get closeLeaveQuestion;

  /// Mehr getippt als gezählt.
  ///
  /// In de, this message translates to:
  /// **'Mehr als gezählt kann nicht in der Lade bleiben.'**
  String get closeMoreThanCounted;

  /// Was herausgenommen wird (Betrag daneben).
  ///
  /// In de, this message translates to:
  /// **'Du nimmst heraus'**
  String get closeYouTakeOut;

  /// Taste: zurück zu Schritt 1.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get closeBack;

  /// Taste: Tag abschließen.
  ///
  /// In de, this message translates to:
  /// **'Tag abschließen'**
  String get closeCloseDay;

  /// Titel nach dem Abschluss.
  ///
  /// In de, this message translates to:
  /// **'Tag abgeschlossen'**
  String get closeDayClosed;

  /// Bestätigung direkt nach dem Abschluss.
  ///
  /// In de, this message translates to:
  /// **'Der Tag ist abgeschlossen.'**
  String get closeDayIsClosed;

  /// Es gibt keinen offenen Tag.
  ///
  /// In de, this message translates to:
  /// **'Es gibt keinen offenen Tag.'**
  String get closeNoOpenDay;

  /// Hinweis ohne offenen Tag.
  ///
  /// In de, this message translates to:
  /// **'Der nächste Tag beginnt mit dem ersten Bon.'**
  String get closeNextDayStarts;

  /// Was beim Abschluss entnommen wurde.
  ///
  /// In de, this message translates to:
  /// **'Entnommen: {amount}'**
  String closeTakenOut(String amount);

  /// Wechselgeld für morgen, mit Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Morgen liegen {amount} Wechselgeld in der Lade.'**
  String closeTomorrowDrawer(String amount);

  /// Wechselgeld für morgen, ohne Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Morgen sind {amount} Wechselgeld da.'**
  String closeTomorrow(String amount);

  /// Wer wann abgeschlossen hat; time ist closeClockTime.
  ///
  /// In de, this message translates to:
  /// **'Abgeschlossen von {name} um {time}'**
  String closeClosedBy(String name, String time);

  /// Taste: Tagesbericht drucken.
  ///
  /// In de, this message translates to:
  /// **'Bericht drucken'**
  String get closePrintReport;

  /// Taste: zurück zur Kassa.
  ///
  /// In de, this message translates to:
  /// **'Zur Kassa'**
  String get closeToKassa;

  /// Tagesbericht gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Bericht gedruckt.'**
  String get closeReportPrinted;

  /// Überschrift des Tagesabschlusses.
  ///
  /// In de, this message translates to:
  /// **'Tagesabschluss'**
  String get closeTitle;

  /// Umschalter: Tag.
  ///
  /// In de, this message translates to:
  /// **'Tag'**
  String get closeDay;

  /// Umschalter: Monat.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get closeMonth;

  /// Umschalter und Spalte: frühere abgeschlossene Tage.
  ///
  /// In de, this message translates to:
  /// **'Frühere Tage'**
  String get closePastDays;

  /// Frühere Tage: noch kein Tag abgeschlossen.
  ///
  /// In de, this message translates to:
  /// **'Es gibt noch keinen abgeschlossenen Tag.'**
  String get closePastDaysNone;

  /// Frühere Tage: weitere, ältere Tage laden.
  ///
  /// In de, this message translates to:
  /// **'Ältere Tage zeigen'**
  String get closePastDaysMore;

  /// Pille: Tag abgeschlossen.
  ///
  /// In de, this message translates to:
  /// **'Abgeschlossen'**
  String get closeClosedPill;

  /// Der Bereich konnte nicht geladen werden.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte den Bereich nochmal öffnen.'**
  String get closeLoadFailed;

  /// Karte Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Geldlade'**
  String get closeDrawer;

  /// Karte Bargeld (ohne Geldlade).
  ///
  /// In de, this message translates to:
  /// **'Bargeld'**
  String get closeCash;

  /// Zeile Wechselgeld am Morgen.
  ///
  /// In de, this message translates to:
  /// **'Wechselgeld am Morgen'**
  String get closeFloatMorning;

  /// Betrag noch nicht bekannt.
  ///
  /// In de, this message translates to:
  /// **'Noch offen'**
  String get closeStillOpen;

  /// Zeile Bar-Einnahmen.
  ///
  /// In de, this message translates to:
  /// **'Bar-Einnahmen'**
  String get closeCashTakings;

  /// Zeile Einlage mit Grund.
  ///
  /// In de, this message translates to:
  /// **'Eingelegt: {reason}'**
  String closeDeposited(String reason);

  /// Zeile Entnahme mit Grund.
  ///
  /// In de, this message translates to:
  /// **'Entnommen: {reason}'**
  String closeWithdrawn(String reason);

  /// Zeile Unterschied.
  ///
  /// In de, this message translates to:
  /// **'Unterschied'**
  String get closeDifference;

  /// Abschnitt Einnahmen.
  ///
  /// In de, this message translates to:
  /// **'Einnahmen'**
  String get closeIncome;

  /// Zeile Gesamt.
  ///
  /// In de, this message translates to:
  /// **'Gesamt'**
  String get closeTotal;

  /// Abschnitt Steuer.
  ///
  /// In de, this message translates to:
  /// **'Steuer'**
  String get closeTax;

  /// Spaltenkopf Umsatz in der Steuer.
  ///
  /// In de, this message translates to:
  /// **'Umsatz'**
  String get closeRevenue;

  /// Spaltenkopf davon MwSt.
  ///
  /// In de, this message translates to:
  /// **'davon MwSt'**
  String get closeOfWhichVat;

  /// Zeile eines Steuersatzes.
  ///
  /// In de, this message translates to:
  /// **'MwSt {percent} %'**
  String closeVatRate(int percent);

  /// Zeile Pfand in der Steuer.
  ///
  /// In de, this message translates to:
  /// **'Pfand, ohne MwSt'**
  String get closeDepositNoVat;

  /// Hinweis: der letzte Tag ist nicht abgeschlossen.
  ///
  /// In de, this message translates to:
  /// **'Der letzte Tag ist noch nicht abgeschlossen.'**
  String get closeForgotten;

  /// Taste: jetzt abschließen.
  ///
  /// In de, this message translates to:
  /// **'Jetzt abschließen'**
  String get closeNow;

  /// Kurzform des 1. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Jän'**
  String get dateMonthShortJanuary;

  /// Kurzform des 2. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Feb'**
  String get dateMonthShortFebruary;

  /// Kurzform des 3. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'März'**
  String get dateMonthShortMarch;

  /// Kurzform des 4. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Apr'**
  String get dateMonthShortApril;

  /// Kurzform des 5. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Mai'**
  String get dateMonthShortMay;

  /// Kurzform des 6. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Juni'**
  String get dateMonthShortJune;

  /// Kurzform des 7. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Juli'**
  String get dateMonthShortJuly;

  /// Kurzform des 8. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Aug'**
  String get dateMonthShortAugust;

  /// Kurzform des 9. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Sep'**
  String get dateMonthShortSeptember;

  /// Kurzform des 10. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Okt'**
  String get dateMonthShortOctober;

  /// Kurzform des 11. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Nov'**
  String get dateMonthShortNovember;

  /// Kurzform des 12. Monats (Monatstasten).
  ///
  /// In de, this message translates to:
  /// **'Dez'**
  String get dateMonthShortDecember;

  /// Monat mit Jahr, z. B. "Oktober 2026".
  ///
  /// In de, this message translates to:
  /// **'{month} {year}'**
  String closeMonthYear(String month, int year);

  /// Zeitraum im selben Jahr, z. B. "Jänner bis Oktober 2026".
  ///
  /// In de, this message translates to:
  /// **'{from} bis {to} {year}'**
  String closePeriodSameYear(String from, String to, int year);

  /// Zeitraum über den Jahreswechsel; from und to sind closeMonthYear.
  ///
  /// In de, this message translates to:
  /// **'{from} bis {to}'**
  String closePeriodTwoYears(String from, String to);

  /// Zeitraum mit Datum, z. B. "1.10. bis 31.10.2026".
  ///
  /// In de, this message translates to:
  /// **'{from} bis {to}'**
  String closePeriodDates(String from, String to);

  /// Überschrift: Abrechnung eines Monats.
  ///
  /// In de, this message translates to:
  /// **'Monatsabrechnung'**
  String get closeMonthlyReport;

  /// Überschrift: Abrechnung mehrerer Monate.
  ///
  /// In de, this message translates to:
  /// **'Abrechnung'**
  String get closeReport;

  /// Spalte Zeitraum.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum'**
  String get closePeriod;

  /// Noch kein abrechenbarer Monat; date ist "1. Dezember".
  ///
  /// In de, this message translates to:
  /// **'Die erste Monatsabrechnung gibt es ab {date}.'**
  String closeFirstMonthlyReport(String date);

  /// Tag mit Monatsnamen, z. B. "1. Dezember".
  ///
  /// In de, this message translates to:
  /// **'{day}. {month}'**
  String closeDayMonth(int day, String month);

  /// Zeitraum ohne Bons.
  ///
  /// In de, this message translates to:
  /// **'In diesem Zeitraum gibt es keine Bons.'**
  String get closeNoReceiptsInPeriod;

  /// Hinweis bei "Von bis".
  ///
  /// In de, this message translates to:
  /// **'Ersten Monat antippen, dann den letzten.'**
  String get closeRangeHint;

  /// Wann der laufende Monat abrechenbar ist; date ist closeDayMonth.
  ///
  /// In de, this message translates to:
  /// **'{month} geht ab {date}, wenn der Monat vorbei ist.'**
  String closeMonthAvailableHint(String month, String date);

  /// Pille: noch kein echt signierter Beleg.
  ///
  /// In de, this message translates to:
  /// **'Testbetrieb'**
  String get closeTestMode;

  /// Abrechnung gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Abrechnung gedruckt.'**
  String get closePeriodPrinted;

  /// Karte: Jahresbeleg der Signatur.
  ///
  /// In de, this message translates to:
  /// **'Jahresbeleg der Signatur'**
  String get closeSignatureYear;

  /// Karte: Monatsbeleg der Signatur.
  ///
  /// In de, this message translates to:
  /// **'Monatsbeleg der Signatur'**
  String get closeSignatureMonth;

  /// Beleg der Signatur noch nicht da.
  ///
  /// In de, this message translates to:
  /// **'Kommt von selbst mit dem nächsten Bon.'**
  String get closeSignatureComes;

  /// Wann der Beleg der Signatur entstand; date "1.10.", time "14:32".
  ///
  /// In de, this message translates to:
  /// **'Erstellt am {date} um {time}, Bon Nr. {number}'**
  String closeSignatureCreated(String date, String time, int number);

  /// Taste: drucken.
  ///
  /// In de, this message translates to:
  /// **'Drucken'**
  String get closePrint;

  /// Karte: Tage.
  ///
  /// In de, this message translates to:
  /// **'Tage'**
  String get closeDays;

  /// Karte: Monate.
  ///
  /// In de, this message translates to:
  /// **'Monate'**
  String get closeMonths;

  /// Hinweis zur Karte Tage.
  ///
  /// In de, this message translates to:
  /// **'nur am Bildschirm, nicht am Zettel'**
  String get closeScreenOnly;

  /// Hinweis zur Karte Monate.
  ///
  /// In de, this message translates to:
  /// **'stehen auch am Zettel'**
  String get closeAlsoOnPaper;

  /// Umschalter: ein Monat.
  ///
  /// In de, this message translates to:
  /// **'Ein Monat'**
  String get closeOneMonth;

  /// Umschalter: von bis.
  ///
  /// In de, this message translates to:
  /// **'Von bis'**
  String get closeFromTo;

  /// Vorlesehilfe: Jahr davor.
  ///
  /// In de, this message translates to:
  /// **'Jahr davor'**
  String get closeYearBefore;

  /// Vorlesehilfe: Jahr danach.
  ///
  /// In de, this message translates to:
  /// **'Jahr danach'**
  String get closeYearAfter;

  /// Kein Drucker eingerichtet.
  ///
  /// In de, this message translates to:
  /// **'Kein Drucker eingerichtet.'**
  String get closeNoPrinter;

  /// Überschrift der Einstellungen.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get settingsTitle;

  /// Untertitel: Kassa mit Name des Betriebs ("Kassa" ist der Name der App).
  ///
  /// In de, this message translates to:
  /// **'Kassa 1 bei {business}'**
  String settingsRegisterAt(String business);

  /// Karte Geräte.
  ///
  /// In de, this message translates to:
  /// **'Geräte an dieser Kassa'**
  String get settingsDevices;

  /// Zeile Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Geldlade'**
  String get settingsDrawer;

  /// Hilfe zur Geldlade.
  ///
  /// In de, this message translates to:
  /// **'Ausschalten, wenn es keine Geldlade gibt.'**
  String get settingsDrawerHelp;

  /// Zeile Geräte testen.
  ///
  /// In de, this message translates to:
  /// **'Geräte testen'**
  String get settingsDeviceTest;

  /// Hilfe zu Geräte testen.
  ///
  /// In de, this message translates to:
  /// **'Testdruck, Lade öffnen.'**
  String get settingsDeviceTestHelp;

  /// Karte Anzeige.
  ///
  /// In de, this message translates to:
  /// **'Anzeige'**
  String get settingsDisplay;

  /// Zeile Artikel mit Bildern.
  ///
  /// In de, this message translates to:
  /// **'Artikel mit Bildern'**
  String get settingsImages;

  /// Hilfe zu Artikel mit Bildern.
  ///
  /// In de, this message translates to:
  /// **'Große Tasten mit Foto.'**
  String get settingsImagesHelp;

  /// Zeile Ansicht (hell oder dunkel).
  ///
  /// In de, this message translates to:
  /// **'Ansicht'**
  String get settingsView;

  /// Hilfe zur Ansicht.
  ///
  /// In de, this message translates to:
  /// **'Dunkel ist angenehmer am Abend und in dunklen Räumen.'**
  String get settingsViewHelp;

  /// Ansicht wie das Tablet.
  ///
  /// In de, this message translates to:
  /// **'Wie das Tablet'**
  String get settingsThemeSystem;

  /// Ansicht hell.
  ///
  /// In de, this message translates to:
  /// **'Hell'**
  String get settingsThemeLight;

  /// Ansicht dunkel.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get settingsThemeDark;

  /// Karte Kassa (Einstellungen der Kasse).
  ///
  /// In de, this message translates to:
  /// **'Kassa'**
  String get settingsRegister;

  /// Zeile Storno nur durch den Chef.
  ///
  /// In de, this message translates to:
  /// **'Storno nur durch den Chef'**
  String get settingsVoidChef;

  /// Hilfe zu Storno nur durch den Chef.
  ///
  /// In de, this message translates to:
  /// **'Mitarbeiter können Bons dann nicht stornieren.'**
  String get settingsVoidChefHelp;

  /// Karte Zahlen (Schalter für das Bezahlen).
  ///
  /// In de, this message translates to:
  /// **'Zahlen'**
  String get settingsPayments;

  /// Zeile Teil bar, Rest Karte (Schalter).
  ///
  /// In de, this message translates to:
  /// **'Teil bar, Rest Karte'**
  String get settingsSplitPayment;

  /// Zeile Trinkgeld bei Kartenzahlung (Schalter).
  ///
  /// In de, this message translates to:
  /// **'Trinkgeld bei Kartenzahlung'**
  String get settingsCardTip;

  /// Zeile Rabatt: wer Rabatt geben darf.
  ///
  /// In de, this message translates to:
  /// **'Rabatt'**
  String get settingsDiscount;

  /// Zeile Freier Betrag: wer einen freien Betrag bonieren darf.
  ///
  /// In de, this message translates to:
  /// **'Freier Betrag'**
  String get settingsOpenAmount;

  /// Segment Aus: niemand darf es.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get settingsAccessOff;

  /// Segment Alle: jede angemeldete Person darf es.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get settingsAccessAll;

  /// Segment Nur Chef: nur der Chef darf es.
  ///
  /// In de, this message translates to:
  /// **'Nur Chef'**
  String get settingsAccessChef;

  /// Titel der Karte, in der der Chef die Art der Kassa wählt.
  ///
  /// In de, this message translates to:
  /// **'Art der Kassa'**
  String get settingsKind;

  /// Wahl Imbiss.
  ///
  /// In de, this message translates to:
  /// **'Imbiss'**
  String get settingsKindImbiss;

  /// Hilfezeile unter Imbiss.
  ///
  /// In de, this message translates to:
  /// **'Bonieren und sofort kassieren'**
  String get settingsKindImbissHelp;

  /// Wahl Restaurant.
  ///
  /// In de, this message translates to:
  /// **'Restaurant'**
  String get settingsKindRestaurant;

  /// Hilfezeile unter Restaurant.
  ///
  /// In de, this message translates to:
  /// **'Tische und offene Bestellungen'**
  String get settingsKindRestaurantHelp;

  /// Hinweis, wenn der Chef bei offenen Bestellungen zurück auf Imbiss tippt; count ist die Zahl der offenen Bestellungen.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Bestellung ist offen. Zuerst bezahlen oder stornieren.} other{{count} Bestellungen sind offen. Zuerst bezahlen oder stornieren.}}'**
  String settingsKindBlocked(int count);

  /// Hilfe unter der gesperrten Wahl Restaurant, wenn der Betrieb das Angebot Imbiss hat (festgelegt vom Anbieter in der Verwaltung).
  ///
  /// In de, this message translates to:
  /// **'Restaurant ist ein eigenes Angebot. Frag deinen Anbieter.'**
  String get settingsKindPlanLocked;

  /// Hinweis, wenn der Betrieb das Angebot Imbiss hat, die Kassa aber noch auf Restaurant steht, weil Bestellungen offen sind; count ist die Zahl der offenen Bestellungen.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Dein Angebot ist Imbiss. Die Kassa stellt auf Imbiss um, sobald die offene Bestellung bezahlt oder storniert ist.} other{Dein Angebot ist Imbiss. Die Kassa stellt auf Imbiss um, sobald die {count} offenen Bestellungen bezahlt oder storniert sind.}}'**
  String settingsKindPlanPending(int count);

  /// Hinweis unter den Wahlen, wenn der Betrieb das Angebot Restaurant hat.
  ///
  /// In de, this message translates to:
  /// **'Dein Angebot ist Restaurant. Eine einzelne Kassa kannst du auf Imbiss stellen, zum Beispiel an der Abholtheke.'**
  String get settingsKindPlanRestaurant;

  /// Titel der Karte mit Anzahl der Tische und wer stornieren darf (nur im Restaurant).
  ///
  /// In de, this message translates to:
  /// **'Tische'**
  String get settingsTables;

  /// Zeile: wie viele Tische es gibt (1 bis 99).
  ///
  /// In de, this message translates to:
  /// **'Anzahl Tische'**
  String get settingsTableCount;

  /// Zeile: wer Bestelltes stornieren darf (Alle oder Nur Chef).
  ///
  /// In de, this message translates to:
  /// **'Bestelltes stornieren'**
  String get settingsOrderCancel;

  /// Zeile Pfand zurück: wer Pfand zurückgeben darf.
  ///
  /// In de, this message translates to:
  /// **'Pfand zurück'**
  String get settingsDepositReturn;

  /// Zeile Gutschein (Schalter).
  ///
  /// In de, this message translates to:
  /// **'Gutschein'**
  String get settingsVoucher;

  /// Hilfe zu Gutschein.
  ///
  /// In de, this message translates to:
  /// **'Wertgutscheine verkaufen und einlösen'**
  String get settingsVoucherInfo;

  /// Zeile Rechnung an Firma (Schalter).
  ///
  /// In de, this message translates to:
  /// **'Rechnung an Firma'**
  String get settingsInvoice;

  /// Hilfe zu Rechnung an Firma.
  ///
  /// In de, this message translates to:
  /// **'Bon mit Name und Adresse des Kunden drucken'**
  String get settingsInvoiceInfo;

  /// Karte Kundenbon: wie der Kunde seinen Beleg bekommt.
  ///
  /// In de, this message translates to:
  /// **'Kundenbon'**
  String get settingsReceiptTitle;

  /// Wert Immer drucken des Kundenbons.
  ///
  /// In de, this message translates to:
  /// **'Immer drucken'**
  String get settingsReceiptAlways;

  /// Erklärung zu Immer drucken.
  ///
  /// In de, this message translates to:
  /// **'Nach jedem Verkauf, wie bisher'**
  String get settingsReceiptAlwaysInfo;

  /// Wert Drucken und digital des Kundenbons.
  ///
  /// In de, this message translates to:
  /// **'Drucken und digital'**
  String get settingsReceiptBoth;

  /// Erklärung zu Drucken und digital.
  ///
  /// In de, this message translates to:
  /// **'Drucken und zusätzlich den QR-Code zeigen'**
  String get settingsReceiptBothInfo;

  /// Wert Digital und Druck auf Wunsch des Kundenbons.
  ///
  /// In de, this message translates to:
  /// **'Digital und Druck auf Wunsch'**
  String get settingsReceiptDigital;

  /// Erklärung zu Digital und Druck auf Wunsch.
  ///
  /// In de, this message translates to:
  /// **'QR-Code zeigen, drucken nur auf Tipp'**
  String get settingsReceiptDigitalInfo;

  /// Steht unter den Werten des Kundenbons, solange die Kassa nicht mit dem Server gekoppelt ist (die zwei digitalen Werte sind dann grau).
  ///
  /// In de, this message translates to:
  /// **'Geht nur, wenn die Kassa mit dem Server verbunden ist.'**
  String get settingsReceiptNeedsServer;

  /// Steht unter den Werten des Kundenbons, wenn ein digitaler Wert gewählt ist.
  ///
  /// In de, this message translates to:
  /// **'Der Kunde muss den QR-Code am Bildschirm sehen können.'**
  String get settingsReceiptQrHint;

  /// Version der App ("Kassa" ist der Name der App).
  ///
  /// In de, this message translates to:
  /// **'Kassa Version {version}'**
  String settingsVersion(String version);

  /// Überschrift des Küchenbons (Küche), in Großbuchstaben.
  ///
  /// In de, this message translates to:
  /// **'KÜCHE'**
  String get kitchenTitle;

  /// Vermerk auf dem Küchenbon nach einem Storno, in Großbuchstaben.
  ///
  /// In de, this message translates to:
  /// **'STORNO'**
  String get kitchenVoided;

  /// Vermerk auf dem Küchenbon beim erneuten Druck (Kopie), in Großbuchstaben.
  ///
  /// In de, this message translates to:
  /// **'KOPIE'**
  String get kitchenCopy;

  /// Vermerk auf dem Probe-Küchenbon, in Großbuchstaben.
  ///
  /// In de, this message translates to:
  /// **'PROBE'**
  String get kitchenSample;

  /// Name eines Tischs auf dem Küchenbon, in der Küchensprache.
  ///
  /// In de, this message translates to:
  /// **'Tisch {number}'**
  String kitchenTable(int number);

  /// Name einer Bestellung an der Theke auf dem Küchenbon, in der Küchensprache.
  ///
  /// In de, this message translates to:
  /// **'Theke {number}'**
  String kitchenCounter(int number);

  /// Zeile auf dem Küchenbon beim Tischwechsel, zum Beispiel "Tisch 5 ist jetzt Tisch 8". Die Namen stehen schon in der Küchensprache.
  ///
  /// In de, this message translates to:
  /// **'{from} ist jetzt {to}'**
  String kitchenMovedTo(String from, String to);

  /// Überschrift des Abschnitts Küche in den Einstellungen.
  ///
  /// In de, this message translates to:
  /// **'Küche'**
  String get settingsKitchen;

  /// Zeile in den Einstellungen: wo der Küchenbon gedruckt wird.
  ///
  /// In de, this message translates to:
  /// **'Küchenbon'**
  String get settingsKitchenMode;

  /// Segment: kein Küchenbon.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get settingsKitchenOff;

  /// Segment: Küchenbon kommt aus dem Bondrucker.
  ///
  /// In de, this message translates to:
  /// **'Am Bondrucker'**
  String get settingsKitchenAtReceiptPrinter;

  /// Segment: Küchenbon kommt aus einem eigenen Küchendrucker.
  ///
  /// In de, this message translates to:
  /// **'Am Küchendrucker'**
  String get settingsKitchenAtKitchenPrinter;

  /// Zeile in den Einstellungen: Sprache, in der der Küchenbon gedruckt wird.
  ///
  /// In de, this message translates to:
  /// **'Sprache am Küchenbon'**
  String get settingsKitchenLanguage;

  /// Hinweis in Warnfarbe: Am Küchendrucker gewählt, aber keiner eingerichtet.
  ///
  /// In de, this message translates to:
  /// **'Kein Küchendrucker eingerichtet. Es kommt kein Küchenbon.'**
  String get settingsKitchenNoPrinter;

  /// Zeile in den Einstellungen: welche Kategorien auf den Küchenbon kommen.
  ///
  /// In de, this message translates to:
  /// **'Kategorien für die Küche'**
  String get settingsKitchenCategories;

  /// Hilfezeile unter dem Namen einer eingeschalteten Kategorie (klein geschrieben, sie setzt den Namen fort).
  ///
  /// In de, this message translates to:
  /// **'kommen auf den Küchenbon'**
  String get settingsKitchenCategoryOn;

  /// Hilfezeile unter dem Namen einer ausgeschalteten Kategorie (klein geschrieben, sie setzt den Namen fort).
  ///
  /// In de, this message translates to:
  /// **'kommen nicht auf den Küchenbon'**
  String get settingsKitchenCategoryOff;

  /// Beschriftung über dem Bild des Beispiel-Küchenbons.
  ///
  /// In de, this message translates to:
  /// **'Vorschau'**
  String get settingsKitchenPreview;

  /// Taste: den Beispiel-Küchenbon drucken.
  ///
  /// In de, this message translates to:
  /// **'Probe drucken'**
  String get settingsKitchenSample;

  /// Beschriftung der Taste, solange die Probe gedruckt wird.
  ///
  /// In de, this message translates to:
  /// **'Druckt …'**
  String get settingsKitchenSamplePrinting;

  /// Ergebnis unter der Taste: die Probe ist gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Probe gedruckt.'**
  String get settingsKitchenSamplePrinted;

  /// Zeile nach dem Verkauf: der Küchenbon kam nicht aus dem Drucker.
  ///
  /// In de, this message translates to:
  /// **'Küchenbon nicht gedruckt'**
  String get kassaKitchenNotPrinted;

  /// Taste: den Küchenbon (noch einmal) drucken.
  ///
  /// In de, this message translates to:
  /// **'Küchenbon drucken'**
  String get kassaKitchenPrint;

  /// Beschriftung der Taste, solange der Küchenbon gedruckt wird.
  ///
  /// In de, this message translates to:
  /// **'Küchenbon wird gedruckt …'**
  String get kassaKitchenPrinting;

  /// Ergebnis: der Küchenbon ist gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Küchenbon gedruckt.'**
  String get kassaKitchenPrinted;

  /// Hinweis im Bon-Detail nach "Küchenbon drucken": keine Zeile des Bons gehört in eine Kategorie für die Küche.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Bon ist nichts für die Küche.'**
  String get bonsKitchenNothing;

  /// Hinweis im Abschnitt Küche bei "Am Bondrucker", wenn kein Bondrucker eingerichtet ist.
  ///
  /// In de, this message translates to:
  /// **'Kein Bondrucker eingerichtet. Es kommt kein Küchenbon.'**
  String get settingsKitchenNoReceiptPrinter;

  /// Zeile im Hinweis über dem Bon: so viele weitere Küchenbons sind ebenfalls nicht gedruckt (der neueste steht darüber).
  ///
  /// In de, this message translates to:
  /// **'Weitere Küchenbons nicht gedruckt: {count}'**
  String kassaKitchenLateMore(int count);

  /// Taste im Hinweis über dem Bon: den Hinweis zu diesem Küchenbon wegnehmen, ohne zu drucken.
  ///
  /// In de, this message translates to:
  /// **'Ausblenden'**
  String get kassaKitchenDismiss;

  /// Überschrift über den Vorschlägen im Blatt Trinkgeld: so viel zahlt der Gast mit Karte.
  ///
  /// In de, this message translates to:
  /// **'Gast zahlt'**
  String get tipGuestPays;

  /// Titel des Blatts Trinkgeld und Zeile mit dem Trinkgeld (was der Gast über die Summe zahlt).
  ///
  /// In de, this message translates to:
  /// **'Trinkgeld'**
  String get tipTip;

  /// Taste im Blatt Trinkgeld: ohne Trinkgeld zum Terminal, ein Tipp.
  ///
  /// In de, this message translates to:
  /// **'Ohne Trinkgeld'**
  String get tipNone;

  /// Hauptaktion im Blatt Trinkgeld: diesen Betrag (mit Trinkgeld) am Terminal buchen; amount wie "10,00 €".
  ///
  /// In de, this message translates to:
  /// **'Zum Terminal {amount}'**
  String tipToTerminal(String amount);

  /// Nachfrage bei sehr hohem Trinkgeld (vertippt?); amount wie "90,35 €".
  ///
  /// In de, this message translates to:
  /// **'Trinkgeld {amount}?'**
  String tipConfirm(String amount);

  /// Antwort auf die Nachfrage zum Trinkgeld: der Betrag stimmt, weiter zum Terminal.
  ///
  /// In de, this message translates to:
  /// **'Ja, stimmt'**
  String get tipConfirmYes;

  /// Antwort auf die Nachfrage zum Trinkgeld: zurück, den Betrag ändern.
  ///
  /// In de, this message translates to:
  /// **'Ändern'**
  String get tipConfirmNo;

  /// Hinweis im Blatt Trinkgeld: der getippte Betrag liegt unter der Summe.
  ///
  /// In de, this message translates to:
  /// **'Der Betrag ist kleiner als die Summe.'**
  String get tipTooLow;

  /// Verkauf fertig, unter "Mit Karte bezahlt": so viel davon ist Trinkgeld; amount wie "0,35 €".
  ///
  /// In de, this message translates to:
  /// **'davon Trinkgeld {amount}'**
  String kassaTipDone(String amount);

  /// Blatt Unklare Kartenzahlung, unter dem Betrag: so viel davon ist Trinkgeld; amount wie "0,35 €".
  ///
  /// In de, this message translates to:
  /// **'Davon Trinkgeld {amount}'**
  String unclearTip(String amount);

  /// Grund einer Bargeld-Bewegung: Trinkgeld (nur beim Entnehmen).
  ///
  /// In de, this message translates to:
  /// **'Trinkgeld'**
  String get closeReasonTip;

  /// Segment im Blatt Bar bezahlen: der ganze Betrag bar.
  ///
  /// In de, this message translates to:
  /// **'Ganzer Betrag'**
  String get splitWhole;

  /// Segment im Blatt Bar bezahlen: ein Teil bar, der Rest mit Karte.
  ///
  /// In de, this message translates to:
  /// **'Teil bar'**
  String get splitPart;

  /// Überschrift über dem Zahlenfeld: der Teil, der bar bezahlt wird.
  ///
  /// In de, this message translates to:
  /// **'Bar-Teil'**
  String get splitCashPart;

  /// Teil bar: was danach mit Karte bezahlt wird.
  ///
  /// In de, this message translates to:
  /// **'Rest mit Karte'**
  String get splitRest;

  /// Taste Teil bar: weiter zum Terminal mit dem Rest; amount wie "4,65 €".
  ///
  /// In de, this message translates to:
  /// **'Weiter zur Karte {amount}'**
  String splitGo(String amount);

  /// Teil bar, unter der Taste: noch kein Bar-Teil getippt.
  ///
  /// In de, this message translates to:
  /// **'Bar-Teil eingeben.'**
  String get splitNeedCash;

  /// Teil bar, unter der Taste: der Rest liegt unter dem Kleinstbetrag der Karte; amount wie "1,00 €".
  ///
  /// In de, this message translates to:
  /// **'Rest mit Karte mindestens {amount}.'**
  String splitRestTooSmall(String amount);

  /// Hinweis über der Summe, nachdem die Karte bei Teil bar sicher nicht bezahlt wurde; amount ist der Bar-Teil.
  ///
  /// In de, this message translates to:
  /// **'Karte nicht bezahlt. {amount} bar zurückgeben oder noch einmal versuchen.'**
  String splitCardFailed(String amount);

  /// Verkauf fertig, unter "Mit Karte bezahlt": so viel wurde bar bezahlt; amount wie "5,00 €".
  ///
  /// In de, this message translates to:
  /// **'Bar-Teil {amount}'**
  String kassaCashPartDone(String amount);

  /// Blatt Unklare Kartenzahlung: der Bar-Teil ist schon bezahlt; amount wie "5,00 €".
  ///
  /// In de, this message translates to:
  /// **'Bar-Teil {amount} ist schon kassiert.'**
  String unclearCashPart(String amount);

  /// Blatt Unklare Kartenzahlung, Wirkung von "nicht bezahlt": den Bar-Teil zurückgeben.
  ///
  /// In de, this message translates to:
  /// **'{amount} bar zurückgeben.'**
  String unclearReturnCash(String amount);

  /// Rückfrage Storno, Bon mit Bar-Teil und Karte: den Bar-Teil zurückgeben.
  ///
  /// In de, this message translates to:
  /// **'{amount} bar zurückgeben.'**
  String bonsVoidMixedCash(String amount);

  /// Rückfrage Storno, Bon mit Bar-Teil: so viel in SumUp zurückbuchen.
  ///
  /// In de, this message translates to:
  /// **'{amount} bei SumUp zurückbuchen.'**
  String bonsVoidCardBack(String amount);

  /// Rückfrage Storno, Karte mit Trinkgeld: so viel in SumUp zurückbuchen, davon tip Trinkgeld.
  ///
  /// In de, this message translates to:
  /// **'{amount} bei SumUp zurückbuchen, davon {tip} Trinkgeld.'**
  String bonsVoidCardBackTip(String amount, String tip);

  /// Rückfrage Storno einer Auszahlung: so viel bekommt die Kassa bar zurück (Betrag ohne Minus).
  ///
  /// In de, this message translates to:
  /// **'Du bekommst {amount} bar zurück.'**
  String bonsVoidCashIn(String amount);

  /// Rückfrage Storno, mit Gutschein bezahlt: so viel bekommt der Gutschein zurück; code ist der Code des Gutscheins.
  ///
  /// In de, this message translates to:
  /// **'Der Gutschein {code} bekommt {amount} zurück.'**
  String bonsVoidVoucherBack(String code, String amount);

  /// Rückfrage Storno eines Bons, auf dem ein Gutschein verkauft wurde: der Gutschein gilt danach nicht mehr, den Abschnitt vom Kunden zurücknehmen.
  ///
  /// In de, this message translates to:
  /// **'Der Gutschein {code} gilt danach nicht mehr. Bitte den Abschnitt zurücknehmen.'**
  String bonsVoidVoucherSold(String code);

  /// Titel des Blatts Rabatt und Taste Rabatt im Summenblock.
  ///
  /// In de, this message translates to:
  /// **'Rabatt'**
  String get discountTitle;

  /// Kopf des Blatts Rabatt: worauf der Rabatt geht; what ist "2 × Huhn Bowl" oder "ganzer Bon".
  ///
  /// In de, this message translates to:
  /// **'Rabatt auf: {what}'**
  String discountOn(String what);

  /// Im Kopf des Blatts Rabatt: der Rabatt geht auf den ganzen Bon.
  ///
  /// In de, this message translates to:
  /// **'ganzer Bon'**
  String get discountWholeReceipt;

  /// Überschrift über den Gründen im Blatt Rabatt.
  ///
  /// In de, this message translates to:
  /// **'Grund'**
  String get discountReason;

  /// Grund eines Rabatts: Stammgast.
  ///
  /// In de, this message translates to:
  /// **'Stammgast'**
  String get discountReasonRegular;

  /// Grund eines Rabatts: Mitarbeiter.
  ///
  /// In de, this message translates to:
  /// **'Mitarbeiter'**
  String get discountReasonStaff;

  /// Grund eines Rabatts: Reklamation (der Gast war nicht zufrieden).
  ///
  /// In de, this message translates to:
  /// **'Reklamation'**
  String get discountReasonComplaint;

  /// Grund eines Rabatts: Aktion.
  ///
  /// In de, this message translates to:
  /// **'Aktion'**
  String get discountReasonPromotion;

  /// Grund eines Rabatts: Einladung (aufs Haus, wählt 100 % vor).
  ///
  /// In de, this message translates to:
  /// **'Einladung'**
  String get discountReasonInvitation;

  /// Überschrift über den Prozent-Stufen und Betrag im Blatt Rabatt: wie viel Rabatt.
  ///
  /// In de, this message translates to:
  /// **'Höhe'**
  String get discountHeight;

  /// Taste und Überschrift im Blatt Rabatt: ein Rabatt als Betrag in Euro (öffnet das Zahlenfeld).
  ///
  /// In de, this message translates to:
  /// **'Betrag'**
  String get discountAmount;

  /// Blatt Rabatt: der Wert nach dem Rabatt.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get discountNew;

  /// Taste im Blatt Rabatt: den Rabatt wegnehmen.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get discountRemove;

  /// Taste im Blatt Rabatt: den Rabatt setzen.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get discountApply;

  /// Hinweis im Blatt Rabatt für den ganzen Bon: wie man nur eine Zeile rabattiert.
  ///
  /// In de, this message translates to:
  /// **'Für eine einzelne Zeile die Zeile im Bon antippen.'**
  String get discountLineHint;

  /// Reihe unter einer Bon-Zeile oder im Summenblock: Rabatt in Prozent mit Grund, etwa "−10 % Stammgast"; das Minus ist U+2212.
  ///
  /// In de, this message translates to:
  /// **'−{percent} % {reason}'**
  String discountRowPercent(int percent, String reason);

  /// Reihe unter einer Bon-Zeile oder im Summenblock: Rabatt als Betrag mit Grund, etwa "Rabatt Stammgast"; der Betrag steht rechts.
  ///
  /// In de, this message translates to:
  /// **'Rabatt {reason}'**
  String discountRowAmount(String reason);

  /// Taste im Kopf der Bon-Spalte und Titel des Blatts Freier Betrag: ein Betrag ohne Artikel.
  ///
  /// In de, this message translates to:
  /// **'Freier Betrag'**
  String get openAmountTitle;

  /// Überschrift über dem Zahlenfeld im Blatt Freier Betrag.
  ///
  /// In de, this message translates to:
  /// **'Betrag'**
  String get openAmountAmount;

  /// Überschrift über den Tasten der Steuersätze im Blatt Freier Betrag.
  ///
  /// In de, this message translates to:
  /// **'Steuersatz'**
  String get openAmountTax;

  /// Taste im Blatt Freier Betrag: den Betrag als eigene Zeile auf den Bon legen.
  ///
  /// In de, this message translates to:
  /// **'Auf den Bon'**
  String get openAmountAdd;

  /// Zeile unter Auf den Bon im Blatt Freier Betrag, solange ein Betrag getippt und kein Steuersatz gewählt ist: warum die Taste aus ist.
  ///
  /// In de, this message translates to:
  /// **'Steuersatz wählen'**
  String get openAmountNeedTax;

  /// Name einer Bon-Zeile mit freiem Betrag am Bildschirm, etwa "Diverses 20 %"; gespeichert und gedruckt wird immer der deutsche Name.
  ///
  /// In de, this message translates to:
  /// **'Diverses {percent} %'**
  String openAmountLine(int percent);

  /// Zeile in der Karte Einnahmen (Abschluss und Monat): Bons mit Rabatt und die Summe der Rabatte.
  ///
  /// In de, this message translates to:
  /// **'Rabatte'**
  String get closeDiscounts;

  /// Zeile in der Karte Einnahmen (Abschluss und Monat): Trinkgeld der Kartenzahlungen, darunter eine Zeile je Person.
  ///
  /// In de, this message translates to:
  /// **'Trinkgeld Karte'**
  String get closeCardTip;

  /// Zeile in der Karte Einnahmen (Abschluss und Monat): was am Kartenkonto ankommt, Kartenumsatz plus Trinkgeld.
  ///
  /// In de, this message translates to:
  /// **'Am Kartenkonto'**
  String get closeCardAccount;

  /// Zeile im Bon-Detail über dem Rabatt auf den ganzen Bon: Summe der Zeilen nach ihren Rabatten.
  ///
  /// In de, this message translates to:
  /// **'Zwischensumme'**
  String get bonsSubtotal;

  /// Zeile im Bon-Detail unter der Kartenzahlung: das Trinkgeld, das die Karte mitgebucht hat.
  ///
  /// In de, this message translates to:
  /// **'davon Trinkgeld'**
  String get bonsTipIncluded;

  /// Taste im Kopf der Bon-Spalte, wenn die Person zwei oder drei Funktionen darf (Freier Betrag, Pfand zurück, Gutschein); Titel des Blatts dazu.
  ///
  /// In de, this message translates to:
  /// **'Mehr'**
  String get kassaMore;

  /// Taste im Kopf der Bon-Spalte und im Blatt Mehr, Titel des Blatts Pfand zurück und Name der Bon-Zeile am Bildschirm; gespeichert und gedruckt wird immer der deutsche Name.
  ///
  /// In de, this message translates to:
  /// **'Pfand zurück'**
  String get kassaDepositReturn;

  /// Blatt Pfand zurück: Zeile mit der Summe des zurückgegebenen Pfands, etwa "Zurück −0,75 €".
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get depositReturnTotal;

  /// Blatt Pfand zurück: übernimmt die Mengen auf den Bon.
  ///
  /// In de, this message translates to:
  /// **'Auf den Bon'**
  String get depositReturnAdd;

  /// Taste an Stelle von Bar und Karte, wenn die Summe des Bons unter 0 liegt (Pfand zurück); amount wie "0,75 €", ohne Minus.
  ///
  /// In de, this message translates to:
  /// **'Bar auszahlen {amount}'**
  String kassaPayOut(String amount);

  /// Hinweis, wenn eine Person ohne das Recht "Pfand zurück" (etwa "Nur Chef") eine Zeile Pfand zurück erhöhen oder "Bar auszahlen" tippen will.
  ///
  /// In de, this message translates to:
  /// **'Pfand zurück ist für dich nicht freigegeben.'**
  String get kassaDepositReturnDenied;

  /// Verkauf fertig nach einer Auszahlung: über dem Betrag, den die Person dem Kunden gibt (an Stelle von Rückgeld).
  ///
  /// In de, this message translates to:
  /// **'Auszahlen'**
  String get kassaPayOutDone;

  /// Taste im Kopf der Bon-Spalte und im Blatt Mehr, Titel des Blatts Gutschein und Name der Gutschein-Zeile am Bildschirm; gespeichert und gedruckt wird immer der deutsche Name.
  ///
  /// In de, this message translates to:
  /// **'Gutschein'**
  String get kassaVoucher;

  /// Blatt Gutschein: Reiter zum Verkaufen eines Gutscheins.
  ///
  /// In de, this message translates to:
  /// **'Verkaufen'**
  String get voucherSell;

  /// Blatt Gutschein: Reiter zum Prüfen eines Gutscheins (Code tippen, Guthaben sehen).
  ///
  /// In de, this message translates to:
  /// **'Prüfen'**
  String get voucherCheck;

  /// Blatt Gutschein, Verkaufen: Taste für einen Wert über das Zahlenfeld statt der Vorschläge.
  ///
  /// In de, this message translates to:
  /// **'Anderer Betrag'**
  String get voucherOther;

  /// Blatt Gutschein, Verkaufen: legt den Gutschein als Zeile auf den Bon.
  ///
  /// In de, this message translates to:
  /// **'Auf den Bon'**
  String get voucherAdd;

  /// Blatt Gutschein: Grund unter der grauen Taste Auf den Bon, wenn der Wert außerhalb der Grenzen liegt; min und max wie "1,00 €" und "500,00 €".
  ///
  /// In de, this message translates to:
  /// **'Von {min} bis {max}'**
  String voucherRange(String min, String max);

  /// Blatt Gutschein: Grund unter der grauen Taste Auf den Bon, wenn am Bon schon Gutscheine zum Bezahlen gewählt sind.
  ///
  /// In de, this message translates to:
  /// **'Dieser Bon wird mit einem Gutschein bezahlt.'**
  String get voucherNotWithRedeem;

  /// Überschrift über dem Code eines Gutscheins (8 Ziffern) beim Prüfen, in Verkauf fertig und im Bon-Detail.
  ///
  /// In de, this message translates to:
  /// **'Code'**
  String get voucherCode;

  /// Wert eines Gutscheins beim Verkauf (Überschrift über den Vorschlägen) und beim Prüfen.
  ///
  /// In de, this message translates to:
  /// **'Wert'**
  String get voucherValue;

  /// Prüfen: was am Gutschein noch übrig ist.
  ///
  /// In de, this message translates to:
  /// **'Guthaben'**
  String get voucherBalance;

  /// Prüfen: kein Gutschein hat den getippten Code.
  ///
  /// In de, this message translates to:
  /// **'Diesen Gutschein kennt die Kassa nicht.'**
  String get voucherUnknown;

  /// Code eines Gutscheins eingetippt, aber die Kassa konnte ihre Gutscheine nicht lesen (allgemeiner Fehler, nicht "unbekannt").
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte noch einmal.'**
  String get voucherReadFailed;

  /// Prüfen: Zustand eines Gutscheins mit Guthaben.
  ///
  /// In de, this message translates to:
  /// **'Gültig'**
  String get voucherStateActive;

  /// Prüfen: Zustand eines Gutscheins ohne Guthaben (ganz eingelöst).
  ///
  /// In de, this message translates to:
  /// **'Aufgebraucht'**
  String get voucherStateEmpty;

  /// Prüfen: Zustand eines Gutscheins, dessen Verkauf storniert ist.
  ///
  /// In de, this message translates to:
  /// **'Storniert'**
  String get voucherStateVoided;

  /// Prüfen: Zustand eines Gutscheins mit Guthaben unter 0 (an zwei Kassen ohne Abgleich eingelöst).
  ///
  /// In de, this message translates to:
  /// **'Überzogen'**
  String get voucherStateOverdrawn;

  /// Prüfen: Schild bei einem Gutschein, der im Probebetrieb verkauft wurde.
  ///
  /// In de, this message translates to:
  /// **'Übungs-Gutschein'**
  String get voucherIsTest;

  /// Prüfen: Bewegung, der Gutschein wurde verkauft.
  ///
  /// In de, this message translates to:
  /// **'Verkauft'**
  String get voucherMoveSale;

  /// Prüfen: Bewegung, mit dem Gutschein wurde bezahlt.
  ///
  /// In de, this message translates to:
  /// **'Eingelöst'**
  String get voucherMoveRedeem;

  /// Prüfen: Bewegung, der Verkauf des Gutscheins wurde storniert.
  ///
  /// In de, this message translates to:
  /// **'Verkauf storniert'**
  String get voucherMoveVoidSale;

  /// Prüfen: Bewegung, der Bon, der mit dem Gutschein bezahlt wurde, wurde storniert.
  ///
  /// In de, this message translates to:
  /// **'Einlösung storniert'**
  String get voucherMoveVoidRedeem;

  /// Prüfen: Bewegung einer Art, die erst eine spätere Version kennt (vom Server).
  ///
  /// In de, this message translates to:
  /// **'Andere Buchung'**
  String get voucherMoveOther;

  /// Verkauf fertig und Bon-Detail: druckt den Abschnitt eines verkauften Gutscheins (noch einmal).
  ///
  /// In de, this message translates to:
  /// **'Gutschein drucken'**
  String get voucherPrint;

  /// Storno eines Bons, auf dem ein Gutschein verkauft wurde, der schon eingelöst ist.
  ///
  /// In de, this message translates to:
  /// **'Der Gutschein wurde schon eingelöst. Der Bon lässt sich nicht stornieren.'**
  String get bonsVoidVoucherRedeemed;

  /// Bon-Detail: Hinweis, nachdem der Abschnitt eines Gutscheins gedruckt ist.
  ///
  /// In de, this message translates to:
  /// **'Gutschein gedruckt'**
  String get bonsVoucherPrinted;

  /// Kassa: kleinere Taste über Bar und Karte, öffnet das Blatt Gutschein einlösen.
  ///
  /// In de, this message translates to:
  /// **'Gutschein'**
  String get kassaPayVoucher;

  /// Titel des Blatts zum Einlösen eines Gutscheins.
  ///
  /// In de, this message translates to:
  /// **'Gutschein einlösen'**
  String get voucherRedeemTitle;

  /// Blatt Gutschein einlösen: oben, was noch zu zahlen ist.
  ///
  /// In de, this message translates to:
  /// **'Zu zahlen'**
  String get voucherDue;

  /// Blatt Gutschein einlösen: der Betrag, den der Gutschein von diesem Bon deckt.
  ///
  /// In de, this message translates to:
  /// **'Wird eingelöst'**
  String get voucherUse;

  /// Blatt Gutschein einlösen und Verkauf fertig: das Guthaben, das nach diesem Bon am Gutschein bleibt.
  ///
  /// In de, this message translates to:
  /// **'Bleibt am Gutschein'**
  String get voucherLeft;

  /// Taste im Blatt Gutschein einlösen, wenn das Guthaben für den ganzen Bon reicht; amount wie "9,65 €".
  ///
  /// In de, this message translates to:
  /// **'Einlösen {amount}'**
  String voucherRedeemAll(String amount);

  /// Taste im Blatt Gutschein einlösen, wenn das Guthaben nicht reicht; amount und rest wie "5,00 €".
  ///
  /// In de, this message translates to:
  /// **'Einlösen {amount}, Rest {rest}'**
  String voucherRedeemPart(String amount, String rest);

  /// Blatt Gutschein einlösen: der Gutschein hat kein Guthaben.
  ///
  /// In de, this message translates to:
  /// **'Dieser Gutschein ist aufgebraucht.'**
  String get voucherEmpty;

  /// Blatt Gutschein einlösen: der Verkauf des Gutscheins ist storniert.
  ///
  /// In de, this message translates to:
  /// **'Dieser Gutschein ist storniert.'**
  String get voucherVoided;

  /// Blatt Gutschein einlösen: ein Gutschein aus dem Probebetrieb im echten Betrieb.
  ///
  /// In de, this message translates to:
  /// **'Das ist ein Übungs-Gutschein.'**
  String get voucherTestOnly;

  /// Blatt Gutschein einlösen: ein echter Gutschein, während die Kassa im Probebetrieb ist.
  ///
  /// In de, this message translates to:
  /// **'Dieser Gutschein gilt nicht im Übungsmodus.'**
  String get voucherLiveOnly;

  /// Blatt Gutschein einlösen: derselbe Gutschein ist schon zum Bezahlen gewählt.
  ///
  /// In de, this message translates to:
  /// **'Dieser Gutschein liegt schon am Bon.'**
  String get voucherAlreadyOnReceipt;

  /// Summenblock der Kassa: was nach den gewählten Gutscheinen noch offen ist.
  ///
  /// In de, this message translates to:
  /// **'Noch zu zahlen'**
  String get kassaDue;

  /// Kassa: Taste statt Bar und Karte, wenn die gewählten Gutscheine den ganzen Bon decken.
  ///
  /// In de, this message translates to:
  /// **'Mit Gutschein abschließen'**
  String get kassaFinishVoucher;

  /// Verkauf fertig: der Bon ist ganz mit Gutschein bezahlt.
  ///
  /// In de, this message translates to:
  /// **'Mit Gutschein bezahlt'**
  String get kassaPaidByVoucher;

  /// Kassa: Hinweis, wenn das Guthaben eines gewählten Gutscheins beim Abschließen nicht mehr reicht; nichts ist gespeichert.
  ///
  /// In de, this message translates to:
  /// **'Das Guthaben hat sich geändert. Bitte noch einmal ansehen.'**
  String get voucherChanged;

  /// Blatt unklare Kartenzahlung: der Teil des Bons, den Gutscheine bezahlen; amount wie "5,00 €".
  ///
  /// In de, this message translates to:
  /// **'Mit Gutschein {amount}'**
  String unclearVoucherPart(String amount);

  /// Summenblock der Kassa und Bon-Detail: ein gewählter oder bezahlender Gutschein mit Code wie "1234 5678".
  ///
  /// In de, this message translates to:
  /// **'Gutschein {code}'**
  String voucherWithCode(String code);

  /// Verkauf fertig und Bon-Detail: Taste, die nach dem Bezahlen einen Firmenkunden als Empfänger der Rechnung wählt.
  ///
  /// In de, this message translates to:
  /// **'Rechnung an Firma'**
  String get invoiceButton;

  /// Verkauf fertig und Bon-Detail: Überschrift über dem Namen des Empfängers der Rechnung.
  ///
  /// In de, this message translates to:
  /// **'Rechnung an'**
  String get invoiceRecipient;

  /// Verkauf fertig und Bon-Detail: Taste, die den Bon als Rechnung an den Empfänger druckt.
  ///
  /// In de, this message translates to:
  /// **'Rechnung drucken'**
  String get invoicePrint;

  /// Verkauf fertig und Bon-Detail: Taste, die den Empfänger der Rechnung korrigiert (neue Fassung).
  ///
  /// In de, this message translates to:
  /// **'Ändern'**
  String get invoiceChange;

  /// Verkauf fertig und Bon-Detail: die Rechnung ist gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Rechnung gedruckt.'**
  String get invoicePrinted;

  /// Verkauf fertig: ruhiger Hinweis, wenn die Summe über 400 € liegt und der Bon noch keinen Empfänger hat.
  ///
  /// In de, this message translates to:
  /// **'Über 400 €: Eine Rechnung braucht Name und Adresse des Kunden.'**
  String get invoiceHint400;

  /// Blatt Firmenkunde wählen: Titel.
  ///
  /// In de, this message translates to:
  /// **'Firmenkunde wählen'**
  String get customerPickerTitle;

  /// Blatt Firmenkunde wählen: Taste über den Anfangsbuchstaben, die alle Firmenkunden zeigt.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get customerAll;

  /// Blatt Firmenkunde wählen: Taste, die das Formular für einen neuen Kunden öffnet.
  ///
  /// In de, this message translates to:
  /// **'Neuer Kunde'**
  String get customerNew;

  /// Blatt Firmenkunde wählen: noch kein Firmenkunde gespeichert.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Firmenkunde gespeichert.'**
  String get customerEmpty;

  /// Formular für den Empfänger der Rechnung: Titel.
  ///
  /// In de, this message translates to:
  /// **'Empfänger der Rechnung'**
  String get customerFormTitle;

  /// Formular Empfänger der Rechnung: Beschriftung des Felds für den Namen (Pflicht).
  ///
  /// In de, this message translates to:
  /// **'Name der Firma'**
  String get customerName;

  /// Formular Empfänger der Rechnung: Beschriftung der ersten Adress-Zeile (Pflicht).
  ///
  /// In de, this message translates to:
  /// **'Straße und Hausnummer'**
  String get customerAddress1;

  /// Formular Empfänger der Rechnung: Beschriftung der zweiten Adress-Zeile (Pflicht).
  ///
  /// In de, this message translates to:
  /// **'PLZ und Ort'**
  String get customerAddress2;

  /// Formular Empfänger der Rechnung: Beschriftung des Felds für die UID des Kunden (Pflicht erst über 10.000 €).
  ///
  /// In de, this message translates to:
  /// **'UID (wenn vorhanden)'**
  String get customerVatId;

  /// Formular Empfänger der Rechnung: Schalter, ob der Kunde für später gespeichert wird.
  ///
  /// In de, this message translates to:
  /// **'Als Firmenkunde speichern'**
  String get customerKeep;

  /// Formular Empfänger der Rechnung: Taste, die den Empfänger übernimmt.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get customerSave;

  /// Formular Empfänger der Rechnung: Taste, die ohne Speichern zurückgeht.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get customerCancel;

  /// Formular Empfänger der Rechnung: das Speichern hat nicht geklappt.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte noch einmal.'**
  String get customerSaveFailed;

  /// Formular Empfänger der Rechnung: Grund unter dem Feld Name, wenn er fehlt.
  ///
  /// In de, this message translates to:
  /// **'Bitte den Namen eintragen.'**
  String get customerNameMissing;

  /// Formular Empfänger der Rechnung: Grund unter einer leeren Adress-Zeile.
  ///
  /// In de, this message translates to:
  /// **'Bitte die Adresse eintragen.'**
  String get customerAddressMissing;

  /// Formular Empfänger der Rechnung: Grund unter dem Feld UID, wenn der Bon über 10.000 € liegt.
  ///
  /// In de, this message translates to:
  /// **'Über 10.000 € braucht die Rechnung die UID des Kunden.'**
  String get customerVatIdMissing;

  /// Formular Empfänger der Rechnung: Grund unter einem Feld mit zu langem Text.
  ///
  /// In de, this message translates to:
  /// **'Der Text ist zu lang.'**
  String get customerTooLong;

  /// Verkauf fertig: Satz unter dem QR-Code des digitalen Bons.
  ///
  /// In de, this message translates to:
  /// **'Bon mit dem Handy mitnehmen'**
  String get kassaReceiptQrCaption;

  /// Verkauf fertig bei "Digital, Druck auf Wunsch": Taste, die den Kundenbon doch druckt.
  ///
  /// In de, this message translates to:
  /// **'Bon drucken'**
  String get kassaPrintReceiptNow;

  /// Verkauf fertig: Der Server hat den Bon nach 3 Sekunden nicht bestätigt, die Kassa druckt ihn von selbst.
  ///
  /// In de, this message translates to:
  /// **'Kein Internet, Bon wird gedruckt.'**
  String get kassaReceiptOfflinePrinted;

  /// Verkauf fertig: Der Server hat den Bon nicht bestätigt und es gibt keinen Drucker; der QR-Code steht trotzdem da.
  ///
  /// In de, this message translates to:
  /// **'Kein Internet: Der digitale Bon ist erst später abrufbar.'**
  String get kassaReceiptOfflineLater;

  /// Bon-Detail: Überschrift der Zeilen, wie der Beleg erteilt wurde.
  ///
  /// In de, this message translates to:
  /// **'Beleg'**
  String get bonsDeliveryTitle;

  /// Bon-Detail: Der Kundenbon wurde gedruckt (daneben die Zeit).
  ///
  /// In de, this message translates to:
  /// **'Gedruckt'**
  String get bonsDeliveryPrinted;

  /// Bon-Detail: Der QR-Code des digitalen Bons wurde gezeigt (daneben die Zeit).
  ///
  /// In de, this message translates to:
  /// **'Digital angeboten'**
  String get bonsDeliveryDigital;

  /// Zeile in der Karte Einnahmen (Abschluss und Monat): Summe der Zahlungen mit Gutschein. Nur, wenn nicht 0.
  ///
  /// In de, this message translates to:
  /// **'Mit Gutschein bezahlt'**
  String get closeVoucherPaid;

  /// Zeile in der Karte Einnahmen (Abschluss und Monat): Anzahl und Summe der verkauften Gutscheine, mit Minus, weil sie kein Umsatz sind. Nur, wenn nicht 0.
  ///
  /// In de, this message translates to:
  /// **'Gutscheine verkauft'**
  String get closeVoucherSold;

  /// Zeile in der Karte Einnahmen (Abschluss und Monat): Stück und Summe des zurückgegebenen Pfands, mit Minus. Nur, wenn nicht 0.
  ///
  /// In de, this message translates to:
  /// **'Pfand zurück'**
  String get closeDepositReturn;

  /// Steuer-Karte (Abschluss und Monat), unter dem Satz 0 %: der Teil, der verkaufte Gutscheine sind. Nur, wenn nicht 0.
  ///
  /// In de, this message translates to:
  /// **'davon Gutscheine'**
  String get closeTaxVouchers;

  /// Bons: Zahlungsart eines Bons, der (auch) mit Gutschein bezahlt wurde, etwa "Gutschein + Bar".
  ///
  /// In de, this message translates to:
  /// **'Gutschein'**
  String get bonsPaymentVoucher;

  /// Bons: Filter für Bons mit einer Zahlung mit Gutschein.
  ///
  /// In de, this message translates to:
  /// **'Gutschein'**
  String get bonsFilterVoucher;

  /// Bon-Detail einer Auszahlung (Pfand zurück unter 0): so viel ging bar an den Kunden, wie am Papier "Bar ausbezahlt".
  ///
  /// In de, this message translates to:
  /// **'Bar ausbezahlt'**
  String get bonsCashPaidOut;

  /// Bon-Detail: unter einer Zahlung mit Gutschein, was nach diesem Bon am Gutschein bleibt (wie am Papier).
  ///
  /// In de, this message translates to:
  /// **'Restguthaben'**
  String get bonsVoucherLeft;

  /// Übersicht Tische (Restaurant): Taste oben, öffnet die Kassa ohne Tisch (für den Gast an der Tür und alles ohne Bestellung).
  ///
  /// In de, this message translates to:
  /// **'Sofort kassieren'**
  String get tablesInstantSale;

  /// Übersicht Tische: Taste oben, beginnt eine neue Bestellung an der Theke (ohne Tisch, Name "Theke 1", "Theke 2" und so weiter).
  ///
  /// In de, this message translates to:
  /// **'Neue Bestellung Theke'**
  String get tablesNewCounterOrder;

  /// Übersicht Tische: Name eines Tischs auf seiner Kachel, in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Tisch {number}'**
  String tablesTable(int number);

  /// Übersicht Tische: Name einer offenen Bestellung an der Theke auf ihrer Kachel, in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Theke {number}'**
  String tablesCounter(int number);

  /// Kachel eines besetzten Tischs: seit wann die Bestellung offen ist, zum Beispiel "seit 18:42".
  ///
  /// In de, this message translates to:
  /// **'seit {time}'**
  String tablesSince(String time);

  /// Zeichen auf einer Kachel: Es liegen Zeilen an der Bestellung, die noch nicht an die Küche gingen.
  ///
  /// In de, this message translates to:
  /// **'Nicht bestellt'**
  String get tablesNotOrdered;

  /// Zeichen auf einer Kachel: Ein Zettel für die Küche wurde nicht gedruckt (gescheitert, oder unklar nach einem Neustart).
  ///
  /// In de, this message translates to:
  /// **'Küchenbon fehlt'**
  String get tablesKitchenMissing;

  /// Zeile über den Tischen an der Kassa: Ein Bon, den ein Handgerät bar kassiert hat, ist weder gedruckt noch digital gezeigt (der Druck scheiterte, oder die Kassa startete neu). Daneben die Taste "Drucken". {name} ist der Tisch oder die Theke ("Tisch 5").
  ///
  /// In de, this message translates to:
  /// **'Bon {number} für {name} vom Handgerät ist nicht gedruckt.'**
  String tablesHandheldReceiptMissing(int number, String name);

  /// Wie "Bon 1042 für Tisch 5 vom Handgerät ist nicht gedruckt.", wenn die Bestellung zum Bon nicht mehr bekannt ist.
  ///
  /// In de, this message translates to:
  /// **'Bon {number} vom Handgerät ist nicht gedruckt.'**
  String tablesHandheldReceiptMissingPlain(int number);

  /// Zeichen auf einer Kachel: Für die Bestellung wurde eine Zwischenrechnung gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Zwischenrechnung'**
  String get tablesInterim;

  /// Zeichen auf einer Kachel: Eine Kartenzahlung für diese Bestellung läuft oder ist unklar; die Bestellung lässt sich so lange nicht öffnen.
  ///
  /// In de, this message translates to:
  /// **'Kartenzahlung offen'**
  String get tablesCardPending;

  /// Taste im Kopf der Bon-Spalte unter "Sofort kassieren" (Restaurant): zurück zur Übersicht der Tische.
  ///
  /// In de, this message translates to:
  /// **'Tische'**
  String get tablesBackToTables;

  /// Titel der Karte im Abschluss und in der Monatsabrechnung (Restaurant), unter den Summen: offene Bestellungen und was vor der Rechnung storniert wurde. Kein Geld des Tages.
  ///
  /// In de, this message translates to:
  /// **'Bestellungen'**
  String get closeOrders;

  /// Zeile im Abschluss (Restaurant), unter den Summen des Tages: Anzahl und offener Betrag der Bestellungen, die beim Abschließen offen sind. Kein Umsatz. Nur, wenn nicht 0.
  ///
  /// In de, this message translates to:
  /// **'Offene Bestellungen'**
  String get closeOpenOrders;

  /// Satz im Abschluss vor dem Abschließen, unter der Zeile "Offene Bestellungen": Abschließen ist erlaubt, die Bestellungen bleiben offen. count ist die Zahl der offenen Bestellungen.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Bestellung bleibt offen und steht morgen wieder da.} other{{count} Bestellungen bleiben offen und stehen morgen wieder da.}}'**
  String closeOpenOrdersHint(int count);

  /// Zeile im Abschluss und in der Monatsabrechnung (Restaurant): Stück und Summe, die an Bestellungen storniert wurden, bevor ein Bon geschrieben war. Kein Umsatz. Nur, wenn nicht 0.
  ///
  /// In de, this message translates to:
  /// **'Vor der Rechnung storniert'**
  String get closeCancelledBefore;

  /// Bestellung am Bildschirm, rechte Spalte: Überschrift über allem, was schon an die Küche ging (nach Runden). Diese Zeilen lassen sich nicht mehr ändern.
  ///
  /// In de, this message translates to:
  /// **'Bestellt'**
  String get orderOrdered;

  /// Bestellung am Bildschirm, rechte Spalte: Überschrift über den Zeilen, die gerade boniert werden und noch nicht bestellt sind.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get orderNew;

  /// Bestellung am Bildschirm: Kopf einer Runde unter "Bestellt", mit der Uhrzeit, zu der sie bestellt wurde. Ein Tipp darauf bietet "Küchenbon noch einmal" an.
  ///
  /// In de, this message translates to:
  /// **'Runde {round}, {time}'**
  String orderRound(int round, String time);

  /// Große Taste unten in der Bestellung: speichert die Zeilen unter "Neu" als Runde, schickt den Küchenbon und geht zurück zur Übersicht der Tische.
  ///
  /// In de, this message translates to:
  /// **'Bestellen'**
  String get orderPlace;

  /// Große Taste unten in der Bestellung, wenn unter "Neu" nichts liegt und etwas offen ist: weiter zum Bezahlen.
  ///
  /// In de, this message translates to:
  /// **'Zahlen'**
  String get orderPay;

  /// Zeichen an einer bestellten Zeile: so viele Stück davon sind schon bezahlt.
  ///
  /// In de, this message translates to:
  /// **'{count} bezahlt'**
  String orderLinePaid(int count);

  /// Unter der Überschrift "Neu", solange nichts nachboniert ist.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts Neues'**
  String get orderNewEmpty;

  /// Kleine Taste neben der Überschrift "Neu": nimmt alle neuen Zeilen weg (mit Rückgängig). Bestelltes bleibt.
  ///
  /// In de, this message translates to:
  /// **'Leeren'**
  String get orderClearNew;

  /// Hinweis mit Rückgängig, nachdem "Leeren" die Zeilen unter "Neu" weggenommen hat.
  ///
  /// In de, this message translates to:
  /// **'Neue Zeilen entfernt'**
  String get orderNewCleared;

  /// Hinweis oben in der Bestellung: Ein Zettel für die Küche ist gescheitert oder sein Ergebnis ist unklar (nach einem Neustart). name ist der Name der Bestellung, zum Beispiel "Tisch 5".
  ///
  /// In de, this message translates to:
  /// **'Ein Küchenbon für {name} ist nicht gedruckt. Bitte in der Küche nachsehen.'**
  String orderKitchenMissing(String name);

  /// Taste im Hinweis "Küchenbon fehlt" der Bestellung: druckt den Zettel jetzt.
  ///
  /// In de, this message translates to:
  /// **'Drucken'**
  String get orderKitchenPrint;

  /// Taste unter dem Kopf einer Runde: druckt den Küchenbon dieser Runde noch einmal, mit "KOPIE".
  ///
  /// In de, this message translates to:
  /// **'Küchenbon noch einmal'**
  String get orderRoundReprint;

  /// Grund eines Stornos vor der Rechnung: die Zeile war ein Versehen. Steht neben dem durchgestrichenen Stück.
  ///
  /// In de, this message translates to:
  /// **'Falsch boniert'**
  String get orderReasonWrongEntry;

  /// Grund eines Stornos vor der Rechnung: der Gast hat es abbestellt.
  ///
  /// In de, this message translates to:
  /// **'Gast will es nicht mehr'**
  String get orderReasonGuestDeclined;

  /// Grund eines Stornos vor der Rechnung: der Artikel ist ausverkauft.
  ///
  /// In de, this message translates to:
  /// **'Ist aus'**
  String get orderReasonSoldOut;

  /// Grund eines Stornos vor der Rechnung: der Gast hat reklamiert.
  ///
  /// In de, this message translates to:
  /// **'Reklamation'**
  String get orderReasonComplaint;

  /// Grund eines Stornos vor der Rechnung: der Gast ist gegangen, ohne zu zahlen (alles Offene storniert).
  ///
  /// In de, this message translates to:
  /// **'Nicht bezahlt'**
  String get orderReasonNotPaid;

  /// Überschrift des Blatts in der rechten Spalte der Bestellung, das ein Tipp auf eine bestellte Zeile öffnet: Stück davon stornieren, bevor sie bezahlt sind.
  ///
  /// In de, this message translates to:
  /// **'Stornieren'**
  String get orderCancelTitle;

  /// Im Blatt "Stornieren" unter dem Namen der Zeile: so viele Stück davon sind noch offen (nicht bezahlt, nicht storniert). Mehr lässt sich nicht stornieren.
  ///
  /// In de, this message translates to:
  /// **'{count} offen'**
  String orderCancelOpenCount(int count);

  /// Im Blatt "Stornieren": Beschriftung über Minus, Anzahl und Plus. Wie viele Stück der Zeile storniert werden.
  ///
  /// In de, this message translates to:
  /// **'Menge'**
  String get orderCancelQuantity;

  /// Im Blatt "Stornieren": Beschriftung über den großen Tasten mit den Gründen. Ohne Grund geht "Stornieren" nicht.
  ///
  /// In de, this message translates to:
  /// **'Grund'**
  String get orderCancelReason;

  /// Große rote Taste unten im Blatt "Stornieren": storniert die gewählte Menge mit dem Grund. Lässt sich nicht zurücknehmen.
  ///
  /// In de, this message translates to:
  /// **'Stornieren'**
  String get orderCancelConfirm;

  /// Kleine Taste unten im Blatt "Stornieren": für eine Bestellung, die niemand zahlt (der Gast ist gegangen). Führt zu einer Rückfrage.
  ///
  /// In de, this message translates to:
  /// **'Alles Offene stornieren'**
  String get orderCancelAllOpen;

  /// Rückfrage im Blatt "Stornieren" nach "Alles Offene stornieren": count ist die Zahl aller offenen Stück der Bestellung. Danach ist die Bestellung zu Ende und der Tisch frei.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Das offene Stück stornieren?} other{Alle {count} offenen Stück stornieren?}} Das lässt sich nicht zurücknehmen.'**
  String orderCancelAllQuestion(int count);

  /// Zweiter Satz der Rückfrage "Alles Offene stornieren" im Blatt "Stornieren", nur wenn es Zeilen unter "Neu" gibt: count ist die Zahl dieser Zeilen, lines nennt sie ("1 × Cola, 1 × Bowl"). Sie sind noch nicht bestellt und gehen mit der Bestellung verloren.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Dazu fällt 1 Zeile unter Neu weg: {lines}.} other{Dazu fallen {count} Zeilen unter Neu weg: {lines}.}}'**
  String orderCancelAllNew(int count, String lines);

  /// Rote Taste der Rückfrage "Alles Offene stornieren": storniert jedes offene Stück der Bestellung mit dem gewählten Grund.
  ///
  /// In de, this message translates to:
  /// **'Alles stornieren'**
  String get orderCancelAllConfirm;

  /// Taste im Blatt "Stornieren": bei der Rückfrage "Alles Offene" zurück zum Blatt der Zeile; beim Hinweis "Nur Chef" zurück zur Bestellung.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get orderCancelBack;

  /// Hinweis statt des Blatts "Stornieren", wenn in den Einstellungen "Bestelltes stornieren: Nur Chef" steht und eine andere Person angemeldet ist.
  ///
  /// In de, this message translates to:
  /// **'Nur der Chef storniert Bestelltes.'**
  String get orderCancelChefOnly;

  /// Große Taste im Blatt "Zahlen" einer Bestellung: alle offenen Stück kommen auf einen Bon. Daneben steht der offene Betrag.
  ///
  /// In de, this message translates to:
  /// **'Alles'**
  String get orderPayAll;

  /// Kleine Zeile unter "Alles" im Blatt "Zahlen".
  ///
  /// In de, this message translates to:
  /// **'Alles Offene auf einen Bon'**
  String get orderPayAllHint;

  /// Große Taste im Blatt "Zahlen" einer Bestellung: führt zum Aufteilen, jeder Gast zahlt seinen Teil auf einem eigenen Bon.
  ///
  /// In de, this message translates to:
  /// **'Getrennt'**
  String get orderPaySplit;

  /// Kleine Zeile unter "Getrennt" im Blatt "Zahlen".
  ///
  /// In de, this message translates to:
  /// **'Stück für Stück auf mehrere Bons'**
  String get orderPaySplitHint;

  /// Überschrift des Bildschirms zum Aufteilen einer Bestellung, neben dem Namen ("Tisch 5").
  ///
  /// In de, this message translates to:
  /// **'Getrennt zahlen'**
  String get orderSplitTitle;

  /// Überschrift der linken Spalte beim Aufteilen: was noch offen am Tisch liegt. Ein Tipp auf eine Zeile legt ein Stück auf "Diese Rechnung".
  ///
  /// In de, this message translates to:
  /// **'Am Tisch'**
  String get orderSplitTable;

  /// Überschrift der rechten Spalte beim Aufteilen: was der Gast jetzt zahlt. Ein Tipp auf eine Zeile legt ein Stück zurück an den Tisch.
  ///
  /// In de, this message translates to:
  /// **'Diese Rechnung'**
  String get orderSplitBill;

  /// Taste unter "Am Tisch" beim Aufteilen: legt alles, was noch am Tisch liegt, auf "Diese Rechnung".
  ///
  /// In de, this message translates to:
  /// **'Alles'**
  String get orderSplitTakeAll;

  /// Große Taste unter "Diese Rechnung" beim Aufteilen: weiter zum Bezahlen dieser Stück. Gesperrt, solange nichts auf der Rechnung liegt.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get orderSplitContinue;

  /// Taste oben beim Aufteilen: zurück zur Bestellung; die Auswahl ist wieder weg.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get orderSplitBack;

  /// Steht in der Spalte "Am Tisch", wenn dort nichts mehr liegt.
  ///
  /// In de, this message translates to:
  /// **'Alles liegt auf dieser Rechnung.'**
  String get orderSplitTableEmpty;

  /// Steht in der Spalte "Diese Rechnung", solange dort nichts liegt.
  ///
  /// In de, this message translates to:
  /// **'Ein Tipp auf ein Stück am Tisch legt es hierher.'**
  String get orderSplitBillEmpty;

  /// Für Bildschirmleser: eine Zeile beim Aufteilen mit Menge, Namen samt Optionen, Betrag, ihrer Spalte und dem, was ein Tipp tut ("1 mal Huhn Bowl, XXL, 11,90 Euro, Am Tisch, tippen verschiebt auf Diese Rechnung").
  ///
  /// In de, this message translates to:
  /// **'{quantity} mal {details}, {amount} Euro, {column}, tippen verschiebt auf {target}'**
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  );

  /// Taste oben in der Zahl-Ansicht einer Bestellung: zurück zur Bestellung, ohne zu zahlen; ein gewählter Rabatt oder Gutschein ist wieder weg.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get orderPayBack;

  /// Große Taste nach "Bezahlt", wenn an der Bestellung noch etwas offen ist: weiter zum Aufteilen des Rests ("Getrennt").
  ///
  /// In de, this message translates to:
  /// **'Nächste Rechnung'**
  String get orderPayNextBill;

  /// Große Taste nach "Bezahlt", wenn an der Bestellung nichts mehr offen ist: zurück zur Übersicht der Tische.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get orderPayDone;

  /// Kurzer Hinweis, wenn die gewählten Stück beim Bezahlen nicht mehr offen sind (etwa inzwischen storniert). Es ist nichts bezahlt, die Kassa zeigt wieder die Bestellung.
  ///
  /// In de, this message translates to:
  /// **'Diese Bestellung hat sich geändert. Bitte neu wählen.'**
  String get orderPayChanged;

  /// Im Blatt zur unklaren Kartenzahlung einer Bestellung, wenn sich ihr Bon nicht mehr bauen lässt.
  ///
  /// In de, this message translates to:
  /// **'Der Bon lässt sich nicht mehr zusammenstellen. Wähle Nein: {name} bleibt offen und lässt sich neu kassieren. Ist das Geld bei SumUp angekommen, buche es vorher in der SumUp-App zurück.'**
  String unclearOrderUnreadable(String name);

  /// Rückfrage im Blatt zur unklaren Kartenzahlung einer Bestellung, nach "Ja", mit Drucker.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa schreibt den Bon als Kartenzahlung und druckt ihn. Die Stück von {name} sind dann bezahlt.'**
  String unclearOrderEffectPaidPrint(String name);

  /// Rückfrage im Blatt zur unklaren Kartenzahlung einer Bestellung, nach "Ja", ohne Drucker.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa schreibt den Bon als Kartenzahlung. Die Stück von {name} sind dann bezahlt.'**
  String unclearOrderEffectPaid(String name);

  /// Rückfrage im Blatt zur unklaren Kartenzahlung einer Bestellung, nach "Nein": die Stück bleiben offen und lassen sich neu kassieren (nicht "frei": das heißt im Projekt "nichts mehr offen"); nichts kommt auf den Bon von "Sofort kassieren".
  ///
  /// In de, this message translates to:
  /// **'Die Kassa verwirft die Zahlung. {name} bleibt offen und lässt sich neu kassieren; der Bon auf der Kassa bleibt, wie er ist.'**
  String unclearOrderEffectOpen(String name);

  /// Große Taste im Blatt "Mehr" einer Bestellung: druckt am Bondrucker einen Zettel mit allem Offenen und der Summe. Der Zettel ist keine Rechnung.
  ///
  /// In de, this message translates to:
  /// **'Zwischenrechnung'**
  String get orderInterim;

  /// Große Taste im Blatt "Mehr" einer Bestellung und Überschrift des Blatts mit den freien Tischen: die ganze Bestellung an einen anderen, freien Tisch verschieben.
  ///
  /// In de, this message translates to:
  /// **'Tisch wechseln'**
  String get orderMoveTable;

  /// Kurzer Satz unter einer gesperrten Taste im Blatt "Mehr", solange unter "Neu" noch Zeilen liegen, die nicht bestellt sind.
  ///
  /// In de, this message translates to:
  /// **'Zuerst bestellen.'**
  String get orderOrderFirst;

  /// Kurzer Satz unter einer gesperrten Taste im Blatt "Mehr", wenn an der Bestellung noch nichts bestellt ist.
  ///
  /// In de, this message translates to:
  /// **'Nichts offen.'**
  String get orderNothingOpen;

  /// Steht im Blatt "Mehr", solange die Zwischenrechnung am Bondrucker gedruckt wird.
  ///
  /// In de, this message translates to:
  /// **'Zwischenrechnung wird gedruckt …'**
  String get orderInterimPrinting;

  /// Kurzer Hinweis in der Bestellung, nachdem die Zwischenrechnung gedruckt ist.
  ///
  /// In de, this message translates to:
  /// **'Zwischenrechnung gedruckt.'**
  String get orderInterimPrinted;

  /// Im Blatt "Mehr": der Zettel ist gedruckt (beim Gast), aber die Kassa konnte ihn nicht vermerken. Die Kachel zeigt dann kein Zeichen "Zwischenrechnung".
  ///
  /// In de, this message translates to:
  /// **'Die Zwischenrechnung ist gedruckt, steht aber nicht im Protokoll.'**
  String get orderInterimNotRecorded;

  /// Im Blatt "Mehr", wenn die Zwischenrechnung aus einem anderen Grund als dem Drucker nicht gedruckt wurde. Es ist nichts gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Die Zwischenrechnung ging nicht. Bitte noch einmal.'**
  String get orderInterimFailed;

  /// Im Blatt "Tisch wechseln", wenn alle Tische besetzt sind.
  ///
  /// In de, this message translates to:
  /// **'Kein Tisch ist frei.'**
  String get orderMoveNoFreeTable;

  /// Reiter oben im Bereich Bons (Restaurant): die Liste der Bons.
  ///
  /// In de, this message translates to:
  /// **'Bons'**
  String get bonsTabReceipts;

  /// Reiter oben im Bereich Bons (Restaurant): die Bestellungen des offenen Tages und alle noch offenen.
  ///
  /// In de, this message translates to:
  /// **'Bestellungen'**
  String get bonsTabOrders;

  /// Zustand einer Bestellung in der Liste "Bestellungen": es ist noch etwas offen (oder nur ein Entwurf da).
  ///
  /// In de, this message translates to:
  /// **'offen'**
  String get bonsOrderOpen;

  /// Zustand einer Bestellung in der Liste "Bestellungen": zu Ende, mindestens ein Stück bezahlt.
  ///
  /// In de, this message translates to:
  /// **'bezahlt'**
  String get bonsOrderPaid;

  /// Zustand einer Bestellung in der Liste "Bestellungen": zu Ende, nichts bezahlt (alles storniert).
  ///
  /// In de, this message translates to:
  /// **'storniert'**
  String get bonsOrderCancelled;

  /// Leere Liste im Reiter "Bestellungen".
  ///
  /// In de, this message translates to:
  /// **'Heute gibt es noch keine Bestellungen.'**
  String get bonsOrdersNone;

  /// Rechte Spalte im Reiter "Bestellungen", solange keine Bestellung gewählt ist.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf eine Bestellung, um ihr Protokoll zu sehen.'**
  String get bonsOrderNothingSelected;

  /// Protokoll einer Bestellung: die Bestellung wurde geöffnet (erste Runde).
  ///
  /// In de, this message translates to:
  /// **'Geöffnet'**
  String get bonsLogOpened;

  /// Protokoll: eine Runde wurde bestellt. {lines} sind die Zeilen, zum Beispiel "1 × Teigtaschen, 2 × Cola"; die Namen bleiben, wie bestellt.
  ///
  /// In de, this message translates to:
  /// **'Runde {round}: {lines}'**
  String bonsLogRound(int round, String lines);

  /// Protokoll: Bestelltes wurde vor der Rechnung storniert, mit dem Grund, zum Beispiel "Storniert: 1 × Cola, Ist aus".
  ///
  /// In de, this message translates to:
  /// **'Storniert: {lines}, {reason}'**
  String bonsLogCancelled(String lines, String reason);

  /// Protokoll: eine Zwischenrechnung wurde gedruckt, mit der offenen Summe.
  ///
  /// In de, this message translates to:
  /// **'Zwischenrechnung {amount}'**
  String bonsLogInterim(String amount);

  /// Protokoll: Tisch wechseln, zum Beispiel "Tisch 5 ist jetzt Tisch 8".
  ///
  /// In de, this message translates to:
  /// **'{from} ist jetzt {to}'**
  String bonsLogMoved(String from, String to);

  /// Protokoll: Stück wurden mit einem Bon bezahlt; ein Tipp öffnet den Bon.
  ///
  /// In de, this message translates to:
  /// **'Bezahlt mit Bon {number}: {amount}'**
  String bonsLogPaid(int number, String amount);

  /// Protokoll: der Bon einer Zahlung wurde storniert; seine Stück sind wieder offen.
  ///
  /// In de, this message translates to:
  /// **'Bon {number} storniert'**
  String bonsLogPaymentVoided(int number);

  /// Protokoll: die beendete Bestellung ist nach dem Storno eines Bons wieder offen.
  ///
  /// In de, this message translates to:
  /// **'Wieder geöffnet'**
  String get bonsLogReopened;

  /// Protokoll: die Bestellung ist zu Ende (alles bezahlt oder storniert).
  ///
  /// In de, this message translates to:
  /// **'Zu Ende'**
  String get bonsLogClosed;

  /// Protokoll: ein Eintrag, den diese Version der Kassa nicht kennt (aus einer späteren Version).
  ///
  /// In de, this message translates to:
  /// **'Anderer Eintrag'**
  String get bonsLogOther;

  /// Taste über einem Bon, der aus dem Protokoll einer Bestellung geöffnet wurde: zurück zum Protokoll.
  ///
  /// In de, this message translates to:
  /// **'Zurück zum Protokoll'**
  String get bonsLogBack;

  /// Rückfrage vor dem Storno eines Bons aus einer Bestellung: wo seine Zeilen danach wieder offen stehen, zum Beispiel "an Tisch 5".
  ///
  /// In de, this message translates to:
  /// **'Die Zeilen stehen danach wieder offen an {name}.'**
  String bonsVoidReopensAt(String name);

  /// Rückfrage vor dem Storno eines Bons aus einer beendeten Bestellung, deren Tisch inzwischen besetzt ist: die Zeilen kommen an die Theke.
  ///
  /// In de, this message translates to:
  /// **'Die Zeilen stehen danach wieder offen als Bestellung an der Theke.'**
  String get bonsVoidReopensCounter;

  /// Name der Station Bar auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'BAR'**
  String get kitchenStationBar;

  /// Name der Station Schank auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'SCHANK'**
  String get kitchenStationSchank;

  /// Name der Station Grill auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'GRILL'**
  String get kitchenStationGrill;

  /// Name der Station Pizza auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'PIZZA'**
  String get kitchenStationPizza;

  /// Name der Station Sushi auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'SUSHI'**
  String get kitchenStationSushi;

  /// Name der Station Kalte Küche auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'KALTE KÜCHE'**
  String get kitchenStationCold;

  /// Name der Station Dessert auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'DESSERT'**
  String get kitchenStationDessert;

  /// Name der Station Küche 2 auf dem Zettel, in der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'KÜCHE 2'**
  String get kitchenStationKitchen2;

  /// Dicke Überschrift über den Zeilen eines Gangs, der noch wartet, zum Beispiel "2. GANG: WARTEN". In der Sprache der Station, in Großbuchstaben.
  ///
  /// In de, this message translates to:
  /// **'{number}. GANG: WARTEN'**
  String kitchenCourseHold(int number);

  /// Großes Wort auf dem Zettel, wenn ein Gang abgerufen wird ("ABRUF"). In der Sprache der Station, in Großbuchstaben.
  ///
  /// In de, this message translates to:
  /// **'ABRUF'**
  String get kitchenCall;

  /// Nummer des Gangs auf dem Zettel "ABRUF", zum Beispiel "2. Gang". In der Sprache der Station.
  ///
  /// In de, this message translates to:
  /// **'{number}. Gang'**
  String kitchenCourse(int number);

  /// Name der Station Küche an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Küche'**
  String get stationKitchen;

  /// Name der Station Bar an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Bar'**
  String get stationBar;

  /// Name der Station Schank an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Schank'**
  String get stationSchank;

  /// Name der Station Grill an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Grill'**
  String get stationGrill;

  /// Name der Station Pizza an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Pizza'**
  String get stationPizza;

  /// Name der Station Sushi an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Sushi'**
  String get stationSushi;

  /// Name der Station Kalte Küche an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Kalte Küche'**
  String get stationCold;

  /// Name der Station Dessert an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Dessert'**
  String get stationDessert;

  /// Name der Station Küche 2 an der Kassa (Hinweise, Tasten), in der Bediensprache.
  ///
  /// In de, this message translates to:
  /// **'Küche 2'**
  String get stationKitchen2;

  /// Hinweis, wenn der Zettel einer Station einer Bestellung nicht gedruckt ist und es mehr als eine Station gibt, zum Beispiel "Küchenbon fehlt: Bar". station ist der Name der Station oder mehrere, durch Komma getrennt.
  ///
  /// In de, this message translates to:
  /// **'Küchenbon fehlt: {station}'**
  String stationSlipMissing(String station);

  /// Überschrift des Hinweises, wenn der Küchenbon eines Verkaufs nicht gedruckt ist und es mehr als eine Station gibt, zum Beispiel "Küchenbon nicht gedruckt: Bar, Küche". stations sind die Namen der Stationen, durch Komma getrennt.
  ///
  /// In de, this message translates to:
  /// **'Küchenbon nicht gedruckt: {stations}'**
  String stationNotPrinted(String stations);

  /// Satz unter "Küchenbon fehlt: Bar" in der Bestellung, wenn es mehr als eine Station gibt. name ist der Name der Bestellung, zum Beispiel "Tisch 5", station der Name der Station.
  ///
  /// In de, this message translates to:
  /// **'Ein Küchenbon für {name} ist nicht gedruckt. Bitte an der Station {station} nachsehen.'**
  String stationSlipMissingHint(String name, String station);

  /// Taste in der Karte Küche: legt eine weitere Station an.
  ///
  /// In de, this message translates to:
  /// **'Weitere Station'**
  String get stationAdd;

  /// Überschrift des Blattes mit den Namen der Stationen.
  ///
  /// In de, this message translates to:
  /// **'Station'**
  String get stationSheetTitle;

  /// Überschrift über den zwei Tasten "Am Bondrucker" und "Eigener Drucker" im Block einer Station.
  ///
  /// In de, this message translates to:
  /// **'Druckt'**
  String get stationPrints;

  /// Taste im Block einer Station: die Station druckt an einem eigenen Drucker.
  ///
  /// In de, this message translates to:
  /// **'Eigener Drucker'**
  String get stationOwnPrinter;

  /// Hinweis im Block einer Station mit eigenem Drucker, solange kein Drucker gewählt ist.
  ///
  /// In de, this message translates to:
  /// **'Kein Drucker eingerichtet. Von dieser Station kommt kein Küchenbon.'**
  String get stationNoPrinter;

  /// Taste im Block einer Station.
  ///
  /// In de, this message translates to:
  /// **'Station entfernen'**
  String get stationRemove;

  /// Rückfrage vor dem Entfernen einer Station. name ist der Name der Station, zum Beispiel "Bar".
  ///
  /// In de, this message translates to:
  /// **'Station {name} entfernen? Ihre Kategorien gehören danach wieder zur Küche. Küchenbons dieser Station, die noch fehlen, werden ausgeblendet.'**
  String stationRemoveQuestion(String name);

  /// Taste in der Rückfrage: die Station wird entfernt.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get stationRemoveConfirm;

  /// Taste in der Rückfrage: die Station bleibt.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get stationRemoveBack;

  /// Satz statt der Rückfrage, wenn eine Bestellung offen ist. count ist die Zahl der offenen Bestellungen.
  ///
  /// In de, this message translates to:
  /// **'Das geht erst, wenn keine Bestellung mehr offen ist. Offen: {count}.'**
  String stationRemoveBlocked(int count);

  /// Taste bei einer Kategorie: Für sie kommt kein Küchenbon.
  ///
  /// In de, this message translates to:
  /// **'Kein Zettel'**
  String get stationNone;

  /// Überschrift der Liste der Kategorien, sobald es eine weitere Station gibt.
  ///
  /// In de, this message translates to:
  /// **'Station je Kategorie'**
  String get stationCategories;

  /// Schalter in den Einstellungen, Karte "Tische": Gänge beim Bonieren.
  ///
  /// In de, this message translates to:
  /// **'Gänge'**
  String get courseSetting;

  /// Hilfezeile unter dem Schalter "Gänge".
  ///
  /// In de, this message translates to:
  /// **'Vorspeise und Hauptspeise zusammen bestellen. Die Küche wartet auf den Abruf.'**
  String get courseSettingHelp;

  /// Satz unter dem Schalter "Gänge", wenn er nicht ausgeschaltet werden kann, weil an Bestellungen ein Gang wartet. count ist die Zahl dieser Bestellungen.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{An 1 Bestellung wartet noch ein Gang. Zuerst abrufen.} other{An {count} Bestellungen wartet noch ein Gang. Zuerst abrufen.}}'**
  String courseBlocked(int count);

  /// Taste unter den Zeilen von "Neu": setzt eine Trennlinie, danach gehört alles zum nächsten Gang.
  ///
  /// In de, this message translates to:
  /// **'Nächster Gang'**
  String get courseNext;

  /// Name eines Gangs, zum Beispiel "2. Gang" (Trennlinie in "Neu", Marke an bestellten Zeilen). n ist die Nummer.
  ///
  /// In de, this message translates to:
  /// **'{n}. Gang'**
  String courseNumber(int n);

  /// Marke an einer bestellten Zeile, deren Gang noch nicht abgerufen ist, zum Beispiel "wartet · 2. Gang". n ist die Nummer des Gangs.
  ///
  /// In de, this message translates to:
  /// **'wartet · {n}. Gang'**
  String courseWaitingMark(int n);

  /// Beschriftung für Screenreader am "x" der offenen letzten Trennlinie in "Neu".
  ///
  /// In de, this message translates to:
  /// **'Trennlinie entfernen'**
  String get courseRemove;

  /// Große Taste in der Bestellung, wenn ein Gang wartet: ruft den Gang ab, die Küche fängt an. n ist die Nummer des Gangs.
  ///
  /// In de, this message translates to:
  /// **'{n}. Gang abrufen'**
  String courseCall(int n);

  /// Zeichen an der Kachel eines Tisches, an dem ein Gang auf den Abruf wartet. n ist die Nummer des Gangs.
  ///
  /// In de, this message translates to:
  /// **'{n}. Gang wartet'**
  String courseWaiting(int n);

  /// Satz im Protokoll einer Bestellung, wenn ein Gang abgerufen wurde. n ist die Nummer des Gangs.
  ///
  /// In de, this message translates to:
  /// **'{n}. Gang abgerufen'**
  String courseCalledLog(int n);

  /// Satz unter der Taste "Gang abrufen", wenn das Speichern scheitert. Nichts ist abgerufen.
  ///
  /// In de, this message translates to:
  /// **'Der Abruf wurde nicht gespeichert. Bitte noch einmal.'**
  String get courseCallFailed;

  /// Große Taste im Blatt nach einem langen Tipp auf einen Artikel, und Schalter unter "Artikel": sperrt den Artikel für heute.
  ///
  /// In de, this message translates to:
  /// **'Heute ausverkauft'**
  String get soldOutToday;

  /// Große Taste im Blatt eines gesperrten Artikels: hebt die Sperre auf.
  ///
  /// In de, this message translates to:
  /// **'Wieder da'**
  String get soldOutBack;

  /// Steht an der Kachel eines gesperrten Artikels statt des Preises, und in der Zeile unter "Artikel".
  ///
  /// In de, this message translates to:
  /// **'Ausverkauft'**
  String get soldOutLabel;

  /// Schalter im Blatt "Stornieren" unter dem Grund "Ist aus": sperrt den Artikel mit dem Storno für heute.
  ///
  /// In de, this message translates to:
  /// **'Für heute sperren'**
  String get soldOutLockToday;

  /// Satz im Tagesabschluss vor "Jetzt abschließen" (nur wenn es welche gibt). count ist die Zahl der gesperrten Artikel.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{{count} Artikel ist heute ausverkauft und morgen wieder da.}other{{count} Artikel sind heute ausverkauft und morgen wieder da.}}'**
  String soldOutCloseHint(int count);

  /// Hinweis nach einem Storno mit "Für heute sperren", wenn das Sperren nicht gespeichert werden konnte. Der Storno gilt.
  ///
  /// In de, this message translates to:
  /// **'Storniert. Der Artikel ist nicht gesperrt.'**
  String get soldOutLockFailed;

  /// Hinweis im Imbiss über dem Bon, wenn mindestens eine Bestellung offen ist (etwa nach dem Storno eines Bons aus einer Bestellung). count ist die Zahl der offenen Bestellungen.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{{count} Bestellung ist offen} other{{count} Bestellungen sind offen}}'**
  String openOrdersNotice(int count);

  /// Taste im Hinweis über dem Bon im Imbiss: zeigt die offenen Bestellungen.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get openOrdersOpen;

  /// Taste oben in der Übersicht der offenen Bestellungen im Imbiss: zurück zum Bon des Imbiss.
  ///
  /// In de, this message translates to:
  /// **'Zurück zur Kassa'**
  String get openOrdersBack;

  /// Kurzer Satz unten, wenn eine Bestellung zu Ende ist, ohne dass jemand zahlt (Tipp auf die Kachel, an der nichts offen ist, oder ein Abruf, der sie beendet). name ist der Name der Bestellung in der Bediensprache, etwa Tisch 2.
  ///
  /// In de, this message translates to:
  /// **'{name} ist erledigt.'**
  String orderDoneToast(String name);

  /// Titel der Karte Räume in den Einstellungen.
  ///
  /// In de, this message translates to:
  /// **'Räume'**
  String get roomSectionTitle;

  /// Satz in der Karte Räume, solange es keinen Raum gibt.
  ///
  /// In de, this message translates to:
  /// **'Mehrere Räume? Lege den ersten an.'**
  String get roomEmptyHint;

  /// Taste in der Karte Räume: legt einen Raum an.
  ///
  /// In de, this message translates to:
  /// **'Raum hinzufügen'**
  String get roomAdd;

  /// Überschrift des Blattes mit den Namen der Räume.
  ///
  /// In de, this message translates to:
  /// **'Raum'**
  String get roomSheetTitle;

  /// Name des Zählers im Block eines Raums: die Nummer des ersten Tischs.
  ///
  /// In de, this message translates to:
  /// **'Erster Tisch'**
  String get roomFirstTable;

  /// Name des Zählers im Block eines Raums: wie viele Tische der Raum hat.
  ///
  /// In de, this message translates to:
  /// **'Anzahl'**
  String get roomCount;

  /// Zeile im Block eines Raums mit mehreren Tischen. first und last sind die Nummern des ersten und letzten Tischs.
  ///
  /// In de, this message translates to:
  /// **'Tisch {first} bis {last}'**
  String roomRange(int first, int last);

  /// Zeile im Block eines Raums mit einem Tisch. number ist die Nummer des Tischs.
  ///
  /// In de, this message translates to:
  /// **'Tisch {number}'**
  String roomRangeOne(int number);

  /// Taste im Block eines Raums.
  ///
  /// In de, this message translates to:
  /// **'Raum entfernen'**
  String get roomRemove;

  /// Rückfrage vor dem Entfernen eines Raums. name ist der Name des Raums.
  ///
  /// In de, this message translates to:
  /// **'Raum {name} entfernen?'**
  String roomRemoveQuestion(String name);

  /// Taste in der Rückfrage: der Raum wird entfernt.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get roomRemoveConfirm;

  /// Taste in der Rückfrage: der Raum bleibt.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get roomRemoveBack;

  /// Satz statt der Rückfrage, wenn im Raum eine Bestellung offen ist. count ist die Zahl der offenen Bestellungen im Raum.
  ///
  /// In de, this message translates to:
  /// **'Das geht erst, wenn in diesem Raum keine Bestellung mehr offen ist. Offen: {count}.'**
  String roomRemoveBlocked(int count);

  /// Satz in der Karte Tische statt der Zahl der Tische, solange es Räume gibt.
  ///
  /// In de, this message translates to:
  /// **'Die Tische stehen bei den Räumen.'**
  String get roomTablesHint;

  /// Name des Raums Lokal an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Lokal'**
  String get roomNameLokal;

  /// Name des Raums Gastgarten an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Gastgarten'**
  String get roomNameGastgarten;

  /// Name des Raums Terrasse an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Terrasse'**
  String get roomNameTerrasse;

  /// Name des Raums Bar an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Bar'**
  String get roomNameBar;

  /// Name des Raums Saal an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Saal'**
  String get roomNameSaal;

  /// Name des Raums Stüberl an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Stüberl'**
  String get roomNameStueberl;

  /// Name des Raums Wintergarten an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Wintergarten'**
  String get roomNameWintergarten;

  /// Name des Raums Oben an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Oben'**
  String get roomNameOben;

  /// Name des Raums Keller an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Keller'**
  String get roomNameKeller;

  /// Name des Raums Nebenraum an der Kassa (Tasten, Hinweise).
  ///
  /// In de, this message translates to:
  /// **'Nebenraum'**
  String get roomNameNebenraum;

  /// Satz für Vorlese-Hilfen auf der Taste eines Raums in der Übersicht Tische, wenn Tische besetzt sind: Name des Raums und Zahl der besetzten Tische.
  ///
  /// In de, this message translates to:
  /// **'{name}, {count, plural, one{1 Tisch besetzt} other{{count} Tische besetzt}}'**
  String roomTabBusy(String name, int count);

  /// Taste rechts in der Reihe der Räume (nur für den Chef): öffnet das Anordnen der Tische im Plan des gewählten Raums.
  ///
  /// In de, this message translates to:
  /// **'Anordnen'**
  String get planArrange;

  /// Taste oben beim Anordnen: verlässt das Anordnen.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get planArrangeDone;

  /// Satz oben beim Anordnen: wie man einen Tisch in den Plan setzt.
  ///
  /// In de, this message translates to:
  /// **'Tisch antippen, dann den Platz antippen.'**
  String get planArrangeHint;

  /// Kurzer Satz beim Anordnen, wenn der Tisch an der getippten Stelle nicht passt (Rand des Plans oder ein anderer Tisch).
  ///
  /// In de, this message translates to:
  /// **'Hier ist kein Platz.'**
  String get planNoSpace;

  /// Taste beim Anordnen: Form des gewählten Tischs, ein Feld, eckig.
  ///
  /// In de, this message translates to:
  /// **'Quadrat'**
  String get planShapeSquare;

  /// Taste beim Anordnen: Form des gewählten Tischs, ein Feld, rund gezeichnet.
  ///
  /// In de, this message translates to:
  /// **'Rund'**
  String get planShapeRound;

  /// Taste beim Anordnen: Form des gewählten Tischs, zwei Felder breit, eins hoch.
  ///
  /// In de, this message translates to:
  /// **'Quer'**
  String get planShapeWide;

  /// Taste beim Anordnen: Form des gewählten Tischs, ein Feld breit, zwei hoch.
  ///
  /// In de, this message translates to:
  /// **'Hoch'**
  String get planShapeTall;

  /// Taste beim Anordnen: der gewählte Tisch hat keinen Platz mehr und steht wieder in der Reihe unter dem Plan.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Plan nehmen'**
  String get planTakeOut;

  /// Wort für Vorlese-Hilfen beim Anordnen, in eigener Zeile nach dem Namen des gewählten Tischs ("Tisch 5", "gewählt").
  ///
  /// In de, this message translates to:
  /// **'gewählt'**
  String get planSelected;

  /// Text für Vorlese-Hilfen auf einem freien Feld beim Anordnen (ein Tipp setzt den gewählten Tisch dorthin). column und row zählen ab 1 von links oben.
  ///
  /// In de, this message translates to:
  /// **'Spalte {column}, Reihe {row}'**
  String planCell(int column, int row);

  /// Zeile im Detail unter "Artikel" und Titel der Angabe: welche der 14 Allergene der Artikel hat.
  ///
  /// In de, this message translates to:
  /// **'Allergene'**
  String get allergenRowLabel;

  /// Stand eines Artikels, bei dem noch niemand die Allergene erfasst hat (ist etwas anderes als "Keine").
  ///
  /// In de, this message translates to:
  /// **'Nicht erfasst'**
  String get allergenNotRecorded;

  /// Stand eines Artikels, bei dem erfasst ist: keines der 14 Allergene.
  ///
  /// In de, this message translates to:
  /// **'Keine'**
  String get allergenNone;

  /// Taste unten im Blatt der Allergene, wenn mindestens ein Schalter an ist.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get allergenSave;

  /// Taste unten im Blatt der Allergene, wenn kein Schalter an ist: sie speichert "keine", nicht "nicht erfasst".
  ///
  /// In de, this message translates to:
  /// **'Speichern: keine Allergene'**
  String get allergenSaveNone;

  /// Umrandete Taste im Blatt der Allergene, nur wenn beim Artikel schon etwas erfasst ist: setzt ihn zurück auf "Nicht erfasst".
  ///
  /// In de, this message translates to:
  /// **'Wieder auf nicht erfasst'**
  String get allergenReset;

  /// Rückfrage im Blatt der Allergene nach "Wieder auf nicht erfasst": die erfassten Buchstaben werden gelöscht.
  ///
  /// In de, this message translates to:
  /// **'Die erfassten Allergene löschen? Der Artikel steht dann wieder auf „Nicht erfasst“.'**
  String get allergenResetQuestion;

  /// Taste in der Rückfrage des Blatts der Allergene: es ändert sich nichts.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get allergenResetBack;

  /// Rote umrandete Taste in der Rückfrage des Blatts der Allergene: löscht die erfassten Allergene, der Artikel steht wieder auf "Nicht erfasst".
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get allergenResetConfirm;

  /// Vorlese-Text des Zurück-Pfeils oben im Blatt der Allergene; es wird nichts gespeichert.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get allergenBack;

  /// Name des Allergens A (Glutenhaltiges Getreide) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Glutenhaltiges Getreide'**
  String get allergenNameA;

  /// Name des Allergens B (Krebstiere) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Krebstiere'**
  String get allergenNameB;

  /// Name des Allergens C (Ei) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Ei'**
  String get allergenNameC;

  /// Name des Allergens D (Fisch) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Fisch'**
  String get allergenNameD;

  /// Name des Allergens E (Erdnuss) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Erdnuss'**
  String get allergenNameE;

  /// Name des Allergens F (Soja) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Soja'**
  String get allergenNameF;

  /// Name des Allergens G (Milch oder Laktose) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Milch oder Laktose'**
  String get allergenNameG;

  /// Name des Allergens H (Schalenfrüchte) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Schalenfrüchte'**
  String get allergenNameH;

  /// Name des Allergens L (Sellerie) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Sellerie'**
  String get allergenNameL;

  /// Name des Allergens M (Senf) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Senf'**
  String get allergenNameM;

  /// Name des Allergens N (Sesam) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Sesam'**
  String get allergenNameN;

  /// Name des Allergens O (Sulfite) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Sulfite'**
  String get allergenNameO;

  /// Name des Allergens P (Lupinen) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Lupinen'**
  String get allergenNameP;

  /// Name des Allergens R (Weichtiere) in der Bediensprache; der Buchstabe steht in jeder Sprache beim Namen.
  ///
  /// In de, this message translates to:
  /// **'Weichtiere'**
  String get allergenNameR;

  /// Taste oben unter "Artikel": druckt die Allergenliste am Bondrucker (die Liste selbst bleibt immer deutsch).
  ///
  /// In de, this message translates to:
  /// **'Allergenliste drucken'**
  String get allergenPrint;

  /// Kurzer Hinweis unten, nachdem die Allergenliste am Bondrucker gedruckt wurde.
  ///
  /// In de, this message translates to:
  /// **'Allergenliste gedruckt.'**
  String get allergenPrinted;

  /// Satz im Blatt nach einem langen Tipp auf einen Artikel, bei dem erfasst ist: keines der 14 Allergene.
  ///
  /// In de, this message translates to:
  /// **'Keine der 14 Hauptallergene (laut Speisekarte)'**
  String get allergenSoldOutNone;

  /// Satz im Blatt nach einem langen Tipp auf einen Artikel, bei dem noch nichts erfasst ist, während bei anderen Artikeln der Speisekarte schon etwas erfasst ist.
  ///
  /// In de, this message translates to:
  /// **'Allergene nicht erfasst'**
  String get allergenSoldOutUnknown;

  /// Taste in der Drucker-Auswahl einer Station mit "Eigener Drucker" ohne gewählten Drucker: startet die Suche nach Druckern. Sie steht dort, wo sonst die Liste der gefundenen Drucker steht.
  ///
  /// In de, this message translates to:
  /// **'Drucker suchen'**
  String get stationPrinterSearch;

  /// Zeile im Blatt "Mehr" einer Tischbestellung und Überschrift des Blatts mit den Personen: der Tisch geht an eine andere Person.
  ///
  /// In de, this message translates to:
  /// **'Tisch übergeben'**
  String get handOverTable;

  /// Wie "Tisch übergeben", aber für eine Bestellung an der Theke.
  ///
  /// In de, this message translates to:
  /// **'Bestellung übergeben'**
  String get handOverCounter;

  /// Kurzer Satz unter der abgeblendeten Zeile "Tisch übergeben", solange an der Bestellung eine Kartenzahlung offen ist.
  ///
  /// In de, this message translates to:
  /// **'Kartenzahlung offen.'**
  String get handOverLocked;

  /// Kleine Zeile unter dem Namen einer Person im Blatt "Tisch übergeben": diese Person hat die Rechte des Chefs.
  ///
  /// In de, this message translates to:
  /// **'Chef-Rechte'**
  String get handOverChef;

  /// Hinweis unten nach dem Übergeben, mit der Taste "Rückgängig". {name} ist der Tisch oder die Theke ("Tisch 5"), {to} die Person, die sie jetzt hat.
  ///
  /// In de, this message translates to:
  /// **'{name} gehört jetzt {to}.'**
  String handOverDone(String name, String to);

  /// Hinweis im Blatt "Tisch übergeben", wenn die Bestellung inzwischen gesperrt oder zu Ende ist.
  ///
  /// In de, this message translates to:
  /// **'Das ging nicht. Bitte noch einmal ansehen.'**
  String get handOverFailed;

  /// Protokoll: Tisch übergeben, zum Beispiel "Übergeben von Chef an Anna".
  ///
  /// In de, this message translates to:
  /// **'Übergeben von {from} an {to}'**
  String orderLogHandedOver(String from, String to);

  /// Titel der Karte "Mitarbeiter" in den Einstellungen (nur bei "Restaurant").
  ///
  /// In de, this message translates to:
  /// **'Mitarbeiter'**
  String get staffCardTitle;

  /// Zeile der Karte "Mitarbeiter" mit zwei Tasten darunter: "Alle" und "Nur wer zuständig ist".
  ///
  /// In de, this message translates to:
  /// **'Wer darf einen besetzten Tisch öffnen?'**
  String get staffCardAccess;

  /// Taste unter "Wer darf einen besetzten Tisch öffnen?": Mitarbeiter öffnen nur ihre eigenen Tische, der Chef jeden.
  ///
  /// In de, this message translates to:
  /// **'Nur wer zuständig ist'**
  String get staffCardAccessOwn;

  /// Schalter der Karte "Mitarbeiter".
  ///
  /// In de, this message translates to:
  /// **'Nach jeder Bestellung abmelden'**
  String get staffCardLogout;

  /// Kleine Zeile unter dem Schalter "Nach jeder Bestellung abmelden".
  ///
  /// In de, this message translates to:
  /// **'Nach dem Bestellen und nach dem Kassieren fragt die Kassa wieder nach der PIN.'**
  String get staffCardLogoutHelp;

  /// Schalter der Karte "Mitarbeiter": das Trinkgeld, das Gäste mit Karte geben, bekommt die Person am Ende bar aus der Kassa.
  ///
  /// In de, this message translates to:
  /// **'Trinkgeld über Karte wird bar ausbezahlt'**
  String get staffCardTipPayout;

  /// Kleine Zeile unter dem Schalter "Trinkgeld über Karte wird bar ausbezahlt". "Bar abzugeben" ist eine Zeile der Abrechnung einer Person.
  ///
  /// In de, this message translates to:
  /// **'Dann zieht die Abrechnung es von „Bar abzugeben“ ab.'**
  String get staffCardTipPayoutHelp;

  /// Kurzer Hinweis über der Übersicht "Tische", wenn jemand bei "Nur wer zuständig ist" auf einen fremden Tisch tippt. {name} ist der Tisch oder die Theke ("Tisch 5"), {owner} die zuständige Person.
  ///
  /// In de, this message translates to:
  /// **'{name} gehört {owner}.'**
  String tablesNotYours(String name, String owner);

  /// Taste über den Tischen, wenn offene Bestellungen von mindestens zwei Personen da sind: zeigt alle Tische ungedämpft.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get tablesFilterAll;

  /// Taste über den Tischen neben "Alle": dämpft die besetzten Tische und Bestellungen der anderen Personen.
  ///
  /// In de, this message translates to:
  /// **'Meine'**
  String get tablesFilterMine;

  /// Kopf des Blatts mit den Zahlen einer Person für den Geschäftstag.
  ///
  /// In de, this message translates to:
  /// **'Abrechnung'**
  String get settlementTitle;

  /// Taste oben im Bereich "Bons" (nur Restaurant): öffnet das Blatt "Abrechnung" der angemeldeten Person.
  ///
  /// In de, this message translates to:
  /// **'Meine Abrechnung'**
  String get settlementMine;

  /// Zeile im Blatt "Abrechnung" und in der Karte "Mitarbeiter heute": Bar plus Karte plus Gutschein.
  ///
  /// In de, this message translates to:
  /// **'Zusammen'**
  String get settlementTotal;

  /// Zeile im Blatt "Abrechnung": das Trinkgeld der Kartenzahlungen dieser Person.
  ///
  /// In de, this message translates to:
  /// **'Trinkgeld über Karte'**
  String get settlementCardTip;

  /// Zeile im Blatt "Abrechnung": offene Tische dieser Person mit Anzahl und Betrag.
  ///
  /// In de, this message translates to:
  /// **'Noch offen'**
  String get settlementOpen;

  /// Zahl der offenen Tische und Bestellungen einer Person in der Zeile "Noch offen".
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Tisch} other{{count} Tische}}'**
  String settlementOpenTables(int count);

  /// Taste in der Zeile "Noch offen" und Kopf des Blatts mit den Namen: übergibt alle offenen Tische der Person.
  ///
  /// In de, this message translates to:
  /// **'Alle übergeben'**
  String get settlementHandOverAll;

  /// Kurzer Hinweis unten, nachdem die Abrechnung einer Person am Bondrucker gedruckt wurde.
  ///
  /// In de, this message translates to:
  /// **'Abrechnung gedruckt.'**
  String get settlementPrinted;

  /// Große Zeile im Blatt "Abrechnung": der Betrag, den die Person an der Lade abgibt.
  ///
  /// In de, this message translates to:
  /// **'Bar abzugeben'**
  String get settlementCashDue;

  /// Satz unter "Bar abzugeben" im eigenen Blatt, wenn das Trinkgeld über Karte höher ist als Bar. {amount} ist der Betrag mit Euro-Zeichen.
  ///
  /// In de, this message translates to:
  /// **'Du bekommst noch {amount} Trinkgeld.'**
  String settlementTipOwed(String amount);

  /// Wie "Du bekommst noch ...", wenn der Chef das Blatt einer anderen Person ansieht. {name} ist diese Person.
  ///
  /// In de, this message translates to:
  /// **'{name} bekommt noch {amount} Trinkgeld.'**
  String settlementTipOwedFor(String name, String amount);

  /// Titel der Karte im Abschluss (Restaurant, nur Chef): je Person eine Zeile mit "Zusammen".
  ///
  /// In de, this message translates to:
  /// **'Mitarbeiter heute'**
  String get settlementStaffToday;

  /// Hinweis unten nach "Alle übergeben", mit der Taste "Rückgängig". {count} ist die Zahl der übergebenen Tische, {to} die Person, die sie jetzt hat.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Tisch gehört} other{{count} Tische gehören}} jetzt {to}.'**
  String handOverAllDone(int count, String to);

  /// Zusatz hinter dem Hinweis nach "Alle übergeben", wenn Tische wegen einer offenen Kartenzahlung nicht übergeben wurden. {n} ist ihre Zahl.
  ///
  /// In de, this message translates to:
  /// **'{n} nicht: Kartenzahlung offen.'**
  String handOverAllSkipped(int n);

  /// Vierte Taste am ersten Bildschirm einer frischen Installation: macht dieses Gerät (meist ein Telefon) zum Handgerät einer Kassa im WLAN.
  ///
  /// In de, this message translates to:
  /// **'Als Handgerät verbinden'**
  String get setupHandheld;

  /// Kleine Zeile unter "Als Handgerät verbinden" am ersten Bildschirm.
  ///
  /// In de, this message translates to:
  /// **'Mit dem Code von der Kassa'**
  String get setupHandheldHint;

  /// Satz über dem Bild der Kamera beim Scannen am Handgerät. Nennt den Weg an der Kassa zum QR-Code.
  ///
  /// In de, this message translates to:
  /// **'Den Code an der Kassa scannen: Einstellungen, Handgeräte, Handgerät verbinden.'**
  String get handheldScanHint;

  /// Taste unten beim Scannen: zurück zum ersten Bildschirm.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get handheldBack;

  /// Steht über dem Bild der Kamera, während das Handgerät nach dem Scannen die Kassa begrüßt.
  ///
  /// In de, this message translates to:
  /// **'Verbinde …'**
  String get handheldConnecting;

  /// Drei Sekunden nach dem erfolgreichen Scannen. {name} ist der Name des Betriebs an der Kassa ("YICHI"), {number} die Nummer, die die Kassa diesem Handgerät gab.
  ///
  /// In de, this message translates to:
  /// **'Verbunden mit {name}. Dieses Gerät ist Handgerät {number}.'**
  String handheldPaired(String name, int number);

  /// Nach dem Scannen: keine Adresse aus dem Code nimmt an (meist ein anderes WLAN).
  ///
  /// In de, this message translates to:
  /// **'Die Kassa ist in diesem WLAN nicht erreichbar.'**
  String get handheldUnreachable;

  /// Nach dem Scannen: die Kassa schloss ohne Antwort (Code abgelaufen, schon benutzt oder entfernt).
  ///
  /// In de, this message translates to:
  /// **'Der Code gilt nicht mehr. An der Kassa einen neuen Code zeigen.'**
  String get handheldCodeExpired;

  /// Nach dem Scannen: die Kassa hat eine andere Version der App. {version} ist die Version an der Kassa ("1.17.0").
  ///
  /// In de, this message translates to:
  /// **'Dieses Handgerät braucht Version {version}.'**
  String handheldNeedsVersion(String version);

  /// Statt des Bilds der Kamera, wenn die App die Kamera nicht verwenden darf (oder sie nicht startet). "Kassa" ist hier der Name der App.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa darf die Kamera nicht verwenden.'**
  String get handheldCameraDenied;

  /// Taste unter "Die Kassa darf die Kamera nicht verwenden.": startet die Kamera noch einmal.
  ///
  /// In de, this message translates to:
  /// **'Noch einmal'**
  String get handheldCameraRetry;

  /// Taste nach einem gescheiterten Verbinden: zurück zum Bild der Kamera.
  ///
  /// In de, this message translates to:
  /// **'Noch einmal scannen'**
  String get handheldScanAgain;

  /// Name dieses Handgeräts, wie die Kassa es zählt ("Handgerät 2"). Steht am Handgerät unter dem Namen des Betriebs.
  ///
  /// In de, this message translates to:
  /// **'Handgerät {number}'**
  String handheldNumber(int number);

  /// Kleine Zeile mit grünem Punkt am Handgerät: die Verbindung zur Kassa steht. {name} ist der Name des Betriebs ("YICHI").
  ///
  /// In de, this message translates to:
  /// **'Verbunden mit {name}'**
  String linkOnline(String name);

  /// Kleine Zeile am Handgerät, solange es die Kassa begrüßt.
  ///
  /// In de, this message translates to:
  /// **'Verbinde …'**
  String get linkConnecting;

  /// Kleine Zeile mit rotem Punkt am Handgerät: die Verbindung zur Kassa ist weg.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung zur Kassa'**
  String get linkOffline;

  /// Überschrift der Karte in den Einstellungen der Kassa (nur Restaurant, nur Chef), unter der Karte "Mitarbeiter".
  ///
  /// In de, this message translates to:
  /// **'Handgeräte'**
  String get handheldCardTitle;

  /// Satz oben in der Karte "Handgeräte": wozu Handgeräte da sind und dass die Kassa dafür eingeschaltet bleiben muss.
  ///
  /// In de, this message translates to:
  /// **'Kellner bestellen am Tisch mit einem Telefon. Die Kassa muss an sein.'**
  String get handheldCardHelp;

  /// Taste in der Karte "Handgeräte" und Überschrift des Blatts mit dem QR-Code: koppelt ein neues Handgerät.
  ///
  /// In de, this message translates to:
  /// **'Handgerät verbinden'**
  String get handheldCardPair;

  /// Kleine Zeile neben einem grünen Punkt bei einem Handgerät in der Karte "Handgeräte": es ist gerade mit der Kassa verbunden.
  ///
  /// In de, this message translates to:
  /// **'verbunden'**
  String get handheldCardConnected;

  /// Kleine Zeile neben einem grauen Punkt bei einem Handgerät, das gerade nicht verbunden ist. {time} ist die Uhrzeit der Kassa ("19:42").
  ///
  /// In de, this message translates to:
  /// **'zuletzt gesehen um {time}'**
  String handheldCardLastSeen(String time);

  /// Kleine Zeile neben einem grauen Punkt bei einem Handgerät, das noch nie ganz verbunden war.
  ///
  /// In de, this message translates to:
  /// **'nicht verbunden'**
  String get handheldCardNeverSeen;

  /// Rote Zeile in der Karte "Handgeräte", nur wenn die Kassa im WLAN nicht lauschen kann (der Anschluss ist belegt). Daneben die Taste "Noch einmal versuchen".
  ///
  /// In de, this message translates to:
  /// **'Die Kassa kann im WLAN nicht lauschen. Handgeräte verbinden sich gerade nicht.'**
  String get handheldCardListenError;

  /// Taste bei einem Handgerät in der Karte "Handgeräte": sperrt es sofort aus (mit "Rückgängig").
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get handheldCardRemove;

  /// Hinweis unten mit "Rückgängig", nachdem ein Handgerät entfernt wurde. {number} ist seine Nummer.
  ///
  /// In de, this message translates to:
  /// **'Handgerät {number} entfernt.'**
  String handheldCardRemoved(int number);

  /// Hinweis unten, sobald ein neues Handgerät mit dem QR-Code verbunden ist und das Blatt schließt. {number} ist seine Nummer.
  ///
  /// In de, this message translates to:
  /// **'Handgerät {number} ist verbunden.'**
  String handheldCardNowConnected(int number);

  /// Satz im Blatt mit dem QR-Code. "Kassa" ist hier die App am Handgerät; „Als Handgerät verbinden“ ist die Taste am ersten Bildschirm dort (setupHandheld).
  ///
  /// In de, this message translates to:
  /// **'Am Handgerät die Kassa öffnen, „Als Handgerät verbinden“ tippen und diesen Code scannen.'**
  String get handheldPairHint;

  /// Zweiter Satz im Blatt mit dem QR-Code.
  ///
  /// In de, this message translates to:
  /// **'Der Code gilt fünf Minuten und für ein Gerät.'**
  String get handheldPairValid;

  /// Taste unten im Blatt mit dem QR-Code: schließt es; ein Code, mit dem sich noch kein Gerät verbunden hat, gilt danach nicht mehr.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get handheldPairClose;

  /// Im Blatt statt des QR-Codes, wenn die Kassa keine Adresse im WLAN hat.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa ist in keinem WLAN.'**
  String get handheldPairNoWifi;

  /// Im Blatt statt des QR-Codes nach fünf Minuten ohne Verbinden.
  ///
  /// In de, this message translates to:
  /// **'Der Code ist abgelaufen.'**
  String get handheldPairExpired;

  /// Taste im Blatt nach "Der Code ist abgelaufen.": zeigt einen neuen QR-Code.
  ///
  /// In de, this message translates to:
  /// **'Neuer Code'**
  String get handheldPairNewCode;

  /// Im Blatt statt des QR-Codes, wenn die Kassa keinen Code anlegen konnte (Speicher). Darunter "Neuer Code".
  ///
  /// In de, this message translates to:
  /// **'Der Code ließ sich nicht anlegen.'**
  String get handheldPairFailed;

  /// Für den Bildschirmleser: der QR-Code im Blatt "Handgerät verbinden".
  ///
  /// In de, this message translates to:
  /// **'QR-Code zum Verbinden eines Handgeräts'**
  String get handheldPairQr;

  /// Hinweis über den Ziffern der Anmeldung am Handgerät nach fünf falschen PINs. Die Ziffern sind gesperrt; n sind die Sekunden bis zum nächsten Versuch, sie zählen herunter.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, one{Zu viele falsche PINs. Noch 1 Sekunde.} other{Zu viele falsche PINs. Noch {n} Sekunden.}}'**
  String handheldPinPaused(int n);

  /// Taste oben rechts über den Tischen am Handgerät: meldet die Person ab, danach steht wieder die PIN-Eingabe.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get handheldLogout;

  /// Breite Taste mit Plus unter den Tischen am Handgerät: beginnt eine neue Bestellung an der Theke (ohne Tisch).
  ///
  /// In de, this message translates to:
  /// **'Bestellung an der Theke'**
  String get handheldCounterNew;

  /// Zeile über den Tischen am Handgerät, wenn ein Küchenbon an der Kassa nicht gedruckt ist. Daneben die Taste "Drucken". {name} ist der Tisch oder die Theke ("Tisch 5").
  ///
  /// In de, this message translates to:
  /// **'Küchenbon fehlt: {name}'**
  String handheldSlipMissing(String name);

  /// Für den Bildschirmleser: der Punkt mit Zahl an einer Kachel am Handgerät, wenn an diesem Tisch etwas unter "Neu" liegt, das noch nicht bestellt ist.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Artikel unter Neu} other{{count} Artikel unter Neu}}'**
  String handheldNewCount(int count);

  /// Reiter oben in der Bestellung am Handgerät: die Speisekarte zum Tippen (Kategorien und Artikel). "Karte" heißt hier Speisekarte, nicht Kartenzahlung.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get handheldTabMenu;

  /// Reiter oben in der Bestellung am Handgerät: was an diesem Tisch schon bestellt ist; count ist die Zahl der bestellten Stück (ohne Storniertes).
  ///
  /// In de, this message translates to:
  /// **'Bestellt ({count})'**
  String handheldTabOrdered(int count);

  /// Steht auf der Taste "Bestellen" am Handgerät, solange der Auftrag zur Kassa unterwegs ist. Die Taste nimmt dann keinen Tipp.
  ///
  /// In de, this message translates to:
  /// **'Wird gesendet …'**
  String get handheldSending;

  /// Kurzer Satz unten über den Tischen am Handgerät, nachdem die Kassa die Runde gespeichert hat. name ist der Tisch oder die Theke ("Tisch 5", "Theke 3").
  ///
  /// In de, this message translates to:
  /// **'{name}: bestellt.'**
  String handheldPlaced(String name);

  /// Satz unten in der Bestellung am Handgerät: Die Kassa hat "Bestellen" nicht ausgeführt, weil sich ein Preis oder ein Artikel geändert hat. "Neu" zeigt schon die neuen Preise.
  ///
  /// In de, this message translates to:
  /// **'Die Speisekarte hat sich geändert. Bitte ansehen und noch einmal bestellen.'**
  String get handheldRefusedMenuChanged;

  /// Satz unten in der Bestellung am Handgerät: "Bestellen" geht nicht, weil Artikel in "Neu" ausverkauft sind. names sind ihre Namen, mit Komma getrennt.
  ///
  /// In de, this message translates to:
  /// **'Ausverkauft: {names}.'**
  String handheldRefusedSoldOut(String names);

  /// Satz unten in der Bestellung am Handgerät: Artikel sind aus "Neu" gefallen, weil es sie auf der Speisekarte der Kassa nicht mehr gibt. names sind ihre Namen.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr auf der Karte: {names}.'**
  String handheldRefusedNotOnMenu(String names);

  /// Satz unten in der Bestellung am Handgerät: An diesem Tisch läuft an der Kassa gerade eine Kartenzahlung; nichts lässt sich ändern. name ist "Tisch 5" oder "Theke 3".
  ///
  /// In de, this message translates to:
  /// **'An {name} läuft eine Kartenzahlung.'**
  String handheldRefusedLocked(String name);

  /// Satz unten in der Bestellung am Handgerät: Die Bestellung ist an der Kassa inzwischen anders (zum Beispiel schon bezahlt); der Bildschirm zeigt den neuen Stand.
  ///
  /// In de, this message translates to:
  /// **'Der Tisch hat sich geändert.'**
  String get handheldRefusedChanged;

  /// Satz unten in der Bestellung am Handgerät: An der Kassa ging beim Speichern etwas schief; nichts ist gespeichert.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa konnte das nicht speichern. Bitte noch einmal.'**
  String get handheldRefusedFailed;

  /// Satz am Handgerät: Die Kassa führt den Auftrag für diese Person nicht aus (zum Beispiel darf nur der Chef stornieren).
  ///
  /// In de, this message translates to:
  /// **'Das ist nicht erlaubt.'**
  String get handheldRefusedNotAllowed;

  /// Satz am Handgerät: Die Kassa kann nichts drucken, weil kein Bondrucker eingerichtet ist.
  ///
  /// In de, this message translates to:
  /// **'An der Kassa ist kein Bondrucker eingerichtet.'**
  String get handheldRefusedNoPrinter;

  /// Satz am Handgerät: "Bestellen" ohne Zeilen unter "Neu".
  ///
  /// In de, this message translates to:
  /// **'Unter Neu liegt nichts.'**
  String get handheldRefusedNothing;

  /// Hinweis mit "Rückgängig" im Blatt "Neu" am Handgerät, nachdem eine Zeile entfernt wurde. name ist der Artikel.
  ///
  /// In de, this message translates to:
  /// **'{name} entfernt.'**
  String handheldLineRemoved(String name);

  /// Satz am Handgerät nach "Tisch wechseln": An diesem Tisch ist inzwischen eine Bestellung offen. name ist "Tisch 7".
  ///
  /// In de, this message translates to:
  /// **'{name} ist besetzt.'**
  String handheldRefusedTableTaken(String name);

  /// Satz am Handgerät: Ein Auftrag (Stornieren, Gang abrufen, Mehr) bekam keine Antwort, und die Kassa kennt ihn nicht. Der Bildschirm zeigt den Stand der Kassa; nichts wird von selbst noch einmal gesendet.
  ///
  /// In de, this message translates to:
  /// **'Keine Antwort von der Kassa. Der Stand zeigt, was gilt.'**
  String get handheldNoAnswer;

  /// Hinweis am Handgerät nach "Zwischenrechnung": Die Kassa druckt sie an ihrem Bondrucker. name ist "Tisch 5".
  ///
  /// In de, this message translates to:
  /// **'Zwischenrechnung für {name} wird an der Kassa gedruckt.'**
  String handheldInterimSent(String name);

  /// Hinweis am Handgerät (mit Brummen): Der Druck der Zwischenrechnung an der Kassa ist gescheitert. name ist "Tisch 5".
  ///
  /// In de, this message translates to:
  /// **'Zwischenrechnung für {name} wurde nicht gedruckt.'**
  String handheldInterimFailed(String name);

  /// Im Reiter "Bestellt" am Handgerät, solange an diesem Platz nichts bestellt ist.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts bestellt.'**
  String get handheldOrderedEmpty;

  /// Zeile im roten Balken am Handgerät ohne Verbindung: von wann der abgeblendete Stand ist, nach der Uhr der Kassa. {time} ist "19:42".
  ///
  /// In de, this message translates to:
  /// **'Stand von {time}'**
  String handheldStaleAt(String time);

  /// Die gesperrte Taste "Bestellen" am Handgerät ohne Verbindung: "Neu" ist noch nicht an der Kassa. Gesendet wird erst nach einem neuen Tipp, wenn die Verbindung wieder steht.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht in der Küche. Warte auf die Kassa …'**
  String get handheldPlaceWaiting;

  /// Satz über "Bestellen" am Handgerät: "Bestellen" ging hinaus, die Antwort fehlt. Die Runde ist vielleicht schon in der Küche; "Neu" ist gesperrt, bis die Kassa es sagt.
  ///
  /// In de, this message translates to:
  /// **'Ob die Bestellung angekommen ist, zeigt sich, sobald die Kassa antwortet.'**
  String get handheldInDoubt;

  /// Hinweis am Handgerät, nachdem die Kassa gesagt hat, dass ein "Bestellen" ohne Antwort nicht angekommen ist. name ist "Tisch 5". "Bestellen" ist die Taste.
  ///
  /// In de, this message translates to:
  /// **'{name} ist noch nicht bestellt. Bitte noch einmal auf Bestellen tippen.'**
  String handheldNotPlacedYet(String name);

  /// Hinweis am Handgerät nach dem Klären eines alten "Bestellen" ohne Antwort (älter als sechs Stunden): Die Kassa kennt den Auftrag nicht mehr, er kann trotzdem in der Küche sein. "Neu" ist wieder frei. name ist "Tisch 5".
  ///
  /// In de, this message translates to:
  /// **'Bitte an der Kassa nachsehen, ob {name} bestellt ist.'**
  String handheldCheckIfPlaced(String name);

  /// Am Handgerät, wenn niemand angemeldet ist und es die Kassa nach zehn Sekunden Suche im WLAN nicht findet.
  ///
  /// In de, this message translates to:
  /// **'Kassa nicht gefunden. Ist die Kassa an und im selben WLAN?'**
  String get handheldNotFound;

  /// Taste unter "Kassa nicht gefunden.": sucht die Kassa sofort noch einmal im WLAN.
  ///
  /// In de, this message translates to:
  /// **'Noch einmal suchen'**
  String get handheldSearchAgain;

  /// Taste am Handgerät: öffnet die Kamera, um einen neuen Code der Kassa zu scannen. "Neu" am Gerät bleibt.
  ///
  /// In de, this message translates to:
  /// **'Neu scannen'**
  String get handheldRescan;

  /// Am Handgerät, wenn es an der Kassa entfernt wurde (oder die Kassa es nicht mehr kennt). Darunter "Noch einmal versuchen" und "Neu scannen".
  ///
  /// In de, this message translates to:
  /// **'Dieses Handgerät ist an der Kassa nicht mehr angemeldet.'**
  String get handheldRemoved;

  /// Taste am Handgerät (entfernt oder andere Version): versucht sofort noch einmal, die Kassa zu erreichen.
  ///
  /// In de, this message translates to:
  /// **'Noch einmal versuchen'**
  String get handheldTryAgain;

  /// Hinweis an der PIN-Eingabe des Handgeräts, wenn die Kassa die Anmeldung beendet hat (zum Beispiel nach einem Neustart der Kassa).
  ///
  /// In de, this message translates to:
  /// **'Bitte neu anmelden.'**
  String get handheldSignInAgain;

  /// Satz am Handgerät: Die Kassa zählt gerade die Lade (Tagesabschluss) und bucht nichts.
  ///
  /// In de, this message translates to:
  /// **'Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.'**
  String get handheldRefusedCounting;

  /// Satz am Handgerät: Die Summe ist 0 oder darunter; kassiert wird an der Kassa.
  ///
  /// In de, this message translates to:
  /// **'Bitte an der Kassa kassieren.'**
  String get handheldPayAtRegister;

  /// Satz am Handgerät beim Barzahlen: Der Betrag Gegeben liegt unter der Summe.
  ///
  /// In de, this message translates to:
  /// **'Gegeben ist weniger als der Betrag.'**
  String get handheldPayTooLittle;

  /// Zeile über "Zahlen" im Balken der Bestellung am Handgerät, wenn unter "Neu" nichts liegt: daneben der offene Betrag ("Offen · 61,00 €").
  ///
  /// In de, this message translates to:
  /// **'Offen'**
  String get handheldPayOpen;

  /// Am Handgerät beim getrennten Zahlen, am Ende einer Zeile: so viele Stück dieser Zeile liegen auf diesem Bon, von so vielen offenen ("2 von 3"). Ein Tipp darauf nimmt eines zurück.
  ///
  /// In de, this message translates to:
  /// **'{chosen} von {open}'**
  String handheldSplitCount(int chosen, int open);

  /// Am Handgerät beim getrennten Zahlen, über "Weiter": wie viele Stück auf diesem Bon liegen. Daneben steht die Summe ("Dieser Bon: 2 Stück · 18,40 €").
  ///
  /// In de, this message translates to:
  /// **'Dieser Bon: {count, plural, =1{1 Stück} other{{count} Stück}}'**
  String handheldSplitSum(int count);

  /// Für Bildschirmleser: die Zahl "2 von 3" am Handgerät beim getrennten Zahlen; ein Tipp nimmt ein Stück von diesem Bon zurück.
  ///
  /// In de, this message translates to:
  /// **'Ein Stück zurück'**
  String get handheldSplitLess;

  /// Haupttaste "Abschließen" bei "Bar" am Handgerät, solange die Zahlung zur Kassa unterwegs ist.
  ///
  /// In de, this message translates to:
  /// **'Wird gebucht …'**
  String get handheldPayBooking;

  /// Gesperrte Haupttaste "Abschließen" bei "Bar" am Handgerät, solange keine Verbindung zur Kassa besteht.
  ///
  /// In de, this message translates to:
  /// **'Warte auf die Kassa …'**
  String get handheldPayWaiting;

  /// Kleiner Satz über der Haupttaste bei "Bar" am Handgerät: Kartenzahlung geht nur an der Kassa.
  ///
  /// In de, this message translates to:
  /// **'Karte bitte an der Kassa.'**
  String get handheldCardAtRegister;

  /// Bildschirm "Bezahlt" am Handgerät: Die Kassa druckt den Kundenbon.
  ///
  /// In de, this message translates to:
  /// **'Der Bon wird an der Kassa gedruckt.'**
  String get handheldPaidPrinting;

  /// Bildschirm "Bezahlt" am Handgerät bei "Digital, Druck auf Wunsch": Der QR-Code kam nach fünf Sekunden nicht, die Kassa druckt den Bon.
  ///
  /// In de, this message translates to:
  /// **'Kein Internet. Der Bon wird an der Kassa gedruckt.'**
  String get handheldPaidOfflinePrinting;

  /// Bildschirm "Bezahlt" am Handgerät bei "Digital, Druck auf Wunsch": Der QR-Code kam nicht, und der Auftrag zum Drucken ging nicht hinaus (keine Verbindung) oder die Kassa hat abgesagt. Der Bon ist bezahlt; der Kellner druckt ihn an der Kassa.
  ///
  /// In de, this message translates to:
  /// **'Bitte den Bon an der Kassa drucken.'**
  String get handheldPaidPrintAtRegister;

  /// Satz über "Abschließen" bei "Bar" am Handgerät: Der eigene Speicher des Handgeräts ist kaputt oder voll; nichts ist gesendet, nichts gebucht.
  ///
  /// In de, this message translates to:
  /// **'Das Handgerät konnte die Zahlung nicht festhalten. Bitte an der Kassa kassieren.'**
  String get handheldPayNotStored;

  /// Bildschirm "Bezahlt" am Handgerät, unter dem QR-Code des Bons.
  ///
  /// In de, this message translates to:
  /// **'Der Gast scannt den Code.'**
  String get handheldPaidScan;

  /// Kopf des Bildschirms "Bezahlt" am Handgerät: der Tisch oder die Theke und die Nummer des Bons ("Tisch 5 · Bon 1042").
  ///
  /// In de, this message translates to:
  /// **'{name} · Bon {number}'**
  String handheldPaidTitle(String name, int number);

  /// Kurzer Satz unten über den Tischen am Handgerät nach "Fertig" auf "Bezahlt". name ist der Tisch oder die Theke ("Tisch 5").
  ///
  /// In de, this message translates to:
  /// **'{name}: bezahlt.'**
  String handheldPaidDone(String name);

  /// Satz über dem Balken der Bestellung am Handgerät: "Bar abschließen" ging hinaus, die Antwort fehlt. "Zahlen", "Bestellen" und "Neu" sind an dieser Bestellung gesperrt, bis die Kassa es sagt.
  ///
  /// In de, this message translates to:
  /// **'Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet.'**
  String get handheldPayInDoubt;

  /// Zeile über den Tischen am Handgerät: eine Zahlung ist im Zweifel (die Antwort der Kassa fehlt). name ist der Tisch oder die Theke ("Tisch 5").
  ///
  /// In de, this message translates to:
  /// **'{name}: Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet.'**
  String handheldPayLineSent(String name);

  /// Zeile über den Tischen am Handgerät: eine Zahlung im Zweifel ist gebucht. name ist der Tisch oder die Theke, change das Rückgeld ("1,60 €"). Daneben "Beleg zeigen".
  ///
  /// In de, this message translates to:
  /// **'{name}: bezahlt. Rückgeld {change}'**
  String handheldPayLinePaid(String name, String change);

  /// Zeile über den Tischen am Handgerät: die Kassa hat die Zahlung im Zweifel nicht gebucht. "abschließen" meint die Taste "Abschließen" auf "Bar". name ist der Tisch oder die Theke.
  ///
  /// In de, this message translates to:
  /// **'{name} ist noch nicht bezahlt. Bitte noch einmal abschließen.'**
  String handheldPayLineNotPaid(String name);

  /// Zeile über den Tischen am Handgerät: eine Zahlung im Zweifel ist älter als sechs Stunden, und die Kassa kennt sie nicht mehr. name ist der Tisch oder die Theke.
  ///
  /// In de, this message translates to:
  /// **'Bitte an der Kassa nachsehen, ob {name} bezahlt ist.'**
  String handheldPayLineCheck(String name);

  /// Taste in der Zeile "Tisch 5: bezahlt. Rückgeld …" über den Tischen am Handgerät: öffnet "Bezahlt" mit Bon, Rückgeld und Beleg.
  ///
  /// In de, this message translates to:
  /// **'Beleg zeigen'**
  String get handheldPayLineShow;

  /// Taste in der Zeile "… ist noch nicht bezahlt." oder "Bitte an der Kassa nachsehen, …" über den Tischen am Handgerät: die Zeile ist gelesen und geht weg.
  ///
  /// In de, this message translates to:
  /// **'Verstanden'**
  String get handheldPayLineOk;

  /// Taste unter den Zeilen zu Zahlungen über den Tischen am Handgerät, wenn mehr als drei da sind: so viele Zeilen sind noch nicht zu sehen; ein Tipp zeigt alle.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{+ {count} weitere}}'**
  String handheldPayLineMore(int count);

  /// Taste unten in "Meine Abrechnung" am Handgerät: holt die Zahlen noch einmal von der Kassa.
  ///
  /// In de, this message translates to:
  /// **'Neu laden'**
  String get handheldSettlementReload;

  /// Satz in "Meine Abrechnung" am Handgerät, wenn die Kassa beim Öffnen, auf "Neu laden" oder auf "Drucken" nicht geantwortet hat. Unten steht die Taste "Neu laden".
  ///
  /// In de, this message translates to:
  /// **'Keine Antwort von der Kassa.'**
  String get handheldSettlementNoAnswer;

  /// Satz in "Meine Abrechnung" am Handgerät, nachdem "Drucken" getippt wurde und die Kassa den Auftrag angenommen hat.
  ///
  /// In de, this message translates to:
  /// **'Die Abrechnung wird an der Kassa gedruckt.'**
  String get handheldSettlementPrinting;

  /// Version der Imbisskasse ("Kassa Imbiss" ist der Name der App, nicht übersetzen).
  ///
  /// In de, this message translates to:
  /// **'Kassa Imbiss Version {version}'**
  String settingsVersionImbiss(String version);

  /// Version der Gastrokasse ("Kassa Gastro" ist der Name der App, nicht übersetzen).
  ///
  /// In de, this message translates to:
  /// **'Kassa Gastro Version {version}'**
  String settingsVersionGastro(String version);

  /// Bereich Lager (Reiter oben und Titel).
  ///
  /// In de, this message translates to:
  /// **'Lager'**
  String get stockTitle;

  /// Ansicht: alle Waren mit ihrem Bestand.
  ///
  /// In de, this message translates to:
  /// **'Bestand'**
  String get stockViewStock;

  /// Ansicht: Waren, die nachgekauft werden müssen.
  ///
  /// In de, this message translates to:
  /// **'Nachkaufen'**
  String get stockViewShopping;

  /// Ansicht Nachkaufen mit der Zahl der Waren, die unter dem Mindestbestand liegen.
  ///
  /// In de, this message translates to:
  /// **'Nachkaufen ({count})'**
  String stockViewShoppingCount(int count);

  /// Ansicht: welche Waren ein Artikel oder eine Auswahl verbraucht.
  ///
  /// In de, this message translates to:
  /// **'Rezepte'**
  String get stockViewRecipes;

  /// Taste: eine neue Ware (Zutat oder Getränk) im Lager anlegen.
  ///
  /// In de, this message translates to:
  /// **'Neue Ware'**
  String get stockNew;

  /// Überschrift beim Eingeben des Namens einer neuen Ware.
  ///
  /// In de, this message translates to:
  /// **'Name der Ware'**
  String get stockNewTitle;

  /// Taste: weiter zum nächsten Schritt.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get stockNext;

  /// Überschrift: die Einheit, in der die Ware gezählt wird.
  ///
  /// In de, this message translates to:
  /// **'Einheit'**
  String get stockUnitTitle;

  /// Frage beim Anlegen einer Ware.
  ///
  /// In de, this message translates to:
  /// **'Wie wird die Ware gezählt?'**
  String get stockUnitQuestion;

  /// Einheit Stück.
  ///
  /// In de, this message translates to:
  /// **'Stück'**
  String get stockUnitPiece;

  /// Beispiele für Waren, die in Stück gezählt werden.
  ///
  /// In de, this message translates to:
  /// **'Fladenbrot, Dosen, Flaschen'**
  String get stockUnitPieceHelp;

  /// Einheit Kilogramm.
  ///
  /// In de, this message translates to:
  /// **'Kilogramm'**
  String get stockUnitKg;

  /// Beispiele für Waren in Kilogramm; im Rezept steht die Menge in Gramm.
  ///
  /// In de, this message translates to:
  /// **'Fleisch, Salat, Reis (Rezept in g)'**
  String get stockUnitKgHelp;

  /// Einheit Liter.
  ///
  /// In de, this message translates to:
  /// **'Liter'**
  String get stockUnitLiter;

  /// Beispiele für Waren in Liter; im Rezept steht die Menge in Milliliter.
  ///
  /// In de, this message translates to:
  /// **'Soße, Öl (Rezept in ml)'**
  String get stockUnitLiterHelp;

  /// Kurzes Zeichen für Stück hinter einer Zahl, z. B. "24 Stk.".
  ///
  /// In de, this message translates to:
  /// **'Stk.'**
  String get stockSymbolPiece;

  /// Lager ist noch leer.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Waren'**
  String get stockEmptyTitle;

  /// Erklärung, wenn das Lager leer ist.
  ///
  /// In de, this message translates to:
  /// **'Lege Zutaten und Getränke an. Jeder Verkauf zieht sie dann nach Rezept ab.'**
  String get stockEmptyBody;

  /// Schild: Bestand ist null oder weniger.
  ///
  /// In de, this message translates to:
  /// **'Leer'**
  String get stockStatusEmpty;

  /// Schild: Bestand liegt unter dem Mindestbestand.
  ///
  /// In de, this message translates to:
  /// **'Nachkaufen'**
  String get stockStatusLow;

  /// Taste: eine Lieferung buchen (Bestand kommt dazu).
  ///
  /// In de, this message translates to:
  /// **'Lieferung'**
  String get stockDelivery;

  /// Taste: gezählten Bestand eintragen.
  ///
  /// In de, this message translates to:
  /// **'Gezählt'**
  String get stockCounted;

  /// Taste: Verlust buchen (weggeworfen, verdorben).
  ///
  /// In de, this message translates to:
  /// **'Weggeworfen'**
  String get stockWaste;

  /// Frage beim Eintragen einer Lieferung.
  ///
  /// In de, this message translates to:
  /// **'Wie viel kam dazu?'**
  String get stockEntryDelivery;

  /// Frage beim Zählen des Bestands.
  ///
  /// In de, this message translates to:
  /// **'Wie viel ist da?'**
  String get stockEntryCount;

  /// Frage beim Buchen eines Verlusts.
  ///
  /// In de, this message translates to:
  /// **'Wie viel ist weg?'**
  String get stockEntryWaste;

  /// Hinweis beim Zählen: so viel zeigt die Kassa bisher an.
  ///
  /// In de, this message translates to:
  /// **'Bisher: {amount}'**
  String stockCountHelp(String amount);

  /// Grenze: darunter kommt die Ware auf die Einkaufsliste.
  ///
  /// In de, this message translates to:
  /// **'Mindestbestand'**
  String get stockMin;

  /// Erklärung zum Mindestbestand.
  ///
  /// In de, this message translates to:
  /// **'Liegt der Bestand darunter, kommt die Ware auf die Einkaufsliste.'**
  String get stockMinHelp;

  /// Menge, bis zu der nachgekauft wird.
  ///
  /// In de, this message translates to:
  /// **'Auffüllen bis'**
  String get stockTarget;

  /// Erklärung zu Auffüllen bis.
  ///
  /// In de, this message translates to:
  /// **'So viel soll nach dem Einkauf da sein. Ohne Angabe: das Doppelte vom Mindestbestand.'**
  String get stockTargetHelp;

  /// Gebinde: so viel kommt in einer Packung oder Kiste.
  ///
  /// In de, this message translates to:
  /// **'Gebinde'**
  String get stockPack;

  /// Erklärung zum Gebinde.
  ///
  /// In de, this message translates to:
  /// **'So viel ist in einer Kiste oder Packung. Die Einkaufsliste rundet auf ganze Gebinde auf.'**
  String get stockPackHelp;

  /// Wert ist nicht festgelegt.
  ///
  /// In de, this message translates to:
  /// **'Nicht gesetzt'**
  String get stockNotSet;

  /// Hinweis: nach der ersten Buchung lässt sich die Einheit nicht mehr ändern.
  ///
  /// In de, this message translates to:
  /// **'Die Einheit lässt sich nach der ersten Buchung nicht mehr ändern.'**
  String get stockUnitLocked;

  /// Überschrift: in welchen Artikeln und Auswahlen die Ware steckt.
  ///
  /// In de, this message translates to:
  /// **'Verwendet in'**
  String get stockUsedIn;

  /// Die Ware steckt noch in keinem Rezept.
  ///
  /// In de, this message translates to:
  /// **'Noch in keinem Rezept.'**
  String get stockUsedNowhere;

  /// Taste: Ware aus dem Lager entfernen.
  ///
  /// In de, this message translates to:
  /// **'Ware entfernen'**
  String get stockRemove;

  /// Meldung nach dem Entfernen einer Ware (mit Rückgängig).
  ///
  /// In de, this message translates to:
  /// **'{name} entfernt.'**
  String stockRemoved(String name);

  /// Taste und Überschrift: Namen der Ware ändern.
  ///
  /// In de, this message translates to:
  /// **'Name ändern'**
  String get stockRename;

  /// Meldung nach einer Lieferung (mit Rückgängig).
  ///
  /// In de, this message translates to:
  /// **'{name}: {amount} geliefert.'**
  String stockDeliveredToast(String name, String amount);

  /// Meldung nach dem Zählen (mit Rückgängig).
  ///
  /// In de, this message translates to:
  /// **'{name}: {amount} gezählt.'**
  String stockCountedToast(String name, String amount);

  /// Meldung nach einem Verlust (mit Rückgängig).
  ///
  /// In de, this message translates to:
  /// **'{name}: {amount} weggeworfen.'**
  String stockWasteToast(String name, String amount);

  /// Einkaufsliste ist leer.
  ///
  /// In de, this message translates to:
  /// **'Alles da.'**
  String get stockShoppingEmpty;

  /// Erklärung bei leerer Einkaufsliste.
  ///
  /// In de, this message translates to:
  /// **'Nichts liegt unter dem Mindestbestand.'**
  String get stockShoppingEmptyBody;

  /// Zeile auf der Einkaufsliste: aktueller Bestand.
  ///
  /// In de, this message translates to:
  /// **'Bestand {amount}'**
  String stockShoppingStock(String amount);

  /// Zeile auf der Einkaufsliste: so viel kaufen.
  ///
  /// In de, this message translates to:
  /// **'Kaufen: {amount}'**
  String stockShoppingBuy(String amount);

  /// Auf der Einkaufsliste: es ist kein Mindestbestand oder Gebinde gesetzt.
  ///
  /// In de, this message translates to:
  /// **'Menge festlegen'**
  String get stockShoppingNoAmount;

  /// Taste auf der Einkaufsliste: der Einkauf ist da, Menge wird dazugebucht.
  ///
  /// In de, this message translates to:
  /// **'Geliefert'**
  String get stockDelivered;

  /// Taste: Einkaufsliste am Bondrucker drucken.
  ///
  /// In de, this message translates to:
  /// **'Einkaufsliste drucken'**
  String get stockPrint;

  /// Meldung: Einkaufsliste wurde gedruckt.
  ///
  /// In de, this message translates to:
  /// **'Einkaufsliste gedruckt.'**
  String get stockPrinted;

  /// Eintrag in der Leiste: Auswahl und Extras (Optionen) statt einer Kategorie.
  ///
  /// In de, this message translates to:
  /// **'Auswahl'**
  String get stockRecipeOptions;

  /// Artikel ohne Rezept.
  ///
  /// In de, this message translates to:
  /// **'Kein Rezept'**
  String get stockRecipeNone;

  /// Diese Kategorie hat keine Einträge.
  ///
  /// In de, this message translates to:
  /// **'Nichts hier'**
  String get stockRecipeNothing;

  /// Erklärung bei leerer Kategorie in den Rezepten.
  ///
  /// In de, this message translates to:
  /// **'Artikel legst du im Bereich Artikel an.'**
  String get stockRecipeNothingBody;

  /// Taste: der Artikel ist selbst eine Ware (Getränk), jedes verkaufte Stück zieht 1 Stück ab.
  ///
  /// In de, this message translates to:
  /// **'Zählt sich selbst'**
  String get stockCountSelf;

  /// Erklärung zu Zählt sich selbst.
  ///
  /// In de, this message translates to:
  /// **'Für Getränke: jedes verkaufte Stück zieht 1 Stück ab.'**
  String get stockCountSelfHelp;

  /// Taste: alle Artikel dieser Kategorie ohne Rezept zählen sich selbst (Zahl der Artikel).
  ///
  /// In de, this message translates to:
  /// **'Ganze Kategorie zählt sich selbst ({count})'**
  String stockCountSelfCategory(int count);

  /// Meldung: so viele Waren wurden für Zählt sich selbst angelegt.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Ware angelegt.} other{{count} Waren angelegt.}}'**
  String stockCountSelfDone(int count);

  /// Erklärung über dem Rezept eines Artikels.
  ///
  /// In de, this message translates to:
  /// **'Wird bei jedem Verkauf abgezogen.'**
  String get stockRecipeItemHint;

  /// Erklärung über dem Rezept einer Auswahl (Option).
  ///
  /// In de, this message translates to:
  /// **'Wird abgezogen, wenn diese Auswahl gewählt ist.'**
  String get stockRecipeOptionHint;

  /// Taste: eine Ware zum Rezept hinzufügen.
  ///
  /// In de, this message translates to:
  /// **'Zutat hinzufügen'**
  String get stockAddIngredient;

  /// Überschrift: Ware für das Rezept wählen.
  ///
  /// In de, this message translates to:
  /// **'Welche Ware?'**
  String get stockPickTitle;

  /// Alle Waren stecken schon im Rezept.
  ///
  /// In de, this message translates to:
  /// **'Alle Waren sind schon im Rezept.'**
  String get stockPickEmpty;

  /// Frage: wie viel von der Ware braucht eine Portion dieses Artikels.
  ///
  /// In de, this message translates to:
  /// **'Menge je Portion von {name}'**
  String stockEntryRecipe(String name);

  /// Taste (für Vorlesen): Zutat aus dem Rezept entfernen.
  ///
  /// In de, this message translates to:
  /// **'{name} entfernen'**
  String stockIngredientRemove(String name);

  /// Meldung nach dem Entfernen einer Zutat (mit Rückgängig).
  ///
  /// In de, this message translates to:
  /// **'{name} aus dem Rezept entfernt.'**
  String stockIngredientRemoved(String name);
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'hi',
    'hr',
    'sr',
    'tr',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return L10nAr();
    case 'de':
      return L10nDe();
    case 'en':
      return L10nEn();
    case 'hi':
      return L10nHi();
    case 'hr':
      return L10nHr();
    case 'sr':
      return L10nSr();
    case 'tr':
      return L10nTr();
    case 'zh':
      return L10nZh();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
