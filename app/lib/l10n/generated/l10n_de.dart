// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class L10nDe extends L10n {
  L10nDe([String locale = 'de']) : super(locale);

  @override
  String get languageSectionTitle => 'Sprache';

  @override
  String get languageSheetTitle => 'Sprache';

  @override
  String get languageChangeLabel => 'Sprache ändern';

  @override
  String get loginTitle => 'PIN eingeben';

  @override
  String get loginHint => 'Jede Person hat ihre eigene PIN';

  @override
  String get loginWrongPin => 'Diese PIN kennt die Kassa nicht.';

  @override
  String get loginFailed => 'Das hat nicht geklappt. Bitte nochmal versuchen.';

  @override
  String loginDigitsEntered(int filled) {
    return '$filled von 4 Ziffern eingegeben';
  }

  @override
  String get shellTabKassa => 'Kassa';

  @override
  String get shellTabBons => 'Bons';

  @override
  String get shellTabOverview => 'Übersicht';

  @override
  String get shellTabItems => 'Artikel';

  @override
  String get shellTabClose => 'Abschluss';

  @override
  String get shellOffline => 'Kein Internet. Bar bonieren geht weiter.';

  @override
  String shellSwitchStaff(String name) {
    return 'Mitarbeiter wechseln, angemeldet: $name';
  }

  @override
  String get shellSettings => 'Einstellungen';

  @override
  String get uiUndo => 'Rückgängig';

  @override
  String get uiKeypadComma => 'Komma';

  @override
  String get uiKeypadDot => 'Punkt';

  @override
  String get uiKeypadDelete => 'Letzte Ziffer löschen';

  @override
  String get uiReceiptQr => 'QR-Code des Bons';

  @override
  String get uiListSeparator => ', ';

  @override
  String kassaItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Artikel',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name, $items';
  }

  @override
  String get kassaFavorites => 'Favoriten';

  @override
  String get kassaWithImages => 'Mit Bildern';

  @override
  String get kassaCompact => 'Kompakt';

  @override
  String get kassaPlusDeposit => '+ Pfand';

  @override
  String get kassaNotForSale => 'Nicht im Verkauf';

  @override
  String kassaOnReceipt(int count) {
    return '$count auf dem Bon';
  }

  @override
  String get kassaTagVegan => 'VEGAN';

  @override
  String get kassaTagSpicy => 'SCHARF';

  @override
  String kassaOneLess(String name) {
    return 'Eins weniger: $name';
  }

  @override
  String kassaOneMore(String name) {
    return 'Eins mehr: $name';
  }

  @override
  String get kassaReceipt => 'Bon';

  @override
  String get kassaClearCart => 'Bon leeren';

  @override
  String get kassaCartCleared => 'Bon geleert';

  @override
  String get kassaEmptyTitle => 'Noch nichts boniert';

  @override
  String get kassaEmptyHint =>
      'Tippe links auf einen Artikel. Jeder Tipp legt ihn einmal auf den Bon.';

  @override
  String get kassaTotal => 'Summe';

  @override
  String kassaDepositIncluded(String amount) {
    return 'davon Pfand $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return 'inkl. $amount MwSt';
  }

  @override
  String get kassaCash => 'Bar';

  @override
  String get kassaCard => 'Karte';

  @override
  String get kassaCardNotSetUp => 'nicht eingerichtet';

  @override
  String get kassaCardLoggedOut => 'nicht angemeldet';

  @override
  String get kassaCardNoInternet => 'kein Internet';

  @override
  String kassaCardFrom(String amount) {
    return 'ab $amount';
  }

  @override
  String get kassaCancel => 'Abbrechen';

  @override
  String get kassaAddToReceipt => 'Auf den Bon';

  @override
  String kassaStillToChoose(String groups) {
    return 'Noch wählen: $groups';
  }

  @override
  String get kassaPickOne => 'eine Wahl';

  @override
  String get kassaAtMostOne => 'höchstens eine';

  @override
  String kassaAtLeast(int min) {
    return 'mindestens $min';
  }

  @override
  String kassaUpTo(int max) {
    return 'bis zu $max';
  }

  @override
  String get kassaPleaseChoose => 'Bitte wählen';

  @override
  String kassaChosenCount(int count) {
    return '$count gewählt';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name, gewählt';
  }

  @override
  String get kassaPayCashTitle => 'Bar bezahlen';

  @override
  String get kassaBackToReceipt => 'Zurück zum Bon';

  @override
  String get kassaAmountDue => 'Zu zahlen';

  @override
  String get kassaGiven => 'Gegeben';

  @override
  String get kassaExact => 'Passend';

  @override
  String get kassaOtherAmount => 'Anderer Betrag';

  @override
  String get kassaShowSuggestions => 'Vorschläge zeigen';

  @override
  String get kassaStillMissing => 'Fehlt noch';

  @override
  String get kassaChange => 'Rückgeld';

  @override
  String get kassaSaveFailed =>
      'Der Bon konnte nicht gespeichert werden. Bitte noch einmal.';

  @override
  String get kassaFinish => 'Abschließen';

  @override
  String get kassaFinishAndPrint => 'Abschließen und Bon drucken';

  @override
  String get kassaWaitingForCard => 'Warte auf Karte';

  @override
  String get kassaCardHint => 'Der Kunde hält Karte oder Handy an das Gerät.';

  @override
  String get kassaPaid => 'Bezahlt';

  @override
  String kassaReceiptNumber(int number) {
    return 'Bon Nr. $number';
  }

  @override
  String get kassaPaidExact => 'Passend bezahlt';

  @override
  String get kassaGiveChange => 'Rückgeld geben';

  @override
  String get kassaGiveChangeFromDrawer => 'Rückgeld aus der Lade geben';

  @override
  String get kassaPaidByCard => 'Mit Karte bezahlt';

  @override
  String get kassaNextCustomer => 'Nächster Kunde';

  @override
  String get kassaPrinting => 'Bon wird gedruckt …';

  @override
  String get kassaPrinted => 'Bon gedruckt';

  @override
  String get kassaPrintAgain => 'Nochmal drucken';

  @override
  String get cardAlreadyRunning => 'Es läuft schon eine Kartenzahlung.';

  @override
  String get cardEmptyReceipt => 'Der Bon ist leer.';

  @override
  String cardMinimum(String amount) {
    return 'Kartenzahlung geht erst ab $amount.';
  }

  @override
  String get cardNotStarted =>
      'Die Kartenzahlung konnte nicht gestartet werden.';

  @override
  String get cardDeclined => 'Die Kartenzahlung wurde nicht abgeschlossen.';

  @override
  String get cardCancelled => 'Kartenzahlung abgebrochen.';

  @override
  String get cardNoInternet =>
      'Kein Internet. Kartenzahlung geht gerade nicht.';

  @override
  String get cardNotLoggedIn =>
      'SumUp ist nicht angemeldet. Bitte in den Einstellungen anmelden.';

  @override
  String get cardNoReader =>
      'Kein Kartenleser verbunden. Bitte in den Einstellungen verbinden.';

  @override
  String get cardPermission =>
      'Kassa braucht die Erlaubnis für Bluetooth und Standort.';

  @override
  String get cardFailed => 'Die Kartenzahlung hat nicht geklappt.';

  @override
  String cardFailedDetail(String detail) {
    return 'Die Kartenzahlung hat nicht geklappt. ($detail)';
  }

  @override
  String get printNotSetUp => 'Kein Bondrucker eingerichtet.';

  @override
  String get printUnreachable =>
      'Drucker nicht bereit. Ist er eingeschaltet und verbunden?';

  @override
  String get printNoPermission =>
      'Kassa darf den Drucker nicht verwenden. Bitte die Erlaubnis geben.';

  @override
  String get printPaperOut => 'Drucker nicht bereit. Das Papier ist leer.';

  @override
  String get printCoverOpen => 'Drucker nicht bereit. Der Deckel ist offen.';

  @override
  String get printTimeout => 'Drucker nicht bereit. Er antwortet nicht.';

  @override
  String outageTitle(String since) {
    return 'Signatur ausgefallen seit $since';
  }

  @override
  String get outageSellOn => 'Du kannst normal weiterverkaufen.';

  @override
  String get outageKeepsWorking =>
      'Die Kassa läuft weiter. Bitte dem Chef Bescheid geben.';

  @override
  String get outageRejected =>
      'A-Trust hat die Zugangsdaten abgelehnt. Bitte den Chef holen.';

  @override
  String get outageNotYet => 'Geht noch nicht.';

  @override
  String get outageBack => 'Die Signatur geht wieder.';

  @override
  String get outageRetry => 'Nochmal prüfen';

  @override
  String get outageRepin => 'PIN neu eingeben';

  @override
  String get unclearTitle => 'War diese Kartenzahlung erfolgreich?';

  @override
  String unclearStarted(String time, String name) {
    return 'Gestartet um $time von $name';
  }

  @override
  String unclearMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'und $count weitere',
    );
    return '$_temp0';
  }

  @override
  String unclearNoAnswer(String amount, String time) {
    return 'Die Kassa hat von SumUp keine Antwort bekommen. Schau in der SumUp-App unter Verkäufe nach, ob $amount um $time angekommen ist.';
  }

  @override
  String get unclearUnreadable =>
      'Der Bon lässt sich nicht mehr zusammenstellen, weil sich die Speisekarte geändert hat. Wähle Nein. Ist das Geld bei SumUp angekommen, buche es in der SumUp-App zurück und kassiere neu.';

  @override
  String get unclearFailed => 'Das hat nicht geklappt. Bitte noch einmal.';

  @override
  String get unclearYes => 'Ja, ist angekommen';

  @override
  String get unclearNo => 'Nein, nicht angekommen';

  @override
  String get unclearEffectPaidPrint =>
      'Die Kassa schreibt den Bon als Kartenzahlung und druckt ihn.';

  @override
  String get unclearEffectPaid =>
      'Die Kassa schreibt den Bon als Kartenzahlung.';

  @override
  String get unclearEffectRestore =>
      'Die Kassa verwirft die Zahlung und legt die Artikel wieder auf den Bon.';

  @override
  String get unclearEffectDiscard =>
      'Die Kassa verwirft die Zahlung. Der Bon auf der Kassa bleibt, wie er ist.';

  @override
  String get unclearConfirm => 'Bestätigen';

  @override
  String get unclearBack => 'Zurück';

  @override
  String get dateMonthJanuary => 'Jänner';

  @override
  String get dateMonthFebruary => 'Februar';

  @override
  String get dateMonthMarch => 'März';

  @override
  String get dateMonthApril => 'April';

  @override
  String get dateMonthMay => 'Mai';

  @override
  String get dateMonthJune => 'Juni';

  @override
  String get dateMonthJuly => 'Juli';

  @override
  String get dateMonthAugust => 'August';

  @override
  String get dateMonthSeptember => 'September';

  @override
  String get dateMonthOctober => 'Oktober';

  @override
  String get dateMonthNovember => 'November';

  @override
  String get dateMonthDecember => 'Dezember';

  @override
  String get dateWeekdayMonday => 'Montag';

  @override
  String get dateWeekdayTuesday => 'Dienstag';

  @override
  String get dateWeekdayWednesday => 'Mittwoch';

  @override
  String get dateWeekdayThursday => 'Donnerstag';

  @override
  String get dateWeekdayFriday => 'Freitag';

  @override
  String get dateWeekdaySaturday => 'Samstag';

  @override
  String get dateWeekdaySunday => 'Sonntag';

  @override
  String get dateWeekdayShortMonday => 'Mo.';

  @override
  String get dateWeekdayShortTuesday => 'Di.';

  @override
  String get dateWeekdayShortWednesday => 'Mi.';

  @override
  String get dateWeekdayShortThursday => 'Do.';

  @override
  String get dateWeekdayShortFriday => 'Fr.';

  @override
  String get dateWeekdayShortSaturday => 'Sa.';

  @override
  String get dateWeekdayShortSunday => 'So.';

  @override
  String dateWeekdayDayMonth(String weekday, int day, String month) {
    return '$weekday, $day. $month';
  }

  @override
  String get bonsTitle => 'Bons';

  @override
  String bonsToday(String day) {
    return 'Heute, $day';
  }

  @override
  String bonsDayLabel(String weekday, int day, String month) {
    return '$weekday $day. $month';
  }

  @override
  String get bonsChooseDay => 'Tag wählen';

  @override
  String get bonsNoneThatDay => 'An diesem Tag gibt es keine Bons.';

  @override
  String get bonsNoneToday => 'Heute gibt es noch keine Bons.';

  @override
  String get bonsNoneForFilter => 'Keine Bons mit diesem Filter.';

  @override
  String get bonsFilterAll => 'Alle';

  @override
  String get bonsCash => 'Bar';

  @override
  String get bonsCard => 'Karte';

  @override
  String get bonsCashAndCard => 'Bar + Karte';

  @override
  String get bonsVoided => 'Storniert';

  @override
  String get bonsVoidReceipt => 'Storno';

  @override
  String get bonsKindStart => 'Startbeleg';

  @override
  String get bonsKindMonth => 'Monatsbeleg';

  @override
  String get bonsKindYear => 'Jahresbeleg';

  @override
  String get bonsKindZero => 'Nullbeleg';

  @override
  String get bonsKindCollective => 'Sammelbeleg';

  @override
  String get bonsKindClosing => 'Schlussbeleg';

  @override
  String bonsNumberShort(int number) {
    return 'Nr. $number';
  }

  @override
  String get bonsPrint => 'Drucken';

  @override
  String get bonsVoid => 'Stornieren';

  @override
  String get bonsNothingSelected => 'Tippe auf einen Bon, um ihn anzusehen.';

  @override
  String bonsTime(String time) {
    return '$time Uhr';
  }

  @override
  String get bonsDeposit => 'Pfand';

  @override
  String bonsTaxRate(int percent) {
    return '$percent % MwSt';
  }

  @override
  String get bonsPayment => 'Zahlung';

  @override
  String bonsVoidOf(String number) {
    return 'Storno zu Bon Nr. $number';
  }

  @override
  String bonsVoidedBy(String name) {
    return 'Storniert von $name';
  }

  @override
  String bonsCreatedBy(String name) {
    return 'Erstellt von $name';
  }

  @override
  String bonsRungUpBy(String name) {
    return 'Boniert von $name';
  }

  @override
  String get bonsVoidedNotCounted =>
      'Storniert. Dieser Bon zählt nicht zum Umsatz.';

  @override
  String bonsVoidedByNotCounted(String name) {
    return 'Storniert von $name. Dieser Bon zählt nicht zum Umsatz.';
  }

  @override
  String bonsCashBoxId(String id) {
    return 'Kassen-ID $id';
  }

  @override
  String get bonsTestReceipt => 'Testbon';

  @override
  String get bonsDeviceFailed => 'Sicherheitseinrichtung ausgefallen';

  @override
  String get bonsOutageTitle => 'Ausfall der Sicherheitseinrichtung';

  @override
  String bonsOutageStart(String number, String time) {
    return 'Beginn: Bon Nr. $number, $time';
  }

  @override
  String bonsOutageEnd(String number, String time) {
    return 'Ende: Bon Nr. $number, $time';
  }

  @override
  String bonsOutageCount(String count) {
    return 'Bons ohne Signatur: $count';
  }

  @override
  String get bonsProbeSignature => 'Testbon mit Probe-Signatur.';

  @override
  String get bonsQrOnPaper => 'Der QR-Code steht auch am gedruckten Bon.';

  @override
  String get bonsVoidFailed =>
      'Der Storno konnte nicht gespeichert werden. Bitte noch einmal.';

  @override
  String get bonsVoidOlderThanProbe =>
      'Dieser Bon ist älter als die Probe-Signatur und kann nicht storniert werden.';

  @override
  String get bonsVoidFromTestTime =>
      'Dieser Bon stammt aus der Testzeit und kann nicht storniert werden.';

  @override
  String bonsVoidQuestion(int number) {
    return 'Bon Nr. $number wirklich stornieren?';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return 'Du gibst $amount bar zurück.';
  }

  @override
  String get bonsVoidCardHint =>
      'Das Geld geht nicht von selbst zurück. Bitte die Zahlung in der SumUp-App rückbuchen.';

  @override
  String get bonsVoidConfirmCard =>
      'Stornieren, Rückbuchung mache ich in SumUp';

  @override
  String get bonsVoidConfirm => 'Ja, stornieren';

  @override
  String get itemsTitle => 'Artikel';

  @override
  String get itemsWithChoice => 'Mit Auswahl';

  @override
  String itemsPlusDeposit(String amount) {
    return 'plus $amount Pfand';
  }

  @override
  String get itemsColumnItem => 'Artikel';

  @override
  String get itemsPrice => 'Preis';

  @override
  String get itemsFavorite => 'Favorit';

  @override
  String get itemsInSale => 'Im Verkauf';

  @override
  String itemsFavoriteRemove(String name) {
    return '$name aus den Favoriten nehmen';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return '$name zu den Favoriten';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name im Verkauf';
  }

  @override
  String get itemsChangePrice => 'Preis ändern';

  @override
  String itemsDepositToggle(String amount) {
    return 'Pfand $amount';
  }

  @override
  String get itemsVegan => 'Vegan';

  @override
  String get itemsSpicy => 'Scharf';

  @override
  String get itemsTaxRate => 'Steuersatz';

  @override
  String get itemsChoiceWhenRinging => 'Auswahl beim Bonieren';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups.';
  }

  @override
  String get itemsWriteFailed =>
      'Das hat nicht geklappt. Bitte nochmal versuchen.';

  @override
  String itemsNewPrice(String amount) {
    return 'Neuer Preis, bisher $amount';
  }

  @override
  String get itemsApply => 'Übernehmen';

  @override
  String get itemsNewItem => 'Neuer Artikel';

  @override
  String get itemsNewCategory => 'Kategorie';

  @override
  String get itemsEditCategory => 'Kategorie bearbeiten';

  @override
  String get itemsName => 'Name';

  @override
  String get itemsSave => 'Speichern';

  @override
  String get itemsCreate => 'Anlegen';

  @override
  String get itemsNext => 'Weiter';

  @override
  String get itemsChangeName => 'Name ändern';

  @override
  String get itemsCategory => 'Kategorie';

  @override
  String get itemsRemove => 'Artikel entfernen';

  @override
  String itemsRemoved(String name) {
    return '$name entfernt';
  }

  @override
  String itemsRemovedList(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Entfernte Artikel ($count)',
      one: 'Entfernter Artikel (1)',
    );
    return '$_temp0';
  }

  @override
  String get itemsRestore => 'Zurückholen';

  @override
  String get itemsMoveTitle => 'In welche Kategorie?';

  @override
  String get categorySheetNewTitle => 'Neue Kategorie';

  @override
  String get categorySheetEditTitle => 'Kategorie bearbeiten';

  @override
  String get categoryTicketTo => 'Bon geht an';

  @override
  String get categoryTicketToHint =>
      'Gilt für diese Kassa. Ändern geht auch in den Einstellungen unter Küche.';

  @override
  String get categoryRemove => 'Kategorie entfernen';

  @override
  String categoryRemoveBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Darin stehen noch $count Artikel. Entfernen geht erst, wenn die Kategorie leer ist.',
      one: 'Darin steht noch 1 Artikel. Entfernen geht erst, wenn die Kategorie leer ist.',
    );
    return '$_temp0';
  }

  @override
  String categoryRemoved(String name) {
    return '$name entfernt';
  }

  @override
  String get overviewTitle => 'Übersicht';

  @override
  String get overviewRangeToday => 'Heute';

  @override
  String get overviewRange7 => '7 Tage';

  @override
  String get overviewRange30 => '30 Tage';

  @override
  String get overviewLast7 => 'Letzte 7 Tage';

  @override
  String get overviewLast30 => 'Letzte 30 Tage';

  @override
  String overviewHourRange(int from, int to) {
    return '$from bis $to Uhr';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return 'Gleich wie letzten $weekday';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return '$percent % mehr als letzten $weekday';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return '$percent % weniger als letzten $weekday';
  }

  @override
  String overviewSameAsDaysBefore(int days) {
    return 'Gleich wie in den $days Tagen davor';
  }

  @override
  String overviewMoreThanDaysBefore(int percent, int days) {
    return '$percent % mehr als in den $days Tagen davor';
  }

  @override
  String overviewLessThanDaysBefore(int percent, int days) {
    return '$percent % weniger als in den $days Tagen davor';
  }

  @override
  String get overviewRevenue => 'Umsatz';

  @override
  String get overviewReceipts => 'Bons';

  @override
  String get overviewPerReceipt => 'Pro Bon';

  @override
  String get overviewVoids => 'Stornos';

  @override
  String get overviewPerHour => 'Umsatz pro Stunde';

  @override
  String get overviewPerDay => 'Umsatz pro Tag';

  @override
  String get overviewNoneInRange => 'Noch keine Bons in diesem Zeitraum.';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label, $amount';
  }

  @override
  String get overviewLoadFailed => 'Die Zahlen konnten nicht geladen werden.';

  @override
  String get overviewRetry => 'Nochmal versuchen';

  @override
  String get overviewPayments => 'Zahlungsarten';

  @override
  String get overviewNoReceipts => 'Noch keine Bons.';

  @override
  String get overviewTopItems => 'Meistverkauft';

  @override
  String get overviewByCategory => 'Nach Kategorie';

  @override
  String closeClockTime(String time) {
    return '$time Uhr';
  }

  @override
  String closeBonCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted Bons',
      one: '1 Bon',
    );
    return '$_temp0';
  }

  @override
  String get closeReasonBank => 'Bank';

  @override
  String get closeReasonPurchase => 'Einkauf';

  @override
  String get closeReasonChange => 'Wechselgeld';

  @override
  String get closeReasonOther => 'Sonstiges';

  @override
  String get closeCashIn => 'Bargeld einlegen';

  @override
  String get closeCashOut => 'Bargeld entnehmen';

  @override
  String get closeCloseSheet => 'Schließen';

  @override
  String get closeAmount => 'Betrag';

  @override
  String get closeReason => 'Grund';

  @override
  String get closeSaveCashIn => 'Einlage speichern';

  @override
  String get closeSaveCashOut => 'Entnahme speichern';

  @override
  String get closeFloatTitle => 'Wechselgeld';

  @override
  String get closeFloatQuestionDrawer =>
      'Wie viel Wechselgeld war am Morgen in der Lade?';

  @override
  String get closeFloatQuestion => 'Wie viel Wechselgeld war am Morgen da?';

  @override
  String get closeSaveFloat => 'Wechselgeld speichern';

  @override
  String get closeNothingTyped => 'Noch nichts eingetippt';

  @override
  String get closeExact => 'Stimmt genau';

  @override
  String get closeMissing => 'Es fehlen';

  @override
  String get closeTooMuchDrawer => 'Zu viel in der Lade';

  @override
  String get closeTooMuchCash => 'Zu viel Bargeld';

  @override
  String get closeCountDrawer => 'Geldlade zählen';

  @override
  String get closeCountCash => 'Bargeld zählen';

  @override
  String closeStep(int step, int total) {
    return 'Schritt $step von $total';
  }

  @override
  String get closeExpectedDrawer => 'Soll in der Lade';

  @override
  String get closeExpectedCash => 'Soll in bar';

  @override
  String get closeCounted => 'Gezählt';

  @override
  String get closeNext => 'Weiter';

  @override
  String get closeLeaveInDrawer => 'In der Lade lassen';

  @override
  String get closeFloatForTomorrow => 'Wechselgeld für morgen';

  @override
  String get closeDifferenceToExpected => 'Unterschied zum Soll';

  @override
  String get closeLeaveQuestionDrawer =>
      'Wie viel bleibt als Wechselgeld in der Lade?';

  @override
  String get closeLeaveQuestion => 'Wie viel bleibt als Wechselgeld?';

  @override
  String get closeMoreThanCounted =>
      'Mehr als gezählt kann nicht in der Lade bleiben.';

  @override
  String get closeYouTakeOut => 'Du nimmst heraus';

  @override
  String get closeBack => 'Zurück';

  @override
  String get closeCloseDay => 'Tag abschließen';

  @override
  String get closeDayClosed => 'Tag abgeschlossen';

  @override
  String get closeDayIsClosed => 'Der Tag ist abgeschlossen.';

  @override
  String get closeNoOpenDay => 'Es gibt keinen offenen Tag.';

  @override
  String get closeNextDayStarts =>
      'Der nächste Tag beginnt mit dem ersten Bon.';

  @override
  String closeTakenOut(String amount) {
    return 'Entnommen: $amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return 'Morgen liegen $amount Wechselgeld in der Lade.';
  }

  @override
  String closeTomorrow(String amount) {
    return 'Morgen sind $amount Wechselgeld da.';
  }

  @override
  String closeClosedBy(String name, String time) {
    return 'Abgeschlossen von $name um $time';
  }

  @override
  String get closePrintReport => 'Bericht drucken';

  @override
  String get closeToKassa => 'Zur Kassa';

  @override
  String get closeReportPrinted => 'Bericht gedruckt.';

  @override
  String get closeTitle => 'Tagesabschluss';

  @override
  String get closeDay => 'Tag';

  @override
  String get closeMonth => 'Monat';

  @override
  String get closePastDays => 'Frühere Tage';

  @override
  String get closePastDaysNone => 'Es gibt noch keinen abgeschlossenen Tag.';

  @override
  String get closePastDaysMore => 'Ältere Tage zeigen';

  @override
  String get closeClosedPill => 'Abgeschlossen';

  @override
  String get closeLoadFailed =>
      'Das hat nicht geklappt. Bitte den Bereich nochmal öffnen.';

  @override
  String get closeDrawer => 'Geldlade';

  @override
  String get closeCash => 'Bargeld';

  @override
  String get closeFloatMorning => 'Wechselgeld am Morgen';

  @override
  String get closeStillOpen => 'Noch offen';

  @override
  String get closeCashTakings => 'Bar-Einnahmen';

  @override
  String closeDeposited(String reason) {
    return 'Eingelegt: $reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return 'Entnommen: $reason';
  }

  @override
  String get closeDifference => 'Unterschied';

  @override
  String get closeIncome => 'Einnahmen';

  @override
  String get closeTotal => 'Gesamt';

  @override
  String get closeTax => 'Steuer';

  @override
  String get closeRevenue => 'Umsatz';

  @override
  String get closeOfWhichVat => 'davon MwSt';

  @override
  String closeVatRate(int percent) {
    return 'MwSt $percent %';
  }

  @override
  String get closeDepositNoVat => 'Pfand, ohne MwSt';

  @override
  String get closeForgotten => 'Der letzte Tag ist noch nicht abgeschlossen.';

  @override
  String get closeNow => 'Jetzt abschließen';

  @override
  String get dateMonthShortJanuary => 'Jän';

  @override
  String get dateMonthShortFebruary => 'Feb';

  @override
  String get dateMonthShortMarch => 'März';

  @override
  String get dateMonthShortApril => 'Apr';

  @override
  String get dateMonthShortMay => 'Mai';

  @override
  String get dateMonthShortJune => 'Juni';

  @override
  String get dateMonthShortJuly => 'Juli';

  @override
  String get dateMonthShortAugust => 'Aug';

  @override
  String get dateMonthShortSeptember => 'Sep';

  @override
  String get dateMonthShortOctober => 'Okt';

  @override
  String get dateMonthShortNovember => 'Nov';

  @override
  String get dateMonthShortDecember => 'Dez';

  @override
  String closeMonthYear(String month, int year) {
    return '$month $year';
  }

  @override
  String closePeriodSameYear(String from, String to, int year) {
    return '$from bis $to $year';
  }

  @override
  String closePeriodTwoYears(String from, String to) {
    return '$from bis $to';
  }

  @override
  String closePeriodDates(String from, String to) {
    return '$from bis $to';
  }

  @override
  String get closeMonthlyReport => 'Monatsabrechnung';

  @override
  String get closeReport => 'Abrechnung';

  @override
  String get closePeriod => 'Zeitraum';

  @override
  String closeFirstMonthlyReport(String date) {
    return 'Die erste Monatsabrechnung gibt es ab $date.';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$day. $month';
  }

  @override
  String get closeNoReceiptsInPeriod =>
      'In diesem Zeitraum gibt es keine Bons.';

  @override
  String get closeRangeHint => 'Ersten Monat antippen, dann den letzten.';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return '$month geht ab $date, wenn der Monat vorbei ist.';
  }

  @override
  String get closeTestMode => 'Testbetrieb';

  @override
  String get closePeriodPrinted => 'Abrechnung gedruckt.';

  @override
  String get closeSignatureYear => 'Jahresbeleg der Signatur';

  @override
  String get closeSignatureMonth => 'Monatsbeleg der Signatur';

  @override
  String get closeSignatureComes => 'Kommt von selbst mit dem nächsten Bon.';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return 'Erstellt am $date um $time, Bon Nr. $number';
  }

  @override
  String get closePrint => 'Drucken';

  @override
  String get closeDays => 'Tage';

  @override
  String get closeMonths => 'Monate';

  @override
  String get closeScreenOnly => 'nur am Bildschirm, nicht am Zettel';

  @override
  String get closeAlsoOnPaper => 'stehen auch am Zettel';

  @override
  String get closeOneMonth => 'Ein Monat';

  @override
  String get closeFromTo => 'Von bis';

  @override
  String get closeYearBefore => 'Jahr davor';

  @override
  String get closeYearAfter => 'Jahr danach';

  @override
  String get closeNoPrinter => 'Kein Drucker eingerichtet.';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String settingsRegisterAt(String business) {
    return 'Kassa 1 bei $business';
  }

  @override
  String get settingsDevices => 'Geräte an dieser Kassa';

  @override
  String get settingsDrawer => 'Geldlade';

  @override
  String get settingsDrawerHelp => 'Ausschalten, wenn es keine Geldlade gibt.';

  @override
  String get settingsDeviceTest => 'Geräte testen';

  @override
  String get settingsDeviceTestHelp => 'Testdruck, Lade öffnen.';

  @override
  String get settingsDisplay => 'Anzeige';

  @override
  String get settingsImages => 'Artikel mit Bildern';

  @override
  String get settingsImagesHelp => 'Große Tasten mit Foto.';

  @override
  String get settingsView => 'Ansicht';

  @override
  String get settingsViewHelp =>
      'Dunkel ist angenehmer am Abend und in dunklen Räumen.';

  @override
  String get settingsThemeSystem => 'Wie das Tablet';

  @override
  String get settingsThemeLight => 'Hell';

  @override
  String get settingsThemeDark => 'Dunkel';

  @override
  String get settingsRegister => 'Kassa';

  @override
  String get settingsVoidChef => 'Storno nur durch den Chef';

  @override
  String get settingsVoidChefHelp =>
      'Mitarbeiter können Bons dann nicht stornieren.';

  @override
  String get settingsPayments => 'Zahlen';

  @override
  String get settingsSplitPayment => 'Teil bar, Rest Karte';

  @override
  String get settingsCardTip => 'Trinkgeld bei Kartenzahlung';

  @override
  String get settingsDiscount => 'Rabatt';

  @override
  String get settingsOpenAmount => 'Freier Betrag';

  @override
  String get settingsAccessOff => 'Aus';

  @override
  String get settingsAccessAll => 'Alle';

  @override
  String get settingsAccessChef => 'Nur Chef';

  @override
  String get settingsKind => 'Art der Kassa';

  @override
  String get settingsKindImbiss => 'Imbiss';

  @override
  String get settingsKindImbissHelp => 'Bonieren und sofort kassieren';

  @override
  String get settingsKindRestaurant => 'Restaurant';

  @override
  String get settingsKindRestaurantHelp => 'Tische und offene Bestellungen';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bestellungen sind offen. Zuerst bezahlen oder stornieren.',
      one: '1 Bestellung ist offen. Zuerst bezahlen oder stornieren.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked =>
      'Restaurant ist ein eigenes Angebot. Frag deinen Anbieter.';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Dein Angebot ist Imbiss. Die Kassa stellt auf Imbiss um, sobald die $count offenen Bestellungen bezahlt oder storniert sind.',
      one: 'Dein Angebot ist Imbiss. Die Kassa stellt auf Imbiss um, sobald die offene Bestellung bezahlt oder storniert ist.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant =>
      'Dein Angebot ist Restaurant. Eine einzelne Kassa kannst du auf Imbiss stellen, zum Beispiel an der Abholtheke.';

  @override
  String get settingsTables => 'Tische';

  @override
  String get settingsTableCount => 'Anzahl Tische';

  @override
  String get settingsOrderCancel => 'Bestelltes stornieren';

  @override
  String get settingsDepositReturn => 'Pfand zurück';

  @override
  String get settingsVoucher => 'Gutschein';

  @override
  String get settingsVoucherInfo => 'Wertgutscheine verkaufen und einlösen';

  @override
  String get settingsInvoice => 'Rechnung an Firma';

  @override
  String get settingsInvoiceInfo =>
      'Bon mit Name und Adresse des Kunden drucken';

  @override
  String get settingsReceiptTitle => 'Kundenbon';

  @override
  String get settingsReceiptAlways => 'Immer drucken';

  @override
  String get settingsReceiptAlwaysInfo => 'Nach jedem Verkauf, wie bisher';

  @override
  String get settingsReceiptBoth => 'Drucken und digital';

  @override
  String get settingsReceiptBothInfo =>
      'Drucken und zusätzlich den QR-Code zeigen';

  @override
  String get settingsReceiptDigital => 'Digital und Druck auf Wunsch';

  @override
  String get settingsReceiptDigitalInfo =>
      'QR-Code zeigen, drucken nur auf Tipp';

  @override
  String get settingsReceiptNeedsServer =>
      'Geht nur, wenn die Kassa mit dem Server verbunden ist.';

  @override
  String get settingsReceiptQrHint =>
      'Der Kunde muss den QR-Code am Bildschirm sehen können.';

  @override
  String settingsVersion(String version) {
    return 'Kassa Version $version';
  }

  @override
  String get kitchenTitle => 'KÜCHE';

  @override
  String get kitchenVoided => 'STORNO';

  @override
  String get kitchenCopy => 'KOPIE';

  @override
  String get kitchenSample => 'PROBE';

  @override
  String kitchenTable(int number) {
    return 'Tisch $number';
  }

  @override
  String kitchenCounter(int number) {
    return 'Theke $number';
  }

  @override
  String kitchenMovedTo(String from, String to) {
    return '$from ist jetzt $to';
  }

  @override
  String get settingsKitchen => 'Küche';

  @override
  String get settingsKitchenMode => 'Küchenbon';

  @override
  String get settingsKitchenOff => 'Aus';

  @override
  String get settingsKitchenAtReceiptPrinter => 'Am Bondrucker';

  @override
  String get settingsKitchenAtKitchenPrinter => 'Am Küchendrucker';

  @override
  String get settingsKitchenLanguage => 'Sprache am Küchenbon';

  @override
  String get settingsKitchenNoPrinter =>
      'Kein Küchendrucker eingerichtet. Es kommt kein Küchenbon.';

  @override
  String get settingsKitchenCategories => 'Kategorien für die Küche';

  @override
  String get settingsKitchenCategoryOn => 'kommen auf den Küchenbon';

  @override
  String get settingsKitchenCategoryOff => 'kommen nicht auf den Küchenbon';

  @override
  String get settingsKitchenPreview => 'Vorschau';

  @override
  String get settingsKitchenSample => 'Probe drucken';

  @override
  String get settingsKitchenSamplePrinting => 'Druckt …';

  @override
  String get settingsKitchenSamplePrinted => 'Probe gedruckt.';

  @override
  String get kassaKitchenNotPrinted => 'Küchenbon nicht gedruckt';

  @override
  String get kassaKitchenPrint => 'Küchenbon drucken';

  @override
  String get kassaKitchenPrinting => 'Küchenbon wird gedruckt …';

  @override
  String get kassaKitchenPrinted => 'Küchenbon gedruckt.';

  @override
  String get bonsKitchenNothing => 'Auf diesem Bon ist nichts für die Küche.';

  @override
  String get settingsKitchenNoReceiptPrinter =>
      'Kein Bondrucker eingerichtet. Es kommt kein Küchenbon.';

  @override
  String kassaKitchenLateMore(int count) {
    return 'Weitere Küchenbons nicht gedruckt: $count';
  }

  @override
  String get kassaKitchenDismiss => 'Ausblenden';

  @override
  String get tipGuestPays => 'Gast zahlt';

  @override
  String get tipTip => 'Trinkgeld';

  @override
  String get tipNone => 'Ohne Trinkgeld';

  @override
  String tipToTerminal(String amount) {
    return 'Zum Terminal $amount';
  }

  @override
  String tipConfirm(String amount) {
    return 'Trinkgeld $amount?';
  }

  @override
  String get tipConfirmYes => 'Ja, stimmt';

  @override
  String get tipConfirmNo => 'Ändern';

  @override
  String get tipTooLow => 'Der Betrag ist kleiner als die Summe.';

  @override
  String kassaTipDone(String amount) {
    return 'davon Trinkgeld $amount';
  }

  @override
  String unclearTip(String amount) {
    return 'Davon Trinkgeld $amount';
  }

  @override
  String get closeReasonTip => 'Trinkgeld';

  @override
  String get splitWhole => 'Ganzer Betrag';

  @override
  String get splitPart => 'Teil bar';

  @override
  String get splitCashPart => 'Bar-Teil';

  @override
  String get splitRest => 'Rest mit Karte';

  @override
  String splitGo(String amount) {
    return 'Weiter zur Karte $amount';
  }

  @override
  String get splitNeedCash => 'Bar-Teil eingeben.';

  @override
  String splitRestTooSmall(String amount) {
    return 'Rest mit Karte mindestens $amount.';
  }

  @override
  String splitCardFailed(String amount) {
    return 'Karte nicht bezahlt. $amount bar zurückgeben oder noch einmal versuchen.';
  }

  @override
  String kassaCashPartDone(String amount) {
    return 'Bar-Teil $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return 'Bar-Teil $amount ist schon kassiert.';
  }

  @override
  String unclearReturnCash(String amount) {
    return '$amount bar zurückgeben.';
  }

  @override
  String bonsVoidMixedCash(String amount) {
    return '$amount bar zurückgeben.';
  }

  @override
  String bonsVoidCardBack(String amount) {
    return '$amount bei SumUp zurückbuchen.';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return '$amount bei SumUp zurückbuchen, davon $tip Trinkgeld.';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return 'Du bekommst $amount bar zurück.';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return 'Der Gutschein $code bekommt $amount zurück.';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return 'Der Gutschein $code gilt danach nicht mehr. Bitte den Abschnitt zurücknehmen.';
  }

  @override
  String get discountTitle => 'Rabatt';

  @override
  String discountOn(String what) {
    return 'Rabatt auf: $what';
  }

  @override
  String get discountWholeReceipt => 'ganzer Bon';

  @override
  String get discountReason => 'Grund';

  @override
  String get discountReasonRegular => 'Stammgast';

  @override
  String get discountReasonStaff => 'Mitarbeiter';

  @override
  String get discountReasonComplaint => 'Reklamation';

  @override
  String get discountReasonPromotion => 'Aktion';

  @override
  String get discountReasonInvitation => 'Einladung';

  @override
  String get discountHeight => 'Höhe';

  @override
  String get discountAmount => 'Betrag';

  @override
  String get discountNew => 'Neu';

  @override
  String get discountRemove => 'Entfernen';

  @override
  String get discountApply => 'Übernehmen';

  @override
  String get discountLineHint =>
      'Für eine einzelne Zeile die Zeile im Bon antippen.';

  @override
  String discountRowPercent(int percent, String reason) {
    return '−$percent % $reason';
  }

  @override
  String discountRowAmount(String reason) {
    return 'Rabatt $reason';
  }

  @override
  String get openAmountTitle => 'Freier Betrag';

  @override
  String get openAmountAmount => 'Betrag';

  @override
  String get openAmountTax => 'Steuersatz';

  @override
  String get openAmountAdd => 'Auf den Bon';

  @override
  String get openAmountNeedTax => 'Steuersatz wählen';

  @override
  String openAmountLine(int percent) {
    return 'Diverses $percent %';
  }

  @override
  String get closeDiscounts => 'Rabatte';

  @override
  String get closeCardTip => 'Trinkgeld Karte';

  @override
  String get closeCardAccount => 'Am Kartenkonto';

  @override
  String get bonsSubtotal => 'Zwischensumme';

  @override
  String get bonsTipIncluded => 'davon Trinkgeld';

  @override
  String get kassaMore => 'Mehr';

  @override
  String get kassaDepositReturn => 'Pfand zurück';

  @override
  String get depositReturnTotal => 'Zurück';

  @override
  String get depositReturnAdd => 'Auf den Bon';

  @override
  String kassaPayOut(String amount) {
    return 'Bar auszahlen $amount';
  }

  @override
  String get kassaDepositReturnDenied =>
      'Pfand zurück ist für dich nicht freigegeben.';

  @override
  String get kassaPayOutDone => 'Auszahlen';

  @override
  String get kassaVoucher => 'Gutschein';

  @override
  String get voucherSell => 'Verkaufen';

  @override
  String get voucherCheck => 'Prüfen';

  @override
  String get voucherOther => 'Anderer Betrag';

  @override
  String get voucherAdd => 'Auf den Bon';

  @override
  String voucherRange(String min, String max) {
    return 'Von $min bis $max';
  }

  @override
  String get voucherNotWithRedeem =>
      'Dieser Bon wird mit einem Gutschein bezahlt.';

  @override
  String get voucherCode => 'Code';

  @override
  String get voucherValue => 'Wert';

  @override
  String get voucherBalance => 'Guthaben';

  @override
  String get voucherUnknown => 'Diesen Gutschein kennt die Kassa nicht.';

  @override
  String get voucherReadFailed => 'Das hat nicht geklappt. Bitte noch einmal.';

  @override
  String get voucherStateActive => 'Gültig';

  @override
  String get voucherStateEmpty => 'Aufgebraucht';

  @override
  String get voucherStateVoided => 'Storniert';

  @override
  String get voucherStateOverdrawn => 'Überzogen';

  @override
  String get voucherIsTest => 'Übungs-Gutschein';

  @override
  String get voucherMoveSale => 'Verkauft';

  @override
  String get voucherMoveRedeem => 'Eingelöst';

  @override
  String get voucherMoveVoidSale => 'Verkauf storniert';

  @override
  String get voucherMoveVoidRedeem => 'Einlösung storniert';

  @override
  String get voucherMoveOther => 'Andere Buchung';

  @override
  String get voucherPrint => 'Gutschein drucken';

  @override
  String get bonsVoidVoucherRedeemed =>
      'Der Gutschein wurde schon eingelöst. Der Bon lässt sich nicht stornieren.';

  @override
  String get bonsVoucherPrinted => 'Gutschein gedruckt';

  @override
  String get kassaPayVoucher => 'Gutschein';

  @override
  String get voucherRedeemTitle => 'Gutschein einlösen';

  @override
  String get voucherDue => 'Zu zahlen';

  @override
  String get voucherUse => 'Wird eingelöst';

  @override
  String get voucherLeft => 'Bleibt am Gutschein';

  @override
  String voucherRedeemAll(String amount) {
    return 'Einlösen $amount';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return 'Einlösen $amount, Rest $rest';
  }

  @override
  String get voucherEmpty => 'Dieser Gutschein ist aufgebraucht.';

  @override
  String get voucherVoided => 'Dieser Gutschein ist storniert.';

  @override
  String get voucherTestOnly => 'Das ist ein Übungs-Gutschein.';

  @override
  String get voucherLiveOnly => 'Dieser Gutschein gilt nicht im Übungsmodus.';

  @override
  String get voucherAlreadyOnReceipt => 'Dieser Gutschein liegt schon am Bon.';

  @override
  String get kassaDue => 'Noch zu zahlen';

  @override
  String get kassaFinishVoucher => 'Mit Gutschein abschließen';

  @override
  String get kassaPaidByVoucher => 'Mit Gutschein bezahlt';

  @override
  String get voucherChanged =>
      'Das Guthaben hat sich geändert. Bitte noch einmal ansehen.';

  @override
  String unclearVoucherPart(String amount) {
    return 'Mit Gutschein $amount';
  }

  @override
  String voucherWithCode(String code) {
    return 'Gutschein $code';
  }

  @override
  String get invoiceButton => 'Rechnung an Firma';

  @override
  String get invoiceRecipient => 'Rechnung an';

  @override
  String get invoicePrint => 'Rechnung drucken';

  @override
  String get invoiceChange => 'Ändern';

  @override
  String get invoicePrinted => 'Rechnung gedruckt.';

  @override
  String get invoiceHint400 =>
      'Über 400 €: Eine Rechnung braucht Name und Adresse des Kunden.';

  @override
  String get customerPickerTitle => 'Firmenkunde wählen';

  @override
  String get customerAll => 'Alle';

  @override
  String get customerNew => 'Neuer Kunde';

  @override
  String get customerEmpty => 'Noch kein Firmenkunde gespeichert.';

  @override
  String get customerFormTitle => 'Empfänger der Rechnung';

  @override
  String get customerName => 'Name der Firma';

  @override
  String get customerAddress1 => 'Straße und Hausnummer';

  @override
  String get customerAddress2 => 'PLZ und Ort';

  @override
  String get customerVatId => 'UID (wenn vorhanden)';

  @override
  String get customerKeep => 'Als Firmenkunde speichern';

  @override
  String get customerSave => 'Übernehmen';

  @override
  String get customerCancel => 'Abbrechen';

  @override
  String get customerSaveFailed => 'Das hat nicht geklappt. Bitte noch einmal.';

  @override
  String get customerNameMissing => 'Bitte den Namen eintragen.';

  @override
  String get customerAddressMissing => 'Bitte die Adresse eintragen.';

  @override
  String get customerVatIdMissing =>
      'Über 10.000 € braucht die Rechnung die UID des Kunden.';

  @override
  String get customerTooLong => 'Der Text ist zu lang.';

  @override
  String get kassaReceiptQrCaption => 'Bon mit dem Handy mitnehmen';

  @override
  String get kassaPrintReceiptNow => 'Bon drucken';

  @override
  String get kassaReceiptOfflinePrinted => 'Kein Internet, Bon wird gedruckt.';

  @override
  String get kassaReceiptOfflineLater =>
      'Kein Internet: Der digitale Bon ist erst später abrufbar.';

  @override
  String get bonsDeliveryTitle => 'Beleg';

  @override
  String get bonsDeliveryPrinted => 'Gedruckt';

  @override
  String get bonsDeliveryDigital => 'Digital angeboten';

  @override
  String get closeVoucherPaid => 'Mit Gutschein bezahlt';

  @override
  String get closeVoucherSold => 'Gutscheine verkauft';

  @override
  String get closeDepositReturn => 'Pfand zurück';

  @override
  String get closeTaxVouchers => 'davon Gutscheine';

  @override
  String get bonsPaymentVoucher => 'Gutschein';

  @override
  String get bonsFilterVoucher => 'Gutschein';

  @override
  String get bonsCashPaidOut => 'Bar ausbezahlt';

  @override
  String get bonsVoucherLeft => 'Restguthaben';

  @override
  String get tablesInstantSale => 'Sofort kassieren';

  @override
  String get tablesNewCounterOrder => 'Neue Bestellung Theke';

  @override
  String tablesTable(int number) {
    return 'Tisch $number';
  }

  @override
  String tablesCounter(int number) {
    return 'Theke $number';
  }

  @override
  String tablesSince(String time) {
    return 'seit $time';
  }

  @override
  String get tablesNotOrdered => 'Nicht bestellt';

  @override
  String get tablesKitchenMissing => 'Küchenbon fehlt';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return 'Bon $number für $name vom Handgerät ist nicht gedruckt.';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return 'Bon $number vom Handgerät ist nicht gedruckt.';
  }

  @override
  String get tablesInterim => 'Zwischenrechnung';

  @override
  String get tablesCardPending => 'Kartenzahlung offen';

  @override
  String get tablesBackToTables => 'Tische';

  @override
  String get closeOrders => 'Bestellungen';

  @override
  String get closeOpenOrders => 'Offene Bestellungen';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bestellungen bleiben offen und stehen morgen wieder da.',
      one: '1 Bestellung bleibt offen und steht morgen wieder da.',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => 'Vor der Rechnung storniert';

  @override
  String get orderOrdered => 'Bestellt';

  @override
  String get orderNew => 'Neu';

  @override
  String orderRound(int round, String time) {
    return 'Runde $round, $time';
  }

  @override
  String get orderPlace => 'Bestellen';

  @override
  String get orderPay => 'Zahlen';

  @override
  String orderLinePaid(int count) {
    return '$count bezahlt';
  }

  @override
  String get orderNewEmpty => 'Noch nichts Neues';

  @override
  String get orderClearNew => 'Leeren';

  @override
  String get orderNewCleared => 'Neue Zeilen entfernt';

  @override
  String orderKitchenMissing(String name) {
    return 'Ein Küchenbon für $name ist nicht gedruckt. Bitte in der Küche nachsehen.';
  }

  @override
  String get orderKitchenPrint => 'Drucken';

  @override
  String get orderRoundReprint => 'Küchenbon noch einmal';

  @override
  String get orderReasonWrongEntry => 'Falsch boniert';

  @override
  String get orderReasonGuestDeclined => 'Gast will es nicht mehr';

  @override
  String get orderReasonSoldOut => 'Ist aus';

  @override
  String get orderReasonComplaint => 'Reklamation';

  @override
  String get orderReasonNotPaid => 'Nicht bezahlt';

  @override
  String get orderCancelTitle => 'Stornieren';

  @override
  String orderCancelOpenCount(int count) {
    return '$count offen';
  }

  @override
  String get orderCancelQuantity => 'Menge';

  @override
  String get orderCancelReason => 'Grund';

  @override
  String get orderCancelConfirm => 'Stornieren';

  @override
  String get orderCancelAllOpen => 'Alles Offene stornieren';

  @override
  String orderCancelAllQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count offenen Stück stornieren?',
      one: 'Das offene Stück stornieren?',
    );
    return '$_temp0 Das lässt sich nicht zurücknehmen.';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dazu fallen $count Zeilen unter Neu weg: $lines.',
      one: 'Dazu fällt 1 Zeile unter Neu weg: $lines.',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => 'Alles stornieren';

  @override
  String get orderCancelBack => 'Zurück';

  @override
  String get orderCancelChefOnly => 'Nur der Chef storniert Bestelltes.';

  @override
  String get orderPayAll => 'Alles';

  @override
  String get orderPayAllHint => 'Alles Offene auf einen Bon';

  @override
  String get orderPaySplit => 'Getrennt';

  @override
  String get orderPaySplitHint => 'Stück für Stück auf mehrere Bons';

  @override
  String get orderSplitTitle => 'Getrennt zahlen';

  @override
  String get orderSplitTable => 'Am Tisch';

  @override
  String get orderSplitBill => 'Diese Rechnung';

  @override
  String get orderSplitTakeAll => 'Alles';

  @override
  String get orderSplitContinue => 'Weiter';

  @override
  String get orderSplitBack => 'Zurück';

  @override
  String get orderSplitTableEmpty => 'Alles liegt auf dieser Rechnung.';

  @override
  String get orderSplitBillEmpty =>
      'Ein Tipp auf ein Stück am Tisch legt es hierher.';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity mal $details, $amount Euro, $column, tippen verschiebt auf $target';
  }

  @override
  String get orderPayBack => 'Zurück';

  @override
  String get orderPayNextBill => 'Nächste Rechnung';

  @override
  String get orderPayDone => 'Fertig';

  @override
  String get orderPayChanged =>
      'Diese Bestellung hat sich geändert. Bitte neu wählen.';

  @override
  String unclearOrderUnreadable(String name) {
    return 'Der Bon lässt sich nicht mehr zusammenstellen. Wähle Nein: $name bleibt offen und lässt sich neu kassieren. Ist das Geld bei SumUp angekommen, buche es vorher in der SumUp-App zurück.';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'Die Kassa schreibt den Bon als Kartenzahlung und druckt ihn. Die Stück von $name sind dann bezahlt.';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'Die Kassa schreibt den Bon als Kartenzahlung. Die Stück von $name sind dann bezahlt.';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'Die Kassa verwirft die Zahlung. $name bleibt offen und lässt sich neu kassieren; der Bon auf der Kassa bleibt, wie er ist.';
  }

  @override
  String get orderInterim => 'Zwischenrechnung';

  @override
  String get orderMoveTable => 'Tisch wechseln';

  @override
  String get orderOrderFirst => 'Zuerst bestellen.';

  @override
  String get orderNothingOpen => 'Nichts offen.';

  @override
  String get orderInterimPrinting => 'Zwischenrechnung wird gedruckt …';

  @override
  String get orderInterimPrinted => 'Zwischenrechnung gedruckt.';

  @override
  String get orderInterimNotRecorded =>
      'Die Zwischenrechnung ist gedruckt, steht aber nicht im Protokoll.';

  @override
  String get orderInterimFailed =>
      'Die Zwischenrechnung ging nicht. Bitte noch einmal.';

  @override
  String get orderMoveNoFreeTable => 'Kein Tisch ist frei.';

  @override
  String get bonsTabReceipts => 'Bons';

  @override
  String get bonsTabOrders => 'Bestellungen';

  @override
  String get bonsOrderOpen => 'offen';

  @override
  String get bonsOrderPaid => 'bezahlt';

  @override
  String get bonsOrderCancelled => 'storniert';

  @override
  String get bonsOrdersNone => 'Heute gibt es noch keine Bestellungen.';

  @override
  String get bonsOrderNothingSelected =>
      'Tippe auf eine Bestellung, um ihr Protokoll zu sehen.';

  @override
  String get bonsLogOpened => 'Geöffnet';

  @override
  String bonsLogRound(int round, String lines) {
    return 'Runde $round: $lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return 'Storniert: $lines, $reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return 'Zwischenrechnung $amount';
  }

  @override
  String bonsLogMoved(String from, String to) {
    return '$from ist jetzt $to';
  }

  @override
  String bonsLogPaid(int number, String amount) {
    return 'Bezahlt mit Bon $number: $amount';
  }

  @override
  String bonsLogPaymentVoided(int number) {
    return 'Bon $number storniert';
  }

  @override
  String get bonsLogReopened => 'Wieder geöffnet';

  @override
  String get bonsLogClosed => 'Zu Ende';

  @override
  String get bonsLogOther => 'Anderer Eintrag';

  @override
  String get bonsLogBack => 'Zurück zum Protokoll';

  @override
  String bonsVoidReopensAt(String name) {
    return 'Die Zeilen stehen danach wieder offen an $name.';
  }

  @override
  String get bonsVoidReopensCounter =>
      'Die Zeilen stehen danach wieder offen als Bestellung an der Theke.';

  @override
  String get kitchenStationBar => 'BAR';

  @override
  String get kitchenStationSchank => 'SCHANK';

  @override
  String get kitchenStationGrill => 'GRILL';

  @override
  String get kitchenStationPizza => 'PIZZA';

  @override
  String get kitchenStationSushi => 'SUSHI';

  @override
  String get kitchenStationCold => 'KALTE KÜCHE';

  @override
  String get kitchenStationDessert => 'DESSERT';

  @override
  String get kitchenStationKitchen2 => 'KÜCHE 2';

  @override
  String kitchenCourseHold(int number) {
    return '$number. GANG: WARTEN';
  }

  @override
  String get kitchenCall => 'ABRUF';

  @override
  String kitchenCourse(int number) {
    return '$number. Gang';
  }

  @override
  String get stationKitchen => 'Küche';

  @override
  String get stationBar => 'Bar';

  @override
  String get stationSchank => 'Schank';

  @override
  String get stationGrill => 'Grill';

  @override
  String get stationPizza => 'Pizza';

  @override
  String get stationSushi => 'Sushi';

  @override
  String get stationCold => 'Kalte Küche';

  @override
  String get stationDessert => 'Dessert';

  @override
  String get stationKitchen2 => 'Küche 2';

  @override
  String stationSlipMissing(String station) {
    return 'Küchenbon fehlt: $station';
  }

  @override
  String stationNotPrinted(String stations) {
    return 'Küchenbon nicht gedruckt: $stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return 'Ein Küchenbon für $name ist nicht gedruckt. Bitte an der Station $station nachsehen.';
  }

  @override
  String get stationAdd => 'Weitere Station';

  @override
  String get stationSheetTitle => 'Station';

  @override
  String get stationPrints => 'Druckt';

  @override
  String get stationOwnPrinter => 'Eigener Drucker';

  @override
  String get stationNoPrinter =>
      'Kein Drucker eingerichtet. Von dieser Station kommt kein Küchenbon.';

  @override
  String get stationRemove => 'Station entfernen';

  @override
  String stationRemoveQuestion(String name) {
    return 'Station $name entfernen? Ihre Kategorien gehören danach wieder zur Küche. Küchenbons dieser Station, die noch fehlen, werden ausgeblendet.';
  }

  @override
  String get stationRemoveConfirm => 'Entfernen';

  @override
  String get stationRemoveBack => 'Zurück';

  @override
  String stationRemoveBlocked(int count) {
    return 'Das geht erst, wenn keine Bestellung mehr offen ist. Offen: $count.';
  }

  @override
  String get stationNone => 'Kein Zettel';

  @override
  String get stationCategories => 'Station je Kategorie';

  @override
  String get courseSetting => 'Gänge';

  @override
  String get courseSettingHelp =>
      'Vorspeise und Hauptspeise zusammen bestellen. Die Küche wartet auf den Abruf.';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'An $count Bestellungen wartet noch ein Gang. Zuerst abrufen.',
      one: 'An 1 Bestellung wartet noch ein Gang. Zuerst abrufen.',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => 'Nächster Gang';

  @override
  String courseNumber(int n) {
    return '$n. Gang';
  }

  @override
  String courseWaitingMark(int n) {
    return 'wartet · $n. Gang';
  }

  @override
  String get courseRemove => 'Trennlinie entfernen';

  @override
  String courseCall(int n) {
    return '$n. Gang abrufen';
  }

  @override
  String courseWaiting(int n) {
    return '$n. Gang wartet';
  }

  @override
  String courseCalledLog(int n) {
    return '$n. Gang abgerufen';
  }

  @override
  String get courseCallFailed =>
      'Der Abruf wurde nicht gespeichert. Bitte noch einmal.';

  @override
  String get soldOutToday => 'Heute ausverkauft';

  @override
  String get soldOutBack => 'Wieder da';

  @override
  String get soldOutLabel => 'Ausverkauft';

  @override
  String get soldOutLockToday => 'Für heute sperren';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Artikel sind heute ausverkauft und morgen wieder da.',
      one: '$count Artikel ist heute ausverkauft und morgen wieder da.',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => 'Storniert. Der Artikel ist nicht gesperrt.';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bestellungen sind offen',
      one: '$count Bestellung ist offen',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => 'Öffnen';

  @override
  String get openOrdersBack => 'Zurück zur Kassa';

  @override
  String orderDoneToast(String name) {
    return '$name ist erledigt.';
  }

  @override
  String get roomSectionTitle => 'Räume';

  @override
  String get roomEmptyHint => 'Mehrere Räume? Lege den ersten an.';

  @override
  String get roomAdd => 'Raum hinzufügen';

  @override
  String get roomSheetTitle => 'Raum';

  @override
  String get roomFirstTable => 'Erster Tisch';

  @override
  String get roomCount => 'Anzahl';

  @override
  String roomRange(int first, int last) {
    return 'Tisch $first bis $last';
  }

  @override
  String roomRangeOne(int number) {
    return 'Tisch $number';
  }

  @override
  String get roomRemove => 'Raum entfernen';

  @override
  String roomRemoveQuestion(String name) {
    return 'Raum $name entfernen?';
  }

  @override
  String get roomRemoveConfirm => 'Entfernen';

  @override
  String get roomRemoveBack => 'Zurück';

  @override
  String roomRemoveBlocked(int count) {
    return 'Das geht erst, wenn in diesem Raum keine Bestellung mehr offen ist. Offen: $count.';
  }

  @override
  String get roomTablesHint => 'Die Tische stehen bei den Räumen.';

  @override
  String get roomNameLokal => 'Lokal';

  @override
  String get roomNameGastgarten => 'Gastgarten';

  @override
  String get roomNameTerrasse => 'Terrasse';

  @override
  String get roomNameBar => 'Bar';

  @override
  String get roomNameSaal => 'Saal';

  @override
  String get roomNameStueberl => 'Stüberl';

  @override
  String get roomNameWintergarten => 'Wintergarten';

  @override
  String get roomNameOben => 'Oben';

  @override
  String get roomNameKeller => 'Keller';

  @override
  String get roomNameNebenraum => 'Nebenraum';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tische besetzt',
      one: '1 Tisch besetzt',
    );
    return '$name, $_temp0';
  }

  @override
  String get planArrange => 'Anordnen';

  @override
  String get planArrangeDone => 'Fertig';

  @override
  String get planArrangeHint => 'Tisch antippen, dann den Platz antippen.';

  @override
  String get planNoSpace => 'Hier ist kein Platz.';

  @override
  String get planShapeSquare => 'Quadrat';

  @override
  String get planShapeRound => 'Rund';

  @override
  String get planShapeWide => 'Quer';

  @override
  String get planShapeTall => 'Hoch';

  @override
  String get planTakeOut => 'Aus dem Plan nehmen';

  @override
  String get planSelected => 'gewählt';

  @override
  String planCell(int column, int row) {
    return 'Spalte $column, Reihe $row';
  }

  @override
  String get allergenRowLabel => 'Allergene';

  @override
  String get allergenNotRecorded => 'Nicht erfasst';

  @override
  String get allergenNone => 'Keine';

  @override
  String get allergenSave => 'Speichern';

  @override
  String get allergenSaveNone => 'Speichern: keine Allergene';

  @override
  String get allergenReset => 'Wieder auf nicht erfasst';

  @override
  String get allergenResetQuestion =>
      'Die erfassten Allergene löschen? Der Artikel steht dann wieder auf „Nicht erfasst“.';

  @override
  String get allergenResetBack => 'Zurück';

  @override
  String get allergenResetConfirm => 'Löschen';

  @override
  String get allergenBack => 'Zurück';

  @override
  String get allergenNameA => 'Glutenhaltiges Getreide';

  @override
  String get allergenNameB => 'Krebstiere';

  @override
  String get allergenNameC => 'Ei';

  @override
  String get allergenNameD => 'Fisch';

  @override
  String get allergenNameE => 'Erdnuss';

  @override
  String get allergenNameF => 'Soja';

  @override
  String get allergenNameG => 'Milch oder Laktose';

  @override
  String get allergenNameH => 'Schalenfrüchte';

  @override
  String get allergenNameL => 'Sellerie';

  @override
  String get allergenNameM => 'Senf';

  @override
  String get allergenNameN => 'Sesam';

  @override
  String get allergenNameO => 'Sulfite';

  @override
  String get allergenNameP => 'Lupinen';

  @override
  String get allergenNameR => 'Weichtiere';

  @override
  String get allergenPrint => 'Allergenliste drucken';

  @override
  String get allergenPrinted => 'Allergenliste gedruckt.';

  @override
  String get allergenSoldOutNone =>
      'Keine der 14 Hauptallergene (laut Speisekarte)';

  @override
  String get allergenSoldOutUnknown => 'Allergene nicht erfasst';

  @override
  String get stationPrinterSearch => 'Drucker suchen';

  @override
  String get handOverTable => 'Tisch übergeben';

  @override
  String get handOverCounter => 'Bestellung übergeben';

  @override
  String get handOverLocked => 'Kartenzahlung offen.';

  @override
  String get handOverChef => 'Chef-Rechte';

  @override
  String handOverDone(String name, String to) {
    return '$name gehört jetzt $to.';
  }

  @override
  String get handOverFailed => 'Das ging nicht. Bitte noch einmal ansehen.';

  @override
  String orderLogHandedOver(String from, String to) {
    return 'Übergeben von $from an $to';
  }

  @override
  String get staffCardTitle => 'Mitarbeiter';

  @override
  String get staffCardAccess => 'Wer darf einen besetzten Tisch öffnen?';

  @override
  String get staffCardAccessOwn => 'Nur wer zuständig ist';

  @override
  String get staffCardLogout => 'Nach jeder Bestellung abmelden';

  @override
  String get staffCardLogoutHelp =>
      'Nach dem Bestellen und nach dem Kassieren fragt die Kassa wieder nach der PIN.';

  @override
  String get staffCardTipPayout => 'Trinkgeld über Karte wird bar ausbezahlt';

  @override
  String get staffCardTipPayoutHelp =>
      'Dann zieht die Abrechnung es von „Bar abzugeben“ ab.';

  @override
  String tablesNotYours(String name, String owner) {
    return '$name gehört $owner.';
  }

  @override
  String get tablesFilterAll => 'Alle';

  @override
  String get tablesFilterMine => 'Meine';

  @override
  String get settlementTitle => 'Abrechnung';

  @override
  String get settlementMine => 'Meine Abrechnung';

  @override
  String get settlementTotal => 'Zusammen';

  @override
  String get settlementCardTip => 'Trinkgeld über Karte';

  @override
  String get settlementOpen => 'Noch offen';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tische',
      one: '1 Tisch',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => 'Alle übergeben';

  @override
  String get settlementPrinted => 'Abrechnung gedruckt.';

  @override
  String get settlementCashDue => 'Bar abzugeben';

  @override
  String settlementTipOwed(String amount) {
    return 'Du bekommst noch $amount Trinkgeld.';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return '$name bekommt noch $amount Trinkgeld.';
  }

  @override
  String get settlementStaffToday => 'Mitarbeiter heute';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tische gehören',
      one: '1 Tisch gehört',
    );
    return '$_temp0 jetzt $to.';
  }

  @override
  String handOverAllSkipped(int n) {
    return '$n nicht: Kartenzahlung offen.';
  }

  @override
  String get setupHandheld => 'Als Handgerät verbinden';

  @override
  String get setupHandheldHint => 'Mit dem Code von der Kassa';

  @override
  String get handheldScanHint =>
      'Den Code an der Kassa scannen: Einstellungen, Handgeräte, Handgerät verbinden.';

  @override
  String get handheldBack => 'Zurück';

  @override
  String get handheldConnecting => 'Verbinde …';

  @override
  String handheldPaired(String name, int number) {
    return 'Verbunden mit $name. Dieses Gerät ist Handgerät $number.';
  }

  @override
  String get handheldUnreachable =>
      'Die Kassa ist in diesem WLAN nicht erreichbar.';

  @override
  String get handheldCodeExpired =>
      'Der Code gilt nicht mehr. An der Kassa einen neuen Code zeigen.';

  @override
  String handheldNeedsVersion(String version) {
    return 'Dieses Handgerät braucht Version $version.';
  }

  @override
  String get handheldCameraDenied =>
      'Die Kassa darf die Kamera nicht verwenden.';

  @override
  String get handheldCameraRetry => 'Noch einmal';

  @override
  String get handheldScanAgain => 'Noch einmal scannen';

  @override
  String handheldNumber(int number) {
    return 'Handgerät $number';
  }

  @override
  String linkOnline(String name) {
    return 'Verbunden mit $name';
  }

  @override
  String get linkConnecting => 'Verbinde …';

  @override
  String get linkOffline => 'Keine Verbindung zur Kassa';

  @override
  String get handheldCardTitle => 'Handgeräte';

  @override
  String get handheldCardHelp =>
      'Kellner bestellen am Tisch mit einem Telefon. Die Kassa muss an sein.';

  @override
  String get handheldCardPair => 'Handgerät verbinden';

  @override
  String get handheldCardConnected => 'verbunden';

  @override
  String handheldCardLastSeen(String time) {
    return 'zuletzt gesehen um $time';
  }

  @override
  String get handheldCardNeverSeen => 'nicht verbunden';

  @override
  String get handheldCardListenError =>
      'Die Kassa kann im WLAN nicht lauschen. Handgeräte verbinden sich gerade nicht.';

  @override
  String get handheldCardRemove => 'Entfernen';

  @override
  String handheldCardRemoved(int number) {
    return 'Handgerät $number entfernt.';
  }

  @override
  String handheldCardNowConnected(int number) {
    return 'Handgerät $number ist verbunden.';
  }

  @override
  String get handheldPairHint =>
      'Am Handgerät die Kassa öffnen, „Als Handgerät verbinden“ tippen und diesen Code scannen.';

  @override
  String get handheldPairValid =>
      'Der Code gilt fünf Minuten und für ein Gerät.';

  @override
  String get handheldPairClose => 'Schließen';

  @override
  String get handheldPairNoWifi => 'Die Kassa ist in keinem WLAN.';

  @override
  String get handheldPairExpired => 'Der Code ist abgelaufen.';

  @override
  String get handheldPairNewCode => 'Neuer Code';

  @override
  String get handheldPairFailed => 'Der Code ließ sich nicht anlegen.';

  @override
  String get handheldPairQr => 'QR-Code zum Verbinden eines Handgeräts';

  @override
  String handheldPinPaused(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Zu viele falsche PINs. Noch $n Sekunden.',
      one: 'Zu viele falsche PINs. Noch 1 Sekunde.',
    );
    return '$_temp0';
  }

  @override
  String get handheldLogout => 'Abmelden';

  @override
  String get handheldCounterNew => 'Bestellung an der Theke';

  @override
  String handheldSlipMissing(String name) {
    return 'Küchenbon fehlt: $name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Artikel unter Neu',
      one: '1 Artikel unter Neu',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => 'Karte';

  @override
  String handheldTabOrdered(int count) {
    return 'Bestellt ($count)';
  }

  @override
  String get handheldSending => 'Wird gesendet …';

  @override
  String handheldPlaced(String name) {
    return '$name: bestellt.';
  }

  @override
  String get handheldRefusedMenuChanged =>
      'Die Speisekarte hat sich geändert. Bitte ansehen und noch einmal bestellen.';

  @override
  String handheldRefusedSoldOut(String names) {
    return 'Ausverkauft: $names.';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return 'Nicht mehr auf der Karte: $names.';
  }

  @override
  String handheldRefusedLocked(String name) {
    return 'An $name läuft eine Kartenzahlung.';
  }

  @override
  String get handheldRefusedChanged => 'Der Tisch hat sich geändert.';

  @override
  String get handheldRefusedFailed =>
      'Die Kassa konnte das nicht speichern. Bitte noch einmal.';

  @override
  String get handheldRefusedNotAllowed => 'Das ist nicht erlaubt.';

  @override
  String get handheldRefusedNoPrinter =>
      'An der Kassa ist kein Bondrucker eingerichtet.';

  @override
  String get handheldRefusedNothing => 'Unter Neu liegt nichts.';

  @override
  String handheldLineRemoved(String name) {
    return '$name entfernt.';
  }

  @override
  String handheldRefusedTableTaken(String name) {
    return '$name ist besetzt.';
  }

  @override
  String get handheldNoAnswer =>
      'Keine Antwort von der Kassa. Der Stand zeigt, was gilt.';

  @override
  String handheldInterimSent(String name) {
    return 'Zwischenrechnung für $name wird an der Kassa gedruckt.';
  }

  @override
  String handheldInterimFailed(String name) {
    return 'Zwischenrechnung für $name wurde nicht gedruckt.';
  }

  @override
  String get handheldOrderedEmpty => 'Noch nichts bestellt.';

  @override
  String handheldStaleAt(String time) {
    return 'Stand von $time';
  }

  @override
  String get handheldPlaceWaiting =>
      'Noch nicht in der Küche. Warte auf die Kassa …';

  @override
  String get handheldInDoubt =>
      'Ob die Bestellung angekommen ist, zeigt sich, sobald die Kassa antwortet.';

  @override
  String handheldNotPlacedYet(String name) {
    return '$name ist noch nicht bestellt. Bitte noch einmal auf Bestellen tippen.';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return 'Bitte an der Kassa nachsehen, ob $name bestellt ist.';
  }

  @override
  String get handheldNotFound =>
      'Kassa nicht gefunden. Ist die Kassa an und im selben WLAN?';

  @override
  String get handheldSearchAgain => 'Noch einmal suchen';

  @override
  String get handheldRescan => 'Neu scannen';

  @override
  String get handheldRemoved =>
      'Dieses Handgerät ist an der Kassa nicht mehr angemeldet.';

  @override
  String get handheldTryAgain => 'Noch einmal versuchen';

  @override
  String get handheldSignInAgain => 'Bitte neu anmelden.';

  @override
  String get handheldRefusedCounting =>
      'Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.';

  @override
  String get handheldPayAtRegister => 'Bitte an der Kassa kassieren.';

  @override
  String get handheldPayTooLittle => 'Gegeben ist weniger als der Betrag.';

  @override
  String get handheldPayOpen => 'Offen';

  @override
  String handheldSplitCount(int chosen, int open) {
    return '$chosen von $open';
  }

  @override
  String handheldSplitSum(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Stück',
      one: '1 Stück',
    );
    return 'Dieser Bon: $_temp0';
  }

  @override
  String get handheldSplitLess => 'Ein Stück zurück';

  @override
  String get handheldPayBooking => 'Wird gebucht …';

  @override
  String get handheldPayWaiting => 'Warte auf die Kassa …';

  @override
  String get handheldCardAtRegister => 'Karte bitte an der Kassa.';

  @override
  String get handheldPaidPrinting => 'Der Bon wird an der Kassa gedruckt.';

  @override
  String get handheldPaidOfflinePrinting =>
      'Kein Internet. Der Bon wird an der Kassa gedruckt.';

  @override
  String get handheldPaidPrintAtRegister =>
      'Bitte den Bon an der Kassa drucken.';

  @override
  String get handheldPayNotStored =>
      'Das Handgerät konnte die Zahlung nicht festhalten. Bitte an der Kassa kassieren.';

  @override
  String get handheldPaidScan => 'Der Gast scannt den Code.';

  @override
  String handheldPaidTitle(String name, int number) {
    return '$name · Bon $number';
  }

  @override
  String handheldPaidDone(String name) {
    return '$name: bezahlt.';
  }

  @override
  String get handheldPayInDoubt =>
      'Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet.';

  @override
  String handheldPayLineSent(String name) {
    return '$name: Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet.';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name: bezahlt. Rückgeld $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return '$name ist noch nicht bezahlt. Bitte noch einmal abschließen.';
  }

  @override
  String handheldPayLineCheck(String name) {
    return 'Bitte an der Kassa nachsehen, ob $name bezahlt ist.';
  }

  @override
  String get handheldPayLineShow => 'Beleg zeigen';

  @override
  String get handheldPayLineOk => 'Verstanden';

  @override
  String handheldPayLineMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count weitere',
    );
    return '$_temp0';
  }

  @override
  String get handheldSettlementReload => 'Neu laden';

  @override
  String get handheldSettlementNoAnswer => 'Keine Antwort von der Kassa.';

  @override
  String get handheldSettlementPrinting =>
      'Die Abrechnung wird an der Kassa gedruckt.';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss Version $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro Version $version';
  }

  @override
  String get stockTitle => 'Lager';

  @override
  String get stockViewStock => 'Bestand';

  @override
  String get stockViewShopping => 'Nachkaufen';

  @override
  String stockViewShoppingCount(int count) {
    return 'Nachkaufen ($count)';
  }

  @override
  String get stockViewRecipes => 'Rezepte';

  @override
  String get stockNew => 'Neue Ware';

  @override
  String get stockNewTitle => 'Name der Ware';

  @override
  String get stockNext => 'Weiter';

  @override
  String get stockUnitTitle => 'Einheit';

  @override
  String get stockUnitQuestion => 'Wie wird die Ware gezählt?';

  @override
  String get stockUnitPiece => 'Stück';

  @override
  String get stockUnitPieceHelp => 'Fladenbrot, Dosen, Flaschen';

  @override
  String get stockUnitKg => 'Kilogramm';

  @override
  String get stockUnitKgHelp => 'Fleisch, Salat, Reis (Rezept in g)';

  @override
  String get stockUnitLiter => 'Liter';

  @override
  String get stockUnitLiterHelp => 'Soße, Öl (Rezept in ml)';

  @override
  String get stockSymbolPiece => 'Stk.';

  @override
  String get stockEmptyTitle => 'Noch keine Waren';

  @override
  String get stockEmptyBody =>
      'Lege Zutaten und Getränke an. Jeder Verkauf zieht sie dann nach Rezept ab.';

  @override
  String get stockStatusEmpty => 'Leer';

  @override
  String get stockStatusLow => 'Nachkaufen';

  @override
  String get stockDelivery => 'Lieferung';

  @override
  String get stockCounted => 'Gezählt';

  @override
  String get stockWaste => 'Weggeworfen';

  @override
  String get stockEntryDelivery => 'Wie viel kam dazu?';

  @override
  String get stockEntryCount => 'Wie viel ist da?';

  @override
  String get stockEntryWaste => 'Wie viel ist weg?';

  @override
  String stockCountHelp(String amount) {
    return 'Bisher: $amount';
  }

  @override
  String get stockMin => 'Mindestbestand';

  @override
  String get stockMinHelp =>
      'Liegt der Bestand darunter, kommt die Ware auf die Einkaufsliste.';

  @override
  String get stockTarget => 'Auffüllen bis';

  @override
  String get stockTargetHelp =>
      'So viel soll nach dem Einkauf da sein. Ohne Angabe: das Doppelte vom Mindestbestand.';

  @override
  String get stockPack => 'Gebinde';

  @override
  String get stockPackHelp =>
      'So viel ist in einer Kiste oder Packung. Die Einkaufsliste rundet auf ganze Gebinde auf.';

  @override
  String get stockNotSet => 'Nicht gesetzt';

  @override
  String get stockUnitLocked =>
      'Die Einheit lässt sich nach der ersten Buchung nicht mehr ändern.';

  @override
  String get stockUsedIn => 'Verwendet in';

  @override
  String get stockUsedNowhere => 'Noch in keinem Rezept.';

  @override
  String get stockRemove => 'Ware entfernen';

  @override
  String stockRemoved(String name) {
    return '$name entfernt.';
  }

  @override
  String get stockRename => 'Name ändern';

  @override
  String stockDeliveredToast(String name, String amount) {
    return '$name: $amount geliefert.';
  }

  @override
  String stockCountedToast(String name, String amount) {
    return '$name: $amount gezählt.';
  }

  @override
  String stockWasteToast(String name, String amount) {
    return '$name: $amount weggeworfen.';
  }

  @override
  String get stockShoppingEmpty => 'Alles da.';

  @override
  String get stockShoppingEmptyBody => 'Nichts liegt unter dem Mindestbestand.';

  @override
  String stockShoppingStock(String amount) {
    return 'Bestand $amount';
  }

  @override
  String stockShoppingBuy(String amount) {
    return 'Kaufen: $amount';
  }

  @override
  String get stockShoppingNoAmount => 'Menge festlegen';

  @override
  String get stockDelivered => 'Geliefert';

  @override
  String get stockPrint => 'Einkaufsliste drucken';

  @override
  String get stockPrinted => 'Einkaufsliste gedruckt.';

  @override
  String get stockRecipeOptions => 'Auswahl';

  @override
  String get stockRecipeNone => 'Kein Rezept';

  @override
  String get stockRecipeNothing => 'Nichts hier';

  @override
  String get stockRecipeNothingBody =>
      'Artikel legst du im Bereich Artikel an.';

  @override
  String get stockCountSelf => 'Zählt sich selbst';

  @override
  String get stockCountSelfHelp =>
      'Für Getränke: jedes verkaufte Stück zieht 1 Stück ab.';

  @override
  String stockCountSelfCategory(int count) {
    return 'Ganze Kategorie zählt sich selbst ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Waren angelegt.',
      one: '1 Ware angelegt.',
    );
    return '$_temp0';
  }

  @override
  String get stockRecipeItemHint => 'Wird bei jedem Verkauf abgezogen.';

  @override
  String get stockRecipeOptionHint =>
      'Wird abgezogen, wenn diese Auswahl gewählt ist.';

  @override
  String get stockAddIngredient => 'Zutat hinzufügen';

  @override
  String get stockPickTitle => 'Welche Ware?';

  @override
  String get stockPickEmpty => 'Alle Waren sind schon im Rezept.';

  @override
  String stockEntryRecipe(String name) {
    return 'Menge je Portion von $name';
  }

  @override
  String stockIngredientRemove(String name) {
    return '$name entfernen';
  }

  @override
  String stockIngredientRemoved(String name) {
    return '$name aus dem Rezept entfernt.';
  }
}
